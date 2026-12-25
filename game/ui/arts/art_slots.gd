class_name ArtSlots
extends Control
## Lo que se ve al canalizar un Arte (`SpellArts`), junto a la mira: el tiempo que queda, cómo se
## maneja, lo hecho (cortes, estrellas) y, en la Forja Solar, cuánto se ha alimentado (izquierda)
## y comprimido (derecha) el sol; el Corte Dimensional tiene además su propio cursor. Las teclas y
## la recarga de las Artes están en `SpellBar`. Todo a píxel entero.

const C_BACK := Color("#14183a")
const C_DIM := Color("#6a78b8")
const TIME_W: float = 72.0
const GAUGE_H: float = 44.0

var arts: SpellArts


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var on: bool = arts != null and arts.is_channeling()
	if on or visible:
		visible = on
		queue_redraw()


func _draw() -> void:
	if arts and arts.is_channeling():
		_draw_channel(arts.active())


func _text(text: String, at: Vector2, color: Color) -> void:
	var w: float = (
		UiFonts.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
	)
	var p := Vector2(roundf(at.x - w * 0.5), at.y)
	draw_string(
		UiFonts.BOLD, p + Vector2.ONE, text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, C_BACK
	)
	draw_string(UiFonts.BOLD, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, color)


func _draw_channel(a: SpellArt) -> void:
	var c: Vector2 = (size * 0.5).floor()
	var d: ArtDef = a.def
	# Tiempo que queda.
	var bar := Rect2(c + Vector2(-TIME_W * 0.5, 30.0), Vector2(TIME_W, 3.0))
	draw_rect(bar.grow(1.0), C_BACK)
	var left: float = arts.time_left_ratio()
	var low: bool = left < 0.25 and fmod(a.elapsed * 6.0, 1.0) < 0.5
	draw_rect(
		Rect2(bar.position, Vector2(roundf(TIME_W * left), 3.0)), Color.WHITE if low else d.color
	)
	_text(tr(d.how), c + Vector2(0.0, 62.0), d.hot)
	# Cortes o estrellas: una muesca por cada uno.
	var pips: Vector2i = a.pips()
	for i: int in pips.y:
		var x: float = roundf(c.x + (float(i) - float(pips.y - 1) * 0.5) * 7.0)
		var p := Vector2(x, c.y + 40.0)
		for w: int in [0, 1, 2, 1, 0]:
			draw_rect(Rect2(p - Vector2(w + 1, 1), Vector2(w * 2 + 3, 3)), C_BACK)
			p.y += 1.0
		p = Vector2(x, c.y + 40.0)
		for w: int in [0, 1, 2, 1, 0]:
			draw_rect(
				Rect2(p - Vector2(w, 0), Vector2(w * 2 + 1, 1)), d.hot if i < pips.x else C_DIM
			)
			p.y += 1.0
	var g: Vector2 = a.gauges()
	if g.x >= 0.0:
		_draw_gauge(c + Vector2(-34.0, -GAUGE_H * 0.5), g.x, d.color, tr("CLIC IZQ"))
	if g.y >= 0.0:
		_draw_gauge(c + Vector2(30.0, -GAUGE_H * 0.5), g.y, Color("#a5dcff"), tr("CLIC DER"))
	var uv: Vector2 = a.cursor_uv()
	if uv != Vector2.INF:
		var p: Vector2 = (uv * size).floor()
		for i: int in range(2, 7):
			for dir: Vector2 in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
				draw_rect(Rect2(p + dir * float(i) + Vector2.ONE, Vector2.ONE), C_BACK)
				draw_rect(Rect2(p + dir * float(i), Vector2.ONE), d.hot)
		draw_rect(Rect2(p, Vector2.ONE), Color.WHITE)


func _draw_gauge(at: Vector2, k: float, color: Color, text: String) -> void:
	var box := Rect2(at, Vector2(4.0, GAUGE_H))
	draw_rect(box.grow(1.0), C_BACK)
	var h: float = roundf(GAUGE_H * clampf(k, 0.0, 1.0))
	var full: bool = k >= 1.0
	draw_rect(
		Rect2(at + Vector2(0.0, GAUGE_H - h), Vector2(4.0, h)), Color.WHITE if full else color
	)
	_text(text, at + Vector2(2.0, -4.0), color)
