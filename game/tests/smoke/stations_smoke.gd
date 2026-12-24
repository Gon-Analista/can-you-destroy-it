extends SceneTree
## Estaciones: se sube andando al suelo del Santuario (no se atraviesa) y el atril es sólido;
## el Tragón abre la boca al acercarse y come con un toque de F, sin mirarlo y por cualquier lado.
## No toca la partida guardada.
## godot --headless --path game --script res://tests/smoke/stations_smoke.gd

const PLAYER_PATH: NodePath = ^"WorldView/WorldViewport/Player"
const SANCTUM_PATH: NodePath = ^"WorldView/WorldViewport/Sanctum"

var _ok: bool = true


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	root.get_node(^"GameState").call(&"reset")
	change_scene_to_file("res://main/main.tscn")
	await process_frame
	await process_frame
	var main: Node = current_scene
	for i: int in 240:
		await process_frame
	var menu: Node = main.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	await process_frame
	var player: CharacterBody3D = main.get_node(PLAYER_PATH)
	var sanctum: Node3D = main.get_node(SANCTUM_PATH)
	await _walk_into_sanctum(main, player, sanctum)
	await _feed_glutton(main)
	print("stations_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _walk_into_sanctum(main: Node, player: CharacterBody3D, sanctum: Node3D) -> void:
	var center: Vector3 = sanctum.global_position
	var floor_y: float = center.y + VariantCast.to_float(sanctum.get(&"FLOOR_TOP"))
	# Desde fuera, por el lado abierto (el que mira al cristal), andando hacia el atril.
	var out: Vector3 = Vector3(-center.x, 0.0, -center.z).normalized()
	var start: Vector3 = center + out * 8.0
	start.y = Valley.ground_height(start.x, start.z) + 0.2
	main.call(&"debug_teleport", start, center + Vector3.UP * 1.6)
	for i: int in 10:
		await physics_frame
	Input.action_press(&"move_forward")
	var min_d: float = INF
	var y_at_min: float = 0.0
	for i: int in 240:
		await physics_frame
		var flat: Vector3 = player.global_position - center
		flat.y = 0.0
		if flat.length() < min_d:
			min_d = flat.length()
			y_at_min = player.global_position.y
	Input.action_release(&"move_forward")
	for i: int in 20:
		await physics_frame
	_check(min_d > 0.3, "el atril para al jugador (llega a %.2f m del centro)" % min_d)
	_check(min_d < 1.2, "se llega hasta el atril (%.2f m)" % min_d)
	_check(
		absf(y_at_min - floor_y) < 0.08,
		"de pie sobre el suelo del templete (%.2f, suelo %.2f)" % [y_at_min, floor_y]
	)
	_check(player.is_on_floor(), "en el suelo, no cayendo")


func _feed_glutton(main: Node) -> void:
	var glutton: Node3D = main.get_tree().get_first_node_in_group(&"crystal_glutton")
	_check(glutton != null, "hay Tragón")
	if glutton == null:
		return
	var body: Node3D = glutton.get_node(^"Body")
	var brain: GDScript = glutton.get_script()
	var prog: Progression = root.get_node(^"GameState").get(&"progression")
	var front: Vector3 = -glutton.global_basis.z
	# De lejos tiene la boca cerrada; al llegar la abre, aunque no se traiga nada.
	_stand(main, glutton.global_position + front * 20.0, glutton.global_position)
	await _wait_sec(main, 3.5)
	_check(VariantCast.to_float(body.get(&"mouth_open")) < 0.01, "de lejos, la boca cerrada")
	_stand(main, glutton.global_position + front * 7.5, glutton.global_position)
	await _wait_sec(main, 0.4)
	_check(VariantCast.to_float(body.get(&"mouth_open")) > 0.2, "al acercarte abre la boca")
	# Es sólido: andando contra él no se atraviesa.
	var player: CharacterBody3D = main.get_node(PLAYER_PATH)
	Input.action_press(&"move_forward")
	await _wait_sec(main, 2.0)
	Input.action_release(&"move_forward")
	var gap: Vector3 = player.global_position - glutton.global_position
	gap.y = 0.0
	_check(gap.length() > 1.9 and gap.length() < 3.0, "es sólido (a %.1f m)" % gap.length())
	# De espaldas a él y por cualquier lado, un toque de F basta.
	brain.set(&"demo_input", true)
	for side: float in [0.0, 80.0, -80.0]:
		for id: StringName in [&"splinter", &"boulder"]:
			prog.collect_shard(id)
		var dir: Vector3 = front.rotated(Vector3.UP, deg_to_rad(side))
		var stand: Vector3 = glutton.global_position + dir * 5.0
		_stand(main, stand, stand + dir * 10.0)
		await _wait_sec(main, 0.2)
		Input.action_press(&"interact")
		await process_frame
		await process_frame
		Input.action_release(&"interact")
		await _wait_sec(main, 0.6)
		_check(prog.bag_count() == 0, "come sin que lo mires (a %.0f grados)" % side)
	brain.set(&"demo_input", false)
	# El pedrusco se ve con el mismo tamaño dentro de la panza que en el suelo.
	var biggest: float = 0.0
	for m: Node in glutton.get_children():
		var mi := m as MeshInstance3D
		if mi and mi.visible and mi.name.begins_with("Morsel"):
			biggest = maxf(biggest, mi.scale.x)
	_check(biggest > 0.95, "los cristales no encogen al comérselos (escala %.2f)" % biggest)
	await _wait_sec(main, 4.0)
	_check(not VariantCast.to_bool(glutton.call(&"is_busy")), "y lo digiere todo")


func _stand(main: Node, at: Vector3, look: Vector3) -> void:
	at.y = Valley.ground_height(at.x, at.z) + 0.2
	main.call(&"debug_teleport", at, look + Vector3.UP * 1.6)


func _wait_sec(main: Node, sec: float) -> void:
	var t: float = 0.0
	while t < sec:
		await process_frame
		t += main.get_process_delta_time()


func _check(cond: bool, what: String) -> void:
	print(("  ok  " if cond else "  FALLO  ") + what)
	if not cond:
		_ok = false
