class_name DefenseRun
extends RefCounted
## Una partida del modo de defensa: el día, la piedra, las obras del castillo y los sueños. Las
## mejoras del mago van aparte, en su propia `Progression` (la del cristal no se toca). Reglas
## puras: se prueban sin escena. La guarda `DefenseSave`.

const GATES: int = FortLayout.GATES
const TURRETS: int = 6

var config: DefenseConfig
## El día que viene (de noche) o el que se está jugando.
var day: int = 1
var night: bool = true
var stone: int = 0
var gate_levels: PackedInt32Array = [0, 0]
var keep_level: int = 0
## -1: solar vacío; si no, el índice en `DefenseConfig.turrets`.
var turret_types: PackedInt32Array = [-1, -1, -1, -1, -1, -1]
var turret_levels: PackedInt32Array = [0, 0, 0, 0, 0, 0]
var trap_levels: PackedInt32Array = [0, 0]
## Sueños que se tienen: id -> nivel.
var dreams: Dictionary[StringName, int] = {}
var kills: int = 0
## Días que se han perdido (para el Espejo... y para la gracia).
var falls: int = 0
## Último día cuyo sueño ya se eligió: repetir un día perdido no da otro.
var dreamt_day: int = 0
var best_day: int = 0
var won: bool = false
## Los avisos que ya se han dado (lecciones de la primera noche).
var taught: Dictionary[StringName, bool] = {}


func _init(p_config: DefenseConfig) -> void:
	config = p_config
	stone = config.start_stone


# --- Sueños ---------------------------------------------------------------------------------


func dream_level(id: StringName) -> int:
	return dreams.get(id, 0)


## Lo que valen juntos los sueños de `stat`, o `fallback` si no se ha soñado ninguno.
func dream(stat: StringName, fallback: float = 1.0) -> float:
	for d: DreamDef in config.dreams:
		if d.stat == stat:
			var lvl: int = dream_level(d.id)
			if lvl > 0:
				return d.values[mini(lvl, d.values.size()) - 1]
	return fallback


## Tres sueños que aún se pueden soñar, distintos y siempre los mismos para la misma noche.
func dream_choices(n: int = 3) -> Array[DreamDef]:
	var open: Array[DreamDef] = []
	for d: DreamDef in config.dreams:
		if dream_level(d.id) < d.values.size():
			open.append(d)
	var rng := RandomNumberGenerator.new()
	rng.seed = 331 + day * 101 + dreams.size() * 17
	var out: Array[DreamDef] = []
	while out.size() < n and not open.is_empty():
		out.append(open.pop_at(rng.randi() % open.size()))
	return out


func take_dream(d: DreamDef) -> void:
	dreams[d.id] = mini(dream_level(d.id) + 1, d.values.size())


# --- Obras ----------------------------------------------------------------------------------


static func _next(costs: PackedInt32Array, level: int) -> int:
	return costs[level] if level < costs.size() else -1


## Lo que cuesta la siguiente obra (-1: ya no hay más).
func gate_cost(i: int) -> int:
	return _next(config.gate_costs, gate_levels[i])


func keep_cost() -> int:
	return _next(config.keep_costs, keep_level)


func turret_cost(i: int) -> int:
	return _next(config.turret_costs, turret_levels[i])


func trap_cost(i: int) -> int:
	return _next(config.trap_costs, trap_levels[i])


func pay(cost: int) -> bool:
	if cost < 0 or stone < cost:
		return false
	stone -= cost
	return true


## Se ha levantado o mejorado algo alguna vez.
func built_any() -> bool:
	for levels: PackedInt32Array in [turret_levels, gate_levels, trap_levels]:
		if levels.count(0) < levels.size():
			return true
	return keep_level > 0


func upgrade_gate(i: int) -> bool:
	if not pay(gate_cost(i)):
		return false
	gate_levels[i] += 1
	return true


func upgrade_keep() -> bool:
	if not pay(keep_cost()):
		return false
	keep_level += 1
	return true


## Construye la torreta `type` en un solar vacío, o sube la que haya.
func upgrade_turret(i: int, type: int) -> bool:
	if not pay(turret_cost(i)):
		return false
	if turret_types[i] < 0:
		turret_types[i] = clampi(type, 0, config.turrets.size() - 1)
	turret_levels[i] += 1
	return true


func upgrade_trap(i: int) -> bool:
	if not pay(trap_cost(i)):
		return false
	trap_levels[i] += 1
	return true


func gate_max_hp(i: int) -> float:
	return config.gate_hp[gate_levels[i]] * dream(&"walls")


func keep_max_hp() -> float:
	return config.keep_hp[keep_level] * dream(&"walls")


## Caminos por los que viene la horda el día `d`.
func road_open(i: int, d: int = day) -> bool:
	return i < config.roads(d)


# --- El paso de los días --------------------------------------------------------------------


## Piedra que deja el día: la fija, la de las puertas en pie y la de la torre intacta.
func stone_reward(gates_up: int, untouched: bool) -> int:
	var n: int = config.stone_per_day + gates_up * config.stone_per_gate
	if untouched:
		n += config.stone_untouched
	return roundi(float(n) * dream(&"stone"))


func finish_day(gates_up: int, untouched: bool) -> int:
	var gain: int = stone_reward(gates_up, untouched)
	stone += gain
	best_day = maxi(best_day, day)
	if day >= config.last_day:
		won = true
	day += 1
	night = true
	return gain


func start_day() -> void:
	night = false


## La torre cayó: se vuelve a la noche de antes con parte del maná de ese día y la
## piedra de los escombros.
func fall(progression: Progression, mana_before: int) -> int:
	falls += 1
	night = true
	stone += config.stone_fall
	var kept: int = roundi(float(maxi(progression.mana - mana_before, 0)) * config.retry_mana)
	progression.mana = mana_before + kept
	return kept


# --- Guardado -------------------------------------------------------------------------------


func to_dict() -> Dictionary:
	return {
		"day": day,
		"stone": stone,
		"gates": Array(gate_levels),
		"keep": keep_level,
		"turret_types": Array(turret_types),
		"turret_levels": Array(turret_levels),
		"traps": Array(trap_levels),
		"dreams": dreams,
		"kills": kills,
		"dreamt_day": dreamt_day,
		"falls": falls,
		"best_day": best_day,
		"won": won,
		"taught": taught.keys(),
	}


## Siempre se vuelve de noche: un día a medias se juega otra vez entero.
func load_dict(d: Dictionary) -> void:
	day = maxi(1, VariantCast.to_int(d.get("day", 1)))
	night = true
	stone = maxi(0, VariantCast.to_int(d.get("stone", config.start_stone)))
	_read(d.get("gates"), gate_levels, 0, config.gate_costs.size())
	keep_level = clampi(VariantCast.to_int(d.get("keep", 0)), 0, config.keep_costs.size())
	_read(d.get("turret_types"), turret_types, -1, config.turrets.size() - 1)
	_read(d.get("turret_levels"), turret_levels, 0, config.turret_costs.size())
	_read(d.get("traps"), trap_levels, 0, config.trap_costs.size())
	dreamt_day = VariantCast.to_int(d.get("dreamt_day", 0))
	kills = VariantCast.to_int(d.get("kills", 0))
	falls = VariantCast.to_int(d.get("falls", 0))
	best_day = VariantCast.to_int(d.get("best_day", 0))
	won = d.get("won", false) == true
	stone += _old_gate_stone(d)
	var saved: Variant = d.get("dreams", {})
	if saved is Dictionary:
		var kept: Dictionary = saved
		for id: Variant in kept:
			var def_id := StringName(str(id))
			for def: DreamDef in config.dreams:
				if def.id == def_id:
					var lvl: int = VariantCast.to_int(kept[id])
					dreams[def_id] = clampi(lvl, 0, def.values.size())
	var lessons: Variant = d.get("taught", [])
	if lessons is Array:
		var list: Array = lessons
		for id: Variant in list:
			taught[StringName(str(id))] = true


## Las partidas de cuando había tres puertas: la piedra de la que ya no está se devuelve.
func _old_gate_stone(d: Dictionary) -> int:
	var back: int = 0
	for part: Array in [["gates", config.gate_costs], ["traps", config.trap_costs]]:
		var levels: Variant = d.get(part[0])
		if not levels is Array:
			continue
		var list: Array = levels
		var costs: PackedInt32Array = part[1]
		for i: int in range(GATES, list.size()):
			for k: int in clampi(VariantCast.to_int(list[i]), 0, costs.size()):
				back += costs[k]
	return back


static func _read(from: Variant, into: PackedInt32Array, low: int, high: int) -> void:
	if not from is Array:
		return
	var list: Array = from
	for i: int in mini(list.size(), into.size()):
		into[i] = clampi(VariantCast.to_int(list[i]), low, high)
