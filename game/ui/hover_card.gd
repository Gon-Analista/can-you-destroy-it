class_name HoverCard
extends Control
## Ficha que sale al señalar algo del HUD con el ratón suelto (`FreeMouse`): nombre, qué es, para
## qué sirve, sus números y qué hace un clic. La rellena `HudInfo`; aquí sólo se coloca y se dibuja.

## Ancho mínimo: crece si una línea no cabe (cada idioma tiene su largo).
const W: float = 226.0
const PAD: float = 7.0
const C_BACK := Color("#0b0f2a")
const C_SHADOW := Color("#14183a")
const C_TEXT := Color("#f2f6ff")
const C_SOFT := Color("#aab4e6")
const C_GOLD := Color("#ffd27a")
const C_RED := Color("#ff8a80")
const C_GREEN := Color("#9ff0b0")

var title: String = ""
var kicker: String = ""
var body: String = ""
## Qué hace un clic ("" si no hace nada).
var click: String = ""
var color: Color = C_GOLD

var _w: float = W
var _labels: PackedStringArray = []
var _values: PackedStringArray = []
var _value_colors: PackedColorArray = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func clear() -> void:
	title = ""
	kicker = ""
	body = ""
	click = ""
	color = C_GOLD
	_labels.clear()
	_values.clear()
	_value_colors.clear()


func row(label: String, value: String, col: Color = C_TEXT) -> void:
	_labels.append(label)
	_values.append(value)
	_value_colors.append(col)


## Valor de la fila `label` ("" si no está).
func value_of(label: String) -> String:
	var i: int = _labels.find(label)
	return _values[i] if i >= 0 else ""


## Junto a `spot`: debajo si cabe en `view`; si no, encima.
func place(spot: Rect2, view: Vector2) -> void:
	_w = _width()
	size = Vector2(_w, _layout(false))
	var x: float = clampf(spot.get_center().x - _w * 0.5, 6.0, view.x - _w - 6.0)
	var y: float = spot.end.y + 5.0
	if y + size.y > view.y - 4.0:
		y = maxf(4.0, spot.position.y - size.y - 5.0)
	position = Vector2(x, y).round()
	queue_redraw()


## Lo que pide la línea más larga de las que no se parten.
func _width() -> float:
	var need: float = _wide(UiFonts.TITLE, UiFonts.HEAD, title)
	need += 10.0 + _wide(UiFonts.BOLD, UiFonts.SMALL, kicker)
	need = maxf(need, _wide(UiFonts.BOLD, UiFonts.SMALL, click))
	for i: int in _labels.size():
		var line: float = _wide(UiFonts.BODY, UiFonts.SMALL, _labels[i])
		need = maxf(need, line + 10.0 + _wide(UiFonts.BOLD, UiFonts.SMALL, _values[i]))
	return maxf(W, ceilf(need + PAD * 2.0))


func _wide(font: Font, px: int, text: String) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r.grow(1.0), C_SHADOW)
	draw_rect(r, color)
	draw_rect(r.grow(-1.0), C_BACK)
	draw_rect(Rect2(1.0, 1.0, size.x - 2.0, 18.0), Color(color, 0.16))
	_layout(true)


## Coloca (y con `paint`, pinta) todo de arriba abajo. Devuelve el alto.
func _layout(paint: bool) -> float:
	var y: float = 3.0
	if paint:
		_text(UiFonts.TITLE, UiFonts.HEAD, title, y, color.lightened(0.35), 0)
		_text(UiFonts.BOLD, UiFonts.SMALL, kicker, y + 1.0, C_SOFT, 2)
	y += 20.0
	if body != "":
		var wide: float = _w - PAD * 2.0
		var px: int = UiFonts.SMALL
		if paint:
			var at := Vector2(PAD, y + UiFonts.BODY.get_ascent(px))
			draw_multiline_string(
				UiFonts.BODY, at, body, HORIZONTAL_ALIGNMENT_LEFT, wide, px, -1, C_TEXT
			)
		y += (UiFonts.BODY.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, wide, px).y)
		y += 4.0
	for i: int in _labels.size():
		if paint:
			_text(UiFonts.BODY, UiFonts.SMALL, _labels[i], y, C_SOFT, 0)
			_text(UiFonts.BOLD, UiFonts.SMALL, _values[i], y, _value_colors[i], 2)
		y += UiFonts.PITCH
	if click != "":
		y += 3.0
		if paint:
			draw_rect(Rect2(PAD, y - 1.0, _w - PAD * 2.0, 1.0), Color(color, 0.4))
			_text(UiFonts.BOLD, UiFonts.SMALL, click, y + 2.0, C_GOLD, 0)
		y += UiFonts.PITCH + 2.0
	return ceilf(y + 4.0)


func _text(font: Font, px: int, text: String, y: float, col: Color, align: int) -> void:
	var x: float = PAD
	if align == 2:
		x = _w - PAD - _wide(font, px, text)
	var at := Vector2(x, y + font.get_ascent(px)).round()
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
