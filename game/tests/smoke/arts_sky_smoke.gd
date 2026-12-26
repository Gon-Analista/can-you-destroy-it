extends SceneTree
## Las seis Artes se pueden lanzar sin cristal delante, mirando al cielo de espaldas a él: la
## Constelación pone y cierra sus estrellas en el aire (y va diciendo el paso siguiente), los cortes
## salen y se van, el sol cae a lo que tenga debajo y el dragón vuela y se deshace.
## godot --headless --path game --script res://tests/smoke/arts_sky_smoke.gd

var _ok: bool = true
var _arts: Node
var _head: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 90:
		await process_frame
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var caster: Node = player.call(&"get_caster")
	_arts = caster.get(&"arts")
	_arts.set(&"free_cast", true)
	caster.call(&"set_debug_level", 6)
	player.global_position = Vector3(-6.0, Valley.ground_height(-6.0, 104.0) + 0.2, 104.0)
	player.rotation.y = PI
	_head = player.get_node(^"Head")
	_head.rotation.x = deg_to_rad(40.0)
	await _wait(0.3)
	var aim: Dictionary = _arts.call(&"aim")
	_check(aim["collider"] == null, "no hay nada delante")
	await _stars(2)
	await _cut(3)
	await _sun(0)
	await _dragon(1)
	await _titan(4)
	await _hurricane(5)
	# El remate del dragón va un instante a cámara lenta.
	await _until(func() -> bool: return is_equal_approx(Engine.time_scale, 1.0), 3.0)
	_check(is_equal_approx(Engine.time_scale, 1.0), "el tiempo queda en su sitio")
	print("arts_sky_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _stars(i: int) -> void:
	var stars: Node = _arts.call(&"art", &"constellation")
	_check(_begin(i), "Constelación: empieza mirando al cielo")
	await _frames(3)
	var said: Dictionary[String, bool] = {}
	var total: int = _pips(stars).y
	said[str(stars.call(&"guide"))] = true
	stars.call(&"press", true)
	for k: int in total:
		stars.call(&"point", stars.call(&"star_uv", k + 1))
		said[str(stars.call(&"guide"))] = true
		if k == 1:
			# Soltar no borra lo hecho: se sigue desde ahí.
			stars.call(&"press", false)
			said[str(stars.call(&"guide"))] = true
			stars.call(&"press", true)
		await _frames(1)
	_check(said.size() == 4, "cada paso dice algo distinto (%d)" % said.size())
	_check(VariantCast.to_bool(stars.get(&"closed")), "la figura se completa en el aire")
	var before: int = _essence()
	await _until(func() -> bool: return not stars.is_processing(), 8.0)
	_check(not stars.is_processing(), "y descarga hasta el final")
	var cannon: Node = stars.get(&"_cannon")
	await _until(func() -> bool: return not VariantCast.to_bool(cannon.call(&"is_busy")), 10.0)
	_check(_essence() < before, "aun de espaldas, el cañón busca solo el cristal")
	_look_away()


## El cañón ha vuelto la mirada hacia el cristal: otra vez de espaldas.
func _look_away() -> void:
	var player: Node3D = get_first_node_in_group(&"player")
	player.rotation.y = PI
	_head.rotation.x = deg_to_rad(40.0)


func _essence() -> int:
	var progression: Progression = root.get_node(^"GameState").get(&"progression")
	return progression.essence


func _cut(i: int) -> void:
	var cut: Node = _arts.call(&"art", &"dimensional_cut")
	_check(_begin(i), "Corte Dimensional: empieza mirando al cielo")
	await _frames(3)
	cut.call(&"point", Vector2(0.3, 0.4))
	cut.call(&"start_cut")
	for k: int in 6:
		cut.call(&"point", Vector2(0.3 + 0.07 * float(k + 1), 0.4))
	cut.call(&"end_cut")
	_arts.call(&"finish")
	await _until(func() -> bool: return VariantCast.to_float(cut.get(&"_hold")) >= 0.0, 5.0)
	_check(VariantCast.to_float(cut.get(&"_hold")) >= 0.0, "la pantalla se parte igual")
	await _until(func() -> bool: return not cut.is_processing(), 5.0)
	_check(not cut.is_processing(), "y los cortes se van")
	_check(_begin(i), "se puede volver a lanzar")
	_arts.call(&"cancel")


func _sun(i: int) -> void:
	var sun: Node = _arts.call(&"art", &"solar_forge")
	_check(_begin(i), "Cruel Sun: empieza mirando al cielo")
	sun.call(&"feed", true)
	sun.call(&"press", true)
	await _wait(0.4)
	_arts.call(&"finish")
	await _until(func() -> bool: return VariantCast.to_int(sun.get(&"phase")) == 0, 8.0)
	_check(VariantCast.to_int(sun.get(&"phase")) == 0, "el sol baja y estalla")


func _titan(i: int) -> void:
	var titan: Node = _arts.call(&"art", &"stone_titan")
	_check(_begin(i), "Titán: sale mirando al cielo")
	titan.call(&"press", 0, true)
	await _until(func() -> bool: return _pips(titan).x >= 1, 6.0)
	_check(_pips(titan).x >= 1, "y pega a lo que haya debajo")
	_arts.call(&"finish")
	await _until(func() -> bool: return VariantCast.to_int(titan.get(&"phase")) == 0, 9.0)
	_check(VariantCast.to_int(titan.get(&"phase")) == 0, "tira la montaña y se desmorona")


func _hurricane(i: int) -> void:
	var storm: Node = _arts.call(&"art", &"hurricane_eye")
	_check(_begin(i), "Huracán: empieza mirando al cielo")
	await _wait(0.6)
	var wind: Color = storm.call(&"tone")
	storm.call(&"feed", 0)
	await _wait(1.0)
	var fire: Color = storm.call(&"tone")
	_check(
		fire != wind and fire.r > fire.b * 2.0, "un clic le lanza la Chispa y se vuelve de fuego"
	)
	var caster: Node = _arts.get(&"caster")
	var elements: Array = (caster.get_script() as Script).get_script_constant_map()["ELEMENTS"]
	for el: ElementDef in elements:
		storm.call(&"charm", el, _head.global_position)
		await _wait(0.7)
		var now: Color = storm.call(&"tone")
		_check((now == wind) == (el.id == &"wind"), "la toma también %s" % el.id)
	_arts.call(&"finish")
	await _until(func() -> bool: return VariantCast.to_int(storm.get(&"phase")) == 0, 9.0)
	_check(VariantCast.to_int(storm.get(&"phase")) == 0, "sin una sola vuelta también acaba")


func _dragon(i: int) -> void:
	var dragon: Node = _arts.call(&"art", &"frost_dragon")
	_check(_begin(i), "Dragón: sale mirando al cielo")
	# Echa a volar un instante después de lanzarlo.
	await _until(func() -> bool: return VariantCast.to_bool(dragon.get(&"flying")), 3.0)
	_check(VariantCast.to_bool(dragon.get(&"flying")), "el dragón echa a volar")
	await _until(func() -> bool: return not VariantCast.to_bool(dragon.get(&"flying")), 20.0)
	_check(not VariantCast.to_bool(dragon.get(&"flying")), "el dragón vuela y se deshace")


func _begin(i: int) -> bool:
	_arts.get(&"_cooldown")[i] = 0.0
	return VariantCast.to_bool(_arts.call(&"try_begin", i))


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _until(done: Callable, max_sec: float) -> void:
	var end: int = Time.get_ticks_msec() + roundi(max_sec * 1000.0)
	while Time.get_ticks_msec() < end and not VariantCast.to_bool(done.call()):
		await process_frame


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)


## Estrellas o cortes hechos y totales.
func _pips(art: Node) -> Vector2i:
	return art.call(&"pips")
