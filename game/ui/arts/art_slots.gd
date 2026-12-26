class_name ArtSlots
extends Control
## Lo que se ve al canalizar un Arte (`SpellArts`), junto a la mira: el tiempo que queda, qué hacer
## ahora (`SpellArt.guide`) y lo hecho (cortes, estrellas). Si hay algo que ver delante
## (`SpellArt.needs_view`: el sol, la figura de estrellas) todo baja. La Forja Solar tiene además a
## los lados cuánto se ha alimentado (izquierda) y comprimido (derecha). La Constelación señala con
## una flecha la estrella que toca; ella y el Corte Dimensional tienen su propio cursor. Las teclas
## y la recarga de las Artes están en `SpellBar`. Todo a píxel entero.

const C_BACK := Color("#14183a")
const C_DIM := Color("#6a78b8")
const TIME_W: float = 72.0
const GAUGE_H: float = 96.0
const GAUGE_W: float = 6.0
## Lo que se apartan del centro las barras de la Forja y lo que baja el resto con ellas.
const GAUGE_X: float = 196.0
const GAUGE_LOW: float = 64.0
## Alto del nombre de lo que se dibuja (Constelación).
const SUBJECT_Y: float = 58.0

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
	var g: Vector2 = a.gauges()
	var low_y: float = GAUGE_LOW if a.needs_view() else 0.0
	var bar := Rect2(c + Vector2(-TIME_W * 0.5, 30.0 + low_y), Vector2(TIME_W, 3.0))
	draw_rect(bar.grow(1.0), C_BACK)
	var left: float = arts.time_left_ratio()
	var low: bool = left < 0.25 and fmod(a.elapsed * 6.0, 1.0) < 0.5
	draw_rect(
		Rect2(bar.position, Vector2(roundf(TIME_W * left), 3.0)), Color.WHITE if low else d.color
	)
	_text(
		tr(a.guide()),
		c + Vector2(0.0, 48.0 + low_y if low_y > 0.0 and a.pips().y == 0 else 62.0 + low_y * 0.9),
		d.hot
	)
	if a.subject() != "":
		_text(tr(a.subject()), Vector2(c.x, SUBJECT_Y), d.color)
	# Cortes o estrellas: una muesca por cada uno.
	var pips: Vector2i = a.pips()
	for i: int in pips.y:
		var x: float = roundf(c.x + (float(i) - float(pips.y - 1) * 0.5) * 7.0)
		var p := Vector2(x, c.y + 38.0 + low_y)
		for w: int in [0, 1, 2, 1, 0]:
			draw_rect(Rect2(p - Vector2(w + 1, 1), Vector2(w * 2 + 3, 3)), C_BACK)
			p.y += 1.0
		p = Vector2(x, c.y + 38.0 + low_y)
		for w: int in [0, 1, 2, 1, 0]:
			draw_rect(
				Rect2(p - Vector2(w, 0), Vector2(w * 2 + 1, 1)), d.hot if i < pips.x else C_DIM
			)
			p.y += 1.0
	if g.x >= 0.0:
		_draw_gauge(c + Vector2(-GAUGE_X, -GAUGE_H * 0.5), g.x, d.color, tr("CLIC IZQ"))
	if g.y >= 0.0:
		var right := c + Vector2(GAUGE_X - GAUGE_W, -GAUGE_H * 0.5)
		_draw_gauge(right, g.y, Color("#ffb52e"), tr("CLIC DER"))
	_draw_pointer(a, d)
	var uv: Vector2 = a.cursor_uv()
	if uv != Vector2.INF:
		var p: Vector2 = (uv * size).floor()
		for i: int in range(2, 7):
			for dir: Vector2 in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
				draw_rect(Rect2(p + dir * float(i) + Vector2.ONE, Vector2.ONE), C_BACK)
				draw_rect(Rect2(p + dir * float(i), Vector2.ONE), d.hot)
		draw_rect(Rect2(p, Vector2.ONE), Color.WHITE)


## Flecha que bota encima del punto que señala el Arte (la estrella que toca).
func _draw_pointer(a: SpellArt, d: ArtDef) -> void:
	var world: Vector3 = a.pointer()
	var cam: Camera3D = arts.camera
	if world == Vector3.INF or cam.is_position_behind(world):
		return
	var view: Vector2 = cam.get_viewport().get_visible_rect().size
	var at: Vector2 = (cam.unproject_position(world) / view * size).floor()
	at = at.clamp(Vector2(40.0, 34.0), size - Vector2(40.0, 60.0))
	at.y -= 13.0 + roundf(2.0 * sin(a.elapsed * 9.0))
	for i: int in 5:
		draw_rect(Rect2(at - Vector2(i + 1, i + 1), Vector2(i * 2 + 3, 3)), C_BACK)
	for i: int in 5:
		draw_rect(Rect2(at - Vector2(i, i), Vector2(i * 2 + 1, 1)), Color.WHITE)
	if a.pointer_text() != "":
		_text(tr(a.pointer_text()), at + Vector2(0.0, -9.0), d.hot)


func _draw_gauge(at: Vector2, k: float, color: Color, text: String) -> void:
	var box := Rect2(at, Vector2(GAUGE_W, GAUGE_H))
	draw_rect(box.grow(1.0), C_BACK)
	var h: float = roundf(GAUGE_H * clampf(k, 0.0, 1.0))
	var full: bool = k >= 1.0
	draw_rect(
		Rect2(at + Vector2(0.0, GAUGE_H - h), Vector2(GAUGE_W, h)), Color.WHITE if full else color
	)
	_text(text, at + Vector2(GAUGE_W * 0.5, -4.0), color)
