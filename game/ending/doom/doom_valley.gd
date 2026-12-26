class_name DoomValley
extends Node3D
## La primera parte de DOOM, en el valle: el sello se graba en el suelo a tus pies (`doom_seal`, en
## el shader del terreno), otros se apilan en el cielo como una rampa, el cielo se rasga
## (`doom_sky.gdshader`), el suelo se levanta en remolino (`doom_hole`, ver
## `doom_pull.gdshaderinc`) y sales disparado por el centro de todos.

const CIRCLE_SHADER: Shader = preload("res://ending/doom/doom_circle.gdshader")
const SKY_SHADER: Shader = preload("res://ending/doom/doom_sky.gdshader")
const DEBRIS_SHADER: Shader = preload("res://ending/doom/doom_debris.gdshader")
const SKY_RADIUS: float = 1300.0
const CHUNKS: int = 360
const CHUNK_FIELD_M: float = 130.0
const GROUND_SEAL_M: float = 74.0
## Sellos del cielo: [segundo en que se abre, altura (m), radio (m), dibujo].
const GATES: Array[Array] = [
	[Doom.SEAL_2, 46.0, 24.0, 0],
	[Doom.SEAL_2 + 0.45, 96.0, 40.0, 1],
	[Doom.SEAL_3, 170.0, 62.0, 0],
	[Doom.SEAL_3 + 0.4, 270.0, 92.0, 2],
	[Doom.SEAL_3 + 0.8, 400.0, 130.0, 0],
]
## Altura a la que se llega en el salto y a la que está el centro del remolino (m).
const JUMP_M: float = 900.0
const PULL_M: float = 420.0
const PULL_MAX: float = 0.085
## Color de la imagen desde que el cielo se rasga: el de la noche lava los rojos.
const GRADE: Dictionary[StringName, Variant] = {
	&"tonemap_mode": Environment.TONE_MAPPER_ACES,
	&"adjustment_color_correction": null,
	&"adjustment_saturation": 1.3,
	&"adjustment_contrast": 1.08,
	&"adjustment_brightness": 1.0,
	&"fog_depth_end": 2600.0,
}

var _env: Environment
## El entorno es un recurso de la escena, que sobrevive a recargarla: se deja como estaba.
var _env_was: Dictionary[StringName, Variant] = {}
var _sun: DirectionalLight3D
var _start: Vector3
var _gates: Array[MeshInstance3D] = []
## Sellos de las palmas (pegados a la cámara).
var _palms: Array[MeshInstance3D] = []
var _sky: MeshInstance3D
var _sky_mat: ShaderMaterial
var _debris: MultiMeshInstance3D
var _debris_mat: ShaderMaterial
var _glare: OmniLight3D
var _clock: float = 0.0


func _ready() -> void:
	top_level = true
	for gate: Array in GATES:
		_gates.append(_circle(gate[3] as int))
	for side: int in 2:
		_palms.append(_circle(1 if side == 0 else 2))
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	var ball := SphereMesh.new()
	ball.radius = SKY_RADIUS
	ball.height = SKY_RADIUS * 2.0
	ball.radial_segments = 32
	ball.rings = 16
	_sky = _mesh(ball, _sky_mat)
	_debris_mat = ShaderMaterial.new()
	_debris_mat.shader = DEBRIS_SHADER
	_debris = MultiMeshInstance3D.new()
	_debris.material_override = _debris_mat
	_debris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris.extra_cull_margin = 2000.0
	_debris.visible = false
	add_child(_debris)
	_glare = OmniLight3D.new()
	_glare.light_color = Color(1.0, 0.24, 0.08)
	_glare.omni_range = 150.0
	_glare.omni_attenuation = 0.7
	_glare.shadow_enabled = false
	add_child(_glare)
	visible = false


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"doom_hole", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"doom_seal", Vector4.ZERO)
	for key: StringName in _env_was:
		_env.set(key, _env_was[key])


func _mesh(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2000.0
	add_child(mi)
	return mi


func _circle(kind: int) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = CIRCLE_SHADER
	mat.set_shader_parameter(&"kind", kind)
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * 2.0
	var mi: MeshInstance3D = _mesh(mesh, mat)
	mi.layers = MagicLayer.MAGIC_LAYER
	return mi


## Empieza a los pies del jugador.
func begin(world: Node, start: Vector3) -> void:
	_start = start
	_env = (world.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	_sun = world.get_node(^"Sun") as DirectionalLight3D
	for i: int in GATES.size():
		var at: Vector3 = start + Vector3.UP * (GATES[i][1] as float)
		_gates[i].global_transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at)
	_scatter(start)
	_glare.global_position = start + Vector3.UP * 6.0
	visible = true


## Dónde está el jugador en el segundo `t`.
func player_at(t: float) -> Vector3:
	var hover: float = 1.6 * smoothstep(Doom.SEAL_3, Doom.CLAP, t)
	var u: float = clampf((t - Doom.JUMP) / (Doom.SPACE - Doom.JUMP), 0.0, 1.0)
	return _start + Vector3.UP * (hover + JUMP_M * pow(u, 2.2))


func play(t: float, delta: float, cam: Camera3D) -> void:
	_clock += delta
	var torn: float = clampf((t - Doom.SEAL_3) / (Doom.JUMP - Doom.SEAL_3), 0.0, 1.0)
	if torn > 0.0 and _env_was.is_empty():
		for key: StringName in GRADE:
			_env_was[key] = _env.get(key)
			_env.set(key, GRADE[key])
	var dark: float = smoothstep(0.2, Doom.SEAL_3, t)
	_darken(dark)
	# El suelo: el sello se abre de golpe y arde más con cada paso.
	var open: float = 1.0 - pow(1.0 - clampf((t - Doom.SEAL_1) / 0.9, 0.0, 1.0), 3.0)
	var burn: float = 0.9 + 1.4 * _kick(t, Doom.SEAL_1) + 1.2 * _kick(t, Doom.SEAL_3)
	burn += 2.4 * _kick(t, Doom.JUMP) + 0.9 * smoothstep(Doom.CLAP, Doom.JUMP, t)
	RenderingServer.global_shader_parameter_set(
		&"doom_seal",
		Vector4(_start.x, _start.z, maxf(GROUND_SEAL_M * open, 0.01), burn * minf(open * 3.0, 1.0))
	)
	_glare.light_energy = 2.4 * open + 2.0 * _kick(t, Doom.JUMP)
	for i: int in GATES.size():
		_play_gate(i, t)
	for side: int in 2:
		_play_palm(side, t, cam)
	_sky.global_position = cam.global_position
	_sky.visible = torn > 0.0
	_sky_mat.set_shader_parameter(&"toward", Vector3(0.02, 1.0, 0.03).normalized())
	_sky_mat.set_shader_parameter(&"torn", torn * torn)
	_sky_mat.set_shader_parameter(&"clock", _clock)
	_sky_mat.set_shader_parameter(&"flash", 0.0)
	_debris_mat.set_shader_parameter(&"clock", _clock)
	var pull: float = PULL_MAX * pow(clampf((t - Doom.JUMP + 0.3) / 2.6, 0.0, 1.0), 1.6)
	RenderingServer.global_shader_parameter_set(
		&"doom_hole", Vector4(_start.x, _start.y + PULL_M, _start.z, pull)
	)


## Golpe que se apaga: 1 justo en `beat`.
static func _kick(t: float, beat: float) -> float:
	return exp((beat - t) * 3.2) if t >= beat else 0.0


func _play_gate(i: int, t: float) -> void:
	var from: float = GATES[i][0]
	var size: float = GATES[i][2]
	var k: float = clampf((t - from) / 0.7, 0.0, 1.0)
	var mi: MeshInstance3D = _gates[i]
	mi.visible = k > 0.0
	var pop: float = 1.0 + 0.35 * pow(1.0 - k, 2.0)
	var mat: ShaderMaterial = mi.material_override
	mi.scale = Vector3.ONE * size * pop
	mat.set_shader_parameter(&"appear", k)
	mat.set_shader_parameter(&"spin", _clock * (0.35 if i % 2 == 0 else -0.5) + i)
	mat.set_shader_parameter(
		&"heat", 0.35 + 0.65 * _kick(t, from + 0.6) + 0.4 * _kick(t, Doom.JUMP)
	)
	mat.set_shader_parameter(&"power", 0.9 + 0.8 * _kick(t, from + 0.6))


## Un sello pequeño delante de cada palma mientras traza.
func _play_palm(side: int, t: float, cam: Camera3D) -> void:
	var from: float = Doom.SEAL_1 - 0.15 + 0.12 * side
	var k: float = clampf((t - from) / 0.45, 0.0, 1.0)
	var out: float = smoothstep(Doom.CLAP - 0.5, Doom.CLAP - 0.15, t)
	var mi: MeshInstance3D = _palms[side]
	mi.visible = k > 0.0 and out < 1.0
	if not mi.visible:
		return
	var x: float = 158.0 if side == 0 else 482.0
	var at: Vector3 = cam.project_position(Vector2(lerpf(x, 320.0, out), 168.0), 3.2)
	var size: float = (0.95 + 0.12 * sin(_clock * 3.0 + side)) * k * (1.0 - out)
	mi.global_transform = Transform3D(cam.global_basis.scaled(Vector3.ONE * size), at)
	var mat: ShaderMaterial = mi.material_override
	mat.set_shader_parameter(&"appear", k)
	mat.set_shader_parameter(&"spin", _clock * (1.1 if side == 0 else -1.1))
	mat.set_shader_parameter(&"heat", 0.5)
	mat.set_shader_parameter(&"power", 1.0)


## El día se apaga: queda la brasa del sello.
func _darken(k: float) -> void:
	_env.ambient_light_color = _env.ambient_light_color.lerp(Color(0.5, 0.16, 0.2), k * 0.2)
	_env.ambient_light_energy = lerpf(_env.ambient_light_energy, 0.5, k * 0.2)
	_env.fog_light_color = _env.fog_light_color.lerp(Color(0.2, 0.02, 0.03), k * 0.2)
	_sun.light_energy = lerpf(_sun.light_energy, 0.15, k * 0.2)
	_sun.light_color = _sun.light_color.lerp(Color(1.0, 0.4, 0.3), k * 0.2)


## Pedazos de tierra alrededor de `around`.
func _scatter(around: Vector3) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _clod()
	mm.instance_count = CHUNKS
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in CHUNKS:
		var a: float = rng.randf() * TAU
		var r: float = 5.0 + CHUNK_FIELD_M * sqrt(rng.randf())
		var x: float = around.x + cos(a) * r
		var z: float = around.z + sin(a) * r
		var y: float = Valley.ground_height(x, z)
		# Muchos terrones y unas cuantas islas enteras.
		var size: float = lerpf(0.4, 2.0, pow(rng.randf(), 3.0))
		if i % 14 == 0:
			size = rng.randf_range(2.5, 5.0)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)))
		mm.set_instance_custom_data(i, Color(x, z, rng.randf(), size))
	mm.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 700, 1200))
	_debris.multimesh = mm
	_debris.visible = true


## Terrón con hierba encima y raíces de tierra debajo.
func _clod() -> ArrayMesh:
	var st: SurfaceTool = MeshKit.begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var grass := Color("#4f9a3c")
	var dirt := Color("#8a5f3c")
	MeshKit.add_prism(st, Vector3.ZERO, Vector3.UP, 1.0, 0.28, 0.12, 7, grass, grass, rng, 0.18)
	MeshKit.add_prism(
		st, Vector3.ZERO, Vector3.DOWN, 0.96, 0.4, 0.75, 7, dirt, dirt, rng, 0.22, 0.75
	)
	return MeshKit.commit(st)


## Pantalla de carga: compila los sellos, el cielo y los pedazos sin que se vean.
func warm_up(at: Vector3) -> void:
	_scatter(at)
	_sky.global_position = at
	_sky_mat.set_shader_parameter(&"torn", 0.001)
	_gates[0].global_position = at
	(_gates[0].material_override as ShaderMaterial).set_shader_parameter(&"appear", 0.001)
	visible = true
	get_tree().create_timer(0.4).timeout.connect(_cool_down)


func _cool_down() -> void:
	if _env == null:
		visible = false
		_debris.visible = false
