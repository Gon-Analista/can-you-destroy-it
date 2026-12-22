class_name FamiliarNest
extends Node3D
## La Jaula de Familiares (GDD 4.3): una pajarera mágica junto al Pilón. Zócalo de piedra, un
## poste de madera con seis perchas en espiral, un nido con un huevo de cristal arriba y una
## cúpula de varillas doradas rematada por un tejadito azul y un cristal que late. Aparece de
## golpe (con destello y sonido) al comprar el primer familiar; los familiares descansan en las
## perchas entre viaje y viaje. El modelo es de Blender (`tools/blender/machines.py`).

const TOON_SHADER: Shader = preload("res://fx/toon.gdshader")
const SHARD_SHADER: Shader = preload("res://crystal/shard.gdshader")
const MODEL: PackedScene = preload("res://familiars/models/nest.glb")
const PERCHES: int = 6
const BASE_R: float = 1.5
const DOME_TOP: float = 3.6
const POP_SEC: float = 0.7

var _toon: ShaderMaterial
var _perch_points: PackedVector3Array = PackedVector3Array()
var _gem: MeshInstance3D
var _light: OmniLight3D
var _col: CollisionShape3D
var _poof: GPUParticles3D
var _sparkle: GPUParticles3D
var _pop_t: float = -1.0
var _t: float = 0.0
var _night: float = 0.0


func _ready() -> void:
	add_to_group(&"night_listeners")
	_toon = ShaderMaterial.new()
	_toon.shader = TOON_SHADER
	_toon.set_shader_parameter("rim", 0.3)
	_toon.set_shader_parameter("gloss_map", 1.0)
	ModelKit.add(self, MODEL, &"NestBase", _toon)
	ModelKit.add(self, MODEL, &"NestDome", _toon)
	_place_perches()
	_build_gem()
	_build_fx()
	_build_collision()
	visible = false
	set_process(false)


func set_night(k: float) -> void:
	_night = k


## Punto de la percha `i` (global): donde se posa un familiar.
func perch(i: int) -> Vector3:
	return to_global(_perch_points[i % PERCHES])


## Dirección (global, horizontal) hacia fuera de la percha `i`: hacia donde mira el familiar.
func perch_out(i: int) -> Vector3:
	var p: Vector3 = _perch_points[i % PERCHES]
	return (global_basis * Vector3(p.x, 0.0, p.z)).normalized()


## El nido de arriba (de donde salen los familiares nuevos).
func top() -> Vector3:
	return to_global(Vector3(0.0, 2.95, 0.0))


## Se enseña ya montada (partida cargada).
func show_now() -> void:
	visible = true
	_col.disabled = false
	scale = Vector3.ONE
	set_process(true)


## Aparece con un salto elástico, destello de estrellas y chispas HD.
func pop_in() -> void:
	visible = true
	_col.disabled = false
	scale = Vector3.ONE * 0.05
	_pop_t = 0.0
	_poof.restart()
	_sparkle.restart()
	set_process(true)


## Destello de "familiar nuevo" en el nido (sin el salto).
func celebrate() -> void:
	_sparkle.restart()


## Pantalla de carga: el destello una vez para compilar sus materiales.
func warm_up() -> void:
	_poof.restart()
	_sparkle.restart()


func _process(delta: float) -> void:
	_t += delta
	if _pop_t >= 0.0:
		_pop_t += delta
		var k: float = clampf(_pop_t / POP_SEC, 0.0, 1.0)
		# Rebote elástico: se pasa un poco y vuelve.
		var s: float = 1.0 + sin(k * PI * 2.5) * (1.0 - k) * 0.35
		scale = (
			Vector3.ONE
			* maxf(0.05, s * smoothstep(0.0, 0.35, k) + (1.0 - smoothstep(0.0, 0.35, k)) * 0.05)
		)
		if k >= 1.0:
			scale = Vector3.ONE
			_pop_t = -1.0
	# El cristal del remate late a 12 fps (y alumbra más de noche).
	var step: float = floor(_t * 12.0) / 12.0
	var pulse: float = 0.5 + 0.5 * sin(step * 2.4)
	_light.light_energy = (0.5 + pulse * 0.4) * (1.0 + _night * 1.6)
	_gem.rotation.y = step * 0.9


## Dónde se posa cada familiar: las seis perchas en espiral (las mismas cuentas en el modelo).
func _place_perches() -> void:
	for i: int in PERCHES:
		var a: float = TAU * float(i) / float(PERCHES) + 0.4
		var dir := Vector3(cos(a), 0.0, sin(a))
		_perch_points.append(dir * (BASE_R - 0.55) + Vector3.UP * (1.45 + 0.3 * float(i)))


## Remate: un cristal violeta que gira despacio y alumbra la jaula.
func _build_gem() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHARD_SHADER
	_gem = ModelKit.add(self, MODEL, &"NestGem", mat, Vector3.UP * (DOME_TOP + 0.75))
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.light_color = Color("#c79bff")
	_light.omni_range = 4.5
	_light.shadow_enabled = false
	_light.position = Vector3.UP * 2.6
	add_child(_light)


func _build_fx() -> void:
	# Estrellas pixel art al aparecer (como los objetos nuevos del Santuario).
	_poof = GPUParticles3D.new()
	_poof.name = "Poof"
	_poof.one_shot = true
	_poof.emitting = false
	_poof.amount = 40
	_poof.lifetime = 1.1
	_poof.explosiveness = 0.95
	_poof.fixed_fps = 24
	_poof.local_coords = false
	_poof.visibility_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 8, 10))
	_poof.position = Vector3.UP * 1.6
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.2
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 3.5
	pm.damping_min = 2.0
	pm.damping_max = 3.0
	pm.gravity = Vector3(0, 0.6, 0)
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.4, 0.7])
	colors.colors = PackedColorArray([Color("#ffd27a"), Color("#a5dae5"), Color("#c79bff")])
	var ctex := GradientTexture1D.new()
	ctex.gradient = colors
	pm.color_initial_ramp = ctex
	_poof.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = PixelTextures.star()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = m
	_poof.draw_pass_1 = q
	add_child(_poof)
	# Chispas HD que suben en espiral (capa de magia).
	_sparkle = HdFx.sparks(
		36, 6.0, 0.03, PackedColorArray([Color(2.2, 2.0, 1.4), Color(1.2, 0.7, 2.0)])
	)
	_sparkle.name = "Sparkle"
	_sparkle.lifetime = 1.0
	(_sparkle.process_material as ParticleProcessMaterial).gravity = Vector3(0, -2.0, 0)
	(_sparkle.process_material as ParticleProcessMaterial).emission_sphere_radius = 0.6
	_sparkle.position = Vector3.UP * 3.0
	# Con prueba de profundidad: el cristal la tapa (regla de la capa de magia).
	(_sparkle.draw_pass_1 as RibbonTrailMesh).material.set(&"no_depth_test", false)
	add_child(_sparkle)


func _build_collision() -> void:
	var sb := StaticBody3D.new()
	sb.name = "Collision"
	sb.collision_layer = 1
	sb.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = BASE_R
	shape.height = DOME_TOP
	_col = CollisionShape3D.new()
	_col.shape = shape
	_col.position = Vector3.UP * DOME_TOP * 0.5
	# Sin colisión mientras no exista (antes del primer familiar).
	_col.disabled = true
	sb.add_child(_col)
	add_child(sb)
