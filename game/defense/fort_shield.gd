class_name FortShield
extends Node3D
## El escudo del castillo: una cúpula de luz que lo cubre entero. Deja pasar al mago y a sus
## hechizos, pero no a la horda, venga por donde venga (tampoco a la que vuela). Se enrojece y
## pierde celdas según aguanta y, a cero, se desmorona: hasta que se vuelva a levantar, el cristal
## de la azotea queda al alcance de cualquiera.

signal broken

const SHADER: Shader = preload("res://defense/dome.gdshader")
const HIT_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_crystal_hit_02.ogg"),
	preload("res://audio/sfx/sfx_crystal_hit_05.ogg"),
	preload("res://audio/sfx/sfx_crystal_hit_08.ogg"),
]
const BREAK_SFX: AudioStream = preload("res://audio/sfx/sfx_core_crack_01.ogg")
const RAISE_SFX: AudioStream = preload("res://audio/sfx/sfx_mana_column_01.ogg")
## Cada nivel del escudo, su color.
const C_LEVELS: PackedColorArray = [
	Color("#7cc4ff"), Color("#7cf0ff"), Color("#9d8bff"), Color("#ff8be0"), Color("#ffd27a")
]
const HITS: int = 6
const FAR: float = 9.0
## Dos golpes más juntos que esto (m) comparten onda.
const NEAR: float = 4.0
const SHARDS: int = 64
const SEGMENTS: int = 112
const RINGS: int = 36
const GONE_SEC: float = 0.9

var hp: float = 100.0
var max_hp: float = 100.0

var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _shards: GPUParticles3D
var _raise: float = 1.0
var _raise_speed: float = 0.7
var _gone: float = 1.0
var _voice: AudioStreamPlayer3D
var _color: Color = C_LEVELS[0]
var _last_sfx: float = -1.0
var _t: float = 0.0
var _hits := PackedVector4Array()
var _next_hit: int = 0


func _ready() -> void:
	for i: int in HITS:
		_hits.append(Vector4(0.0, 0.0, 0.0, FAR))
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(
		"size", Vector3(FortLayout.DOME_W, FortLayout.DOME_H, FortLayout.DOME_D)
	)
	_mesh = MeshInstance3D.new()
	_mesh.name = "Dome"
	_mesh.mesh = _dome_mesh()
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_shards = HdFx.sparks(SHARDS, 11.0, 0.3, PackedColorArray([Color(1.2, 1.7, 2.2), _color]))
	add_child(_shards)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = &"SFX"
	_voice.unit_size = 24.0
	_voice.max_distance = 160.0
	add_child(_voice)
	_show()


## La bóveda, abierta por abajo: una superelipse ancha y casi plana por delante (ver `FortLayout`).
static func _dome_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in RINGS + 1:
		var y: float = FortLayout.DOME_H * sin(PI * 0.5 * float(j) / float(RINGS))
		for i: int in SEGMENTS + 1:
			st.add_vertex(_on_dome(TAU * float(i) / float(SEGMENTS), y))
	for j: int in RINGS:
		for i: int in SEGMENTS:
			var v: int = j * (SEGMENTS + 1) + i
			for k: int in [v, v + 1, v + SEGMENTS + 1, v + 1, v + SEGMENTS + 2, v + SEGMENTS + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


static func _on_dome(a: float, y: float) -> Vector3:
	var p: float = FortLayout.DOME_POW
	var d := Vector2(cos(a), sin(a))
	d *= FortLayout.dome_k(y) / pow(pow(absf(d.x), p) + pow(absf(d.y), p), 1.0 / p)
	return Vector3(d.x * FortLayout.DOME_W, y, d.y * FortLayout.DOME_D)


func color() -> Color:
	return _color


## Recién reforzado: la luz vuelve a subir despacio desde el suelo, al paso de la obra.
func raise_up() -> void:
	_raise = 0.0
	_raise_speed = 1.0 / FortWorks.SEC


func is_up() -> bool:
	return hp > 0.0


func ratio() -> float:
	return clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)


## Lo levanta con `p_max` de aguante y `k` de él ya puesto.
func raise(p_max: float, level: int, k: float = 1.0, loud: bool = false) -> void:
	var was_up: bool = hp > 0.0
	max_hp = p_max
	hp = p_max * k
	_gone = 0.0
	_color = C_LEVELS[clampi(level, 0, C_LEVELS.size() - 1)]
	_mat.set_shader_parameter("color", _color)
	if loud or not was_up:
		_raise = 0.0
		_raise_speed = 0.7
	if loud:
		_play(RAISE_SFX, Vector3.UP * 14.0, 2.0, 0.9)
	_show()


## Le pegan en `at` (m, en el mundo).
func hurt(amount: float, at: Vector3) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_ripple(at)
	if _t - _last_sfx > 0.09:
		_last_sfx = _t
		_play(HIT_SFX[randi() % HIT_SFX.size()], at, -5.0, lerpf(0.62, 0.95, ratio()))
	if hp <= 0.0:
		_shatter(at)
	_show()


func heal(amount: float) -> void:
	if hp > 0.0:
		hp = minf(max_hp, hp + amount)
		_show()


func _ripple(at: Vector3) -> void:
	var slot: int = _next_hit
	for i: int in HITS:
		var h: Vector4 = _hits[i]
		if h.w < 0.25 and Vector3(h.x, h.y, h.z).distance_to(at) < NEAR:
			return
	_next_hit = (_next_hit + 1) % HITS
	_hits[slot] = Vector4(at.x, at.y, at.z, 0.0)


func _shatter(at: Vector3) -> void:
	_play(BREAK_SFX, at, 7.0, 0.75)
	AudioDirector.play_sfx(BREAK_SFX, -4.0, 0.6)
	_shards.position = at
	_shards.restart()
	ScreenDistortion.shock(at, 22.0, 0.9, 0.9)
	broken.emit()


func _play(s: AudioStream, at: Vector3, db: float, pitch: float) -> void:
	_voice.position = at
	_voice.stream = SoundTakes.of(s)
	_voice.volume_db = db
	_voice.pitch_scale = pitch * randf_range(0.96, 1.04)
	_voice.play()


func _show() -> void:
	_mat.set_shader_parameter("health", ratio() if hp > 0.0 else 1.0)


func _process(delta: float) -> void:
	_t += delta
	_raise = minf(1.0, _raise + delta * _raise_speed)
	_gone = 0.0 if hp > 0.0 else minf(1.0, _gone + delta / GONE_SEC)
	_mesh.visible = _gone < 1.0
	if not _mesh.visible:
		return
	for i: int in HITS:
		_hits[i].w = minf(FAR, _hits[i].w + delta)
	_mat.set_shader_parameter("hits", _hits)
	_mat.set_shader_parameter("raise", _raise)
	_mat.set_shader_parameter("gone", _gone)
