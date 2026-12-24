extends SceneTree
## Capturas del cielo del Grimorio sin cargar el mundo: lo abre sobre un fondo y guarda PNG.
## xvfb-run godot --path game --script res://tests/tools/grimoire_shots.gd -- --out=/tmp/g
## [--page=N|all] [--select=id] [--mana=N] [--tears=N] [--levels=id:n,...|all:n] [--broken=0.4]
## [--buy] [--frames=N] [--open=0.3,0.6] [--size=1280x720] [--lang en]

var _out: String = "/tmp/grimoire"
var _book: Control
var _args: Dictionary[String, String] = {}


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"reset")
	for a: String in OS.get_cmdline_user_args():
		_args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	_out = _arg("out", _out)
	var prog: Progression = gs.get(&"progression")
	prog.mana = int(_arg("mana", "0"))
	prog.tears = int(_arg("tears", "0"))
	var ups: Array[UpgradeNode] = gs.get(&"UPGRADES")
	for pair: String in _arg("levels", "").split(",", false):
		var n: int = int(pair.get_slice(":", 1))
		for u: UpgradeNode in ups:
			if pair.begins_with("all:") or String(u.id) == pair.get_slice(":", 0):
				prog.upgrade_levels[u.id] = mini(n, u.get_max_level())
	if _args.has("broken"):
		prog.essence = roundi(prog.total_essence * (1.0 - float(_args["broken"])))
	var px: PackedStringArray = _arg("size", "1280x720").split("x")
	root.size = Vector2i(int(px[0]), int(px[1]))
	root.content_scale_size = Vector2i(640, 360)
	var bg := ColorRect.new()
	bg.color = Color("#5d8fd0")
	bg.size = Vector2(640, 360)
	root.add_child(bg)
	_book = (load("res://ui/grimoire.gd") as GDScript).new()
	root.add_child(_book)
	await process_frame
	_book.call(&"open", true)
	for k: String in _arg("open", "").split(",", false):
		_book.set(&"_open_t", float(k))
		_book.call(&"_process", 0.0001)
		await _shot("_open" + k)
	_book.set(&"_open_t", 1.0)
	if _args.has("select"):
		for i: int in ups.size():
			if String(ups[i].id) == _args["select"]:
				_book.call(&"select", i)
	var pages: Array[int] = []
	if _arg("page", "") == "all":
		pages.assign(range(9))
	elif _args.has("page"):
		pages.append(int(_args["page"]))
	for p: int in pages:
		_book.call(&"open_page", p)
		await _settle()
		await _shot("_%d" % p)
	if pages.is_empty():
		await _settle()
		if _args.has("buy"):
			_book.call(&"try_buy")
			for i: int in 6:
				_book.call(&"_process", 0.06)
				await _shot("_buy%d" % i)
		else:
			await _shot("")
	quit()


## Deja que el giro y los destellos se asienten sin esperar tiempo real.
func _settle() -> void:
	for i: int in 90:
		_book.call(&"_process", 0.03)
	await process_frame


func _shot(suffix: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + suffix + ".png")


func _arg(key: String, fallback: String) -> String:
	return _args[key] if _args.has(key) else fallback
