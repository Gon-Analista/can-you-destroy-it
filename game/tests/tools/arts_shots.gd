extends SceneTree
## Graba las Artes en partida, manejadas solas (dibuja cortes, forja el sol, une estrellas...).
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 30 --script
##   res://tests/tools/arts_shots.gd -- --autoplay --no-cast --out=/tmp/artes
##   --arts=solar_forge,frost_dragon,constellation,dimensional_cut,stone_titan,hurricane_eye
##   [--level=8] [--every=3] [--after=110] [--hud] [--pitch=5] [--calm] [--warm=4]
##   [--cuts=10] [--figure=5]
## `--calm`: el cristal no se resquebraja (en una partida nueva, su destello tapa el hechizo).
## `--z`: a cuánto del centro del cristal se pone el mago (104: al pie; 150: se ve entero).
## `--warm`: fotogramas que se dibujan con el calentamiento en marcha.
## `--figure`: qué constelación (índice en StarFigures.SKY).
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
		var progression: Object = root.get_node(^"GameState").get(&"progression")
		progression.set(&"deepest_layer", 3)
	var hud: Control = main.get(&"_hud")
	hud.visible = OS.get_cmdline_user_args().has("--hud")
	get_first_node_in_group(&"day_night").set(&"day_length_sec", 1.0e9)
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var p := Vector3(-6.0, 0.0, float(_arg("z", "104")))
	p.y = Valley.ground_height(p.x, p.z) + 0.2
	player.global_position = p
	player.rotation.y = deg_to_rad(-3.0)
	var head: Node3D = player.get_node(^"Head")
	head.rotation.x = deg_to_rad(float(_arg("pitch", "9")))
	var caster: Node = player.call(&"get_caster")
	_arts = caster.get(&"arts")
	_arts.set(&"free_cast", true)
	var seen: Dictionary = _arts.call(&"aim")
	var spot: Vector3 = seen["position"]
	print("blanco a %.0f m" % spot.distance_to(p))
	_every = int(_arg("every", "3"))
	var script: Script = _arts.get_script()
	var defs: Array = script.get_script_constant_map()["DEFS"]
	for name: String in _arg("arts", "dimensional_cut").split(","):
		var level: int = int(_arg("level", "8"))
		caster.call(&"set_debug_level", level)
		_dir = _arg("out", "/tmp/artes").path_join("%s_%d" % [name + _arg("charm", ""), level])
		DirAccess.make_dir_recursive_absolute(_dir)
		_shot = 0
		var home: Vector3 = head.rotation
		if name == "nuke":
			var a: Dictionary = _arts.call(&"aim")
			var d: ArtDef = defs[0]
			var nuke: Node = _arts.get(&"nuke")
			nuke.call(&"blast", a["position"], d.color, d.hot, level)
		else:
			var sky: Node = _arts.call(&"art", &"constellation")
			sky.set(&"asked", int(_arg("figure", "-1")))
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
	await _shoot(60)  # la chispa, esperando
	sun.call(&"feed", true)
	sun.call(&"press", true)
	await _shoot(165)
	_arts.call(&"finish")


func _play_frost_dragon(_dragon: Node, head: Node3D) -> void:
	var home: Vector3 = head.rotation
	for k: int in 6:
		head.rotation = home + Vector3(0.05 * sin(k * 1.9), 0.09 * cos(k * 1.4), 0.0)
		await _shoot(26)


func _play_constellation(stars: Node, _head: Node3D) -> void:
	await _shoot(10)
	stars.call(&"press", true)
	var total: int = _pips(stars).y
	for k: int in total:
		var from: Vector2 = stars.call(&"star_uv", k)
		var to: Vector2 = stars.call(&"star_uv", k + 1)
		var side: Vector2 = (to - from).orthogonal() * 0.05
		for i: int in 8:
			var u: float = float(i + 1) / 8.0
			stars.call(&"point", from.lerp(to, u) + side * sin(u * PI))
			await _shoot(1)


func _play_stone_titan(titan: Node, _head: Node3D) -> void:
	titan.call(&"press", 0, true)
	titan.call(&"press", 1, true)
	while VariantCast.to_bool(_arts.call(&"is_channeling")):
		await _shoot(1)


## Ocho vueltas de ratón, con su cursor.
func _play_hurricane_eye(storm: Node, _head: Node3D) -> void:
	await _shoot(20)
	# `--charm=spark,bolt`: los hechizos que se le lanzan, a intervalos iguales; con más de dos, gira
	# más despacio para que dé tiempo a verlos.
	var charms: PackedStringArray = _arg("charm", "").split(",", false)
	var slow: float = maxf(1.0, float(charms.size()) * 0.45)
	var each: int = roundi(110.0 * slow / float(maxi(charms.size(), 1)))
	for k: int in roundi(145.0 * slow):
		var event := InputEventMouseMotion.new()
		event.relative = Vector2.from_angle(float(k) * 0.36 / slow) * 18.0
		storm.call(&"input", event)
		if k >= 25 and (k - 25) % each == 0 and (k - 25) / each < charms.size():
			var caster: Node = _arts.get(&"caster")
			var els: Array = (caster.get_script() as Script).get_script_constant_map()["ELEMENTS"]
			for el: ElementDef in els:
				if el.id == StringName(charms[(k - 25) / each]):
					storm.call(&"charm", el, caster.call(&"palm_point", 1))
		await _shoot(1)
	_arts.call(&"finish")


## Un solo trazo en zigzag, sin soltar el clic: cada giro es otro corte.
func _play_dimensional_cut(cut: Node, _head: Node3D) -> void:
	var pips: Vector2i = cut.call(&"pips")
	var total: int = mini(pips.y, int(_arg("cuts", "10")))
	await _shoot(8)
	var path: Array[Vector2] = [Vector2(0.25, 0.3)]
	for k: int in total:
		var x: float = 0.25 + 0.5 * float(k + 1) / float(total)
		path.append(Vector2(x, 0.62 if k % 2 == 0 else 0.22))
	cut.call(&"point", path[0])
	cut.call(&"start_cut")
	for k: int in total:
		for i: int in 6:
			cut.call(&"point", path[k].lerp(path[k + 1], float(i + 1) / 6.0))
			await _shoot(1)
	cut.call(&"end_cut")
	await _shoot(2)
	_arts.call(&"finish")


## Estrellas o cortes hechos y totales.
func _pips(art: Node) -> Vector2i:
	return art.call(&"pips")
