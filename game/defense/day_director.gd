class_name DayDirector
extends Node
## Quién sale y cuándo durante el día (modo de defensa): sigue el `WavePlan` y le pone el pulso de
## los buenos juegos de hordas: una oleada entra, crece, se rompe, y hay un respiro antes de la
## siguiente. Si se limpia deprisa, la próxima llega antes; nunca se quedan sin aire los que van
## justos. Al caer el último, el día está ganado.

signal wave_started(index: int, total: int)
signal day_won

const HORN_SFX: AudioStream = preload("res://audio/sfx/sfx_bells_peal_01.ogg")
const STAR_SFX: AudioStream = preload("res://audio/sfx/sfx_star_rain_cast_01.ogg")

var horde: Horde
var fort: Fortress
var cfg: DefenseConfig
var run: DefenseRun
var plan: WavePlan
var running: bool = false
## Oleada en marcha (-1: aún no ha salido ninguna).
var wave: int = -1

var _t: float = 0.0
var _next: int = 0
var _gap: float = 0.0
var _left_weight: float = 0.0


func start(p_plan: WavePlan) -> void:
	plan = p_plan
	wave = -1
	_next = 0
	_gap = cfg.first_wave_sec
	running = true


func stop() -> void:
	running = false


## Segundos hasta la siguiente oleada (0 si no hay cuenta atrás).
func countdown() -> float:
	return _gap if running and wave < plan.waves.size() - 1 and _is_out() else 0.0


## Lo que lleva del día (0..1): mueve el sol.
func progress() -> float:
	if plan == null or plan.waves.is_empty():
		return 0.0
	var done: float = float(maxi(wave, 0))
	if wave >= 0:
		var n: int = plan.waves[wave].spawns.size()
		var gone: float = float(_next - horde.count_alive()) / float(maxi(n, 1))
		done += clampf(gone, 0.0, 1.0)
	return clampf(done / float(plan.waves.size()), 0.0, 1.0)


## Ya salieron todos los de la oleada en marcha.
func _is_out() -> bool:
	return wave < 0 or _next >= plan.waves[wave].spawns.size()


func _process(delta: float) -> void:
	if not running:
		return
	if not _is_out():
		_t += delta
		_spawn()
		return
	var last: bool = wave >= plan.waves.size() - 1
	var alive: Array[Foe] = horde.standing()
	if last:
		if alive.is_empty():
			running = false
			day_won.emit()
		return
	_gap -= delta
	if wave >= 0 and _gap > 5.0:
		var weight: float = 0.0
		for f: Foe in alive:
			weight += f.foe.weight
		if weight <= _left_weight * cfg.next_wave_at:
			_gap = 5.0
	if _gap <= 0.0:
		_start_wave()


func _start_wave() -> void:
	wave += 1
	_t = 0.0
	_next = 0
	_gap = cfg.wave_gap_sec
	_left_weight = 0.0
	for s: WavePlan.Spawn in plan.waves[wave].spawns:
		_left_weight += s.foe.weight
	AudioDirector.play_sfx(HORN_SFX, -9.0, 0.72)
	wave_started.emit(wave, plan.waves.size())
	for k: int in roundi(run.dream(&"star", 0.0)):
		get_tree().create_timer(9.0 + 3.5 * float(k)).timeout.connect(_guardian_star)


func _spawn() -> void:
	var list: Array[WavePlan.Spawn] = plan.waves[wave].spawns
	while _next < list.size() and list[_next].at <= _t:
		if not horde.has_room():
			return
		var s: WavePlan.Spawn = list[_next]
		if s.stray:
			horde.send_stray(s.foe, s.road, s.angle, s.group)
		else:
			horde.send(s.foe, s.road, FortLayout.SPAWN_R, s.group)
		_next += 1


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
