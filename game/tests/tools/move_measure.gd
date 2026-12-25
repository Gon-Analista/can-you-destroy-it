extends SceneTree
## Mide el movimiento con todas las mejoras compradas: carrera en llano, subida volando, travesía
## por encima del cristal y avance a pie por un cristal lleno de cráteres.
## godot --headless --path game --fixed-fps 60 --script res://tests/tools/move_measure.gd

var _player: CharacterBody3D
var _levels: Dictionary


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	root.get_node(^"GameState").call(&"reset")
	_run()


func _run() -> void:
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(260)
	var menu: Node = main.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	_player = main.get_node(^"WorldView/WorldViewport/Player")
	var state: Node = root.get_node(^"GameState")
	_levels = (state.get(&"progression") as Object).get(&"upgrade_levels")
	for n: UpgradeNode in state.get(&"UPGRADES"):
		if n.element == &"":
			_levels[n.id] = n.get_max_level()
	root.get_node(^"Events").emit_signal(&"upgrade_bought", &"", 0)
	await _flat()
	await _climb()
	await _cross()
	await _craters()
	quit(0)


func _flat() -> void:
	await _place(Vector3(0.0, 0.3, 97.0), 120.0)
	var a: Vector3 = _player.global_position
	_keys([&"move_forward", &"sprint"], true)
	await _wait(180)
	print("llano, 3 s corriendo: %.1f m" % a.distance_to(_player.global_position))
	_keys([&"move_forward", &"sprint"], false)


## Vuela hacia arriba, de cara al cristal, hasta agotar la carga.
func _climb() -> void:
	await _place(Vector3(0.0, 0.3, 97.0), 0.0)
	var y0: float = _player.global_position.y
	await _take_off()
	var peak: float = 0.0
	var at: float = 0.0
	for i: int in 2400:
		await physics_frame
		var h: float = _player.global_position.y - y0
		if h > peak:
			peak = h
			at = float(i) / 60.0
		if h >= 205.0 or VariantCast.to_float(_player.get(&"levitation_fuel")) <= 0.0:
			break
	print("subida: %.0f m en %.1f s (el cristal mide 210)" % [peak, at])
	_keys([&"jump"], false)


## Del claro al otro lado del cristal, volando en línea recta con todo pulsado.
func _cross() -> void:
	await _place(Vector3(95.0, 0.3, 97.0), 0.0)
	await _take_off()
	_keys([&"move_forward", &"sprint"], true)
	var z0: float = _player.global_position.z
	var sec: float = 0.0
	for i: int in 2400:
		await physics_frame
		sec = float(i) / 60.0
		if _player.global_position.z < z0 - 190.0 or (i > 60 and _player.is_on_floor()):
			break
	print("travesía volando: %.0f m en %.1f s" % [z0 - _player.global_position.z, sec])
	_keys([&"jump", &"move_forward", &"sprint"], false)


## Corre hacia dentro del cristal por un campo de cráteres.
func _craters() -> void:
	seed(5)
	var crystal: Node3D = get_first_node_in_group(&"mother_crystal")
	var space: PhysicsDirectSpaceState3D = crystal.get_world_3d().direct_space_state
	for i: int in 150:
		var from := Vector3(randf_range(-9.0, 9.0), randf_range(1.0, 14.0), 95.0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, -90), 1 << 1)
		var r: Dictionary = space.intersect_ray(q)
		if r.is_empty():
			continue
		crystal.call(&"dig", r["position"], r["normal"], 60.0, false)
		if i % 6 == 0:
			await _wait(2)
	await _wait(120)
	for x: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		await _place(Vector3(x, 0.5, 95.0), 0.0)
		var z0: float = _player.global_position.z
		_keys([&"move_forward", &"sprint"], true)
		var stuck: int = 0
		var last: Vector3 = _player.global_position
		var blocked: String = "?"
		for i: int in 360:
			await physics_frame
			if last.distance_to(_player.global_position) < 0.02:
				stuck += 1
				if _player.get_slide_collision_count() > 0:
					var n: Vector3 = _player.get_slide_collision(0).get_normal()
					blocked = "%.0f°" % rad_to_deg(n.angle_to(Vector3.UP))
			last = _player.global_position
		print(
			(
				"cráteres x=%.0f: %.1f m en 6 s, %.1f s parado (pared %s), en %s"
				% [x, z0 - last.z, stuck / 60.0, blocked, last]
			)
		)
		_keys([&"move_forward", &"sprint"], false)


func _take_off() -> void:
	_keys([&"jump"], true)
	await _wait(8)
	_keys([&"jump"], false)
	await _wait(12)
	_keys([&"jump"], true)


func _place(at: Vector3, yaw_deg: float) -> void:
	at.y += Valley.ground_height(at.x, at.z)
	_player.global_position = at
	_player.rotation.y = deg_to_rad(yaw_deg)
	_player.velocity = Vector3.ZERO
	for i: int in 120:
		await physics_frame


func _keys(actions: Array[StringName], down: bool) -> void:
	for a: StringName in actions:
		if down:
			Input.action_press(a)
		else:
			Input.action_release(a)


func _wait(frames: int) -> void:
	for i: int in frames:
		await physics_frame
