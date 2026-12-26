class_name CritterRig
extends RefCounted
## Mallas y puntos de anclaje de una especie de bicho, sacados una vez por especie de su modelo de
## Blender (`critters/models/<id>.glb`, hecho con tools/blender/critters.py) y compartidos por todo
## el pool: cuerpo, boca (con la forma «Open»), lengua, dientes, patas, antenas, párpado y el
## esqueleto que enseña el rayo. Delante es -Z y el origen está a ras del suelo, entre los pies.

const MODELS: Dictionary[StringName, PackedScene] = {
	&"gelatin": preload("res://critters/models/gelatin.glb"),
	&"dienton": preload("res://critters/models/dienton.glb"),
	&"pelusin": preload("res://critters/models/pelusin.glb"),
	&"babosin": preload("res://critters/models/babosin.glb"),
	&"ciclope": preload("res://critters/models/ciclope.glb"),
}
const C_PUPIL := Color("#120e1a")
## Parte negra de la pupila (el resto, hasta el borde, es el iris).
const PUPIL_HOLE: float = 0.64

static var _cache: Dictionary[CritterDef, CritterRig] = {}

var body: ArrayMesh
var xray: ArrayMesh
var mouth: ArrayMesh
var tongue: ArrayMesh
## null si la especie no enseña dientes.
var teeth: ArrayMesh
## null si no tiene patas.
var leg: ArrayMesh
## null si los ojos no van en antenas.
var stalk: ArrayMesh
## Párpado: media cáscara de radio 1 (se escala al ojo) con el polo hacia -Z.
var lid: ArrayMesh
## Pupila con su iris: casquete de radio 1 que mira a -Z.
var pupil: ArrayMesh
## Ancla de cada ojo (la base de la antena o el centro del ojo) y su radio (m).
var eye_pos: PackedVector3Array = []
var eye_r: PackedFloat32Array = []
## Largo de las antenas de los ojos (0 = ojos pegados a la cara).
var stalk_len: float = 0.0
var mouth_pos := Vector3.ZERO
## Piezas sueltas que sólo traen los de la horda (null o vacío en los demás): armadura que se cae,
## lo que brilla, y alas y brazos (derecho e izquierdo) con el punto por el que giran.
var armor: ArrayMesh
var glow: ArrayMesh
var wings: Array[ArrayMesh] = []
var wing_pos: PackedVector3Array = []
var arms: Array[ArrayMesh] = []
var arm_pos: PackedVector3Array = []
## Cadera de cada pata.
var leg_pos: PackedVector3Array = []
var hit_center := Vector3.ZERO
var hit_radius: float = 0.4
var height: float = 1.0


## La de esta especie (se construye la primera vez).
static func for_def(def: CritterDef) -> CritterRig:
	if not _cache.has(def):
		var rig := CritterRig.new()
		rig._load(def)
		_cache[def] = rig
	return _cache[def]


func _load(def: CritterDef) -> void:
	var scene: PackedScene = def.model if def.model else MODELS[def.id]
	var model: Node = scene.instantiate()
	body = _part(model, ^"Body")
	xray = _part(model, ^"Xray")
	mouth = _part(model, ^"Mouth")
	tongue = _part(model, ^"Tongue")
	teeth = _part(model, ^"Teeth")
	leg = _part(model, ^"Leg")
	stalk = _part(model, ^"Stalk")
	lid = _part(model, ^"Lid")
	for i: int in Critter.MAX_EYES:
		var eye: Node3D = _find(model, "Eye%d" % i)
		if eye:
			eye_pos.append(eye.position)
			eye_r.append(eye.scale.x)
	for i: int in Critter.MAX_LEGS:
		var hip: Node3D = _find(model, "Hip%d" % i)
		if hip:
			leg_pos.append(hip.position)
	mouth_pos = _find(model, "MouthAt").position
	height = _find(model, "Top").position.y
	armor = _part(model, ^"Armor")
	glow = _part(model, ^"Glow")
	_pair(model, "Wing", wings, wing_pos)
	_pair(model, "Arm", arms, arm_pos)
	var hit: Node3D = _find(model, "Hit")
	var hit_at: Vector3 = hit.position if hit else Vector3.ZERO
	var hit_r: float = hit.scale.x if hit else 0.0
	var stalk_top: Node3D = _find(model, "StalkTop")
	if stalk:
		stalk_len = stalk_top.position.y if stalk_top else 0.3 * def.size
	model.free()
	pupil = pupil_mesh(def.iris_color)
	var s: float = def.size
	match def.shape:
		CritterDef.Shape.BLOB:
			_set_hit(Vector3(0.0, 0.42, 0.0) * s, 0.5 * s)
		CritterDef.Shape.TOOTHY:
			_set_hit(Vector3(0.0, 0.58, 0.0) * s, 0.42 * s)
		CritterDef.Shape.FUZZY:
			_set_hit(Vector3(0.0, 0.52, 0.0) * s, 0.45 * s)
		CritterDef.Shape.SLUG:
			_set_hit(Vector3(0.0, 0.3, -0.05) * s, 0.5 * s)
		CritterDef.Shape.CYCLOPS:
			_set_hit(Vector3(0.0, 0.58, 0.0) * s, 0.45 * s)
	if hit_r > 0.0:
		_set_hit(hit_at, hit_r)


## Pieza derecha e izquierda (`<name>R` y `<name>L`), si las trae.
static func _pair(
	model: Node, part: String, meshes: Array[ArrayMesh], at: PackedVector3Array
) -> void:
	for side: String in ["R", "L"]:
		var mi: MeshInstance3D = _find(model, part + side) as MeshInstance3D
		if mi:
			meshes.append(mi.mesh as ArrayMesh)
			at.append(mi.position)


func _set_hit(center: Vector3, radius: float) -> void:
	hit_center = center
	hit_radius = radius


static func _find(model: Node, part: String) -> Node3D:
	return model.find_child(part, true, false) as Node3D


static func _part(model: Node, part: NodePath) -> ArrayMesh:
	var mi: MeshInstance3D = _find(model, String(part)) as MeshInstance3D
	return mi.mesh as ArrayMesh if mi else null


## Casquete abombado: negro en el centro, iris de color (más claro abajo) y borde oscuro.
static func pupil_mesh(iris: Color) -> ArrayMesh:
	var radii: PackedFloat32Array = [0.0, 0.3, 0.52, PUPIL_HOLE, PUPIL_HOLE + 0.02, 0.91, 0.93, 1.0]
	var sides: int = 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in radii.size() - 1:
		for i: int in sides:
			for corner: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 0),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(0, 1),
			]:
				var ring: int = r + corner.x
				var a: float = TAU * float(i + corner.y) / float(sides)
				var rad: float = radii[ring]
				var col: Color = C_PUPIL
				if ring == 4 or ring == 5:
					col = iris.lerp(iris.lightened(0.45), 0.5 - 0.5 * sin(a))
				elif ring >= 6:
					col = iris.darkened(0.65)
				st.set_color(col)
				st.set_normal(Vector3.FORWARD)
				st.add_vertex(Vector3(cos(a) * rad, sin(a) * rad, rad * rad - 1.0))
	st.index()
	return st.commit()
