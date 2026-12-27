class_name FortSites
extends Node
## Los sitios del castillo donde se puede hacer algo con F: los seis solares, los obeliscos del
## escudo y del cristal, las runas del campo, el cañón y la cama. Se construye de noche y también de
## día, con la horda encima (hay que arrimarse más); el cañón, de día, se dispara. Sabe cuál tiene
## el mago delante, qué cuesta y qué frase enseñar.

signal built(site: Site)
signal sleep_asked
signal refused(text: String)

enum Kind { TURRET, SHIELD, KEEP, TRAP, BED, CANNON }

const BUILD_SFX: AudioStream = preload("res://audio/sfx/sfx_upgrade_buy_01.ogg")
const DENY_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_deny_01.ogg")
const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
## De día hay que estar así de cerca (m) para que un solar haga caso: que no estorbe al pelear.
const DAY_REACH: float = 3.0
## Ni desde el patio se toca lo del adarve, ni al revés.
const STOREY: float = 4.5


class Site:
	extends RefCounted
	var kind: Kind
	var index: int = 0
	var at: Vector3
	var reach: float = 4.0


var sites: Array[Site] = []
var current: Site
var run: DefenseRun
var cfg: DefenseConfig
var fort: Fortress
## Puede el mago tocar nada ahora (ni soñando ni en la pantalla del día).
var enabled: bool = true
## Tipo de torreta que se levantaría en el próximo solar.
var choice: int = 0
## La primera noche, la cama espera a que se levante algo (ver `FirstNight`).
var bed_waits: bool = false

var _player: Player


func setup(p_run: DefenseRun, p_cfg: DefenseConfig, p_fort: Fortress, player: Player) -> void:
	run = p_run
	cfg = p_cfg
	fort = p_fort
	_player = player
	for i: int in DefenseRun.TURRETS:
		_add(Kind.TURRET, i, FortLayout.tower_foot(i) + Vector3.UP * 1.2, 4.4)
	for r: int in FortLayout.SECTORS:
		_add(Kind.TRAP, r, FortLayout.trap_at(r) + Vector3.UP * 0.8, 5.0)
	_add(Kind.SHIELD, 0, FortLayout.SHIELD_POST + Vector3.UP * 1.9, 3.8)
	_add(Kind.KEEP, 0, FortLayout.CRYSTAL_POST + Vector3.UP * 1.9, 3.8)
	_add(Kind.CANNON, 0, Vector3(0.0, FortLayout.WALK_Y + 1.2, FortLayout.CANNON.z - 4.2), 2.6)
	_add(Kind.BED, 0, FortLayout.BED + Vector3.UP * 0.8, 2.3)


func _add(kind: Kind, index: int, at: Vector3, reach: float) -> void:
	var s := Site.new()
	s.kind = kind
	s.index = index
	s.at = at
	s.reach = reach
	sites.append(s)


func _process(_delta: float) -> void:
	current = _find() if enabled and not fort.cannon.busy() else null


func _find() -> Site:
	var p: Vector3 = _player.global_position
	var fwd: Vector3 = -_player.global_basis.z
	var best: Site = null
	var best_k: float = INF
	for s: Site in sites:
		if not usable(s) or absf(s.at.y - p.y) > STOREY:
			continue
		var d := Vector3(s.at.x - p.x, 0.0, s.at.z - p.z)
		var l: float = d.length()
		if l > (s.reach if run.night else minf(s.reach, DAY_REACH)):
			continue
		# Entre dos a mano, el que se está mirando.
		var k: float = l - 3.0 * fwd.dot(d / maxf(l, 0.1))
		if k < best_k:
			best_k = k
			best = s
	return best


## Se puede hacer algo ahí ahora mismo (aunque no llegue la piedra).
func usable(s: Site) -> bool:
	if s.kind == Kind.BED:
		return run.night
	return fires(s) or raises(s) or cost(s) >= 0


## Es el cañón, es de día y aún no se ha disparado.
func fires(s: Site) -> bool:
	return s.kind == Kind.CANNON and not run.night and fort.cannon.ready_to_fire()


## Es el escudo y está caído: primero, levantarlo.
func raises(s: Site) -> bool:
	return s.kind == Kind.SHIELD and not run.night and not fort.shield_up()


## Lo que cuesta la siguiente obra de ese sitio (-1: ya está al máximo).
func cost(s: Site) -> int:
	if fires(s):
		return 0
	if raises(s):
		return cfg.rebuild_cost
	match s.kind:
		Kind.TURRET:
			return run.turret_cost(s.index)
		Kind.SHIELD:
			return run.shield_cost()
		Kind.KEEP:
			return run.keep_cost()
		Kind.TRAP:
			return run.trap_cost(s.index)
		Kind.CANNON:
			return run.cannon_cost()
	return 0


func affordable(s: Site) -> bool:
	return s.kind == Kind.BED or (cost(s) >= 0 and run.stone >= cost(s))


## Qué hace F aquí, en una línea.
func prompt() -> String:
	if fort.cannon.state == FortCannon.State.CHARGE:
		return tr("APUNTA AL CAMPO  ·  [F] BAJARTE SIN DISPARAR")
	# Lo último que se compró aquí puede haberlo dejado al máximo.
	if current == null or not usable(current):
		return ""
	if fort.works.busy():
		return ""
	var s: Site = current
	if fires(s):
		return tr("[F] DISPARAR EL CAÑÓN  ·  UNA VEZ AL DÍA")
	var price: String = tr("%d DE PIEDRA") % cost(s)
	match s.kind:
		Kind.BED:
			if bed_waits:
				return tr("CONSTRUYE UNA TORRETA ANTES DE DORMIR")
			return tr("[F] DORMIR HASTA EL DÍA %d") % run.day
		Kind.TURRET:
			if run.turret_types[s.index] < 0:
				return (
					tr("[F] LEVANTAR TORRETA DE %s  ·  %s")
					% [tr(cfg.turrets[choice].display_name).to_upper(), price]
				)
			var t: TurretDef = cfg.turrets[run.turret_types[s.index]]
			return (
				tr("[F] MEJORAR %s A NIVEL %d  ·  %s")
				% [tr(t.display_name).to_upper(), run.turret_levels[s.index] + 1, price]
			)
		Kind.SHIELD:
			if raises(s):
				return tr("[F] LEVANTAR EL ESCUDO  ·  %s") % price
			return (
				tr("[F] REFORZAR EL ESCUDO: %d > %d  ·  %s")
				% [
					roundi(run.shield_max_hp()),
					roundi(cfg.shield_hp[run.shield_level + 1] * run.dream(&"walls")),
					price
				]
			)
		Kind.KEEP:
			return (
				tr("[F] REFORZAR EL CRISTAL: %d > %d  ·  %s")
				% [
					roundi(run.keep_max_hp()),
					roundi(cfg.keep_hp[run.keep_level + 1] * run.dream(&"walls")),
					price
				]
			)
		Kind.CANNON:
			return tr("[F] MEJORAR EL CAÑÓN A NIVEL %d  ·  %s") % [run.cannon_level + 2, price]
	if run.trap_levels[s.index] == 0:
		return tr("[F] GRABAR UNA RUNA EN EL CAMPO  ·  %s") % price
	return tr("[F] MEJORAR LA RUNA A NIVEL %d  ·  %s") % [run.trap_levels[s.index] + 1, price]


## La segunda línea: qué hace la torreta que se va a levantar y cómo cambiarla, o que falta piedra.
func detail() -> String:
	if current != null and usable(current) and not affordable(current):
		var missing: int = cost(current) - run.stone
		return tr("TE FALTAN %d DE PIEDRA") % missing
	if current != null and current.kind == Kind.CANNON and not fires(current):
		return tr("RAYO MÁS ANCHO Y MÁS LARGO")
	if (
		fort.works.busy()
		or current == null
		or current.kind != Kind.TURRET
		or run.turret_types[current.index] >= 0
	):
		return ""
	return "%s  ·  %s" % [tr("[Q] [E] OTRA"), tr(cfg.turrets[choice].tip)]


func on_empty_plot() -> bool:
	return current != null and current.kind == Kind.TURRET and run.turret_types[current.index] < 0


func _input(event: InputEvent) -> void:
	if not FreeMouse.playing():
		return
	if fort.cannon.busy():
		if event.is_action_pressed(&"interact"):
			fort.cannon.cancel()
			get_viewport().set_input_as_handled()
		return
	if current == null:
		return
	# De día, Q y E son para la magia salvo que de verdad se pueda construir ahí.
	if on_empty_plot() and (run.night or affordable(current)):
		var step: int = 0
		if event.is_action_pressed(&"cycle_element_left"):
			step = -1
		elif event.is_action_pressed(&"cycle_element_right"):
			step = 1
		if step != 0:
			choice = posmod(choice + step, cfg.turrets.size())
			AudioDirector.play_sfx(TICK_SFX, -6.0)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"interact"):
		act(current)
		get_viewport().set_input_as_handled()


## Hace lo que toque en `s`. True si se hizo.
func act(s: Site) -> bool:
	if s.kind == Kind.BED:
		if bed_waits:
			AudioDirector.play_sfx(DENY_SFX, -4.0)
			refused.emit(tr("CONSTRUYE UNA TORRETA ANTES DE DORMIR"))
			return false
		sleep_asked.emit()
		return true
	if fires(s):
		return fort.cannon.operate()
	if not affordable(s):
		AudioDirector.play_sfx(DENY_SFX, -4.0)
		refused.emit(tr("TE FALTAN %d DE PIEDRA") % (cost(s) - run.stone))
		return false
	var done: bool = false
	match s.kind:
		Kind.TURRET:
			done = run.upgrade_turret(s.index, choice)
		Kind.SHIELD:
			if raises(s):
				if run.pay(cfg.rebuild_cost):
					fort.rebuild_shield()
					built.emit(s)
					AudioDirector.play_sfx(BUILD_SFX, -6.0)
					return true
				return false
			done = run.upgrade_shield()
		Kind.KEEP:
			done = run.upgrade_keep()
		Kind.TRAP:
			done = run.upgrade_trap(s.index)
		Kind.CANNON:
			done = run.upgrade_cannon()
	if done:
		AudioDirector.play_sfx(BUILD_SFX, -6.0)
		if run.night:
			fort.refresh()
		else:
			fort.improve(s.kind, s.index)
		fort.show_work(s.kind, s.index)
		built.emit(s)
	return done
