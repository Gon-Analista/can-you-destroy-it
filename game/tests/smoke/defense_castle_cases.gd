extends "res://tests/smoke/defense_cases.gd"
## Los casos de `defense_castle_smoke.gd`: el frente único, la campana, construir de día y el cañón.


func run() -> bool:
	await _open()
	# Que acaben los hechizos de muestra del arranque.
	await _until(func() -> bool: return false, 2.0)
	_check_front()
	await _check_bell()
	await _check_day_works()
	await _check_cannon()
	await _close()
	return _ok


## Un solo frente: bajen por donde bajen, todos dan contra el escudo y ninguno lo atraviesa; con él
## caído saltan la muralla y llegan al cristal. Y persiguen al mago que baja al campo.
func _check_front() -> void:
	_line(&"calabomba")
	var nearest: float = INF
	for i: int in 100:
		_pass(0.2)
		for f: Foe in _game.horde.standing():
			if not f.at_keep():
				nearest = minf(nearest, FortLayout.gap(f.global_position))
			_check(absf(f.global_position.x) < FortLayout.CLIFF_X, "nadie se mete en la roca")
	_check(nearest >= -0.1, "ninguno atraviesa el escudo (%.1f m)" % nearest)
	_check(_game.fort.shield.ratio() < 1.0, "y lo golpean")
	_line(&"grumo")
	_game.fort.hurt_shield(1.0e6, Vector3.ZERO)
	var top: float = 0.0
	for i: int in 300:
		_pass(0.1)
		for f: Foe in _game.horde.standing():
			var p: Vector3 = f.global_position
			if absf(p.z - FortLayout.WALL_Z) < 1.0 and f.is_alive():
				top = maxf(top, p.y)
				_check(p.y > FortLayout.WALK_Y, "cruzan la muralla por encima (%.1f m)" % p.y)
	_check(top > FortLayout.WALK_Y, "sin escudo, saltan la muralla (%.1f m)" % top)
	_check(_game.fort.keep_ratio() < 1.0, "y suben al cristal")
	_start(&"grumo", 60.0).expire(Critter.Flavor.FIRE)
	var hunter: Foe = _game.horde.send(CFG.foe(&"grumo"), 0.0, 60.0, -1, true)
	_pass(0.2)
	var at: Vector3 = hunter.global_position + Vector3(8.0, 0.0, 0.0)
	_game._player.global_position = at
	_pass(1.0)
	_check(hunter.hunting, "si ve al mago en el prado, va a por él")
	var blows: int = _game.horde.mage.hits
	for i: int in 90:
		_game._player.global_position = at
		_pass(STEP)
	_check(_game.horde.mage.hits > blows, "y al alcanzarlo le pega")
	_game._player.global_position = at + Vector3.UP * 8.0
	_pass(0.2)
	_check(not hunter.hunting, "volando no lo alcanza")
	_game._player.global_position = FortLayout.WAKE


## Una fila de `id` de lado a lado del campo, delante del escudo.
func _line(id: StringName) -> void:
	_start(id, 60.0)
	_game.horde.clear(false)
	_game._player.global_position = FortLayout.WAKE
	for i: int in 12:
		_game.horde.send(CFG.foe(id), -33.0 + 6.0 * float(i), 56.0, -1, i % 2 == 0)


## La campana: un hechizo la toca, cada campanada suma una oleada y salen todas juntas.
func _check_bell() -> void:
	var d: DayDirector = _game.director
	var bell: HordeBell = _game.fort.bell
	_start(&"grumo", 60.0)
	_game.horde.clear(false)
	_check(not bell.answers() and not bell.toll(), "de noche no llama a nadie")
	_game.run.day = 3
	_game.phase = Defense.Phase.DAY
	_game.run.night = false
	var plan: WavePlan = WavePlan.build(CFG, 3)
	_game._plan = plan
	_game.horde.start_day(3, plan)
	d.start(plan)
	# De verdad: desde el adarve, apuntando a la campana y con una sola chispa.
	bell._cool = 0.0
	GameState.reserve.dazed = 0.0
	GameState.reserve.fill()
	await _stand(Vector3(-13.0, FortLayout.WALK_Y + 0.1, FortLayout.WALL_Z + 1.0))
	_aim_at(bell.heart())
	for i: int in 3:
		await get_tree().physics_frame
	_game._player.get_caster().try_cast(0)
	await _until(func() -> bool: return d.pending > 0, 3.0)
	_check(d.pending == 1 and d.called_today == 1, "un hechizo la hace sonar")
	bell._cool = 0.0
	bell.toll()
	_check(not bell.toll(), "no suena dos veces de golpe")
	for i: int in 9:
		bell._process(CFG.toll_sec)
		bell.toll()
	_check(d.pending == plan.waves.size() and d.left() == 0, "se acumulan todas las que quedan")
	_check(_game.horde.count_alive() == 0, "y esperan")
	for i: int in ceili((CFG.call_delay_sec + 0.2) / STEP):
		d._process(STEP)
	_check(d.pending == 0 and d.wave == plan.waves.size() - 1, "salen juntas")
	for i: int in ceili(CFG.wave_spread_sec * 1.5 / STEP):
		d._process(STEP)
	var out: int = _game.horde.count_alive()
	_check(out > plan.waves[0].spawns.size() * 2, "un montón a la vez (%d)" % out)
	var foe: Foe = _game.horde.standing()[0]
	var more: float = 1.0 + CFG.call_bounty * float(plan.waves.size())
	_check(is_equal_approx(foe.bounty, more), "y dejan más maná")
	d.stop()
	_game.horde.clear(false)
	await get_tree().process_frame


## De día también se construye: lo pagado cambia al momento y nada más se cura.
func _check_day_works() -> void:
	var fort: Fortress = _game.fort
	var run: DefenseRun = _game.run
	var sites: FortSites = _game.sites
	run.night = false
	run.stone = 999
	fort.refresh(true)
	await _until(func() -> bool: return not fort.works.busy(), 4.0)
	await _stand(FortLayout.tower_foot(4) + Vector3.UP * 0.1)
	_check(sites.on_empty_plot() and sites.prompt() != "", "de día, el solar se ofrece")
	fort.hurt_shield(fort.shield.max_hp * 0.5, Vector3.ZERO)
	_press_f()
	_check(run.turret_types[4] >= 0 and fort.turrets[4].level > 0, "y se levanta la torreta")
	_check(is_equal_approx(fort.shield.ratio(), 0.5), "sin curar el escudo")
	await _until(func() -> bool: return not fort.works.busy(), 4.0)
	await _stand(FortLayout.SHIELD_POST + Vector3(0.0, 0.2, 1.6))
	var hp: float = fort.shield.hp
	var top: float = fort.shield.max_hp
	_press_f()
	_check(fort.shield.max_hp > top, "el escudo se refuerza de día")
	_check(is_equal_approx(fort.shield.hp - hp, fort.shield.max_hp - top), "y gana sólo eso")
	await _until(func() -> bool: return not fort.works.busy(), 4.0)
	fort.hurt_shield(1.0e6, Vector3.ZERO)
	await _stand(FortLayout.SHIELD_POST + Vector3(0.0, 0.2, 1.6))
	_check(sites.raises(sites.current), "caído, lo primero es levantarlo")
	_press_f()
	_check(fort.shield_up(), "y se levanta")
	run.night = true
	fort.refresh(true)


## El cañón: F sube al mago, tarda en cargar, deshace el pasillo entero y no vuelve a disparar ese
## día. Bajarse a media carga no lo gasta; a los jefes sólo les quita una parte.
func _check_cannon() -> void:
	var gun: FortCannon = _game.fort.cannon
	var run: DefenseRun = _game.run
	var sites: FortSites = _game.sites
	var boss: Foe = _start(&"caracolosa", 75.0)
	boss.stun(60.0)
	# Que no se los lleve antes una torreta.
	boss.max_hp = 1.0e5
	boss.hp = boss.max_hp
	for i: int in 6:
		var f: Foe = _game.horde.send(CFG.foe(&"grumo"), -2.5 + 1.0 * float(i), 60.0)
		f.hp = 1.0e5
	run.night = false
	gun.rearm()
	await _until(func() -> bool: return not _game.fort.works.busy(), 4.0)
	await _stand(Vector3(0.0, FortLayout.WALK_Y + 0.1, FortLayout.CANNON.z - 4.2))
	_check(sites.current != null and sites.fires(sites.current), "de día, F lo dispara")
	_press_f()
	_check(gun.busy() and _game._player.is_mounted(), "y el mago se sube")
	await get_tree().process_frame
	_press_f()
	_check(gun.ready_to_fire() and not _game._player.is_mounted(), "bajarse no lo gasta")
	await _stand(Vector3(0.0, FortLayout.WALK_Y + 0.1, FortLayout.CANNON.z - 4.2))
	_press_f()
	_game._player.rotation.y = PI
	(_game._player.get_node(^"Head") as Node3D).rotation.x = -0.2
	gun._process(FortCannon.CHARGE_SEC * 0.9)
	_check(gun.state == FortCannon.State.CHARGE and gun.toll == 0, "tarda en cargar")
	_pass(STEP)
	var shot: Array[bool] = [false]
	gun.fired.connect(func() -> void: shot[0] = true, CONNECT_ONE_SHOT)
	await _until(func() -> bool: return shot[0], 3.0)
	_check(shot[0], "y dispara solo")
	await _until(func() -> bool: return not gun.busy(), 9.0)
	_check(gun.toll == 6, "deshace a los del pasillo (%d de 6)" % gun.toll)
	var left: float = boss.hp / boss.max_hp
	_check(
		left < 1.0 and left >= 1.0 - CFG.cannon_boss[0] - 0.01, "al jefe, su parte (%.2f)" % left
	)
	_check(gun.state == FortCannon.State.SPENT and not gun.operate(), "una vez al día")
	_check(not _game._player.is_mounted(), "y el mago vuelve a pie")
	run.stone = 999
	await _stand(Vector3(0.0, FortLayout.WALK_Y + 0.1, FortLayout.CANNON.z - 4.2))
	var r: float = gun.radius()
	_press_f()
	_check(run.cannon_level == 1 and gun.radius() > r, "gastado, F lo mejora")
	gun.rearm()
	_check(gun.ready_to_fire(), "al día siguiente, otra vez listo")
	run.night = true
	_game.horde.clear(false)
	_game._player.global_position = FortLayout.WAKE
