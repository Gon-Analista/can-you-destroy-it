class_name SolarForge
extends SpellArt
## Forja Solar (Chispa): un sol nace en lo alto, sobre el sitio al que miras, y le das forma. Clic
## izquierdo mantenido: lo alimenta y crece. Clic derecho mantenido: lo comprime, se vuelve blanco
## y pega más. Al soltarlo (tecla, tiempo o ya perfecto) baja él solo, despacio y cada vez más
## deprisa, mientras tú sigues lanzando; se hunde en el cristal fundiéndolo y estalla.

enum Phase { NONE, FORGE, FALL, SINK }

const SUN_SHADER: Shader = preload("res://spells/arts/art_sun.gdshader")
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const FORGE_LOOP: AudioStream = preload("res://audio/sfx/amb_sun_forge_loop.ogg")
const BIRTH_SFX: AudioStream = preload("res://audio/sfx/sfx_sun_birth_01.ogg")
const FALL_SFX: AudioStream = preload("res://audio/sfx/sfx_sun_fall_01.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_sun_burst_01.ogg")
const ORB: SpellVisualDef = preload("res://data/spells/vfx_supernova.tres")
## Segundos de clic para llenarlo y para comprimirlo del todo.
const GROW_SEC: float = 2.0
const PRESS_SEC: float = 1.6
## Bajada: segundos según la altura y profundidad (radios) a la que se hunde, fundiendo.
const FALL_SEC: float = 2.1
const SINK_SEC: float = 0.75
const SINK_TICKS: int = 5
## Parte del daño que hace fundiéndose; el resto, el estallido.
const MELT_SHARE: float = 0.25
## Daño sin alimentar ni comprimir y lo que suma cada cosa (llena, 1).
const RAW: float = 0.2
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
var _embers: GPUParticles3D
var _inflow: GPUParticles3D
var _loop: AudioStreamPlayer
var _clock: float = 0.0
var _pulse: float = 0.0
var _age: float = 0.0
var _ticks: int = 0
var _shown_radius: float = 0.1
var _pos: Vector3
var _from: Vector3
var _target: Vector3
var _normal: Vector3 = Vector3.UP
var _collider: Object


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


## Lo bien hecho que está (0..1): el daño que hará.
func quality() -> float:
	return RAW + MASS_WORTH * mass + PRESS_WORTH * density


func gauges() -> Vector2:
	return Vector2(mass, density)


func begin() -> bool:
	if phase != Phase.NONE:
		return false  # el anterior aún está bajando
	var a: Dictionary = arts.aim()
	_track(a)
	mass = 0.0
	density = 0.0
	_feeding = false
	_pressing = false
	_shown_radius = 0.05
	_pulse = 1.0
	_pos = _high_point()
	phase = Phase.FORGE
	_age = 0.0
	visible = true
	for p: GPUParticles3D in [_embers, _inflow]:
		p.restart()
		p.emitting = true
	_loop.volume_db = -10.0
	_loop.play()
	AudioDirector.play_sfx(BIRTH_SFX, -2.0)
	if arts.hands:
		arts.hands.begin_combine(ORB)
	set_process(true)
	return true


## El sol sigue a la mirada mientras se forja: siempre sobre lo que se apunta.
func _track(a: Dictionary) -> void:
	_target = a["position"]
	_normal = a["normal"]
	_collider = a["collider"]


## Altura a la que se forja: lo bastante cerca de la mirada para verlo sin dejar de apuntar.
func _high_point() -> Vector3:
	var eye: Vector3 = arts.camera.global_position
	var far: float = eye.distance_to(_target)
	var up: float = clampf(far * 0.34, 16.0, 46.0) + full_radius() * 0.5
	var back: Vector3 = (eye - _target).normalized() * minf(far * 0.25, 18.0)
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
	var was: float = mass + density
	if _feeding:
		mass = minf(1.0, mass + dt / GROW_SEC)
	if _pressing:
		# Sólo se comprime lo que ya hay.
		density = minf(mass, density + dt / PRESS_SEC)
	var grew: bool = mass + density > was
	_pulse = move_toward(_pulse, 0.8 if _pressing and grew else 0.0, dt * 4.0)
	var pm: ParticleProcessMaterial = _inflow.process_material
	_inflow.amount_ratio = 1.0 if grew else 0.15
	pm.emission_sphere_radius = radius() * 3.0
	pm.radial_velocity_min = -radius() * 5.5
	pm.radial_velocity_max = -radius() * 4.2
	_loop.pitch_scale = lerpf(0.7, 1.5, density) * lerpf(0.8, 1.0, mass)
	_loop.volume_db = lerpf(-12.0, -3.0, maxf(mass, density))
	if arts.hands:
		arts.hands.combine_charge = quality()
	arts.shake(dt * (0.3 + 0.6 * density))
	return not (mass >= 1.0 and density >= 1.0)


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
			radius() * 1.9,
			def.color,
			def.hot,
			FALL_SEC + 0.3,
			3.0
		)


func cancel() -> void:
	phase = Phase.NONE
	_stop()
	if arts.hands:
		arts.hands.cancel_combine()


func _stop() -> void:
	visible = false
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
	phase = Phase.NONE
	var hit: SpellHit = arts.make_hit(
		self, _target - _normal * radius() * 0.5, _normal, quality() * (1.0 - MELT_SHARE), false
	)
	hit.size = lerpf(1.0, 1.8, mass)
	hit.fx_scale *= lerpf(0.7, 1.2, mass)
	arts.strike(hit, _collider)
	AudioDirector.play_sfx(BOOM_SFX, 1.0, lerpf(1.2, 0.85, mass), AudioDirector.VALLEY_BUS)
	ScreenDistortion.shock(_target, radius() * 7.0, 1.0, 1.1)
	arts.shake(1.0)


func _show() -> void:
	var r: float = radius()
	_shown_radius = lerpf(_shown_radius, r, 1.0 - exp(-get_process_delta_time() * 9.0))
	r = _shown_radius
	_sun.global_transform = Transform3D(
		Basis(Vector3.UP, _clock * 0.35).scaled(Vector3.ONE * maxf(r, 0.05)), _pos
	)
	_mat.set_shader_parameter(&"clock", _clock)
	_mat.set_shader_parameter(&"density", density)
	_mat.set_shader_parameter(&"pulse", _pulse)
	var flash: float = HdFx.flash_scale
	var tint: Color = def.color.lerp(Color(0.55, 0.72, 1.0), density * 0.55)
	for q: MeshInstance3D in [_corona, _rays]:
		q.global_position = _pos
		(q.material_override as ShaderMaterial).set_shader_parameter(&"color", tint)
	_corona.scale = Vector3.ONE * r * lerpf(2.5, 3.4, density) * (1.0 + 0.05 * sin(_clock * 9.0))
	_rays.scale = Vector3.ONE * r * lerpf(3.0, 4.6, density)
	(_corona.material_override as ShaderMaterial).set_shader_parameter(
		&"intensity", lerpf(1.3, 0.8, density) * flash
	)
	(_rays.material_override as ShaderMaterial).set_shader_parameter(
		&"intensity", lerpf(0.35, 0.42, density) * flash
	)
	_embers.global_position = _pos
	_inflow.global_position = _pos
	(_embers.process_material as ParticleProcessMaterial).emission_sphere_radius = r
	FireGlow.put(self, _pos, r * 9.0, tint, lerpf(0.5, 1.0, mass))
	ScreenDistortion.heat(_pos, r * 2.2, 0.8)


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
