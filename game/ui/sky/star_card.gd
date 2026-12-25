class_name StarCard
extends Control
## Ficha de la estrella señalada: qué es, qué hace, qué cambia al inscribirla (antes y después,
## con números de verdad), qué le falta y cuánto cuesta. Siempre en el mismo sitio, a la derecha
## del cielo, para no perseguirla con los ojos. Los textos se rehacen sólo al cambiar.

const W: float = 194.0
const PAD: float = 10.0
const IW: float = W - PAD * 2.0
const MAX_H: float = 268.0
const C_BACK := Color("#0b0f2a")
const C_TEXT := Color("#f2f6ff")
const C_SOFT := Color("#aab4e6")
const C_FAINT := Color("#6a75b0")
const C_GOLD := Color("#ffd27a")
const C_GOLD_DARK := Color("#d8a23a")
const C_INK := Color("#2a1d4a")
const C_CYAN := Color("#c9f6ff")
const C_PINK := Color("#ff7ad9")
const C_TEAR := Color("#b98aff")
const C_RED := Color("#ff8a80")
const C_GREEN := Color("#9ff0b0")
# i18n
const SEALED_TEXT: String = "Late muy dentro del Cristal Madre: excava hasta el Corazón Cristalino."
const CHECK: PackedStringArray = [
	"........", ".......#", "......##", "#....##.", "##..##..", ".####...", "..##....", "........"
]
## Los tres últimos niveles de cada Potencia (13, 14 y 15).
# i18n
const NUKE_NAMES: PackedStringArray = ["CATACLISMO", "EXTINCIÓN", "FIN DEL MUNDO"]
# i18n
const NUKE_TEXTS: PackedStringArray = [
	"Con las dos manos ya no es un hechizo: es una bomba, con su cúpula, su anillo y su pilar de luz.",
	"Una bomba todavía más grande. El valle entero se entera.",
	"El último nivel. No hay nada más fuerte.",
]


## Una fila de "antes -> después".
class Row:
	extends RefCounted
	var label: String
	var before: String
	var after: String

	func _init(l: String, b: String, a: String) -> void:
		label = l
		before = b
		after = a


## Un requisito y si ya se cumple.
class Need:
	extends RefCounted
	var text: String
	var met: bool

	func _init(t: String, m: bool) -> void:
		text = t
		met = m


var _star: StarChart.Star
var _page: int = 0
var _state: int = StarChart.State.ASLEEP
var _sealed: bool = false
var _can_inscribe: bool = true
var _title: String = ""
var _kicker: String = ""
var _desc: String = ""
var _bonus: String = ""
var _rows: Array[Row] = []
var _needs: Array[Need] = []
var _cost: int = 0
var _tears: bool = false
var _button: String = ""
var _pay: float = 0.0
var _h: float = 100.0
var _t: float = 0.0
var _in: float = 1.0
var _deny: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(W, MAX_H)


func shown_node() -> UpgradeNode:
	return _star.node if _star else null


## Enseña `star`. `fresh`: es otra estrella (la ficha entra de nuevo).
func show_star(star: StarChart.Star, page: int, can_inscribe: bool, fresh: bool) -> void:
	_star = star
	_page = page
	_can_inscribe = can_inscribe
	var prog: Progression = GameState.progression
	_sealed = StarChart.is_sealed(page, prog)
	_state = StarChart.state_of(star, prog)
	if fresh:
		_in = 0.0
	_rows.clear()
	_needs.clear()
	_bonus = ""
	_cost = 0
	_button = ""
	if _sealed or star.node == null:
		_fill_root()
	else:
		_fill(star.node, prog)
	_h = _layout(false)
	queue_redraw()


## El coste tiembla en rojo: no se puede inscribir.
func deny() -> void:
	_deny = 1.0


func tick(delta: float) -> void:
	_t += delta
	_in = minf(1.0, _in + delta * 6.0)
	_deny = maxf(0.0, _deny - delta * 2.8)
	queue_redraw()


## El botón, en coordenadas del padre.
func button_rect() -> Rect2:
	return Rect2(position + Vector2(PAD, _h - 30.0), Vector2(IW, 20))


func _fill_root() -> void:
	_kicker = tr(str(StarChart.PAGES[_page][1]))
	_title = tr(str(StarChart.PAGES[_page][4]))
	_desc = tr(str(StarChart.PAGES[_page][5])) + "."
	if _sealed:
		_kicker = tr("CONSTELACIÓN DORMIDA")
		_desc = tr(SEALED_TEXT)


func _fill(node: UpgradeNode, prog: Progression) -> void:
	var level: int = prog.get_level(node.id)
	var max_level: int = node.get_max_level()
	# Lo que da esta estrella: en el tronco, su nivel; en un medallón, el siguiente (o el último).
	var from: int = _star.level if _star.is_trunk() else mini(level, max_level - 1)
	_title = tr(node.display_name).to_upper()
	if _star.is_trunk():
		_title = tr(node.level_names[from + 1]).to_upper()
		_kicker = tr("POTENCIA  ·  NIVEL %d") % (from + 2)
	elif max_level > 1:
		_kicker = tr("NIVEL %d DE %d") % [level, max_level]
	else:
		_kicker = tr("MEJORA ÚNICA")
	_desc = tr(node.description)
	if node.apex_destroyed_ratio > 0.0:
		_desc = first_sentence(_desc)
		_bonus = _milestone(node, from)
	_fill_rows(node, from)
	_fill_needs(node, from, level, prog)
	_tears = node.pays_with_tears()
	_cost = node.cost_for_level(from)
	var funds: int = prog.tears if _tears else prog.mana
	_pay = clampf(float(funds) / float(maxi(_cost, 1)), 0.0, 1.0)
	match _state:
		StarChart.State.LIT:
			_button = tr("INSCRITA") if max_level == 1 or _star.is_trunk() else tr("COMPLETA")
		StarChart.State.READY:
			_button = tr("INSCRIBIR") if _can_inscribe else tr("VE AL ATRIL DEL SANTUARIO")
		StarChart.State.ASLEEP:
			_button = tr("AÚN DUERME")
		_:
			if prog.purchase_block(node) == &"apex":
				_button = tr("AÚN DUERME")
			elif _tears:
				var left: int = _cost - funds
				_button = (
					tr("TE FALTA 1 LÁGRIMA") if left == 1 else tr("TE FALTAN %d LÁGRIMAS") % left
				)
			else:
				_button = tr("TE FALTAN %s DE MANÁ") % Hud.format_int(_cost - funds)


## Qué estrena este nivel de un hechizo (los hitos que antes sólo contaba la descripción).
func _milestone(node: UpgradeNode, from: int) -> String:
	var to: int = from + 2
	if node.is_nuke_purchase(from):
		return (
			tr(NUKE_NAMES[to - ElementDef.NUKE_LEVEL])
			+ ". "
			+ tr(NUKE_TEXTS[to - ElementDef.NUKE_LEVEL])
		)
	if node.is_apotheosis_purchase(from):
		return tr("APOTEOSIS. Luz blanca de sol: el triple de daño y un estallido enorme.")
	if to == ElementDef.APEX_LEVEL:
		return tr("ASCENSIÓN. El hechizo se tiñe de oro y estalla mucho más grande.")
	if to == ElementDef.ASCENDED_LEVEL:
		return tr("Desde aquí se abren círculos de runas al lanzarlo.")
	return ""


func _fill_rows(node: UpgradeNode, from: int) -> void:
	var el: ElementDef = _element_of(node)
	if el == null:
		_rows.append(Row.new("", tr(node.describe_level(from)), tr(node.describe_level(from + 1))))
		return
	el.ensure_levels()
	var a: SpellTier = el.tiers[mini(from, el.tiers.size() - 1)]
	var b: SpellTier = el.tiers[mini(from + 1, el.tiers.size() - 1)]
	_rows.append(Row.new(tr("DAÑO"), Hud.format_int(a.damage), Hud.format_int(b.damage)))
	if absf(a.cooldown_sec - b.cooldown_sec) > 0.005:
		_rows.append(Row.new(tr("RECARGA"), "%.2f s" % a.cooldown_sec, "%.2f s" % b.cooldown_sec))
	if a.shards_max != b.shards_max:
		_rows.append(Row.new(tr("FRAGMENTOS"), str(a.shards_max), str(b.shards_max)))
	if a.echoes != b.echoes:
		_rows.append(Row.new(tr("ECOS"), str(a.echoes), str(b.echoes)))


## El elemento cuyo nivel da esta mejora (null si no es una Potencia de elemento).
static func _element_of(node: UpgradeNode) -> ElementDef:
	for el: ElementDef in SpellCaster.ELEMENTS:
		if el.power_stat == node.stat:
			return el
	return null


func _fill_needs(node: UpgradeNode, from: int, level: int, prog: Progression) -> void:
	if _state == StarChart.State.LIT:
		return
	if _star.is_trunk() and level < from:
		_needs.append(Need.new(tr(node.level_names[from]).to_upper(), false))
	for req: StringName in node.prerequisites:
		var met: bool = prog.has_requirement(req)
		# Lo que ya se cumple sólo se enseña si aún falta algo.
		if not met or _state == StarChart.State.ASLEEP:
			_needs.append(Need.new(_need_text(req), met))
	var ratio: float = node.needed_ratio(from)
	if ratio > 0.0:
		_needs.append(
			Need.new(
				tr("CRISTAL ROTO AL %d %%") % roundi(ratio * 100.0),
				GameState.destroyed_ratio() + 1e-6 >= ratio
			)
		)


func _need_text(req: StringName) -> String:
	var r := String(req)
	if r.begins_with("recipe:"):
		for recipe: SpellRecipe in SpellCaster.RECIPES:
			if recipe.id == StringName(r.trim_prefix("recipe:")):
				return tr("DESCUBRIR %s") % tr(recipe.display_name).to_upper()
	if r.begins_with("pylon:"):
		return tr("EL PILÓN AL %d %%") % roundi(float(r.trim_prefix("pylon:")) * 100.0)
	for n: UpgradeNode in GameState.UPGRADES:
		if n.id == req:
			var page: int = StarChart.page_of(n)
			if page != _page or StarChart.TRUNKS.has(n.id):
				return (
					"%s (%s)" % [tr(n.display_name).to_upper(), tr(str(StarChart.PAGES[page][1]))]
				)
			return tr(n.display_name).to_upper()
	return r


## Sólo la primera frase de una descripción.
static func first_sentence(text: String) -> String:
	var cut: int = text.find(". ")
	return text if cut < 0 else text.substr(0, cut + 1)


func _draw() -> void:
	if _star == null:
		return
	var e: float = 1.0 - pow(1.0 - _in, 3.0)
	draw_set_transform(Vector2(roundf((1.0 - e) * 10.0), 0.0))
	_layout(true)


## Coloca la ficha de arriba abajo; con `paint` la dibuja. Devuelve su alto.
func _layout(paint: bool) -> float:
	var accent: Color = StarChart.color_of(_page)
	if paint:
		_draw_back(accent)
	var y: float = PAD
	var tx: float = PAD
	if _star.node and not _sealed:
		tx += 26.0
		if paint:
			draw_rect(Rect2(PAD, y, 20, 20), Color(accent, 0.18))
			draw_rect(Rect2(PAD, y, 20, 20), Color(accent, 0.7), false, 1.0)
			_icon(GrimoireIcons.icon_for(_star.node), Vector2(PAD + 2, y + 2), 2, accent)
	y += _text(
		UiFonts.BOLD, UiFonts.SMALL, _kicker, Vector2(tx, y - 2), W - tx - PAD, accent, paint
	)
	y += _text(UiFonts.TITLE, UiFonts.HEAD, _title, Vector2(tx, y - 1), W - tx - PAD, C_TEXT, paint)
	y = maxf(y, PAD + 22.0) + 5.0
	y += _text(UiFonts.BODY, UiFonts.SMALL, _desc, Vector2(PAD, y), IW, C_SOFT, paint)
	if _bonus != "":
		y += (
			3.0 + _text(UiFonts.BODY, UiFonts.SMALL, _bonus, Vector2(PAD, y + 3), IW, C_GOLD, paint)
		)
	if not _rows.is_empty():
		y = _layout_rows(y + 7.0, accent, paint)
	if not _needs.is_empty():
		y += 6.0
		y += _text(UiFonts.BOLD, UiFonts.SMALL, tr("NECESITA"), Vector2(PAD, y), IW, C_FAINT, paint)
		for n: Need in _needs:
			if paint:
				if n.met:
					_icon(CHECK, Vector2(PAD, y + 2), 1, C_GREEN)
				else:
					_icon(GrimoireIcons.LOCK_ICON, Vector2(PAD, y + 2), 1, C_RED)
			var col: Color = C_GREEN if n.met else C_RED
			y += _text(
				UiFonts.BODY, UiFonts.SMALL, n.text, Vector2(PAD + 12, y), IW - 12, col, paint
			)
	if _button != "":
		y += 8.0
		if _state != StarChart.State.LIT:
			_paint_cost(y, paint)
			y += 18.0
		if paint:
			_draw_button(Rect2(PAD, y, IW, 20))
		y += 20.0
	return y + PAD


func _draw_back(accent: Color) -> void:
	var r := Rect2(0, 0, W, _h)
	draw_rect(r, Color(C_BACK, 0.84))
	draw_rect(r, Color(accent, 0.45), false, 1.0)
	draw_rect(r.grow(-2.0), Color(accent, 0.12), false, 1.0)
	draw_rect(Rect2(0, 0, W, 1), accent)
	# Una estrellita en cada esquina.
	for c: Vector2 in [r.position, Vector2(W, 0), Vector2(0, _h), Vector2(W, _h)]:
		draw_rect(Rect2(c - Vector2(0.5, 3.5), Vector2(1, 7)), accent)
		draw_rect(Rect2(c - Vector2(3.5, 0.5), Vector2(7, 1)), accent)
		draw_rect(Rect2(c - Vector2(1.5, 1.5), Vector2(3, 3)), Color.WHITE)


## Antes -> después. Con etiqueta (números de un hechizo), en una línea; sin ella (texto de la
## mejora), en dos: AHORA y DESPUÉS.
func _layout_rows(top: float, accent: Color, paint: bool) -> float:
	var y: float = top
	if paint:
		draw_rect(Rect2(PAD, y - 3.0, IW, 1), Color(accent, 0.25))
	var lit: bool = _state == StarChart.State.LIT
	for r: Row in _rows:
		if r.label == "":
			if not lit:
				y += _pair(tr("AHORA"), r.before, y, C_SOFT, paint)
			y += _pair(tr("TIENES") if lit else tr("DESPUÉS"), r.after, y, C_GOLD, paint)
			continue
		if paint:
			_text(UiFonts.BODY, UiFonts.SMALL, r.label, Vector2(PAD, y), 70, C_FAINT, true)
			var after_w: float = _width(UiFonts.BOLD, r.after)
			var ax: float = PAD + IW - after_w
			_text(UiFonts.BOLD, UiFonts.SMALL, r.after, Vector2(ax, y), 90, C_GOLD, true)
			if not lit:
				_arrow(Vector2(ax - 13, y + 7), accent)
				var bx: float = ax - 18.0 - _width(UiFonts.BODY, r.before)
				_text(UiFonts.BODY, UiFonts.SMALL, r.before, Vector2(bx, y), 90, C_SOFT, true)
		y += UiFonts.PITCH
	return y


func _pair(label: String, value: String, y: float, col: Color, paint: bool) -> float:
	_text(UiFonts.BODY, UiFonts.SMALL, label, Vector2(PAD, y), 60, C_FAINT, paint)
	return _text(UiFonts.BOLD, UiFonts.SMALL, value, Vector2(PAD + 54, y), IW - 54, col, paint)


func _arrow(at: Vector2, col: Color) -> void:
	draw_rect(Rect2(at, Vector2(6, 1)), col)
	for k: int in 3:
		draw_rect(Rect2(at + Vector2(6 - k, -k), Vector2(1, 1 + k * 2)), col)


func _paint_cost(y: float, paint: bool) -> void:
	if not paint:
		return
	var enough: bool = _pay >= 1.0
	var icon: PackedStringArray = GrimoireIcons.TEAR_ICON if _tears else GrimoireIcons.MANA_ICON
	var shake: float = roundf(sin(_deny * 40.0) * 3.0 * _deny)
	_icon(icon, Vector2(PAD + shake, y + 3), 1, C_TEAR if _tears else C_PINK)
	var col: Color = C_TEXT if enough else C_RED
	var text: String = Hud.format_int(_cost)
	_text(UiFonts.TITLE, UiFonts.HEAD, text, Vector2(PAD + 12 + shake, y), 110, col, true)
	# Cuánto llevas ya juntado.
	var x: float = PAD + 18.0 + _width(UiFonts.TITLE, text, UiFonts.HEAD)
	var bar := Rect2(x, y + 5, PAD + IW - x, 4)
	draw_rect(bar, Color(C_FAINT, 0.35))
	var fill_col: Color = C_GOLD if enough else (C_TEAR if _tears else C_PINK)
	draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * _pay), 4)), fill_col)


func _draw_button(b: Rect2) -> void:
	var can_buy: bool = _state == StarChart.State.READY and _can_inscribe
	var pulse: float = 0.5 + 0.5 * sin(_t * 4.2)
	var col: Color = C_FAINT
	if can_buy:
		draw_rect(b.grow(1.0 + pulse), Color(C_GOLD, 0.18 + 0.2 * pulse))
		draw_rect(b, C_GOLD.lerp(Color.WHITE, pulse * 0.25))
		draw_rect(Rect2(b.position + Vector2(0, b.size.y - 2), Vector2(b.size.x, 2)), C_GOLD_DARK)
		col = C_INK
	else:
		draw_rect(b, Color(C_FAINT, 0.12))
		draw_rect(b, Color(C_FAINT, 0.5), false, 1.0)
		if _state == StarChart.State.LIT:
			col = C_CYAN
	var font: FontFile = UiFonts.BOLD
	var w: float = _width(font, _button)
	var at := Vector2(roundf(b.position.x + (b.size.x - w) * 0.5), b.position.y + 14)
	draw_string(font, at, _button, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, col)


static func _width(font: Font, text: String, px: int = UiFonts.SMALL) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Texto que se parte a lo ancho. `at` es su esquina de arriba; devuelve el alto que ocupa.
func _text(
	font: Font, px: int, text: String, at: Vector2, width: float, col: Color, paint: bool
) -> float:
	if text == "":
		return 0.0
	var h: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, px).y
	if paint:
		var base := at + Vector2(0, font.get_ascent(px))
		draw_multiline_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1, col)
	return h


func _icon(rows: PackedStringArray, at: Vector2, px: int, col: Color) -> void:
	draw_icon(self, rows, at, px, col)


## Dibuja un icono de `GrimoireIcons` en `on`.
static func draw_icon(
	on: CanvasItem, rows: PackedStringArray, at: Vector2, px: int, col: Color
) -> void:
	var hi: Color = col.lightened(0.5)
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			if row[x] == ".":
				continue
			var spot := Rect2(at + Vector2(x * px, y * px), Vector2(px, px))
			on.draw_rect(spot, hi if row[x] == "+" else col)
