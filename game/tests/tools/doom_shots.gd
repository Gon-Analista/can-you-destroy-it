extends SceneTree
## Graba DOOM entero en partida: el pergamino que cae, cogerlo, mantener la R y el final.
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 30 --script
##   res://tests/tools/doom_shots.gd -- --autoplay --no-cast --out=/tmp/doom
##   [--every=3] [--from=0] [--to=31] [--parts=scroll,hold,doom] [--wait=260] [--calm]
## `--scroll`, `--learn`: fotogramas de la caída y del rótulo al cogerlo.
## `--from` y `--to`: segundos de DOOM que se dibujan (el resto se simula sin dibujar).
## No toca la partida guardada (SaveSystem no guarda con --script).

var _dir: String
var _every: int = 3
var _shot: int = 0


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	_dir = _arg("out", "/tmp/doom")
	_every = int(_arg("every", "3"))
	DirAccess.make_dir_recursive_absolute(_dir)
	var settings: Node = root.get_node(^"Settings")
	settings.set(&"fog_quality", 0)
	settings.set(&"world_detail", 0)
	settings.set(&"locale", _arg("locale", "es"))
	settings.call(&"apply_locale")
	var prog: Progression = root.get_node(^"GameState").get(&"progression")
	prog.essence = 0
	prog.game_complete = true
	prog.ending_seen = true
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in int(_arg("wait", "260")):
		RenderingServer.render_loop_enabled = i < 4
		await process_frame
	RenderingServer.render_loop_enabled = true
	print("cargado en %.0f s" % (Time.get_ticks_msec() / 1000.0))
	# Sin ratón atrapado (xvfb), se juega con el ratón libre: si no, no hay hechizos.
	(load("res://ui/free_mouse.gd") as GDScript).set(&"active", true)
	(main.get_node(^"HUDLayer/Hud/FreeMouse") as CanvasItem).modulate.a = 0.0
	var director: Node = main.get_node(^"EndingDirector")
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var p := Vector3(-3.0, 0.0, 84.0)
	p.y = Valley.surface_height(p.x, p.z) + 0.2
	player.global_position = p
	player.rotation.y = 0.0
	var parts: PackedStringArray = _arg("parts", "scroll,hold,doom").split(",")
	var scroll: Node3D = director.call(&"scroll")
	if parts.has("scroll"):
		var at := p + Vector3(0.0, 0.0, -7.0)
		at.y = Valley.surface_height(at.x, at.z)
		scroll.call(&"drop", p + Vector3(0.0, 40.0, -80.0), at)
		await _shoot(int(_arg("scroll", "210")))
		player.global_position = at + Vector3(0.0, 0.3, 2.4)
		await _shoot(30)
	scroll.call(&"take")
	if parts.has("hold"):
		await _shoot(int(_arg("learn", "150")))
	else:
		await _skip(200)
	var doom: Node = director.call(&"doom")
	if parts.has("hold"):
		Input.action_press(&"cast_doom")
		await _shoot(80)
		Input.action_release(&"cast_doom")
	else:
		doom.call(&"cast")
	if parts.has("doom"):
		var from: int = int(float(_arg("from", "0")) * 30.0)
		await _skip(from)
		await _shoot(int(float(_arg("to", "34")) * 30.0) - from)
	print("listo en %.0f s" % (Time.get_ticks_msec() / 1000.0))
	quit(0)


func _skip(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i: int in frames:
		await process_frame
	_shot += frames
	RenderingServer.render_loop_enabled = true


func _shoot(frames: int) -> void:
	for i: int in frames:
		RenderingServer.render_loop_enabled = _shot % _every == 0
		await process_frame
		if _shot % _every == 0:
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [_dir, _shot], 0.92)
		_shot += 1
	RenderingServer.render_loop_enabled = true
