class_name DayDirector
extends Node
## Quién sale y cuándo durante el día (modo de defensa): sigue el `WavePlan` y le pone el pulso de
## los buenos juegos de hordas: una oleada entra, crece, se rompe, y hay un respiro antes de la
## siguiente. Si se limpia deprisa, la próxima llega antes; nunca se quedan sin aire los que van
## justos. Con la campana (`HordeBell`) el mago puede llamar las que quiera sin esperar: se acumulan
## y salen todas de una, y a cambio sueltan más. Al caer el último, el día está ganado.

signal wave_started(index: int, total: int)
## Han llamado una oleada más: `stack` van juntas a la espera.
signal called(stack: int)
## Salen de golpe las `count` que se habían llamado.
signal unleashed(count: int)
signal day_won

const HORN_SFX: AudioStream = preload("res://audio/sfx/sfx_bells_peal_01.ogg")
const STAR_SFX: AudioStream = preload("res://audio/sfx/sfx_star_rain_cast_01.ogg")


## Una oleada que está saliendo.
class Flow:
	extends RefCounted
	var spawns: Array[WavePlan.Spawn] = []
	var t: float = 0.0
	var next: int = 0
	## Cuánto maná de más sueltan los suyos.
	var bounty: float = 1.0


var horde: Horde
var fort: Fortress
var cfg: DefenseConfig
var run: DefenseRun
var plan: WavePlan
var running: bool = false
## La última oleada que ha empezado a salir (-1: ninguna).
var wave: int = -1
## Las que se han llamado con la campana y aún no han salido, y las que ya se llamaron hoy.
var pending: int = 0
var called_today: int = 0

var _flows: Array[Flow] = []
var _gap: float = 0.0
var _call_t: float = 0.0
var _left_weight: float = 0.0
var _sent: int = 0
var _all: int = 1


func start(p_plan: WavePlan) -> void:
	plan = p_plan
	wave = -1
	pending = 0
	called_today = 0
	_flows.clear()
	_sent = 0
	_all = maxi(plan.count(), 1)
	_gap = cfg.first_wave_sec
	running = true


func stop() -> void:
	running = false
	pending = 0


## Oleadas que quedan por salir, sin contar las ya llamadas.
func left() -> int:
	return maxi(plan.waves.size() - 1 - wave - pending, 0) if plan and running else 0


## Una campanada: se suma una oleada a las que saldrán juntas. False si ya no quedan.
func call_wave() -> bool:
	if left() <= 0:
		return false
	pending += 1
	called_today += 1
	_call_t = cfg.call_delay_sec
	called.emit(pending)
	return true


## Lo que falta (0..1) para que salgan las llamadas.
func call_left() -> float:
	return clampf(_call_t / maxf(cfg.call_delay_sec, 0.01), 0.0, 1.0) if pending > 0 else 0.0


## Segundos hasta la siguiente oleada (0 si no hay cuenta atrás).
func countdown() -> float:
	return _gap if running and pending == 0 and left() > 0 and _flows.is_empty() else 0.0


## Lo que lleva del día (0..1): mueve el sol.
func progress() -> float:
	if plan == null:
		return 0.0
	return clampf(float(_sent - horde.count_alive()) / float(_all), 0.0, 1.0)


func _process(delta: float) -> void:
	if not running:
		return
	for f: Flow in _flows:
		f.t += delta
		_spawn(f)
	_flows = _flows.filter(func(f: Flow) -> bool: return f.next < f.spawns.size())
	if pending > 0:
		_call_t -= delta
		if _call_t <= 0.0:
			_unleash()
		return
	if not _flows.is_empty():
		return
	var alive: Array[Foe] = horde.standing()
	if wave >= plan.waves.size() - 1:
		if alive.is_empty():
			running = false
			day_won.emit()
		return
	_gap -= delta
	if wave >= 0 and _gap > cfg.early_gap_sec:
		var weight: float = 0.0
		for f: Foe in alive:
			weight += f.foe.weight
		if weight <= _left_weight * cfg.next_wave_at:
			_gap = cfg.early_gap_sec
	if _gap <= 0.0:
		_left_weight = 0.0
		_start_wave(1.0)


## Todas las llamadas, a la vez: cuantas más juntas, más suelta cada una.
func _unleash() -> void:
	var n: int = pending
	pending = 0
	_left_weight = 0.0
	for k: int in n:
		_start_wave(1.0 + cfg.call_bounty * float(n))
	unleashed.emit(n)


func _start_wave(bounty: float) -> void:
	wave += 1
	_gap = cfg.wave_gap_sec
	var f := Flow.new()
	f.spawns = plan.waves[wave].spawns
	f.bounty = bounty
	_flows.append(f)
	for s: WavePlan.Spawn in f.spawns:
		_left_weight += s.foe.weight
	AudioDirector.play_sfx(HORN_SFX, -9.0, 0.72)
	wave_started.emit(wave, plan.waves.size())
	for k: int in roundi(run.dream(&"star", 0.0)):
		get_tree().create_timer(9.0 + 3.5 * float(k)).timeout.connect(_guardian_star)


func _spawn(f: Flow) -> void:
	while f.next < f.spawns.size() and f.spawns[f.next].at <= f.t:
		if not horde.has_room():
			return
		var s: WavePlan.Spawn = f.spawns[f.next]
		var foe: Foe = horde.send(s.foe, s.x, FortLayout.SPAWN_Z, s.group, s.stray)
		foe.bounty = f.bounty
		f.next += 1
		_sent += 1


## Sueño «Estrella de la guarda»: cae sobre el que más vida tiene.
func _guardian_star() -> void:
	var best: Foe = null
	for f: Foe in horde.standing():
		if best == null or f.hp > best.hp:
			best = f
	if best == null or not running:
		return
	var at: Vector3 = best.center()
	fort.target.sky_bolt(at + Vector3(12.0, 60.0, 8.0), at, Color(1.8, 1.6, 0.8), 1.2)
	AudioDirector.play_sfx(STAR_SFX, -4.0)
	for f: Foe in horde.foes_near(at, 4.5):
		fort.smite(f, fort.hand_damage * 6.0, Critter.Flavor.ARCANE, &"arcane", f.center() - at)
	horde.puff(at, TurretDef.Kind.ROCK, 4.0)
