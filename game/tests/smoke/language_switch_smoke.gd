extends SceneTree
## Cambiar de idioma a mitad de partida: con cada pantalla abierta se pasa de español a inglés y no
## queda a la vista ningún texto en español (rótulos y botones; lo pintado con draw_string se ve en
## las capturas). También que el título y la pausa enseñan los idiomas y que pulsar uno lo cambia.
## godot --headless --path game --script res://tests/smoke/language_switch_smoke.gd

const CSV_PATH: String = "res://localization/strings.csv"
const OPTIONS_PATH: String = "user://language_switch_smoke.cfg"

var _ok: bool = true
var _spanish: Dictionary[String, bool] = {}
## Textos con %d o %s dentro, como expresión regular.
var _patterns: Array[RegEx] = []
var _seen: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var settings: Node = root.get_node(^"Settings")
	settings.set(&"path", OPTIONS_PATH)
	root.get_node(^"GameState").call(&"reset")
	_read_csv()
	_check(_is_spanish("NUEVA PARTIDA") and _is_spanish("VERSIÓN 1"), "reconoce el español")
	_check(not _is_spanish("NEW GAME") and not _is_spanish("AUDIO"), "no confunde el inglés")
	_check_numbers()
	await _check_title()
	await _check_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OPTIONS_PATH))
	print("language_switch_smoke: %s (%d textos)" % ["OK" if _ok else "FALLO", _seen])
	quit(0 if _ok else 1)


## "2.500" se lee "dos y medio" en inglés: los millares y los decimales siguen al idioma.
func _check_numbers() -> void:
	var hud: GDScript = load("res://ui/hud.gd")
	var mirror: GDScript = load("res://ui/rank/mirror_screen.gd")
	for lang: Array in [["es", "1.250.000", "0,08 %"], ["en", "1,250,000", "0.08 %"]]:
		TranslationServer.set_locale(str(lang[0]))
		_check(str(hud.call(&"format_int", 1250000)) == lang[1], "millares en %s" % lang[0])
		_check(str(mirror.call(&"percent_text", 0.0008)) == lang[2], "decimales en %s" % lang[0])


func _check_title() -> void:
	TranslationServer.set_locale("es")
	var title: Control = (load("res://title/title_screen.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(3)
	await _pick(title, "ENGLISH", "en")
	_scan(title, "título")
	await _pick(title, "ESPAÑOL", "es")
	title.free()


func _check_game() -> void:
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var hud: Node = main.get_node(^"HUDLayer/Hud")
	await _switch()
	_scan(hud, "partida")
	var screens: Dictionary[String, Callable] = {
		"Grimoire": func(n: Node) -> void: n.call(&"open", true),
		"SpellBook": func(n: Node) -> void: n.call(&"open"),
		"MirrorScreen": func(n: Node) -> void: n.call(&"open"),
		"RuneScreen": func(n: Node) -> void: n.call(&"open"),
		"DebugMenu": func(n: Node) -> void: n.call(&"open"),
	}
	for screen: String in screens:
		TranslationServer.set_locale("es")
		var node: Node = hud.get_node(NodePath(screen))
		screens[screen].call(node)
		await _frames(10)
		await _switch()
		_scan(node, screen)
		node.call(&"close")
		await _frames(3)
	var altar: Node = get_first_node_in_group(&"rebirth_altar")
	if altar:
		TranslationServer.set_locale("es")
		altar.call(&"open")
		await _frames(5)
		await _switch()
		_scan(altar, "altar")
		altar.set(&"visible", false)
	var ending: Control = (load("res://ui/ending_screen.gd") as GDScript).new()
	hud.add_child(ending)
	TranslationServer.set_locale("es")
	ending.call(&"open")
	await _frames(5)
	await _switch()
	_scan(ending, "final")
	ending.free()
	# La pausa y todas las pestañas de Opciones.
	var menu: Node = hud.get_node(^"GameMenu")
	TranslationServer.set_locale("es")
	menu.call(&"demo_open", "pause")
	await _frames(3)
	await _pick(menu, "ENGLISH", "en")
	_scan(hud, "pausa")
	menu.call(&"_show_options")
	for tab: int in 4:
		(menu.get(&"_options_box") as Node).call(&"select_tab", tab)
		await process_frame
		_scan(menu, "opciones %d" % tab)
	paused = false


## Pasa a inglés con todo como esté y avisa, igual que los menús.
func _switch() -> void:
	TranslationServer.set_locale("en")
	root.get_node(^"Events").emit_signal(&"locale_changed")
	await _frames(5)


func _pick(screen: Node, text: String, code: String) -> void:
	for n: Node in screen.find_children("*", "Button", true, false):
		var b: Button = n as Button
		if b.is_visible_in_tree() and b.text == text:
			b.pressed.emit()
			await _frames(3)
			_check(TranslationServer.get_locale() == code, "%s pone el idioma" % text)
			return
	_check(false, "%s está en %s" % [text, screen.name])


## Rótulos y botones a la vista dentro de `node` que siguen en español.
func _scan(node: Node, where: String) -> void:
	for n: Node in node.find_children("*", "", true, false):
		var c: Control = n as Control
		if c == null or not c.is_visible_in_tree() or not (c is Label or c is Button):
			continue
		if c.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED:
			continue
		var text: String = str(c.get(&"text"))
		if text == "":
			continue
		_seen += 1
		_check(not _is_spanish(text), "%s sigue en español: '%s' (%s)" % [where, text, c.name])


func _is_spanish(text: String) -> bool:
	if _spanish.has(text) or _spanish.has(text.to_lower()):
		return true
	for p: RegEx in _patterns:
		if p.search(text):
			return true
	return false


## Los textos españoles que en inglés son distintos.
func _read_csv() -> void:
	var f := FileAccess.open(CSV_PATH, FileAccess.READ)
	var header: PackedStringArray = f.get_csv_line()
	var es: int = header.find("es")
	var en: int = header.find("en")
	var spec := RegEx.create_from_string("%[-+0-9.]*[a-z]")
	var english: Dictionary[String, bool] = {}
	var rows: Array[PackedStringArray] = []
	while not f.eof_reached():
		var row: PackedStringArray = f.get_csv_line()
		if row.size() > en and row[0] != "LANGUAGE_NAME":
			rows.append(row)
			english[row[en].to_lower()] = true
	for row: PackedStringArray in rows:
		var text: String = row[es]
		if english.has(text.to_lower()):
			continue
		if spec.search(text) == null:
			_spanish[text] = true
			_spanish[text.to_lower()] = true
			continue
		var letters: String = spec.sub(text, "", true)
		if letters.length() < 5:
			continue
		var escaped: String = ""
		for ch: String in text.replace("%%", "\u0001"):
			escaped += "\\" + ch if ch in "\\^$.|?*+()[]{}" else ch
		var spec_escaped := RegEx.create_from_string("%[-0-9\\\\.+]*[a-z]")
		escaped = spec_escaped.sub(escaped, ".+", true).replace("\u0001", "%")
		_patterns.append(RegEx.create_from_string("^" + escaped + "$"))


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		printerr("FALLO: ", what)
