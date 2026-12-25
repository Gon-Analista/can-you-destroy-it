extends SceneTree
## Graba las Artes en partida, manejadas solas (dibuja cortes, forja el sol, une estrellas...).
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 30 --script
##   res://tests/tools/arts_shots.gd -- --autoplay --no-cast --out=/tmp/artes
##   --arts=solar_forge,frost_dragon,constellation,dimensional_cut [--level=8] [--every=3]
##   [--after=110] [--hud] [--pitch=5] [--calm] [--warm=4]
##   [--cuts=10]
## `--calm`: el cristal no se resquebraja (en una partida nueva, su destello tapa el hechizo).
## `--warm`: fotogramas que se dibujan con el calentamiento en marcha.
## `--cuts`: cuántos tajos del Corte Dimensional (el primero, casi llano).
## `nuke` en --arts: sólo la bomba (NukeBlast) sobre lo que se mira, sin hechizo.

var _arts: Node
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
	var settings: Node = root.get_node(^"Settings")
	settings.set(&"fog_quality", 0)
	settings.set(&"world_detail", 0)
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	# Sin dibujar mientras se apaga el calentamiento de los hechizos: con lavapipe tarda minutos.
	for i: int in int(_arg("wait", "260")):
		RenderingServer.render_loop_enabled = i < int(_arg("warm", "4"))
		await process_frame
	RenderingServer.render_loop_enabled = true
	print("cargado en %.0f s" % (Time.get_ticks_msec() / 1000.0))
	# Sin oleadas ni el aviso de «capa nueva» (sale una vez por partida, con cualquier hechizo).
	if OS.get_cmdline_user_args().has("--calm"):
		get_first_node_in_group(&"mother_crystal").set(&"_next_surge", INF)
		(root.get_node(^"GameState").get(&"progression") as Object).set(&"deepest_layer", 3)
	var hud: Control = main.get(&"_hud")
	hud.visible = OS.get_cmdline_user_args().has("--hud")
	get_first_node_in_group(&"day_night").set(&"day_length_sec", 1.0e9)
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var p := Vector3(-6.0, 0.0, 104.0)
	p.y = Valley.ground_height(p.x, p.z) + 0.2
	player.global_position = p
	player.rotation.y = deg_to_rad(-3.0)
	var head: Node3D = player.get_node(^"Head")
	head.rotation.x = deg_to_rad(float(_arg("pitch", "9")))
	var caster: Node = player.call(&"get_caster")
	_arts = caster.get(&"arts")
	_arts.set(&"free_cast", true)
	_every = int(_arg("every", "3"))
	var script: Script = _arts.get_script()
	var defs: Array = script.get_script_constant_map()["DEFS"]
	for name: String in _arg("arts", "dimensional_cut").split(","):
		var level: int = int(_arg("level", "8"))
		caster.call(&"set_debug_level", level)
		_dir = _arg("out", "/tmp/artes").path_join("%s_%d" % [name, level])
		DirAccess.make_dir_recursive_absolute(_dir)
		_shot = 0
		var home: Vector3 = head.rotation
		if name == "nuke":
			var a: Dictionary = _arts.call(&"aim")
			var d: ArtDef = defs[0]
			var nuke: Node = _arts.get(&"nuke")
			nuke.call(&"blast", a["position"], d.color, d.hot, level)
		else:
			for i: int in defs.size():
				var def: ArtDef = defs[i]
				if def.id == StringName(name):
					_arts.call(&"try_begin", i)
			await _shoot(4)
			await call(StringName("_play_" + name), _arts.call(&"art", StringName(name)), head)
		head.rotation = home
		await _shoot(int(_arg("after", "110")))
		print("%s: %.0f s" % [name, Time.get_ticks_msec() / 1000.0])
	quit(0)


func _shoot(frames: int) -> void:
	for i: int in frames:
		await process_frame
		if _shot % _every == 0:
			root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [_dir, _shot], 0.92)
		_shot += 1


func _play_solar_forge(sun: Node, _head: Node3D) -> void:
	sun.call(&"feed", true)
	sun.call(&"press", true)
	await _shoot(165)
	_arts.call(&"finish")


func _play_frost_dragon(_dragon: Node, head: Node3D) -> void:
	var home: Vector3 = head.rotation
	for k: int in 6:
		head.rotation = home + Vector3(0.05 * sin(k * 1.9), 0.09 * cos(k * 1.4), 0.0)
		await _shoot(26)


func _play_constellation(stars: Node, head: Node3D) -> void:
	var home: Vector3 = head.rotation
	var star: Array[Vector2] = [
		Vector2(0, 13),
		Vector2(8, -6),
		Vector2(-13, 6),
		Vector2(13, 6),
		Vector2(-8, -6),
		Vector2(0, 13)
	]
	var from: Vector3 = home
	for v: Vector2 in star:
		var to: Vector3 = home + Vector3(deg_to_rad(v.y), deg_to_rad(-v.x), 0.0)
		for i: int in 6:
			head.rotation = from.lerp(to, float(i + 1) / 6.0)
			await _shoot(1)
		stars.call(&"place")
		from = to
		await _shoot(2)
	for i: int in 6:
		head.rotation = from.lerp(home, float(i + 1) / 6.0)
		await _shoot(1)


func _play_dimensional_cut(cut: Node, _head: Node3D) -> void:
	var pips: Vector2i = cut.call(&"pips")
	var total: int = mini(pips.y, int(_arg("cuts", "10")))
	await _shoot(8)
	for k: int in total:
		var a: float = 0.25 + float(k) * 2.2
		var c := Vector2(0.5 + 0.05 * sin(k * 2.0), 0.4)
		var half := Vector2(cos(a) * 0.23, sin(a) * 0.28)
		cut.call(&"point", c - half)
		cut.call(&"start_cut")
		for i: int in 7:
			var u: float = float(i + 1) / 7.0
			var bend: Vector2 = Vector2(-half.y, half.x) * sin(u * PI) * 0.25
			cut.call(&"point", c - half + half * 2.0 * u + bend)
			await _shoot(1)
		cut.call(&"end_cut")
		await _shoot(2)
	_arts.call(&"finish")
