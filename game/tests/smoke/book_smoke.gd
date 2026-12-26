extends SceneTree
## El Libro de Hechizos (B): están todos los hechizos del juego con su nombre, una vez cada uno y
## sin pisarse, en todos los idiomas; pulsar un nombre lleva a su página; las hojas pasan y vuelven;
## y un clic fuera lo cierra. No carga el valle ni toca la partida guardada.
## godot --headless --path game --script res://tests/smoke/book_smoke.gd

## 6 elementos, 6 Artes, 21 combinaciones y 2 reacciones (y 5 triples con el báculo encendido).
const TOTAL: int = 35

var _failures: int = 0
var _book: Control
var _tome: Control
var _prog: Progression


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var state: Node = root.get_node(^"GameState")
	state.call(&"reset")
	_prog = state.get(&"progression")
	_book = (load("res://ui/book/spell_book.gd") as GDScript).new()
	root.add_child(_book)
	_book.set_process(false)
	_tome = _book.get(&"_tome")
	await process_frame
	var entries: Array = _book.call(&"entries")
	var staff: bool = VariantCast.to_bool(
		(load("res://spells/staff_combos.gd") as Script).get(&"ENABLED")
	)
	_check(entries.size() == TOTAL + (5 if staff else 0), "están todos (%d)" % entries.size())
	_check_texts(entries)
	_book.call(&"open")
	entries = _book.call(&"entries")  # se rehacen al abrir
	_settle()
	_check_icon()
	for lang: String in TranslationServer.get_loaded_locales():
		TranslationServer.set_locale(lang)
		_check_index(entries, lang)
	_check_clicks(entries)
	_check_keys()
	_check_close()
	_check_doom()
	print("book_smoke: %s" % ("OK" if _failures == 0 else "%d fallos" % _failures))
	quit(1 if _failures > 0 else 0)


## El icono del libro sólo sale con el ratón suelto. Se cargan aquí: antes de los autoloads no compilan.
func _check_icon() -> void:
	var bar: GDScript = load("res://ui/spell_bar.gd")
	var free: GDScript = load("res://ui/free_mouse.gd")
	var rect: Rect2 = bar.call(&"book_rect")
	_check(not rect.has_area(), "con la mira, el icono del libro no se ve")
	free.set(&"active", true)
	rect = bar.call(&"book_rect")
	_check(rect.has_area(), "con el Alt, sí")
	free.set(&"active", false)


## Con nada aprendido y con todo aprendido, cada página dice algo.
func _check_texts(entries: Array) -> void:
	for learned: bool in [false, true]:
		for e: Object in entries:
			if learned:
				var recipe: SpellRecipe = e.get(&"recipe")
				if recipe:
					_prog.discover_recipe(recipe.id)
				else:
					_prog.upgrade_levels[e.get(&"unlock")] = 1
			var id: String = str(e.get(&"id"))
			_check(str(e.get(&"title")) != "", "%s tiene nombre" % id)
			_check(str(e.call(&"text")) != "", "%s tiene texto (aprendido: %s)" % [id, learned])
			if learned:
				_check(VariantCast.to_int(e.call(&"state")) == 0, "%s consta como sabido" % id)
				# Las Artes lo cuentan en su texto. BookEntry.Kind.ART = 1.
				var art: bool = VariantCast.to_int(e.get(&"kind")) == 1
				_check(art or str(e.call(&"how")) != "", "%s dice cómo se lanza" % id)


func _check_index(entries: Array, lang: String) -> void:
	var seen: Dictionary[int, bool] = {}
	for side: int in 2:
		var links: Array = _links(side)
		for i: int in links.size():
			var link: Object = links[i]
			var rect: Rect2 = link.get(&"rect")
			var entry: int = VariantCast.to_int(link.get(&"entry"))
			_check(not seen.has(entry), "%s: sale una sola vez" % entry)
			seen[entry] = true
			_check(rect.position.y > 0.0 and rect.end.y < 288.0, "%s: cabe en la página" % entry)
			for j: int in i:
				var other_link: Object = links[j]
				var other: Rect2 = other_link.get(&"rect")
				_check(not rect.grow(-0.7).intersects(other.grow(-0.7)), "%d no pisa a %d" % [i, j])
			# Los iconos y, en las Artes, la tecla: 26 y 16 px.
			var named: Object = entries[entry]
			var title: String = str(named.get(&"title"))
			var text: String = str(TranslationServer.translate(title)).to_upper()
			var w: float = (
				UiFonts.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
			)
			_check(w + 26.0 <= rect.size.x, "%s: '%s' cabe en su línea" % [lang, text])
	_check(seen.size() == entries.size(), "%s: el índice los tiene todos" % lang)


## Pulsar un nombre (en su sitio de la pantalla) lleva al pliego de su página.
func _check_clicks(entries: Array) -> void:
	for i: int in [0, 5, 6, 11, 12, 20, 32, 34]:
		_book.call(&"open_page", 0)
		_settle()
		for side: int in 2:
			for l: Object in _links(side):
				if VariantCast.to_int(l.get(&"entry")) != i:
					continue
				var rect: Rect2 = l.get(&"rect")
				var at: Vector2 = _tome.call(&"screen_of", side, rect.get_center())
				_click(at)
		_settle()
		var number: int = VariantCast.to_int(_book.call(&"index_pages")) + i
		var page: Object = _tome.call(&"page", number % 2)
		var wanted: Object = entries[i]
		var shown: Object = page.call(&"entry")
		_check(shown == wanted, "pulsar '%s' abre su página" % wanted.get(&"title"))


func _check_keys() -> void:
	_book.call(&"open_page", 0)
	_settle()
	_action(&"move_right")
	_settle()
	_check(_spread() == 1, "D pasa la hoja")
	_action(&"move_left")
	_action(&"move_left")
	_settle()
	_check(_spread() == 0, "A vuelve, y del índice no se sale")
	_action(&"move_back")
	_action(&"interact")
	_settle()
	_check(_spread() == 1, "S señala el primero y F va a su página")
	# Pasar otra vez sin esperar a que se pose la anterior.
	for i: int in 40:
		_action(&"move_right")
	_settle()
	_check(
		_spread() == VariantCast.to_int(_book.call(&"spreads")) - 1, "llega a la última y se para"
	)


func _check_close() -> void:
	_click(Vector2(6, 200))
	_check(VariantCast.to_bool(_book.get(&"_closing")), "un clic fuera lo cierra")
	_settle()
	_check(not VariantCast.to_bool(_book.get(&"is_open")) and not _book.visible, "se cierra")
	_action(&"open_spellbook")
	_check(VariantCast.to_bool(_book.get(&"is_open")), "la B lo abre")
	_settle()
	_check(_spread() == 0, "siempre por el índice")
	_action(&"open_spellbook")
	_settle()
	_check(not VariantCast.to_bool(_book.get(&"is_open")), "y la B lo cierra")


## DOOM no sale hasta que se tiene; entonces ocupa la última página, que estaba en blanco.
func _check_doom() -> void:
	var before: Array = _book.call(&"entries")
	_check(not before.any(_is_doom), "DOOM no se cuenta antes de tiempo")
	_prog.game_complete = true
	_prog.learn(&"doom")
	_book.call(&"open")
	_settle()
	var after: Array = _book.call(&"entries")
	var last: Object = after[-1]
	_check(after.size() == before.size() + 1 and _is_doom(last), "con el pergamino, sale")
	_check_index(after, "DOOM")


func _is_doom(e: Object) -> bool:
	return VariantCast.to_bool(e.call(&"is_doom"))


func _links(side: int) -> Array:
	var page: Object = _tome.call(&"page", side)
	return page.get(&"links")


func _spread() -> int:
	return VariantCast.to_int(_tome.call(&"spread"))


func _settle() -> void:
	for i: int in 40:
		if _book.visible:
			_book.call(&"_process", 0.05)


func _click(at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = at
	_book.call(&"_gui_input", ev)


func _action(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	_book.call(&"_unhandled_input", ev)


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures += 1
		printerr("FALLO: " + label)
