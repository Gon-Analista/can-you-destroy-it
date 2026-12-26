extends SceneTree
## DOOM, el hechizo que no hay que usar:
## - sin el Núcleo roto no hay pergamino, ni hueco en la barra, ni hechizo;
## - en una partida terminada el pergamino espera; cogerlo enseña DOOM (y se guarda);
## - soltar la R antes de tiempo no hace nada; mantenerla lo lanza;
## - acaba eligiendo renacer o cerrar el juego; renacer abre el Altar, sin VOLVER, y olvida DOOM.
## godot --headless --path game --fixed-fps 30 --script res://tests/smoke/doom_smoke.gd

var _ok: bool = true


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"reset")
	change_scene_to_file("res://main/main.tscn")
	await _settle()
	await _locked()
	var prog: Progression = gs.get(&"progression")
	prog.essence = 0
	prog.game_complete = true
	prog.ending_seen = true
	reload_current_scene()
	await _settle()
	await _learn(prog)
	await _hold()
	await _spoken()
	await _cast(prog)
	gs.call(&"reset")
	print("doom_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _settle() -> void:
	await _frames(240)
	var menu: Node = current_scene.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	paused = false
	# Sin ventana no se puede atrapar el ratón: se juega con el ratón libre.
	(load("res://ui/free_mouse.gd") as GDScript).set(&"active", true)


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _director() -> Node:
	return current_scene.get_node(^"EndingDirector")


func _doom() -> Node:
	return _director().call(&"doom")


func _state() -> int:
	return VariantCast.to_int(_doom().get(&"state"))


func _locked() -> void:
	var scroll: Node3D = _director().call(&"scroll")
	_check(not scroll.visible, "con el Núcleo entero no hay pergamino")
	_check(not VariantCast.to_bool(_doom().call(&"is_known")), "ni se sabe DOOM")
	Input.action_press(&"cast_doom")
	await _frames(100)
	_check(_state() == 0, "la R no hace nada")
	_doom().call(&"speak")
	await _frames(3)
	_check(_state() == 0, "ni decirlo")
	Input.action_release(&"cast_doom")


func _learn(prog: Progression) -> void:
	var scroll: Node3D = _director().call(&"scroll")
	_check(VariantCast.to_bool(scroll.call(&"is_waiting")), "terminada: el pergamino espera")
	var player: Node3D = current_scene.get_node(^"WorldView/WorldViewport/Player")
	player.global_position = scroll.global_position + Vector3(0.0, 0.0, 1.5)
	_check(VariantCast.to_bool(scroll.call(&"player_in_range")), "a mano")
	scroll.call(&"take")
	_check(VariantCast.to_bool(_doom().call(&"is_known")), "cogerlo enseña DOOM")
	_check(not scroll.visible, "y el pergamino se va")
	var back := Progression.new(prog.total_essence)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(prog.to_dict()))
	back.load_dict(saved)
	_check(back.times(&"doom") > 0, "se guarda")
	await _frames(2)


func _hold() -> void:
	Input.action_press(&"cast_doom")
	await _frames(30)
	_check(_state() == 1, "mantener la R avisa")
	_check(VariantCast.to_float(_doom().call(&"hold_ratio")) > 0.2, "y va llenando")
	Input.action_release(&"cast_doom")
	await _frames(3)
	_check(_state() == 0, "soltarla a tiempo no hace nada")
	_check(VariantCast.to_float(_doom().call(&"hold_ratio")) == 0.0, "y se vacía")


## Dicho en voz alta: una vez avisa y se pasa solo; repetirlo es lo que lo lanza.
func _spoken() -> void:
	_doom().call(&"speak")
	await _frames(100)
	_check(_state() == 1, "decirlo una vez avisa")
	_check(VariantCast.to_float(_doom().call(&"hold_ratio")) < 0.7, "pero no llega a llenar")
	await _frames(100)
	_check(_state() == 0, "y si no se repite, no pasa nada")


func _cast(prog: Progression) -> void:
	var casts: int = prog.spells_cast
	if OS.get_cmdline_user_args().has("--spoken"):
		_doom().call(&"speak")
		await _frames(30)
		_doom().call(&"speak")
		_check(_state() == 2, "dicho dos veces, se acaba todo")
	else:
		Input.action_press(&"cast_doom")
		await _frames(85)
		Input.action_release(&"cast_doom")
		_check(_state() == 2, "mantenida hasta el final, se acaba todo")
	_check(prog.spells_cast == casts + 1, "cuenta como hechizo")
	var world: SubViewport = current_scene.get_node(^"WorldView/WorldViewport")
	var overlay: Node = _doom().call(&"overlay")
	await _frames(30 * 7)
	_check(not world.disable_3d, "se conjura en el valle")
	await _frames(30 * 3)
	_check(world.disable_3d, "el planeta desde el espacio: el valle ya no se dibuja")
	var altar: Node = current_scene.get_node(^"HUDLayer/Hud/RebirthAltar")
	_check(not VariantCast.to_bool(altar.call(&"is_open")), "el altar todavía no")
	await _frames(30 * 24)
	_check(_state() == 2, "el agujero todavía te traga")
	await _frames(30 * 3)
	_check(_state() == 3, "y al final se elige")
	_check(not VariantCast.to_bool(altar.call(&"is_open")), "renacer no se abre solo")
	overlay.call(&"_reborn")
	_check(VariantCast.to_bool(altar.call(&"is_open")), "RENACER abre el Altar del Renacer")
	altar.call(&"cancel")
	_check(VariantCast.to_bool(altar.call(&"is_open")), "y no se puede volver")
	altar.call(&"confirm")
	for i: int in 60:
		await _frames(30)
		if is_instance_valid(altar) or current_scene == null:
			continue
		if current_scene.get_node_or_null(^"EndingDirector") != null:
			break
	_check(
		not prog.game_complete or root.get_node(^"GameState").get(&"progression") != prog, "renace"
	)
	_check(not VariantCast.to_bool(_doom().call(&"is_known")), "y DOOM se olvida")
	_check(
		not (current_scene.get_node(^"WorldView/WorldViewport") as SubViewport).disable_3d,
		"con el valle entero otra vez"
	)


func _check(cond: bool, what: String) -> void:
	print("  ", "ok   " if cond else "FALLO", " ", what)
	if not cond:
		_ok = false
