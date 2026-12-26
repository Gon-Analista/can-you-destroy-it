extends SceneTree
## Los hechizos que antes eran el mismo rayo de otro color (Lanza de Hielo, Lanza Cargada, Eco de
## Hielo, Haz de Plasma y Tormenta de Arena): cada uno tiene su forma, crece con el nivel y no deja
## nada encendido al acabar; el reparto del daño ni pierde ni inventa.
## godot --headless --path game --fixed-fps 30 --script res://tests/smoke/ray_spells_smoke.gd

var _ok: bool = true
var _delivery: Node
var _caster: Node


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	root.get_node(^"GameState").call(&"reset")
	_check_data()
	_run()


func _check_data() -> void:
	for id: String in ["ice_lance", "charged_lance", "plasma", "sandstorm"]:
		var r: SpellRecipe = load("res://data/spells/recipe_%s.tres" % id)
		_check(r.count_at(15) >= r.count_at(1) + 4, "%s: más piezas con el nivel" % id)
		_check(r.size_at(15) > r.size_at(1) * 2.0, "%s: más grande con el nivel" % id)
		for lv: int in range(2, 16):
			_check(r.size_at(lv) > r.size_at(lv - 1), "%s: crece al nivel %d" % [id, lv])
	for total: int in [1, 2, 7, 1000003]:
		var sum: int = 0
		for part: int in SpellRecipe.split_damage(total, [0.2, 0.2, 0.2, 0.05, 0.35]):
			_check(part >= 0, "parte sin daño negativo")
			sum += part
		_check(sum == total, "reparto de %d completo" % total)


func _run() -> void:
	change_scene_to_file("res://main/main.tscn")
	await _wait(260)
	# Los topes van en fotogramas: sin esto, en un equipo rápido se acaban antes que el hechizo.
	Engine.max_fps = 60
	var main: Node = current_scene
	var menu: Node = main.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	player.global_position = Vector3(-6.0, Valley.ground_height(-6.0, 104.0) + 0.2, 104.0)
	(player.get_node(^"Head") as Node3D).rotation.x = deg_to_rad(9.0)
	_caster = player.call(&"get_caster")
	_delivery = _caster.get_node(^"Delivery")
	# [elementos, nodo, contador, nivel 1, nivel 15]. El Eco: la andanada y dos cercos de nueve.
	var cases: Array[Array] = [
		[0, 1, 1, "IceSpears", &"alive", 1, 9],
		[1, 1, 2, "IceSpears", &"alive", 1, 1],
		[2, 4, 1, "IceSpears", &"alive", 3, 12],
		[3, 0, 2, "PlasmaBeam", &"strands", 2, 8],
		[4, 5, 3, "SandTwister", &"spinning", 1, 5],
	]
	for level: int in [1, 15]:
		_caster.call(&"set_debug_level", level)
		for c: Array in cases:
			player.rotation.y = deg_to_rad(-16.0 + 5.0 * float(c[0]) + float(level) * 0.8)
			var want: int = c[5] if level == 1 else c[6]
			await _shoot(c, level, want)
	print("ray_spells_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _shoot(c: Array, level: int, want: int) -> void:
	var state: Node = root.get_node(^"GameState")
	var reserve: ManaReserve = state.get(&"reserve")
	reserve.resize(1000.0, 0.0)
	reserve.fill()
	var hands: Array = _caster.get(&"hand_element")
	hands[0] = c[1]
	hands[1] = c[2]
	_caster.set(&"_cooldown", PackedFloat32Array([0.0, 0.0]))
	await _wait(5)
	var progression: Object = state.get(&"progression")
	var before: int = progression.get(&"essence")
	_caster.call(&"try_begin_combine")
	await _wait(100)
	_caster.call(&"try_release_combine")
	var node: Node = _delivery.get_node(NodePath(str(c[3])))
	var most: int = 0
	# Hasta que se apaga (con un tope: algo encendido para siempre es un fallo).
	for i: int in 360:
		await process_frame
		var now: int = VariantCast.to_int(node.call(StringName(str(c[4]))))
		most = maxi(most, now)
		if most > 0 and now == 0 and i > 100:
			break
	var what: String = "%s %d+%d nivel %d" % [c[3], c[1], c[2], level]
	_check(most >= want, "%s: %d a la vista (>= %d)" % [what, most, want])
	_check(VariantCast.to_int(node.call(StringName(str(c[4])))) == 0, "%s: se apaga solo" % what)
	_check(VariantCast.to_int(progression.get(&"essence")) < before, "%s: quita esencia" % what)


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)
	else:
		print("  ok: ", what)
