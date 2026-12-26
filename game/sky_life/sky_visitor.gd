class_name SkyVisitor
extends Node3D
## Un grupo de criaturas del mismo tipo (`SkyVisitorDef`) que cruza el cielo de lado a lado: aparece
## fundiéndose a lo lejos, pasa y se va. Se monta una vez y se reutiliza; fuera de su paso está
## escondido y no gasta nada. Cuándo y por dónde pasa lo decide `SkyLife`.

const SHADER: Shader = preload("res://sky_life/sky_creature.gdshader")
## Antes que las nubes sueltas (-50) y después del contorno (-100).
const PRIORITY: int = -60
## Metros de rumbo por cada vaivén.
const WEAVE_LENGTH: float = 210.0
## Cuánto se inclina al girar.
const BANK: float = 2.2
const MOTE_LIFE: float = 7.0


class Member:
	var mesh: MeshInstance3D
	var motes: GPUParticles3D
	## Sitio en el grupo (m): lado, altura, detrás.
	var offset := Vector3.ZERO
	var size: float = 1.0
	var phase: float = 0.0


var def: SkyVisitorDef

var _material := ShaderMaterial.new()
var _members: Array[Member] = []
var _voice: AudioStreamPlayer3D
var _count: int = 0
var _center := Vector3.ZERO
var _dir := Vector3.FORWARD
var _side := Vector3.RIGHT
var _along: float = 0.0
var _clock: float = 0.0
var _next_voice: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(p_def: SkyVisitorDef) -> void:
	def = p_def
	name = String(def.id).capitalize().replace(" ", "")
	_rng.randomize()
	_material.shader = SHADER
	_material.render_priority = PRIORITY
	_material.set_shader_parameter(&"wave", def.wave)
	_material.set_shader_parameter(&"wave_length", def.wave_length)
	_material.set_shader_parameter(&"wave_from", def.wave_from)
	_material.set_shader_parameter(&"wave_to", def.wave_to)
	_material.set_shader_parameter(&"flap", deg_to_rad(def.flap_deg))
	_material.set_shader_parameter(&"flap_hz", def.flap_hz)
	_material.set_shader_parameter(&"flap_lag", def.flap_lag)
	_material.set_shader_parameter(&"wing_root", def.wing_root)
	_material.set_shader_parameter(&"glide", def.glide)
	_material.set_shader_parameter(&"sway", def.sway)
	_material.set_shader_parameter(&"pulse", def.pulse)
	_material.set_shader_parameter(&"opacity", def.opacity)
	var scene: Node = def.model.instantiate()
	var body: Mesh = (
		(scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	)
	scene.free()
	for i: int in def.count_max:
		_members.append(_make_member(body))
	_voice = AudioStreamPlayer3D.new()
	_voice.name = "Voice"
	_voice.bus = &"Ambience"
	_voice.stream = SoundTakes.of(def.voice)
	_voice.volume_db = def.voice_db
	# Se oyen desde todo el valle, sólo algo más flojas a lo lejos.
	_voice.unit_size = 160.0
	_voice.max_distance = 700.0
	_voice.attenuation_filter_cutoff_hz = 9000.0
	add_child(_voice)
	stop()


## Empieza a cruzar: pasa por `center` hacia `dir` (horizontal).
func fly(center: Vector3, dir: Vector3) -> void:
	_center = center
	_dir = dir
	_side = dir.cross(Vector3.UP).normalized()
	_along = -def.reach
	_clock = 0.0
	# La primera llamada, cuando ya se la ve.
	_next_voice = def.fade_distance / def.speed
	_count = _rng.randi_range(def.count_min, def.count_max)
	for i: int in _members.size():
		var m: Member = _members[i]
		m.mesh.visible = i < _count
		if m.motes != null:
			m.motes.visible = i < _count
			m.motes.emitting = false
		if i >= _count:
			continue
		m.phase = _rng.randf() * 20.0
		m.size = 1.0 if i == 0 else _rng.randf_range(def.follower_scale.x, def.follower_scale.y)
		m.offset = _slot(i)
	visible = true
	set_process(true)
	_pose()


## Pantalla de carga: quieto en `at`, entero y con sus motas, para que se compile todo.
func warm_up(at: Vector3) -> void:
	fly(at, Vector3.RIGHT)
	_along = 0.0
	_next_voice = def.voice_every.x
	_pose()


func stop() -> void:
	visible = false
	set_process(false)
	for m: Member in _members:
		if m.motes != null:
			m.motes.emitting = false


func is_flying() -> bool:
	return visible


func is_leaving() -> bool:
	return _along >= def.reach - def.fade_distance


## Se va antes de tiempo: se funde donde está.
func leave() -> void:
	_along = maxf(_along, def.reach - def.fade_distance)


## Lo que ocupa a cada lado de su rumbo (m).
func half_width() -> float:
	@warning_ignore("integer_division")
	var ranks: int = def.count_max / 2
	return def.scale + def.weave + def.spacing.x * float(ranks)


## Dónde va la primera del grupo.
func lead_position() -> Vector3:
	return _members[0].mesh.global_position


## Colores de la hora: la calima del horizonte y cuánta luz propia llevan.
func set_air(haze: Color, night: float) -> void:
	_material.set_shader_parameter(&"haze_color", haze.srgb_to_linear())
	_material.set_shader_parameter(&"glow", lerpf(def.glow_day, def.glow_night, night))


func _process(delta: float) -> void:
	_clock += delta
	_along += def.speed * delta
	if _along >= def.reach:
		stop()
		return
	_pose()
	_next_voice -= delta
	if _next_voice <= 0.0:
		_next_voice = _rng.randf_range(def.voice_every.x, def.voice_every.y)
		if not is_leaving():
			_voice.pitch_scale = _rng.randf_range(0.94, 1.06)
			_voice.play()


func _pose() -> void:
	var fade: float = (
		smoothstep(-def.reach, -def.reach + def.fade_distance, _along)
		* (1.0 - smoothstep(def.reach - def.fade_distance, def.reach, _along))
	)
	for i: int in _count:
		var m: Member = _members[i]
		var s: float = _along - m.offset.z
		var turn: float = TAU * s / WEAVE_LENGTH
		var lift: float = m.phase + _clock * 0.35
		var at: Vector3 = (
			_center
			+ _dir * s
			+ _side * (m.offset.x + def.weave * sin(turn))
			+ Vector3.UP * (m.offset.y + def.bob * sin(lift))
		)
		var face := Basis.IDENTITY
		if def.upright:
			# Derecha, algo echada hacia delante, y girando muy despacio sobre sí misma.
			face = Basis(_side, -0.16) * Basis(Vector3.UP, m.phase + _clock * 0.08)
		else:
			var ahead: Vector3 = (
				_dir
				+ _side * (def.weave * TAU / WEAVE_LENGTH * cos(turn))
				+ Vector3.UP * (def.bob * 0.35 * cos(lift) / def.speed)
			)
			face = Basis.looking_at(ahead, Vector3.UP)
			face = (
				face * Basis(Vector3.BACK, BANK * def.weave * TAU / WEAVE_LENGTH * sin(turn) * 0.5)
			)
		m.mesh.global_transform = Transform3D(face.scaled(Vector3.ONE * def.scale * m.size), at)
		m.mesh.set_instance_shader_parameter(&"clock", _clock + m.phase)
		m.mesh.set_instance_shader_parameter(
			&"travel", (_along + def.reach) * def.wave_rate / (def.scale * m.size) + m.phase
		)
		m.mesh.set_instance_shader_parameter(&"fade", fade)
		if m.motes != null:
			m.motes.global_transform = Transform3D(face, at)
			m.motes.emitting = fade > 0.4
	_voice.global_position = _members[0].mesh.global_position


## Sitio de la número `i`: la primera delante y las demás en punta de flecha, o revueltas.
func _slot(i: int) -> Vector3:
	if i == 0:
		return Vector3.ZERO
	@warning_ignore("integer_division")
	var rank: float = float((i + 1) / 2)
	var hand: float = 1.0 if i % 2 == 1 else -1.0
	var jitter := Vector3(
		_rng.randf_range(-0.25, 0.25), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.25, 0.25)
	)
	if def.loose:
		jitter.x *= 2.4
		jitter.z *= 5.0
	return Vector3(
		(hand * rank + jitter.x) * def.spacing.x,
		jitter.y * def.spacing.y,
		(rank + jitter.z) * def.spacing.z
	)


func _make_member(body: Mesh) -> Member:
	var m := Member.new()
	m.mesh = MeshInstance3D.new()
	m.mesh.mesh = body
	m.mesh.material_override = _material
	m.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Las alas y la onda se salen de la caja de la malla.
	m.mesh.extra_cull_margin = def.scale * 0.6
	add_child(m.mesh)
	if def.motes > 0:
		m.motes = _make_motes(body.get_aabb())
		add_child(m.motes)
		MagicLayer.tag(m.motes)
	return m


## Motas de luz que se quedan atrás, en la capa de magia (con su resplandor).
func _make_motes(box: AABB) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = def.motes
	p.lifetime = MOTE_LIFE
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tail: float = def.speed * MOTE_LIFE + def.scale * 3.0
	p.visibility_aabb = AABB(Vector3.ONE * -tail, Vector3.ONE * tail * 2.0)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = box.size * 0.5 * def.scale * Vector3(0.6, 0.35, 0.8)
	mat.emission_shape_offset = box.get_center() * def.scale
	mat.direction = Vector3.DOWN
	mat.spread = 60.0
	mat.initial_velocity_min = def.mote_fall * 0.4
	mat.initial_velocity_max = def.mote_fall
	mat.gravity = Vector3.ZERO
	mat.scale_min = 0.4
	mat.scale_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.12, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	mat.scale_curve = curve_tex
	mat.color = def.mote_color
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * def.mote_size
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.disable_fog = true
	look.albedo_texture = HdFx.soft_dot()
	quad.material = look
	p.draw_pass_1 = quad
	return p
