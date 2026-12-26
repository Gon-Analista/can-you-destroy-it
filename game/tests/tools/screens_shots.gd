extends SceneTree
## Capturas de las pantallas del Santuario con sus iconos: la Mesa de Runas (de piedra y su
## pantalla), el Espejo y el Altar del Renacer. Sólo dibuja los fotogramas que guarda.
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 30 --script
##   res://tests/tools/screens_shots.gd -- --autoplay --no-cast --lang=es --out=/tmp/pantallas

var _out: String = "/tmp/pantallas"


func _initialize() -> void:
	_run()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node(^"SaveSystem").set(&"enabled", false)
	root.get_node(^"GameState").call(&"reset")
	root.get_node(^"Settings").set(&"fog_quality", 0)
	root.get_node(^"Settings").set(&"world_detail", 0)
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 260:
		RenderingServer.render_loop_enabled = i < 1
		await process_frame
	main.call(&"debug_runes", {&"rune_multishot": 2, &"rune_bounce": 1, &"rune_echo": 3})
	var table: Node3D = get_first_node_in_group(&"rune_table")
	if table:
		var at: Vector3 = table.global_position
		main.call(&"debug_teleport", at + table.global_basis.z * 2.2, at + Vector3.UP * 1.2)
		await _shot("mesa", 60)
	var hud: Node = main.get_node(^"HUDLayer/Hud")
	for screen: String in ["RuneScreen", "MirrorScreen"]:
		hud.get_node(NodePath(screen)).call(&"open")
		await _shot(screen, 45)
		hud.get_node(NodePath(screen)).call(&"close")
		await _frames(30)
	var altar: Node = get_first_node_in_group(&"rebirth_altar")
	altar.call(&"open")
	await _shot("altar", 90)
	quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _shot(name: String, wait: int) -> void:
	await _frames(wait)
	RenderingServer.render_loop_enabled = true
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	RenderingServer.render_loop_enabled = false
