class_name FreeMouse
extends Control
## El ratón suelto mientras se juega (acción `free_mouse`, Alt): un toque lo deja suelto hasta otro
## toque o un clic en el valle; mantenida, sólo mientras se aprieta. El mago sigue andando y el HUD
## se puede tocar: unos botones arriba a la derecha y zonas sobre lo que ya se ve (retrato, maná y,
## en la barra de hechizos, el elemento de cada mano y la gema). Al señalar un hechizo o cualquier
## otra cosa del HUD sale su ficha (`HoverCard`, con lo que cuenta `HudInfo`). Todo Control del
## HUD con `MOUSE_FILTER_STOP` recibe clics así.
## Mientras se apunta, `FreeMouseHint` recuerda la tecla.
##
## También hace que el clic derecho vuelva atrás en cualquier pantalla abierta, como Esc.

const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
## Más corto que esto es un toque; más largo, mantenerla.
const TAP_MS: int = 250
const BUTTON := Vector2(106, 18)
## Cada cuánto (s) se rehace la ficha señalada: la recarga baja mientras se mira.
const CARD_SEC: float = 0.2
## Fichas vistas (una por cada vez que se suelta) hasta que la ayuda se queda sólo en la tecla.
const LEARNED: int = 4
const C_GOLD := Color("#ffd27a")
const C_SHADOW := Color("#14183a")

## El ratón está suelto sin ninguna pantalla abierta.
static var active: bool = false

var _hud: Hud
var _caster: SpellCaster
var _buttons: Array[Button] = []
var _spots: Array[Spot] = []
var _card: HoverCard
var _card_spot: Spot
var _card_t: float = 0.0
var _counted: bool = false
var _help: Label
var _pressed_at: int = 0
## Se soltó con la tecla que sigue pulsada.
var _held: bool = false
## Se fue a otra ventana (Alt+Tab) sin querer soltarlo: al volver se recupera la mira.
var _resume: bool = false


## Se está jugando: con la mira o con el ratón suelto, pero sin pantallas abiertas.
static func playing() -> bool:
	return active or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = GameMenu.make_theme()
	active = false
	_hud = get_parent() as Hud
	# Debajo de los botones: abajo están la barra de hechizos y sus teclas.
	_help = _label()
	_help.position = Vector2(234, 86)
	_help.size = Vector2(400, UiFonts.LINE)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_add_button(&"open_grimoire")
	_add_button(&"open_spellbook")
	_add_button(&"ui_cancel")
	_build_spots()
	_card = HoverCard.new()
	_card.name = "Card"
	_card.visible = false
	add_child(_card)
	Events.locale_changed.connect(_relocalize)
	_relocalize()
	visible = false


func _exit_tree() -> void:
	active = false


func bind(caster: SpellCaster) -> void:
	_caster = caster


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_resume = active and _held
		_held = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and _resume:
		_resume = false
		capture()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"free_mouse"):
		if active:
			capture()
		else:
			release()
	elif event.is_action_released(&"free_mouse"):
		if _held and Time.get_ticks_msec() - _pressed_at > TAP_MS:
			capture()
		_held = false
	elif event is InputEventMouseButton and event.is_pressed():
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_RIGHT and _hud.can_go_back():
			get_viewport().set_input_as_handled()
			send_action(&"ui_cancel")


## Suelta el ratón. Con un combinado o un Arte a medias no: se perdería.
func release() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or _hud.mouse_screen_open():
		return
	if _caster:
		if _caster.is_combining() or _caster.arts.is_channeling():
			return
		_caster.hush()
	active = true
	_held = true
	_counted = false
	_pressed_at = Time.get_ticks_msec()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


## Vuelve a la mira (si no se ha abierto una pantalla entre medias).
func capture() -> void:
	if not active:
		return
	active = false
	_held = false
	if not _hud.mouse_screen_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh()


## True si el clic es para algo del HUD y no para el valle.
func over_hud() -> bool:
	var c: Control = get_viewport().gui_get_hovered_control()
	return c != null and _hud.is_ancestor_of(c)


## Lo mismo que pulsar la tecla de esa acción: así los botones no saben de cada pantalla. En este
## mismo fotograma: un fotograma después, la pantalla podría haberse cerrado y saldría la pausa.
func send_action(action: StringName) -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		get_viewport().push_input.call_deferred(ev)


func _process(delta: float) -> void:
	_card_t -= delta
	# Una pantalla se queda con el ratón, y al cerrarse vuelve a la mira.
	if active and (_hud.mouse_screen_open() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		active = false
		_held = false
	if active or visible:
		_refresh()


func _refresh() -> void:
	visible = active
	var over: Spot = null
	if active:
		for s: Spot in _spots:
			s.follow()
			if s.visible and s.hot:
				over = s
	_show_card(over)


func _show_card(s: Spot) -> void:
	_card.visible = s != null
	if s == null or (s == _card_spot and _card_t > 0.0):
		_card_spot = s
		return
	_card_spot = s
	_card_t = CARD_SEC
	_card.clear()
	s.info.call(_card)
	_card.place(Rect2(s.position, s.size), size)
	if not _counted:
		_counted = true
		GameState.progression.learn(&"hud_card")


func _add_button(action: StringName) -> void:
	var b := Button.new()
	b.name = String(action)
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(640.0 - BUTTON.x - 6.0, 18.0 + (BUTTON.y + 3.0) * _buttons.size())
	b.size = BUTTON
	b.mouse_entered.connect(func() -> void: AudioDirector.play_sfx(TICK_SFX, -12.0))
	b.pressed.connect(send_action.bind(action))
	add_child(b)
	_buttons.append(b)


func _build_spots() -> void:
	var hud_loop: HudLoop = _hud.get_node(^"Loop") as HudLoop
	var bar: SpellBar = hud_loop.get_node(^"SpellBar") as SpellBar
	_add_spot(
		func() -> Rect2: return hud_loop.wizard_rect(),
		func(c: HoverCard) -> void: HudInfo.wizard(c, _hud.mirror_screen),
		func() -> void: _hud.mirror_screen.open()
	)
	_add_spot(func() -> Rect2: return hud_loop.reserve_rect(), HudInfo.reserve)
	_add_spot(func() -> Rect2: return hud_loop.pylon_rect(), HudInfo.pylon)
	_add_spot(
		func() -> Rect2: return _hud.essence_rect(),
		func(c: HoverCard) -> void: HudInfo.crystal(c, _hud.shown_layer())
	)
	_add_spot(func() -> Rect2: return hud_loop.bag_rect(), HudInfo.bag)
	_add_spot(
		func() -> Rect2: return hud_loop.mana_rect(),
		HudInfo.mana,
		send_action.bind(&"open_grimoire")
	)
	for side: int in 2:
		_add_spot(
			func() -> Rect2: return bar.slot_rect(SpellBar.CYCLE_ACTIONS[side]),
			func(c: HoverCard) -> void: HudInfo.hand(c, _caster, side),
			func() -> void: _caster.cycle_element(side)
		)
	_add_spot(
		func() -> Rect2: return bar.slot_rect(&"cycle_staff"),
		func(c: HoverCard) -> void: HudInfo.gem(c, _caster),
		send_action.bind(&"cycle_staff")
	)
	_add_spot(
		func() -> Rect2: return SpellBar.book_rect(),
		HudInfo.book,
		send_action.bind(&"open_spellbook")
	)
	for i: int in SpellArts.DEFS.size():
		_add_spot(
			func() -> Rect2: return bar.slot_rect(SpellArts.DEFS[i].action),
			func(c: HoverCard) -> void: HudInfo.art(c, _caster, i)
		)
	_add_spot(func() -> Rect2: return bar.slot_rect(HudInfo.DOOM_ACTION), HudInfo.doom)


## `where` -> Rect2 en pantalla; `info(card)` rellena su ficha; `action`, el clic (si hace algo).
func _add_spot(where: Callable, info: Callable, action: Callable = Callable()) -> void:
	var s := Spot.new()
	s.where = where
	s.info = info
	s.action = action
	add_child(s)
	_spots.append(s)


func _relocalize() -> void:
	_help.text = tr("ALT O CLIC EN EL VALLE: VOLVER A LA MIRA")
	_buttons[0].text = tr("MEJORAS  (TAB)")
	_buttons[1].text = tr("HECHIZOS  (B)")
	_buttons[2].text = tr("MENÚ  (ESC)")


func _label() -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiFonts.outline(l, C_SHADOW)
	add_child(l)
	return l


## Zona del HUD con ficha (y quizá clic): un marco dorado al pasar por encima.
class Spot:
	extends Control

	## -> Rect2 en pantalla (vacío: ahora no está).
	var where: Callable
	var info: Callable
	var action: Callable
	var hot: bool = false

	func _ready() -> void:
		if action.is_valid():
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(_set_hot.bind(true))
		mouse_exited.connect(_set_hot.bind(false))

	func follow() -> void:
		var r: Rect2 = where.call()
		visible = r.has_area()
		if visible:
			position = r.position
			size = r.size

	func _set_hot(on: bool) -> void:
		hot = on
		if on:
			AudioDirector.play_sfx(TICK_SFX, -14.0)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if action.is_valid():
				action.call()

	func _draw() -> void:
		if hot:
			draw_rect(Rect2(Vector2.ZERO, size), Color(C_GOLD, 0.16))
			draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), C_GOLD, false, 1.0)
