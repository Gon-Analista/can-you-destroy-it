class_name FortSites
extends Node
## Los sitios del castillo donde se puede hacer algo con F: los seis solares, las tres puertas, la
## torre, las runas de los caminos y la cama. De noche se construye (y se duerme); de día, sólo
## levantar una puerta caída. Sabe cuál tiene el mago delante, qué cuesta y qué frase enseñar.

signal built(site: Site)
signal sleep_asked
signal refused(text: String)

enum Kind { TURRET, GATE, KEEP, TRAP, BED }

const BUILD_SFX: AudioStream = preload("res://audio/sfx/sfx_upgrade_buy_01.ogg")
const DENY_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_deny_01.ogg")
const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
const HAMMER_SFX: AudioStream = preload("res://audio/sfx/sfx_hit_rock_01.ogg")
# i18n
const GATE_NAMES: Array[String] = ["PUERTA SUR", "PUERTA ESTE", "PUERTA OESTE"]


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
## De día: el sitio por construir que se tiene delante, para decir que eso es de noche.
var asleep: Site

var _player: Player


func setup(p_run: DefenseRun, p_cfg: DefenseConfig, p_fort: Fortress, player: Player) -> void:
	run = p_run
	cfg = p_cfg
	fort = p_fort
	_player = player
	for i: int in DefenseRun.TURRETS:
		var c: Vector3 = FortLayout.corner_frame(i).origin
		_add(Kind.TURRET, i, c + Vector3.UP * (FortLayout.WALK_Y + 1.2), 6.6)
	for r: int in FortLayout.GATES:
		_add(Kind.GATE, r, FortLayout.road_dir(r) * FortLayout.APOTHEM + Vector3.UP * 2.2, 5.5)
		_add(Kind.TRAP, r, FortLayout.trap_at(r) + Vector3.UP * 0.8, 5.0)
	_add(Kind.KEEP, 0, Vector3(5.6, 1.8, 7.6), 3.6)
	_add(Kind.BED, 0, FortLayout.BED + Vector3.UP * 0.8, 2.3)


func _add(kind: Kind, index: int, at: Vector3, reach: float) -> void:
	var s := Site.new()
	s.kind = kind
	s.index = index
	s.at = at
	s.reach = reach
	sites.append(s)


func _process(_delta: float) -> void:
	current = _find(usable) if enabled else null
	asleep = _find(_empty_by_day) if enabled and current == null and not run.night else null


func _empty_by_day(s: Site) -> bool:
	match s.kind:
		Kind.TURRET:
			return run.turret_types[s.index] < 0
		Kind.TRAP:
			return run.trap_levels[s.index] == 0
	return false


func _find(fits: Callable) -> Site:
	var p: Vector3 = _player.global_position
	var fwd: Vector3 = -_player.global_basis.z
	var best: Site = null
	var best_k: float = INF
	for s: Site in sites:
		if not fits.call(s):
			continue
		var d := Vector3(s.at.x - p.x, 0.0, s.at.z - p.z)
		var l: float = d.length()
		if l > s.reach:
			continue
		# Entre dos a mano, el que se está mirando.
		var k: float = l - 3.0 * fwd.dot(d / maxf(l, 0.1))
		if k < best_k:
			best_k = k
			best = s
	return best


## Se puede hacer algo ahí ahora mismo (aunque no llegue la piedra).
func usable(s: Site) -> bool:
	if not run.night:
		return s.kind == Kind.GATE and not fort.gate_up(s.index)
	return s.kind == Kind.BED or cost(s) >= 0


## Lo que cuesta la siguiente obra de ese sitio (-1: ya está al máximo).
func cost(s: Site) -> int:
	match s.kind:
		Kind.TURRET:
			return run.turret_cost(s.index)
		Kind.GATE:
			return run.gate_cost(s.index) if run.night else cfg.rebuild_cost
		Kind.KEEP:
			return run.keep_cost()
		Kind.TRAP:
			return run.trap_cost(s.index)
	return 0


func affordable(s: Site) -> bool:
	return s.kind == Kind.BED or (cost(s) >= 0 and run.stone >= cost(s))


## Qué hace F aquí, en una línea.
func prompt() -> String:
	# Lo último que se compró aquí puede haberlo dejado al máximo.
	if current == null or not usable(current):
		return tr("AQUÍ SE CONSTRUYE DE NOCHE, CUANDO LA HORDA DESCANSA") if asleep else ""
	var s: Site = current
	var price: String = tr("%d DE PIEDRA") % cost(s)
	match s.kind:
		Kind.BED:
			if bed_waits:
				return tr("ANTES DE DORMIR, LEVANTA TU PRIMERA TORRETA")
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
		Kind.GATE:
			if not run.night:
				return tr("[F] LEVANTAR LA %s  ·  %s") % [tr(GATE_NAMES[s.index]), price]
			return (
				tr("[F] REFORZAR LA %s: %d > %d  ·  %s")
				% [
					tr(GATE_NAMES[s.index]),
					roundi(run.gate_max_hp(s.index)),
					roundi(cfg.gate_hp[run.gate_levels[s.index] + 1] * run.dream(&"walls")),
					price
				]
			)
		Kind.KEEP:
			return (
				tr("[F] REFORZAR LA TORRE: %d > %d  ·  %s")
				% [
					roundi(run.keep_max_hp()),
					roundi(cfg.keep_hp[run.keep_level + 1] * run.dream(&"walls")),
					price
				]
			)
	if run.trap_levels[s.index] == 0:
		return tr("[F] GRABAR UNA RUNA EN EL CAMINO  ·  %s") % price
	return tr("[F] MEJORAR LA RUNA A NIVEL %d  ·  %s") % [run.trap_levels[s.index] + 1, price]


## La segunda línea: qué hace la torreta que se va a levantar y cómo cambiarla, o que falta piedra.
func detail() -> String:
	if current != null and usable(current) and not affordable(current):
		var missing: int = cost(current) - run.stone
		return tr("TE FALTAN %d DE PIEDRA: GANAS MÁS CADA DÍA QUE AGUANTAS") % missing
	if current == null or current.kind != Kind.TURRET or run.turret_types[current.index] >= 0:
		return ""
	return "%s  ·  %s" % [tr("[Q] [E] OTRA"), tr(cfg.turrets[choice].tip)]


func on_empty_plot() -> bool:
	return current != null and current.kind == Kind.TURRET and run.turret_types[current.index] < 0


func _input(event: InputEvent) -> void:
	if current == null or not FreeMouse.playing():
		return
	if on_empty_plot():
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
			refused.emit(tr("ANTES DE DORMIR, LEVANTA TU PRIMERA TORRETA"))
			return false
		sleep_asked.emit()
		return true
	if not affordable(s):
		AudioDirector.play_sfx(DENY_SFX, -4.0)
		refused.emit(tr("TE FALTAN %d DE PIEDRA") % (cost(s) - run.stone))
		return false
	var done: bool = false
	match s.kind:
		Kind.TURRET:
			done = run.upgrade_turret(s.index, choice)
		Kind.GATE:
			if run.night:
				done = run.upgrade_gate(s.index)
			elif run.pay(cfg.rebuild_cost):
				fort.rebuild_gate(s.index)
				done = true
		Kind.KEEP:
			done = run.upgrade_keep()
		Kind.TRAP:
			done = run.upgrade_trap(s.index)
	if done:
		AudioDirector.play_sfx(HAMMER_SFX, -8.0, 0.8)
		AudioDirector.play_sfx(BUILD_SFX, -6.0)
		if run.night:
			fort.refresh()
		built.emit(s)
	return done
