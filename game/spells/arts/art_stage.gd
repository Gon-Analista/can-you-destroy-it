class_name ArtStage
extends Node3D
## El escenario de las Artes: lo que las pone por encima de cualquier otro hechizo. Mientras dura
## una, el cielo entero cambia (`art_sky.gdshader`) y el valle se oscurece (`art_mood.gdshader`);
## al rematar (`finale`), cámara lenta, cúpula, columnas al cielo una tras otra, trozos enormes de
## cristal volando y una lluvia de luz que tarda en apagarse. También parte la pantalla (`split`,
## Corte Dimensional). Sólo se ve: el daño es de cada Arte. Todo es un pool fijo.

## Cielos, en el orden de `mode` del shader.
enum Backdrop { VOID, ECLIPSE, NIGHT, AURORA, STRATA, CYCLONE }

const SKY_SHADER: Shader = preload("res://spells/arts/art_sky.gdshader")
const MOOD_SHADER: Shader = preload("res://spells/arts/art_mood.gdshader")
const SPLIT_SHADER: Shader = preload("res://spells/arts/art_split.gdshader")
const DOME_SHADER: Shader = preload("res://fx/hd/nuke_dome.gdshader")
const RING_SHADER: Shader = preload("res://fx/hd/hd_ring.gdshader")
const PILLAR_SHADER: Shader = preload("res://fx/hd/hd_pillar.gdshader")
const SKY_RADIUS: float = 700.0
## Segundos reales en abrirse y en cerrarse el cielo.
const OPEN_SEC: float = 0.7
const CLOSE_SEC: float = 1.6
const PILLARS: int = 9
const RINGS: int = 3
const CHUNKS: int = 26
const STREAKS: int = 26
const DUSTS: int = 4
## Remate: lo que dura, y la cámara lenta con la que empieza (segundos reales y velocidad).
const FINALE_SEC: float = 2.6
const SLOW_SEC: float = 0.55
const SLOW: float = 0.22
const PILLAR_HEIGHT: float = 220.0
const MAX_LINES: int = 10


class Chunk:
	var mesh: MeshInstance3D
	var at: Vector3
	var vel: Vector3
	var spin: Vector3
	var size: float = 1.0
	var age: float = -1.0


class Streak:
	var mesh: MeshInstance3D
	var from: Vector3
	var to: Vector3
	var age: float = 1.0
	var sec: float = 0.5


var arts: SpellArts
var _sky: MeshInstance3D
var _mood: ColorRect
var _mood_mat: ShaderMaterial
var _split: ColorRect
var _split_mat: ShaderMaterial
var _open: float = 0.0
var _owner_art: SpellArt
var _leaving: float = -1.0
var _clock: float = 0.0
var _flash: float = 0.0
var _dim: float = 0.0
var _depth: float = 0.6
var _dome: MeshInstance3D
var _rings: Array[MeshInstance3D] = []
var _pillars: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _chunks: Array[Chunk] = []
var _streaks: Array[Streak] = []
var _boom: float = -1.0
var _radius: float = 20.0
var _slow: float = -1.0
var _rain_left: float = 0.0
var _rain_next: float = 0.0
var _rain_at: Vector3
var _rain_radius: float = 10.0
var _next_streak: int = 0
var _next_chunk: int = 0
var _dust: Array[GPUParticles3D] = []
var _next_dust: int = 0


func _ready() -> void:
	top_level = true
	_sky = _mesh(SKY_SHADER, -20)
	var ball := SphereMesh.new()
	ball.radius = SKY_RADIUS
	ball.height = SKY_RADIUS * 2.0
	ball.radial_segments = 32
	ball.rings = 16
	_sky.mesh = ball
	_mood_mat = ShaderMaterial.new()
	_mood_mat.shader = MOOD_SHADER
	_mood = _screen(4, _mood_mat, get_viewport())
	_split_mat = ShaderMaterial.new()
	_split_mat.shader = SPLIT_SHADER
	# Encima del valle, la magia y las manos, y debajo del HUD (como SpellCinema).
	_split = _screen(1, _split_mat, get_tree().root)
	_dome = _mesh(DOME_SHADER, 3)
	var shell := SphereMesh.new()
	shell.radial_segments = 40
	shell.rings = 20
	shell.radius = 1.0
	shell.height = 2.0
	_dome.mesh = shell
	for i: int in RINGS:
		var ring: MeshInstance3D = HdFx.quad(RING_SHADER, 2.0, 5)
		ring.top_level = true
		ring.visible = false
		ring.extra_cull_margin = 200.0
		SpellArt.mat(ring).set_shader_parameter(&"cover", 0.7)
		add_child(ring)
		_rings.append(ring)
	for i: int in PILLARS:
		var pillar: MeshInstance3D = _mesh(PILLAR_SHADER, 4)
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		pillar.mesh = q
		SpellArt.mat(pillar).set_shader_parameter(&"fade_bottom", 0.01)
		SpellArt.mat(pillar).set_shader_parameter(&"fade_top", 0.6)
		SpellArt.mat(pillar).set_shader_parameter(&"seed", float(i) * 2.3)
		_pillars.append(pillar)
	_light = OmniLight3D.new()
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	for i: int in CHUNKS:
		var c := Chunk.new()
		c.mesh = MeshInstance3D.new()
		c.mesh.top_level = true
		c.mesh.visible = false
		add_child(c.mesh)
		_chunks.append(c)
	for i: int in STREAKS:
		var s := Streak.new()
		s.mesh = SpellArt.ribbon(2, 6)
		SpellArt.mat(s.mesh).set_shader_parameter(&"seed", float(i))
		add_child(s.mesh)
		_streaks.append(s)
	for i: int in DUSTS:
		var dust: GPUParticles3D = HdFx.smoke(22, 6.0, Color(0.72, 0.8, 0.92))
		dust.lifetime = 2.2
		dust.top_level = true
		add_child(dust)
		_dust.append(dust)
	set_process(false)


func _mesh(shader: Shader, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = priority
	mi.material_override = m
	mi.layers = MagicLayer.MAGIC_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 300.0
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


func _screen(at_layer: int, material_to_use: ShaderMaterial, view: Viewport) -> ColorRect:
	var canvas := CanvasLayer.new()
	canvas.layer = at_layer
	canvas.custom_viewport = view
	add_child(canvas)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.material = material_to_use
	rect.visible = false
	canvas.add_child(rect)
	return rect


# --- El cielo y la luz ---------------------------------------------------------------------------


## `art` toma el escenario: su cielo se abre desde `toward` (global) y el valle se oscurece hasta
## `depth` (0..1). El último que entra manda.
func enter(art: SpellArt, sky: Backdrop, toward: Vector3, depth: float) -> void:
	if _owner_art != art:
		_open = 0.0
	_owner_art = art
	_leaving = -1.0
	_depth = depth
	var m: ShaderMaterial = SpellArt.mat(_sky)
	m.set_shader_parameter(&"mode", int(sky))
	m.set_shader_parameter(&"tinted", 0.0)
	m.set_shader_parameter(&"color", art.tone())
	m.set_shader_parameter(&"hot", art.tone_hot())
	var focus: Vector3 = toward - arts.camera.global_position
	m.set_shader_parameter(&"focus", focus.normalized() if focus.length() > 0.1 else Vector3.UP)
	m.set_shader_parameter(&"whirl", 0.0)
	dim(0.0)
	_mood_mat.set_shader_parameter(&"tint", art.tone().darkened(0.72))
	_sky.visible = true
	_mood.visible = true
	set_process(true)


## El cielo entero gira alrededor de `at` (global) como una galaxia, 0..1 (Cañón Estelar).
func whirl(at: Vector3, amount: float) -> void:
	var m: ShaderMaterial = SpellArt.mat(_sky)
	m.set_shader_parameter(&"focus", (at - arts.camera.global_position).normalized())
	m.set_shader_parameter(&"whirl", amount)


## Apaga el cielo y el valle, 0..1 (el silencio de antes del Cañón Estelar).
func dim(amount: float) -> void:
	_dim = amount
	SpellArt.mat(_sky).set_shader_parameter(&"dim", amount)


## Un fogonazo del cielo entero.
func flare(amount: float) -> void:
	_flash = maxf(_flash, amount)


## `art` cambia de color en plena faena: tiñe el cielo y el valle con `color`, `k` (0..1) lo teñido.
func tint(art: SpellArt, color: Color, hot: Color, k: float) -> void:
	if _owner_art != art:
		return
	var m: ShaderMaterial = SpellArt.mat(_sky)
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"hot", hot)
	m.set_shader_parameter(&"tinted", k)
	_mood_mat.set_shader_parameter(&"tint", color.darkened(0.72))


## `art` suelta el escenario dentro de `delay` s (si nadie se lo ha quitado).
func leave(art: SpellArt, delay: float = 0.0) -> void:
	if _owner_art == art:
		_leaving = maxf(delay, 0.001)


## Gira la tormenta del cielo (`Backdrop.CYCLONE`) hasta `angle` rad.
func turn_sky(angle: float) -> void:
	SpellArt.mat(_sky).set_shader_parameter(&"turn", angle)


## Qué parte del cielo está tapada (tests).
func openness() -> float:
	return _open


func _light_sky(dt: float) -> void:
	if _leaving >= 0.0:
		_leaving -= dt
		if _leaving <= 0.0:
			_leaving = 0.0
	var closing: bool = _leaving == 0.0 or _owner_art == null
	_open = move_toward(_open, 0.0 if closing else 1.0, dt / (CLOSE_SEC if closing else OPEN_SEC))
	_flash = maxf(0.0, _flash - dt * 1.3)
	_sky.visible = _open > 0.0
	_mood.visible = _open > 0.0
	# Las llamas de las manos se recogen: la luz de la escena es la del Arte.
	if arts.hands:
		arts.hands.hush = _open
	if _open <= 0.0:
		_owner_art = null
		return
	_sky.global_position = arts.camera.global_position
	var m: ShaderMaterial = SpellArt.mat(_sky)
	m.set_shader_parameter(&"amount", 1.0 - pow(1.0 - _open, 2.0))
	m.set_shader_parameter(&"flash", _flash * HdFx.flash_scale)
	m.set_shader_parameter(&"clock", _clock)
	_mood_mat.set_shader_parameter(
		&"amount", _open * lerpf(_depth, 0.97, _dim) * (1.0 - 0.8 * minf(_flash, 1.0))
	)


# --- La pantalla partida --------------------------------------------------------------------------


## Parte la pantalla por `lines` (cada una, punto y dirección en 0..1 de pantalla). `slide`, `gap`:
## en altos de pantalla; `ink` 0..1 le quita el color. Con `slide` y `gap` a 0 se quita.
func split(lines: PackedVector4Array, slide: float, gap: float, ink: float, color: Color) -> void:
	var on: bool = not lines.is_empty() and (slide > 0.0 or gap > 0.0 or ink > 0.0)
	_split.visible = on
	if not on:
		return
	var size: Vector2 = _split.get_viewport_rect().size
	var aspect: float = size.x / maxf(size.y, 1.0)
	var full: PackedVector4Array = PackedVector4Array()
	full.resize(MAX_LINES)
	var n: int = mini(lines.size(), MAX_LINES)
	for i: int in n:
		var d := Vector2(lines[i].z * aspect, lines[i].w).normalized()
		full[i] = Vector4(lines[i].x * aspect, lines[i].y, d.x, d.y)
	_split_mat.set_shader_parameter(&"lines", full)
	_split_mat.set_shader_parameter(&"count", n)
	_split_mat.set_shader_parameter(&"aspect", aspect)
	_split_mat.set_shader_parameter(&"slide", slide)
	_split_mat.set_shader_parameter(&"gap", gap)
	_split_mat.set_shader_parameter(&"ink", ink * HdFx.flash_scale)
	_split_mat.set_shader_parameter(&"color", color)


# --- El remate ------------------------------------------------------------------------------------


## Radio (m) del remate de un Arte de nivel `level`.
static func finale_radius(level: int) -> float:
	return lerpf(22.0, 50.0, float(level - 1) / 14.0)


## El golpe final de `art` en `at`, sobre una cara que mira a `normal`: `power` 0..1 lo encoge (un
## sol a medio hacer).
func finale(art: SpellArt, at: Vector3, normal: Vector3, power: float = 1.0) -> void:
	var color: Color = art.tone()
	var hot: Color = art.tone_hot()
	_radius = finale_radius(art.level) * lerpf(0.5, 1.0, power)
	_boom = 0.0
	_flash = 1.0
	_dome.global_position = at
	SpellArt.mat(_dome).set_shader_parameter(&"seed", randf() * 10.0)
	for mi: MeshInstance3D in [_dome] + _rings + _pillars:
		SpellArt.mat(mi).set_shader_parameter(&"color", color)
	SpellArt.mat(_dome).set_shader_parameter(&"hot", hot)
	for i: int in RINGS:
		_rings[i].global_position = at + normal * float(i) * 2.0
		SpellArt.mat(_rings[i]).set_shader_parameter(&"seed", randf() * 10.0)
	# Las columnas salen en abanico a los lados del golpe, de dentro afuera.
	var side: Vector3 = arts.camera.global_basis.x
	side.y = 0.0
	side = side.normalized()
	for i: int in PILLARS:
		var k: float = float((i + 1) >> 1) / float(PILLARS >> 1)
		var x: float = k * _radius * 1.5 * (1.0 if i % 2 == 0 else -1.0)
		var base: Vector3 = at + side * x + normal * randf_range(0.0, 5.0)
		_pillars[i].global_position = base + Vector3.UP * PILLAR_HEIGHT * 0.45
		SpellArt.mat(_pillars[i]).set_shader_parameter(&"color_hot", hot)
	_light.global_position = at + normal * 5.0
	_light.light_color = color
	_light.omni_range = _radius * 2.6
	_light.visible = true
	_throw_chunks(at, normal, art.level)
	ScreenDistortion.shock(at, _radius * 1.8, 1.0, 1.2)
	arts.shake(1.0)
	if arts.camera is CameraRig:
		(arts.camera as CameraRig).punch_fov(-6.0)
	# Con otro Arte parando el tiempo no se toca: es suyo.
	if arts.active() == null:
		_slow = SLOW_SEC
		HitStop.set_world(SLOW)
	set_process(true)


## Trozos enormes del cristal que salen por delante, giran y caen al valle.
func _throw_chunks(at: Vector3, normal: Vector3, level: int) -> void:
	var shards := get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	var crystal: MotherCrystal = arts.crystal()
	if shards == null or crystal == null:
		return
	var toward: Vector3 = (arts.camera.global_position - at).normalized()
	var out: Vector3 = (normal + toward * 0.6 + Vector3.UP * 0.7).normalized()
	for i: int in CHUNKS:
		var c: Chunk = _chunks[i]
		c.mesh.mesh = shards.debris_mesh(i)
		c.mesh.material_override = shards.debris_material(crystal.hit_layer())
		var spread := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1))
		c.at = at + spread * _radius * 0.25 + out * 2.0
		c.vel = (out + spread * 0.85) * randf_range(14.0, 34.0)
		c.spin = Vector3(randf(), randf(), randf()).normalized()
		c.size = randf_range(0.45, 1.6) * lerpf(1.0, 1.8, float(level) / 15.0)
		c.age = 0.0
		c.mesh.visible = true


## Un golpe que no es el remate pero se tiene que notar: `count` trozos de cristal de hasta `size` m
## salen despedidos de `at`.
func chip(at: Vector3, normal: Vector3, count: int, size: float) -> void:
	var shards := get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	var crystal: MotherCrystal = arts.crystal()
	if shards == null or crystal == null:
		return
	for i: int in count:
		var c: Chunk = _chunks[_next_chunk]
		c.mesh.mesh = shards.debris_mesh(_next_chunk)
		c.mesh.material_override = shards.debris_material(crystal.hit_layer())
		_next_chunk = (_next_chunk + 1) % CHUNKS
		var spread := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1))
		c.at = at + normal * 2.0 + spread * size
		c.vel = (normal + spread * 0.8 + Vector3.UP * 0.4) * randf_range(12.0, 30.0)
		c.spin = Vector3(randf(), randf(), randf()).normalized()
		c.size = size * randf_range(0.35, 1.0)
		c.age = 0.0
		c.mesh.visible = true
	set_process(true)


## Una pieza de cristal de `radius` m se rompe contra el suelo en `at`: polvo a ras de tierra y
## cascotes pesados que apenas saltan. Ni luces ni cúpula: es piedra que cae, no una explosión.
func crumble(at: Vector3, radius: float, layer: int) -> void:
	var shards := get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	if shards:
		for i: int in clampi(roundi(radius * 0.7), 4, 11):
			var c: Chunk = _chunks[_next_chunk]
			c.mesh.mesh = shards.debris_mesh(_next_chunk)
			c.mesh.material_override = shards.debris_material(layer)
			_next_chunk = (_next_chunk + 1) % CHUNKS
			var out := Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1))
			c.at = at + out * radius * 0.6 + Vector3.UP * randf_range(0.2, 0.9) * radius
			c.vel = out * radius * 0.7 + Vector3.UP * randf_range(1.0, 5.0)
			c.spin = Vector3(randf(), randf(), randf()).normalized()
			c.size = clampf(radius * randf_range(0.08, 0.22), 0.3, 4.0)
			c.age = 0.0
			c.mesh.visible = true
	var dust: GPUParticles3D = _dust[_next_dust]
	_next_dust = (_next_dust + 1) % DUSTS
	dust.global_position = at + Vector3.UP * radius * 0.2
	HdFx.set_smoke_size(dust, clampf(radius * 1.1, 2.5, 16.0))
	var pm: ParticleProcessMaterial = dust.process_material
	pm.emission_sphere_radius = radius * 0.8
	pm.initial_velocity_max = 2.0 + radius * 0.4
	dust.restart()
	dust.emitting = true
	set_process(true)


## Lluvia de luz sobre un círculo de `radius` m alrededor de `at` durante `sec` s: estrellas
## fugaces, brasas o hielo, según los colores del Arte.
func rain(art: SpellArt, at: Vector3, radius: float, sec: float) -> void:
	_rain_at = at
	_rain_radius = radius
	_rain_left = sec
	_rain_next = 0.0
	for s: Streak in _streaks:
		SpellArt.mat(s.mesh).set_shader_parameter(&"color", art.tone())
		SpellArt.mat(s.mesh).set_shader_parameter(&"hot", art.tone_hot())
	set_process(true)


func _process(delta: float) -> void:
	var dt: float = HitStop.real(delta)
	_clock += dt
	if _slow >= 0.0:
		_slow -= dt
		if arts.active() != null:
			_slow = -1.0  # otro Arte ha empezado: el tiempo ya es cosa suya
		elif _slow < 0.0:
			HitStop.set_world(1.0)
	_light_sky(dt)
	if _boom >= 0.0:
		# En plena cámara lenta el estallido se abre a buen paso: es lo que hay que ver.
		_boom += maxf(delta, dt * 0.4)
		_animate_finale()
	var falling: bool = _move_chunks(delta)
	var raining: bool = _move_rain(delta)
	if _open <= 0.0 and _boom < 0.0 and _slow < 0.0 and not falling and not raining:
		set_process(false)


func _animate_finale() -> void:
	var flash: float = HdFx.flash_scale
	var k: float = clampf(_boom / 1.3, 0.0, 1.0)
	_dome.visible = k < 1.0
	_dome.scale = Vector3.ONE * _radius * maxf(1.0 - pow(1.0 - k, 4.0), 0.02)
	SpellArt.mat(_dome).set_shader_parameter(&"gone", smoothstep(0.25, 1.0, k))
	SpellArt.mat(_dome).set_shader_parameter(&"energy", lerpf(1.1, 0.7, k) * lerpf(0.6, 1.0, flash))
	for i: int in RINGS:
		var rk: float = clampf((_boom - 0.16 * float(i)) / 1.1, 0.0, 1.0)
		_rings[i].visible = rk > 0.0 and rk < 1.0
		_rings[i].scale = Vector3.ONE * _radius * (1.5 + 0.7 * float(i))
		SpellArt.mat(_rings[i]).set_shader_parameter(&"progress", rk)
		SpellArt.mat(_rings[i]).set_shader_parameter(&"intensity", 1.8 * flash)
	for i: int in PILLARS:
		var late: float = 0.09 * float((i + 1) >> 1)
		var pk: float = clampf((_boom - late) / 1.25, 0.0, 1.0)
		_pillars[i].visible = pk > 0.0 and pk < 1.0
		var w: float = _radius * (0.42 if i == 0 else 0.17)
		w *= smoothstep(0.0, 0.08, pk) * (1.0 - pow(pk, 2.0))
		_pillars[i].scale = Vector3(maxf(w, 0.01), PILLAR_HEIGHT, 1.0)
		SpellArt.mat(_pillars[i]).set_shader_parameter(&"intensity", 1.2 * (1.0 - pk) * flash)
	_light.light_energy = 10.0 * pow(1.0 - clampf(_boom / 2.0, 0.0, 1.0), 2.0) * flash
	if _boom >= FINALE_SEC:
		_boom = -1.0
		_light.visible = false


func _move_chunks(delta: float) -> bool:
	var any: bool = false
	for c: Chunk in _chunks:
		if c.age < 0.0:
			continue
		any = true
		c.age += delta
		c.vel.y -= 16.0 * delta
		c.at += c.vel * delta
		var ground: float = Valley.ground_height(c.at.x, c.at.z)
		if c.at.y < ground + c.size * 0.3 and c.vel.y < 0.0:
			# Rebota una vez, pesado, y se va encogiendo.
			c.at.y = ground + c.size * 0.3
			c.vel = Vector3(c.vel.x * 0.4, absf(c.vel.y) * 0.22, c.vel.z * 0.4)
		# El que se te echa encima se deshace antes de taparte la vista.
		var near: float = arts.camera.global_position.distance_to(c.at)
		var s: float = c.size * (1.0 - smoothstep(2.6, 3.6, c.age)) * smoothstep(10.0, 34.0, near)
		if s <= 0.01:
			c.age = -1.0
			c.mesh.visible = false
			continue
		c.mesh.global_transform = Transform3D(
			Basis(c.spin, c.age * 3.0).scaled(Vector3.ONE * s), c.at
		)
	return any


func _move_rain(delta: float) -> bool:
	_rain_left -= delta
	_rain_next -= delta
	while _rain_left > 0.0 and _rain_next <= 0.0:
		_rain_next += 0.045
		var s: Streak = _streaks[_next_streak]
		_next_streak = (_next_streak + 1) % STREAKS
		var a: float = randf() * TAU
		var flat := Vector3(cos(a), 0.0, sin(a)) * sqrt(randf()) * _rain_radius
		s.to = _rain_at + flat
		s.from = s.to + Vector3(18.0, 75.0, -10.0) + flat * 0.3
		s.age = 0.0
		s.sec = randf_range(0.35, 0.55)
	var any: bool = _rain_left > 0.0
	var eye: Vector3 = arts.camera.global_position
	for s: Streak in _streaks:
		if s.age >= s.sec:
			s.mesh.visible = false
			continue
		any = true
		s.age += delta
		var k: float = minf(s.age / s.sec, 1.0)
		var head: Vector3 = s.from.lerp(s.to, k)
		var tail: Vector3 = s.from.lerp(s.to, maxf(0.0, k - 0.28))
		SpellArt.draw_ribbon(
			s.mesh,
			PackedVector3Array([tail, tail.lerp(head, 0.5), tail.lerp(head, 0.85), head]),
			0.1 + 0.006 * eye.distance_to(head),
			eye
		)
		SpellArt.mat(s.mesh).set_shader_parameter(&"clock", _clock)
		SpellArt.mat(s.mesh).set_shader_parameter(&"energy", 1.2)
		s.mesh.visible = true
	return any


func _exit_tree() -> void:
	if _slow >= 0.0:
		HitStop.set_world(1.0)


func warm_up(at: Vector3) -> void:
	for mi: MeshInstance3D in [_dome, _rings[0], _pillars[0]]:
		mi.global_position = at
		mi.scale = Vector3.ONE * 0.5
		mi.visible = true
	SpellArt.draw_ribbon(
		_streaks[0].mesh, PackedVector3Array([at, at + Vector3.UP]), 0.1, at + Vector3.BACK * 5.0
	)
	_streaks[0].mesh.visible = true
	_dust[0].global_position = at
	_dust[0].restart()
	_dust[0].emitting = true
	_sky.global_position = arts.camera.global_position
	SpellArt.mat(_sky).set_shader_parameter(&"amount", 0.01)
	_mood_mat.set_shader_parameter(&"amount", 0.0)
	_sky.visible = true
	_mood.visible = true
	_split_mat.set_shader_parameter(&"count", 0)
	_split.visible = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			_split.visible = false
			_streaks[0].mesh.visible = false
			if _open <= 0.0:
				_sky.visible = false
				_mood.visible = false
			if _boom < 0.0:
				for mi: MeshInstance3D in [_dome, _rings[0], _pillars[0]]:
					mi.visible = false
	)
