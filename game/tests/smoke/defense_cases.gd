extends Node
## Los casos de `defense_smoke.gd` y `defense_spells_smoke.gd`.

const CFG: DefenseConfig = preload("res://data/defense/defense_config.tres")
const SCENE: String = "res://defense/defense.tscn"
const STEP: float = 1.0 / 30.0

var _ok: bool = true
var _game: Defense


func run() -> bool:
	_check_plans()
	_check_run()
	_check_dreams()
	_check_models()
	_check_ward_days()
	_check_save()
	await _open()
	await _check_lesson()
	await _check_works()
	_check_share()
	_check_strays()
	await _check_lean()
	_check_roles()
	_check_armor()
	_check_wards()
	_check_shaman()
	_check_king()
	_check_snail()
	_check_dragon()
	_check_claws()
	await _check_sheet()
	await _close()
	return _ok


func run_spells() -> bool:
	await _open()
	await _check_beams()
	await _check_recipes()
	await _check_arts()
	await _close()
	return _ok


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)
		print("FALLO: ", what)


# --- Reglas ---------------------------------------------------------------------------------


func _check_plans() -> void:
	var chiefs: Array[StringName] = []
	for day: int in range(1, 31):
		var plan: WavePlan = WavePlan.build(CFG, day)
		var again: WavePlan = WavePlan.build(CFG, day)
		_check(plan.count() == again.count(), "día %d: siempre el mismo plan" % day)
		_check(plan.waves.size() == CFG.waves(day), "día %d: sus oleadas" % day)
		var bosses: int = 0
		for w: WavePlan.Wave in plan.waves:
			_check(not w.spawns.is_empty(), "día %d: ninguna oleada vacía" % day)
			for s: WavePlan.Spawn in w.spawns:
				_check(s.road < CFG.roads(day), "día %d: sólo caminos abiertos" % day)
				if s.foe.is_boss:
					bosses += 1
					chiefs.append(s.foe.id)
				else:
					_check(s.foe.first_day <= day, "día %d: %s aún no sale" % [day, s.foe.id])
		_check(bosses == int(day % 5 == 0), "día %d: jefe sólo cada cinco días" % day)
		_check(_strays(plan) > 0, "día %d: algunos vienen sueltos" % day)
		_check(_strays(plan) < plan.count(), "día %d: y otros por el camino" % day)
	_check(CFG.roads(30) == 2 and FortLayout.GATES == 2, "dos caminos y dos puertas")
	_check(chiefs.slice(0, 3) == [&"gelaton", &"caracolosa", &"dragon"], "cada jefe a su turno")
	for f: FoeDef in CFG.foes:
		if not f.is_boss:
			var seen: bool = WavePlan.build(CFG, f.first_day).debuts(CFG).has(f)
			_check(seen, "%s se estrena el día %d" % [f.id, f.first_day])


func _strays(plan: WavePlan) -> int:
	var n: int = 0
	for w: WavePlan.Wave in plan.waves:
		for s: WavePlan.Spawn in w.spawns:
			n += int(s.stray)
			_check(not (s.stray and s.foe.is_boss), "los jefes van por el camino")
	return n


func _check_run() -> void:
	var r := DefenseRun.new(CFG)
	r.stone = 0
	_check(not r.upgrade_turret(0, 0), "sin piedra no hay torreta")
	r.stone = CFG.turret_costs[0]
	_check(r.upgrade_turret(0, 2) and r.stone == 0, "la torreta cuesta su piedra")
	r.stone = 999
	for i: int in 12:
		r.upgrade_shield()
		r.upgrade_keep()
		r.upgrade_trap(1)
		r.upgrade_turret(0, 2)
	_check(r.turret_levels[0] == CFG.turret_costs.size(), "las torretas tienen tope")
	_check(r.shield_level == CFG.shield_costs.size(), "el escudo también")
	_check(r.shield_max_hp() > DefenseRun.new(CFG).shield_max_hp(), "reforzado aguanta más")
	var copy := DefenseRun.new(CFG)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(r.to_dict()))
	copy.load_dict(saved)
	_check(copy.to_dict() == r.to_dict(), "la partida se guarda y se carga igual")
	# Una partida de cuando cada puerta tenía su barrera: queda la mejor y lo demás vuelve en piedra.
	saved.erase("shield")
	saved["gates"] = [2, 1, 2]
	saved["traps"] = [1, 0, 1]
	copy = DefenseRun.new(CFG)
	copy.load_dict(saved)
	var gate: PackedInt32Array = DefenseRun.OLD_GATE_COSTS
	var back: int = gate[0] * 2 + gate[1] + CFG.trap_costs[0]
	_check(copy.shield_level == 2, "el escudo hereda la mejor puerta")
	_check(copy.stone == r.stone + back, "las otras se devuelven en piedra")
	var day: int = r.day
	var gain: int = r.finish_day(true, true)
	_check(gain > r.stone_reward(false, false) and r.day == day + 1, "defender bien da más piedra")
	var p: Progression = DefenseSave.new_progression()
	p.mana = 1000
	r.fall(p, 0)
	_check(p.mana > 0 and p.mana < 1000 and r.day == day + 1, "caer cuesta maná, no el día")


func _check_dreams() -> void:
	var r := DefenseRun.new(CFG)
	var picks: Array[DreamDef] = r.dream_choices()
	_check(picks.size() == 3 and picks[0] != picks[1] and picks[1] != picks[2], "tres sueños")
	var before: float = r.dream(picks[0].stat)
	r.take_dream(picks[0])
	_check(r.dream(picks[0].stat) != before or r.dream_level(picks[0].id) == 1, "el sueño cuenta")
	for i: int in 200:
		var left: Array[DreamDef] = r.dream_choices()
		if left.is_empty():
			break
		r.take_dream(left[0])
	_check(r.dream_choices().is_empty(), "los sueños se acaban")


func _check_models() -> void:
	for f: FoeDef in CFG.foes:
		var rig: CritterRig = CritterRig.for_def(f.critter)
		_check(f.critter.model != null and rig.body != null, "%s trae su modelo" % f.id)
		_check(f.icon != null and f.portrait != null, "%s tiene cara y retrato" % f.id)
		_check_body(f)
		_check(rig.eye_pos.size() == 2 and rig.xray != null, "%s: ojos y esqueleto" % f.id)
		_check((rig.armor != null) == (f.armor > 0.0), "%s: armadura si la lleva" % f.id)
		var tall: float = rig.height * f.scale
		if f.is_boss:
			_check(CFG.foe(f.minions) != null, "%s: jefe" % f.id)
			_check(tall > FortLayout.WALK_Y * 1.6, "%s pasa de la muralla (%.1f m)" % [f.id, tall])
		else:
			_check(tall > 1.0, "%s se ve (%.1f m)" % [f.id, tall])


## Esqueleto, animaciones, boca y voces.
func _check_body(f: FoeDef) -> void:
	var b := FoeBody.new()
	add_child(b)
	b.setup(f.critter, null)
	var need: Array[StringName] = [&"walk", &"idle", &"attack", &"claw", &"stun", &"flail"]
	if f.is_boss:
		need.append(&"roar")
	for id: StringName in need:
		_check(b.has(id), "%s tiene la animación %s" % [f.id, id])
	b.act(&"walk", 0.0, true)
	b.tick(1.0, 0.25)
	_check(is_equal_approx(b.phase(), 0.25), "%s: un cuarto de vuelta es un cuarto" % f.id)
	var shut: Vector3 = b.skeleton.get_bone_pose(b._jaw) * Vector3(0.0, 0.0, -0.2)
	b.mouth(1.0)
	var open: Vector3 = b.skeleton.get_bone_pose(b._jaw) * Vector3(0.0, 0.0, -0.2)
	_check(open.y < shut.y - 0.01, "%s abre la boca" % f.id)
	for kind: String in FoeVoices.NAMES:
		for i: int in FoeVoices.TAKES:
			_check(
				ResourceLoader.exists(FoeVoices.PATH % [f.critter.id, kind, i + 1]),
				"%s tiene voz (%s)" % [f.id, kind]
			)
	b.free()


func _check_save() -> void:
	var mine: Progression = GameState.progression
	var mana: int = mine.mana
	var levels: Dictionary = mine.upgrade_levels.duplicate()
	var old_path: String = DefenseSave.path
	DefenseSave.path = "user://defense_smoke.json"
	SaveSystem.enabled = true
	var r: DefenseRun = DefenseSave.begin(true)
	_check(GameState.progression != mine, "la defensa juega con su propia partida")
	GameState.progression.mana += 777
	for id: StringName in [&"levitation", &"free_flight"]:
		_check(GameState.progression.get_level(id) > 0, "se vuela desde el primer día (%s)" % id)
		_check(
			GameState.progression.get_level(id) < _node(id).get_max_level() or id == &"free_flight",
			"y se puede volar mejor (%s)" % id
		)
	var prices: Dictionary[int, bool] = {}
	for node: UpgradeNode in GameState.UPGRADES:
		if String(node.id).begins_with("awaken_"):
			prices[node.costs[0]] = true
			_check(node.prerequisites.is_empty(), "%s no pide otro elemento" % node.id)
	_check(prices.size() == 1, "todos los elementos cuestan lo mismo")
	r.day = 4
	for node: UpgradeNode in GameState.UPGRADES:
		if DefenseSave.BANNED.has(node.id):
			_check(not GameState.buy_upgrade(node), "%s no se compra aquí" % node.id)
	SaveSystem.save_game()
	SaveSystem.enabled = false
	DefenseSave.end()
	_check(GameState.progression == mine and mine.mana == mana, "y la del cristal vuelve intacta")
	_check(mine.upgrade_levels == levels, "con sus mejoras")
	_check(DefenseSave.saved_day() == 4, "la defensa guarda por qué día va")
	r = DefenseSave.begin(false)
	_check(r.day == 4 and GameState.progression.mana >= 777, "y se puede seguir")
	DefenseSave.end()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DefenseSave.path))
	DefenseSave.path = old_path


func _node(id: StringName) -> UpgradeNode:
	for node: UpgradeNode in GameState.UPGRADES:
		if node.id == id:
			return node
	return null


# --- La horda -------------------------------------------------------------------------------


func _open() -> void:
	_game = (load(SCENE) as PackedScene).instantiate()
	_game.fresh = true
	get_tree().root.add_child(_game)
	get_tree().current_scene = _game
	for i: int in 400:
		await get_tree().process_frame
		if i > 20 and LoadingCover.current == null:
			break
	_game.horde.clear(false)


func _close() -> void:
	_game.queue_free()
	for i: int in 3:
		await get_tree().process_frame
	_check(DefenseSave.run == null, "al salir se devuelve la partida del cristal")


## Adelanta la horda `sec` segundos sin esperar.
func _pass(sec: float) -> void:
	for i: int in ceili(sec / STEP):
		_game.horde._process(STEP)


func _start(id: StringName, at: float) -> Foe:
	_game.horde.clear(false)
	_game.run.day = 1
	_game.fort.refresh(true)
	_game.horde.start_day(1, WavePlan.build(CFG, 1))
	return _game.horde.send(CFG.foe(id), 0, at)


func _hit(f: Foe, amount: float, element: StringName = &"spark") -> int:
	return f.hurt(amount, Critter.Flavor.FIRE, element, true, Vector3.FORWARD)


func _stand(at: Vector3) -> void:
	_game._player.global_position = at
	_game._player.velocity = Vector3.ZERO
	for i: int in 3:
		await get_tree().process_frame


func _press_f() -> void:
	var e := InputEventAction.new()
	e.action = &"interact"
	e.pressed = true
	# Sin ventana no hay mira que capturar: como si se jugara con el ratón suelto.
	FreeMouse.active = true
	_game.sites._input(e)
	FreeMouse.active = false


## La primera noche, paso a paso: la cama espera, la torre del haz se levanta con F, las estrellas y
## a dormir. Y todo solar contesta a F desde abajo y desde arriba.
func _check_lesson() -> void:
	var run: DefenseRun = _game.run
	var sites: FortSites = _game.sites
	var lesson: FirstNight = _game._lesson
	await _stand(FortLayout.WAKE)
	_check(sites.current == null, "al despertar, F no duerme sin querer")
	_check(lesson.step == FirstNight.Step.BUILD and lesson.text != "", "lo primero, una torreta")
	_check(lesson._beam.visible, "con su haz de luz")
	await _stand(FortLayout.BED + Vector3(0.0, 0.2, 1.9))
	_check(sites.current != null and sites.current.kind == FortSites.Kind.BED, "junto a la cama")
	_press_f()
	_check(_game.phase == Defense.Phase.NIGHT, "la cama espera a que se levante algo")
	for i: int in DefenseRun.TURRETS:
		var c: Vector3 = FortLayout.corner_frame(i).origin
		await _stand(c * 0.82 + Vector3.UP * 0.2)
		_check(sites.on_empty_plot() and sites.current.index == i, "solar %d desde el patio" % i)
		await _stand(c * 0.95 + Vector3.UP * (FortLayout.WALK_Y + 0.1))
		_check(sites.on_empty_plot() and sites.current.index == i, "solar %d desde arriba" % i)
	await _stand(FortLayout.corner_frame(FirstNight.FIRST_PLOT).origin * 0.82 + Vector3.UP * 0.2)
	_press_f()
	_check(run.turret_types[FirstNight.FIRST_PLOT] >= 0, "F levanta la primera torreta")
	await _stand(FortLayout.WAKE)
	_check(lesson.step == FirstNight.Step.STARS, "luego, las estrellas")
	Events.grimoire_opened.emit()
	await _stand(FortLayout.WAKE)
	_check(lesson.step == FirstNight.Step.SLEEP and not sites.bed_waits, "y a dormir")
	# De día, el solar vacío dice por qué no se construye.
	run.night = false
	await _stand(FortLayout.trap_at(0) + Vector3.UP * 0.2)
	_check(sites.current == null and sites.prompt() != "", "de día, el círculo se explica")
	run.night = true


## Levantar algo se ve: mientras dura la obra no hay cartel, y al acabar el arma está en su sitio.
func _check_works() -> void:
	var fort: Fortress = _game.fort
	_game.run.stone = 999
	await _stand(FortLayout.corner_frame(2).origin * 0.82 + Vector3.UP * 0.2)
	await _until(func() -> bool: return not fort.works.busy(), 4.0)
	_press_f()
	_check(_game.run.turret_types[2] >= 0 and fort.works.busy(), "construir se anima")
	await get_tree().process_frame
	_check(_game.sites.prompt() == "", "sin cartel en medio de la obra")
	await _until(func() -> bool: return not fort.turrets[2].working(), 4.0)
	_check(not fort.works.busy() and not fort.turrets[2].working(), "y la obra se acaba")


## Los sueltos: van derechos al escudo por donde les pilla, ninguno lo atraviesa, y con él caído
## rodean la muralla sin cruzarla hasta dar con una puerta. Y persiguen al mago.
func _check_strays() -> void:
	_start(&"grumo", 40.0)
	_game.horde.clear(false)
	_game._player.global_position = FortLayout.WAKE
	_ring_of_strays(&"calabomba")
	var nearest: float = INF
	for i: int in 100:
		_pass(0.2)
		for f: Foe in _game.horde.standing():
			if not f.at_keep():
				nearest = minf(nearest, FortLayout.flat_length(f.global_position))
	_check(nearest >= FortLayout.DOME_R - 0.1, "ninguno atraviesa el escudo (%.1f m)" % nearest)
	_check(_game.fort.shield.ratio() < 1.0, "y lo golpean")
	_start(&"grumo", 40.0)
	_game.horde.clear(false)
	_game.fort.hurt_shield(1.0e6, Vector3.ZERO)
	_ring_of_strays(&"grumo")
	var deepest: float = -INF
	for i: int in 300:
		_pass(0.2)
		for f: Foe in _game.horde.standing():
			if f._route.off_road():
				deepest = maxf(deepest, FortLayout.inside_by(f.global_position))
	_check(deepest < 0.0, "sin escudo, tampoco cruzan la muralla (%.1f m)" % deepest)
	_check(_game.fort.keep_ratio() < 1.0, "pero entran por las puertas y suben al cristal")
	_start(&"grumo", 40.0)
	_game.horde.clear(false)
	var hunter: Foe = _game.horde.send_stray(CFG.foe(&"grumo"), 0, 0.6)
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


func _ring_of_strays(id: StringName) -> void:
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		var f: Foe = _game.horde.send_stray(CFG.foe(id), StrayPath.road_for(a, 2), a)
		_check(f != null and f.stray, "sale un suelto")


## El resumen del día: por encima de la mira, y un clic lo quita sin lanzar nada.
func _check_sheet() -> void:
	_game.horde.clear(false)
	_game.fort.refresh(true)
	_game.phase = Defense.Phase.DAY
	_game._win_day()
	_check(_game.sheet.is_open and _game.phase == Defense.Phase.DUSK, "sale el resumen")
	var over: bool = _game.sheet.get_index() > _game._hud.get_index()
	_check(over or _game.sheet.z_index > _game._hud.z_index, "por encima de la mira")
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	_game.sheet._input(e)
	await _until(func() -> bool: return false, 0.4)
	_check(_game.sheet.is_open, "el clic del último hechizo no lo quita")
	# El jefe de antes deja el tiempo a cámara lenta: se cuenta con el reloj del resumen.
	await _until(func() -> bool: return _game.sheet._t > DaySheet.DEAF, 5.0)
	_game.sheet._input(e)
	await _until(func() -> bool: return not _game.sheet.is_open, 5.0)
	_check(not _game.sheet.is_open, "un clic lo quita")
	_check(_game.phase != Defense.Phase.DUSK, "y se hace de noche")


## Lo que pesa cada uno: los hechizos cuentan para el mago y le devuelven Reserva; una torreta a
## tope pega bastante menos que una mano.
func _check_share() -> void:
	var f: Foe = _start(&"trol", 40.0)
	GameState.reserve.value = 10.0
	_game.fort.smite(f, 6.0, Critter.Flavor.EARTH, &"earth", Vector3.UP)
	_check(is_equal_approx(GameState.reserve.value, 10.0), "el castillo no devuelve Reserva")
	_hit(f, 6.0)
	_check(GameState.reserve.value > 12.0, "acertar devuelve Reserva")
	_check(is_equal_approx(_game.horde.mage_ratio(), 0.5), "el daño se reparte bien")
	var top: int = CFG.turret_power.size() - 1
	for t: TurretDef in CFG.turrets:
		var dps: float = t.power * CFG.turret_power[top] * CFG.turret_haste[top] / t.interval_sec
		_check(dps < 0.5, "%s a tope ayuda, no gana (%.2f golpes/s)" % [t.id, dps])


## Asomado al adarve se ve (y se le da) a quien golpea el escudo, también desde las esquinas.
func _check_lean() -> void:
	var foes: Array[Foe] = [_start(&"grumo", 46.0)]
	for i: int in 3:
		foes.append(_game.horde.send(CFG.foe(&"grumo"), 0, 46.0))
	_pass(6.0)
	for i: int in 3:
		await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = _game._player.get_world_3d().direct_space_state
	for x: float in [-12.0, -2.5, 0.0, 2.5, 12.0]:
		var out: float = 2.4 if absf(x) > 10.0 else 0.8
		var eye := Vector3(x, FortLayout.WALK_Y + 1.6, FortLayout.APOTHEM + out)
		for f: Foe in foes:
			var q := PhysicsRayQueryParameters3D.create(eye, f.center(), 1)
			_check(space.intersect_ray(q).is_empty(), "desde x=%.1f se le da" % x)


## Cada papel llega y golpea el escudo, también el que vuela; con él caído, todos llegan al cristal.
func _check_roles() -> void:
	for def: FoeDef in CFG.foes:
		if def.is_boss:
			continue
		var f: Foe = _start(def.id, 52.0)
		_check(f.is_alive() and not f.is_attacking(), "%s sale andando" % def.id)
		_pass(20.0)
		_check(_game.fort.shield.ratio() < 1.0, "%s golpea el escudo" % def.id)
		_check(_game.fort.keep_ratio() >= 1.0, "%s no llega al cristal" % def.id)
		_check(
			f.is_alive() == (def.attack != FoeDef.Attack.BLAST),
			"%s: sólo revienta la bomba" % def.id
		)
		if f.is_alive():
			_hit(f, 1.0e6)
			_check(not f.is_alive(), "%s muere" % def.id)
	for def: FoeDef in CFG.foes:
		var f: Foe = _start(def.id, 44.0)
		_game.fort.hurt_shield(1.0e6, Vector3.ZERO)
		_check(not _game.fort.shield_up(), "el escudo cae")
		var up: bool = false
		for i: int in 60:
			_pass(1.0)
			up = up or f.at_the_crystal()
			if _game.fort.keep_ratio() < 1.0:
				break
		_check(_game.fort.keep_ratio() < 1.0, "%s le da al cristal" % def.id)
		_check(up == not(def.is_boss or f.flying() or f.ranged()), "%s sube si debe" % def.id)
	# Quien sale de la azotea a empujones cae al patio y vuelve a subir.
	var shoved: Foe = _start(&"grumo", 44.0)
	_game.fort.hurt_shield(1.0e6, Vector3.ZERO)
	for i: int in 40:
		_pass(1.0)
		if shoved.at_the_crystal():
			break
	shoved.shove(shoved.global_position * Vector3(3.0, 0.0, 3.0))
	var low: float = INF
	for i: int in 60:
		_pass(STEP)
		low = minf(low, shoved.global_position.y)
	_check(low < 1.0, "cae al patio (%.1f m)" % low)
	# Una calabomba reventada lejos se lleva a los suyos.
	var bomb: Foe = _start(&"calabomba", 70.0)
	var pals: Array[Foe] = []
	for i: int in 3:
		pals.append(_game.horde.send(CFG.foe(&"grumo"), 0, 70.0))
	_hit(bomb, 1.0e6)
	_pass(1.5)
	_check(
		pals.all(func(p: Foe) -> bool: return not p.is_alive()), "la calabomba barre a los suyos"
	)


func _check_armor() -> void:
	var f: Foe = _start(&"ariete", 70.0)
	_check(f.shell.armor.visible and f.armor > 0.0, "el carnero sale con su armadura")
	var hp: float = f.hp
	_hit(f, 2.0)
	_check(is_equal_approx(hp - f.hp, 1.0), "que se come la mitad del golpe")
	var armor: float = f.armor
	_hit(f, 2.0, &"earth")
	_check(is_equal_approx(armor - f.armor, 4.0), "y la Tierra la rompe el doble")
	f.hp = f.max_hp
	_hit(f, f.armor * 0.5 + 0.1, &"arcane")
	_check(f.armor <= 0.0 and not f.shell.armor.visible, "y al romperse, se le cae")


## Los escudos de cada día: siempre los mismos, y nunca de un elemento que el mago no tenga.
func _check_ward_days() -> void:
	var seen: Dictionary[StringName, bool] = {}
	var one: Array[StringName] = [&"spark"]
	var some: Array[StringName] = [&"spark", &"frost", &"wind"]
	var all: Array[StringName] = []
	for el: ElementDef in SpellCaster.ELEMENTS:
		all.append(el.id)
	for day: int in range(1, 31):
		_check(FoeWard.elements_for(CFG, day, one) == one, "con sólo Chispa, sólo Chispa")
		for id: StringName in FoeWard.elements_for(CFG, day, some):
			_check(some.has(id), "día %d: ningún escudo sin su elemento" % day)
		var list: Array[StringName] = FoeWard.elements_for(CFG, day, all)
		_check(list == FoeWard.elements_for(CFG, day, all), "día %d: siempre los mismos" % day)
		_check(list.size() == CFG.ward_kinds(day), "día %d: los que tocan" % day)
		if day <= CFG.last_day:
			for id: StringName in list:
				seen[id] = true
	_check(seen.size() == all.size(), "en quince días salen los seis elementos")
	_check(not WavePlan.build(CFG, 5).has_wards(CFG), "los primeros días, sin escudos")
	_check(WavePlan.build(CFG, 8).has_wards(CFG), "y luego sí")


## El escudo: lo que no es su elemento rebota (ni daño ni castigo), el suyo lo rompe a golpes, da
## igual lo que pegue, y un combinado que lo lleve vale por varios.
func _check_wards() -> void:
	var f: Foe = _start(&"trol", 60.0)
	_check(not f.ward.is_up(), "los primeros días el trol va sin escudo")
	f.ward.wrap(f, &"frost", 4)
	_check(f.ward.is_up() and f.ward.visible, "el escudo se levanta")
	_check(_hit(f, 50.0) == 0 and f.hp == f.max_hp, "otro elemento rebota")
	_check(f.ward.left == 4.0, "sin gastarlo")
	f.stun(1.0)
	f.burn(5.0, 1.0)
	_check(f._stun_t <= 0.0 and f._burn_t <= 0.0, "y no hay castigo que valga")
	_hit(f, 0.1, &"frost")
	_check(f.ward.left == 3.0, "cada golpe del suyo cuenta uno, por flojo que sea")
	_game.fort.smite(f, 5.0, Critter.Flavor.FROST, &"frost", Vector3.UP)
	_check(f.ward.left == 3.0 - CFG.ward_castle_hits, "una torreta ayuda menos")
	_hit(f, 1.0, &"frost")
	_hit(f, 1.0, &"frost")
	_check(f.ward.is_up() and f.hp == f.max_hp, "mientras aguanta, no pasa nada")
	_check(_hit(f, 3.0, &"frost") > 0, "el golpe que lo rompe ya duele")
	_check(not f.ward.is_up() and not f.ward.visible and f._stun_t > 0.0, "y lo deja aturdido")
	_check(f.hp < f.max_hp * (1.0 - CFG.ward_break_share * f.foe.control), "y los pedazos duelen")
	_check(_hit(f, 3.0) > 0, "sin escudo, vale todo")
	# Por el camino de los hechizos: un combinado que lleva el elemento, y uno que no.
	f = _start(&"trol", 60.0)
	f.ward.wrap(f, &"frost", 6)
	_shoot(f, _recipe_with(&"frost", &""))
	_check(f.ward.left == 6.0 - CFG.ward_combo_hits, "un combinado con Escarcha vale por varios")
	var other := _shoot(f, _recipe_with(&"spark", &"frost"))
	_check(f.ward.left == 6.0 - CFG.ward_combo_hits, "uno sin ella, rebota")
	_check(other.ward == SpellHit.Ward.BOUNCED, "y se dice")
	_game.target.dig(f.center(), Vector3.UP, 1.0, true)
	_check(f.ward.left == 5.0 - CFG.ward_combo_hits, "las Artes valen contra cualquiera")
	f.expire(Critter.Flavor.ARCANE)
	_check(not f.ward.is_up(), "al reventar se va el escudo")
	# Los jefes lo vuelven a levantar, de otro elemento.
	var boss: Foe = _start(&"dragon", 60.0)
	_check(not boss.ward.is_up(), "antes de su día, tampoco los jefes")
	_game.run.day = CFG.last_day
	for id: StringName in [&"awaken_frost", &"awaken_bolt", &"awaken_earth"]:
		GameState.progression.upgrade_levels[id] = 1
	_game.horde.start_day(CFG.last_day, WavePlan.build(CFG, CFG.last_day))
	_hit(boss, boss.max_hp * 0.3 + boss.armor)
	_check(boss.ward.is_up(), "un jefe herido levanta escudo")
	var was: StringName = boss.ward.element
	_hit(boss, 1.0, FoeWard.ANY)
	boss.ward.drop()
	_hit(boss, boss.max_hp * 0.3)
	_check(boss.ward.is_up() and boss.ward.element != was, "y el siguiente es de otro elemento")
	for id: StringName in [&"awaken_frost", &"awaken_bolt", &"awaken_earth"]:
		GameState.progression.upgrade_levels.erase(id)
	_game.horde.clear(false)


## Un combinado de dos manos que lleva `has` y no `without`.
func _recipe_with(has: StringName, without: StringName) -> SpellRecipe:
	for r: SpellRecipe in SpellCaster.RECIPES:
		if r.elements.size() == 2 and r.elements.has(has) and not r.elements.has(without):
			return r
	return null


func _shoot(f: Foe, recipe: SpellRecipe) -> SpellHit:
	var hit := SpellHit.new()
	hit.recipe = recipe
	hit.tier = recipe.tier
	hit.element = recipe.elements[0]
	hit.damage = 3
	hit.position = f.center()
	hit.normal = Vector3.UP
	_game.target.receive_hit(hit)
	return hit


## El chamán escuda a los de al lado mientras viva.
func _check_shaman() -> void:
	var priest: Foe = _start(&"chaman", 60.0)
	var pal: Foe = _game.horde.send(CFG.foe(&"grumo"), 0, 62.0)
	_game._player.global_position = FortLayout.WAKE
	_check(not pal.ward.is_up(), "sin escudo de salida")
	for i: int in 30 * 8:
		_pass(STEP)
		if pal.ward.is_up():
			break
	_check(pal.ward.is_up() and not priest.ward.is_up(), "el chamán escuda a los suyos")
	_check(pal.ward.element == &"spark", "con un elemento que el mago tiene")
	_game.horde.clear(false)


func _boss_help(f: Foe) -> void:
	var n: int = _game.horde.count_alive()
	f.armor = 0.0
	_hit(f, f.max_hp * 0.3)
	_check(_game.horde.count_alive() == n + f.foe.minion_count, "%s llama a los suyos" % f.foe.id)
	_hit(f, f.max_hp * 0.05)
	_check(_game.horde.count_alive() == n + f.foe.minion_count, "%s: una vez por cuarto" % f.foe.id)


func _check_king() -> void:
	var f: Foe = _start(&"gelaton", 50.0)
	var top: float = 0.0
	for i: int in 300:
		_pass(STEP)
		top = maxf(top, f._model.position.y)
	_check(top > 3.0, "el Rey salta (%.1f m)" % top)
	_check(_game.fort.shield.ratio() < 1.0, "y cae sobre el escudo")
	_boss_help(f)


func _check_snail() -> void:
	var f: Foe = _start(&"caracolosa", 68.0)
	_pass(22.0)
	var out: float = f.global_position.z - FortLayout.DOME_R
	_check(out > 15.0, "Caracolosa se queda lejos (%.0f m)" % out)
	_check(_game.fort.shield.ratio() < 1.0, "sus peñascos dan en el escudo")
	_check(_game.fort.keep_ratio() >= 1.0, "y ninguno pasa por encima")
	_boss_help(f)


func _check_dragon() -> void:
	var f: Foe = _start(&"dragon", 47.0)
	_pass(2.6)
	_check(_game.horde._breath.visible, "el dragón echa fuego")
	_pass(3.0)
	_check(_game.fort.shield.ratio() < 1.0, "que derrite el escudo")
	_boss_help(f)
	_check(_game.fort.turrets[0]._hush_t > 0.0, "su bramido calla las torretas")
	_hit(f, 1.0e9)
	_pass(2.0)
	_check(not f.is_alive(), "y se le puede matar")


## El mago que se arrima, cobra: empujón y Reserva; sin Reserva, aturdido.
func _check_claws() -> void:
	var mage: Player = _game._player
	var hurt: MageHurt = _game.horde.mage
	var home: Vector3 = mage.global_position
	for def: FoeDef in CFG.foes:
		mage.global_position = home
		var f: Foe = _start(def.id, 60.0)
		GameState.reserve.fill()
		var n: int = hurt.hits
		_pass(2.0)
		_check(hurt.hits == n, "%s no le pega de lejos" % def.id)
		mage.velocity = Vector3.ZERO
		hurt._safe_t = 0.0
		for i: int in 120:
			# Se queda pegado a él, esté donde esté.
			var to: Vector3 = f.global_basis.z * -(f.body_radius() + def.claw_reach * 0.6)
			var at: Vector3 = f.center() + to
			mage.global_position = Vector3(at.x, maxf(at.y - 0.9, 0.1), at.z)
			_pass(STEP)
			if hurt.hits > n:
				break
		_check(hurt.hits > n, "%s le pega al mago que se arrima" % def.id)
		_check(GameState.reserve.ratio() < 1.0, "%s le quita Reserva" % def.id)
		_check(mage.velocity.length() > 3.0, "%s lo empuja" % def.id)
		_check(GameState.reserve.dazed <= 0.0, "%s: con Reserva, no aturde" % def.id)
	# Con la Reserva seca, se queda sin lanzar un momento.
	hurt._safe_t = 0.0
	GameState.reserve.value = 0.0
	hurt.hit(mage.global_position + Vector3.FORWARD, 8.0, 5.0)
	GameState.reserve.value = 50.0
	_check(GameState.reserve.dazed > 1.0, "sin Reserva, el golpe aturde")
	_check(not GameState.reserve.can_afford(1.0), "y aturdido no se lanza")
	GameState.reserve.tick(MageHurt.DAZE_SEC + 0.1)
	_check(GameState.reserve.can_afford(1.0), "hasta que se le pasa")
	# Bajo el escudo, los de fuera no lo tocan; sin escudo, sólo tapa la muralla.
	var guard: Foe = _start(&"trol", FortLayout.DOME_R + 1.0)
	_pass(0.1)
	var near: Vector3 = guard.global_position.normalized() * (FortLayout.DOME_R - 0.6)
	_check(not guard._reaches(near), "el escudo protege del trol")
	_game.fort.hurt_shield(1.0e6, Vector3.ZERO)
	_check(guard._reaches(near), "sin escudo, no")
	mage.global_position = home
	mage.velocity = Vector3.ZERO
	_game.horde.clear(false)


# --- Hechizos -------------------------------------------------------------------------------


func _stage(at: float) -> Array[Foe]:
	_game.horde.clear(false)
	_game.horde.start_day(1, WavePlan.build(CFG, 1))
	var out: Array[Foe] = []
	for i: int in 5:
		var f: Foe = _game.horde.send(CFG.foe(&"trol"), 0, at + float(i) * 1.5)
		f.max_hp = 1.0e7
		f.hp = 1.0e7
		f.stun(60.0)
		f._stun_t = 60.0
		out.append(f)
	return out


## Que la física vea dónde están (la mira es un rayo) y que se le pasen las recargas.
func _settle(caster: SpellCaster, target: Foe) -> void:
	caster._cooldown = PackedFloat32Array([0.0, 0.0])
	GameState.reserve.fill()
	# Al salir se apartan unos de otros: se apunta cuando ya están en su sitio.
	await get_tree().create_timer(0.4, true, false, true).timeout
	_look_at(target)
	for i: int in 3:
		await get_tree().physics_frame


func _look_at(f: Foe) -> void:
	var p: Player = _game._player
	p.global_position = Vector3(0.0, Valley.ground_height(0.0, 36.0) + 0.1, 36.0)
	p.velocity = Vector3.ZERO
	var to: Vector3 = f.center() - p.get_camera().global_position
	p.rotation.y = atan2(-to.x, -to.z)
	(p.get_node(^"Head") as Node3D).rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _lost(foes: Array[Foe]) -> float:
	var n: float = 0.0
	for f: Foe in foes:
		n += 1.0e7 - f.hp
	return n


## Los que siguen la mira (Plasma y Tormenta de Arena), apuntados justo a un bicho y sin que quede
## nada en marcha de otro hechizo que haga el daño por ellos.
func _check_beams() -> void:
	var caster: SpellCaster = _game._player.get_caster()
	for id: StringName in [&"awaken_frost", &"awaken_bolt", &"awaken_earth", &"awaken_wind"]:
		GameState.progression.upgrade_levels[id] = 1
	caster.set_debug_level(8)
	_look_at(_stage(52.0)[0])
	await _until(func() -> bool: return false, 0.7)
	for r: SpellRecipe in SpellCaster.RECIPES:
		if r.is_reaction or r.elements.size() != 2:
			continue
		if r.delivery not in [SpellRecipe.Delivery.BEAM, SpellRecipe.Delivery.TWISTER]:
			continue
		var foes: Array[Foe] = _stage(52.0)
		for h: int in 2:
			for k: int in SpellCaster.ELEMENTS.size():
				if SpellCaster.ELEMENTS[k].id == r.elements[h]:
					caster.hand_element[h] = k
		await _settle(caster, foes[0])
		_check(caster.try_begin_combine(), "%s: se juntan las manos" % r.id)
		await get_tree().create_timer(r.charge_sec + 0.2).timeout
		caster.try_release_combine()
		await _until(func() -> bool: return _lost(foes) > 0.0, 5.0)
		_check(_lost(foes) > 0.0, "%s apuntada a un bicho le hace daño" % r.id)
		await get_tree().create_timer(3.0 + r.beam_sec).timeout


func _check_recipes() -> void:
	var p: Player = _game._player
	var caster: SpellCaster = p.get_caster()
	for id: StringName in [
		&"awaken_frost", &"awaken_bolt", &"awaken_earth", &"awaken_arcane", &"awaken_wind"
	]:
		GameState.progression.upgrade_levels[id] = 1
	caster.set_debug_level(8)
	# Con el mago ya quieto en el suelo.
	_look_at(_stage(52.0)[0])
	await _until(func() -> bool: return false, 0.7)
	for i: int in SpellCaster.ELEMENTS.size():
		var foes: Array[Foe] = _stage(52.0)
		_look_at(foes[0])
		caster.hand_element[0] = i
		await _settle(caster, foes[0])
		caster.try_cast(0)
		await _until(func() -> bool: return _lost(foes) > 0.0, 4.0)
		_check(_lost(foes) > 0.0, "%s suelto hace daño" % SpellCaster.ELEMENTS[i].id)
	for r: SpellRecipe in SpellCaster.RECIPES:
		if r.is_reaction:
			continue
		var foes: Array[Foe] = _stage(52.0)
		_look_at(foes[0])
		for h: int in 2:
			for k: int in SpellCaster.ELEMENTS.size():
				if SpellCaster.ELEMENTS[k].id == r.elements[h]:
					caster.hand_element[h] = k
		await _settle(caster, foes[0])
		_check(caster.try_begin_combine(), "%s: se juntan las manos" % r.id)
		await get_tree().create_timer(r.charge_sec + 0.2).timeout
		caster.try_release_combine()
		await _until(func() -> bool: return _lost(foes) > 0.0, 9.0)
		_check(_lost(foes) > 0.0, "%s hace daño a la horda" % r.id)
		await get_tree().create_timer(0.8 + r.beam_sec).timeout


func _check_arts() -> void:
	var arts: SpellArts = _game._player.get_caster().arts
	for i: int in SpellArts.DEFS.size():
		var d: ArtDef = SpellArts.DEFS[i]
		GameState.progression.upgrade_levels[d.unlock_upgrade] = 1
		var foes: Array[Foe] = _stage(52.0)
		_look_at(foes[0])
		await _settle(_game._player.get_caster(), foes[0])
		_check(arts.try_begin(i), "%s: sale" % d.id)
		await get_tree().create_timer(0.5, true, false, true).timeout
		await _play_art(arts, d)
		await _until(func() -> bool: return _lost(foes) > 0.0, 14.0)
		if arts.is_channeling():
			arts.finish()
			await _until(func() -> bool: return _lost(foes) > 0.0, 6.0)
		_check(_lost(foes) > 0.0, "%s hace daño a la horda" % d.id)
		await get_tree().create_timer(1.5, true, false, true).timeout


## Las que piden algo del jugador: apretar, dibujar o trazar.
func _play_art(arts: SpellArts, d: ArtDef) -> void:
	var art: Object = arts.art(d.id)
	match d.id:
		&"constellation":
			var pips: Vector2i = art.call(&"pips")
			art.call(&"point", art.call(&"star_uv", 0))
			art.call(&"press", true)
			for k: int in range(1, pips.y):
				art.call(&"point", art.call(&"star_uv", k))
				await get_tree().process_frame
		&"dimensional_cut":
			art.call(&"point", Vector2(0.3, 0.5))
			art.call(&"start_cut")
			for k: int in 8:
				art.call(&"point", Vector2(0.3 + 0.05 * float(k + 1), 0.5))
			art.call(&"end_cut")
			arts.finish()
		&"stone_titan":
			art.call(&"press", 0, true)
			art.call(&"press", 1, true)
		&"solar_forge":
			# Los dos clics: con uno no pasa de chispa.
			art.call(&"feed", true)
			art.call(&"press", true)
			await get_tree().create_timer(1.2, true, false, true).timeout
			arts.finish()
		&"hurricane_eye":
			for k: int in 180:
				art.call(&"swirl", Vector2.from_angle(float(k) * 0.35) * 12.0)
				await get_tree().process_frame


func _until(done: Callable, sec: float) -> void:
	var left: int = ceili(sec * 60.0)
	while left > 0 and not done.call():
		left -= 1
		await get_tree().process_frame
