extends SceneTree
## Graba las manos haciendo de todo (llama, lanzar con cada una, juntar y cargar, soltar, cambiar
## de elemento, recoger) para comparar las clásicas con las animadas en Blender.
## xvfb-run godot --path game --fixed-fps 24 --script res://tests/tools/hands_shots.gd --
##   --autoplay --no-cast --out=/tmp/manos --manos=clasicas|animadas
##   [--fast] (valle a 640x360 y sin niebla: sin GPU va varias veces más deprisa)

const LAST: int = 170


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	var out: String = _arg("out", "/tmp/manos")
	DirAccess.make_dir_recursive_absolute(out)
	root.get_node(^"Settings").set(
		&"hand_style", 1 if _arg("manos", "animadas") == "animadas" else 0
	)
	if OS.get_cmdline_user_args().has("--fast"):
		root.get_node(^"Settings").set(&"world_detail", 0)
		root.get_node(^"Settings").set(&"fog_quality", 0)
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	# La pantalla de carga tarda unos 3,4 s.
	for i: int in 84:
		await process_frame
	var hud: Control = main.get(&"_hud")
	hud.visible = false
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var p := Vector3(-6.0, 0.0, 76.0)
	p.y = Valley.ground_height(p.x, p.z) + 0.2
	player.global_position = p
	player.rotation.y = deg_to_rad(-20.0)
	var caster: Node = player.call(&"get_caster")
	var hands: Node = get_first_node_in_group(&"wizard_hands")
	for i: int in 20:
		await process_frame
	for k: int in LAST:
		match k:
			22:
				caster.call(&"try_cast", 0)
			32:
				caster.call(&"try_cast", 1)
			62:
				caster.call(&"try_begin_combine")
			112:
				caster.call(&"try_release_combine")
			140:
				hands.call(&"play_switch", 0)
				hands.call(&"play_switch", 1)
			154:
				hands.call(&"play_grab")
		await process_frame
		root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [out, k], 0.92)
	quit(0)
