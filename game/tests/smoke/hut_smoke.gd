extends SceneTree
## La casucha: los muebles y trastos chocan (dentro y fuera), sus colliders cubren el modelo de
## Blender, el caldero no toca la cama y se sale andando por la puerta.
## godot --headless --path game --script res://tests/smoke/hut_smoke.gd

## Lo que puede sobresalir el modelo de su collider sin que la cámara lo toque (m).
const MARGIN: float = 0.08

var _ok: bool = true
var _hut: Node3D
var _player: CharacterBody3D


func _initialize() -> void:
	# Sin tocar la partida guardada del jugador y desde cero.
	root.get_node(^"SaveSystem").set(&"enabled", false)
	root.get_node(^"GameState").call(&"reset")
	change_scene_to_file("res://main/main.tscn")
	await process_frame
	await process_frame
	var main: Node = current_scene
	_player = main.get_node(^"WorldView/WorldViewport/Player")
	_hut = main.find_child("ApprenticeHut", true, false)
	# Tras la pantalla de carga sale el título: se cierra para poder moverse.
	for i: int in 240:
		await process_frame
	var menu: Node = main.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	await physics_frame
	# De lo que pisa el suelo a la altura de la cabeza (la alfombra y lo colgado no chocan).
	_covered("Furniture", 0.25, 1.9)
	_covered("Cauldron", 0.25, 1.9)
	_covered("Chimney", 0.25, 1.9)
	_check(_gap_to_bed() > 0.02, "el caldero no toca la cama (%.2f m)" % _gap_to_bed())
	# Andando contra cada cosa, el mago se para antes de llegar.
	await _blocked("la cama", Vector3(0.0, 0.2, 1.0), Vector3(-1.7, 0.2, 1.0))
	await _blocked("el caldero", Vector3(0.2, 0.2, -0.64), Vector3(-1.5, 0.2, -0.64))
	await _blocked("la mesa", Vector3(0.0, 0.2, -1.0), Vector3(1.55, 0.2, -1.0))
	await _blocked("el taburete", Vector3(0.0, 0.2, -0.34), Vector3(1.33, 0.2, -0.34))
	await _blocked("la chimenea", Vector3(1.3, 0.2, 0.5), Vector3(1.3, 0.2, 1.8))
	await _blocked("el barril", Vector3(-4.6, 0.3, 1.55), Vector3(-2.92, 0.3, 1.55))
	await _blocked("la leña", Vector3(-1.15, 0.3, 4.4), Vector3(-1.15, 0.3, 2.7))
	# Saltando dentro no se atraviesa el techo.
	_player.global_position = _hut.to_global(Vector3(0.0, 0.2, 0.5))
	_player.velocity = Vector3.UP * 12.0
	var top: float = 0.0
	for i: int in 60:
		await physics_frame
		top = maxf(top, _hut.to_local(_player.global_position).y)
	_check(top < 1.0, "el techo para el salto (%.2f m)" % top)
	# Y la puerta abierta queda libre desde donde se empieza.
	_hut.call(&"set_open")
	var out: float = await _walk(_hut.call(&"start_position"), _hut.to_global(Vector3(0, 0, -5)))
	_check(out < 0.5, "se sale andando por la puerta (a %.2f m)" % out)
	print("hut_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


## Todos los vértices de la pieza entre `from` y `to` de alto caen en un collider o a su lado.
func _covered(part: String, from: float, to: float) -> void:
	var mesh: ArrayMesh = (_hut.get_node(NodePath(part)) as MeshInstance3D).mesh as ArrayMesh
	var space: PhysicsDirectSpaceState3D = _hut.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = MARGIN
	query.shape = ball
	query.collision_mask = 1
	query.exclude = [_player.get_rid()]
	var seen: Dictionary[Vector3i, bool] = {}
	var bare := PackedVector3Array()
	for v: Vector3 in mesh.get_faces():
		var cell := Vector3i((v * 25.0).round())
		if v.y < from or v.y > to or seen.has(cell):
			continue
		seen[cell] = true
		query.transform = Transform3D(Basis.IDENTITY, _hut.to_global(v))
		if space.intersect_shape(query, 1).is_empty():
			bare.append(v)
	var where: String = "" if bare.is_empty() else " p. ej. %s" % bare[0]
	_check(
		bare.is_empty() and seen.size() > 50,
		"%s: %d de %d puntos sin collider%s" % [part, bare.size(), seen.size(), where]
	)


## Hueco entre el caldero y los pies de la cama (m).
func _gap_to_bed() -> float:
	var pot: AABB = (_hut.get_node(^"Cauldron") as MeshInstance3D).get_aabb()
	var bed_foot: float = INF
	var mesh: ArrayMesh = (_hut.get_node(^"Furniture") as MeshInstance3D).mesh as ArrayMesh
	for v: Vector3 in mesh.get_faces():
		if v.x < -1.1 and v.z > -0.6 and v.y > 0.2 and v.y < 1.2:
			bed_foot = minf(bed_foot, v.z)
	return bed_foot - pot.end.z


func _blocked(what: String, from: Vector3, to: Vector3) -> void:
	var left: float = await _walk(_hut.to_global(from), _hut.to_global(to))
	var moved: float = _hut.to_global(from).distance_to(_player.global_position)
	_check(left > 0.45 and moved > 0.2, "choca con %s (a %.2f m del centro)" % [what, left])


## Anda 1,5 s de `from` hacia `to` y devuelve a qué distancia (horizontal) se queda.
func _walk(from: Vector3, to: Vector3) -> float:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	var d: Vector3 = to - from
	_player.rotation.y = atan2(-d.x, -d.z)
	for i: int in 10:
		await physics_frame
	var closest: float = INF
	Input.action_press(&"move_forward")
	for i: int in 90:
		await physics_frame
		var off: Vector3 = to - _player.global_position
		closest = minf(closest, Vector2(off.x, off.z).length())
	Input.action_release(&"move_forward")
	return closest


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)
	else:
		print("  ok: ", what)
