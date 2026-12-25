extends SceneTree
## El bucle completo (GDD 2): la bolsa tiene tope, al acercarte al Pilón se vacía y sube el maná,
## en el Grimorio se compra y la mejora cambia el hechizo.
## godot --headless --path game --script res://tests/smoke/loop_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	# Primero que los autoloads terminen de arrancar (SaveSystem carga la partida guardada).
	await process_frame
	# Los autoloads no existen al compilar un script de --script: se buscan en el árbol y las
	# clases que los usan se tratan sin tipo.
	var gs: Node = root.get_node(^"GameState")
	var events: Node = root.get_node(^"Events")
	var prog: Progression = gs.get(&"progression")
	var state_before: Dictionary = prog.to_dict()
	gs.set(&"progression", Progression.new(1_000_000))
	prog = gs.get(&"progression")
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 20:
		await process_frame
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var pylon: Node3D = main.get_node(^"WorldView/WorldViewport/ManaPylon")
	var splinter: ShardType = load("res://data/shards/splinter.tres")
	var full_events: Array[int] = [0]
	events.connect(&"bag_full", func() -> void: full_events[0] += 1)

	# La bolsa del principio (15, data/upgrades/bag.tres): el siguiente no cabe.
	var cap: int = gs.call(&"bag_capacity")
	_check(cap == 15, "al empezar caben 15")
	for k: int in cap:
		_check(
			VariantCast.to_bool(gs.call(&"collect_shard", splinter, Vector3.ZERO)),
			"cabe el %d" % (k + 1)
		)
	_check(
		not VariantCast.to_bool(gs.call(&"collect_shard", splinter, Vector3.ZERO)),
		"el siguiente no cabe"
	)
	_check(full_events[0] == 1, "avisa de bolsa llena")

	# Junto al Tragón basta un toque de F, mirando a otro lado, para que se lo coma todo; el maná
	# llega al Pilón por el tubo. (La bolsa ya va llena de antes.)
	var glutton: Node3D = pylon.call(&"glutton")
	var brain: GDScript = glutton.get_script()
	brain.set(&"demo_input", true)
	player.global_position = glutton.global_position + Vector3(3.6, 0.3, 0.0)
	await process_frame
	_check(prog.bag_count() == cap, "sin tocar F no se lleva nada")
	Input.action_press(&"interact")
	await process_frame
	await process_frame
	Input.action_release(&"interact")
	var t: float = 0.0
	var emptied_at: float = -1.0
	var first_mana_at: float = -1.0
	while t < 10.0:
		await process_frame
		t += main.get_process_delta_time()
		if emptied_at < 0.0 and prog.bag_count() == 0:
			emptied_at = t
		if first_mana_at < 0.0 and prog.mana > 0:
			first_mana_at = t
		if emptied_at >= 0.0 and not VariantCast.to_bool(glutton.call(&"is_busy")):
			break
	brain.set(&"demo_input", false)
	_check(
		emptied_at >= 0.0 and emptied_at < 2.0, "un toque de F vacía la bolsa (%.1f s)" % emptied_at
	)
	_check(
		first_mana_at >= 0.0 and first_mana_at < 3.0,
		"el primer maná llega enseguida (%.1f s)" % first_mana_at
	)
	_check(VariantCast.to_int(glutton.call(&"queued_count")) == 0, "el Tragón lo digiere todo")
	# El eructo, tan fuerte como lo que ha comido.
	var before: float = -1.0
	for weight: float in [5.0, 15.0, 50.0, 260.0]:
		var burp: float = brain.call(&"burp_power", weight)
		_check(burp > before + 0.1, "con %d eructa más fuerte (%.2f)" % [weight, burp])
		before = burp
	_check(before >= 0.99, "con la bolsa grande llena, a tope")
	_check(
		prog.mana == cap and prog.pylon_progress == cap,
		"cada astilla comida da 1 de maná y de Pilón (%d)" % prog.mana
	)

	# Lejos del Pilón no se entrega.
	prog.collect_shard(&"splinter")
	player.global_position = Vector3(0, 0.3, 57.5)
	await create_timer(1.0).timeout
	_check(prog.bag_count() == 1, "lejos del Tragón la bolsa no se toca")

	# Comprar Potencia cambia la Chispa (nivel y aspecto de la llama).
	prog.deliver(100)
	var power: UpgradeNode = load("res://data/upgrades/spark_power.tres")
	var caster: Node = player.call(&"get_caster")
	_check(VariantCast.to_int(caster.get(&"tier_index")) == 0, "se empieza con la Chispa")
	_check(VariantCast.to_bool(gs.call(&"buy_upgrade", power)), "se compra la Potencia")
	await process_frame
	_check(
		VariantCast.to_int(caster.get(&"tier_index")) == 1, "la Potencia sube el nivel de la Chispa"
	)

	# El Grimorio inscribe en cualquier sitio; con el ajuste apagado, sólo junto al atril.
	var grimoire: Node = main.get_node(^"HUDLayer/Hud/Grimoire")
	events.emit_signal(&"grimoire_requested", false)
	grimoire.call(&"select", 0)
	grimoire.set(&"buy_anywhere", false)
	grimoire.call(&"try_buy")
	_check(prog.get_level(&"bag") == 0, "con la compra atada al atril, lejos no se inscribe")
	grimoire.set(&"buy_anywhere", true)
	grimoire.call(&"try_buy")
	_check(prog.get_level(&"bag") == 1, "mirando al cielo se inscribe en cualquier sitio")
	_check(VariantCast.to_bool(gs.call(&"bag_capacity") == 30), "la bolsa sube a 30")
	var power_cost: int = power.cost_for_level(0)
	_check(power_cost == 3, "la primera mejora (Potencia) cuesta 3 (GDD 8.1 y tutorial)")

	grimoire.call(&"close")
	# Saltar: con el jugador en el suelo, Espacio lo levanta y vuelve a caer.
	player.global_position = Vector3(0, 0.5, 57.5)
	await create_timer(0.8).timeout
	var y0: float = player.global_position.y
	Input.action_press(&"jump")
	await physics_frame
	await physics_frame
	Input.action_release(&"jump")
	await create_timer(0.25).timeout
	_check(player.global_position.y > y0 + 0.4, "Espacio salta")
	await create_timer(1.2).timeout
	_check(absf(player.global_position.y - y0) < 0.2, "y vuelve al suelo")

	gs.set(&"progression", Progression.new(1_000_000))
	var restored: Progression = gs.get(&"progression")
	restored.load_dict(state_before)
	root.get_node(^"SaveSystem").call(&"save_game")
	print("loop_smoke: %s" % ("OK" if _failures == 0 else "%d fallos" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures += 1
		printerr("FALLO: " + label)
