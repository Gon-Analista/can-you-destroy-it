class_name DaySheet
extends Control
## El resumen del día ganado, por encima de todo lo demás (también de la mira y del cursor). Las
## cuentas van saliendo una a una; un clic (o Espacio, o Intro) lo quita. Si no se toca, se va
## solo.

signal closed

const W: float = 300.0
const ROW: float = 17.0
const PAD: float = 14.0
const TITLE_H: float = 34.0
const FOOT_H: float = 20.0
const FIRST_ROW: float = 0.45
const EACH_ROW: float = 0.22
## Lo que tarda en hacer caso a un clic.
const DEAF: float = 0.6
const FADE: float = 0.25
const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")

const C_DIM := Color("#a79bd8")

var is_open: bool = false

var _title: Label
var _sub: Label
var _foot: Label
var _names: Array[Label] = []
var _values: Array[Label] = []
var _rows: int = 0
var _share: float = 0.0
var _color: Color = DefenseHud.C_GREEN
var _t: float = 0.0
var _left: float = 0.0
var _shown: int = 0
var _leaving: float = -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_title = _label(UiFonts.TITLE, UiFonts.BIG, DefenseHud.C_GREEN, 1)
	_sub = _label(UiFonts.BOLD, UiFonts.SMALL, DefenseHud.C_GOLD, 1)
	_foot = _label(UiFonts.BOLD, UiFonts.SMALL, C_DIM, 1)
	for i: int in 7:
		_names.append(_label(UiFonts.BOLD, UiFonts.SMALL, DefenseHud.C_TEXT, 0))
		_values.append(_label(UiFonts.BOLD, UiFonts.SMALL, DefenseHud.C_GOLD, 2))


func _label(font: Font, font_size: int, col: Color, align: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align as HorizontalAlignment
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", col)
	UiFonts.outline(l, DefenseHud.C_BG)
	add_child(l)
	return l


## `rows`: [texto, valor] de cada cuenta. `mage`: qué parte del daño fue del mago (0..1).
func open(title: String, sub: String, col: Color, rows: Array[Array], mage: float) -> void:
	_title.text = title
	_title.add_theme_color_override(&"font_color", col)
	_sub.text = sub
	_color = col
	_share = mage
	_rows = mini(rows.size(), _names.size())
	for i: int in _names.size():
		_names[i].text = str(rows[i][0]) if i < _rows else ""
		_values[i].text = str(rows[i][1]) if i < _rows else ""
	_t = 0.0
	_shown = 0
	_leaving = -1.0
	_left = _full_at() + 9.0
	is_open = true
	visible = true
	_place()


func _full_at() -> float:
	return FIRST_ROW + EACH_ROW * float(_rows)


func _box() -> Rect2:
	var h: float = TITLE_H + ROW * float(_rows + 1) + FOOT_H + PAD
	if _sub.text != "":
		h += ROW
	return Rect2(roundf(320.0 - W * 0.5), roundf(176.0 - h * 0.5), W, h)


func _rows_y() -> float:
	return _box().position.y + TITLE_H + (ROW if _sub.text != "" else 0.0)


func _place() -> void:
	var b: Rect2 = _box()
	_title.position = Vector2(0, b.position.y + 5.0)
	_title.size = Vector2(640, 28)
	_sub.position = Vector2(0, b.position.y + TITLE_H)
	_sub.size = Vector2(640, 12)
	for i: int in _names.size():
		var y: float = _rows_y() + ROW * float(i)
		_names[i].position = Vector2(b.position.x + PAD, y)
		_names[i].size = Vector2(W - PAD * 2.0, 12)
		_values[i].position = _names[i].position
		_values[i].size = _names[i].size
	_foot.text = tr("CLIC PARA SEGUIR")
	_foot.position = Vector2(0, b.end.y - FOOT_H + 2.0)
	_foot.size = Vector2(640, 12)


func _process(delta: float) -> void:
	if not is_open:
		return
	_t += delta
	_left -= delta
	if _leaving >= 0.0:
		_leaving += delta
		if _leaving >= FADE:
			_end()
			return
	elif _left <= 0.0:
		_leaving = 0.0
	var n: int = clampi(floori((_t - FIRST_ROW) / EACH_ROW) + 1, 0, _rows)
	if n > _shown:
		_shown = n
		AudioDirector.play_sfx(TICK_SFX, -10.0, 0.9 + 0.06 * float(n))
	for i: int in _names.size():
		_names[i].visible = i < _shown
		_values[i].visible = i < _shown
	_foot.visible = _shown >= _rows and fmod(_t, 1.2) < 0.85
	var a: float = clampf(_t / 0.18, 0.0, 1.0)
	if _leaving >= 0.0:
		a = 1.0 - _leaving / FADE
	modulate.a = a
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var click: bool = event is InputEventMouseButton
	if not click and not event.is_action(&"jump") and not event.is_action(&"ui_accept"):
		return
	# Ni el clic ni su soltar llegan a las manos: no se lanza nada al quitarlo.
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo():
		skip()


## Un clic y fuera. Los del primer momento no cuentan: son del último hechizo que se iba a lanzar.
func skip() -> void:
	if _leaving >= 0.0 or _t < DEAF:
		return
	_leaving = 0.0
	AudioDirector.play_sfx(TICK_SFX, -6.0, 0.7)


func _end() -> void:
	is_open = false
	visible = false
	closed.emit()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(DefenseHud.C_BG, 0.45))
	var b: Rect2 = _box()
	GameMenu.draw_panel(self, b)
	var y: float = b.position.y + TITLE_H - 3.0
	draw_rect(Rect2(b.position.x + PAD, y, W - PAD * 2.0, 1), Color(_color, 0.6))
	for i: int in _shown:
		if i % 2 == 0:
			var ry: float = _rows_y() + ROW * float(i) - 2.0
			draw_rect(Rect2(b.position.x + 6.0, ry, W - 12.0, ROW), Color(1, 1, 1, 0.045))
	if _shown < _rows:
		return
	# De quién fue el daño: una barra, el mago en dorado y el castillo en azul.
	var bar := Rect2(b.position.x + PAD, _rows_y() + ROW * float(_rows) + 4.0, W - PAD * 2.0, 5)
	var k: float = smoothstep(0.0, 0.5, _t - _full_at())
	draw_rect(bar.grow(1.0), DefenseHud.C_BG)
	draw_rect(bar, DefenseHud.C_CYAN.darkened(0.35))
	bar.size.x = roundf(bar.size.x * _share * k)
	draw_rect(bar, DefenseHud.C_GOLD)
