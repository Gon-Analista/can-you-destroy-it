class_name BookPage
extends Control
## Una página del Libro de Hechizos, dibujada a tinta sobre pergamino. `TomeView` la pinta en una
## textura y la pega en la hoja 3D. Hay tres clases: el índice (con todos los nombres; cada uno es
## un enlace a su página), la de un hechizo y la vacía.

const PAGE := Vector2(240, 300)
const MARGIN: float = 15.0
## Lado del lomo: ahí la hoja se curva y no se escribe.
const GUTTER: float = 21.0
const ROW: float = 11.0
## Lado de los iconos de `GrimoireIcons`.
const ICON: float = 8.0
const C_PAPER := Color("#f3e6c8")
const C_PAPER_DARK := Color("#dcc596")
const C_INK := Color("#33204d")
const C_SOFT := Color("#755f80")
const C_FAINT := Color("#a08d92")
const C_VIOLET := Color("#7a3fae")
const C_RED := Color("#a8323e")
const C_GOLD := Color("#b07a1c")
const C_HOT := Color("#f2b632")


## Nombre del índice que se puede pulsar.
class Link:
	extends RefCounted
	var rect: Rect2
	var entry: int

	func _init(p_rect: Rect2, p_entry: int) -> void:
		rect = p_rect
		entry = p_entry


## Número de página (0 la primera).
var number: int = 0
var entries: Array[BookEntry] = []
var links: Array[Link] = []
## Entrada señalada en el índice (-1: ninguna).
var hot: int = -1
## Marca de lo que se acaba de descubrir y aún no se ha mirado.
var fresh: Dictionary[StringName, bool] = {}
## Páginas de índice que van delante de las de los hechizos.
var index_pages: int = 2


func _ready() -> void:
	size = PAGE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## La entrada de esta página, o null si es el índice o la última en blanco.
func entry() -> BookEntry:
	var i: int = number - index_pages
	return entries[i] if i >= 0 and i < entries.size() else null


## Enlace bajo `at` (en px de la página), o -1.
func link_at(at: Vector2) -> int:
	for l: Link in links:
		if l.rect.has_point(at):
			return l.entry
	return -1


## Coloca los nombres del índice de esta página.
func layout() -> void:
	links.clear()
	if number >= index_pages:
		return
	var x: float = _left()
	var w: float = _width()
	match number:
		0:
			var half: float = floorf(w * 0.5)
			var i: int = 0
			for k: int in _of_kind(BookEntry.Kind.ELEMENT):
				var at := Vector2(x + half * float(i % 2), 76.0 + 15.0 * floorf(float(i) * 0.5))
				links.append(Link.new(Rect2(at, Vector2(half, 14.0)), k))
				i += 1
			var arts: PackedInt32Array = _of_kind(BookEntry.Kind.ART)
			# Con DOOM son siete: más juntas, para que quepan.
			_column(arts, 144.0, 15.0 if arts.size() <= 6 else 13.0)
			_column(_of_kind(BookEntry.Kind.REACTION), 256.0, 13.0)
		1:
			_column(_combos(false), 34.0, ROW + 0.6)
		2:
			_column(_combos(true), 40.0, 16.0)


func _column(which: PackedInt32Array, top: float, step: float) -> void:
	for n: int in which.size():
		var at := Vector2(_left(), roundf(top + step * float(n)))
		links.append(Link.new(Rect2(at, Vector2(_width(), step)), which[n]))


func _of_kind(kind: BookEntry.Kind) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in entries.size():
		if entries[i].kind == kind:
			out.append(i)
	return out


func _combos(triple: bool) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i: int in _of_kind(BookEntry.Kind.COMBO):
		if entries[i].recipe.is_triple() == triple:
			out.append(i)
	return out


## Las pares van a la izquierda: su lomo está a la derecha.
func _is_left() -> bool:
	return number % 2 == 0


func _left() -> float:
	return MARGIN if _is_left() else GUTTER


func _width() -> float:
	return PAGE.x - MARGIN - GUTTER


func _draw() -> void:
	layout()
	_draw_paper()
	if number < index_pages:
		_draw_index()
	elif entry():
		_draw_entry(entry())
	else:
		_draw_blank()


# --- Papel ----------------------------------------------------------------------------------


func _draw_paper() -> void:
	draw_rect(Rect2(Vector2.ZERO, PAGE), C_PAPER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + number * 131
	# Fibras y manchas del pergamino, a píxel entero.
	for i: int in 260:
		var at := Vector2(rng.randi_range(0, 239), rng.randi_range(0, 299))
		var long := Vector2(rng.randi_range(1, 5), 1)
		draw_rect(Rect2(at, long), Color(C_PAPER_DARK, rng.randf_range(0.12, 0.4)))
	# Borde tostado, con escalones irregulares.
	for i: int in 60:
		var h: float = 5.0
		for side: int in 2:
			var d: float = float(rng.randi_range(1, 4))
			var ex: float = 0.0 if side == 0 else PAGE.x - d
			draw_rect(Rect2(ex, float(i) * h, d, h), Color(C_PAPER_DARK, 0.75))
	for i: int in 48:
		for side: int in 2:
			var d: float = float(rng.randi_range(1, 4))
			var ey: float = 0.0 if side == 0 else PAGE.y - d
			draw_rect(Rect2(float(i) * 5.0, ey, 5.0, d), Color(C_PAPER_DARK, 0.75))
	if number >= index_pages + entries.size():
		return
	var foot: String = "· %d ·" % (number + 1)
	_center(UiFonts.BODY, UiFonts.SMALL, foot, PAGE.y - 15.0, C_FAINT)


# --- Índice ---------------------------------------------------------------------------------


func _draw_index() -> void:
	match number:
		0:
			_center(UiFonts.TITLE, UiFonts.BIG, tr("LIBRO DE"), 8.0, C_INK)
			_center(UiFonts.TITLE, UiFonts.BIG, tr("HECHIZOS"), 30.0, C_VIOLET)
			_heading(tr("ELEMENTOS"), 60.0)
			_heading(tr("ARTES"), 127.0)
			_heading(tr("REACCIONES"), 239.0)
		1:
			_heading(tr("COMBINACIONES"), 15.0, _tally(_combos(false)))
		2:
			_heading(tr("TRIPLES"), 15.0, _tally(_combos(true)))
	for l: Link in links:
		_draw_link(l)


func _tally(which: PackedInt32Array) -> String:
	var found: int = 0
	for i: int in which:
		found += int(entries[i].state() == BookEntry.State.FOUND)
	return "%d / %d" % [found, which.size()]


func _draw_link(l: Link) -> void:
	var e: BookEntry = entries[l.entry]
	var known: bool = e.state() == BookEntry.State.FOUND
	var mid: float = l.rect.position.y + l.rect.size.y * 0.5
	var x: float = l.rect.position.x
	if l.entry == hot:
		# Rotulador dorado, como subrayado a mano.
		draw_rect(l.rect.grow_individual(3, 0, 1, 0), Color(C_HOT, 0.5))
	if e.recipe:
		for k: int in e.elements.size():
			var page: int = BookEntry.ELEMENT_PAGE[e.elements[k]]
			var ink: Color = _ink(e, k)
			var at := Vector2(x + 11.0 * float(k), roundf(mid - 4.0))
			if known:
				_icon(GrimoireIcons.PAGE_ICONS[page], at, ink)
			else:
				# Sin descubrir: el nombre se sabe, la receta no.
				_text(UiFonts.BOLD, UiFonts.SMALL, "?", at + Vector2(2, -2), C_FAINT)
		x += 11.0 * float(e.elements.size()) + 4.0
	else:
		var rows: PackedStringArray = GrimoireIcons.PAGE_ICONS[BookEntry.ELEMENT_PAGE[
			e.elements[0]
		]]
		if e.is_doom():
			rows = SpellBar.DOOM_ICON
		_icon(rows, Vector2(x, roundf(mid - 4.0)), _ink(e, 0) if known else C_FAINT)
		x += 14.0
	var col: Color = C_INK if known else C_SOFT
	if l.entry == hot or e.is_doom():
		col = C_RED
	var name_at := Vector2(x, roundf(mid - 6.0))
	var label: String = tr(e.title).to_upper()
	_text(UiFonts.BOLD, UiFonts.SMALL, label, name_at, col)
	if fresh.has(e.id):
		var w: float = _measure(UiFonts.BOLD, UiFonts.SMALL, label)
		_star(Vector2(x + w + 8.0, roundf(mid)), C_RED)
	if e.action != &"":
		_key(SpellBar.key_of(e.action), Vector2(l.rect.end.x - 14.0, roundf(mid - 6.0)), known)


func _heading(text: String, y: float, note: String = "") -> void:
	_text(UiFonts.TITLE, UiFonts.HEAD, text, Vector2(_left(), y), C_RED)
	var x: float = _left() + _measure(UiFonts.TITLE, UiFonts.HEAD, text) + 6.0
	var end: float = _left() + _width()
	if note != "":
		var w: float = _measure(UiFonts.BOLD, UiFonts.SMALL, note)
		_text(UiFonts.BOLD, UiFonts.SMALL, note, Vector2(end - w, y + 1.0), C_SOFT)
		end -= w + 6.0
	draw_rect(Rect2(x, y + 7.0, end - x, 1.0), Color(C_RED, 0.55))
	draw_rect(Rect2(end - 2.0, y + 6.0, 3.0, 3.0), C_RED)


# --- Un hechizo -----------------------------------------------------------------------------


func _draw_entry(e: BookEntry) -> void:
	var known: bool = e.state() == BookEntry.State.FOUND
	var y: float = 13.0
	for line: String in _title_lines(tr(e.title).to_upper()):
		_center(UiFonts.TITLE, UiFonts.BIG, line, y, C_INK)
		y += 23.0
	y += 5.0
	_draw_formula(e, known, y)
	var c := Vector2(_left() + _width() * 0.5, y + 66.0)
	_draw_sigil(e, known, c)
	y += 120.0
	var how: String = e.how()
	if how != "":
		y = _paragraph(how, y, C_VIOLET) + 5.0
	_paragraph(e.text(), y, C_INK if known else C_RED)


## El nombre a lo grande, partido en dos líneas si no cabe.
func _title_lines(title: String) -> PackedStringArray:
	if _measure(UiFonts.TITLE, UiFonts.BIG, title) <= _width():
		return [title]
	var words: PackedStringArray = title.split(" ")
	var best: PackedStringArray = [title]
	var best_w: float = INF
	for cut: int in range(1, words.size()):
		var a: String = " ".join(words.slice(0, cut))
		var b: String = " ".join(words.slice(cut))
		var w: float = maxf(
			_measure(UiFonts.TITLE, UiFonts.BIG, a), _measure(UiFonts.TITLE, UiFonts.BIG, b)
		)
		if w < best_w:
			best_w = w
			best = [a, b]
	return best


## "CHISPA + RAYO", "ARTE  [Z]" o "ELEMENTO", centrado bajo el título.
func _draw_formula(e: BookEntry, known: bool, y: float) -> void:
	var text: String = ""
	match e.kind:
		BookEntry.Kind.ELEMENT:
			text = tr("ELEMENTO")
		BookEntry.Kind.ART:
			text = tr("ARTE · TECLA")
		_:
			var names: PackedStringArray = []
			for id: StringName in e.elements:
				names.append(tr(BookEntry.element(id).display_name).to_upper() if known else "?")
			text = "  +  ".join(names)
	if e.kind != BookEntry.Kind.ART:
		_center(UiFonts.BOLD, UiFonts.SMALL, text, y, C_SOFT)
		return
	var w: float = _measure(UiFonts.BOLD, UiFonts.SMALL, text)
	var x: float = roundf(_left() + (_width() - w - 19.0) * 0.5)
	_text(UiFonts.BOLD, UiFonts.SMALL, text, Vector2(x, y), C_SOFT)
	_key(SpellBar.key_of(e.action), Vector2(x + w + 5.0, y), true)


## Círculo mágico del hechizo: el dibujo sale de sus elementos y de su nombre, siempre el mismo.
func _draw_sigil(e: BookEntry, known: bool, c: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = String(e.id).hash()
	var ink: Color = _ink(e, 0) if known else C_FAINT
	var other: Color = _ink(e, -1) if known else C_FAINT
	if known:
		for i: int in 5:
			draw_circle(c, 50.0 - 9.0 * float(i), Color(ink.lightened(0.25), 0.06))
	draw_arc(c, 48.0, 0.0, TAU, 72, ink, 2.0)
	draw_arc(c, 43.0, 0.0, TAU, 64, Color(ink, 0.7), 1.0)
	var marks: int = 12 * rng.randi_range(1, 3)
	for i: int in marks:
		var d := Vector2.from_angle(TAU * float(i) / float(marks))
		draw_line(c + d * 44.0, c + d * 47.0, Color(ink, 0.8), 1.0)
	# Estrella de `points` puntas, saltando de `skip` en `skip`.
	var points: int = rng.randi_range(5, 9)
	var skip: int = 2 if points < 7 else rng.randi_range(2, 3)
	var turn: float = -PI * 0.5
	for i: int in points:
		var a := Vector2.from_angle(turn + TAU * float(i) / float(points))
		var b := Vector2.from_angle(turn + TAU * float(i + skip) / float(points))
		draw_line(c + a * 43.0, c + b * 43.0, Color(other, 0.75), 1.0)
		draw_circle(c + a * 43.0, 3.0, C_PAPER)
		draw_circle(c + a * 43.0, 2.0, other)
	draw_circle(c, 23.0, C_PAPER)
	draw_arc(c, 23.0, 0.0, TAU, 40, ink, 1.0)
	if not known and e.recipe:
		var w: float = _measure(UiFonts.TITLE, UiFonts.BIG, "?")
		_text(UiFonts.TITLE, UiFonts.BIG, "?", c - Vector2(roundf(w * 0.5), 14.0), C_SOFT)
		return
	var n: int = e.elements.size()
	var px: int = 3 if n == 1 else 2
	for k: int in n:
		var rows: PackedStringArray = GrimoireIcons.PAGE_ICONS[BookEntry.ELEMENT_PAGE[
			e.elements[k]
		]]
		if e.kind == BookEntry.Kind.ART:
			rows = GrimoireIcons.ICONS.get(e.unlock, SpellBar.DOOM_ICON)
		var step: float = 19.0 if n == 2 else 14.0
		var at := c + Vector2((float(k) - float(n - 1) * 0.5) * step, 0.0)
		at -= Vector2.ONE * ICON * float(px) * 0.5
		_icon(rows, at.round(), _ink(e, k) if known else C_FAINT, px)


## Última página, sin escribir todavía.
func _draw_blank() -> void:
	var c: Vector2 = PAGE * 0.5
	_star(c, C_FAINT)
	_star(c - Vector2(16, 0), Color(C_FAINT, 0.6))
	_star(c + Vector2(16, 0), Color(C_FAINT, 0.6))


# --- Tinta ----------------------------------------------------------------------------------


## El color de un elemento, oscurecido hasta leerse como tinta sobre el pergamino.
func _ink(e: BookEntry, k: int) -> Color:
	if e.is_doom():
		return C_RED
	var id: StringName = e.elements[k]
	var col := Color(str(Grimoire.PAGES[BookEntry.ELEMENT_PAGE[id]][2]))
	return Color.from_hsv(col.h, clampf(col.s * 1.5, 0.55, 0.9), minf(col.v, 0.62))


func _measure(font: Font, px: int, text: String) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Texto con la esquina de arriba en `at`.
func _text(font: Font, px: int, text: String, at: Vector2, col: Color) -> void:
	var base := (at + Vector2(0, font.get_ascent(px))).round()
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _center(font: Font, px: int, text: String, y: float, col: Color) -> void:
	var x: float = _left() + (_width() - _measure(font, px, text)) * 0.5
	_text(font, px, text, Vector2(roundf(x), y), col)


## Párrafo desde `y`; devuelve dónde acaba.
func _paragraph(text: String, y: float, col: Color) -> float:
	var p := TextParagraph.new()
	p.width = _width()
	p.add_string(text, UiFonts.BODY, UiFonts.SMALL)
	for i: int in p.get_line_count():
		var base := Vector2(_left(), y + UiFonts.BODY.get_ascent(UiFonts.SMALL)).round()
		p.draw_line(get_canvas_item(), base - Vector2(0, p.get_line_ascent(i)), i, col)
		y += UiFonts.PITCH
	return y


func _icon(rows: PackedStringArray, at: Vector2, col: Color, px: int = 1) -> void:
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] != ".":
				var ink: Color = col.lightened(0.35) if rows[y][x] == "+" else col
				draw_rect(Rect2(at + Vector2(x, y) * px, Vector2(px, px)), ink)


func _star(c: Vector2, col: Color) -> void:
	draw_rect(Rect2(c + Vector2(-3, 0), Vector2(7, 1)), col)
	draw_rect(Rect2(c + Vector2(0, -3), Vector2(1, 7)), col)
	draw_rect(Rect2(c + Vector2(-1, -1), Vector2(3, 3)), col)


## Tecla dibujada a tinta.
func _key(key: String, at: Vector2, strong: bool) -> void:
	var col: Color = C_INK if strong else C_FAINT
	draw_rect(Rect2(at, Vector2(13, 12)), col)
	var w: float = _measure(UiFonts.BOLD, UiFonts.SMALL, key)
	_text(UiFonts.BOLD, UiFonts.SMALL, key, at + Vector2(roundf((13.0 - w) * 0.5), 0), C_PAPER)
