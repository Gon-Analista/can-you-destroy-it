class_name DoomScroll
extends Node3D
## El pergamino de DOOM. Cae del Núcleo recién roto, ardiendo, hasta delante del jugador; se clava
## en el aire a la altura de los ojos, se desenrolla y espera. Lleva escrito que no se use. Con F se
## coge y se aprende DOOM (`Doom`). Si se sale del juego sin cogerlo, sigue en el valle al volver.

signal taken

const SHEET_SHADER: Shader = preload("res://ending/doom/doom_sheet.gdshader")
const SHEET: Texture2D = preload("res://ending/doom/doom_sheet.png")
const TOON: Shader = preload("res://fx/toon.gdshader")
const GLOW: Shader = preload("res://fx/hd/hd_glow.gdshader")
const FALL_SFX: AudioStream = preload("res://audio/sfx/sfx_doom_scroll_fall_01.ogg")
const OPEN_SFX: AudioStream = preload("res://audio/sfx/sfx_doom_scroll_open_01.ogg")
const TAKE_SFX: AudioStream = preload("res://audio/sfx/sfx_doom_scroll_take_01.ogg")
const SIZE := Vector2(1.25, 1.95)
## Altura de lo alto del pergamino sobre el suelo y a cuánto se coge.
const HANG_Y: float = 2.75
const REACH: float = 4.2
const FALL_SEC: float = 4.6
const FALL_FROM: float = 58.0
const OPEN_SEC: float = 0.9
const C_BLOOD := Color(1.0, 0.1, 0.06)
const C_INK := Color(0.86, 0.03, 0.03)

var _body: Node3D
var _sheet_mat: ShaderMaterial
var _low_roll: MeshInstance3D
var _words: Array[Label3D] = []
var _light: OmniLight3D
var _halo: MeshInstance3D
var _embers: GPUParticles3D
var _smoke: GPUParticles3D
var _from: Vector3
var _to: Vector3
var _t: float = 0.0
## Segundos cayendo (-1: ya está en su sitio) y abriéndose.
var _fall: float = -1.0
var _open: float = -1.0
var _player: Node3D


func _ready() -> void:
	add_to_group(&"doom_scroll")
	_build()
	Events.locale_changed.connect(_relocalize)
	_relocalize()
	visible = false
	set_process(false)


## Cae desde `from` (el Núcleo) hasta colgar sobre `ground`.
func drop(from: Vector3, ground: Vector3) -> void:
	_to = ground + Vector3.UP * HANG_Y
	_from = from.lerp(_to + Vector3.UP * FALL_FROM, 0.5)
	_fall = 0.0
	_set_unroll(0.0)
	_wake(_from)
	AudioDirector.play_sfx(FALL_SFX, 0.0)


## Ya estaba en el valle (partida cargada).
func rest(ground: Vector3) -> void:
	_to = ground + Vector3.UP * HANG_Y
	_fall = -1.0
	_open = OPEN_SEC
	_set_unroll(1.0)
	_wake(_to)


func _wake(at: Vector3) -> void:
	global_position = at
	visible = true
	_embers.emitting = true
	_smoke.emitting = true
	set_process(true)


func is_waiting() -> bool:
	return visible and _fall < 0.0 and _open >= OPEN_SEC


func player_in_range() -> bool:
	if not is_waiting():
		return false
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if _player == null:
		return false
	var d: Vector3 = _player.global_position - global_position
	return Vector2(d.x, d.z).length() <= REACH and absf(d.y) < 6.0


func prompt() -> String:
	return tr("[F] COGER EL PERGAMINO PROHIBIDO")


func take() -> void:
	if not is_waiting():
		return
	AudioDirector.play_sfx(TAKE_SFX, 0.0)
	visible = false
	_embers.emitting = false
	_smoke.emitting = false
	set_process(false)
	taken.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and FreeMouse.playing() and player_in_range():
		get_viewport().set_input_as_handled()
		take()


func _process(delta: float) -> void:
	_t += delta
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		var d: Vector3 = cam.global_position - global_position
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(d.x, d.z), 1.0 - exp(-delta * 4.0))
	_sheet_mat.set_shader_parameter(&"clock", _t)
	var beat: float = 0.7 + 0.3 * sin(_t * 3.2)
	if _fall >= 0.0:
		_fall += delta
		var k: float = clampf(_fall / FALL_SEC, 0.0, 1.0)
		# Cae como una hoja: a bandazos anchos que se cierran, y frena al llegar.
		var sway: float = (1.0 - k) * (1.0 - k)
		var side := Vector3(sin(k * 11.0), 0.0, cos(k * 8.0)) * 9.0 * sway * smoothstep(0.0, 0.2, k)
		global_position = _from.lerp(_to, 1.0 - pow(1.0 - k, 1.7)) + side
		_body.rotation.z = sin(_fall * 4.2) * 0.9 * sway
		_body.rotation.x = cos(_fall * 3.1) * 0.7 * sway
		beat = 1.6
		if k >= 1.0:
			_fall = -1.0
			_open = 0.0
			_body.rotation = Vector3(0.0, _body.rotation.y, 0.0)
			AudioDirector.play_sfx(OPEN_SFX, 0.0)
			var foot: Vector3 = _to - Vector3.UP * HANG_Y
			ScreenDistortion.shock(foot, 16.0, 0.8, 0.8)
	elif _open < OPEN_SEC:
		_open = minf(OPEN_SEC, _open + delta)
		var u: float = _open / OPEN_SEC
		_set_unroll(1.0 - pow(1.0 - u, 3.0))
		beat = 1.0 + 1.6 * (1.0 - u)
	else:
		global_position = _to + Vector3.UP * sin(_t * 1.1) * 0.07
	_light.light_energy = 2.6 * beat
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"intensity", 0.34 * beat)


func _set_unroll(k: float) -> void:
	_sheet_mat.set_shader_parameter(&"unroll", maxf(k, 0.02))
	_low_roll.position.y = -k * SIZE.y
	for i: int in _words.size():
		_words[i].visible = k > (0.22 if i == 0 else 0.93)


func _relocalize() -> void:
	_words[0].text = "DOOM"
	_words[1].text = tr("NO USAR")


func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	_sheet_mat = ShaderMaterial.new()
	_sheet_mat.shader = SHEET_SHADER
	_sheet_mat.set_shader_parameter(&"sheet", SHEET)
	_sheet_mat.set_shader_parameter(&"height", SIZE.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 18
	for i: int in rows:
		for c: Vector2 in [
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
		]:
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(c.x, (float(i) + c.y) / float(rows)))
			st.add_vertex(Vector3((c.x - 0.5) * SIZE.x, 0.0, 0.0))
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	sheet.mesh = st.commit()
	sheet.material_override = _sheet_mat
	# La malla está plegada en y = 0: la caja real la pone el shader.
	sheet.custom_aabb = AABB(Vector3(-1, -2.2, -0.5), Vector3(2, 2.4, 1))
	_body.add_child(sheet)
	_body.add_child(_roll())
	_low_roll = _roll()
	_body.add_child(_low_roll)
	_words.append(_word(UiFonts.LOGO, 33, C_INK, -0.27, 0.0115))
	_words.append(_word(UiFonts.TITLE, 24, C_INK, -1.66, 0.0088))
	_light = OmniLight3D.new()
	_light.light_color = C_BLOOD
	_light.omni_range = 9.0
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, -0.9, 1.0)
	_body.add_child(_light)
	_halo = HdFx.quad(GLOW, 6.5, 2)
	var hm: ShaderMaterial = _halo.material_override
	hm.set_shader_parameter(&"color", C_BLOOD)
	hm.set_shader_parameter(&"cover", 0.0)
	_halo.position = Vector3(0.0, -0.95, -0.4)
	_body.add_child(_halo)
	_embers = HdFx.embers(
		36,
		0.07,
		PackedColorArray([Color(2.4, 0.9, 0.4), Color(2.0, 0.2, 0.1), Color(0.5, 0.0, 0.1)])
	)
	_embers.lifetime = 1.8
	_embers.local_coords = false
	_embers.position = Vector3(0.0, -1.1, -0.5)
	(_embers.process_material as ParticleProcessMaterial).emission_sphere_radius = 0.8
	_embers.emitting = false
	add_child(_embers)
	_smoke = HdFx.smoke(26, 1.5, Color(0.07, 0.01, 0.03))
	_smoke.one_shot = false
	_smoke.explosiveness = 0.0
	_smoke.lifetime = 2.2
	_smoke.local_coords = false
	_smoke.position = Vector3(0.0, -1.7, -0.9)
	_smoke.emitting = false
	add_child(_smoke)


## Un rodillo de hueso negro con pomos dorados.
func _roll() -> MeshInstance3D:
	var st: SurfaceTool = MeshKit.begin()
	var half: float = SIZE.x * 0.5
	var right := Vector3.RIGHT
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var paper := Color("#b08a5e")
	var bone := Color("#2a1420")
	var gold := Color("#e0a33a")
	var start: Vector3 = -right * (half + 0.04)
	MeshKit.add_prism(st, start, right, 0.095, SIZE.x + 0.08, 0.0, 8, paper, paper, rng)
	for s: float in [-1.0, 1.0]:
		var at: Vector3 = right * s * (half + 0.04)
		MeshKit.add_prism(st, at, right * s, 0.055, 0.12, 0.0, 6, bone, bone, rng)
		var knob: Vector3 = at + right * s * 0.1
		MeshKit.add_prism(st, knob, right * s, 0.09, 0.07, 0.08, 6, gold, gold, rng)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.commit(st)
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter(&"self_light", 0.15)
	mi.material_override = m
	return mi


func _word(font: Font, px: int, color: Color, y: float, pixel: float) -> Label3D:
	var l := Label3D.new()
	l.font = font
	l.font_size = px
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 6
	l.outline_modulate = Color("#1c0610")
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.position = Vector3(0.0, y, 0.07)
	l.double_sided = false
	l.render_priority = 2
	l.outline_render_priority = 1
	_body.add_child(l)
	return l
