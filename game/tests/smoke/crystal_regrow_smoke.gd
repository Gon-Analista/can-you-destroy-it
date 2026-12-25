extends SceneTree
## "REGENERAR CADA 5 S" del menú de depuración: el botón lo activa y sigue activado al cerrar el
## menú; el cristal roto vuelve a estar entero (volumen, esencia, geodas, mallas) una y otra vez,
## también con el Núcleo expuesto; saca al mago si le crece encima; no toca maná ni Pilón; apagado,
## no regenera. No toca la partida ni las opciones guardadas.
## godot --headless --path game --script res://tests/smoke/crystal_regrow_smoke.gd

const TEST_PATH: String = "user://crystal_regrow_smoke.cfg"
const HIDDEN: int = 0
const EXPOSED: int = 2

var _ok: bool = true
var _gs: Node
var _crystal: Node3D
var _whole: PackedFloat32Array
var _regrown: int = 0


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	# Restos de una prueba cortada: se leerían al arrancar.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	var settings: Node = root.get_node(^"Settings")
	settings.set(&"path", TEST_PATH)
	settings.set(&"crystal_regrow", false)
	_gs = root.get_node(^"GameState")
	_gs.call(&"reset")
	root.get_node(^"Events").connect(&"crystal_regrown", func() -> void: _regrown += 1)
	change_scene_to_file("res://main/main.tscn")
	for i: int in 240:
		await process_frame
	var game_menu: Node = current_scene.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(game_menu.call(&"is_open")):
		game_menu.call(&"_close")
	paused = false
	_crystal = current_scene.get_node(^"WorldView/WorldViewport/MotherCrystal")
	var volume: CrystalVolume = _crystal.get(&"volume")
	_whole = volume.sdf.duplicate()
	var prog: Progression = _gs.get(&"progression")
	prog.mana = 77
	prog.pylon_progress = 1234
	var chunks: Node = _crystal.get_node(^"Chunks")
	var triangles: int = chunks.call(&"triangle_count")
	var player: Node3D = current_scene.get_node(^"WorldView/WorldViewport/Player")
	var home: Vector3 = player.global_position

	# Apagado (de serie): lo roto se queda roto.
	_dig()
	await create_timer(6.0).timeout
	_check(_regrown == 0 and prog.essence < prog.total_essence, "apagado no regenera")

	# El botón, y a cerrar el menú.
	var menu: Control = current_scene.get_node(^"HUDLayer/Hud/DebugMenu")
	menu.call(&"open")
	var button: Button = menu.find_child("CrystalRegrow", true, false)
	button.pressed.emit()
	_check(button.button_pressed, "el botón queda marcado")
	menu.call(&"close")
	_check(await _wait_regrown(1, 9.0), "se regenera con el menú cerrado")
	_check_whole(volume, prog, "tras un golpe")
	await _wait_meshes(chunks)
	_check(
		VariantCast.to_int(chunks.call(&"triangle_count")) == triangles, "mallas como al empezar"
	)
	_check(player.global_position.distance_to(home) < 1.0, "al mago que está fuera no lo mueve")

	# Entero no hace nada; roto otra vez, vuelve a los 5 s y no antes.
	await create_timer(6.0).timeout
	_check(_regrown == 1, "entero no se regenera")
	prog.geodes[0] = 2
	_dig()
	player.global_position = Vector3(0.0, 20.0, 0.0)
	await create_timer(3.5).timeout
	_check(_regrown == 1, "a los 3,5 s aún no")
	_check(await _wait_regrown(2, 5.0), "y se regenera otra vez")
	_check_whole(volume, prog, "la segunda vez")
	_check(
		not volume.is_solid(_crystal.to_local(player.global_position + Vector3.UP)),
		"saca al mago de dentro"
	)

	# Hasta el Núcleo: se expone, se ve un rato y el cristal lo vuelve a tapar.
	var reveal: Node = _crystal.get_node(^"CoreReveal")
	for round_n: int in 2:
		get_first_node_in_group(&"ending_director").call(&"debug_core")
		var waited: float = 0.0
		while VariantCast.to_int(reveal.get(&"state")) != EXPOSED and waited < 40.0:
			await create_timer(0.1).timeout
			waited += 0.1
		_check(VariantCast.to_int(reveal.get(&"state")) == EXPOSED, "el Núcleo se expone")
		var before: int = _regrown
		_check(await _wait_regrown(before + 1, 15.0), "se regenera con el Núcleo expuesto")
		_check(VariantCast.to_int(reveal.get(&"state")) == HIDDEN, "el Núcleo queda dentro")
		_check_whole(volume, prog, "tras el Núcleo")
	await _wait_meshes(chunks)
	_check(VariantCast.to_int(chunks.call(&"triangle_count")) == triangles, "mallas enteras")
	_check(prog.mana == 77 and prog.pylon_progress == 1234, "maná y Pilón intactos")

	# Se guarda activado y se puede apagar.
	var cfg := ConfigFile.new()
	cfg.load(TEST_PATH)
	_check(VariantCast.to_bool(cfg.get_value("debug", "crystal_regrow", false)), "queda guardado")
	button.pressed.emit()
	_check(not button.button_pressed, "se apaga")
	var last: int = _regrown
	_dig()
	await create_timer(6.0).timeout
	_check(_regrown == last, "apagado otra vez, no regenera")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	print("crystal_regrow_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _dig() -> void:
	var surf: Dictionary = _crystal.call(&"surface_toward", Vector3(0.0, 20.0, 110.0))
	var removed: float = _crystal.call(&"dig", surf["position"], surf["normal"], 3000.0, true)
	_check(removed > 0.0, "el golpe rompe")


func _wait_regrown(count: int, limit: float) -> bool:
	var waited: float = 0.0
	while _regrown < count and waited < limit:
		await create_timer(0.1).timeout
		waited += 0.1
	return _regrown >= count


func _wait_meshes(chunks: Node) -> void:
	for i: int in 3000:
		if not VariantCast.to_bool(chunks.call(&"is_busy")):
			return
		await process_frame


func _check_whole(volume: CrystalVolume, prog: Progression, when: String) -> void:
	_check(volume.sdf == _whole, "volumen entero " + when)
	_check(prog.essence == prog.total_essence, "esencia entera " + when)
	_check(prog.geodes.is_empty() and prog.deepest_layer == 0, "geodas y capas " + when)


func _check(cond: bool, what: String) -> void:
	print("  ", "ok  " if cond else "MAL ", what)
	if not cond:
		_ok = false
