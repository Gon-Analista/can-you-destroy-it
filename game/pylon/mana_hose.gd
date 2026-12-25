class_name ManaHose
extends Node3D
## El tubo que va de la ventosa del trasero del Tragón al Pilón. Cada bocado digerido sale como un
## bulto de maná brillante (más gordo cuanto mayor era el cristal), recorre el tubo y, al llegar,
## avisa con `arrived`. Su malla está en coordenadas del Pilón (`tools/blender/glutton.py`).

signal arrived(types: Array[ShardType])

const SHADER: Shader = preload("res://pylon/mana_hose.gdshader")
## Los mismos que `BLOBS` en el shader.
const BLOBS: int = 12
## Un bulto recién salido (recorrido menor que esto) aún admite más cristales.
const MERGE_BEFORE: float = 0.1

## Segundos que tarda el maná en llegar al Pilón.
@export var travel_sec: float = 0.75

var _mat: ShaderMaterial
var _rings: MeshInstance3D
var _lift: float = 0.0
var _blobs: PackedVector2Array = []
var _cargo: Array[Array] = []
var _last: int = -1
var _busy: int = 0


func setup(model: PackedScene, metal: Material) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_blobs.resize(BLOBS)
	for i: int in BLOBS:
		var empty: Array[ShardType] = []
		_cargo.append(empty)
	_mat.set_shader_parameter("blobs", _blobs)
	ModelKit.add(self, model, &"Hose", _mat)
	_rings = ModelKit.add(self, model, &"HoseRings", metal)
	_rings.set_instance_shader_parameter(&"breeze", 0.0)


## Levanta el extremo de la ventosa cuando el Tragón salta (m).
func lift(height: float) -> void:
	if height == _lift:
		return
	_lift = height
	_mat.set_shader_parameter("lift", height)
	_rings.set_instance_shader_parameter(&"drag", Vector3(0.0, height, 0.0))


func is_busy() -> bool:
	return _busy > 0


## Echa el maná de un cristal al tubo. `radius` (m) es lo que medía: cuánto abulta.
func push(type: ShardType, radius: float) -> void:
	var fat: float = clampf(radius * 0.3, 0.07, 0.3)
	var slot: int = -1
	if _last >= 0 and _blobs[_last].y > 0.0 and _blobs[_last].x < MERGE_BEFORE:
		slot = _last
	else:
		for i: int in BLOBS:
			if _blobs[i].y <= 0.0:
				slot = i
				_blobs[i].x = 0.0
				_busy += 1
				break
	if slot < 0:
		# Tubo lleno (sólo si se tragan cientos de golpe): entra directo.
		arrived.emit([type] as Array[ShardType])
		return
	_last = slot
	_blobs[slot].y = maxf(_blobs[slot].y, fat)
	_cargo[slot].append(type)


func _process(delta: float) -> void:
	if _busy == 0:
		return
	for i: int in BLOBS:
		if _blobs[i].y <= 0.0:
			continue
		_blobs[i].x += delta / travel_sec
		if _blobs[i].x < 1.0:
			continue
		_blobs[i] = Vector2.ZERO
		_busy -= 1
		var types: Array[ShardType] = []
		types.assign(_cargo[i])
		_cargo[i].clear()
		arrived.emit(types)
	_mat.set_shader_parameter("blobs", _blobs)
