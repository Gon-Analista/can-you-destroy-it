extends SceneTree
## Capturas del Libro de Hechizos suelto, sin cargar el valle (segundos en vez de minutos):
## xvfb-run godot --path game --resolution 1280x720 --script res://tests/tools/book_shots.gd --
##   --out=/tmp/libro [--back=captura.png] [--lang=es] [--only=indice,pagina] [--film]
## `--film`: además, la secuencia entera a 30 fps (abrir, ir a un hechizo, volver y cerrar).

const FPS: float = 30.0

var _out: String
var _book: Control
var _only: PackedStringArray = []
var _frame: int = 0


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	await process_frame
	_out = _arg("out", "/tmp/libro")
	_only = _arg("only", "").split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node(^"SaveSystem").set(&"enabled", false)
	TranslationServer.set_locale(_arg("lang", "es"))
	var state: Node = root.get_node(^"GameState")
	state.call(&"reset")
	var prog: Progression = state.get(&"progression")
	for id: String in ["awaken_frost", "awaken_bolt", "awaken_wind", "art_solar_forge"]:
		prog.upgrade_levels[StringName(id)] = 1
	for id: String in ["fireball", "thermal_shock", "ice_lance", "thunder", "plasma", "tornado"]:
		prog.discover_recipe(StringName(id))
	var back := TextureRect.new()
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if _arg("back", "") != "":
		back.texture = ImageTexture.create_from_image(Image.load_from_file(_arg("back", "")))
	root.add_child(back)
	_book = (load("res://ui/book/spell_book.gd") as GDScript).new()
	root.add_child(_book)
	_book.call(&"open")
	_book.set_process(false)
	var fresh: Dictionary[StringName, bool] = _book.get(&"fresh")
	fresh[&"tornado"] = true
	if OS.get_cmdline_user_args().has("--film"):
		await _film()
		quit(0)
		return
	for k: int in 3:
		_book.set(&"_open_t", [0.25, 0.5, 0.72][k])
		await _shot("abriendo_%d" % k)
	await _settle()
	await _shot("indice")
	_book.call(&"_point", 12)
	await _shot("indice_senalado")
	_book.call(&"open_entry", 12)
	for k: int in 4:
		_step(0.12)
		await _shot("pasando_%d" % k)
	await _settle()
	await _shot("pagina")
	_book.call(&"open_entry", 6)
	await _settle()
	await _shot("artes")
	_book.call(&"open_entry", 17)
	await _settle()
	await _shot("sin_descubrir")
	_book.call(&"open_page", 0)
	await _settle()
	# Con el Núcleo roto y el pergamino cogido, DOOM escribe la última página.
	prog.game_complete = true
	prog.learn(&"doom")
	_book.set(&"_entries", (load("res://ui/book/book_entry.gd") as GDScript).call(&"all"))
	_book.call(&"_refresh")
	await _shot("indice_doom")
	_book.call(&"open_page", 99)
	await _settle()
	await _shot("final")
	quit(0)


func _step(delta: float) -> void:
	_book.call(&"_process", delta)


## Deja el libro abierto y quieto.
func _settle() -> void:
	for i: int in 40:
		_step(0.05)
	await process_frame


func _film() -> void:
	await _roll(1.5)
	_book.call(&"_point", 12)
	await _roll(0.5)
	_book.call(&"open_entry", 12)
	await _roll(2.0)
	_book.call(&"open_page", 9)
	await _roll(1.2)
	_book.call(&"open_page", 0)
	await _roll(1.3)
	_book.call(&"close")
	await _roll(0.6)


func _roll(sec: float) -> void:
	for i: int in roundi(sec * FPS):
		if _book.visible:
			_step(1.0 / FPS)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [_out, _frame], 0.92)
		_frame += 1


func _shot(name: String) -> void:
	_step(0.0)
	if not _only.is_empty() and not _only.has(name):
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("%s (%.0f s)" % [name, Time.get_ticks_msec() / 1000.0])
