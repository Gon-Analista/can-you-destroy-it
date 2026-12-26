class_name DreamScreen
extends Control
## Mientras el mago duerme: tres sueños y sólo uno se cumple. Tres cartas con su dibujo, lo que
## dan y cuántas veces se han soñado ya; se elige con el ratón o con 1, 2 y 3. De fondo, la
## oscuridad de los párpados con estrellas que pasan.

signal chosen(dream: DreamDef)

## Lado del dibujo del sueño en su carta.
const ICON: float = 64.0
const CARD := Vector2(158, 176)
const GAP: float = 18.0
const TOP: float = 104.0
const OPEN_SFX: AudioStream = preload("res://audio/sfx/sfx_reveal_01.ogg")
const PICK_SFX: AudioStream = preload("res://audio/sfx/sfx_combo_discovered_01.ogg")
const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
const STARS: int = 90

var is_open: bool = false

var _dreams: Array[DreamDef] = []
var _run: DefenseRun
var _t: float = 0.0
var _hover: int = -1
var _picked: int = -1
var _picked_t: float = 0.0
var _title: Label
var _foot: Label
var _names: Array[Label] = []
var _texts: Array[Label] = []
var _keys: Array[Label] = []
var _sky := PackedVector3Array()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_title = _label(UiFonts.TITLE, UiFonts.BIG, Color("#e8dcff"), Rect2(0, 44, 640, 28))
	_foot = _label(UiFonts.BOLD, UiFonts.SMALL, Color("#a5dae5"), Rect2(0, 306, 640, 12))
	for i: int in 3:
		_names.append(
			_label(UiFonts.TITLE, UiFonts.HEAD, Color.WHITE, Rect2(0, 0, CARD.x - 12, 30))
		)
		_texts.append(
			_label(UiFonts.BOLD, UiFonts.SMALL, Color("#f2f6ff"), Rect2(0, 0, CARD.x - 20, 56))
		)
		_keys.append(_label(UiFonts.BOLD, UiFonts.SMALL, Color("#ffd27a"), Rect2(0, 0, 30, 12)))
		_names[i].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_names[i].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_texts[i].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiFonts.paragraph(_texts[i])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in STARS:
		_sky.append(Vector3(rng.randf() * 640.0, rng.randf() * 360.0, rng.randf()))


func _label(font: Font, font_size: int, col: Color, r: Rect2) -> Label:
	var l := Label.new()
	l.position = r.position
	l.size = r.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", col)
	UiFonts.outline(l, GameMenu.C_BG)
	add_child(l)
	return l


func open(run: DefenseRun, dreams: Array[DreamDef]) -> void:
	_run = run
	_dreams = dreams
	_t = 0.0
	_hover = -1
	_picked = -1
	is_open = true
	visible = true
	_title.text = tr("ELIGE QUÉ SOÑAR")
	_foot.text = tr("TE DURA TODA LA PARTIDA")
	for i: int in 3:
		var on: bool = i < dreams.size()
		_names[i].visible = on
		_texts[i].visible = on
		_keys[i].visible = on
		if not on:
			continue
		var d: DreamDef = dreams[i]
		var level: int = run.dream_level(d.id)
		_names[i].text = tr(d.display_name).to_upper()
		_names[i].add_theme_color_override(&"font_color", d.color.lightened(0.35))
		var text: String = tr(d.description)
		var value: String = tr(d.shown[level])
		_texts[i].text = text % value if text.contains("%s") else text
		_keys[i].text = "[%d]" % (i + 1)
	AudioDirector.play_sfx(OPEN_SFX, -6.0, 0.8)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _card(i: int) -> Rect2:
	var n: float = float(_dreams.size())
	var w: float = n * CARD.x + (n - 1.0) * GAP
	var x: float = (640.0 - w) * 0.5 + float(i) * (CARD.x + GAP)
	# Entran de una en una, subiendo.
	var k: float = clampf((_t - 0.15 - 0.12 * float(i)) / 0.35, 0.0, 1.0)
	var y: float = TOP + (1.0 - (1.0 - pow(1.0 - k, 3.0))) * 90.0
	if i == _hover or i == _picked:
		y -= 5.0
	return Rect2(Vector2(roundf(x), roundf(y)), CARD)


func _process(delta: float) -> void:
	if not is_open:
		return
	_t += delta
	var m: Vector2 = get_local_mouse_position()
	var over: int = -1
	for i: int in _dreams.size():
		if _card(i).has_point(m):
			over = i
	if over != _hover and _picked < 0:
		_hover = over
		if over >= 0:
			AudioDirector.play_sfx(TICK_SFX, -10.0)
	for i: int in _dreams.size():
		var r: Rect2 = _card(i)
		var a: float = clampf((_t - 0.15 - 0.12 * float(i)) / 0.3, 0.0, 1.0)
		if _picked >= 0 and i != _picked:
			a *= maxf(0.0, 1.0 - _picked_t * 3.0)
		_names[i].position = r.position + Vector2(6, 74)
		_texts[i].position = r.position + Vector2(10, 108)
		_keys[i].position = r.position + Vector2(CARD.x * 0.5 - 15, CARD.y - 15)
		for l: Label in [_names[i], _texts[i], _keys[i]]:
			l.modulate.a = a
	if _picked >= 0:
		_picked_t += delta
		if _picked_t > 0.9:
			is_open = false
			visible = false
			chosen.emit(_dreams[_picked])
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _hover >= 0:
		pick(_hover)
		accept_event()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var i: int = key.physical_keycode - KEY_1
		if i >= 0 and i < _dreams.size():
			pick(i)
			get_viewport().set_input_as_handled()


func pick(i: int) -> void:
	if not is_open or _picked >= 0 or i >= _dreams.size():
		return
	_picked = i
	_hover = i
	_picked_t = 0.0
	AudioDirector.play_sfx(PICK_SFX, -6.0, 0.9)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("#0b0a24"))
	for k: int in 6:
		var h: float = 30.0 + 22.0 * float(k)
		draw_rect(Rect2(0, 360.0 - h, 640, h), Color(0.30, 0.16, 0.52, 0.09))
	for s: Vector3 in _sky:
		var x: float = fposmod(s.x - _t * (3.0 + s.z * 9.0), 640.0)
		var tw: float = 0.35 + 0.65 * absf(sin(_t * (0.6 + s.z) + s.x))
		var px: float = 2.0 if s.z > 0.8 else 1.0
		draw_rect(
			Rect2(floorf(x), floorf(s.y), px, px), Color(0.8, 0.85, 1.0, tw * (0.4 + 0.6 * s.z))
		)
	for i: int in _dreams.size():
		_draw_card(i)


func _draw_card(i: int) -> void:
	var d: DreamDef = _dreams[i]
	var r: Rect2 = _card(i)
	var a: float = _names[i].modulate.a
	if a <= 0.0:
		return
	var hot: bool = i == _hover or i == _picked
	var edge: Color = d.color if hot else d.color.darkened(0.35)
	draw_rect(r.grow(2), Color(GameMenu.C_BG, a))
	draw_rect(r, Color(edge, a))
	draw_rect(r.grow(-2), Color(Color("#1d1545") if not hot else Color("#2b2064"), a))
	var glow: float = 0.16 + (0.14 if hot else 0.0) + 0.04 * sin(_t * 3.0 + float(i))
	for k: int in 3:
		var g: float = 34.0 - 8.0 * float(k)
		draw_circle(r.position + Vector2(CARD.x * 0.5, 40.0), g, Color(d.color, glow * a * 0.5))
	var at_icon := r.position + Vector2((CARD.x - ICON) * 0.5, 8.0 + sin(_t * 2.0 + i) * 2.0)
	GameIcons.draw(self, d.icon, at_icon, ICON, Color(1, 1, 1, a))
	# Un rombo por cada vez que se puede soñar.
	var n: int = d.values.size()
	var have: int = _run.dream_level(d.id)
	for k: int in n:
		var at := r.position + Vector2(CARD.x * 0.5 + (float(k) - float(n - 1) * 0.5) * 12.0, 162.0)
		var col: Color = Color("#4a3c86")
		if k < have:
			col = d.color
		elif k == have:
			col = d.color.lightened(0.5) if fmod(_t, 0.8) < 0.5 else d.color.darkened(0.2)
		draw_rect(Rect2(at - Vector2(3, 3) - Vector2(0, 8), Vector2(6, 6)), Color(col, a))
	if _picked == i:
		draw_rect(r, Color(1, 1, 1, maxf(0.0, 0.7 - _picked_t * 2.0)))
