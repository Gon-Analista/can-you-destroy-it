extends SceneTree
## Capturas del cielo del Grimorio sin cargar el mundo: lo abre sobre un fondo y guarda PNG.
## xvfb-run godot --path game --script res://tests/tools/grimoire_shots.gd -- --out=/tmp/g
## [--page=N|all] [--select=id] [--mana=N] [--tears=N] [--levels=id:n,...|all:n] [--broken=0.4]
## [--buy] [--frames=N] [--open=0.3,0.6] [--size=1280x720] [--lang en]

var _out: String = "/tmp/grimoire"
var _book: Control


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"reset")
	var args: Dictionary[String, String] = {}
	for a: String in OS.get_cmdline_user_args():
		args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	_out = args.get("out", _out)
	var prog: RefCounted = gs.get(&"progression")
	prog.set(&"mana", int(args.get("mana", "0")))
	prog.set(&"tears", int(args.get("tears", "0")))
	var ups: Array = gs.get(&"UPGRADES")
	for pair: String in args.get("levels", "").split(",", false):
		var levels: Dictionary = prog.get(&"upgrade_levels")
		var n: int = int(pair.get_slice(":", 1))
		for u: Resource in ups:
			if pair.begins_with("all:") or String(u.get(&"id")) == pair.get_slice(":", 0):
				levels[u.get(&"id")] = mini(n, int(u.call(&"get_max_level")))
	if args.has("broken"):
		prog.set(&"essence", int(float(prog.get(&"total_essence")) * (1.0 - float(args["broken"]))))
	var px: PackedStringArray = args.get("size", "1280x720").split("x")
	root.size = Vector2i(int(px[0]), int(px[1]))
	root.content_scale_size = Vector2i(640, 360)
	var bg := ColorRect.new()
	bg.color = Color("#5d8fd0")
	bg.size = Vector2(640, 360)
	root.add_child(bg)
	_book = load("res://ui/grimoire.gd").new()
	root.add_child(_book)
	await process_frame
	_book.call(&"open", true)
	for k: String in args.get("open", "").split(",", false):
		_book.set(&"_open_t", float(k))
		_book.call(&"_process", 0.0001)
		await _shot("_open" + k)
	_book.set(&"_open_t", 1.0)
	if args.has("select"):
		for i: int in ups.size():
			if String(ups[i].get(&"id")) == args["select"]:
				_book.call(&"select", i)
	var pages: Array[int] = []
	if args.get("page", "") == "all":
		pages.assign(range(9))
	elif args.has("page"):
		pages.append(int(args["page"]))
	for p: int in pages:
		_book.call(&"open_page", p)
		await _settle()
		await _shot("_%d" % p)
	if pages.is_empty():
		await _settle()
		if args.has("buy"):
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
