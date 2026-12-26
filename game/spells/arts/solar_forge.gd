class_name SolarForge
extends SpellArt
## Cruel Sun (Chispa): en lo alto, sobre el sitio al que miras, sale una chispa y espera, sin prisa
## y sin gastar tiempo, a que aprietes los dos clics. Entonces nace un sol y le das forma. Clic
## izquierdo mantenido: lo alimenta y crece. Clic derecho mantenido: lo comprime, hierve con más
## vetas de fuego y pega más; siempre con su color de sol. Los dos a la vez: crece sin parar, con un
## latido en cada cuarto. Al soltarlo (tecla, tiempo o ya perfecto) baja él solo, despacio y cada
## vez más deprisa, mientras tú sigues lanzando; se hunde en el cristal fundiéndolo y estalla. Del
## cráter saltan entonces ocho llamaradas en arco que caen alrededor y vuelven a golpear.

enum Phase { NONE, SPARK, FORGE, FALL, SINK, BLAZE }

const SUN_SHADER: Shader = preload("res://spells/arts/art_sun.gdshader")
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const FORGE_LOOP: AudioStream = preload("res://audio/sfx/amb_sun_forge_loop.ogg")
const BIRTH_SFX: AudioStream = preload("res://audio/sfx/sfx_sun_birth_01.ogg")
const FALL_SFX: AudioStream = preload("res://audio/sfx/sfx_sun_fall_01.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_sun_burst_01.ogg")
## Un anillo por cada cuarto de sol, cada vez más hondo.
const RING_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_charge_supernova_ring_01.ogg"),
	preload("res://audio/sfx/sfx_charge_supernova_ring_02.ogg"),
	preload("res://audio/sfx/sfx_charge_supernova_ring_03.ogg"),
	preload("res://audio/sfx/sfx_charge_supernova_ring_05.ogg"),
]
const ORB: SpellVisualDef = preload("res://data/spells/vfx_supernova.tres")
## Segundos de clic para llenarlo y para comprimirlo del todo.
const GROW_SEC: float = 5.0
const PRESS_SEC: float = 5.0
## Segundos que se queda arriba, ya perfecto, antes de caer solo.
const ADMIRE_SEC: float = 0.7
## Bajada: segundos según la altura y profundidad (radios) a la que se hunde, fundiendo.
const FALL_SEC: float = 2.1
const SINK_SEC: float = 0.75
const SINK_TICKS: int = 5
## Reparto del daño: fundiéndose, el estallido, el cráter y, a partes iguales, las llamaradas.
const MELT_SHARE: float = 0.12
const BOOM_SHARE: float = 0.36
const CRATER_SHARE: float = 0.24
const BLAZE_SHARE: float = 0.28
## El cráter: todo lo que tapaba el sol se viene abajo, a bocados por dos coronas (parte del radio
## que se ve y bocados de cada una). Uno por fotograma, para que no se note el tirón.
const CRATER: Array[Vector2] = [Vector2(0.45, 4.0), Vector2(0.85, 7.0)]
## Llamaradas del estallido: segundos hasta la primera, entre una y otra, de vuelo y de apagarse.
const BLAZE_FIRST: float = 0.3
const BLAZE_EVERY: float = 0.14
const BLAZE_FLY: float = 0.5
const BLAZE_FADE: float = 0.55
## Desde este nivel (los de las bombas) hay una segunda oleada, que cae más lejos.
const BLAZE_TWICE_LEVEL: int = 13
const BLAZE_FAR: float = 1.35
## Hasta dónde llegan, en radios del sol, y con cuánto se conforman si ahí ya no hay cristal.
const BLAZE_REACH := Vector2(1.7, 2.9)
const BLAZE_FITS: Array[float] = [1.0, 0.75, 0.5, 0.3, 0.12]
const BLAZE_SFX: AudioStream = preload("res://audio/sfx/sfx_sun_begin_01.ogg")
## Daño sin alimentar ni comprimir y lo que suma cada cosa (llena, 1).
const RAW: float = 0.2
## Lo que se ve de más respecto al radio con el que golpea; discos de plasma y llamaradas.
const SHOW: float = 1.65
## Tamaño que se ve al nacer y ya perfecto (veces `SHOW`), qué parte de lo que crece es de
## alimentarlo (el resto, de comprimirlo) y lo que se hincha al caer. El golpe no depende de esto.
const GROWTH := Vector2(0.16, 1.75)
const GROWTH_FED: float = 0.72
const SWELL: float = 1.4
## Tope: radio máximo respecto a la distancia al mago (que no se lo trague).
const LOOM: float = 0.45
const DISCS: int = 3
const FLARES: int = 8
const DISC_SHADER: Shader = preload("res://spells/arts/art_disc.gdshader")
## La chispa que espera: su tamaño (parte de la distancia al mago) y cada cuánto chisporrotea (s).
const SPARK_SIZE: float = 0.011
const SPARK_EVERY: float = 1.5
const SPARK_SFX: AudioStream = preload("res://audio/sfx/sfx_spark_ready_01.ogg")
# i18n
const SPARK_GUIDE: String = "MANTÉN LOS DOS CLICS PARA ENCENDER EL SOL · Z LO GUARDA"
# i18n
const GAUGE_NAMES: PackedStringArray = ["TAMAÑO", "FUERZA"]
const MASS_WORTH: float = 0.45
const PRESS_WORTH: float = 0.35

var mass: float = 0.0
var density: float = 0.0
var phase: Phase = Phase.NONE
var _feeding: bool = false
var _pressing: bool = false
var _sun: MeshInstance3D
var _mat: ShaderMaterial
var _corona: MeshInstance3D
var _rays: MeshInstance3D
var _discs: Array[MeshInstance3D] = []
var _flares: Array[MeshInstance3D] = []
var _tail: MeshInstance3D
var _embers: GPUParticles3D
var _inflow: GPUParticles3D
var _loop: AudioStreamPlayer
var _clock: float = 0.0
var _pulse: float = 0.0
## Cuartos de sol ya hechos y segundos que lleva perfecto.
var _quarters: int = 0
var _perfect: float = 0.0
var _age: float = 0.0
var _ticks: int = 0
var _shown_radius: float = 0.1
var _pos: Vector3
var _from: Vector3
var _target: Vector3
var _normal: Vector3 = Vector3.UP
var _collider: Object
## Dónde cae cada llamarada (`position`, `normal`, `collider`) y cuántas han caído.
var _landings: Array[Dictionary] = []
var _landed: int = 0
var _bites: Array[Dictionary] = []


func _ready() -> void:
	top_level = true
	_sun = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	_sun.mesh = ball
	_mat = ShaderMaterial.new()
	_mat.shader = SUN_SHADER
	_mat.render_priority = 4
	_mat.set_shader_parameter(&"color", def.color)
	_mat.set_shader_parameter(&"hot", def.hot)
	_sun.material_override = _mat
	_sun.layers = MagicLayer.MAGIC_LAYER
	_sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sun)
	_corona = HdFx.quad(GLOW_SHADER, 2.0, 2)
	_rays = HdFx.quad(GLOW_SHADER, 2.0, 3)
	for q: MeshInstance3D in [_corona, _rays]:
		add_child(q)
		(q.material_override as ShaderMaterial).set_shader_parameter(&"color", def.color)
	(_corona.material_override as ShaderMaterial).set_shader_parameter(&"cover", 0.8)
	(_corona.material_override as ShaderMaterial).set_shader_parameter(&"falloff", 1.7)
	(_rays.material_override as ShaderMaterial).set_shader_parameter(&"rays", 0.8)
	(_rays.material_override as ShaderMaterial).set_shader_parameter(&"ray_count", 9.0)
	(_rays.material_override as ShaderMaterial).set_shader_parameter(&"falloff", 3.0)
	for i: int in DISCS:
		var disc := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 2.0)
		disc.mesh = q
		var dm := ShaderMaterial.new()
		dm.shader = DISC_SHADER
		dm.render_priority = 5
		dm.set_shader_parameter(&"color", def.color)
		dm.set_shader_parameter(&"hot", def.hot)
		dm.set_shader_parameter(&"seed", float(i) * 2.1)
		dm.set_shader_parameter(&"inner", 0.62 + 0.08 * float(i))
		disc.material_override = dm
		disc.layers = MagicLayer.MAGIC_LAYER
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(disc)
		_discs.append(disc)
	for i: int in FLARES:
		var flare: MeshInstance3D = SpellArt.ribbon(1, 5)
		SpellArt.mat(flare).set_shader_parameter(&"seed", float(i) * 1.9)
		_flares.append(flare)
	_tail = SpellArt.ribbon(1, 3)
	for mi: MeshInstance3D in _flares + [_tail]:
		SpellArt.mat(mi).set_shader_parameter(&"color", def.color)
		SpellArt.mat(mi).set_shader_parameter(&"hot", def.hot)
		add_child(mi)
	var cols := PackedColorArray(
		[Color(2.4, 1.9, 1.0), Color(2.0, 0.8, 0.2), Color(1.0, 0.2, 0.05)]
	)
	_embers = HdFx.embers(160, 0.55, cols)
	_embers.lifetime = 1.3
	_inflow = HdFx.embers(140, 0.4, cols)
	_inflow.lifetime = 0.55
	var pm: ParticleProcessMaterial = _inflow.process_material
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	pm.gravity = Vector3.ZERO
	for p: GPUParticles3D in [_embers, _inflow]:
		p.emitting = false
		add_child(p)
	_loop = AudioStreamPlayer.new()
	_loop.bus = &"SFX"
	_loop.stream = FORGE_LOOP
	add_child(_loop)
	visible = false
	set_process(false)


## Radio (m) que tendría a tope sin comprimir, y el de ahora.
func full_radius() -> float:
	return def.amount(level)


func radius() -> float:
	return full_radius() * lerpf(0.28, 1.0, mass) * lerpf(1.0, 0.62, density)


## Radio con el que se ve: nace como una brasa y acaba tapando el cielo.
func show_radius() -> float:
	var grown: float = lerpf(density, mass, GROWTH_FED)
	var r: float = full_radius() * SHOW * lerpf(GROWTH.x, GROWTH.y, grown)
	if phase == Phase.FALL:
		r *= lerpf(1.0, SWELL, clampf(_age / FALL_SEC, 0.0, 1.0))
	elif phase == Phase.SINK:
		r *= SWELL
	return minf(r, arts.camera.global_position.distance_to(_pos) * LOOM)


## Lo bien hecho que está (0..1): el daño que hará.
func quality() -> float:
	return RAW + MASS_WORTH * mass + PRESS_WORTH * density


func needs_view() -> bool:
	return true


## Lo crecido y lo comprimido para el HUD (-1: aún es una chispa).
func gauges() -> Vector2:
	return Vector2(mass, density) if phase == Phase.FORGE else Vector2(-1.0, -1.0)


## Qué hace cada clic, sin traducir, y cuáles están apretados.
func gauge_names() -> PackedStringArray:
	return GAUGE_NAMES


func clicks() -> Array[bool]:
	return [_feeding, _pressing]


func is_waiting() -> bool:
	return phase == Phase.SPARK


func guide() -> String:
	return SPARK_GUIDE if phase == Phase.SPARK else def.how


func begin() -> bool:
	if phase != Phase.NONE:
		return false  # el anterior aún está bajando
	var a: Dictionary = arts.aim()
	_track(a)
	mass = 0.0
	density = 0.0
	# Quien ya los tenía apretados (lanzando) no tiene que soltarlos.
	_feeding = Input.is_action_pressed(&"cast_left")
	_pressing = Input.is_action_pressed(&"cast_right")
	_shown_radius = 0.05
	_pulse = 0.0
	_quarters = 0
	_perfect = 0.0
	_pos = _high_point()
	phase = Phase.SPARK
	_age = 0.0
	visible = true
	_embers.restart()
	_embers.emitting = true
	_embers.amount_ratio = 0.12
	AudioDirector.play_sfx(SPARK_SFX, -6.0, 0.8)
	if arts.hands:
		arts.hands.begin_combine(ORB)
	set_process(true)
	return true


## Los dos clics: la chispa prende y nace el sol, con su cielo.
func _ignite() -> void:
	phase = Phase.FORGE
	_age = 0.0
	_pulse = 1.5
	_embers.amount_ratio = 1.0
	_inflow.restart()
	_inflow.emitting = true
	arts.stage.enter(self, ArtStage.Backdrop.ECLIPSE, _pos, 0.62)
	arts.stage.flare(0.5)
	ScreenDistortion.shock(_pos, full_radius() * SHOW * 2.0, 0.5, 0.6)
	arts.shake(0.35)
	_loop.volume_db = -10.0
	_loop.play()
	AudioDirector.play_sfx(def.begin_sfx, 0.0, 1.0, AudioDirector.VALLEY_BUS)
	AudioDirector.play_sfx(BIRTH_SFX, -2.0)


## El sol sigue a la mirada mientras se forja: siempre sobre lo que se apunta.
func _track(a: Dictionary) -> void:
	if a["collider"] == null:
		var sky: Vector3 = a["position"]
		a = arts.landing(sky)  # mirando al cielo: caerá en lo que haya debajo
	_target = a["position"]
	_normal = a["normal"]
	_collider = a["collider"]


## Altura a la que se forja: lo bastante cerca de la mirada para verlo sin dejar de apuntar.
func _high_point() -> Vector3:
	var eye: Vector3 = arts.camera.global_position
	var far: float = eye.distance_to(_target)
	var up: float = clampf(far * 0.17, 9.0, 26.0) + full_radius() * 0.35
	# Cuanto más grande, más lejos del cristal: si no, medio sol quedaría metido en la pared.
	var ahead: float = minf(far * 0.42, 12.0 + _shown_radius)
	var back: Vector3 = (eye - _target).normalized() * ahead
	return _target + Vector3.UP * up + Vector3(back.x, 0.0, back.z)


func input(event: InputEvent) -> bool:
	if event.is_action(&"cast_left"):
		feed(event.is_pressed())
		return true
	if event.is_action(&"cast_right"):
		press(event.is_pressed())
		return true
	return false


func feed(on: bool) -> void:
	_feeding = on


func press(on: bool) -> void:
	_pressing = on


func channel(dt: float) -> bool:
	_track(arts.aim())
	_pos = _pos.lerp(_high_point(), 1.0 - exp(-dt * 3.0))
	if phase == Phase.SPARK:
		if not (_feeding and _pressing):
			return true
		_ignite()
	var was: float = mass + density
	if _feeding:
		mass = minf(1.0, mass + dt / GROW_SEC)
	if _pressing:
		# Sólo se comprime lo que ya hay.
		density = minf(mass, density + dt / PRESS_SEC)
	var grew: bool = mass + density > was
	_pulse = move_toward(_pulse, 0.35 if grew else 0.0, dt * 1.6)
	var quarter: int = floori((mass + density) * 0.5 * float(RING_SFX.size()) + 0.001)
	if quarter > _quarters:
		_quarters = quarter
		_pulse = 1.5
		AudioDirector.play_sfx(RING_SFX[mini(quarter, RING_SFX.size()) - 1], -4.0)
		ScreenDistortion.shock(_pos, _shown_radius * 3.0, 0.35, 0.5)
		arts.shake(0.16 + 0.05 * float(quarter))
	if mass >= 1.0 and density >= 1.0:
		_perfect += dt
	var pm: ParticleProcessMaterial = _inflow.process_material
	_inflow.amount_ratio = 1.0 if grew else 0.15
	pm.emission_sphere_radius = _shown_radius * 1.8
	pm.radial_velocity_min = -_shown_radius * 3.2
	pm.radial_velocity_max = -_shown_radius * 2.4
	_loop.pitch_scale = lerpf(0.7, 1.5, density) * lerpf(0.8, 1.0, mass)
	_loop.volume_db = lerpf(-12.0, -3.0, maxf(mass, density))
	if arts.hands:
		arts.hands.combine_charge = quality()
	arts.shake(dt * (0.3 + 0.6 * density))
	return _perfect < ADMIRE_SEC


func release() -> void:
	phase = Phase.FALL
	_age = 0.0
	_from = _pos
	_inflow.emitting = false
	_feeding = false
	_pressing = false
	if arts.hands:
		arts.hands.release_combine(quality() * 1.6)
	AudioDirector.play_sfx(FALL_SFX, -1.0, lerpf(1.1, 0.85, mass), AudioDirector.VALLEY_BUS)
	AudioDirector.hush_before(FALL_SEC + SINK_SEC, 1.0)
	if arts.circles():
		arts.circles().stamp(
			_target + _normal * 0.4,
			_normal,
			show_radius() * 1.7,
			def.color,
			def.hot,
			FALL_SEC + 0.3,
			3.0
		)


func cancel() -> void:
	phase = Phase.NONE
	arts.stage.leave(self)
	_stop()
	if arts.hands:
		arts.hands.cancel_combine()


func _stop() -> void:
	visible = false
	# Las cintas van por libre (globales): se esconden aparte.
	for mi: MeshInstance3D in _flares + [_tail]:
		mi.visible = false
	_embers.emitting = false
	_inflow.emitting = false
	_loop.stop()
	FireGlow.clear(self)
	set_process(false)


func _process(delta: float) -> void:
	_clock += delta
	_age += delta
	match phase:
		Phase.FALL:
			# Se deja caer: casi quieto al principio y cada vez más deprisa.
			var k: float = clampf(_age / FALL_SEC, 0.0, 1.0)
			_pos = _from.lerp(_target + _normal * radius() * 0.4, pow(k, 2.4))
			_loop.pitch_scale = lerpf(1.0, 0.6, k)
			arts.shake(delta * 0.9 * k)
			if k >= 1.0:
				phase = Phase.SINK
				_age = 0.0
				_ticks = 0
				arts.shake(0.5)
		Phase.SINK:
			_sink()
			if phase == Phase.BLAZE:
				return  # ya no hay sol que enseñar
		Phase.BLAZE:
			_blaze()
			return
	if phase == Phase.SPARK:
		_show_spark()
		return
	_show()
	if phase == Phase.NONE:
		_stop()


## Se hunde en el cristal fundiéndolo a golpes pequeños y revienta dentro.
func _sink() -> void:
	var k: float = clampf(_age / SINK_SEC, 0.0, 1.0)
	_pos = _target + _normal * radius() * lerpf(0.4, -0.7, k)
	_pulse = 0.4 + k
	arts.shake(0.05)
	while _ticks < int(k * float(SINK_TICKS)):
		_ticks += 1
		var side := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		side -= _normal * side.dot(_normal)
		var at: Vector3 = _pos - _normal * radius() * 0.6 + side * radius() * 0.6
		var share: float = quality() * MELT_SHARE / float(SINK_TICKS)
		arts.strike(arts.make_hit(self, at, _normal, share, true), _collider)
	if k < 1.0:
		return
	_begin_blaze()
	var hit: SpellHit = arts.make_hit(
		self, _target - _normal * radius() * 0.5, _normal, quality() * BOOM_SHARE, false
	)
	hit.size = lerpf(1.0, 1.8, mass)
	hit.fx_scale *= lerpf(0.7, 1.2, mass)
	arts.strike(hit, _collider)
	AudioDirector.play_sfx(BOOM_SFX, 1.0, lerpf(1.2, 0.85, mass), AudioDirector.VALLEY_BUS)
	arts.stage.finale(self, _target, _normal, quality() * 1.35)
	arts.stage.rain(self, _target, ArtStage.finale_radius(level) * 1.3, 2.4)
	arts.stage.leave(self, 2.4)


## El sol ya no está: quedan las llamaradas. Se decide ahora dónde caerá cada una.
func _begin_blaze() -> void:
	phase = Phase.BLAZE
	_age = 0.0
	_landed = 0
	_landings.clear()
	_loop.stop()
	_embers.emitting = false
	for mi: MeshInstance3D in _body() + [_tail]:
		mi.visible = false
	_bites.clear()
	for ring: Vector2 in CRATER:
		for k: int in int(ring.y):
			var way := Vector2.from_angle(TAU * float(k) / ring.y + ring.x * 3.0)
			_bites.append(_landing_at(way * _shown_radius * ring.x))
	var waves: int = 2 if level >= BLAZE_TWICE_LEVEL else 1
	for i: int in FLARES * waves:
		# De tres en tres octavos: saltan a un lado y a otro en vez de dar la vuelta en orden.
		var a: float = TAU * float(i * 3) / float(FLARES) + 0.35
		var far: float = full_radius() * (BLAZE_REACH.x if i % 2 == 0 else BLAZE_REACH.y)
		if i >= FLARES:
			a += PI / float(FLARES)
			far *= BLAZE_FAR
		_landings.append(_landing_at(Vector2.from_angle(a) * far))


## El cristal que el mago ve a `off` metros del golpe; si ahí no hay, más cerca. Se mira
## desde el ojo: con el sol en una aguja pequeña, las llamaradas alcanzan el cristal de detrás.
func _landing_at(off: Vector2) -> Dictionary:
	var eye: Vector3 = arts.camera.global_position
	var see: Basis = Basis.looking_at(_target - eye)
	for k: float in BLAZE_FITS:
		var over: Vector3 = _target + (see.x * off.x + see.y * off.y) * k
		var ray: Dictionary = arts.cast_ray(eye, eye + (over - eye).normalized() * 400.0)
		if SpellArts.on_crystal(ray):
			return ray
	return {"position": _target, "normal": _normal, "collider": _collider}


func _body() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = [_sun, _corona, _rays]
	out.append_array(_discs)
	return out


## Las llamaradas saltan del cráter, vuelan en arco y golpean donde caen.
func _blaze() -> void:
	if not _bites.is_empty():
		var bite: Dictionary = _bites.pop_front()
		var at: Vector3 = bite["position"]
		var out_of: Vector3 = bite["normal"]
		arts.dig(self, at, out_of, quality() * CRATER_SHARE / _crater_bites())
	var eye: Vector3 = arts.camera.global_position
	var r: float = full_radius()
	var far: float = eye.distance_to(_target)
	var rise: Vector3 = (_normal * 0.45 + Vector3.UP).normalized()
	for mi: MeshInstance3D in _flares:
		mi.visible = false
	for i: int in _landings.size():
		var t: float = _age - BLAZE_FIRST - BLAZE_EVERY * float(i)
		var fly: float = clampf(t / BLAZE_FLY, 0.0, 1.0)
		var out: float = clampf((t - BLAZE_FLY) / BLAZE_FADE, 0.0, 1.0)
		if t >= BLAZE_FLY and _landed == i:
			_landed += 1
			_blaze_hit(_landings[i])
		if t <= 0.0 or out >= 1.0:
			continue
		var flare: MeshInstance3D = _flares[i % FLARES]
		flare.visible = true
		var to: Vector3 = _landings[i]["position"]
		# Sin acercarse demasiado al mago: el arco taparía la pantalla en vez de verse entero.
		var high: float = minf(maxf(_target.distance_to(to) * 0.75, r * 0.9), far * 0.4)
		var pts := PackedVector3Array()
		for k: int in 19:
			# El arco crece desde el cráter y, ya caído, se recoge detrás de su punta.
			var u: float = lerpf(out, fly, float(k) / 18.0)
			pts.append(_target.lerp(to, u) + rise * high * sin(u * PI))
		SpellArt.draw_ribbon(flare, pts, r * 0.4 * (1.0 - 0.5 * out), eye)
		var m: ShaderMaterial = SpellArt.mat(flare)
		m.set_shader_parameter(&"clock", _clock)
		m.set_shader_parameter(&"fade", 1.0 - out)
		m.set_shader_parameter(&"energy", 1.5)
	var left: float = 1.0 - clampf(_age / _blaze_sec(), 0.0, 1.0)
	FireGlow.put(self, _target + _normal * r, minf(r * 9.0, 140.0), def.color, left)
	if left <= 0.0:
		phase = Phase.NONE
		_stop()


static func _crater_bites() -> float:
	var n: float = 0.0
	for ring: Vector2 in CRATER:
		n += ring.y
	return n


func _blaze_sec() -> float:
	return BLAZE_FIRST + BLAZE_EVERY * float(_landings.size() - 1) + BLAZE_FLY + BLAZE_FADE


func _blaze_hit(at: Dictionary) -> void:
	var share: float = quality() * BLAZE_SHARE / float(_landings.size())
	var spot: Vector3 = at["position"]
	var normal: Vector3 = at["normal"]
	var collider: Object = at["collider"]
	if not is_instance_valid(collider):
		collider = arts.crystal()
	arts.strike(arts.make_hit(self, spot, normal, share, true), collider)
	AudioDirector.play_sfx(
		BLAZE_SFX, -7.0, 0.8 + 0.06 * float(mini(_landed, FLARES)), AudioDirector.VALLEY_BUS
	)
	arts.shake(0.16)


## La chispa: un punto de fuego que tiembla y, cada poco, chisporrotea.
func _show_spark() -> void:
	if _age >= SPARK_EVERY:
		_age = 0.0
		_pulse = 1.0
		AudioDirector.play_sfx(SPARK_SFX, -16.0, randf_range(0.9, 1.15))
	_pulse = move_toward(_pulse, 0.0, get_process_delta_time() * 2.5)
	for mi: MeshInstance3D in _body() + _flares + [_tail]:
		mi.visible = false
	var far: float = arts.camera.global_position.distance_to(_pos)
	var tremble: float = 0.85 + 0.15 * sin(_clock * 23.0) * sin(_clock * 7.0)
	_shown_radius = far * SPARK_SIZE * tremble
	# Un clic ya apretado la aviva.
	var warm: float = 0.35 if _feeding or _pressing else 0.0
	for q: MeshInstance3D in [_corona, _rays]:
		q.visible = true
		q.global_position = _pos
		(q.material_override as ShaderMaterial).set_shader_parameter(&"color", def.color)
		(q.material_override as ShaderMaterial).set_shader_parameter(
			&"intensity", (1.6 + warm + _pulse) * HdFx.flash_scale
		)
	_corona.scale = Vector3.ONE * _shown_radius * (2.0 + 2.0 * warm + 0.6 * _pulse)
	_rays.scale = Vector3.ONE * _shown_radius * (3.4 + 3.0 * warm + 2.6 * _pulse)
	_embers.global_position = _pos
	(_embers.process_material as ParticleProcessMaterial).emission_sphere_radius = _shown_radius
	FireGlow.put(self, _pos, 30.0, def.color, 0.25 + 0.2 * _pulse)


func _show() -> void:
	for mi: MeshInstance3D in [_sun, _corona, _rays]:
		mi.visible = true
	var r: float = show_radius()
	_shown_radius = lerpf(_shown_radius, r, 1.0 - exp(-get_process_delta_time() * 9.0))
	r = _shown_radius
	_sun.global_transform = Transform3D(
		Basis(Vector3.UP, _clock * 0.35).scaled(Vector3.ONE * maxf(r, 0.05)), _pos
	)
	_mat.set_shader_parameter(&"clock", _clock)
	_mat.set_shader_parameter(&"density", density)
	_mat.set_shader_parameter(&"pulse", _pulse)
	var flash: float = HdFx.flash_scale
	var tint: Color = def.color.lerp(def.hot, density * 0.2)
	for q: MeshInstance3D in [_corona, _rays]:
		q.global_position = _pos
		(q.material_override as ShaderMaterial).set_shader_parameter(&"color", tint)
	_corona.scale = Vector3.ONE * r * lerpf(2.4, 2.9, density) * (1.0 + 0.05 * sin(_clock * 9.0))
	_rays.scale = Vector3.ONE * r * lerpf(2.8, 3.6, density)
	(_corona.material_override as ShaderMaterial).set_shader_parameter(
		&"intensity", lerpf(1.3, 0.8, density) * flash
	)
	(_rays.material_override as ShaderMaterial).set_shader_parameter(
		&"intensity", lerpf(0.35, 0.42, density) * flash
	)
	_embers.global_position = _pos
	_inflow.global_position = _pos
	(_embers.process_material as ParticleProcessMaterial).emission_sphere_radius = r
	FireGlow.put(self, _pos, minf(r * 9.0, 140.0), tint, lerpf(0.5, 1.0, mass))
	ScreenDistortion.heat(_pos, r * 2.2, 0.8)
	_show_discs(r)
	_show_flares(r)


## Tres discos de plasma, cada uno en su plano: nacen al alimentarlo, y al comprimirlo se cierran y
## giran más deprisa. Al caer se estiran hacia atrás y se apagan.
func _show_discs(r: float) -> void:
	var fall: float = clampf(_age / FALL_SEC, 0.0, 1.0) if phase == Phase.FALL else 0.0
	for i: int in DISCS:
		var born: float = smoothstep(0.22 * float(i), 0.22 * float(i) + 0.3, mass)
		if phase == Phase.SINK:
			born *= 1.0 - clampf(_age / SINK_SEC, 0.0, 1.0)
		var m: ShaderMaterial = SpellArt.mat(_discs[i])
		m.set_shader_parameter(&"clock", _clock * (1.0 + density * 1.8))
		m.set_shader_parameter(&"energy", born * (1.0 + 0.8 * density + _pulse * 0.5))
		var turn: float = _clock * (0.35 + 0.15 * float(i)) + float(i) * 2.0
		var tilt := Basis(Vector3(cos(turn), 0.25, sin(turn)).normalized(), 1.25 + 0.2 * float(i))
		var wide: float = (
			r * (1.75 + 0.45 * float(i)) * lerpf(1.0, 0.8, density) * (1.0 + 0.2 * fall)
		)
		_discs[i].global_transform = Transform3D(
			tilt.scaled(Vector3.ONE * maxf(wide * born, 0.01)), _pos
		)
		_discs[i].visible = born > 0.01


## Llamaradas en bucle que salen del borde del sol y vuelven a él, y la cola que deja al caer.
func _show_flares(r: float) -> void:
	var eye: Vector3 = arts.camera.global_position
	var view: Vector3 = (eye - _pos).normalized()
	var side: Vector3 = view.cross(Vector3.UP).normalized()
	var up: Vector3 = side.cross(view).normalized()
	for i: int in FLARES:
		var life: float = fposmod(_clock * (0.45 + 0.07 * float(i % 3)) + float(i) * 0.37, 1.0)
		var a: float = TAU * float(i) / float(FLARES) + floorf(_clock * 0.45) * 0.9
		var span: float = 0.28 + 0.1 * float(i % 3)
		var high: float = (
			r * (0.55 + 0.35 * float(i % 2)) * sin(life * PI) * lerpf(1.0, 0.6, density)
		)
		var pts := PackedVector3Array()
		for k: int in 11:
			var u: float = float(k) / 10.0
			var at: float = a + (u - 0.5) * span * 2.0
			var out: Vector3 = side * cos(at) + up * sin(at)
			pts.append(_pos + out * (r * 0.96 + high * sin(u * PI)))
		SpellArt.draw_ribbon(_flares[i], pts, r * 0.1, eye)
		var m: ShaderMaterial = SpellArt.mat(_flares[i])
		m.set_shader_parameter(&"clock", _clock)
		m.set_shader_parameter(&"fade", sin(life * PI))
		m.set_shader_parameter(&"energy", 0.9)
		_flares[i].visible = mass > 0.12
	_tail.visible = phase == Phase.FALL and _pos.distance_to(_from) > r * 0.5
	if _tail.visible:
		var pts := PackedVector3Array()
		var far: float = minf(_pos.distance_to(_from) * 1.4, r * 9.0)
		var back: Vector3 = (_from - _pos).normalized()
		for k: int in 9:
			var u: float = float(k) / 8.0
			var sway: Vector3 = side * sin(_clock * 13.0 + u * 7.0) * r * 0.16 * u
			pts.append(_pos + back * far * u + sway)
		SpellArt.draw_ribbon(_tail, pts, r * 1.05, eye)
		SpellArt.mat(_tail).set_shader_parameter(&"clock", _clock)
		SpellArt.mat(_tail).set_shader_parameter(&"energy", 0.85)


func warm_up(at: Vector3) -> void:
	_pos = at
	visible = true
	_shown_radius = 0.8
	_show()
	for p: GPUParticles3D in [_embers, _inflow]:
		p.restart()
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if phase == Phase.NONE:
				_stop()
	)
