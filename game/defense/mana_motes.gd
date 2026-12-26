class_name ManaMotes
extends Node3D
## El maná que suelta la horda: motas azules que saltan del bicho, se quedan un momento en el aire y
## vuelan solas al mago (nadie se pone a recoger fragmentos en mitad de una oleada). Cada una
## lleva su parte; se cobra al llegar. Todas en un solo dibujo.

signal collected(amount: int)

const POOL: int = 90
const HOVER_SEC: float = 0.45
const COLLECT_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_mana_drop_01.ogg"),
	preload("res://audio/sfx/sfx_mana_drop_02.ogg"),
	preload("res://audio/sfx/sfx_mana_drop_03.ogg"),
]

var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _age := PackedFloat32Array()
var _worth := PackedInt32Array()
var _next: int = 0
var _mm: MultiMesh
var _last_sfx: float = 0.0
var _now: float = 0.0
var _player: Node3D
var _busy: int = 0


func _ready() -> void:
	top_level = true
	_pos.resize(POOL)
	_vel.resize(POOL)
	_age.resize(POOL)
	_age.fill(-1.0)
	_worth.resize(POOL)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.62
	_mm.mesh = q
	_mm.instance_count = POOL
	for i: int in POOL:
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Motes"
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-130, -10, -130), Vector3(260, 80, 260))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = HdFx.soft_star()
	m.albedo_color = Color(0.5, 1.2, 2.4)
	mi.material_override = m
	add_child(mi)


## `amount` de maná en `at`, repartido en unas cuantas motas.
func drop(at: Vector3, amount: int, generous: int = 1) -> void:
	var n: int = clampi(mini(amount, 2 * generous), 1, 16)
	@warning_ignore("integer_division")
	var each: int = amount / n
	for k: int in n:
		var i: int = _next
		_next = (_next + 1) % POOL
		if _age[i] >= 0.0:
			_collect(i)
		_pos[i] = at
		_vel[i] = Vector3(randf_range(-2.5, 2.5), randf_range(3.5, 6.5), randf_range(-2.5, 2.5))
		_age[i] = 0.0
		_worth[i] = each + (amount - each * n if k == 0 else 0)
		_busy += 1
	set_process(true)


func _process(delta: float) -> void:
	_now += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	var to: Vector3 = _player.global_position + Vector3.UP * 1.0 if _player else Vector3.ZERO
	for i: int in POOL:
		if _age[i] < 0.0:
			continue
		_age[i] += delta
		var a: float = _age[i]
		if a < HOVER_SEC:
			_vel[i] *= 1.0 - 4.0 * delta
			_pos[i] += _vel[i] * delta
		else:
			var d: Vector3 = to - _pos[i]
			var speed: float = 10.0 + (a - HOVER_SEC) * 70.0
			if d.length() < speed * delta + 0.6:
				_collect(i)
				continue
			_vel[i] = _vel[i].lerp(d.normalized() * speed, minf(delta * 7.0, 1.0))
			_pos[i] += _vel[i] * delta
			if a > HOVER_SEC + 3.0:
				_collect(i)
				continue
		var s: float = 1.0 + 0.25 * sin(_now * 14.0 + float(i))
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s), _pos[i]))
	if _busy <= 0:
		set_process(false)


## Lo que siga volando se cobra ya (fin del día).
func collect_all() -> void:
	for i: int in POOL:
		if _age[i] >= 0.0:
			_collect(i)


func _collect(i: int) -> void:
	_age[i] = -1.0
	_busy -= 1
	_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	GameState.progression.mana += _worth[i]
	Events.mana_changed.emit(GameState.progression.mana)
	collected.emit(_worth[i])
	if _now - _last_sfx > 0.07:
		_last_sfx = _now
		AudioDirector.play_sfx(COLLECT_SFX[i % COLLECT_SFX.size()], -17.0, randf_range(1.2, 1.5))
