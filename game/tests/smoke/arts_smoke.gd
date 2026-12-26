extends SceneTree
## Las Artes (SpellArts): sin aprender no salen; aprendidas, cada una se canaliza, daña el cristal y
## entra en recarga; el tiempo parado siempre vuelve (también al cancelar con un menú); un golpe de
## nivel 15 levanta la bomba (NukeBlast).
## godot --headless --path game --script res://tests/smoke/arts_smoke.gd

var _ok: bool = true
var _progression: Progression
var _arts: Node


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 90:
		await process_frame
	# Sin tipos de escena: sus scripts usan autoloads, que no existen al compilar un `--script`.
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var caster: Node = player.call(&"get_caster")
	_arts = caster.get(&"arts")
	_progression = root.get_node(^"GameState").get(&"progression")
	var state_before: Dictionary = _progression.to_dict()
	player.global_position = Vector3(-6.0, Valley.ground_height(-6.0, 104.0) + 0.2, 104.0)
	player.rotation.y = 0.0
	(player.get_node(^"Head") as Node3D).rotation.x = deg_to_rad(5.0)
	await _wait(0.3)

	var script: Script = _arts.get_script()
	var defs: Array = script.get_script_constant_map()["DEFS"]
	_check(defs.size() == 6, "hay seis Artes, una por rama")
	for i: int in defs.size():
		var d: ArtDef = defs[i]
		_check(d.amount_by_level.size() == ElementDef.MAX_LEVEL, "%s: 15 niveles" % d.id)
		_progression.upgrade_levels.erase(d.unlock_upgrade)
		_check(not _begin(i), "%s: sin aprender no sale" % d.id)
		_progression.upgrade_levels[d.unlock_upgrade] = 1
	caster.call(&"set_debug_level", 8)

	await _solar(0)
	await _dragon(1)
	await _constellation(2)
	await _cut(3)
	await _cancelled(3)
	await _titan(4)
	await _hurricane(5)
	await _nuke(caster)
	await _stage_closes()
	_starved(1)

	_progression.load_dict(state_before)
	root.get_node(^"SaveSystem").call(&"save_game")
	print("arts_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _begin(i: int) -> bool:
	_arts.get(&"_cooldown")[i] = 0.0
	var reserve: ManaReserve = root.get_node(^"GameState").get(&"reserve")
	reserve.fill()
	return VariantCast.to_bool(_arts.call(&"try_begin", i))


func _art(id: StringName) -> Node:
	return _arts.call(&"art", id)


func _busy() -> bool:
	return VariantCast.to_bool(_arts.call(&"is_channeling"))


func _solar(i: int) -> void:
	var before: int = _progression.essence
	var sun: Node = _art(&"solar_forge")
	var reserve: ManaReserve = root.get_node(^"GameState").get(&"reserve")
	_check(_begin(i), "Cruel Sun: empieza")
	_check(VariantCast.to_bool(sun.call(&"is_waiting")), "al principio sólo hay una chispa")
	sun.call(&"feed", true)
	await _wait(0.4)
	_check(VariantCast.to_bool(sun.call(&"is_waiting")), "con un solo clic no se enciende")
	_check(VariantCast.to_float(sun.get(&"mass")) == 0.0, "ni crece")
	_check(VariantCast.to_float(sun.get(&"elapsed")) == 0.0, "ni le corre el tiempo")
	_arts.call(&"finish")
	_check(not _busy() and reserve.ratio() > 0.99, "guardar la chispa devuelve la Reserva")
	_check(VariantCast.to_float(_arts.call(&"cooldown_left", i)) == 0.0, "y no deja recarga")
	_check(_begin(i), "Cruel Sun: vuelve a empezar")
	var small: float = sun.call(&"show_radius")
	sun.call(&"feed", true)
	sun.call(&"press", true)
	await _frames(2)
	_check(not VariantCast.to_bool(sun.call(&"is_waiting")), "con los dos clics nace el sol")
	await _wait(1.8)
	_check(VariantCast.to_float(sun.get(&"mass")) > 0.25, "el sol crece con el clic izquierdo")
	_check(VariantCast.to_float(sun.get(&"density")) > 0.2, "y se comprime con el derecho")
	_check(
		VariantCast.to_float(sun.call(&"show_radius")) > small * 1.5, "con los dos, se le ve crecer"
	)
	_arts.call(&"finish")
	_check(not _busy(), "al soltarlo, las manos quedan libres")
	_check(not _begin(i), "con un sol bajando no nace otro")
	await _until(func() -> bool: return VariantCast.to_int(sun.get(&"phase")) == 0, 6.0)
	_check(_progression.essence < before, "el sol baja solo y daña el cristal")
	_check(VariantCast.to_int(sun.get(&"_landed")) >= 8, "y sus llamaradas caen todas alrededor")
	_arts.get(&"_cooldown")[i] = 5.0
	_check(not VariantCast.to_bool(_arts.call(&"try_begin", i)), "en recarga no sale")


func _dragon(i: int) -> void:
	var before: int = _progression.essence
	var dragon: Node = _art(&"frost_dragon")
	_check(_begin(i), "Dragón: sale")
	await _wait(0.1)
	_check(not _busy(), "el dragón no ocupa las manos")
	_check(VariantCast.to_bool(dragon.get(&"flying")), "el dragón vuela")
	await _until(func() -> bool: return not VariantCast.to_bool(dragon.get(&"flying")), 14.0)
	_check(not VariantCast.to_bool(dragon.get(&"flying")), "el dragón se deshace al acabar")
	_check(_progression.essence < before, "el dragón muerde el cristal")


func _constellation(i: int) -> void:
	var before: int = _progression.essence
	var stars: Node = _art(&"constellation")
	_check(_begin(i), "Constelación: empieza")
	await _frames(3)
	_check(Engine.time_scale < 0.5, "el tiempo se frena (%.2f)" % Engine.time_scale)
	var total: int = _pips(stars).y
	# Sin el clic no se dibuja nada.
	for k: int in 2:
		stars.call(&"point", stars.call(&"star_uv", k))
	_check(_pips(stars).x == 0, "sin apretar no se dibuja")
	stars.call(&"point", stars.call(&"star_uv", 0))
	stars.call(&"press", true)
	_check(_pips(stars).x == 1, "la primera se enciende al apretar")
	for k: int in range(1, total):
		_check(not VariantCast.to_bool(stars.get(&"closed")), "aún no está completa (%d)" % k)
		stars.call(&"point", stars.call(&"star_uv", k))
		await _frames(1)
	_check(VariantCast.to_bool(stars.get(&"closed")), "llegar a la última completa la figura")
	await _until(func() -> bool: return not _busy(), 2.0)
	_check(is_equal_approx(Engine.time_scale, 1.0) or _frozen(), "el tiempo vuelve")
	var cannon: Node = stars.get(&"_cannon")
	var firing: Callable = func() -> bool: return VariantCast.to_bool(cannon.call(&"is_busy"))
	_check(VariantCast.to_bool(firing.call()), "la figura cerrada sube al cielo y arma el cañón")
	_check(_progression.essence == before, "mientras se construye no golpea")
	var eye: Vector3 = (_arts.get(&"camera") as Camera3D).global_position
	var figure: Vector3 = cannon.get(&"_at")
	var way: Vector3 = (figure - eye).normalized()
	_check(way.y > 0.35, "la figura está arriba, en el cielo (%.2f)" % way.y)
	var hidden: float = cannon.call(&"_hidden", eye, way)
	_check(hidden < 0.12, "y no la tapa el cristal (%.2f)" % hidden)
	_check(not _begin(i), "con el cañón en marcha no se dibuja otra")
	await _until(func() -> bool: return _progression.essence < before, 8.0)
	_check(_progression.essence < before, "el cañón estelar graba la figura en el cristal")
	await _until(func() -> bool: return not firing.call(), 8.0)
	_check(not VariantCast.to_bool(firing.call()), "y al acabar se apaga solo")
	await _open_figure(i, stars, cannon)


## Una figura a medias no llega a cañón: sólo un rayo por trazo.
func _open_figure(i: int, stars: Node, cannon: Node) -> void:
	_check(_begin(i), "se puede dibujar otra")
	await _frames(3)
	# Se puede empezar por la otra punta.
	var last: int = _pips(stars).y - 1
	stars.call(&"point", stars.call(&"star_uv", last))
	stars.call(&"press", true)
	stars.call(&"point", stars.call(&"star_uv", last - 1))
	await _frames(1)
	_check(_pips(stars).x == 2, "también se dibuja al revés")
	var before: int = _progression.essence
	_arts.call(&"finish")
	_check(not VariantCast.to_bool(cannon.call(&"is_busy")), "a medias no hay cañón")
	await _until(func() -> bool: return _progression.essence < before, 4.0)
	_check(_progression.essence < before, "a medias descarga lo dibujado")


func _openness() -> float:
	var stage: Node = _arts.get(&"stage")
	return VariantCast.to_float(stage.call(&"openness"))


## Al acabar todo, el escenario se recoge: ni cielo, ni cámara lenta, ni manos apagadas.
func _stage_closes() -> void:
	var stage: Node = _arts.get(&"stage")
	await _until(func() -> bool: return not stage.is_processing(), 12.0)
	_check(not stage.is_processing(), "el escenario de las Artes se recoge")
	_check(_openness() == 0.0, "el cielo vuelve")
	_check(is_equal_approx(Engine.time_scale, 1.0) or _frozen(), "sin cámara lenta colgada")
	var hands: Node = _arts.get(&"hands")
	if hands:
		_check(VariantCast.to_float(hands.get(&"hush")) == 0.0, "las manos se encienden")


func _draw_cut(cut: Node, from: Vector2, to: Vector2) -> void:
	cut.call(&"point", from)
	cut.call(&"start_cut")
	for k: int in 6:
		cut.call(&"point", from.lerp(to, float(k + 1) / 6.0))
	cut.call(&"end_cut")


func _cut(i: int) -> void:
	var before: int = _progression.essence
	var cut: Node = _art(&"dimensional_cut")
	_check(_begin(i), "Corte Dimensional: empieza")
	await _frames(3)
	_check(Engine.time_scale < 0.05, "el tiempo se para (%.3f)" % Engine.time_scale)
	_draw_cut(cut, Vector2(0.3, 0.3), Vector2(0.7, 0.6))
	_draw_cut(cut, Vector2(0.7, 0.3), Vector2(0.3, 0.6))
	# Un solo trazo en zigzag, sin soltar: un corte por cada recta.
	cut.call(&"point", Vector2(0.3, 0.7))
	cut.call(&"start_cut")
	for to: Vector2 in [Vector2(0.45, 0.35), Vector2(0.55, 0.7), Vector2(0.7, 0.35)]:
		var from: Vector2 = cut.call(&"cursor_uv")
		for k: int in 8:
			cut.call(&"point", from.lerp(to, float(k + 1) / 8.0))
	cut.call(&"end_cut")
	var pips: Vector2i = cut.call(&"pips")
	_check(_openness() > 0.0, "el cielo del Arte se abre")
	_check(pips.x == 5, "dos cortes sueltos y tres de un trazo (%d)" % pips.x)
	_check(_progression.essence == before, "con el tiempo parado no golpean")
	_arts.call(&"finish")
	var falling: Node = cut.get_node(^"FallingCrystal")
	_check(VariantCast.to_bool(falling.call(&"is_busy")), "las piezas se cortan mientras vuelan")
	await _until(func() -> bool: return _progression.essence < before, 6.0)
	_check(_progression.essence < before, "los cortes separan piezas del cristal")
	await _until(func() -> bool: return not VariantCast.to_bool(falling.call(&"is_busy")), 14.0)
	_check(not VariantCast.to_bool(falling.call(&"is_busy")), "y las piezas caen y se rompen")
	_check(is_equal_approx(Engine.time_scale, 1.0) or _frozen(), "el tiempo vuelve a correr")


func _titan(i: int) -> void:
	var before: int = _progression.essence
	var titan: Node = _art(&"stone_titan")
	_check(_begin(i), "Titán: sale")
	titan.call(&"press", 0, true)
	titan.call(&"press", 1, true)
	await _until(func() -> bool: return _pips(titan).x >= 2, 6.0)
	_check(_pips(titan).x >= 2, "con los dos clics apretados pega con los dos puños")
	await _until(func() -> bool: return _progression.essence < before, 3.0)
	_check(_progression.essence < before, "los puños dañan el cristal")
	await _until(func() -> bool: return not _busy(), 10.0)
	_check(_pips(titan).x == _pips(titan).y, "da todos sus golpes y suelta las manos")
	var punched: int = _progression.essence
	_check(not _begin(i), "con uno en pie no sale otro")
	await _until(func() -> bool: return VariantCast.to_int(titan.get(&"phase")) == 5, 6.0)
	_check(_progression.essence < punched, "la montaña golpea sola")
	await _until(func() -> bool: return VariantCast.to_int(titan.get(&"phase")) == 0, 6.0)
	_check(VariantCast.to_int(titan.get(&"phase")) == 0, "y se desmorona")
	# Deshecho a medias también se recoge.
	_check(_begin(i), "Titán: otra vez")
	await _wait(0.3)
	_arts.call(&"cancel")
	await _until(func() -> bool: return VariantCast.to_int(titan.get(&"phase")) == 0, 6.0)
	_check(VariantCast.to_int(titan.get(&"phase")) == 0, "cancelado, se recoge")


func _hurricane(i: int) -> void:
	var before: int = _progression.essence
	var storm: Node = _art(&"hurricane_eye")
	_check(_begin(i), "Huracán: empieza")
	for k: int in 12:
		storm.call(&"swirl", Vector2(20.0 if k % 2 == 0 else -20.0, 0.0))
	_check(VariantCast.to_float(storm.call(&"power")) < 0.05, "ir y venir no es dar vueltas")
	for k: int in 90:
		storm.call(&"swirl", Vector2.from_angle(float(k) * -0.35) * 12.0)
		await _frames(1)
	_check(_pips(storm).x >= 4, "las vueltas cuentan, también al revés (%d)" % _pips(storm).x)
	for k: int in 90:
		storm.call(&"swirl", Vector2.from_angle(float(k) * -0.35) * 12.0)
	_check(VariantCast.to_float(storm.call(&"power")) >= 1.0, "y lo llevan al máximo")
	await _until(func() -> bool: return not _busy(), 4.0)
	_check(not _busy(), "al máximo se suelta solo")
	await _until(func() -> bool: return VariantCast.to_int(storm.get(&"phase")) == 5, 8.0)
	_check(_progression.essence < before, "las lanzas y el ojo dañan el cristal")
	await _until(func() -> bool: return VariantCast.to_int(storm.get(&"phase")) == 0, 5.0)
	_check(VariantCast.to_int(storm.get(&"phase")) == 0, "y el huracán se apaga")


## Un menú abierto a media canalización devuelve el tiempo y no lanza nada.
func _cancelled(i: int) -> void:
	_check(_begin(i), "Corte Dimensional: otra vez")
	await _frames(3)
	root.get_node(^"Events").emit_signal(&"grimoire_opened")
	root.get_node(^"Events").emit_signal(&"grimoire_closed")
	_check(not _busy(), "el Grimorio la deshace")
	await _wait(0.6)
	_check(is_equal_approx(Engine.time_scale, 1.0), "y el tiempo vuelve")


func _nuke(caster: Node) -> void:
	caster.call(&"set_debug_level", 15)
	var nuke: Node = _arts.get(&"nuke")
	_check(not VariantCast.to_bool(nuke.call(&"is_busy")), "sin nivel 13 no hay bomba")
	var sun: Node = _art(&"solar_forge")
	_check(_begin(0), "Cruel Sun a nivel 15")
	sun.call(&"feed", true)
	sun.call(&"press", true)
	await _wait(0.2)
	_arts.call(&"finish")
	await _until(func() -> bool: return VariantCast.to_bool(nuke.call(&"is_busy")), 6.0)
	_check(VariantCast.to_bool(nuke.call(&"is_busy")), "a nivel 15 estalla la bomba")
	_check(VariantCast.to_int(sun.get(&"level")) == 15, "el Arte va a nivel 15")


func _frozen() -> bool:
	var stop: Script = load("res://fx/hit_stop.gd")
	return VariantCast.to_bool(stop.call(&"is_active"))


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


## Sin Reserva no sale (y no gasta ni recarga); con ella, se la lleva.
func _starved(i: int) -> void:
	var reserve: ManaReserve = root.get_node(^"GameState").get(&"reserve")
	_arts.get(&"_cooldown")[i] = 0.0
	reserve.value = 10.0
	_check(not VariantCast.to_bool(_arts.call(&"try_begin", i)), "sin Reserva no sale")
	_check(is_equal_approx(reserve.value, 10.0), "y no gasta")
	_check(_begin(i), "con la Reserva llena, sí")
	_check(reserve.value < 5.0, "y se lleva la barra (quedan %.1f)" % reserve.value)
	_arts.call(&"cancel")


## Estrellas o cortes hechos y totales.
func _pips(art: Node) -> Vector2i:
	return art.call(&"pips")
