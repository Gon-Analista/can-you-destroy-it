extends SceneTree
## Capturas del panel del tutorial (pasos y lecciones) en el valle, y del cielo como se abre en el
## paso de comprar. Sólo dibuja los fotogramas que guarda.
## xvfb-run godot --path game --resolution 1280x720 --script res://tests/tools/tutorial_shots.gd
##   -- --autoplay --no-cast --tutorial --lang es --out=/tmp/tutorial
## `--no-world`: sin dibujar el valle, sólo la interfaz (mucho más rápido sin GPU).

const STEPS: Array[int] = [4, 6, 12, 8, 10]

var _dir: String = "/tmp/tutorial"


func _initialize() -> void:
	_run()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_dir)
	var settings: Node = root.get_node(^"Settings")
	settings.set(&"fog_quality", 0)
	settings.set(&"world_detail", 0)
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	RenderingServer.render_loop_enabled = false
	if OS.get_cmdline_user_args().has("--no-world"):
		for v: Node in main.find_children("*", "SubViewport", true, false):
			if not main.get_node(^"HUDLayer/Hud/Grimoire").is_ancestor_of(v):
				(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i: int in 260:
		await process_frame
	print("cargado en %.0f s" % (Time.get_ticks_msec() / 1000.0))
	var gs: Node = root.get_node(^"GameState")
	var ev: Node = root.get_node(^"Events")
	var prog: Progression = gs.get(&"progression")
	var tut: Control = main.get_node(^"HUDLayer/Hud/Tutorial")
	for s: int in STEPS:
		tut.call(&"jump_to", s)
		await _shot("paso_%02d" % s)
	prog.mana = 20
	prog.upgrade_levels[&"spark_power"] = 1
	prog.discover_recipe(&"fireball")
	tut.call(&"jump_to", 11)
	ev.emit_signal(&"grimoire_requested", true)
	await create_timer(2.5).timeout
	await _shot("cielo_bola_de_fuego")
	main.get_node(^"HUDLayer/Hud/Grimoire").call(&"close")
	await create_timer(2.0).timeout
	tut.call(&"jump_to", 11)
	tut.call(&"_finish")
	ev.emit_signal(&"hit_too_weak", load("res://data/crystal/layer_geode_mantle.tres"))
	await _shot("leccion_capa_dura")
	tut.call(&"_end_lesson", true)
	prog.upgrade_levels[&"awaken_frost"] = 1
	ev.emit_signal(&"upgrade_bought", &"awaken_frost", 1)
	await _shot("leccion_elementos")
	tut.call(&"_end_lesson", true)
	await _shot("leccion_mezclar")
	tut.call(&"_end_lesson", true)
	prog.upgrade_levels[&"art_dimensional_cut"] = 1
	ev.emit_signal(&"upgrade_bought", &"art_dimensional_cut", 1)
	await _shot("leccion_arte")
	quit(0)


func _shot(shot_name: String) -> void:
	# El panel entra con un salto: se espera a que se asiente.
	await create_timer(0.5).timeout
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(shot_name + ".png"))
	RenderingServer.render_loop_enabled = false
	print("%s: %.0f s" % [shot_name, Time.get_ticks_msec() / 1000.0])
