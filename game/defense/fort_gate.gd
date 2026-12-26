class_name FortGate
extends Node3D
## Una puerta del castillo: una barrera de luz que deja pasar al mago y a sus hechizos, pero no a la
## horda. Se agrieta y enrojece según aguanta y, a cero, estalla en trozos de luz: el camino a la
## torre queda abierto hasta que se vuelva a levantar.

signal broken(gate: FortGate)

const SHADER: Shader = preload("res://defense/barrier.gdshader")
const HIT_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_crystal_hit_02.ogg"),
	preload("res://audio/sfx/sfx_crystal_hit_05.ogg"),
	preload("res://audio/sfx/sfx_crystal_hit_08.ogg"),
]
const BREAK_SFX: AudioStream = preload("res://audio/sfx/sfx_core_crack_01.ogg")
const RAISE_SFX: AudioStream = preload("res://audio/sfx/sfx_mana_column_01.ogg")
const C_FULL := Color("#7cc4ff")
const C_LOW := Color("#ff5a5a")
## Cada nivel de la puerta, su color.
const C_LEVELS: PackedColorArray = [
	Color("#7cc4ff"), Color("#7cf0ff"), Color("#9d8bff"), Color("#ff8be0"), Color("#ffd27a")
]
const SHARDS: int = 26

var road: int = 0
var hp: float = 100.0
var max_hp: float = 100.0
## Hoy viene la horda por aquí (si no, la barrera duerme, más tenue).
var awake: bool = true

var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _light: OmniLight3D
var _shards: GPUParticles3D
var _flash: float = 0.0
var _raise: float = 1.0
var _raise_speed: float = 1.4
var _voice: AudioStreamPlayer3D
var _color: Color = C_FULL
var _last_sfx: float = -1.0
var _t: float = 0.0


func setup(p_road: int) -> void:
	road = p_road
	transform = FortLayout.wall_frame(FortLayout.gate_side(road))
	_mesh = MeshInstance3D.new()
	_mesh.name = "Barrier"
	_mesh.mesh = _arch_mesh()
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mesh.material_override = _mat
	_mesh.position.z = FortLayout.WARD_R - FortLayout.APOTHEM
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 2.2, FortLayout.WARD_R - FortLayout.APOTHEM + 0.6)
	_light.omni_range = 8.0
	_light.shadow_enabled = false
	add_child(_light)
	_shards = HdFx.sparks(SHARDS, 9.0, 0.16, PackedColorArray([Color(1.2, 1.7, 2.2), C_FULL]))
	_shards.position = Vector3(0.0, 1.9, FortLayout.WARD_R - FortLayout.APOTHEM)
	add_child(_shards)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = &"SFX"
	_voice.unit_size = 14.0
	_voice.max_distance = 120.0
	_voice.position.y = 2.0
	add_child(_voice)
	_show()


## El arco de la puerta relleno (medio punto sobre jambas), en su plano.
static func _arch_mesh() -> ArrayMesh:
	var pts: PackedVector2Array = [Vector2(-FortLayout.WARD_HALF, 0.0)]
	for k: int in 17:
		var a: float = PI - PI * float(k) / 16.0
		pts.append(
			Vector2(cos(a) * FortLayout.WARD_HALF, 2.0 + sin(a) * (FortLayout.GATE_TOP - 1.9))
		)
	pts.append(Vector2(FortLayout.WARD_HALF, 0.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in Geometry2D.triangulate_polygon(pts):
		st.set_normal(Vector3.BACK)
		st.add_vertex(Vector3(pts[i].x, pts[i].y, 0.0))
	return st.commit()


func color() -> Color:
	return _color


## Recién reforzada: la luz vuelve a subir despacio desde el suelo, al paso de la obra.
func raise_up() -> void:
	_raise = 0.0
	_raise_speed = 1.0 / (FortWorks.SEC * FortWorks.LAND)


func is_up() -> bool:
	return hp > 0.0


func ratio() -> float:
	return clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)


## La levanta con `p_max` de aguante y `k` de él ya puesto.
func raise(p_max: float, level: int, k: float = 1.0, loud: bool = false) -> void:
	var was_up: bool = hp > 0.0
	max_hp = p_max
	hp = p_max * k
	_color = C_LEVELS[clampi(level, 0, C_LEVELS.size() - 1)]
	_mat.set_shader_parameter("color", _color)
	if loud or not was_up:
		_raise = 0.0
	if loud:
		_play(RAISE_SFX, -2.0, 1.1)
	_show()


func hurt(amount: float, at: Vector3) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_flash = 1.0
	var local: Vector3 = to_local(at)
	_mat.set_shader_parameter(
		"hit_at", Vector2(clampf(local.x, -2.8, 2.8), clampf(local.y, 0.4, 3.4))
	)
	if _t - _last_sfx > 0.09:
		_last_sfx = _t
		_play(HIT_SFX[randi() % HIT_SFX.size()], -7.0, lerpf(0.62, 0.95, ratio()))
	if hp <= 0.0:
		_shatter()
	_show()


func heal(amount: float) -> void:
	if hp > 0.0:
		hp = minf(max_hp, hp + amount)
		_show()


func _shatter() -> void:
	_play(BREAK_SFX, 4.0, 0.9)
	_shards.restart()
	ScreenDistortion.shock(global_position + Vector3.UP * 2.0, 7.0, 0.7)
	broken.emit(self)


func _play(s: AudioStream, db: float, pitch: float) -> void:
	_voice.stream = SoundTakes.of(s)
	_voice.volume_db = db
	_voice.pitch_scale = pitch * randf_range(0.96, 1.04)
	_voice.play()


func _show() -> void:
	_mesh.visible = hp > 0.0
	_mat.set_shader_parameter("health", ratio())
	_light.light_color = C_LOW.lerp(_color, smoothstep(0.15, 0.6, ratio()))


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	_raise = minf(1.0, _raise + delta * _raise_speed)
	if _raise >= 1.0 and _raise_speed != 1.4:
		_raise_speed = 1.4
		_flash = 1.0
	_mat.set_shader_parameter("flash", _flash)
	_mat.set_shader_parameter("raise", _raise)
	_mat.set_shader_parameter("strength", 1.0 if awake else 0.5)
	_light.light_energy = (0.7 + _flash * 1.6) * _raise if hp > 0.0 else 0.0
