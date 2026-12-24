extends SceneTree
## El cielo del Grimorio con el ratón: señalar una estrella enseña su ficha, un clic en ella (o en
## INSCRIBIR) la compra, la fila de abajo gira el cielo, Tab abre y cierra, y el valle deja de
## dibujarse mientras el cielo lo tapa.
## Necesita ventana (el modo headless no reparte clics a la interfaz):
## xvfb-run godot --path game --script res://tests/smoke/grimoire_click_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var gs: Node = root.get_node(^"GameState")
	gs.set(&"progression", Progression.new(1_000_000))
	var prog: Progression = gs.get(&"progression")
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 160:
		await process_frame
	prog.deliver(500)
	var g: Control = main.get_node(^"HUDLayer/Hud/Grimoire")
	var world: SubViewport = main.get_node(^"WorldView/WorldViewport")
	var player: Node = get_first_node_in_group(&"player")
	var head: Node3D = player.get(&"_head")
	var pitch: float = head.rotation.x
	_key(KEY_TAB)
	await process_frame
	_check(VariantCast.to_bool(g.get(&"is_open")), "Tab abre el cielo lejos del atril")
	await _until(
		func() -> bool: return is_equal_approx(VariantCast.to_float(g.get(&"_open_t")), 1.0)
	)
	await create_timer(0.3).timeout
	_check(g.size == root.get_visible_rect().size, "el Grimorio ocupa toda la pantalla")
	_check(head.rotation.x > 1.0, "el mago levanta la cabeza (%.2f)" % head.rotation.x)
	_check(
		world.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"con el cielo delante el valle no se dibuja"
	)
	# De coordenadas del juego (640x360) a las de la ventana.
	var scale: Vector2 = Vector2(root.size) / root.get_visible_rect().size
	g.call(&"select", 0)
	await _settle(g)
	var button: Rect2 = g.call(&"_button_rect")
	_click(button.get_center() * scale)
	await process_frame
	_check(prog.get_level(&"bag") == 1, "clic en INSCRIBIR compra")
	# Señalar otra estrella enseña su ficha; un clic en ella la compra.
	var gears: int = _index_of(gs, &"gears")
	var spot: Vector2 = _spot(g, gears)
	_move(spot * scale)
	await process_frame
	var shown: UpgradeNode = g.call(&"selected_node")
	_check(shown.id == &"gears", "señalar una estrella saca su ficha")
	_click(spot * scale)
	await process_frame
	_check(prog.get_level(&"gears") == 1, "clic en la estrella la inscribe")
	var nav: Rect2 = g.call(&"_nav_rect", 1)
	_click(nav.get_center() * scale)
	await process_frame
	_check(VariantCast.to_int(g.get(&"_page")) == 1, "clic en la fila de abajo gira el cielo")
	await _settle(g)
	# El tronco: cada compra enciende una estrella y pasa a la siguiente.
	g.call(&"select", _index_of(gs, &"spark_power"))
	var before: int = VariantCast.to_int(g.get(&"_star"))
	g.call(&"try_buy")
	_check(prog.get_level(&"spark_power") == 1, "se inscribe el primer nivel de Potencia")
	_check(VariantCast.to_int(g.get(&"_star")) == before + 1, "y se pasa a la estrella siguiente")
	_key(KEY_TAB)
	await _until(func() -> bool: return not VariantCast.to_bool(g.get(&"is_open")))
	await create_timer(0.3).timeout
	_check(not g.visible, "Tab cierra el cielo")
	_check(absf(head.rotation.x - pitch) < 0.02, "el mago vuelve a mirar donde miraba")
	_check(
		world.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"y el valle vuelve a dibujarse"
	)
	print("grimoire_click_smoke: %s" % ("OK" if _failures == 0 else "%d fallos" % _failures))
	quit(1 if _failures > 0 else 0)


func _index_of(gs: Node, id: StringName) -> int:
	var ups: Array[UpgradeNode] = gs.get(&"UPGRADES")
	for i: int in ups.size():
		if ups[i].id == id:
			return i
	return -1


func _spot(g: Control, index: int) -> Vector2:
	var sky: Control = g.get(&"_sky")
	return sky.call(&"screen_of", g.call(&"_star_of", index))


func _settle(g: Control) -> void:
	var sky: Control = g.get(&"_sky")
	await _until(func() -> bool: return VariantCast.to_float(sky.call(&"turning")) < 0.05)


## Espera a `done` como mucho 12 segundos.
func _until(done: Callable) -> void:
	var limit: int = Time.get_ticks_msec() + 12000
	while not VariantCast.to_bool(done.call()) and Time.get_ticks_msec() < limit:
		await process_frame


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		root.push_input(ev)


func _click(pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev)


func _move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	root.push_input(ev)


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures += 1
		printerr("FALLO: " + label)
