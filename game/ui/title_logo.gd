class_name TitleLogo
extends Control
## Logo de la pantalla de título: "CAN YOU" / "DESTROY IT" tallado letra a letra (ondulan a saltos,
## como pixel art, y un brillo las recorre) sobre astillas de cristal, y un "?" gigante de hielo que
## flota con destellos. Las piezas las dibuja `tools/title_art.py` (`TitleLogoPieces`).
## El "?" se puede golpear con el ratón: se agrieta con un tintineo, tiembla, suelta esquirlas y
## protesta; al quinto golpe estalla, se vuelve "!" un momento y se vuelve a formar.
## Abajo, eslóganes graciosos que se escriben solos y van cambiando.

const SHINE: Shader = preload("res://ui/title_logo.gdshader")
## Esquina del logotipo y sitio de los eslóganes (sobre la línea de la versión).
const AT := Vector2(18, 12)
const TAG_AT := Vector2(24, 322)
## Lo que tarda el brillo en volver a pasar, en píxeles que recorre.
const SWEEP_LOOP: float = 900.0
const SWEEP_SPEED: float = 260.0
const OUCH_SEC: float = 2.2
const HIT_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_crystal_hit_04.ogg"),
	preload("res://audio/sfx/sfx_crystal_hit_05.ogg"),
	preload("res://audio/sfx/sfx_crystal_hit_06.ogg"),
	preload("res://audio/sfx/sfx_crystal_hit_10.ogg"),
]
const SHATTER_SFX: AudioStream = preload("res://audio/sfx/sfx_crystal_surge_01.ogg")
const C_BG := Color("#14183a")
const C_ICE := Color("#c9f6ff")
const C_ICE_DARK := Color("#458fb8")
const C_CYAN := Color("#a5dae5")
const C_PINK := Color("#ff7ad9")
# i18n
const TAGLINES: PackedStringArray = [
	"UN APRENDIZ. UNA CHISPITA. UN CRISTAL DEL TAMAÑO DE UNA MONTAÑA.",
	"SPOILER: PROBABLEMENTE.",
	"TU MAESTRO DICE QUE NO. TU MAESTRO NO ESTÁ AQUÍ.",
	"NINGÚN CRISTAL FUE MALTRATADO. BUENO, UNO.",
	"RECOMENDADO POR 9 DE CADA 10 MAGOS SIN CEJAS.",
	"AHORA CON UN 100 % MÁS DE CHISPA.",
	"LA PREGUNTA ES RETÓRICA. CREEMOS.",
]
# i18n
const OUCH: PackedStringArray = [
	"¡EH!", "¡OYE, QUE DUELE!", "VALE, VALE...", "¿EN SERIO? ¿AL LOGO?", "¡ESTÁ BIEN! ¡SÍ PUEDES!"
]
const HITS_TO_SHATTER: int = 5

var _tag: Label
var _ouch: Label
var _ouch_t: float = 0.0
var _q_rect: Rect2
var _t: float = 0.0
var _tag_index: int = 0
var _tag_t: float = 0.0
var _hits: int = 0
var _shake: float = 0.0
var _shattered_t: float = 0.0
var _cracks: Array[PackedVector2Array] = []
var _parts_pos: PackedVector2Array = PackedVector2Array()
var _parts_vel: PackedVector2Array = PackedVector2Array()
var _parts_life: PackedFloat32Array = PackedFloat32Array()
var _parts_col: PackedColorArray = PackedColorArray()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	var shine := ShaderMaterial.new()
	shine.shader = SHINE
	material = shine
	var from: Rect2i = TitleLogoPieces.QUESTION[0][0]
	var to: Vector2i = TitleLogoPieces.QUESTION[0][1]
	_q_rect = Rect2(AT + Vector2(to), Vector2(from.size))
	_tag = _line(TAG_AT, C_CYAN)
	_ouch = _line(_q_rect.position + Vector2(_q_rect.size.x + 8, 8), C_PINK)
	_ouch.visible = false
	_tag_index = _rng.randi() % TAGLINES.size()
	_set_tag(tr(TAGLINES[_tag_index]))


func _line(at: Vector2, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override(&"font", UiFonts.BOLD)
	l.add_theme_font_size_override(&"font_size", UiFonts.SMALL)
	l.add_theme_color_override(&"font_color", col)
	UiFonts.outline(l, C_BG)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = at
	add_child(l)
	return l


## Vuelve a escribir la frase con el idioma nuevo.
func relocalize() -> void:
	_set_tag(tr(TAGLINES[_tag_index]))


func _set_tag(text: String) -> void:
	_tag.text = text
	_tag.visible_ratio = 0.0
	_tag_t = 0.0


func _gui_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and (event as InputEventMouseButton).pressed
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		and _q_rect.has_point((event as InputEventMouseButton).position)
	):
		_hit_question()
		accept_event()


## Golpear el "?": tintineo, temblor, grieta nueva, esquirlas y una protesta.
func _hit_question() -> void:
	if _shattered_t > 0.0:
		return
	_hits += 1
	_shake = 1.0
	AudioDirector.play_sfx(HIT_SFX[_rng.randi() % HIT_SFX.size()], -4.0, 1.0 + _hits * 0.06)
	_add_crack()
	_burst(_q_rect.get_center() + Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-12, 12)), 10)
	if _hits >= HITS_TO_SHATTER:
		# Estalla: lluvia de esquirlas, retumbe y un "!" triunfal un momento.
		_shattered_t = 2.6
		_burst(_q_rect.get_center(), 60)
		AudioDirector.play_sfx(SHATTER_SFX, -4.0, 1.3)
		_cracks.clear()
	_ouch.text = tr(OUCH[mini(_hits, OUCH.size()) - 1])
	_ouch.visible = true
	_ouch_t = OUCH_SEC


func _add_crack() -> void:
	var c: Vector2 = (
		_q_rect.get_center() + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-16, 16))
	)
	var line := PackedVector2Array()
	var p: Vector2 = c
	var dir: float = _rng.randf() * TAU
	line.append(p)
	for k: int in 5:
		dir += _rng.randf_range(-0.8, 0.8)
		p += Vector2(cos(dir), sin(dir)) * _rng.randf_range(3.0, 6.0)
		line.append(p.round())
	_cracks.append(line)


func _burst(at: Vector2, n: int) -> void:
	for k: int in n:
		var a: float = _rng.randf() * TAU
		_parts_pos.append(at)
		_parts_vel.append(Vector2(cos(a), sin(a)) * _rng.randf_range(30.0, 140.0) + Vector2(0, -50))
		_parts_life.append(_rng.randf_range(0.5, 1.1))
		var col: Color = [C_ICE, C_CYAN, C_ICE_DARK, Color.WHITE][k % 4]
		_parts_col.append(col)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var shine := material as ShaderMaterial
	shine.set_shader_parameter(&"sweep", fmod(_t * SWEEP_SPEED, SWEEP_LOOP) - 60.0)
	_shake = maxf(0.0, _shake - delta * 4.0)
	_ouch_t -= delta
	if _ouch_t <= 0.0:
		_ouch.visible = false
	if _shattered_t > 0.0:
		_shattered_t -= delta
		if _shattered_t <= 0.0:
			_hits = 0
			_burst(_q_rect.get_center(), 24)
	# Eslogan que se escribe solo; cambia cada pocos segundos.
	_tag_t += delta
	_tag.visible_ratio = clampf(_tag_t * 1.6, 0.0, 1.0)
	if _tag_t > 5.5:
		_tag_index = (_tag_index + 1) % TAGLINES.size()
		_set_tag(tr(TAGLINES[_tag_index]))
	_update_particles(delta)
	queue_redraw()


func _update_particles(delta: float) -> void:
	var i: int = 0
	while i < _parts_pos.size():
		_parts_life[i] -= delta
		if _parts_life[i] <= 0.0:
			_parts_pos.remove_at(i)
			_parts_vel.remove_at(i)
			_parts_life.remove_at(i)
			_parts_col.remove_at(i)
			continue
		_parts_vel[i] += Vector2(0, 220.0) * delta
		_parts_pos[i] += _parts_vel[i] * delta
		i += 1


## Dibuja el logotipo quieto en otra pantalla (la de carga), con la esquina en `at`.
static func draw_still(ci: CanvasItem, at: Vector2) -> void:
	var groups: Array[Array] = [
		TitleLogoPieces.BACK, TitleLogoPieces.SMALL, TitleLogoPieces.BIG, TitleLogoPieces.QUESTION
	]
	for group: Array[Array] in groups:
		for piece: Array in group:
			draw_piece(ci, piece, at)


static func draw_piece(ci: CanvasItem, piece: Array, at: Vector2) -> void:
	var from: Rect2i = piece[0]
	var to: Vector2i = piece[1]
	ci.draw_texture_rect_region(
		TitleLogoPieces.SHEET, Rect2(at + Vector2(to), Vector2(from.size)), Rect2(from)
	)


func _draw() -> void:
	# Las letras ondulan a saltos; el "?" flota y tiembla al golpearlo.
	var beat: float = floor(_t * 8.0) / 8.0
	draw_piece(self, TitleLogoPieces.BACK[0], AT)
	for i: int in TitleLogoPieces.SMALL.size():
		var y: float = roundf(sin(beat * 2.4 + i * 0.7 + 1.5))
		draw_piece(self, TitleLogoPieces.SMALL[i], AT + Vector2(0, y))
	for i: int in TitleLogoPieces.BIG.size():
		var y: float = roundf(sin(beat * 2.4 + i * 0.55) * 1.4)
		draw_piece(self, TitleLogoPieces.BIG[i], AT + Vector2(0, y))
	var off := Vector2(roundf(sin(_t * 70.0) * 3.0 * _shake), roundf(sin(beat * 1.6) * 2.0))
	var mark: Array[Array] = TitleLogoPieces.QUESTION
	if _shattered_t > 0.0:
		mark = TitleLogoPieces.BANG
	draw_piece(self, mark[0], AT + off)
	# Destellos en estrella alrededor del "?" (titilan a saltos).
	var step: int = int(_t * 6.0)
	for k: int in 6:
		var a: float = float(k) * 1.1 + 0.3
		var r: float = 34.0 + float((k * 7) % 11)
		var on: bool = (step + k * 3) % 5 < 2
		if on:
			var p: Vector2 = (_q_rect.get_center() + Vector2(cos(a), sin(a)) * r).round()
			var s: int = 1 + (k % 2)
			draw_rect(Rect2(p.x - s * 2, p.y, s * 4 + 1, 1), C_ICE)
			draw_rect(Rect2(p.x, p.y - s * 2, 1, s * 4 + 1), C_ICE)
	# Grietas del "?" (líneas de 1 píxel, oscuras con un filo claro).
	for line: PackedVector2Array in _cracks:
		for k: int in line.size() - 1:
			draw_line(line[k] + off, line[k + 1] + off, C_ICE_DARK, 1.0)
			draw_line(
				line[k] + off + Vector2(1, 0), line[k + 1] + off + Vector2(1, 0), Color.WHITE, 1.0
			)
	for i: int in _parts_pos.size():
		draw_rect(Rect2(_parts_pos[i].round(), Vector2(2, 2)), _parts_col[i])
