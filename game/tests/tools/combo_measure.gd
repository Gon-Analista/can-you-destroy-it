extends SceneTree
## Mide la esencia que arranca cada combinado, sin cargar y a tope, a varios niveles: para comparar
## antes y después de tocar cómo pega (tools/balance_sim.py no ve los cráteres de verdad).
## XDG_DATA_HOME=$(mktemp -d) godot --headless --path game --fixed-fps 30 -s
##   res://tests/tools/combo_measure.gd -- --spells=frost+frost,spark+bolt [--levels=3,8,12,15] [--pitch=9]


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(260)
	seed(7)
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	player.global_position = Vector3(-6.0, Valley.ground_height(-6.0, 104.0) + 0.2, 104.0)
	(player.get_node(^"Head") as Node3D).rotation.x = deg_to_rad(float(_arg("pitch", "9")))
	var caster: Node = player.call(&"get_caster")
	var elements: Array = (caster.get_script() as Script).get_script_constant_map()["ELEMENTS"]
	var hands: Array = caster.get(&"hand_element")
	var state: Node = root.get_node(^"GameState")
	var progression: Object = state.get(&"progression")
	var reserve: ManaReserve = state.get(&"reserve")
	var crystal: Node = get_first_node_in_group(&"mother_crystal")
	var shot: int = 0
	for text: String in _arg("levels", "3,8,12,15").split(","):
		caster.call(&"set_debug_level", int(text))
		for spell: String in _arg("spells", "frost+frost").split(","):
			for side: int in 2:
				for e: int in elements.size():
					if (elements[e] as ElementDef).id == StringName(spell.split("+")[side]):
						hands[side] = e
			# A un lado cada vez, para no caer en el hoyo del anterior.
			player.rotation.y = deg_to_rad(-20.0 + fmod(float(shot) * 7.3, 34.0))
			shot += 1
			reserve.resize(1000.0, 0.0)
			reserve.fill()
			caster.set(&"_cooldown", PackedFloat32Array([0.0, 0.0]))
			await _wait(10)
			var before: int = progression.get(&"essence")
			caster.call(&"try_begin_combine")
			await _wait(110)
			caster.call(&"try_release_combine")
			await _wait(150)
			for i: int in 600:
				if not VariantCast.to_bool(crystal.call(&"is_crumbling")):
					break
				await process_frame
			var got: int = before - VariantCast.to_int(progression.get(&"essence"))
			print("%s nivel %s: esencia %d" % [spell, text, got])
	quit(0)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame
