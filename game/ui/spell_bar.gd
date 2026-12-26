class_name SpellBar
extends Control
## Barra de hechizos, abajo en el centro: un hueco por mano (su elemento y su botón del ratón),
## la gema del báculo y un hueco por Arte aprendida. Es el único sitio donde se mira qué hay
## listo, y todos los huecos hablan igual:
## - listo: icono y marco encendidos con su color;
## - recargando: icono apagado bajo una cortina que baja, con los segundos que faltan;
## - vuelve a estar listo: destello blanco y un marco que se abre;
## - pulsado antes de tiempo (`Events.cast_denied`): el hueco se sacude en rojo;
## - sin Reserva para pagarlo: icono azulado con una gota roja.
## Las manos tienen además su arco en la mira (`Crosshair`). Todo a píxel entero.

const C_FRAME := Color("#2a43a7")
const C_BACK := Color("#14183a")
const C_TEXT := Color("#f2f6ff")
const C_DIM := Color("#6a78b8")
const C_GOLD := Color("#ffd27a")
const C_DENY := Color("#ff5a6a")
## El botón del ratón de cada mano.
const C_CLICK := Color("#ff8a2a")
const SLOT: float = 22.0
const GAP: float = 5.0
## Separación entre las manos, la gema y las Artes.
const GROUP_GAP: float = 13.0
const TOP_Y: float = 322.0
## Sitio de la tecla de cambio entre la mano derecha y lo siguiente.
const KEY_W: float = 8.0
const ICON_PX: float = 2.0
## Los números sólo salen en recargas que da tiempo a leer (s).
const COUNT_FROM_SEC: float = 1.0
## Dibujo de cada elemento: el de su constelación (`GrimoireIcons.PAGE_ICONS`).
const ELEMENT_PAGE: Dictionary[StringName, int] = {
	&"spark": 1, &"frost": 2, &"bolt": 3, &"wind": 4, &"earth": 5
}
## El Libro de Hechizos, en su esquina mientras el ratón está suelto (ver `book_rect`).
const BOOK_RECT := Rect2(10.0, TOP_Y, SLOT, SLOT)
const BOOK_ICON: PackedStringArray = [
	"........", "###..###", "#++##++#", "#++##++#", "#++##++#", "#++##++#", "########", "...##..."
]
const C_BOOK := Color("#b98aff")
## DOOM (`Doom`): una calavera, y nada de recarga.
const DOOM_ICON: PackedStringArray = [
	".######.", "########", "#..##..#", "#+.##+.#", "###..###", ".######.", ".#.##.#.", ".#.##.#."
]
const C_DOOM := Color("#ff2a22")
const DROP: PackedStringArray = ["..#..", ".###.", "#####", "#####", ".###."]
## Ratón de 9x11: '#' cuerpo, 'L' y 'R' sus botones.
const MOUSE: PackedStringArray = [
	"..LL.RR..",
	".LLL.RRR.",
	"LLLL.RRRR",
	"LLLL.RRRR",
	"LLLL.RRRR",
	".........",
	"#########",
	"#########",
	"#########",
	".#######.",
	"..#####.."
]
const HANDS: int = 2
const CYCLE_ACTIONS: Array[StringName] = [&"cycle_element_left", &"cycle_element_right"]

var caster: SpellCaster
var book: SpellBook
## Dónde está ahora cada hueco, por su acción (`cycle_element_left/right`, `cycle_staff` y la de
## cada Arte). Los que no se ven no están. Con el ratón suelto se tocan: ver `slot_rect`.
var rects: Dictionary[StringName, Rect2] = {}
## Hay más de un elemento: se enseñan las teclas que los cambian.
var _cycles: bool = false

## Destello de "listo" y sacudida de "todavía no" de cada hueco (las dos manos y las Artes).
var _flash: PackedFloat32Array = PackedFloat32Array()
var _deny: PackedFloat32Array = PackedFloat32Array()
var _was: PackedFloat32Array = PackedFloat32Array()
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var n: int = HANDS + SpellArts.DEFS.size()
	_flash.resize(n)
	_deny.resize(n)
	_was.resize(n)
	Events.cast_denied.connect(_on_denied)


func _on_denied(action: StringName) -> void:
	var side: int = SpellCaster.ACTIONS.find(action)
	if side >= 0:
		_deny[side] = 1.0
		return
	for i: int in SpellArts.DEFS.size():
		if SpellArts.DEFS[i].action == action:
			_deny[HANDS + i] = 1.0


func _process(delta: float) -> void:
	if caster == null:
		return
	var dt: float = HitStop.real(delta)
	_t += dt
	for i: int in _flash.size():
		var left: float = _left(i)
		if _was[i] > 0.0 and left <= 0.0:
			_flash[i] = 1.0
		_was[i] = left
		_flash[i] = maxf(0.0, _flash[i] - dt * 2.5)
		_deny[i] = maxf(0.0, _deny[i] - dt * 4.0)
	queue_redraw()


## Segundos de recarga que le quedan al hueco `i` (0 y 1, las manos; luego, las Artes).
func _left(i: int) -> float:
	return caster.cooldown_left(i) if i < HANDS else caster.arts.cooldown_left(i - HANDS)


## Letra de la tecla de una acción (la primera que tenga, en el teclado del jugador).
static func key_of(action: StringName) -> String:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var code: Key = (ev as InputEventKey).physical_keycode
			if DisplayServer.get_name() != "headless":
				code = DisplayServer.keyboard_get_keycode_from_physical(code)
			return OS.get_keycode_string(code)
	return "?"


## Coloca los huecos que tocan ahora (`rects`), centrados.
func layout() -> void:
	rects.clear()
	_cycles = false
	for el: ElementDef in SpellCaster.ELEMENTS:
		# Con un solo elemento no hay nada que cambiar: sin las teclas de cambio.
		if el != SpellCaster.ELEMENT and caster.is_unlocked(el):
			_cycles = true
	var slot := Vector2(SLOT, SLOT)
	var x: float = 0.0
	for side: int in HANDS:
		rects[CYCLE_ACTIONS[side]] = Rect2(Vector2(x, TOP_Y), slot)
		x += SLOT + GAP
	var next: float = GROUP_GAP - GAP + (KEY_W if _cycles else 0.0)
	if caster.staff.element(SpellCaster.ELEMENTS):
		rects[&"cycle_staff"] = Rect2(Vector2(x + next, TOP_Y), slot)
		x += next + SLOT + GAP
		next = GROUP_GAP - GAP
	for d: ArtDef in SpellArts.DEFS:
		if caster.arts.is_known(d):
			rects[d.action] = Rect2(Vector2(x + next, TOP_Y), slot)
			x += next + SLOT + GAP
			next = 0.0
	if Doom.is_known():
		rects[Doom.ACTION] = Rect2(Vector2(x + GROUP_GAP - GAP, TOP_Y), slot)
		x += GROUP_GAP - GAP + SLOT + GAP
	var shift := Vector2(floorf((size.x - (x - GAP)) * 0.5), 0.0)
	for action: StringName in rects:
		rects[action].position += shift


## Hueco de `action` (vacío: no se ve).
func slot_rect(action: StringName) -> Rect2:
	return rects.get(action, Rect2())


## Sitio del icono del libro (vacío: no se ve). Sale con el resto de botones, al pulsar Alt.
static func book_rect() -> Rect2:
	return BOOK_RECT if FreeMouse.active else Rect2()


func _draw() -> void:
	if caster == null:
		return
	layout()
	if book_rect().has_area():
		_draw_book()
	for side: int in HANDS:
		var at: Vector2 = rects[CYCLE_ACTIONS[side]].position
		_draw_hand(side, at)
		if _cycles:
			var key_x: float = -9.0 if side == 0 else SLOT + 9.0
			_text(key_of(CYCLE_ACTIONS[side]), at + Vector2(key_x, 15.0), C_DIM.lightened(0.3))
	if rects.has(&"cycle_staff"):
		_draw_gem(caster.staff.element(SpellCaster.ELEMENTS), rects[&"cycle_staff"].position)
	for i: int in SpellArts.DEFS.size():
		var action: StringName = SpellArts.DEFS[i].action
		if rects.has(action):
			_draw_art(i, rects[action].position)
	if rects.has(Doom.ACTION):
		_draw_doom(rects[Doom.ACTION].position)


## El libro y su tecla. Con algo recién descubierto dentro, late en dorado hasta que se lee.
func _draw_book() -> void:
	var news: float = 0.0
	if book and not book.fresh.is_empty():
		news = 0.5 + 0.5 * sin(_t * 5.0)
	var col: Color = C_BOOK.lerp(C_GOLD, news)
	draw_rect(BOOK_RECT.grow(1.0 + roundf(news)), C_BACK.lerp(C_GOLD, news))
	draw_rect(BOOK_RECT, col)
	draw_rect(BOOK_RECT.grow(-1.0), C_BACK.lerp(col, 0.22))
	_draw_icon(BOOK_ICON, BOOK_RECT.position + Vector2(3.0, 3.0), ICON_PX, col, C_TEXT)
	_draw_key(key_of(&"open_spellbook"), BOOK_RECT.position, true)


func _draw_hand(side: int, at: Vector2) -> void:
	var el: ElementDef = caster.element_of(side)
	var usable: bool = GameState.reserve.can_afford(caster.single_cost(side))
	at.x += _jolt(side)
	var ready_now: bool = _draw_slot(
		side, at, el.color, _element_icon(el), 1.0 - caster.charge_ratio(side), usable, false
	)
	_draw_mouse(at + Vector2(SLOT * 0.5 - 4.0, SLOT - 3.0), side == 0, ready_now)


func _draw_art(i: int, at: Vector2) -> void:
	var d: ArtDef = SpellArts.DEFS[i]
	var on: bool = caster.arts.active() != null and caster.arts.active().def == d
	var usable: bool = GameState.reserve.can_afford(caster.arts.cost_of(d))
	var icon: PackedStringArray = GrimoireIcons.ICONS.get(
		d.unlock_upgrade, GrimoireIcons.POWER_ICON
	)
	at.x += _jolt(HANDS + i)
	var ready_now: bool = _draw_slot(
		HANDS + i, at, d.color, icon, caster.arts.cooldown_ratio(i), usable, on
	)
	_draw_key(key_of(d.action), at, ready_now)


## DOOM: late en rojo y se llena mientras se mantiene su tecla.
func _draw_doom(at: Vector2) -> void:
	var doom: Doom = get_tree().get_first_node_in_group(&"doom") as Doom
	var k: float = doom.hold_ratio() if doom else 0.0
	if k > 0.0:
		at += Vector2(roundf(sin(_t * 55.0) * 2.0 * k), roundf(cos(_t * 47.0) * 2.0 * k))
	var beat: float = 0.5 + 0.5 * sin(_t * 3.2)
	var box := Rect2(at, Vector2(SLOT, SLOT))
	draw_rect(box.grow(2.0), Color(C_DOOM, 0.15 + 0.25 * beat))
	draw_rect(box.grow(1.0), Color.BLACK)
	draw_rect(box, C_DOOM.darkened(0.45 * (1.0 - beat)))
	draw_rect(box.grow(-1.0), Color("#160308"))
	var h: float = roundf((SLOT - 2.0) * k)
	draw_rect(
		Rect2(at + Vector2(1.0, SLOT - 1.0 - h), Vector2(SLOT - 2.0, h)), C_DOOM.darkened(0.3)
	)
	_draw_icon(DOOM_ICON, at + Vector2(3.0, 3.0), ICON_PX, Color("#e8cfa6"), C_DOOM)
	_draw_key(key_of(Doom.ACTION), at, true)


## La gema no recarga: enseña su elemento y late si con las manos forma una triple.
func _draw_gem(el: ElementDef, at: Vector2) -> void:
	var recipe: SpellRecipe = caster.recipe_for_hands()
	var pulse: float = 0.0
	if recipe and recipe.is_triple():
		pulse = 0.5 + 0.5 * sin(_t * 9.0)
	var c: Vector2 = at + Vector2.ONE * SLOT * 0.5
	for ring: int in 3:
		var r: int = 11 - ring
		var col: Color = [C_BACK, C_GOLD.lerp(Color.WHITE, pulse), C_BACK.lerp(el.color, 0.2)][ring]
		for y: int in range(-r, r + 1):
			var half: float = float(r - absi(y))
			draw_rect(Rect2(c.x - half, c.y + y, half * 2.0, 1.0), col)
	_draw_icon(_element_icon(el), c - Vector2(4.0, 4.0), 1.0, el.color, el.color.lightened(0.5))
	_draw_key(key_of(&"cycle_staff"), at, true)


## Un hueco con su recarga `k` (1 = recién lanzado). Devuelve si está listo para lanzar.
func _draw_slot(
	i: int, at: Vector2, color: Color, icon: PackedStringArray, k: float, usable: bool, on: bool
) -> bool:
	var ready_now: bool = k <= 0.0 and usable
	var lit: bool = ready_now or on
	var frame: Color = color if lit else C_FRAME
	frame = frame.lerp(Color.WHITE, _flash[i]).lerp(C_DENY, minf(_deny[i] * 2.0, 1.0))
	var box := Rect2(at, Vector2(SLOT, SLOT))
	draw_rect(box.grow(1.0), C_BACK)
	draw_rect(box, frame)
	draw_rect(box.grow(-1.0), C_BACK.lerp(color, 0.22 if lit else 0.06))
	var main_c: Color = color
	var hot_c: Color = color.lightened(0.55)
	if not lit:
		var off: Color = C_BACK if usable else C_FRAME
		main_c = main_c.lerp(off, 0.6)
		hot_c = hot_c.lerp(off, 0.6)
	_draw_icon(icon, at + Vector2(3.0, 3.0), ICON_PX, main_c, hot_c)
	if k > 0.0:
		# La cortina: lo que falta tapa el icono y su borde, encendido, baja hasta destaparlo.
		var inner: float = SLOT - 2.0
		var h: float = ceilf(inner * k)
		var top: float = at.y + 1.0 + inner - h
		draw_rect(Rect2(at.x + 1.0, top, inner, h), Color(C_BACK, 0.72))
		draw_rect(Rect2(at.x + 1.0, top, inner, 1.0), color)
		var left: float = _left(i)
		if left > COUNT_FROM_SEC:
			_text(str(ceili(left)), at + Vector2(SLOT * 0.5, 15.0), C_TEXT)
	elif not usable and not on:
		_draw_drop(at + Vector2(SLOT - 6.0, -1.0))
	if _flash[i] > 0.0:
		var grow: float = 1.0 + roundf((1.0 - _flash[i]) * 4.0)
		draw_rect(box.grow(-1.0), Color(1.0, 1.0, 1.0, _flash[i] * _flash[i] * 0.8))
		draw_rect(box.grow(grow), Color(color.lightened(0.4), _flash[i]), false, 1.0)
	return ready_now


func _jolt(i: int) -> float:
	return roundf(sin(_t * 55.0) * 2.0 * _deny[i])


static func _element_icon(el: ElementDef) -> PackedStringArray:
	if ELEMENT_PAGE.has(el.id):
		return GrimoireIcons.PAGE_ICONS[ELEMENT_PAGE[el.id]]
	return GrimoireIcons.ICONS[el.unlock_upgrade]


func _draw_icon(
	icon: PackedStringArray, at: Vector2, px: float, main_c: Color, hot_c: Color
) -> void:
	for y: int in icon.size():
		var row: String = icon[y]
		for x: int in row.length():
			var ch: String = row[x]
			if ch != ".":
				draw_rect(
					Rect2(at + Vector2(x, y) * px, Vector2.ONE * px), hot_c if ch == "+" else main_c
				)


## Gota roja: no llega la Reserva.
func _draw_drop(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2.ONE, Vector2(7.0, 7.0)), C_BACK)
	_draw_icon(DROP, at, 1.0, C_DENY, C_DENY)


## Ratón pequeño con su botón encendido, colgando del borde de abajo del hueco.
func _draw_mouse(at: Vector2, left: bool, lit: bool) -> void:
	draw_rect(Rect2(at + Vector2(0, -1), Vector2(9, 13)), C_BACK)
	draw_rect(Rect2(at + Vector2(-1, 1), Vector2(11, 9)), C_BACK)
	var body: Color = C_TEXT if lit else C_DIM
	var mine: Color = C_CLICK if lit else C_FRAME
	for y: int in MOUSE.size():
		var row: String = MOUSE[y]
		for x: int in row.length():
			var ch: String = row[x]
			if ch == ".":
				continue
			var col: Color = body
			if ch != "#":
				col = mine if (ch == "L") == left else body
			draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), col)


## La tecla, colgando del borde de abajo.
func _draw_key(key: String, at: Vector2, lit: bool) -> void:
	var tag := Rect2(at + Vector2(SLOT * 0.5 - 6.0, SLOT - 3.0), Vector2(12.0, 11.0))
	draw_rect(tag.grow(1.0), C_BACK)
	draw_rect(tag, C_TEXT if lit else C_DIM)
	_text(key, tag.position + Vector2(6.0, 9.0), C_BACK, false)


func _text(text: String, at: Vector2, color: Color, shadow: bool = true) -> void:
	var w: float = (
		UiFonts.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
	)
	var p := Vector2(roundf(at.x - w * 0.5), at.y)
	if shadow:
		draw_string_outline(
			UiFonts.BOLD,
			p,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			UiFonts.SMALL,
			UiFonts.OUTLINE,
			C_BACK
		)
	draw_string(UiFonts.BOLD, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, color)
