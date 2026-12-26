class_name DoomHole
extends Node3D
## El agujero negro de DOOM sobre el valle: el quad que dobla la luz (`doom_hole.gdshader`), el
## cielo que se rasga (`doom_sky.gdshader`), los pedazos de tierra que vuelan
## (`doom_debris.gdshader`) y el remolino que se lleva el valle entero (parámetro global
## `doom_hole`, ver `doom_pull.gdshaderinc`).

const HOLE_SHADER: Shader = preload("res://ending/doom/doom_hole.gdshader")
const SKY_SHADER: Shader = preload("res://ending/doom/doom_sky.gdshader")
const DEBRIS_SHADER: Shader = preload("res://ending/doom/doom_debris.gdshader")
## Radios de horizonte que abarca la lente (el mismo del shader).
const REACH: float = 9.0
const SKY_RADIUS: float = 1300.0
const CHUNKS: int = 420
const CHUNK_FIELD_M: float = 170.0

## Radio del horizonte (m), disco (0..1), cielo rasgado (0..1), avance del remolino (0..1).
var radius: float = 0.0
var disk: float = 0.0
var torn: float = 0.0
var pull: float = 0.0
var flash: float = 0.0

var _lens: MeshInstance3D
var _lens_mat: ShaderMaterial
var _sky: MeshInstance3D
var _sky_mat: ShaderMaterial
var _debris: MultiMeshInstance3D
var _debris_mat: ShaderMaterial
var _clock: float = 0.0


func _ready() -> void:
	top_level = true
	_lens_mat = _material(HOLE_SHADER)
	_lens_mat.render_priority = 20
	_lens = _mesh("Lens", QuadMesh.new(), _lens_mat)
	(_lens.mesh as QuadMesh).size = Vector2.ONE * 2.0
	_sky_mat = _material(SKY_SHADER)
	var ball := SphereMesh.new()
	ball.radius = SKY_RADIUS
	ball.height = SKY_RADIUS * 2.0
	ball.radial_segments = 32
	ball.rings = 16
	_sky = _mesh("TornSky", ball, _sky_mat)
	_debris_mat = _material(DEBRIS_SHADER)
	_debris = MultiMeshInstance3D.new()
	_debris.name = "Debris"
	_debris.material_override = _debris_mat
	_debris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris.extra_cull_margin = 2000.0
	_debris.visible = false
	add_child(_debris)
	visible = false
	set_process(false)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"doom_hole", Vector4.ZERO)


func _material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m


func _mesh(node_name: String, mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2000.0
	add_child(mi)
	return mi


## Aparece (como una mota) en `at`.
func appear(at: Vector3) -> void:
	global_position = at
	visible = true
	set_process(true)
	_update(0.0)


## Prepara los pedazos de tierra alrededor de `around` (el jugador).
func scatter(around: Vector3) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _clod()
	mm.instance_count = CHUNKS
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in CHUNKS:
		var a: float = rng.randf() * TAU
		var r: float = CHUNK_FIELD_M * sqrt(rng.randf())
		var x: float = around.x + cos(a) * r
		var z: float = around.z + sin(a) * r
		var y: float = Valley.ground_height(x, z)
		# Muchos terrones y unas cuantas islas enteras.
		var size: float = lerpf(0.5, 2.4, pow(rng.randf(), 3.0))
		if i % 14 == 0:
			size = rng.randf_range(3.0, 6.5)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)))
		mm.set_instance_custom_data(i, Color(x, z, rng.randf(), size))
	mm.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 500, 1200))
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


func _process(delta: float) -> void:
	_clock += delta
	_update(delta)


func _update(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye: Vector3 = cam.global_position
	var to: Vector3 = global_position - eye
	var dist: float = maxf(to.length(), 0.01)
	_sky.global_position = eye
	_sky.visible = torn > 0.0
	_sky_mat.set_shader_parameter(&"toward", to / dist)
	_sky_mat.set_shader_parameter(&"torn", torn)
	_sky_mat.set_shader_parameter(&"clock", _clock)
	_sky_mat.set_shader_parameter(&"flash", flash * HdFx.flash_scale)
	# El quad cubre la lente entera; de cerca, la pantalla entera.
	var far: float = REACH * radius
	var half: float = dist * 3.0
	if dist > far * 1.06:
		half = far / sqrt(1.0 - pow(far / dist, 2.0))
	_lens.visible = radius > 0.0
	_lens.global_transform = Transform3D(
		Basis.looking_at(to / dist, cam.global_basis.y).scaled(Vector3.ONE * half), global_position
	)
	_lens_mat.set_shader_parameter(&"center", global_position)
	_lens_mat.set_shader_parameter(&"rs", maxf(radius, 0.001))
	_lens_mat.set_shader_parameter(&"disk", disk)
	_lens_mat.set_shader_parameter(&"clock", _clock)
	# El disco se ve algo ladeado y casi de canto desde abajo.
	var flat: Vector3 = Vector3(to.x, 0.0, to.z).normalized()
	var x: Vector3 = (flat.cross(Vector3.UP) + Vector3.UP * 0.28).normalized()
	var up: Vector3 = Vector3.UP - to / dist * 0.16
	_lens_mat.set_shader_parameter(&"disk_x", x)
	_lens_mat.set_shader_parameter(&"disk_y", up.cross(x).normalized())
	_debris_mat.set_shader_parameter(&"clock", _clock)
	var p: Vector3 = global_position
	RenderingServer.global_shader_parameter_set(&"doom_hole", Vector4(p.x, p.y, p.z, pull))


## Pantalla de carga: compila la lente, el cielo y los pedazos sin que se vean.
func warm_up(at: Vector3) -> void:
	scatter(at)
	radius = 0.05
	disk = 0.5
	torn = 0.001
	appear(at)
	get_tree().create_timer(0.4).timeout.connect(_cool_down)


func _cool_down() -> void:
	radius = 0.0
	disk = 0.0
	torn = 0.0
	visible = false
	_debris.visible = false
	set_process(false)
