class_name FireBreath
extends MultiMeshInstance3D
## El chorro de fuego del dragón: bolas de fuego de dibujos animados (caras planas, sin luz)
## que salen de la boca, crecen por el camino y se apagan al llegar. Todas en un solo dibujo.

const POOL: int = 72
const LIFE: float = 0.62
const PER_SEC: float = 95.0
const C_HOT := Color(3.2, 2.6, 1.2)
const C_MID := Color(2.4, 0.95, 0.18)
const C_END := Color(0.5, 0.08, 0.05)

var _from: PackedVector3Array = []
var _to: PackedVector3Array = []
var _age: PackedFloat32Array = []
var _next: int = 0
var _owed: float = 0.0
var _live: int = 0


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_from.resize(POOL)
	_to.resize(POOL)
	_age.resize(POOL)
	_age.fill(-1.0)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	ball.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = ball
	multimesh.instance_count = POOL
	for i: int in POOL:
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	custom_aabb = AABB(Vector3(-120, -10, -120), Vector3(240, 60, 240))
	visible = false


## Sigue saliendo fuego de `from` hacia `to` (llamar cada fotograma mientras dure).
func pour(from: Vector3, to: Vector3, delta: float) -> void:
	visible = true
	_owed += PER_SEC * delta
	while _owed >= 1.0:
		_owed -= 1.0
		var wide := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		_from[_next] = from + wide * 0.18
		_to[_next] = to + wide * 1.5
		_age[_next] = 0.0
		_next = (_next + 1) % POOL


func _process(delta: float) -> void:
	if not visible:
		return
	_live = 0
	for i: int in POOL:
		if _age[i] < 0.0:
			continue
		_age[i] += delta / LIFE * lerpf(0.85, 1.15, float(i % 7) / 6.0)
		var k: float = _age[i]
		if k >= 1.0:
			_age[i] = -1.0
			multimesh.set_instance_transform(
				i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
			)
			continue
		_live += 1
		var at: Vector3 = _from[i].lerp(_to[i], 1.0 - pow(1.0 - k, 1.5))
		at.y += k * k * 0.8
		var r: float = lerpf(0.45, 2.0, k) * smoothstep(1.0, 0.72, k)
		var spin := Basis(Vector3.UP, float(i) + k * 5.0) * Basis(Vector3.RIGHT, float(i) * 2.0)
		multimesh.set_instance_transform(i, Transform3D(spin.scaled(Vector3.ONE * r), at))
		var c: Color = C_HOT.lerp(C_MID, smoothstep(0.05, 0.4, k)).lerp(
			C_END, smoothstep(0.6, 1, k)
		)
		multimesh.set_instance_color(i, c)
	if _live == 0:
		visible = false
