extends SceneTree
## Saltar no frena, ni andando ni corriendo. Mejoras de movimiento: sin ellas no hay doble salto;
## con Doble salto se sube más; con Levitación, manteniendo Espacio tras el doble salto se sigue
## subiendo y se gasta la carga, que se recarga al pisar suelo. Sin daño por caída. Paso veloz
## acelera la carrera; con Vuelo libre se va hacia donde se mira, se planea y no se sale del valle.
## godot --headless --path game --script res://tests/smoke/movement_smoke.gd

var _ok: bool = true


func _initialize() -> void:
	# Sin tocar la partida guardada del jugador y desde cero.
	root.get_node(^"SaveSystem").set(&"enabled", false)
	root.get_node(^"GameState").call(&"reset")
	change_scene_to_file("res://main/main.tscn")
	await process_frame
	await process_frame
	var main: Node = current_scene
	var player: CharacterBody3D = main.get_node(^"WorldView/WorldViewport/Player")
	var prog: RefCounted = root.get_node(^"GameState").get(&"progression")
	# Tras la pantalla de carga sale el título: se cierra para poder moverse.
	for i: int in 240:
		await process_frame
	var menu: Node = main.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	await process_frame
	var start := Vector3(0.0, 0.3, 97.0)
	# Sin mejoras: dos pulsaciones de Espacio = un solo salto.
	var peak: float = await _jump_test(player, start, 2, 1.6)
	_check(peak > 0.8 and peak < 2.4, "salto normal (%.2f m)" % peak)
	# Saltar no frena: ni corriendo ni andando.
	for run: bool in [true, false]:
		var speeds: Vector2 = await _moving_jump(player, start, run)
		_check(
			speeds.x > (7.5 if run else 4.0) and speeds.y > speeds.x - 0.2,
			(
				"%s, el salto mantiene la velocidad (%.2f -> %.2f m/s)"
				% ["corriendo" if run else "andando", speeds.x, speeds.y]
			)
		)
	var levels: Dictionary = prog.get(&"upgrade_levels")
	levels[&"double_jump"] = 1
	root.get_node(^"Events").emit_signal(&"upgrade_bought", &"double_jump", 1)
	await physics_frame
	var peak2: float = await _jump_test(player, start, 2, 1.6)
	_check(peak2 > peak + 0.8, "el doble salto sube más (%.2f m)" % peak2)
	levels[&"levitation"] = 2
	root.get_node(^"Events").emit_signal(&"upgrade_bought", &"levitation", 2)
	await physics_frame
	_check(
		VariantCast.to_float(player.get(&"levitation_max")) > 2.5,
		"levitación nivel 2 (%.1f s)" % VariantCast.to_float(player.get(&"levitation_max"))
	)
	var peak3: float = await _jump_test(player, start, 2, 4.0)
	_check(peak3 > peak2 + 3.0, "levitando se sigue subiendo (%.2f m)" % peak3)
	_check(VariantCast.to_float(player.call(&"fuel_ratio")) < 0.6, "y se gasta la carga")
	for i: int in 160:
		await physics_frame
	_check(VariantCast.to_float(player.call(&"fuel_ratio")) > 0.99, "en el suelo se recarga")
	# Impulso del cristal: un golpe al cristal en el aire devuelve carga.
	levels[&"crystal_impulse"] = 2
	player.global_position = start + Vector3(0.0, 20.0, 0.0)
	player.set(&"levitation_fuel", 0.5)
	await physics_frame
	var hit := SpellHit.new()
	var spark_tiers: Array = load("res://data/elements/spark.tres").get(&"tiers")
	hit.tier = spark_tiers[0]
	hit.position = player.global_position + Vector3(0, 0, -10)
	hit.normal = Vector3.BACK
	hit.damage = 1
	root.get_node(^"Events").emit_signal(&"spell_impacted", hit)
	_check(
		VariantCast.to_float(player.get(&"levitation_fuel")) > 0.9,
		"un golpe en el aire recarga levitación"
	)
	for i: int in 400:
		await physics_frame
		if player.is_on_floor():
			break
	_check(player.is_on_floor(), "cae 20 m y aterriza sin daño")
	_check(player.is_on_floor(), "aterriza sin problema (sin daño por caída)")
	await _swift_step(player, start, levels)
	await _free_flight(player, levels)
	print("movement_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


## Pone al mago en `start`, pulsa Espacio `taps` veces (la última se mantiene `hold` s) y devuelve
## la altura máxima alcanzada sobre el punto de partida.
func _jump_test(player: CharacterBody3D, start: Vector3, taps: int, hold: float) -> float:
	player.global_position = start
	player.velocity = Vector3.ZERO
	for i: int in 30:
		await physics_frame
	var y0: float = player.global_position.y
	var peak: float = 0.0
	for k: int in taps:
		Input.action_press(&"jump")
		var frames: int = 8 if k < taps - 1 else int(hold * 60.0)
		for i: int in frames:
			await physics_frame
			peak = maxf(peak, player.global_position.y - y0)
		Input.action_release(&"jump")
		for i: int in 18 if k < taps - 1 else 0:
			await physics_frame
			peak = maxf(peak, player.global_position.y - y0)
	for i: int in 200:
		await physics_frame
		peak = maxf(peak, player.global_position.y - y0)
		if player.is_on_floor() and i > 10:
			break
	return peak


## Avanza (corriendo si `run`), salta y devuelve la velocidad horizontal al despegar (x) y la
## mínima hasta un instante después de aterrizar (y).
func _moving_jump(player: CharacterBody3D, start: Vector3, run: bool) -> Vector2:
	player.global_position = start
	player.rotation.y = deg_to_rad(120.0)  # campo abierto: ni cristal, ni cabaña, ni Tragón
	player.velocity = Vector3.ZERO
	for i: int in 30:
		await physics_frame
	Input.action_press(&"move_forward")
	if run:
		Input.action_press(&"sprint")
	for i: int in 40:
		await physics_frame
	var before: float = Vector2(player.velocity.x, player.velocity.z).length()
	var slowest: float = before
	var flew: bool = false
	var grounded: int = 0
	Input.action_press(&"jump")
	for i: int in 180:
		await physics_frame
		slowest = minf(slowest, Vector2(player.velocity.x, player.velocity.z).length())
		if not player.is_on_floor():
			flew = true
			Input.action_release(&"jump")
		elif flew:
			grounded += 1
			if grounded > 10:
				break
	for action: StringName in [&"jump", &"move_forward", &"sprint"]:
		Input.action_release(action)
	player.rotation.y = 0.0
	_check(flew and grounded > 10, "despega y aterriza en marcha")
	return Vector2(before, slowest)


## Paso veloz al máximo: el doble de carrera, y saltar tampoco la frena.
func _swift_step(player: CharacterBody3D, start: Vector3, levels: Dictionary) -> void:
	levels[&"swift_step"] = 5
	root.get_node(^"Events").emit_signal(&"upgrade_bought", &"swift_step", 5)
	var speeds: Vector2 = await _moving_jump(player, start, true)
	_check(
		speeds.x > 15.5 and speeds.y > speeds.x - 0.2,
		"Paso veloz dobla la carrera (%.2f -> %.2f m/s)" % [speeds.x, speeds.y]
	)
	levels[&"swift_step"] = 0


func _free_flight(player: CharacterBody3D, levels: Dictionary) -> void:
	levels[&"free_flight"] = 1
	levels[&"levitation"] = 6
	root.get_node(^"Events").emit_signal(&"upgrade_bought", &"free_flight", 1)
	var head: Node3D = player.get_node(^"Head")
	# Lejos del cristal, mirando 30 grados hacia arriba.
	player.global_position = Vector3(0.0, 60.0, 150.0)
	player.rotation.y = deg_to_rad(90.0)
	head.rotation.x = deg_to_rad(30.0)
	player.velocity = Vector3.ZERO
	await _ticks(2)  # aún contaba como en el suelo
	player.set(&"_double_jumped", true)
	player.set(&"levitation_fuel", player.get(&"levitation_max"))
	var from: Vector3 = player.global_position
	Input.action_press(&"jump")
	Input.action_press(&"move_forward")
	await _ticks(90)
	var way: Vector3 = player.global_position - from
	_check(
		way.length() > 10.0 and rad_to_deg(way.angle_to(Vector3(-0.866, 0.5, 0.0))) < 6.0,
		"se vuela hacia donde se mira (%s)" % way
	)
	Input.action_release(&"jump")
	Input.action_release(&"move_forward")
	player.set(&"levitation_fuel", 1.0)
	await _ticks(90)
	_check(player.velocity.y >= -5.01 and player.velocity.y < -4.0, "al soltar, planea")
	_check(VariantCast.to_float(player.get(&"levitation_fuel")) > 3.0, "y la carga vuelve")
	player.set(&"levitation_fuel", player.get(&"levitation_max"))
	# Contra el borde del valle y el techo del cielo.
	player.global_position = Vector3(-WorldLayout.VALLEY_LIMIT + 3.0, 60.0, 150.0)
	Input.action_press(&"jump")
	Input.action_press(&"move_forward")
	await _ticks(90)
	_check(player.global_position.x >= -WorldLayout.VALLEY_LIMIT, "no se sale del valle")
	Input.action_release(&"move_forward")
	player.global_position.y = WorldLayout.SKY_LIMIT - 3.0
	await _ticks(90)
	_check(player.global_position.y < WorldLayout.SKY_LIMIT + 1.0, "ni se va al espacio")
	# Pegado al suelo y mirando al frente sigue volando; mirando abajo, aterriza.
	head.rotation.x = 0.0
	player.global_position = Vector3(0.0, Valley.ground_height(0.0, 97.0) + 1.0, 97.0)
	player.rotation.y = deg_to_rad(120.0)
	Input.action_press(&"move_forward")
	await _ticks(30)
	_check(VariantCast.to_bool(player.get(&"levitating")), "roza el suelo sin dejar de volar")
	head.rotation.x = deg_to_rad(-50.0)
	await _ticks(60)
	_check(player.is_on_floor() and not player.get(&"levitating"), "mirando abajo, aterriza")
	Input.action_release(&"jump")
	Input.action_release(&"move_forward")
	player.rotation.y = 0.0


func _ticks(n: int) -> void:
	for i: int in n:
		await physics_frame


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)
	else:
		print("  ok: ", what)
