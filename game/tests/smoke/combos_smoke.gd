extends SceneTree
## Combinaciones: cada pareja de los seis elementos (21) tiene exactamente una receta lanzable
## (las reacciones no se lanzan), los Ecos repiten una receta que existe, y cada combinación
## lanzada de verdad contra el cristal se descubre y le quita esencia (salvo las de utilidad:
## Gravedad, que atrae fragmentos).
## godot --headless --path game --script res://tests/smoke/combos_smoke.gd

var _ok: bool = true


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	root.get_node(^"GameState").call(&"reset")
	var caster_script: Script = load("res://player/spell_caster.gd")
	var elements: Array = caster_script.get(&"ELEMENTS")
	var recipes: Array = caster_script.get(&"RECIPES")
	_check(elements.size() == 6, "seis elementos")
	var fifth: Resource = elements[4]
	_check(VariantCast.to_bool(fifth.get(&"id") == &"arcane"), "el quinto es el Arcano")
	var sixth: Resource = elements[5]
	_check(VariantCast.to_bool(sixth.get(&"id") == &"wind"), "el sexto es el Viento")
	var pairs: int = 0
	for i: int in elements.size():
		for j: int in range(i, elements.size()):
			var el_a: Resource = elements[i]
			var el_b: Resource = elements[j]
			var a: StringName = el_a.get(&"id")
			var b: StringName = el_b.get(&"id")
			var n: int = 0
			for r: Resource in recipes:
				if VariantCast.to_bool(r.call(&"matches", a, b)):
					n += 1
			_check(n == 1, "%s + %s: una combinación (%d)" % [a, b, n])
			pairs += 1
	_check(pairs == 21, "21 parejas")
	for r: Resource in recipes:
		if VariantCast.to_bool(r.get(&"is_reaction")):
			_check(
				not VariantCast.to_bool(r.call(&"matches", &"spark", &"frost")),
				"la reacción no se lanza"
			)
		else:
			_check(
				r.get(&"tier") != null and r.get(&"visual") != null,
				"%s tiene aspecto" % r.get(&"id")
			)
			_check(str(r.get(&"riddle")) != "", "%s tiene acertijo" % r.get(&"id"))
			_check(str(r.get(&"description")) != "", "%s tiene descripción" % r.get(&"id"))
			var echo_of: StringName = r.get(&"echo_of")
			if echo_of != &"":
				var base: Resource = load("res://spells/spell_echoes.gd").call(&"base_of", r)
				_check(
					base != null and VariantCast.to_int(r.get(&"echo_count")) > 0,
					"%s repite %s" % [r.get(&"id"), echo_of]
				)
	change_scene_to_file("res://main/main.tscn")
	for i: int in 240:
		await process_frame
	var main: Node = current_scene
	var menu: Node = main.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var caster: Node = player.call(&"get_caster")
	var gs: Node = root.get_node(^"GameState")
	var prog: RefCounted = gs.get(&"progression")
	var levels: Dictionary = prog.get(&"upgrade_levels")
	for id: String in [
		"awaken_frost", "awaken_bolt", "awaken_earth", "awaken_arcane", "awaken_wind"
	]:
		levels[StringName(id)] = 1
	player.global_position = Vector3(0.0, 0.3, 75.0)
	player.rotation.y = 0.0
	(player.get_node(^"Head") as Node3D).rotation.x = deg_to_rad(8.0)
	# De nivel alto: aquí se mira cada hechizo, no la dureza (hardness_reserve_smoke), y con la
	# Reserva llena para cada uno.
	caster.call(&"set_debug_level", 8)
	var reserve: ManaReserve = gs.get(&"reserve")
	var magnet: Node = caster.get_node(^"Delivery/MagnetSlam")
	var collected: Array[int] = [0]
	root.get_node(^"Events").connect(
		&"shard_collected", func(_t: Resource, _c: int, _at: Vector3) -> void: collected[0] += 1
	)
	var shot: int = 0
	for r: Resource in recipes:
		if VariantCast.to_bool(r.get(&"is_reaction")):
			continue
		# Cada una a otro punto: las que perforan, todas en el mismo sitio, acababan en una capa que
		# ya no cedía.
		player.rotation.y = deg_to_rad(-15.0 + 1.4 * float(shot))
		shot += 1
		var els: Array = r.get(&"elements")
		var idx: Array[int] = []
		for e: StringName in els:
			for k: int in elements.size():
				var el: Resource = elements[k]
				if el.get(&"id") == e:
					idx.append(k)
		var hand: Array = caster.get(&"hand_element")
		hand[0] = idx[0]
		hand[1] = idx[1]
		caster.set(&"_cooldown", PackedFloat32Array([0.0, 0.0]))
		reserve.fill()
		await process_frame
		var before: int = VariantCast.to_int(prog.get(&"essence"))
		var began: bool = caster.call(&"try_begin_combine")
		_check(began, "%s: se juntan las manos" % r.get(&"id"))
		await create_timer(VariantCast.to_float(r.get(&"charge_sec")) + 0.2).timeout
		caster.call(&"try_release_combine")
		# 7, Gravedad: utilidad, no daña, y es la única que recoge fragmentos.
		var damages: bool = VariantCast.to_int(r.get(&"delivery")) != 7
		var picked: int = collected[0]
		var slabs: int = 0
		# Lo lento (Bola de Fuego) tarda más cuanto más hondo es el túnel: se espera al golpe.
		var waited: float = 0.0
		while (
			waited < 2.6 + VariantCast.to_float(r.get(&"beam_sec"))
			or (damages and VariantCast.to_int(prog.get(&"essence")) >= before and waited < 9.0)
		):
			await create_timer(0.2).timeout
			waited += 0.2
			slabs = maxi(slabs, VariantCast.to_int(magnet.call(&"flying")))
		if r.get(&"id") == &"magnetism":
			_check(slabs == 7, "magnetism: siete losas en el aire (%d)" % slabs)
			_check(VariantCast.to_int(magnet.call(&"flying")) == 0, "magnetism: vuelven todas")
		if damages:
			_check(collected[0] == picked, "%s: no recoge fragmentos" % r.get(&"id"))
		var found: Array = prog.get(&"discovered_recipes")
		_check(found.has(r.get(&"id")), "%s: descubierta" % r.get(&"id"))
		if damages:
			_check(
				VariantCast.to_int(prog.get(&"essence")) < before,
				"%s: quita esencia" % r.get(&"id")
			)
	print("combos_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)
	else:
		print("  ok: ", what)
