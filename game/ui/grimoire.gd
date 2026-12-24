class_name Grimoire
extends Control
## El Grimorio de Constelaciones (GDD 4.3 y 7): un libro que se abre a pantalla. A la izquierda,
## un cielo nocturno donde cada mejora es una estrella de la constelación (más grande y brillante
## con cada nivel; dorada y latiendo si se puede comprar). A la derecha, la página de pergamino de
## la estrella elegida, que se escribe sola: qué hace, cómo está ahora y cómo quedará, el coste y
## el botón INSCRIBIR. Se compra sólo junto al atril del Santuario; con Tab se puede consultar en
## cualquier sitio.
## Cada mejora es un medallón con su icono (dorado y latiendo si se puede comprar, cian si está
## completa, apagado con candado si le falta algo) y sus niveles en pips debajo. Al pasar el ratón
## por encima sale una ficha (`GrimoireTooltip`) con qué hace, ahora y siguiente, y el coste.
## Todo se dibuja a píxel entero con las fuentes pixel del HUD.

const OPEN_SFX: AudioStream = preload("res://audio/sfx/sfx_book_open_01.ogg")
const CLOSE_SFX: AudioStream = preload("res://audio/sfx/sfx_book_close_01.ogg")
const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
const DENY_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_deny_01.ogg")
const BUY_SFX: AudioStream = preload("res://audio/sfx/sfx_upgrade_buy_01.ogg")
const TEAR_BUY_SFX: AudioStream = preload("res://audio/sfx/sfx_tear_spend_01.ogg")

const BOOK := Rect2i(70, 34, 500, 292)
const LEFT_PAGE := Rect2i(80, 42, 236, 276)
const RIGHT_PAGE := Rect2i(324, 42, 236, 276)
## Última página: los nodos finales, pagados con Lágrimas del Núcleo (GDD 6.1). Se abre al llegar
## al Corazón Cristalino; la Gran Convergencia sólo aparece con el Núcleo expuesto.
const CORE_PAGE: StringName = &"core"
## Páginas del Grimorio: una constelación por elemento (y la del Mago, con lo general).
## [id del elemento ("" = Mago), nombre, color del título, cielo, cielo profundo, se abre con
## el Pilón al...].
# i18n
const PAGES: Array[Array] = [
	[&"", "MAGO", "#ffd27a", "#1b2a6b", "#141c4d", 0.0],
	[&"spark", "CHISPA", "#ff9a3a", "#3a1840", "#26102e", 0.0],
	[&"frost", "ESCARCHA", "#a5dae5", "#14305a", "#0d2042", 0.1],
	[&"bolt", "RAYO", "#ffe66b", "#2a2450", "#1b1838", 0.25],
	[&"wind", "VIENTO", "#9ff0d0", "#163a3a", "#0e2828", 0.35],
	[&"earth", "TIERRA", "#c9a26b", "#2e2a24", "#1f1c18", 0.5],
	[&"arcane", "ARCANO", "#c79bff", "#24164a", "#170e33", 0.75],
	# [&"staff", "BÁCULO", ...]: apagada con el báculo (StaffCombos.ENABLED).
	[CORE_PAGE, "NÚCLEO", "#ff7ad9", "#1e0c33", "#12061f", 0.8],
]
# i18n
const PAGE_TITLES: PackedStringArray = [
	"CONSTELACIÓN DEL MAGO",
	"CONSTELACIÓN DE LA CHISPA",
	"CONSTELACIÓN DE LA ESCARCHA",
	"CONSTELACIÓN DEL RAYO",
	"CONSTELACIÓN DEL VIENTO",
	"CONSTELACIÓN DE LA TIERRA",
	"CONSTELACIÓN DEL ARCANO",
	"CONSTELACIÓN DEL NÚCLEO",
]
## Los tres últimos niveles de cada Potencia (13, 14 y 15).
# i18n
const NUKE_NAMES: PackedStringArray = ["CATACLISMO", "EXTINCIÓN", "FIN DEL MUNDO"]
const TAB_W: int = 26
const SMALL: int = UiFonts.SMALL
const LINE: int = UiFonts.LINE
## Primera línea de la descripción de la página derecha (debajo, AHORA y SIGUIENTE se colocan
## según las líneas que ocupe).
const DESC_Y: int = 106
## Medallón de cada mejora: lado en píxeles (icono de 8x8 a x2 más el marco) y radio para el ratón.
const MEDAL: int = 20
const MEDAL_HIT: float = 12.0
## El nombre va debajo del medallón y de sus pips.
const LABEL_DY: int = 16

const C_INK := Color("#2a1d4a")
const C_INK_SOFT := Color("#6a5a86")
const C_PAGE := Color("#f1e8d8")
const C_PAGE_SHADE := Color("#e0d2bb")
const C_PAGE_EDGE := Color("#c9b693")
const C_SKY := Color("#1b2a6b")
const C_SKY_DEEP := Color("#141c4d")
const C_COVER := Color("#3b2a7a")
const C_COVER_DARK := Color("#24184f")
const C_GOLD := Color("#d8a23a")
const C_GOLD_LIGHT := Color("#ffd27a")
const C_CYAN := Color("#c9f6ff")
const C_DIM := Color("#8a95c9")
const C_LOCKED := Color("#4a4f80")
const C_PINK := Color("#ff7ad9")
const C_RED := Color("#c8423a")
const C_SHADOW := Color("#14183a")
const C_TEAR := Color("#8a4fe0")

## Iconos (ver GrimoireIcons): los usan también el Libro de Combinaciones y el HUD.
const ICONS: Dictionary[StringName, PackedStringArray] = GrimoireIcons.ICONS
const PAGE_ICONS: Array[PackedStringArray] = GrimoireIcons.PAGE_ICONS
const LOCK_ICON: PackedStringArray = GrimoireIcons.LOCK_ICON
const MANA_ICON: PackedStringArray = GrimoireIcons.MANA_ICON

var is_open: bool = false

var _at_sanctum: bool = false
var _selected: int = 0
var _page: int = 0
var _open_t: float = 0.0
var _closing: bool = false
var _t: float = 0.0
var _dust: PackedVector3Array = PackedVector3Array()
var _content: Control
var _title: Label
var _page_title: Label
var _level: Label
var _desc: Label
var _now: Label
var _next: Label
var _cost: Label
var _button: Label
var _footer: Label
var _mana: Label
var _star_labels: Array[Label] = []
var _tooltip: GrimoireTooltip
## Mejora bajo el ratón (-1: ninguna): su ficha flota junto al medallón.
var _hover: int = -1
var _write_t: float = 1.0
var _write_speed: float = 4.0
var _deny_t: float = 0.0
var _flash_t: PackedFloat32Array = PackedFloat32Array()
var _shown_mana: float = 0.0
## Partículas 2D propias (píxeles dorados al inscribir): pos, vel, vida.
var _parts_pos: PackedVector2Array = PackedVector2Array()
var _parts_vel: PackedVector2Array = PackedVector2Array()
var _parts_life: PackedFloat32Array = PackedFloat32Array()
var _parts_col: PackedColorArray = PackedColorArray()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flash_t.resize(GameState.UPGRADES.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i: int in 70:
		_dust.append(
			Vector3(rng.randi_range(4, LEFT_PAGE.size.x - 4), rng.randi_range(18, 260), rng.randf())
		)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.size = Vector2(640, 360)
	add_child(_content)
	_title = _label("", SMALL, C_GOLD_LIGHT, Rect2(80, 62, 236, LINE), 1, true)
	for i: int in GameState.UPGRADES.size():
		var p: Vector2i = GameState.UPGRADES[i].star_pos + LEFT_PAGE.position
		_star_labels.append(_label("", SMALL, C_DIM, Rect2(p.x - 60, p.y + LABEL_DY, 120, LINE), 1))
	var rx: int = RIGHT_PAGE.position.x
	var ry: int = RIGHT_PAGE.position.y
	_page_title = _label("", UiFonts.HEAD, C_INK, Rect2(rx + 46, ry + 12, 184, 14), 0, true)
	_level = _label("", SMALL, C_INK_SOFT, Rect2(rx + 46, ry + 28, 184, LINE), 0)
	_desc = _label("", SMALL, C_INK, Rect2(rx + 12, DESC_Y, 212, LINE * 5), 0)
	UiFonts.paragraph(_desc)
	_now = _label("", SMALL, C_INK_SOFT, Rect2(rx + 12, ry + 124, 212, LINE), 0)
	UiFonts.paragraph(_now)
	_next = _label("", SMALL, Color("#7a3fae"), Rect2(rx + 12, ry + 138, 212, LINE), 0)
	UiFonts.paragraph(_next)
	_cost = _label("", UiFonts.HEAD, C_INK, Rect2(rx + 36, ry + 179, 160, 14), 0, true)
	_button = _label("", SMALL, C_INK, Rect2(rx + 14, ry + 213, 208, LINE), 1, true)
	_mana = _label("", SMALL, C_GOLD_LIGHT, Rect2(rx + 106, ry - 11, 120, LINE), 2, true)
	_footer = _label(_footer_text(), SMALL, C_CYAN, Rect2(10, 329, 620, LINE), 1, true)
	# La ficha flotante va la última: por encima de los nombres y de la página derecha.
	_tooltip = GrimoireTooltip.new()
	_content.add_child(_tooltip)
	Events.grimoire_requested.connect(open)
	Events.grimoire_page_requested.connect(open_at)
	Events.mana_changed.connect(func(_m: int) -> void: _refresh())
	Events.tears_changed.connect(func(_n: int) -> void: _refresh())
	Events.locale_changed.connect(func() -> void: _footer.text = _footer_text())
	set_process(false)


func _footer_text() -> String:
	return tr("Q/E ELEMENTO  ·  W/S ESTRELLA  ·  CLIC O ESPACIO: INSCRIBIR  ·  TAB / ESC CERRAR")


func open(at_sanctum: bool) -> void:
	if is_open and not _closing:
		_at_sanctum = at_sanctum or _at_sanctum
		_refresh()
		return
	is_open = true
	_closing = false
	_at_sanctum = at_sanctum
	visible = true
	_open_t = 0.0
	_shown_mana = GameState.progression.mana
	# Abre por la mejora más barata que se pueda comprar (o la primera sin completar).
	var best: UpgradeNode = GameState.cheapest_affordable()
	if best:
		_selected = GameState.UPGRADES.find(best)
	_page = _page_of(GameState.UPGRADES[_selected])
	_write_t = 0.0
	_write_speed = 2.5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioDirector.play_sfx(OPEN_SFX, -4.0)
	Events.grimoire_opened.emit()
	_refresh()
	set_process(true)


## Abre el libro (para comprar) directamente por la página `page_id` (la Vitrina del Báculo).
func open_at(page_id: StringName) -> void:
	open(true)
	for i: int in PAGES.size():
		if PAGES[i][0] == page_id and i != _page:
			_page = i
			var nodes: Array[int] = _page_nodes()
			if not nodes.is_empty():
				_selected = nodes[0]
			_refresh()
			return


func close() -> void:
	if not is_open or _closing:
		return
	_closing = true
	_set_hover(-1)
	AudioDirector.play_sfx(CLOSE_SFX, -6.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hover: int = _star_at((event as InputEventMouseMotion).position)
		_set_hover(hover)
		if hover >= 0 and hover != _selected:
			select(hover)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb: InputEventMouseButton = event
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var tab: int = _tab_at(mb.position)
		var star: int = _star_at(mb.position)
		if tab >= 0:
			open_page(tab)
		elif star >= 0:
			select(star)
		elif _button_rect().has_point(mb.position - _ofs()):
			try_buy()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		if event.is_action_pressed(&"open_grimoire"):
			var sanctum: Sanctum = get_tree().get_first_node_in_group(&"sanctum") as Sanctum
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
		_step_star(-1)
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_back"):
		_step_star(1)
	elif event.is_action_pressed(&"cycle_element_left") or event.is_action_pressed(&"ui_left"):
		open_page(wrapi(_page - 1, 0, PAGES.size()))
	elif event.is_action_pressed(&"cycle_element_right") or event.is_action_pressed(&"ui_right"):
		open_page(wrapi(_page + 1, 0, PAGES.size()))
	elif event.is_action_pressed(&"ui_accept"):
		try_buy()
	else:
		return
	get_viewport().set_input_as_handled()


## Abre la constelación de un elemento (pasa la página con su aleteo).
func open_page(page: int) -> void:
	if page == _page:
		return
	_page = page
	_set_hover(-1)
	var nodes: Array[int] = _page_nodes()
	if not nodes.is_empty():
		_selected = nodes[0]
	_write_t = 0.0
	_write_speed = 4.0
	AudioDirector.play_sfx(OPEN_SFX, -10.0, 1.25)
	_refresh()


## Ficha flotante de la mejora `i` bajo el ratón (-1 la quita).
func _set_hover(i: int) -> void:
	_hover = i
	if i < 0 or _page_locked():
		_hover = -1
		_tooltip.hide_tip()
		return
	_show_tooltip()


func _show_tooltip() -> void:
	var node: UpgradeNode = GameState.UPGRADES[_hover]
	var center := Vector2(node.star_pos + LEFT_PAGE.position)
	_tooltip.show_for(node, center, Color(str(PAGES[_page][2])))


## Mejora bajo el ratón (para pruebas y capturas).
func hovered() -> int:
	return _hover


## Índices (en GameState.UPGRADES) de las estrellas de la página abierta.
func _page_nodes() -> Array[int]:
	var out: Array[int] = []
	var el: StringName = PAGES[_page][0]
	for i: int in GameState.UPGRADES.size():
		var n: UpgradeNode = GameState.UPGRADES[i]
		if n.element == el and GameState.progression.is_revealed(n):
			out.append(i)
	return out


func _page_of(node: UpgradeNode) -> int:
	for i: int in PAGES.size():
		if PAGES[i][0] == node.element:
			return i
	return 0


func _page_locked() -> bool:
	return _page_sealed(_page) or _page_nodes().is_empty()


## La página del Núcleo duerme hasta llegar al Corazón Cristalino (o tener alguna Lágrima).
func _page_sealed(page: int) -> bool:
	var prog: Progression = GameState.progression
	if PAGES[page][0] == CORE_PAGE:
		return prog.deepest_layer < TearDrops.HEART_LAYER and prog.tears_total == 0
	return not _has_nodes(page)


func _step_star(dir: int) -> void:
	var nodes: Array[int] = _page_nodes()
	if nodes.is_empty():
		return
	var at: int = maxi(nodes.find(_selected), 0)
	select(nodes[wrapi(at + dir, 0, nodes.size())])


## Elige una estrella (con sonido y la página que se reescribe).
func select(i: int) -> void:
	if not GameState.progression.is_revealed(GameState.UPGRADES[i]):
		return
	_selected = i
	_write_t = 0.0
	_write_speed = 5.0
	AudioDirector.play_sfx(TICK_SFX, -6.0)
	_refresh()


func try_buy() -> void:
	if _page_locked():
		_deny_t = 0.35
		AudioDirector.play_sfx(DENY_SFX, -2.0)
		return
	var node: UpgradeNode = GameState.UPGRADES[_selected]
	var block: StringName = GameState.progression.purchase_block(node)
	if block != &"" or not _at_sanctum:
		_deny_t = 0.35
		AudioDirector.play_sfx(DENY_SFX, -2.0)
		return
	if not GameState.buy_upgrade(node):
		return
	# Suave y con una pizca de variación: se oye muchas veces seguidas.
	AudioDirector.play_sfx(BUY_SFX, -5.0, randf_range(0.97, 1.03))
	if node.pays_with_tears():
		AudioDirector.play_sfx(TEAR_BUY_SFX, -2.0)
	_flash_t[_selected] = 1.0
	_write_t = 0.0
	_write_speed = 1.6
	var star: Vector2 = Vector2(node.star_pos + LEFT_PAGE.position)
	_burst(star, 26, [C_GOLD_LIGHT, C_PINK, C_CYAN])
	_burst(_button_rect().get_center(), 18, [C_GOLD_LIGHT, C_GOLD])
	var lvl: int = GameState.progression.get_level(node.id)
	var title: String = tr("¡%s %s!") % [tr(node.display_name).to_upper(), _roman(lvl)]
	if lvl < node.level_names.size() and node.level_names[lvl] != "":
		# Mejoras que cambian la forma del hechizo: se anuncia la forma nueva.
		title = tr("¡%s!") % tr(node.level_names[lvl]).to_upper()
	Events.hint.emit(title, C_GOLD_LIGHT)
	_refresh()


func _process(delta: float) -> void:
	_t += delta
	if _closing:
		_open_t = maxf(0.0, _open_t - delta * 6.0)
		if _open_t <= 0.0:
			is_open = false
			_closing = false
			visible = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			Events.grimoire_closed.emit()
			set_process(false)
			return
	else:
		_open_t = minf(1.0, _open_t + delta * 5.0)
	_write_t = minf(1.0, _write_t + delta * _write_speed)
	_desc.visible_ratio = _write_t
	_deny_t = maxf(0.0, _deny_t - delta)
	for i: int in _flash_t.size():
		_flash_t[i] = maxf(0.0, _flash_t[i] - delta * 1.5)
	var target: float = GameState.progression.mana
	_shown_mana = lerpf(_shown_mana, target, 1.0 - exp(-delta * 12.0))
	if absf(_shown_mana - target) < 0.5:
		_shown_mana = target
	if PAGES[_page][0] == CORE_PAGE:
		_mana.text = tr("LÁGRIMAS  %d") % GameState.progression.tears
	else:
		_mana.text = tr("MANÁ  %s") % Hud.format_int(roundi(_shown_mana))
	_update_particles(delta)
	_content.position = _ofs()
	# El coste tiembla en rojo si no se puede inscribir.
	var shake: float = sin(_deny_t * 70.0) * 3.0 * (_deny_t / 0.35)
	_cost.position.x = RIGHT_PAGE.position.x + 36 + roundi(shake)
	queue_redraw()


## Desplazamiento del libro mientras se abre o se cierra: sube desde abajo a píxel entero.
func _ofs() -> Vector2:
	var k: float = 1.0 - pow(1.0 - _open_t, 3.0)
	return Vector2(0, roundi((1.0 - k) * 260.0))


func _refresh() -> void:
	if not is_open:
		return
	if _hover >= 0:
		_show_tooltip()
	var prog: Progression = GameState.progression
	var page: Array = PAGES[_page]
	_title.text = tr(PAGE_TITLES[_page])
	_title.add_theme_color_override(&"font_color", Color(str(page[2])))
	for i: int in GameState.UPGRADES.size():
		var n: UpgradeNode = GameState.UPGRADES[i]
		var lvl: int = prog.get_level(n.id)
		var label: Label = _star_labels[i]
		label.visible = n.element == page[0] and prog.is_revealed(n) and not _page_locked()
		var block: StringName = prog.purchase_block(n)
		# Con candado sólo el icono: el nombre sale en la ficha al pasar el ratón.
		label.text = tr(n.display_name).to_upper() if block != &"locked" else ""
		var c: Color = C_DIM
		if block == &"max":
			c = C_CYAN
		elif block == &"":
			c = C_GOLD_LIGHT
		elif block == &"locked":
			c = C_LOCKED
		elif lvl > 0:
			c = Color("#c79bff")
		label.add_theme_color_override(&"font_color", c)
		_place_star_label(label, n)
	if _page_locked():
		_page_title.text = tr(str(page[1]))
		_level.text = tr("ELEMENTO DORMIDO")
		_desc.text = (
			tr("Su constelación aún no brilla. Despertará cuando el Pilón de Maná llegue al %d %%.")
			% roundi(VariantCast.to_float(page[5]) * 100.0)
		)
		if page[0] == CORE_PAGE:
			_level.text = tr("PÁGINA SELLADA")
			_desc.text = tr(
				(
					"Late muy dentro del Cristal Madre. Excava hasta el Corazón Cristalino: allí lloran"
					+ " las Lágrimas del Núcleo que abren esta página."
				)
			)
		_now.text = ""
		_next.text = ""
		_cost.text = ""
		_button.text = tr("SELLADO")
		_button.add_theme_color_override(&"font_color", C_INK_SOFT)
		return
	var node: UpgradeNode = GameState.UPGRADES[_selected]
	var level: int = prog.get_level(node.id)
	var max_level: int = node.get_max_level()
	var block_sel: StringName = prog.purchase_block(node)
	_page_title.text = tr(node.display_name).to_upper()
	_level.text = tr("NIVEL %d DE %d") % [level, max_level]
	_desc.text = tr(node.description)
	_now.text = tr("AHORA: %s") % tr(node.describe_level(level))
	if level < max_level:
		_next.text = tr("SIGUIENTE: %s") % tr(node.describe_level(level + 1))
	else:
		_next.text = ""
	_layout_texts()
	if level < max_level:
		var cost: int = node.cost_for_level(level)
		_cost.text = Hud.format_int(cost)
		var ok: bool = (prog.tears if node.pays_with_tears() else prog.mana) >= cost
		_cost.add_theme_color_override(&"font_color", C_INK if ok else C_RED)
	else:
		_cost.text = ""
	match block_sel:
		&"max":
			_button.text = tr("¡CONSTELACIÓN COMPLETA!")
		&"locked":
			_button.text = tr("NECESITA: %s") % _prereq_names(node)
		&"apex":
			_button.text = apex_text(node, level)
		&"mana":
			_button.text = (
				tr("TE FALTAN %s DE MANÁ") % Hud.format_int(node.cost_for_level(level) - prog.mana)
			)
		&"tears":
			var missing: int = node.cost_for_level(level) - prog.tears
			_button.text = (
				tr("TE FALTA 1 LÁGRIMA") if missing == 1 else tr("TE FALTAN %d LÁGRIMAS") % missing
			)
		_:
			_button.text = (
				tr("INSCRIBIR  [CLIC]") if _at_sanctum else tr("VE AL ATRIL DEL SANTUARIO")
			)
	var can_buy: bool = block_sel == &"" and _at_sanctum
	_button.add_theme_color_override(&"font_color", C_INK if can_buy else C_INK_SOFT)


## Nombre centrado bajo su estrella, pero entero dentro de la página del cielo.
func _place_star_label(label: Label, node: UpgradeNode) -> void:
	var w: float = UiFonts.BODY.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x
	var cx: float = node.star_pos.x + LEFT_PAGE.position.x
	var lo: float = LEFT_PAGE.position.x + 4.0
	var hi: float = LEFT_PAGE.end.x - 4.0 - w
	label.size.x = w
	label.position.x = roundf(clampf(cx - w * 0.5, lo, hi))
	# Al pie de la página no cabe debajo: el nombre va encima del medallón.
	var below: int = node.star_pos.y + LABEL_DY
	if below + LINE > LEFT_PAGE.size.y - 2:
		below = node.star_pos.y - MEDAL / 2 - LINE - 1
	label.position.y = LEFT_PAGE.position.y + below


## La descripción ocupa las líneas que necesite; AHORA y SIGUIENTE van justo debajo.
func _layout_texts() -> void:
	var pitch: int = UiFonts.PITCH
	var y: int = DESC_Y + _desc.get_line_count() * pitch + 5
	_desc.size.y = _desc.get_line_count() * pitch
	for l: Label in [_now, _next]:
		l.position.y = y
		l.size.y = LINE
		y += l.get_line_count() * pitch + 1


func _prereq_names(node: UpgradeNode) -> String:
	var names: PackedStringArray = []
	for req: StringName in node.prerequisites:
		if String(req).begins_with("recipe:"):
			names.append(tr("DESCUBRIR LA BOLA DE FUEGO"))
		elif String(req).begins_with("pylon:"):
			names.append(
				tr("EL PILÓN AL %d %%") % roundi(float(String(req).get_slice(":", 1)) * 100.0)
			)
		for n: UpgradeNode in GameState.UPGRADES:
			if n.id == req:
				names.append(tr(n.display_name).to_upper())
	return ", ".join(names)


func _star_at(p: Vector2) -> int:
	var local: Vector2 = p - _ofs()
	for i: int in _page_nodes():
		var d: Vector2 = (
			(local - Vector2(GameState.UPGRADES[i].star_pos + LEFT_PAGE.position)).abs()
		)
		if d.x <= MEDAL_HIT and d.y <= MEDAL_HIT + 3.0:
			return i
	return -1


## Pestaña bajo el puntero (o -1).
func _tab_at(p: Vector2) -> int:
	var local: Vector2 = p - _ofs()
	for i: int in PAGES.size():
		if _tab_rect(i).has_point(local):
			return i
	return -1


func _tab_rect(i: int) -> Rect2:
	return Rect2(LEFT_PAGE.position.x + 4 + i * (TAB_W + 2), LEFT_PAGE.position.y + 2, TAB_W, 14)


func _button_rect() -> Rect2:
	return Rect2(RIGHT_PAGE.position.x + 14, RIGHT_PAGE.position.y + 208, 208, 22)


func _draw() -> void:
	var o: Vector2 = _ofs()
	# Velo sobre el valle (tramado, como el resto de transparencias pixel art).
	var veil: float = _open_t * 0.6
	draw_rect(Rect2(Vector2.ZERO, size), Color(C_SHADOW, veil))
	# Tapas de cuero con esquinas de oro.
	var book := Rect2(Vector2(BOOK.position) + o, Vector2(BOOK.size))
	draw_rect(book.grow(2), C_SHADOW)
	draw_rect(book, C_COVER_DARK)
	draw_rect(book.grow(-2), C_COVER)
	for corner: Vector2 in [
		book.position,
		book.position + Vector2(book.size.x - 10, 0),
		book.position + Vector2(0, book.size.y - 10),
		book.end - Vector2(10, 10)
	]:
		draw_rect(Rect2(corner, Vector2(10, 10)), C_GOLD)
		draw_rect(Rect2(corner + Vector2(3, 3), Vector2(4, 4)), C_GOLD_LIGHT)
	_draw_left_page(o)
	_draw_right_page(o)
	# Lomo.
	draw_rect(Rect2(Vector2(316, 40) + o, Vector2(8, 280)), C_COVER_DARK)
	draw_rect(Rect2(Vector2(319, 40) + o, Vector2(2, 280)), C_GOLD)
	for i: int in _parts_pos.size():
		if _parts_life[i] > 0.0:
			draw_rect(Rect2(_parts_pos[i].round() + o, Vector2(2, 2)), _parts_col[i])


func _draw_left_page(o: Vector2) -> void:
	var page_def: Array = PAGES[_page]
	var sky := Color(str(page_def[3]))
	var deep := Color(str(page_def[4]))
	var page := Rect2(Vector2(LEFT_PAGE.position) + o, Vector2(LEFT_PAGE.size))
	draw_rect(page, sky)
	# Franja más profunda abajo, separada con tramado de 1 px.
	var deep_y: float = page.position.y + 200.0
	draw_rect(Rect2(page.position.x, deep_y, page.size.x, page.end.y - deep_y), deep)
	for x: int in range(0, int(page.size.x), 2):
		draw_rect(Rect2(page.position.x + x + 0.0, deep_y - 1.0, 1, 1), deep)
	# Polvo de estrellas que titila.
	var step: float = floor(_t * 6.0)
	for d: Vector3 in _dust:
		var on: bool = fmod(d.z * 13.0 + step * 0.37, 1.0) > 0.25
		if on and d.y > 20.0:
			draw_rect(Rect2(page.position + Vector2(d.x, d.y), Vector2(1, 1)), Color(C_CYAN, 0.75))
	_draw_tabs(o)
	if _page_locked():
		# Elemento dormido: un sello grande en el centro.
		_draw_icon(GrimoireIcons.LOCK_ICON, page.get_center() - Vector2(16, 24), 4, C_LOCKED)
		return
	# Trazos de la constelación: punteados; dorados entre estrellas ya despiertas.
	var prog: Progression = GameState.progression
	var nodes: Array[int] = _page_nodes()
	for k: int in nodes.size():
		if nodes.size() < 2 or (nodes.size() == 2 and k == 1):
			break
		var na: UpgradeNode = GameState.UPGRADES[nodes[k]]
		var nb: UpgradeNode = GameState.UPGRADES[nodes[(k + 1) % nodes.size()]]
		var a := Vector2(na.star_pos + LEFT_PAGE.position) + o
		var b := Vector2(nb.star_pos + LEFT_PAGE.position) + o
		var lit: bool = prog.get_level(na.id) > 0 and prog.get_level(nb.id) > 0
		var n: int = int(a.distance_to(b) / 3.0)
		for j: int in n:
			if j % 2 == 0:
				var p: Vector2 = a.lerp(b, float(j) / float(n)).round()
				draw_rect(Rect2(p, Vector2(1, 1)), C_GOLD if lit else C_LOCKED)
	for i: int in nodes:
		_draw_star(i, Vector2(GameState.UPGRADES[i].star_pos + LEFT_PAGE.position) + o)


## Pestañas de los elementos, arriba de la página: la abierta, unida a la página.
func _draw_tabs(o: Vector2) -> void:
	for i: int in PAGES.size():
		var r := Rect2(_tab_rect(i).position + o, _tab_rect(i).size)
		var col := Color(str(PAGES[i][2]))
		var open_tab: bool = i == _page
		var empty: bool = _page_sealed(i)
		draw_rect(r.grow(1), C_SHADOW)
		draw_rect(r, Color(str(PAGES[i][3])) if open_tab else C_COVER_DARK)
		if open_tab:
			draw_rect(Rect2(r.position + Vector2(0, r.size.y - 2), Vector2(r.size.x, 2)), col)
		var icon: PackedStringArray = (
			GrimoireIcons.LOCK_ICON if empty else GrimoireIcons.PAGE_ICONS[i]
		)
		var ic: Color = col if not empty else C_LOCKED
		if not open_tab and not empty:
			ic = col.darkened(0.35)
		_draw_icon(icon, r.position + Vector2(r.size.x * 0.5 - 4, 3), 1, ic)


func _has_nodes(page: int) -> bool:
	for n: UpgradeNode in GameState.UPGRADES:
		if n.element == PAGES[page][0]:
			return true
	return false


## Medallón de una mejora: marco del color de su estado, icono del color de la constelación y
## pips de nivel debajo.
func _draw_star(i: int, c: Vector2) -> void:
	var node: UpgradeNode = GameState.UPGRADES[i]
	var prog: Progression = GameState.progression
	var level: int = prog.get_level(node.id)
	var max_level: int = node.get_max_level()
	var block: StringName = prog.purchase_block(node)
	var accent := Color(str(PAGES[_page][2]))
	var frame: Color = C_DIM
	var icon_col: Color = accent.darkened(0.35)
	var plate: Color = C_SKY_DEEP
	if block == &"max":
		frame = C_CYAN
		icon_col = accent
	elif block == &"":
		frame = C_GOLD_LIGHT if fmod(_t, 0.8) < 0.5 else C_GOLD
		icon_col = accent.lightened(0.15)
		plate = C_COVER
	elif block == &"locked":
		frame = C_LOCKED
		icon_col = C_LOCKED
	elif level > 0:
		frame = Color("#c79bff")
	var flash: float = _flash_t[i]
	var half: int = MEDAL / 2
	var box := Rect2(c - Vector2(half, half), Vector2(MEDAL, MEDAL))
	if flash > 0.0:
		frame = frame.lerp(Color.WHITE, flash)
		box = box.grow(roundi(flash * 3.0))
	draw_rect(box.grow(1), C_SHADOW)
	draw_rect(box, frame)
	draw_rect(box.grow(-1), plate)
	if i == _hover:
		draw_rect(box.grow(-1), Color(frame, 0.25))
	_draw_icon(GrimoireIcons.icon_for(node), c - Vector2(8, 8), 2, icon_col)
	if block == &"locked":
		# Le falta algo: candado pequeño en la esquina (el icono sigue diciendo qué es).
		var lock_at: Vector2 = box.position + Vector2(box.size.x - 5, box.size.y - 5)
		draw_rect(Rect2(lock_at - Vector2(1, 1), Vector2(9, 8)), C_SHADOW)
		_draw_icon(GrimoireIcons.LOCK_ICON, lock_at, 1, C_DIM)
	# Se puede comprar: una gota de maná (o Lágrima) pequeña en la esquina.
	if block == &"":
		var drop: PackedStringArray = (
			GrimoireIcons.TEAR_ICON if node.pays_with_tears() else GrimoireIcons.MANA_ICON
		)
		var corner: Vector2 = box.position + Vector2(box.size.x - 5, -3)
		draw_rect(Rect2(corner - Vector2(1, 1), Vector2(9, 9)), C_SHADOW)
		_draw_icon(drop, corner, 1, C_TEAR if node.pays_with_tears() else C_PINK)
	# Pips de nivel bajo el medallón (2x2 con 1 px de hueco).
	if max_level > 1:
		var pw: int = max_level * 3 - 1
		var px0: float = c.x - floorf(pw * 0.5)
		for k: int in max_level:
			var pip := Rect2(px0 + k * 3, c.y + half + 2, 2, 2)
			var pip_on: Color = C_GOLD_LIGHT if node.is_apotheosis_purchase(k) else C_PINK
			if node.is_nuke_purchase(k):
				pip_on = C_RED
			draw_rect(pip, pip_on if k < level else C_LOCKED)
	if node.id == GameState.GRAND_CONVERGENCE and level == 0:
		# El hito final: cinco rayos de los colores de los elementos que giran y laten.
		for k: int in 5:
			var a: float = floor(_t * 6.0) * TAU / 48.0 + TAU * float(k) / 5.0
			var ray: float = half + 10.0 + fmod(_t * 2.0, 1.0) * 4.0
			for j: int in range(half + 4, roundi(ray), 2):
				var p := (c + Vector2(cos(a), sin(a)) * float(j)).round()
				draw_rect(Rect2(p, Vector2(1, 1)), Color(str(PAGES[k + 1][2])))
	# Anillo giratorio del medallón elegido (8 puntos que avanzan a 8 fps).
	if i == _selected:
		var rr: float = half + 6.0
		var rot: float = floor(_t * 8.0) * TAU / 32.0
		for k: int in 8:
			var a: float = rot + TAU * float(k) / 8.0
			var dot := Rect2((c + Vector2(cos(a), sin(a)) * rr).round(), Vector2(2, 2))
			# El anillo pasa por detrás de los nombres: un punto encima de una letra la cambia.
			if not _over_label(dot):
				draw_rect(dot, C_GOLD_LIGHT)
	# Destello expansivo al inscribir.
	if flash > 0.0:
		var rr2: float = (1.0 - flash) * 28.0 + half
		for k: int in 16:
			var a: float = TAU * float(k) / 16.0
			draw_rect(
				Rect2((c + Vector2(cos(a), sin(a)) * rr2).round(), Vector2(1, 1)),
				Color(C_GOLD_LIGHT, flash)
			)


## ¿Pisa este rectángulo (coordenadas de dibujo) el nombre de alguna estrella de la página?
func _over_label(r: Rect2) -> bool:
	var o: Vector2 = _ofs()
	for l: Label in _star_labels:
		var box := Rect2(l.position + o, l.size)
		if not l.visible or l.text == "" or not box.intersects(r):
			continue
		# Sólo el ancho del texto (centrado en su caja), no la caja entera.
		var font: Font = l.get_theme_font(&"font")
		var fs: int = l.get_theme_font_size(&"font_size")
		var pad: float = (
			(font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - box.size.x) * 0.5
		)
		box = box.grow_individual(pad, 0, pad, 0)
		if box.intersects(r):
			return true
	return false


func _draw_right_page(o: Vector2) -> void:
	var page := Rect2(Vector2(RIGHT_PAGE.position) + o, Vector2(RIGHT_PAGE.size))
	draw_rect(page, C_PAGE)
	draw_rect(Rect2(page.position, Vector2(4, page.size.y)), C_PAGE_SHADE)
	draw_rect(
		Rect2(page.position + Vector2(0, page.size.y - 3), Vector2(page.size.x, 3)), C_PAGE_EDGE
	)
	if _page_locked():
		var lock_at: Vector2 = page.position + Vector2(10, 8)
		draw_rect(Rect2(lock_at - Vector2(2, 2), Vector2(32, 32)), C_PAGE_EDGE)
		draw_rect(Rect2(lock_at, Vector2(28, 28)), C_COVER_DARK)
		_draw_icon(
			GrimoireIcons.PAGE_ICONS[_page], lock_at + Vector2(2, 2), 3, Color(str(PAGES[_page][2]))
		)
		return
	var node: UpgradeNode = GameState.UPGRADES[_selected]
	var prog: Progression = GameState.progression
	var level: int = prog.get_level(node.id)
	var max_level: int = node.get_max_level()
	# Icono de la rama en un medallón.
	var icon_at: Vector2 = page.position + Vector2(10, 8)
	draw_rect(Rect2(icon_at - Vector2(2, 2), Vector2(32, 32)), C_GOLD)
	draw_rect(Rect2(icon_at, Vector2(28, 28)), C_SKY)
	_draw_icon(GrimoireIcons.icon_for(node), icon_at + Vector2(2, 2), 3, C_GOLD_LIGHT)
	# Pips de nivel.
	for k: int in max_level:
		var p: Vector2 = page.position + Vector2(46 + k * 9, 44)
		draw_rect(Rect2(p, Vector2(7, 5)), C_INK_SOFT)
		draw_rect(Rect2(p + Vector2(1, 1), Vector2(5, 3)), C_PINK if k < level else C_PAGE)
	# Separador ornamental.
	for x: int in range(12, 224, 4):
		draw_rect(Rect2(page.position + Vector2(x, 56), Vector2(2, 1)), C_PAGE_EDGE)
	# Coste con la gota de maná.
	if level < max_level:
		var cost_at: Vector2 = page.position + Vector2(14, 178)
		if node.pays_with_tears():
			_draw_icon(GrimoireIcons.TEAR_ICON, cost_at, 2, C_TEAR)
		else:
			_draw_icon(GrimoireIcons.MANA_ICON, cost_at, 2, C_PINK)
	# Botón.
	var b := Rect2(_button_rect().position + o, _button_rect().size)
	var block: StringName = prog.purchase_block(node)
	var can_buy: bool = block == &"" and _at_sanctum
	var face: Color = C_GOLD_LIGHT if can_buy else C_PAGE_SHADE
	if can_buy and fmod(_t, 1.0) < 0.5:
		face = C_GOLD_LIGHT.lightened(0.15)
	draw_rect(b.grow(1), C_INK if can_buy else C_PAGE_EDGE)
	draw_rect(b, face)
	draw_rect(
		Rect2(b.position + Vector2(0, b.size.y - 2), Vector2(b.size.x, 2)),
		C_GOLD if can_buy else C_PAGE_EDGE
	)


func _draw_icon(rows: PackedStringArray, at: Vector2, px: int, col: Color) -> void:
	var hi: Color = col.lightened(0.5)
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			var ch: String = row[x]
			if ch == ".":
				continue
			draw_rect(
				Rect2(at + Vector2(x * px, y * px), Vector2(px, px)), hi if ch == "+" else col
			)


func _burst(at: Vector2, n: int, colors: Array[Color]) -> void:
	for k: int in n:
		var a: float = randf() * TAU
		_parts_pos.append(at)
		_parts_vel.append(Vector2(cos(a), sin(a)) * randf_range(40.0, 120.0) + Vector2(0, -40))
		_parts_life.append(randf_range(0.4, 0.9))
		_parts_col.append(colors[k % colors.size()])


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
		_parts_vel[i] += Vector2(0, 160.0) * delta
		_parts_pos[i] += _parts_vel[i] * delta
		i += 1


static func _roman(n: int) -> String:
	var numerals: PackedStringArray = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
	return numerals[clampi(n, 0, numerals.size() - 1)]


func _label(
	text: String, font_size: int, color: Color, r: Rect2, align: int, bold: bool = false
) -> Label:
	var l := Label.new()
	l.text = tr(text)
	l.horizontal_alignment = align as HorizontalAlignment
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head: bool = font_size >= UiFonts.HEAD
	l.add_theme_font_override(
		&"font", (UiFonts.TITLE if head else UiFonts.BOLD) if bold else UiFonts.BODY
	)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.position = r.position
	l.size = r.size
	_content.add_child(l)
	return l


## Por qué espera el último tramo de una Potencia (Ascensión, Apoteosis o bombas), con el cristal
## a cierta fracción (lo usa también la ficha, `GrimoireTooltip`).
static func apex_text(node: UpgradeNode, level: int) -> String:
	var pct: int = roundi(node.needed_ratio(level) * 100.0)
	if node.is_nuke_purchase(level):
		return (
			node.tr("%s: CON EL CRISTAL AL %d %%")
			% [node.tr(NUKE_NAMES[level + 2 - ElementDef.NUKE_LEVEL]), pct]
		)
	if node.is_apotheosis_purchase(level):
		return node.tr("APOTEOSIS: CON EL CRISTAL AL %d %%") % pct
	return node.tr("ASCENSIÓN: CON EL CRISTAL AL %d %%") % pct
