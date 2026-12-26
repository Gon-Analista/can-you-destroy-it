class_name HandRig
extends RefCounted
## Pone una mano 3D en una pose escrita en grados, con el mismo formato que las del modelo
## (`tools/blender/hand_poses.py`), para gestos que manda el juego y no una animación.
## La pose es una lista de 29 números: giro del brazo (0 = palma al jugador, 90 = palma hacia el
## centro, 180 = dorso), cuánto se aleja, cuánto se inclina hacia el centro, muñeca (flexión y
## desvío); por dedo del índice al meñique: nudillo, media, punta y apertura; pulgar: oponer, abrir,
## nudillo y punta; ahuecar la palma (0..1); y centímetros (derecha, fondo, arriba).

const FINGERS: Array[StringName] = [&"index", &"middle", &"ring", &"pinky"]
const CUP_DEG: PackedFloat32Array = [0.0, 3.0, 9.0, 16.0]
const LENGTH: int = 29

var _skeleton: Skeleton3D
var _bones: Dictionary[StringName, int] = {}


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	for i: int in skeleton.get_bone_count():
		_bones[StringName(skeleton.get_bone_name(i))] = i


func apply(p: PackedFloat32Array) -> void:
	_turn(&"arm", _y(p[2]) * _x(-p[1]) * _z(p[0]))
	_turn(&"hand", _x(p[3]) * _y(p[4]))
	for i: int in 4:
		var f: String = FINGERS[i]
		var at: int = 5 + 4 * i
		var knuckle: Vector3 = _along(StringName(f + "_1"))
		var lean: float = rad_to_deg(atan2(knuckle.x, knuckle.y))
		# Al cerrar el puño los dedos convergen: la apertura se pierde con la flexión.
		var spread: float = p[at + 3] * cos(deg_to_rad(clampf(p[at], 0.0, 85.0))) - lean
		_turn(StringName(f + "_0"), _bend(f + "_0", Vector3(0.25, 0.0, 1.0), p[25] * CUP_DEG[i]))
		_turn(StringName(f + "_1"), _y(-spread - 2.0 * lean) * _bend(f + "_1", Vector3.BACK, p[at]))
		_turn(StringName(f + "_2"), _bend(f + "_2", Vector3.BACK, p[at + 1]))
		_turn(StringName(f + "_3"), _bend(f + "_3", Vector3.BACK, p[at + 2]))
	var into := Vector3(0.86, 0.25, 0.42)
	_turn(
		&"thumb_1",
		(
			_bend("thumb_1", Vector3(0.55, 0.1, 1.0), p[21])
			* _bend("thumb_1", Vector3(-1.0, 0.0, -0.1), p[22])
		)
	)
	_turn(&"thumb_2", _bend("thumb_2", into, p[23]))
	_turn(&"thumb_3", _bend("thumb_3", into, p[24]))
	_skeleton.set_bone_pose_position(
		_bones[&"root"],
		_skeleton.get_bone_rest(_bones[&"root"]).origin + Vector3(p[26], p[28], -p[27]) * 0.01
	)


## Gira un hueso respecto a su reposo; `turn`, en ejes del modelo.
func _turn(bone: StringName, turn: Basis) -> void:
	var i: int = _bones[bone]
	var g: Basis = _skeleton.get_bone_global_rest(i).basis.orthonormalized()
	var local: Basis = _skeleton.get_bone_rest(i).basis.orthonormalized() * (g.inverse() * turn * g)
	_skeleton.set_bone_pose_rotation(i, local.get_rotation_quaternion())


## Hacia dónde apunta un hueso en reposo.
func _along(bone: StringName) -> Vector3:
	return _skeleton.get_bone_global_rest(_bones[bone]).basis.y.normalized()


## Doblar un hueso `deg` grados hacia `toward`.
func _bend(bone: String, toward: Vector3, deg: float) -> Basis:
	return Basis(_along(StringName(bone)).cross(toward).normalized(), deg_to_rad(deg))


# Los ejes de Blender (x, y, z) son aquí (x, -z, y).
func _x(deg: float) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(deg))


func _y(deg: float) -> Basis:
	return Basis(Vector3.FORWARD, deg_to_rad(deg))


func _z(deg: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(deg))
