extends SceneTree
## Graba combinados (y disparos sueltos) en partida: cargar, soltar, vuelo e impacto en el cristal.
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 30 --script
##   res://tests/tools/spell_shots.gd -- --autoplay --no-cast --no-cinema --out=/tmp/hechizos
##   --spells=spark+spark,spark+earth,frost [--level=6] [--hold=40] [--after=60] [--every=3] [--calm]
## Un solo elemento = un disparo con la mano derecha. `--calm`: el cristal no se resquebraja (su
## destello tapa el hechizo en una partida nueva).


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	var out: String = _arg("out", "/tmp/hechizos")
	var every: int = int(_arg("every", "3"))
	root.get_node(^"Settings").set(&"fog_quality", 0)
	root.get_node(^"Settings").set(&"world_detail", 0)
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 105:
		await process_frame
	print("cargado en %.0f s" % (Time.get_ticks_msec() / 1000.0))
	if OS.get_cmdline_user_args().has("--calm"):
		get_first_node_in_group(&"mother_crystal").set(&"_next_surge", INF)
	var hud: Control = main.get(&"_hud")
	hud.visible = false
	get_first_node_in_group(&"day_night").set(&"day_length_sec", 1.0e9)
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var p := Vector3(-6.0, 0.0, 104.0)
	p.y = Valley.ground_height(p.x, p.z) + 0.2
	player.global_position = p
	player.rotation.y = deg_to_rad(-3.0)
	(player.get_node(^"Head") as Node3D).rotation.x = deg_to_rad(float(_arg("pitch", "5")))
	# Sin nombrar `SpellCaster`: usa autoloads que un `--script` aún no ve al compilar.
	var caster: Node = player.call(&"get_caster")
	var script: Script = caster.get_script()
	var elements: Array[ElementDef] = []
	var all: Array = script.get_script_constant_map()["ELEMENTS"]
	elements.assign(all)
	var hands: Array = caster.get(&"hand_element")
	for spell: String in _arg("spells", "spark+spark").split(","):
		var ids: PackedStringArray = spell.split("+")
		for side: int in 2:
			for e: int in elements.size():
				if elements[e].id == StringName(ids[side % ids.size()]):
					hands[side] = e
		caster.call(&"set_debug_level", int(_arg("level", "6")))
		var dir: String = out.path_join(spell.replace("+", "_"))
		DirAccess.make_dir_recursive_absolute(dir)
		var reserve: ManaReserve = root.get_node(^"GameState").get(&"reserve")
		reserve.resize(1000.0, 0.0)
		reserve.fill()
		for i: int in 100:
			if caster.call(&"_hand_ready", 0) and caster.call(&"_hand_ready", 1):
				break
			await process_frame
		var hold: int = int(_arg("hold", "40")) if ids.size() == 2 else 6
		if ids.size() == 2:
			caster.call(&"try_begin_combine")
		for k: int in hold + int(_arg("after", "60")):
			if k == hold:
				if ids.size() == 2:
					caster.call(&"try_release_combine")
				else:
					caster.call(&"try_cast", 1)
			await process_frame
			if k % every == 0:
				root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [dir, k], 0.92)
		print("%s: %.0f s" % [spell, Time.get_ticks_msec() / 1000.0])
	quit(0)
