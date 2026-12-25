extends SceneTree
## HUD: la barra de hechizos tiene un hueco por hechizo conocido, la recarga de cada mano va por su
## cuenta, pulsar antes de tiempo avisa, la barra del Pilón sólo sale cuando importa y los iconos
## de las estaciones, sólo de lejos. No toca la partida guardada.
## godot --headless --path game --script res://tests/smoke/hud_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var state: Node = root.get_node(^"GameState")
	state.call(&"reset")
	var events: Node = root.get_node(^"Events")
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 240:
		await process_frame
	var hud: Control = main.get_node(^"HUDLayer/Hud")
	hud.call(&"set_intro", false)
	(hud.get_node(^"GameMenu") as Node).call(&"_close")
	var bar: Control = hud.get(&"_spell_bar")
	var caster: Node = main.get_node(^"WorldView/WorldViewport/Player").call(&"get_caster")
	var prog: Progression = state.get(&"progression")
	caster.set_process_unhandled_input(false)

	# Recarga: cada mano la suya, y avisa si se pulsa antes de tiempo.
	var denied: Array[StringName] = []
	events.connect(&"cast_denied", func(a: StringName) -> void: denied.append(a))
	caster.call(&"try_cast", 0)
	_check(_left(caster, 0) > 0.5, "la mano que lanza recarga")
	_check(_left(caster, 1) == 0.0, "la otra sigue lista")
	_check(denied.is_empty(), "lanzar con la mano lista no se queja")
	caster.call(&"try_cast", 0)
	_check(denied == [&"cast_left"], "pulsar antes de tiempo avisa de esa mano")
	await _wait(_left(caster, 0) + 0.2)
	_check(_left(caster, 0) == 0.0, "al acabar, está lista")

	# Un hueco por mano; con las Artes aprendidas, uno más por cada una.
	_check(_slots(bar) == 2, "al empezar, sólo las dos manos (%d huecos)" % _slots(bar))
	prog.upgrade_levels[&"art_solar_forge"] = 1
	prog.upgrade_levels[&"art_dimensional_cut"] = 1
	_check(_slots(bar) == 4, "con dos Artes, cuatro huecos (%d)" % _slots(bar))

	# Lejos del Pilón no hay barra; al entregar sale; las estaciones, iconos sólo de lejos.
	var glutton: Node3D = get_first_node_in_group(&"crystal_glutton")
	var g: Vector3 = glutton.global_position
	var out: Vector3 = (g * Vector3(1, 0, 1)).normalized()
	var loop: Node = hud.get(&"_loop")
	var pylon_bar: Control = loop.get(&"_pylon_bar")
	var stations: Node = loop.get(&"stations")
	_stand(main, g + out * 60.0, g)
	await _wait(1.0)
	_check(not pylon_bar.visible, "lejos del Pilón, sin su barra")
	_check(_icons(stations) > 0, "lejos, las estaciones llevan icono")
	events.emit_signal(&"shard_delivered", 5)
	await _wait(0.5)
	_check(pylon_bar.visible, "al entregar sale la barra del Pilón")
	_stand(main, g + out * 9.0, g)
	await _wait(1.0)
	_check(pylon_bar.visible, "y a su lado también")
	_check(_icons(stations) == 0, "de cerca, sin iconos")

	print("hud_smoke: %s" % ("OK" if _failures == 0 else "%d fallos" % _failures))
	quit(1 if _failures > 0 else 0)


func _left(caster: Node, side: int) -> float:
	return VariantCast.to_float(caster.call(&"cooldown_left", side))


## Sin ventana no se dibuja: se pide el dibujo a mano para que coloque los huecos.
func _slots(bar: Control) -> int:
	bar.call(&"layout")
	var rects: Dictionary = bar.get(&"rects")
	return rects.size()


func _icons(stations: Node) -> int:
	var shown: Array = stations.get(&"_shown")
	return shown.size()


func _stand(main: Node, at: Vector3, look: Vector3) -> void:
	at.y = Valley.ground_height(at.x, at.z) + 0.2
	main.call(&"debug_teleport", at, look + Vector3.UP * 2.0)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(cond: bool, label: String) -> void:
	print(("  ok  " if cond else "  MAL ") + label)
	if not cond:
		_failures += 1
