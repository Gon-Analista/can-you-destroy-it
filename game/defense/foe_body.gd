class_name FoeBody
extends Node3D
## El cuerpo de uno de la horda: su modelo de Blender con esqueleto (una sola malla: un dibujo por
## bicho, más la armadura si la lleva) y sus animaciones. `Foe` le dice qué hacer (`act`) y a qué
## ritmo, y pone encima lo que depende del momento: la mirada, los párpados, la boca y el gesto de
## cabeza. No se procesa solo: lo mueve `tick()`, y los que están lejos se mueven a saltos.

const LOOPS: PackedStringArray = ["walk", "idle", "stun", "flail"]
const EYES: int = 2
## Pasan antes a su malla ligera: a 640x360 no se nota y con cincuenta a la vez ahorra la mitad.
const LOD_BIAS: float = 0.2
const SP_POWER: StringName = &"power"

var skeleton: Skeleton3D
var armor: MeshInstance3D
var xray: MeshInstance3D
## Animación en marcha.
var action: StringName = &""
## Lo que avanza en una vuelta de «walk» (m, sin contar la escala del papel).
var stride: float = 1.0
var def: CritterDef

var _anim: AnimationPlayer
var _skin: Array[MeshInstance3D] = []
var _eye: PackedInt32Array = PackedInt32Array()
var _pupil: PackedInt32Array = PackedInt32Array()
var _lid: PackedInt32Array = PackedInt32Array()
var _jaw: int = -1
var _head: int = -1
var _sling: int = -1
var _sling_at := Vector3.ZERO
var _jaw_rest := Transform3D.IDENTITY
var _jaw_open := Transform3D.IDENTITY
var _lid_rest: Array[Basis] = []


func setup(p_def: CritterDef, material: Material) -> void:
	def = p_def
	var model: Node3D = def.model.instantiate() as Node3D
	add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_anim.deterministic = true
	for id: String in LOOPS:
		if _anim.has_animation(id):
			_anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR
	xray = model.find_child("Xray", true, false) as MeshInstance3D
	xray.visible = false
	armor = model.find_child("Armor", true, false) as MeshInstance3D
	_skin.append(model.find_child("Body", true, false) as MeshInstance3D)
	if armor:
		_skin.append(armor)
	for m: MeshInstance3D in _skin + [xray]:
		m.material_override = material
		m.lod_bias = LOD_BIAS
	for i: int in EYES:
		_eye.append(skeleton.find_bone("eye%d" % i))
		_pupil.append(skeleton.find_bone("pupil%d" % i))
		_lid.append(skeleton.find_bone("lid%d" % i))
		_lid_rest.append(_lid_turn(i, def.lid_open_deg, 1.0).inverse())
	stride = maxf((model.find_child("Stride", true, false) as Node3D).position.z, 0.05)
	_jaw = skeleton.find_bone("jaw")
	_head = skeleton.find_bone("head")
	for n: Node in model.find_children("Sling_*", "", true, false):
		_sling = skeleton.find_bone(String(n.name).trim_prefix("Sling_"))
		_sling_at = (n as Node3D).position - skeleton.get_bone_global_rest(_sling).origin
	# La boca abierta del todo es el final de «mouth».
	_jaw_rest = skeleton.get_bone_rest(_jaw)
	_anim.play(&"mouth")
	_anim.seek(_anim.get_animation(&"mouth").length, true)
	_jaw_open = skeleton.get_bone_pose(_jaw)
	_anim.stop()
	skeleton.reset_bone_poses()


func body_mesh() -> MeshInstance3D:
	return _skin[0]


func has(id: StringName) -> bool:
	return _anim.has_animation(id)


## Pasa a la animación `id`, fundiéndola en `blend` s. Repetir la que ya está en marcha no hace
## nada.
func act(id: StringName, blend: float = 0.15, again: bool = false) -> void:
	if action == id and not again:
		return
	action = id
	if again:
		_anim.stop(true)
	_anim.play(id, blend)


## Avanza `delta` s; la animación en marcha da `turns` vueltas en ese tiempo.
func tick(delta: float, turns: float) -> void:
	if delta <= 0.0:
		_anim.advance(0.0)
		return
	_anim.speed_scale = (
		turns * _anim.current_animation_length / delta if _anim.is_playing() else 1.0
	)
	_anim.advance(delta)


## Por dónde va la vuelta (0..1).
func phase() -> float:
	return (
		_anim.current_animation_position / _anim.current_animation_length
		if _anim.is_playing()
		else 1.0
	)


## Rayos X: el esqueleto de dibujos animados en vez de la piel.
func show_bones(on: bool) -> void:
	_skin[0].visible = not on
	xray.visible = on


func clip_sec(id: StringName) -> float:
	return _anim.get_animation(id).length


func paint(param: StringName, value: Variant) -> void:
	for m: MeshInstance3D in _skin:
		m.set_instance_shader_parameter(param, value)


# --- Encima de la animación -----------------------------------------------------------------


## `k`: 0 = cerrada, 1 = abierta del todo.
func mouth(k: float) -> void:
	skeleton.set_bone_pose(_jaw, _jaw_rest.interpolate_with(_jaw_open, clampf(k, 0.0, 1.1)))


## Gira la cabeza sobre lo que haga la animación (rad). Sólo después de `tick()`.
func nod(pitch: float, yaw: float) -> void:
	var q: Quaternion = skeleton.get_bone_pose_rotation(_head)
	skeleton.set_bone_pose_rotation(_head, Quaternion.from_euler(Vector3(pitch, yaw, 0.0)) * q)


## El ojo `i`: hacia dónde mira la pupila (-1..1), lo que sale (`bulge`), su tamaño y lo cerrado.
func eye(i: int, gaze: Vector2, bulge: float, pupil: float, open_deg: float, closed: float) -> void:
	skeleton.set_bone_pose_scale(_eye[i], Vector3.ONE * bulge)
	var look := Vector3(gaze.x, gaze.y, -sqrt(maxf(0.0, 1.0 - gaze.length_squared())))
	skeleton.set_bone_pose_rotation(_pupil[i], Quaternion(Vector3.FORWARD, look.normalized()))
	skeleton.set_bone_pose_scale(_pupil[i], Vector3(pupil, pupil, 1.0))
	var lid: Basis = _lid_turn(i, open_deg, 1.0 - closed) * _lid_rest[i]
	skeleton.set_bone_pose_rotation(_lid[i], lid.get_rotation_quaternion())


func _lid_turn(i: int, open_deg: float, open: float) -> Basis:
	var tilt: float = def.lid_tilt_deg * (1.0 if i == 0 else -1.0) * open
	var angle: float = lerpf(Critter.LID_CLOSED_DEG, 90.0 + open_deg, open)
	return Basis.from_euler(Vector3(deg_to_rad(angle), 0.0, deg_to_rad(tilt)))


func bone_at(bone: int) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


func eye_at(i: int) -> Vector3:
	return bone_at(_eye[i])


func eye_basis(i: int) -> Basis:
	return (skeleton.global_basis * skeleton.get_bone_global_pose(_eye[i]).basis).orthonormalized()


func mouth_at() -> Vector3:
	return bone_at(_jaw)


## De dónde sale lo que lanza (la cuchara de la catapulta).
func sling_at() -> Vector3:
	if _sling < 0:
		return mouth_at()
	return skeleton.global_transform * (skeleton.get_bone_global_pose(_sling) * _sling_at)
