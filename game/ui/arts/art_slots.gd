class_name ArtSlots
extends Control
## HUD de las Artes (`SpellArts`). Abajo a la izquierda, un hueco por Arte aprendida: su
## icono, su tecla y la recarga que lo va destapando. Mientras se canaliza una, junto a la
## mira: el tiempo que queda, cómo se maneja, lo hecho (cortes, estrellas) y, en la Forja
## Solar, cuánto se ha alimentado (izquierda) y comprimido (derecha) el sol; el Corte
## Dimensional tiene además su propio cursor. Todo a píxel entero.

const C_FRAME := Color("#2a43a7")
const C_BACK := Color("#14183a")
const C_TEXT := Color("#f2f6ff")
const C_DIM := Color("#6a78b8")
const SLOT: float = 22.0
const GAP: float = 5.0
## Esquina inferior izquierda del primer hueco (por encima del aviso del menú).
const ORIGIN := Vector2(8.0, 312.0)
const ICON_PX: float = 2.0
const TIME_W: float = 72.0
const GAUGE_H: float = 44.0

var arts: SpellArts
var _flash: PackedFloat32Array = PackedFloat32Array()
var _was: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.resize(SpellArts.DEFS.size())
	_was.resize(SpellArts.DEFS.size())


func _process(delta: float) -> void:
	if arts == null:
		return
	var dt: float = HitStop.real(delta)
	for i: int in _flash.size():
		var left: float = arts.cooldown_left(i)
		if _was[i] > 0.0 and left <= 0.0:
			_flash[i] = 1.0
		_was[i] = left
		_flash[i] = maxf(0.0, _flash[i] - dt * 2.0)
	queue_redraw()


## Letra de la tecla de una acción (la primera que tenga, en el teclado del jugador).
static func key_of(action: StringName) -> String:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var code: Key = (ev as InputEventKey).physical_keycode
			if DisplayServer.get_name() != "headless":
				code = DisplayServer.keyboard_get_keycode_from_physical(code)
			return OS.get_keycode_string(code)
	return "?"


func _draw() -> void:
	if arts == null:
		return
	var n: int = 0
	for i: int in SpellArts.DEFS.size():
		if arts.is_known(SpellArts.DEFS[i]):
			_draw_slot(i, ORIGIN + Vector2((SLOT + GAP) * float(n), 0.0))
			n += 1
	if arts.is_channeling():
		_draw_channel(arts.active())


func _draw_slot(i: int, at: Vector2) -> void:
	var d: ArtDef = SpellArts.DEFS[i]
	var k: float = arts.cooldown_ratio(i)
	var on: bool = arts.active() != null and arts.active().def == d
	var ready_now: bool = k <= 0.0 and GameState.reserve.can_afford(arts.cost_of(d))
	var frame: Color = d.color if ready_now or on else C_FRAME
	var box := Rect2(at, Vector2(SLOT, SLOT))
	draw_rect(box.grow(1.0), C_BACK)
	draw_rect(box, frame.lerp(Color.WHITE, _flash[i]))
	draw_rect(box.grow(-1.0), C_BACK.lerp(d.color, 0.18 if ready_now else 0.06))
	_draw_icon(d, at + Vector2(3.0, 3.0), ready_now or on)
	if k > 0.0:
		# Lo que falta tapa el icono de arriba abajo.
		var h: float = roundf((SLOT - 2.0) * k)
		draw_rect(Rect2(at + Vector2.ONE, Vector2(SLOT - 2.0, h)), Color(C_BACK, 0.72))
		var left: String = str(ceili(arts.cooldown_left(i)))
		_text(left, at + Vector2(SLOT * 0.5, 15.0), C_TEXT)
	if _flash[i] > 0.0:
		draw_rect(box.grow(1.0 + roundf(_flash[i] * 4.0)), Color(d.color, _flash[i]), false, 1.0)
	# La tecla, colgando del borde de abajo.
	var key: String = key_of(d.action)
	var tag := Rect2(at + Vector2(SLOT * 0.5 - 6.0, SLOT - 3.0), Vector2(12.0, 11.0))
	draw_rect(tag.grow(1.0), C_BACK)
	draw_rect(tag, C_TEXT if ready_now else C_DIM)
	_text(key, tag.position + Vector2(6.0, 9.0), C_BACK, false)


func _draw_icon(d: ArtDef, at: Vector2, lit: bool) -> void:
	var icon: PackedStringArray = GrimoireIcons.ICONS.get(
		d.unlock_upgrade, GrimoireIcons.POWER_ICON
	)
	var main_c: Color = d.color if lit else d.color.lerp(C_BACK, 0.45)
	var hot_c: Color = d.hot if lit else d.hot.lerp(C_BACK, 0.45)
	for y: int in icon.size():
		var row: String = icon[y]
		for x: int in row.length():
			var ch: String = row[x]
			if ch != ".":
				draw_rect(
					Rect2(at + Vector2(x, y) * ICON_PX, Vector2.ONE * ICON_PX),
					hot_c if ch == "+" else main_c
				)


func _text(text: String, at: Vector2, color: Color, shadow: bool = true) -> void:
	var w: float = (
		UiFonts.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
	)
	var p := Vector2(roundf(at.x - w * 0.5), at.y)
	if shadow:
		draw_string(
			UiFonts.BOLD,
			p + Vector2.ONE,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			UiFonts.SMALL,
			C_BACK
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
	_text(text, at + Vector2(2.0, GAUGE_H + 11.0), color)
