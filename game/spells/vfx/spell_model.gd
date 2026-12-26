class_name SpellModel
extends Node3D
## Cuerpo en 3D de los hechizos que tienen materia (`SpellVisualDef.model`): fuego con volumen,
## roca y hielo modelados en Blender (`tools/blender/spells.py` -> `spells/models/*.glb`) y
## pintados por los shaders de esta carpeta con la rampa de cada hechizo. Sustituye al cuerpo
## plano de `hd_fire.gdshader`; el resto del orbe (halo, cintas, motas) sigue igual.
## Lo que es sólo energía (rayo, viento, arcano, plasma) no lleva modelo.
## Los modelos miran a -Z, hacia donde vuelan. También reparte las mallas y los trozos que saltan
## a `MeteorRock`, `BoulderRoll`, `FireballFlight` y `HdImpact`.

## Mismo orden que `SpellVisualDef.model`.
enum Kind { NONE, FIREBALL, METEOR, BOULDER, STONE, SHARD, LANCE, STALACTITE }

const ROCK_SHADER: Shader = preload("res://spells/vfx/spell_rock.gdshader")
const ICE_SHADER: Shader = preload("res://spells/vfx/spell_ice.gdshader")
const FLAME_SHADER: Shader = preload("res://spells/vfx/spell_flame.gdshader")
const BITS_SHADER: Shader = preload("res://spells/vfx/spell_bits.gdshader")
const SCENES: Dictionary[StringName, PackedScene] = {
	&"meteor": preload("res://spells/models/meteor.glb"),
	&"meteor_fire": preload("res://spells/models/meteor_fire.glb"),
	&"boulder": preload("res://spells/models/boulder.glb"),
	&"stone": preload("res://spells/models/stone.glb"),
	&"fireball": preload("res://spells/models/fireball.glb"),
	&"ice_shard": preload("res://spells/models/ice_shard.glb"),
	&"ice_lance": preload("res://spells/models/ice_lance.glb"),
	&"stalactite": preload("res://spells/models/stalactite.glb"),
	&"ice_bloom": preload("res://spells/models/ice_bloom.glb"),
	&"rock_bloom": preload("res://spells/models/rock_bloom.glb"),
	&"dragon_head": preload("res://spells/models/dragon_head.glb"),
	&"dragon_body": preload("res://spells/models/dragon_body.glb"),
	&"dragon_tail": preload("res://spells/models/dragon_tail.glb"),
	&"titan_head": preload("res://spells/models/titan_head.glb"),
	&"titan_jaw": preload("res://spells/models/titan_jaw.glb"),
	&"titan_chest": preload("res://spells/models/titan_chest.glb"),
	&"titan_shoulder": preload("res://spells/models/titan_shoulder.glb"),
	&"titan_arm": preload("res://spells/models/titan_arm.glb"),
	&"titan_forearm": preload("res://spells/models/titan_forearm.glb"),
	&"titan_fist": preload("res://spells/models/titan_fist.glb"),
	&"titan_peak": preload("res://spells/models/titan_peak.glb"),
	&"bits_ice": preload("res://spells/models/bits_ice.glb"),
	&"bits_rock": preload("res://spells/models/bits_rock.glb"),
}
const ICE_MODELS: Dictionary[Kind, StringName] = {
	Kind.SHARD: &"ice_shard", Kind.LANCE: &"ice_lance", Kind.STALACTITE: &"stalactite"
}
## Escala de cada modelo respecto al cuerpo plano al que sustituye (medio lado de su quad).
const SIZE: Dictionary[Kind, float] = {
	Kind.FIREBALL: 0.34,
	Kind.METEOR: 0.36,
	Kind.BOULDER: 0.44,
	Kind.STONE: 0.42,
	Kind.SHARD: 0.6,
	Kind.LANCE: 1.1,
	Kind.STALACTITE: 0.8,
}
## Lo que crece al alejarse de la mano: finos y de punta, a su tamaño de mano no se veían.
const FLIGHT_SIZE: Dictionary[Kind, float] = {
	Kind.SHARD: 2.0, Kind.LANCE: 2.8, Kind.STALACTITE: 4.0, Kind.STONE: 1.5
}
## Hacia dónde apunta en la mano (espacio de la cámara): el hielo, hacia arriba y algo adelante;
## el fuego cae para que sus lenguas suban.
const HAND_DIR: Dictionary[Kind, Vector3] = {
	Kind.FIREBALL: Vector3(0.0, -1.0, -0.15),
	Kind.METEOR: Vector3(0.0, -1.0, -0.15),
	Kind.SHARD: Vector3(0.12, 1.0, -0.25),
	Kind.LANCE: Vector3(-0.35, 1.0, -0.7),
	Kind.STALACTITE: Vector3(0.1, -1.0, -0.2),
}
## Vueltas por segundo sobre su eje en la mano y en vuelo.
const SPIN := Vector2(0.18, 0.9)


## Llamarada de un golpe: el núcleo y las lenguas de la bola de fuego que salen de la superficie, se
## hinchan y se deshacen en jirones (`HdImpact`, `MeteorRock`).
class Blaze:
	extends Node3D
	var _mats: Array[ShaderMaterial] = []

	func _init() -> void:
		for part: String in ["Core", "Shell"]:
			var mi: MeshInstance3D = SpellModel.flame(&"fireball", part, 5 if part == "Core" else 6)
			add_child(mi)
			_mats.append(mi.material_override as ShaderMaterial)

	## Prende con las lenguas hacia `normal`.
	func ignite(normal: Vector3, ramp: Texture2D) -> void:
		var n: Vector3 = normal if normal.length_squared() > 0.01 else Vector3.UP
		# Las lenguas suben algo aunque la pared sea vertical.
		global_basis = SpellModel.aim(-(n.normalized() + Vector3.UP * 0.6))
		var seed_f: float = randf() * 10.0
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("ramp", ramp)
			m.set_shader_parameter("seed", seed_f)
			m.set_shader_parameter("heat", 0.6)

	## `k`: 0 al prender, 1 apagada. `radius`: el de la bola (m).
	func burn(k: float, radius: float) -> void:
		visible = k < 1.0
		global_basis = global_basis.orthonormalized().scaled(Vector3.ONE * maxf(radius, 0.01))
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("burst", k)
			m.set_shader_parameter("stretch", 1.0 + k * 1.2)


static var _meshes: Dictionary[String, Mesh] = {}

var kind: Kind = Kind.NONE
## Materiales del fuego (núcleo y piel) o, si no arde, vacío.
var _flames: Array[ShaderMaterial] = []
var _solid: MeshInstance3D
var _solid_mat: ShaderMaterial
var _spin: float = 0.0
var _tumble := Basis.IDENTITY


## Monta el modelo del hechizo con sus colores.
func setup(def: SpellVisualDef) -> void:
	kind = def.model as Kind
	var ramp: GradientTexture1D = HdFx.smooth_ramp(def.core_ramp)
	var seed_f: float = float(def.seed) * 1.37
	match kind:
		Kind.FIREBALL:
			_add_flame(&"fireball", "Core", ramp, 5)
			_add_flame(&"fireball", "Shell", ramp, 6)
		Kind.METEOR:
			_set_solid(rock(&"meteor"))
			_solid_mat.set_shader_parameter("travel_dir", Vector3.DOWN)
			# Pegada a la cámara, grietas que apenas florecen: si no, el resplandor vela el fuego.
			_solid_mat.set_shader_parameter("crack_energy", 1.1)
			_add_flame(&"meteor_fire", "Shell", ramp, 6)
		Kind.BOULDER:
			_set_solid(boulder(lerpf(0.6, 1.0, def.boulder_heat)))
		Kind.STONE:
			_set_solid(boulder(0.8, &"stone"))
		Kind.SHARD, Kind.LANCE, Kind.STALACTITE:
			_set_solid(ice(ICE_MODELS[kind]))
			_solid_mat.set_shader_parameter("ramp", ramp)
			_solid_mat.set_shader_parameter("intensity", def.body_intensity)
	if _solid_mat:
		_solid_mat.set_shader_parameter("seed", seed_f)
	for m: ShaderMaterial in _flames:
		m.set_shader_parameter("seed", seed_f)


## 0..1: lo cargado que está el hechizo en la mano.
func set_charge(charge: float) -> void:
	for m: ShaderMaterial in _flames:
		m.set_shader_parameter("heat", charge)
		m.set_shader_parameter("stretch", lerpf(0.7, 1.15, charge))
	match kind:
		Kind.METEOR:
			# La roca se pone al rojo con la carga.
			_solid_mat.set_shader_parameter("heat", lerpf(0.35, 1.0, charge))
		Kind.SHARD, Kind.LANCE, Kind.STALACTITE:
			_solid_mat.set_shader_parameter("charge", charge)


## Lo coloca cada fotograma. `radius`: medio lado del cuerpo plano (m, ya en el mundo). `travel`:
## hacia dónde vuela (cero en la mano). `away`: 0 en la mano, 1 ya lejos.
func pose(radius: float, travel: Vector3, away: float, delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var dir: Vector3 = HAND_DIR.get(kind, Vector3.UP)
	if cam:
		dir = cam.global_basis.orthonormalized() * dir
	var flying: bool = travel != Vector3.ZERO
	if flying:
		# Al soltarlo gira hacia la mira en los primeros metros, no de golpe.
		dir = dir.normalized().slerp(travel, smoothstep(0.0, 0.25, away))
	var flight_size: float = FLIGHT_SIZE.get(kind, 1.0)
	var size: float = radius * SIZE[kind] * lerpf(1.0, flight_size, away)
	_spin = wrapf(_spin + TAU * (SPIN.y if flying else SPIN.x) * delta, 0.0, TAU)
	if kind == Kind.STONE or kind == Kind.BOULDER:
		# Los cantos ruedan sobre sí mismos en vez de apuntar.
		_tumble = (
			(_tumble * Basis(Vector3(0.6, 0.77, 0.2).normalized(), delta * 1.4)).orthonormalized()
		)
		global_basis = _tumble.scaled(Vector3.ONE * size)
		return
	global_basis = (aim(dir) * Basis(Vector3.BACK, _spin)).scaled(Vector3.ONE * size)
	if kind == Kind.METEOR:
		_solid.rotate(Vector3(0.6, 0.8, 0.0), delta * 0.9)


## Se deshace al soltarlo o al llegar (0..1): el fuego en jirones; lo sólido desaparece, que sus
## trozos ya los pone el estallido.
func set_burst(k: float) -> void:
	for m: ShaderMaterial in _flames:
		m.set_shader_parameter("burst", k)
	if _solid:
		_solid.visible = k <= 0.0


## Base que mira (-Z) hacia `dir`, sin el caso imposible de mirar a plomo.
static func aim(dir: Vector3) -> Basis:
	var up: Vector3 = Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.BACK
	return Basis.looking_at(dir, up)


static func mesh(model: StringName, part: String = "Model") -> Mesh:
	var key: String = "%s/%s" % [model, part]
	if not _meshes.has(key):
		var scene: Node = SCENES[model].instantiate()
		_meshes[key] = (scene.find_child(part, true, false) as MeshInstance3D).mesh
		scene.free()
	return _meshes[key]


## Una malla de la capa de magia con su material propio.
static func instance(m: Mesh, shader: Shader, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = MagicLayer.MAGIC_LAYER
	return mi


## Roca al rojo (radio ~1).
static func rock(model: StringName) -> MeshInstance3D:
	return instance(mesh(model), ROCK_SHADER, 5)


## Piedra del suelo con vetas doradas; `heat` 1 las pone al rojo.
static func boulder(heat: float, model: StringName = &"boulder") -> MeshInstance3D:
	var r: MeshInstance3D = rock(model)
	var m: ShaderMaterial = r.material_override
	m.set_shader_parameter("rock_color", Color(0.3, 0.22, 0.15))
	m.set_shader_parameter("rock_light", Color(0.74, 0.59, 0.42))
	m.set_shader_parameter("hot_color", Color(0.95, 0.6, 0.2))
	m.set_shader_parameter("crack_color", Color(1.0, 0.86, 0.42))
	m.set_shader_parameter("burn", 0.35)
	m.set_shader_parameter("heat", heat)
	return r


static func ice(model: StringName) -> MeshInstance3D:
	return instance(mesh(model), ICE_SHADER, 5)


static func flame(model: StringName, part: String, priority: int) -> MeshInstance3D:
	var f: MeshInstance3D = instance(mesh(model, part), FLAME_SHADER, priority)
	(f.material_override as ShaderMaterial).set_shader_parameter("core", part == "Core")
	# Las lenguas ondean y se estiran en el shader, fuera de la caja de la malla.
	f.extra_cull_margin = 2.0
	return f


## Trozos que saltan, giran y caen (`bits_rock` o `bits_ice`), del color `from` al `to`; miden
## ~`size` metros. El que llama ajusta velocidad, tamaño y emisión.
static func bits(
	model: StringName, amount: int, size: float, from: Color, to: Color
) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 0.96
	p.emitting = false
	p.local_coords = false
	p.layers = MagicLayer.MAGIC_LAYER
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.0
	pm.direction = Vector3.UP
	pm.spread = 65.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 13.0
	pm.gravity = Vector3(0, -22.0, 0)
	pm.scale_min = 0.25 * size
	pm.scale_max = 0.9 * size
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -420.0
	pm.angular_velocity_max = 420.0
	pm.color_ramp = HdFx.color_ramp(PackedColorArray([from, to]), false)
	# Enteros casi toda la caída; al final menguan en vez de apagarse de golpe.
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.75, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	p.process_material = pm
	p.draw_pass_1 = mesh(model)
	var mat := ShaderMaterial.new()
	mat.shader = BITS_SHADER
	mat.render_priority = 6
	p.material_override = mat
	return p


func _set_solid(mi: MeshInstance3D) -> void:
	_solid = mi
	_solid_mat = mi.material_override
	add_child(mi)


func _add_flame(model: StringName, part: String, ramp: Texture2D, priority: int) -> void:
	var f: MeshInstance3D = flame(model, part, priority)
	var m: ShaderMaterial = f.material_override
	m.set_shader_parameter("ramp", ramp)
	_flames.append(m)
	add_child(f)
