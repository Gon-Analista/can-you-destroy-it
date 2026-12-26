class_name SpellBook
extends Control
## El Libro de Hechizos (tecla B): el mago saca un tomo de verdad, lo sujeta con las dos manos y lo
## hojea. Las dos primeras páginas son el índice, con el nombre de todos los hechizos del juego; al
## pulsar uno, las hojas pasan hasta su página. De lo que aún no se ha descubierto se sabe el nombre
## y una pista; de lo que falta por aprender, dónde se aprende.
##
## Aquí van la entrada, el sonido y qué hay en cada página. El libro 3D es `TomeView`, las páginas
## las escribe `BookPage` y los datos los reúne `BookEntry`.

const OPEN_SFX: AudioStream = preload("res://audio/sfx/sfx_book_open_01.ogg")
const CLOSE_SFX: AudioStream = preload("res://audio/sfx/sfx_book_close_01.ogg")
const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
## Oscurece el valle detrás del libro.
const DIM := Color(0.04, 0.03, 0.12, 0.5)
## Franja de fuera de cada página que se puede pulsar para pasarla (px).
const EDGE: float = 26.0

var is_open: bool = false
## Combinaciones descubiertas y aún sin leer: el botón de la B late hasta que se abre el libro.
var fresh: Dictionary[StringName, bool] = {}

var _entries: Array[BookEntry] = []
var _tome: TomeView
var _dim: ColorRect
var _footer: Label
var _open_t: float = 0.0
var _closing: bool = false
## Entrada señalada en el índice (-1: ninguna).
var _hot: int = -1
## Las manos y las llamas de siempre, escondidas mientras se sujeta el libro.
var _put_away: WizardHands
## No estaban ya escondidas por otro (el final).
var _had_hands: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_entries = BookEntry.all()
	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_tome = TomeView.new()
	_tome.paint = _paint
	add_child(_tome)
	_footer = Label.new()
	_footer.add_theme_font_override(&"font", UiFonts.BOLD)
	_footer.add_theme_font_size_override(&"font_size", UiFonts.SMALL)
	_footer.add_theme_color_override(&"font_color", Color("#f2f6ff"))
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Con fondo: detrás quedan los huecos de la barra de hechizos.
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#14183a")
	plate.content_margin_top = 1.0
	_footer.add_theme_stylebox_override(&"normal", plate)
	_footer.position = Vector2(0, 345)
	_footer.size = Vector2(640, 15)
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiFonts.outline(_footer, Color("#14183a"))
	add_child(_footer)
	Events.recipe_discovered.connect(func(r: SpellRecipe) -> void: fresh[r.id] = true)
	Events.locale_changed.connect(_refresh)
	set_process(false)


func open() -> void:
	if is_open:
		return
	is_open = true
	_entries = BookEntry.all()
	_closing = false
	visible = true
	_open_t = 0.0
	_hot = -1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioDirector.play_sfx(OPEN_SFX, -4.0, 0.9)
	_hide_hands(true)
	Events.grimoire_opened.emit()
	_tome.begin(0, _night())
	_refresh()
	_animate(0.0)
	set_process(true)


func close() -> void:
	if not is_open or _closing:
		return
	_closing = true
	AudioDirector.play_sfx(CLOSE_SFX, -6.0, 0.9)


## Lo que se lee en las páginas: cambia al descubrir algo o al cambiar de idioma.
func _refresh() -> void:
	_footer.text = tr("CLIC EN UN NOMBRE: IR A SU PÁGINA  ·  A/D: PASAR HOJA  ·  B: CERRAR")
	if is_open:
		_tome.repaint()


func warm_up() -> void:
	_tome.warm_up()


# --- Páginas --------------------------------------------------------------------------------


## Páginas de índice, siempre pares: con el báculo, dos más para las triples.
func index_pages() -> int:
	return 4 if StaffCombos.ENABLED else 2


func spreads() -> int:
	return ceili(float(index_pages() + _entries.size()) * 0.5)


func _paint(page: BookPage, number: int) -> void:
	page.number = number
	page.entries = _entries
	page.index_pages = index_pages()
	page.hot = _hot
	page.fresh = fresh
	page.layout()


## Pasa las hojas hasta el pliego `spread` (0: el índice).
func open_page(spread: int) -> void:
	spread = clampi(spread, 0, spreads() - 1)
	if _closing or spread == _tome.spread():
		return
	_hot = -1
	AudioDirector.play_sfx(OPEN_SFX, -9.0, randf_range(1.2, 1.35))
	_tome.turn_to(spread)


## Va a la página de una entrada (la señala el índice).
func open_entry(i: int) -> void:
	open_page(floori(float(index_pages() + i) * 0.5))


func entries() -> Array[BookEntry]:
	return _entries


# --- Entrada --------------------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		if event.is_action_pressed(&"open_spellbook") and _can_open():
			open()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"open_spellbook") or event.is_action_pressed(&"ui_cancel"):
		close()
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_forward"):
		_step(-1)
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_back"):
		_step(1)
	elif (
		event.is_action_pressed(&"ui_left")
		or event.is_action_pressed(&"move_left")
		or event.is_action_pressed(&"cycle_element_left")
	):
		open_page(_tome.spread() - 1)
	elif (
		event.is_action_pressed(&"ui_right")
		or event.is_action_pressed(&"move_right")
		or event.is_action_pressed(&"cycle_element_right")
	):
		open_page(_tome.spread() + 1)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
		if _hot >= 0:
			open_entry(_hot)
	else:
		return
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var at: Vector2 = (event as InputEventMouseMotion).position
		_tome.mouse = ((at / size) * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)
		var hit: int = _entry_at(at)
		if hit != _hot:
			_point(hit)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb: InputEventMouseButton = event
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_click(mb.position)
			MOUSE_BUTTON_WHEEL_UP:
				open_page(_tome.spread() - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				open_page(_tome.spread() + 1)
	accept_event()


func _click(at: Vector2) -> void:
	var entry: int = _entry_at(at)
	if entry >= 0:
		open_entry(entry)
		return
	var side: int = _edge_at(at)
	if side != 0:
		open_page(_tome.spread() + side)
	elif _tome.pick(at).z < 0.0:
		close()  # fuera del libro


## Nombre del índice bajo `at`, o -1.
func _entry_at(at: Vector2) -> int:
	if _closing or _tome.turning():
		return -1
	var hit: Vector3 = _tome.pick(at)
	return _tome.page(int(hit.z)).link_at(Vector2(hit.x, hit.y)) if hit.z >= 0.0 else -1


## Borde de fuera de una página bajo `at`: -1 vuelve atrás, 1 pasa la hoja, 0 nada.
func _edge_at(at: Vector2) -> int:
	var hit: Vector3 = _tome.pick(at)
	if hit.z == 0.0 and hit.x < EDGE and _tome.spread() > 0:
		return -1
	if hit.z == 1.0 and hit.x > BookPage.PAGE.x - EDGE and _tome.spread() < spreads() - 1:
		return 1
	return 0


func _get_cursor_shape(at: Vector2) -> int:
	return CURSOR_POINTING_HAND if _entry_at(at) >= 0 or _edge_at(at) != 0 else CURSOR_ARROW


func _point(entry: int) -> void:
	_hot = entry
	if entry >= 0:
		AudioDirector.play_sfx(TICK_SFX, -14.0, randf_range(0.96, 1.05))
	_tome.repaint()


## Con el teclado se recorren los nombres del índice; en una página de hechizo, W y S la pasan.
func _step(dir: int) -> void:
	if _tome.turning():
		return
	var order: PackedInt32Array = []
	for side: int in 2:
		for l: BookPage.Link in _tome.page(side).links:
			order.append(l.entry)
	if order.is_empty():
		open_page(_tome.spread() + dir)
		return
	var at: int = order.find(_hot)
	_point(order[wrapi(at + dir, 0, order.size())] if at >= 0 or dir > 0 else order[-1])


# --- Fotograma ------------------------------------------------------------------------------


func _process(raw: float) -> void:
	var delta: float = HitStop.real(raw)
	if _closing:
		_open_t -= delta / TomeView.CLOSE_SEC
		if _open_t <= 0.0:
			_finish_close()
			return
	else:
		_open_t = minf(1.0, _open_t + delta / TomeView.OPEN_SEC)
	_animate(delta)


func _animate(delta: float) -> void:
	_dim.color = Color(DIM, DIM.a * smoothstep(0.0, 0.5, _open_t))
	_footer.modulate.a = smoothstep(0.7, 1.0, _open_t)
	_tome.tick(delta, _open_t)


func _finish_close() -> void:
	is_open = false
	_closing = false
	visible = false
	fresh.clear()
	_tome.end()
	_hide_hands(false)
	set_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.grimoire_closed.emit()


func _hide_hands(on: bool) -> void:
	if on:
		_put_away = get_tree().get_first_node_in_group(&"wizard_hands") as WizardHands
		_had_hands = _put_away != null and _put_away.visible and _put_away.orb_enabled
	if _had_hands:
		_put_away.visible = not on
		_put_away.orb_enabled = not on


## 0 de día .. 1 de noche.
func _night() -> float:
	var day: DayNight = get_tree().get_first_node_in_group(&"day_night") as DayNight
	return day.night if day else 0.0


## Ni con el Grimorio abierto ni mientras manda DOOM.
func _can_open() -> bool:
	var g: Grimoire = get_parent().get_node_or_null(^"Grimoire") as Grimoire
	var doom: Doom = get_tree().get_first_node_in_group(&"doom") as Doom
	return not (g and g.is_open) and not (doom and doom.is_busy())
