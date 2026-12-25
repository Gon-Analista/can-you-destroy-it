class_name WorldReactions
extends Node3D
## El valle reacciona a la magia (sólo se ve: no hace daño):
##
## - **Ondas en las plantas**: cada golpe grande (`AudioDirector.heaviness`) suelta una onda que
##   corre por el suelo; la hierba y las flores se aplastan al paso del frente y vuelven con un
##   vaivén, y los árboles del linde se mecen. Va por parámetros globales de shader
##   (`world_shock_0..3`, `world_shock_k`, ver `fx/world_shock.gdshaderinc`), así que no cuesta
##   nada en CPU por planta.
## - **Marcas en el suelo**: los golpes cerca del suelo dejan su huella con `Decal` (pool fijo,
##   texturas pixel art hechas aquí una vez): quemadura con brasas que se enfrían (fuego),
##   escarcha (hielo), grietas (roca), quemadura ramificada (rayo) y un círculo de runas que se
##   apaga (arcano). Duran `MARK_SEC` y se desvanecen. Una marca nueva cerca de otra la refresca
##   en vez de apilarse.

enum Mark { SCORCH, FROST, CRACKS, BOLT, RUNES }

## Ondas a la vez (las del shader) y velocidad del frente (m/s).
const WAVES: int = 4
const WAVE_SPEED: float = 38.0
## Lo que tarda en calmarse una onda después de llegar a su radio (s).
const WAVE_SETTLE: float = 1.4

const MARKS: int = 20
const MARK_SEC: float = 26.0
const MARK_FADE: float = 5.0
## Altura máxima del golpe sobre el suelo (m) para dejar marca.
const MARK_MAX_HEIGHT: float = 7.0
## Lado de las texturas de las marcas (px): ~14 px/m como el suelo en una marca de 9 m.
const TEX: int = 128
## Tamaño de las marcas (m): de un golpe resonante a un Meteoro cargado.
const MARK_MIN: float = 2.4
const MARK_MAX: float = 8.0

## Texturas por tipo de marca (albedo, emisión), hechas una vez.
static var _tex_cache: Dictionary[int, Array] = {}
static var _inst: WorldReactions

var _wave_pos: PackedVector3Array = []
## Por onda: radio final (m), fuerza, edad (s); edad < 0 = apagada.
var _wave_reach: PackedFloat32Array = []
var _wave_k: PackedFloat32Array = []
var _wave_age: PackedFloat32Array = []
var _next_wave: int = 0
var _wave_sum: float = 0.0

var _decals: Array[Decal] = []
var _mark_age: PackedFloat32Array = []
var _mark_glow: PackedFloat32Array = []
var _next_mark: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i: int in WAVES:
		_wave_pos.append(Vector3.ZERO)
		_wave_reach.append(0.0)
		_wave_k.append(0.0)
		_wave_age.append(-1.0)
	for i: int in MARKS:
		var d := Decal.new()
		d.name = "Mark%d" % i
		d.visible = false
		d.top_level = true
		# Sólo el suelo: las paredes del cristal (casi verticales) no se manchan.
		d.normal_fade = 0.55
		d.upper_fade = 0.25
		d.lower_fade = 0.25
		d.cull_mask = 1
		d.distance_fade_enabled = true
		d.distance_fade_begin = 90.0
		d.distance_fade_length = 30.0
		add_child(d)
		_decals.append(d)
		_mark_age.append(-1.0)
		_mark_glow.append(0.0)
	_push_globals()
	Events.spell_impacted.connect(_on_impacted)
	set_process(false)


func _enter_tree() -> void:
	_inst = self


## Un combinado que cae en el suelo y no en el cristal (un Meteoro en la hierba): el valle
## reacciona igual (onda, marca, burbuja de choque y el espacio del sonido), aunque no haga daño.
static func ground_hit(hit: SpellHit) -> void:
	if _inst == null or hit.warmup or hit.recipe == null or hit.minor:
		return
	_inst._on_impacted(hit)
	if hit.by_player:
		ScreenDistortion.react(hit)
		AudioDirector.impact_space(hit)


## Un soplo que no es de un hechizo (el eructo del Tragón): sólo tumba la hierba.
static func gust(pos: Vector3, reach: float, strength: float) -> void:
	if _inst:
		_inst.wave_at(pos, reach, strength)


func _exit_tree() -> void:
	if _inst == self:
		_inst = null
	# Que una escena nueva no herede ondas a medio camino.
	for i: int in WAVES:
		_wave_k[i] = 0.0
	_push_globals()


func _on_impacted(hit: SpellHit) -> void:
	if hit.warmup:
		return
	var k: float = AudioDirector.heaviness(hit)
	# Los de una mano grandes también mueven un poco la hierba de alrededor.
	var small: float = 0.0
	if hit.recipe == null and not hit.minor and not hit.echo:
		small = clampf(hit.tier.crack_radius / 3.0, 0.0, 0.35) * (2.0 if hit.resonant else 1.0)
	var wave: float = maxf(k, small * 0.6)
	if wave >= 0.08:
		wave_at(hit.position, lerpf(8.0, 75.0, wave) * clampf(hit.size, 0.6, 2.0), wave)
	if k >= 0.2 or (hit.resonant and not hit.minor) or small >= 0.25:
		var style: int = ImpactStyle.of(hit)
		var size: float = lerpf(MARK_MIN, MARK_MAX, clampf(maxf(k, small), 0.0, 1.0)) * hit.size
		mark_at(hit.position, hit.normal, style, size)


## Onda que sale de `pos` y corre hasta `reach` m con fuerza `strength` (0..1).
func wave_at(pos: Vector3, reach: float, strength: float) -> void:
	var i: int = _next_wave
	_next_wave = (_next_wave + 1) % WAVES
	_wave_pos[i] = pos
	_wave_reach[i] = reach
	_wave_k[i] = clampf(strength, 0.0, 1.0)
	_wave_age[i] = 0.0
	set_process(true)


## Marca del estilo `style` (`ImpactStyle`) en el suelo bajo un golpe en `pos` (con normal
## `normal`) de `size` m. No hace nada si el golpe queda lejos del suelo o no hay suelo.
func mark_at(pos: Vector3, normal: Vector3, style: int, size: float) -> void:
	var kind: int = _mark_for(style)
	if kind < 0:
		return
	var out := Vector3(normal.x, 0.0, normal.z)
	out = out.normalized() if out.length() > 0.2 else Vector3.ZERO
	# Hacia fuera de la pared del cristal: la mitad de la marca no quedaría debajo.
	var at: Vector3 = pos + out * size * 0.35
	var ground: float = Valley.ground_height(at.x, at.z)
	if pos.y - ground > MARK_MAX_HEIGHT or pos.y < ground - 2.0:
		return
	at.y = ground
	# Encima de otra marca: la refresca (y crece un poco) en vez de apilar.
	for i: int in MARKS:
		if _mark_age[i] >= 0.0 and _decals[i].global_position.distance_to(at) < size * 0.4:
			_mark_age[i] = 0.0
			var grow: float = minf(_decals[i].size.x * 1.1, size * 1.5)
			_decals[i].size = Vector3(grow, _decals[i].size.y, grow)
			_mark_glow[i] = 1.0
			set_process(true)
			return
	var d: Decal = _decals[_next_mark]
	_mark_age[_next_mark] = 0.0
	_mark_glow[_next_mark] = 1.0
	_next_mark = (_next_mark + 1) % MARKS
	var tex: Array = _textures(kind)
	d.texture_albedo = tex[0]
	d.texture_emission = tex[1]
	d.size = Vector3(size, 4.0, size)
	d.global_position = at
	d.global_basis = Basis(Vector3.UP, _rng.randf() * TAU)
	d.modulate = Color(1, 1, 1, 1)
	d.emission_energy = 1.4
	d.visible = true
	set_process(true)


func _process(delta: float) -> void:
	var busy: bool = false
	for i: int in WAVES:
		if _wave_age[i] < 0.0:
			continue
		busy = true
		_wave_age[i] += delta
		if _wave_age[i] >= _wave_reach[i] / WAVE_SPEED + WAVE_SETTLE:
			_wave_age[i] = -1.0
	for i: int in MARKS:
		if _mark_age[i] < 0.0:
			continue
		busy = true
		_mark_age[i] += delta
		var d: Decal = _decals[i]
		var left: float = MARK_SEC - _mark_age[i]
		if left <= 0.0:
			_mark_age[i] = -1.0
			d.visible = false
			continue
		# Las brasas y la magia se enfrían en unos segundos; la marca dura más.
		_mark_glow[i] = maxf(0.0, _mark_glow[i] - delta / 6.0)
		d.emission_energy = 1.4 * _mark_glow[i] * _mark_glow[i]
		d.modulate.a = clampf(left / MARK_FADE, 0.0, 1.0)
	_push_globals()
	if not busy:
		set_process(false)


## Fuerza total de las ondas que corren ahora (lo que reciben las plantas).
func wave_strength() -> float:
	return _wave_sum


func _push_globals() -> void:
	var ks := Vector4.ZERO
	_wave_sum = 0.0
	for i: int in WAVES:
		var v := Vector4(0.0, -1000.0, 0.0, 0.0)
		var k: float = 0.0
		if _wave_age[i] >= 0.0:
			var p: Vector3 = _wave_pos[i]
			var r: float = minf(_wave_age[i] * WAVE_SPEED, _wave_reach[i])
			var arrive: float = _wave_reach[i] / WAVE_SPEED
			# Pierde fuerza al abrirse y se calma después de llegar.
			var travel: float = 1.0 - 0.6 * r / maxf(_wave_reach[i], 0.01)
			var settle: float = 1.0 - clampf((_wave_age[i] - arrive) / WAVE_SETTLE, 0.0, 1.0)
			k = _wave_k[i] * travel * settle * smoothstep(0.0, 0.06, _wave_age[i])
			v = Vector4(p.x, p.y, p.z, r)
		ks[i] = k
		_wave_sum += k
		RenderingServer.global_shader_parameter_set(StringName("world_shock_%d" % i), v)
	RenderingServer.global_shader_parameter_set(&"world_shock_k", ks)


static func _mark_for(style: int) -> int:
	match style:
		ImpactStyle.FIRE:
			return Mark.SCORCH
		ImpactStyle.ICE:
			return Mark.FROST
		ImpactStyle.ROCK:
			return Mark.CRACKS
		ImpactStyle.BOLT:
			return Mark.BOLT
		ImpactStyle.ARCANE:
			return Mark.RUNES
	return -1


## [albedo, emisión] de la marca `kind`, pixel art hecho a mano por código (semilla fija).
static func _textures(kind: int) -> Array:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var albedo := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	var glow := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	albedo.fill(Color(0, 0, 0, 0))
	glow.fill(Color(0, 0, 0, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7100 + kind
	var noise := FastNoiseLite.new()
	noise.seed = 31 + kind
	noise.frequency = 0.045
	match kind:
		Mark.SCORCH:
			_blob(
				albedo, glow, noise, Color("#1e1512"), Color("#4a3522"), 0.46, rng, Color("#ff5a14")
			)
		Mark.FROST:
			_blob(
				albedo, glow, noise, Color("#d7f1ff"), Color("#9fd3f0"), 0.4, rng, Color("#7fe8ff")
			)
			_spikes(albedo, glow, rng, 9, Color("#f2fbff"), Color("#9ff2ff"), 0.48)
		Mark.CRACKS:
			_blob(
				albedo, glow, noise, Color("#2b2421"), Color("#4a3d34"), 0.22, rng, Color(0, 0, 0)
			)
			_spikes(albedo, glow, rng, 7, Color("#231c19"), Color(0, 0, 0), 0.5)
		Mark.BOLT:
			_blob(
				albedo, glow, noise, Color("#1b1824"), Color("#332c3f"), 0.24, rng, Color(0, 0, 0)
			)
			_spikes(albedo, glow, rng, 6, Color("#2a2338"), Color("#b9f4ff"), 0.5)
		Mark.RUNES:
			_rune_ring(albedo, glow, rng)
	var out: Array = [ImageTexture.create_from_image(albedo), ImageTexture.create_from_image(glow)]
	_tex_cache[kind] = out
	return out


## Mancha redonda de borde irregular y tramado (sin degradados: pixel art), más oscura en el
## centro; `ember`: puntos que brillan dentro (negro = ninguno).
static func _blob(
	img: Image,
	glow: Image,
	noise: FastNoiseLite,
	dark: Color,
	edge: Color,
	radius: float,
	rng: RandomNumberGenerator,
	ember: Color
) -> void:
	var bayer: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var lit: bool = ember.r + ember.g + ember.b > 0.0
	var mid: Color = dark.lerp(edge, 0.5)
	for y: int in TEX:
		for x: int in TEX:
			var u: float = (float(x) + 0.5) / TEX - 0.5
			var v: float = (float(y) + 0.5) / TEX - 0.5
			var r: float = sqrt(u * u + v * v) / radius
			r += noise.get_noise_2d(x, y) * 0.3
			if r >= 1.0:
				continue
			var t: float = float(bayer[(y % 4) * 4 + (x % 4)]) / 16.0
			# Borde tramado: cuanto más fuera, menos píxeles (sin degradados: pixel art).
			if r > 0.62 and (r - 0.62) / 0.38 > t:
				continue
			# Tres tonos: centro quemado, medio y el borde chamuscado, más transparente.
			var c: Color = dark
			var a: float = 0.82
			if r > 0.68 + t * 0.12:
				c = edge
				a = 0.5
			elif r > 0.38 + t * 0.12:
				c = mid
				a = 0.68
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
			if lit and r < 0.6 and rng.randf() < 0.012:
				# Brasa: roja oscura de día, brilla naranja mientras se enfría.
				img.set_pixel(x, y, Color(0.35, 0.08, 0.03, 0.9))
				glow.set_pixel(x, y, ember)


## Rayas que salen del centro y se ramifican (grietas, escarcha, quemadura de rayo).
static func _spikes(
	img: Image,
	glow: Image,
	rng: RandomNumberGenerator,
	count: int,
	col: Color,
	glow_col: Color,
	reach: float
) -> void:
	var lit: bool = glow_col.r + glow_col.g + glow_col.b > 0.0
	for s: int in count:
		var a: float = TAU * float(s) / float(count) + rng.randf_range(-0.3, 0.3)
		_walk(img, glow, rng, Vector2(TEX, TEX) * 0.5, a, reach * TEX, col, glow_col, lit, 2)


static func _walk(
	img: Image,
	glow: Image,
	rng: RandomNumberGenerator,
	from: Vector2,
	angle: float,
	length: float,
	col: Color,
	glow_col: Color,
	lit: bool,
	depth: int
) -> void:
	var p: Vector2 = from
	var a: float = angle
	var steps: int = int(length * rng.randf_range(0.55, 1.0))
	for i: int in steps:
		a += rng.randf_range(-0.35, 0.35)
		p += Vector2(cos(a), sin(a))
		var xi: int = int(p.x)
		var yi: int = int(p.y)
		if xi < 0 or yi < 0 or xi >= TEX or yi >= TEX:
			return
		img.set_pixel(xi, yi, Color(col.r, col.g, col.b, 0.95))
		if lit:
			var fade: float = 1.0 - float(i) / float(maxi(steps, 1))
			glow.set_pixel(xi, yi, glow_col * fade)
		if depth > 0 and rng.randf() < 0.06:
			var b: float = a + rng.randf_range(0.5, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			_walk(img, glow, rng, p, b, length * 0.4, col, glow_col, lit, depth - 1)


## Círculo de runas del Arcano: dos aros y glifos sueltos entre ellos, violeta que brilla.
static func _rune_ring(img: Image, glow: Image, rng: RandomNumberGenerator) -> void:
	var c: Color = Color("#5b3f9e")
	var g: Color = Color("#c79bff")
	var center := Vector2(TEX, TEX) * 0.5
	for y: int in TEX:
		for x: int in TEX:
			var r: float = Vector2(x + 0.5, y + 0.5).distance_to(center) / (TEX * 0.5)
			var on: bool = absf(r - 0.86) < 0.025 or absf(r - 0.62) < 0.02
			if not on:
				var a: float = atan2(y - center.y, x - center.x)
				var cell: int = int(floorf((a / TAU + 0.5) * 16.0))
				var u: float = fposmod((a / TAU + 0.5) * 16.0, 1.0)
				var v: float = (r - 0.66) / 0.16
				if v > 0.0 and v < 1.0 and u > 0.25 and u < 0.75:
					var hsh: int = (cell * 7919) % 13
					on = (
						absf(u - 0.5) < 0.07 or (hsh > 5 and absf(u - 0.5 - (v - 0.5) * 0.5) < 0.07)
					)
			if on:
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.85))
				glow.set_pixel(x, y, g)
	# Un puñado de motas sueltas dentro.
	for i: int in 14:
		var p: Vector2 = (
			center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(TEX * 0.06, TEX * 0.28)
		)
		img.set_pixel(int(p.x), int(p.y), Color(g.r, g.g, g.b, 0.9))
		glow.set_pixel(int(p.x), int(p.y), g)
