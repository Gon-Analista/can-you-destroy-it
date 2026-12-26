class_name Grimoire
extends Control
## El Grimorio de Constelaciones (GDD 4.3 y 7). Al abrirlo (Tab en cualquier sitio, o F en el
## atril) el mago levanta la cabeza, la noche cae sobre el valle y aparece el cielo: cada rama de
## mejoras es una constelación con su figura (`StarChart`), un árbol que nace abajo y se abre
## estrella a estrella. La Potencia de cada elemento es el tronco, con una estrella por nivel.
##
## Al señalar una estrella, la ficha de la derecha (`StarCard`) dice qué es, qué cambia y cuánto
## cuesta; con otro clic (o el botón) se inscribe: la luz corre por la rama y despierta a las
## siguientes. Aquí van los textos, la entrada y la compra; el cielo lo dibuja `SkyDome`.

const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
const DENY_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_deny_01.ogg")
const BUY_SFX: AudioStream = preload("res://audio/sfx/sfx_upgrade_buy_01.ogg")
const TEAR_BUY_SFX: AudioStream = preload("res://audio/sfx/sfx_tear_spend_01.ogg")
const OPEN_SFX: AudioStream = preload("res://audio/sfx/sfx_sky_open_01.ogg")
const CLOSE_SFX: AudioStream = preload("res://audio/sfx/sfx_sky_close_01.ogg")
const TURN_SFX: AudioStream = preload("res://audio/sfx/sfx_sky_turn_01.ogg")
const WAKE_SFX: AudioStream = preload("res://audio/sfx/sfx_sky_wake_01.ogg")
const PAD_SFX: AudioStream = preload("res://audio/sfx/amb_sky_loop.ogg")
## Pentatónica de La (semitonos): cada estrella inscrita del tronco suena una nota más arriba.
const PENTA: PackedInt32Array = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28, 31, 33]

const CORE_PAGE: StringName = StarChart.CORE_PAGE
const PAGES: Array[Array] = StarChart.PAGES
const OPEN_SEC: float = 1.15
const CLOSE_SEC: float = 0.5
const SMALL: int = UiFonts.SMALL
const CARD_AT := Vector2(436, 40)
## Fila de constelaciones, abajo a la derecha (el árbol llega hasta el borde de abajo).
const NAV_Y: float = 330.0
const NAV_STEP: float = 21.0
const C_TEXT := Color("#f2f6ff")
const C_SOFT := Color("#aab4e6")
const C_GOLD := Color("#ffd27a")
const C_PINK := Color("#ff7ad9")
const C_TEAR := Color("#b98aff")
const C_ASLEEP := Color("#7f8ac6")
const C_SHADOW := Color("#070a1e")

var is_open: bool = false
## Con texto, Tab no abre el cielo y lo dice (modo de defensa: de día no se ven las estrellas).
var sealed_text: String = ""
## Se inscribe lejos del atril (`BalanceConfig.grimoire_buy_anywhere`).
var buy_anywhere: bool = GameState.BALANCE.grimoire_buy_anywhere

var _at_sanctum: bool = false
var _page: int = 0
## Estrella elegida, en la lista de la constelación abierta.
var _star: int = 0
var _open_t: float = 0.0
var _closing: bool = false
var _t: float = 0.0
var _sky: SkyDome
var _card: StarCard
var _over: Control
var _pad: AudioStreamPlayer
var _shown_mana: float = 0.0
## Textos ya traducidos de la página abierta (se rehacen al cambiar algo, no cada fotograma).
var _names: PackedStringArray = []
var _states: PackedInt32Array = []
var _ready_count: PackedInt32Array = []
var _score: String = ""
## Sitio que ya ocupa cada nombre pintado en este fotograma.
var _taken: Array[Rect2] = []
## Aviso grande al inscribir.
var _cheer: String = ""
var _cheer_t: float = 0.0
var _cheer_y: float = 56.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sky = SkyDome.new()
	_sky.name = "Sky"
	add_child(_sky)
	_over = Control.new()
	_over.name = "Labels"
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	_card = StarCard.new()
	_card.name = "Card"
	_card.position = CARD_AT
	add_child(_card)
	_pad = AudioStreamPlayer.new()
	_pad.name = "SkyPad"
	_pad.bus = &"Ambience"
	_pad.stream = PAD_SFX  # bucle activado en la importación
	add_child(_pad)
	Events.grimoire_requested.connect(open)
	Events.grimoire_page_requested.connect(open_at)
	Events.mana_changed.connect(func(_m: int) -> void: _refresh())
	Events.tears_changed.connect(func(_n: int) -> void: _refresh())
	Events.locale_changed.connect(_refresh)
	set_process(false)


func open(at_sanctum: bool) -> void:
	if is_open and not _closing:
		_at_sanctum = at_sanctum or _at_sanctum
		_refresh()
		return
	var from_scratch: bool = not is_open
	is_open = true
	_closing = false
	_at_sanctum = at_sanctum
	visible = true
	_shown_mana = GameState.progression.mana
	_cheer_t = 0.0
	# Mira a la mejora más barata que se pueda comprar (o a la última constelación que se miró).
	var best: UpgradeNode = GameState.cheapest_affordable()
	# En el tutorial, a la que pide el tutorial (aunque haya otra más barata).
	var tutorial: Tutorial = get_tree().get_first_node_in_group(&"tutorial") as Tutorial
	if tutorial and tutorial.wanted_upgrade():
		best = tutorial.wanted_upgrade()
	if best:
		_page = StarChart.page_of(best)
	if from_scratch:
		_open_t = 0.0
		_sky.look_at_page(_page, true)
	else:
		_sky.look_at_page(_page)
	_sky.sync(false)
	_sky.set_open(_ease(_open_t))
	_sky.set_live(true)
	_star = _best_star()
	if best:
		_star = _star_of(GameState.UPGRADES.find(best))
	_sky.pointed = _star
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioDirector.play_sfx(OPEN_SFX, -3.0)
	AudioDirector.muffle_music(true, OPEN_SEC)
	_pad.volume_db = -50.0
	_pad.play()
	Events.stargaze_changed.emit(true, OPEN_SEC * 0.8)
	Events.grimoire_opened.emit()
	_refresh(true)
	set_process(true)


## Abre el cielo directamente por la constelación `page_id` (la Vitrina del Báculo).
func open_at(page_id: StringName) -> void:
	open(true)
	for i: int in PAGES.size():
		if PAGES[i][0] == page_id:
			_page = i
			_star = _best_star()
			_sky.look_at_page(_page, _open_t < 0.1)
			_sky.pointed = _star
			_refresh(true)


func close() -> void:
	if not is_open or _closing:
		return
	_closing = true
	Events.sky_covered.emit(false)
	Events.stargaze_changed.emit(false, CLOSE_SEC)
	AudioDirector.play_sfx(CLOSE_SFX, -5.0)
	AudioDirector.muffle_music(false, CLOSE_SEC)


## Pantalla de carga: el cielo dibujado unos fotogramas detrás, para compilar sus sombreadores antes
## de jugar (la primera vez que se pulsa Tab no da tirón).
func warm_up() -> void:
	_sky.warm_up()


func can_inscribe() -> bool:
	return _at_sanctum or buy_anywhere


# --- Entrada --------------------------------------------------------------------------------


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var at: Vector2 = (event as InputEventMouseMotion).position
		_sky.mouse = ((at / size) * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)
		_point_at(at)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb: InputEventMouseButton = event
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_click(mb.position)
			MOUSE_BUTTON_WHEEL_UP:
				open_page(wrapi(_page - 1, 0, PAGES.size()))
			MOUSE_BUTTON_WHEEL_DOWN:
				open_page(wrapi(_page + 1, 0, PAGES.size()))
		accept_event()


func _get_cursor_shape(at: Vector2) -> int:
	var over: bool = _nav_at(at) >= 0 or _card.button_rect().has_point(at)
	if not over and _sky.turning() <= 0.5 and not _card_rect().has_point(at):
		over = _sky.star_at(at) >= 0
	return CURSOR_POINTING_HAND if over else CURSOR_ARROW


func _point_at(at: Vector2) -> void:
	if _closing or _sky.turning() > 0.5 or _card_rect().has_point(at):
		return
	var star: int = _sky.star_at(at)
	if star >= 0 and star != _star:
		_choose(star)


func _click(at: Vector2) -> void:
	if _closing:
		return
	var nav: int = _nav_at(at)
	if nav >= 0:
		open_page(nav)
	elif _card.button_rect().has_point(at):
		try_buy()
	elif _sky.turning() <= 0.5 and not _card_rect().has_point(at):
		var star: int = _sky.star_at(at)
		if star >= 0:
			if star != _star:
				_choose(star)
			try_buy()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or _closing:
		if event.is_action_pressed(&"open_grimoire"):
			if sealed_text != "":
				# Modo de defensa: de día no hay estrellas que mirar.
				AudioDirector.play_sfx(DENY_SFX, -6.0)
				Events.hint.emit(sealed_text, GameMenu.C_CYAN)
				get_viewport().set_input_as_handled()
				return
			var sanctum: Sanctum = get_tree().get_first_node_in_group(&"sanctum") as Sanctum
			GameState.progression.learn(&"sky")
			open(sanctum != null and sanctum.player_in_range())
			get_viewport().set_input_as_handled()
		return
	if (
		event.is_action_pressed(&"open_grimoire")
		or event.is_action_pressed(&"ui_cancel")
		or event.is_action_pressed(&"interact")
	):
		close()
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_forward"):
		_step_star(Vector2.UP)
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_back"):
		_step_star(Vector2.DOWN)
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left"):
		_step_star(Vector2.LEFT)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right"):
		_step_star(Vector2.RIGHT)
	elif event.is_action_pressed(&"cycle_element_left"):
		open_page(wrapi(_page - 1, 0, PAGES.size()))
	elif event.is_action_pressed(&"cycle_element_right"):
		open_page(wrapi(_page + 1, 0, PAGES.size()))
	elif event.is_action_pressed(&"ui_accept"):
		try_buy()
	else:
		return
	get_viewport().set_input_as_handled()


## Gira el cielo hasta la constelación `page`.
func open_page(page: int) -> void:
	if page == _page or _closing:
		return
	_page = page
	_sky.look_at_page(page)
	_star = _best_star()
	_sky.pointed = _star
	AudioDirector.play_sfx(TURN_SFX, -7.0, randf_range(0.95, 1.05))
	_refresh(true)


## Elige una mejora por su índice en `GameState.UPGRADES` (gira hasta su constelación).
func select(i: int) -> void:
	var node: UpgradeNode = GameState.UPGRADES[i]
	if not GameState.progression.is_revealed(node):
		return
	open_page(StarChart.page_of(node))
	_choose(_star_of(i))


## La mejora elegida (null: la raíz de la constelación).
func selected_node() -> UpgradeNode:
	return _stars()[_star].node


func _choose(star: int) -> void:
	_star = star
	_sky.pointed = star
	AudioDirector.play_sfx(TICK_SFX, -8.0, randf_range(0.96, 1.06))
	_refresh(true)


## La estrella visible más cercana hacia `dir`.
func _step_star(dir: Vector2) -> void:
	var stars: Array[StarChart.Star] = _stars()
	var best: int = -1
	var best_d: float = INF
	for i: int in stars.size():
		if i == _star or not _shown(i):
			continue
		var d: Vector2 = stars[i].pos - stars[_star].pos
		var along: float = d.dot(dir)
		if along <= 2.0:
			continue
		var cost: float = along + absf(d.dot(dir.orthogonal())) * 2.2
		if cost < best_d:
			best = i
			best_d = cost
	if best >= 0:
		_choose(best)


func try_buy() -> void:
	var s: StarChart.Star = _stars()[_star]
	var can_buy: bool = StarChart.state_of(s, GameState.progression) == StarChart.State.READY
	if (
		s.node == null
		or not can_buy
		or not can_inscribe()
		or StarChart.is_sealed(_page, GameState.progression)
	):
		_card.deny()
		AudioDirector.play_sfx(DENY_SFX, -2.0)
		return
	var sleeping: int = _count(StarChart.State.ASLEEP)
	if not GameState.buy_upgrade(s.node):
		return
	var level: int = GameState.progression.get_level(s.node.id)
	var full: bool = level >= s.node.get_max_level()
	AudioDirector.play_sfx(BUY_SFX, -5.0, randf_range(0.97, 1.03))
	var note: int = PENTA[mini(level - 1, PENTA.size() - 1)]
	AudioDirector.play_sfx(WAKE_SFX, -4.0, pow(2.0, float(note) / 12.0 - 1.0))
	if s.node.pays_with_tears():
		AudioDirector.play_sfx(TEAR_BUY_SFX, -2.0)
	_sky.sync(true)
	var opened: bool = _count(StarChart.State.ASLEEP) < sleeping
	_sky.celebrate(_star, full or opened or s.node.needed_ratio(level - 1) > 0.0)
	_cheer = tr("¡%s!") % _bought_name(s, level)
	_cheer_t = 1.0
	# Arriba, salvo que la estrella esté ahí: que no la tape.
	_cheer_y = 56.0 if _sky.screen_of(_star).y > 130.0 else 170.0
	# En el tronco se pasa a la estrella siguiente: seguir subiendo es seguir pulsando.
	if s.is_trunk() and not full:
		_star += 1
		_sky.pointed = _star
	_refresh(true)


## Lo que se acaba de ganar: la forma nueva del hechizo o la mejora y su nivel.
func _bought_name(s: StarChart.Star, level: int) -> String:
	var n: UpgradeNode = s.node
	if s.is_trunk():
		return tr(n.level_names[level]).to_upper()
	var text: String = tr(n.display_name).to_upper()
	return text if n.get_max_level() == 1 else "%s %d" % [text, level]


# --- Estado ---------------------------------------------------------------------------------


func _stars() -> Array[StarChart.Star]:
	return _sky.constellations[_page].stars


func _shown(i: int) -> bool:
	var s: StarChart.Star = _stars()[i]
	return s.node == null or GameState.progression.is_revealed(s.node)


func _count(state: int) -> int:
	var n: int = 0
	for s: StarChart.Star in _stars():
		n += int(StarChart.state_of(s, GameState.progression) == state)
	return n


## La estrella de la constelación abierta que toca comprar de la mejora `index`.
func _star_of(index: int) -> int:
	var stars: Array[StarChart.Star] = _stars()
	var last: int = 0
	for i: int in stars.size():
		if stars[i].index != index:
			continue
		last = i
		if StarChart.state_of(stars[i], GameState.progression) != StarChart.State.LIT:
			return i
	return last


## La primera que se puede inscribir; si no, la primera a la que ya se llega.
func _best_star() -> int:
	var stars: Array[StarChart.Star] = _stars()
	for want: int in [StarChart.State.READY, StarChart.State.OPEN]:
		for i: int in stars.size():
			if StarChart.state_of(stars[i], GameState.progression) == want:
				return i
	return 0


func _refresh(fresh: bool = false) -> void:
	if not is_open:
		return
	var prog: Progression = GameState.progression
	_sky.sync(true)
	_card.show_star(_stars()[_star], _page, can_inscribe(), fresh)
	var sealed: bool = StarChart.is_sealed(_page, prog)
	_names.clear()
	_states.clear()
	for s: StarChart.Star in _stars():
		_states.append(StarChart.State.ASLEEP if sealed else StarChart.state_of(s, prog))
		if s.node == null:
			_names.append("")
		elif s.is_trunk():
			_names.append(tr(s.node.level_names[s.level + 1]).to_upper())
		else:
			_names.append(tr(s.node.display_name).to_upper())
	var t: Vector2i = StarChart.tally(_stars(), prog)
	_score = tr("%d DE %d ESTRELLAS") % [t.x, t.y]
	_ready_count.clear()
	for page: int in PAGES.size():
		var n: int = 0
		for s: StarChart.Star in _sky.constellations[page].stars:
			n += int(StarChart.state_of(s, prog) == StarChart.State.READY and s.node != null)
		_ready_count.append(0 if StarChart.is_sealed(page, prog) else n)


# --- Fotograma ------------------------------------------------------------------------------


static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _process(raw: float) -> void:
	var delta: float = raw / maxf(Engine.time_scale, 0.01)
	_t += delta
	if _closing:
		_open_t = maxf(0.0, _open_t - delta / CLOSE_SEC)
		if _open_t <= 0.0:
			_finish_close()
			return
	elif _open_t < 1.0:
		_open_t = minf(1.0, _open_t + delta / OPEN_SEC)
		if _open_t >= 1.0:
			Events.sky_covered.emit(true)
	_pad.volume_db = lerpf(-50.0, -12.0, sqrt(_open_t))
	_sky.set_open(_ease(_open_t))
	_sky.tick(delta)
	_card.tick(delta)
	_cheer_t = maxf(0.0, _cheer_t - delta * 0.6)
	var target: float = GameState.progression.mana
	_shown_mana = lerpf(_shown_mana, target, 1.0 - exp(-delta * 12.0))
	if absf(_shown_mana - target) < 0.5:
		_shown_mana = target
	# Las letras llegan cuando el cielo ya está; al girar, la ficha espera a que se pare.
	var ink: float = smoothstep(0.7, 1.0, _open_t)
	_over.modulate.a = ink
	_card.modulate.a = ink * (1.0 - _sky.turning() * 0.85)
	_over.queue_redraw()


func _finish_close() -> void:
	is_open = false
	_closing = false
	visible = false
	_sky.set_live(false)
	_pad.stop()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.grimoire_closed.emit()
	set_process(false)


func _card_rect() -> Rect2:
	return Rect2(CARD_AT, Vector2(StarCard.W, _card.button_rect().end.y - CARD_AT.y + StarCard.PAD))


func _button_rect() -> Rect2:
	return _card.button_rect()


## Sitio de la constelación `i` en la fila de abajo.
func _nav_rect(i: int) -> Rect2:
	var mid: float = CARD_AT.x + StarCard.W * 0.5
	var x: float = mid + (float(i) - float(PAGES.size() - 1) * 0.5) * NAV_STEP
	return Rect2(roundf(x) - 10.0, NAV_Y - 10.0, 20.0, 20.0)


func _nav_at(p: Vector2) -> int:
	for i: int in PAGES.size():
		if _nav_rect(i).has_point(p):
			return i
	return -1


# --- Textos ---------------------------------------------------------------------------------


func _draw_over() -> void:
	var accent: Color = StarChart.color_of(_page)
	var calm: float = 1.0 - _sky.turning()
	# Nombre de la constelación, arriba a la izquierda.
	var title: String = tr(str(PAGES[_page][4]))
	_print(UiFonts.TITLE, UiFonts.BIG, title, Vector2(14, 8), Color(accent.lightened(0.3), calm))
	_print(
		UiFonts.BOLD,
		SMALL,
		"%s  ·  %s" % [tr(str(PAGES[_page][1])), _score],
		Vector2(15, 34),
		Color(C_SOFT, calm)
	)
	_draw_funds()
	if calm > 0.02:
		_draw_names(calm)
	_draw_nav()
	_draw_cheer()


func _draw_funds() -> void:
	var tears: bool = PAGES[_page][0] == CORE_PAGE
	var text: String = (
		str(GameState.progression.tears) if tears else Hud.format_int(roundi(_shown_mana))
	)
	var w: float = StarCard._width(UiFonts.TITLE, text, UiFonts.HEAD)
	var x: float = CARD_AT.x + StarCard.W - w
	_print(UiFonts.TITLE, UiFonts.HEAD, text, Vector2(x, 18), C_TEXT)
	var icon: PackedStringArray = GrimoireIcons.TEAR_ICON if tears else GrimoireIcons.MANA_ICON
	StarCard.draw_icon(_over, icon, Vector2(x - 13, 21), 1, C_TEAR if tears else C_PINK)
	var label: String = tr("LÁGRIMAS") if tears else tr("MANÁ")
	var lw: float = StarCard._width(UiFonts.BOLD, label)
	_print(UiFonts.BOLD, SMALL, label, Vector2(x - 19 - lw, 20), C_SOFT)


## Nombres junto a sus estrellas: las mejoras de las ramas siempre; del tronco, sólo la que toca
## y la señalada (catorce nombres a la vez no se leen).
func _draw_names(calm: float) -> void:
	var stars: Array[StarChart.Star] = _stars()
	_taken.clear()
	for trunk: bool in [false, true]:
		for i: int in stars.size():
			var s: StarChart.Star = stars[i]
			if s.node == null or s.is_trunk() != trunk or not _shown(i):
				continue
			var st: int = _states[i]
			var next: bool = st == StarChart.State.READY or st == StarChart.State.OPEN
			if trunk and i != _star and not next:
				continue
			var spot: Vector2 = _name_spot(i, trunk)
			_print(UiFonts.BOLD, SMALL, _names[i], spot, Color(_name_color(i, st), calm))


func _name_color(i: int, state: int) -> Color:
	if i == _star:
		return C_TEXT
	match state:
		StarChart.State.READY:
			return C_GOLD
		StarChart.State.LIT:
			return StarChart.color_of(_page).lightened(0.35)
		StarChart.State.ASLEEP:
			return C_ASLEEP
	return C_SOFT


## Dónde va el nombre de la estrella `i` (esquina de arriba): debajo del medallón; en el tronco, al
## lado que no tape otro nombre.
func _name_spot(i: int, trunk: bool) -> Vector2:
	var at: Vector2 = _sky.screen_of(i)
	var w: float = StarCard._width(UiFonts.BOLD, _names[i])
	var last_x: float = CARD_AT.x - 6.0 - w
	if not trunk:
		var under := Vector2(clampf(at.x - w * 0.5, 4.0, last_x), minf(at.y + 19.0, 346.0))
		_taken.append(Rect2(under, Vector2(w, 13)))
		return under
	var right := Vector2(clampf(at.x + 15.0, 4.0, last_x), at.y - 7.0)
	var left := Vector2(clampf(at.x - 15.0 - w, 4.0, last_x), at.y - 7.0)
	var first: Vector2 = right if _stars()[i].pos.x >= StarChart.CANVAS.x * 0.5 else left
	for spot: Vector2 in [first, left if first == right else right]:
		var box := Rect2(spot, Vector2(w, 13))
		if not _taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
			_taken.append(box)
			return spot
	return first


func _draw_nav() -> void:
	var prog: Progression = GameState.progression
	for i: int in PAGES.size():
		var r: Rect2 = _nav_rect(i)
		var c: Vector2 = r.get_center()
		var here: bool = i == _page
		var col: Color = StarChart.color_of(i)
		var sealed: bool = StarChart.is_sealed(i, prog)
		_over.draw_circle(c, 9.0, Color(C_SHADOW, 0.72))
		_over.draw_arc(c, 9.0, 0.0, TAU, 28, Color(col, 1.0 if here else 0.3), 1.0)
		if here:
			_over.draw_arc(c, 11.0, 0.0, TAU, 32, Color(col, 0.45), 1.0)
		var icon: PackedStringArray = (
			GrimoireIcons.LOCK_ICON if sealed else GrimoireIcons.PAGE_ICONS[i]
		)
		StarCard.draw_icon(_over, icon, c - Vector2(4, 4), 1, col if here else Color(col, 0.65))
		if _ready_count[i] > 0:
			# Cuántas estrellas esperan ahí.
			var b: Vector2 = c + Vector2(6, -9)
			var pulse: float = 0.5 + 0.5 * sin(_t * 4.2)
			_over.draw_circle(b, 5.0 + pulse * 0.6, C_GOLD)
			var n: String = str(_ready_count[i])
			var w: float = StarCard._width(UiFonts.BOLD, n)
			var at := Vector2(roundf(b.x - w * 0.5), roundf(b.y + 4.0))
			_over.draw_string(
				UiFonts.BOLD, at, n, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL, Color("#2a1d4a")
			)
	var left: float = _nav_rect(0).position.x - 9.0
	var right: float = _nav_rect(PAGES.size() - 1).end.x + 3.0
	_print(UiFonts.BOLD, SMALL, "Q", Vector2(left, NAV_Y - 7), C_SOFT)
	_print(UiFonts.BOLD, SMALL, "E", Vector2(right, NAV_Y - 7), C_SOFT)
	var help: String = tr("CLIC: INSCRIBIR  ·  TAB: VOLVER")
	var hw: float = StarCard._width(UiFonts.BODY, help)
	_print(
		UiFonts.BODY,
		SMALL,
		help,
		Vector2(CARD_AT.x + (StarCard.W - hw) * 0.5, NAV_Y + 14),
		Color(C_SOFT, 0.8)
	)


func _draw_cheer() -> void:
	if _cheer_t <= 0.0:
		return
	var a: float = clampf(_cheer_t * 3.0, 0.0, 1.0)
	var w: float = StarCard._width(UiFonts.TITLE, _cheer, UiFonts.BIG)
	var rise: float = roundf(pow(1.0 - _cheer_t, 2.0) * 10.0)
	var at := Vector2(maxf(6.0, SkyDome.CENTER.x - w * 0.5), _cheer_y - rise)
	_print(UiFonts.TITLE, UiFonts.BIG, _cheer, at, Color(C_GOLD, a))


## Texto con contorno en `at` (esquina de arriba), a píxel entero.
func _print(font: Font, px: int, text: String, at: Vector2, col: Color) -> void:
	var base := (at + Vector2(0, font.get_ascent(px))).round()
	var edge := Color(C_SHADOW, col.a * 0.9)
	var fat: int = UiFonts.OUTLINE * (2 if px == UiFonts.BIG else 1)
	_over.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, fat, edge)
	_over.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
