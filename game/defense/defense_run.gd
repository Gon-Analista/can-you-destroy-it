class_name DefenseRun
extends RefCounted
## Una partida del modo de defensa: el día, la piedra, las obras del castillo y los sueños. Las
## mejoras del mago van aparte, en su propia `Progression` (la del cristal no se toca). Reglas
## puras: se prueban sin escena. La guarda `DefenseSave`.

const TRAPS: int = FortLayout.SECTORS
const TURRETS: int = FortLayout.TOWERS
## Lo que costaba reforzar cada una de las puertas de antes (ver `_old_stone`).
const OLD_GATE_COSTS: PackedInt32Array = [5, 8, 12, 16]

var config: DefenseConfig
## El día que viene (de noche) o el que se está jugando.
var day: int = 1
var night: bool = true
var stone: int = 0
var shield_level: int = 0
var keep_level: int = 0
## -1: solar vacío; si no, el índice en `DefenseConfig.turrets`.
var turret_types: PackedInt32Array = [-1, -1, -1, -1, -1, -1]
var turret_levels: PackedInt32Array = [0, 0, 0, 0, 0, 0]
var trap_levels: PackedInt32Array = [0, 0, 0]
var cannon_level: int = 0
## Piedra que ya ha soltado la horda de hoy.
var mined: int = 0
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
func shield_cost() -> int:
	return _next(config.shield_costs, shield_level)


func keep_cost() -> int:
	return _next(config.keep_costs, keep_level)


func turret_cost(i: int) -> int:
	return _next(config.turret_costs, turret_levels[i])


func trap_cost(i: int) -> int:
	return _next(config.trap_costs, trap_levels[i])


func cannon_cost() -> int:
	return _next(config.cannon_costs, cannon_level)


func pay(cost: int) -> bool:
	if cost < 0 or stone < cost:
		return false
	stone -= cost
	return true


## Se ha levantado o mejorado algo alguna vez.
func built_any() -> bool:
	for levels: PackedInt32Array in [turret_levels, trap_levels]:
		if levels.count(0) < levels.size():
			return true
	return keep_level > 0 or shield_level > 0 or cannon_level > 0


func upgrade_shield() -> bool:
	if not pay(shield_cost()):
		return false
	shield_level += 1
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


func upgrade_cannon() -> bool:
	if not pay(cannon_cost()):
		return false
	cannon_level += 1
	return true


func shield_max_hp() -> float:
	return config.shield_hp[shield_level] * dream(&"walls")


func keep_max_hp() -> float:
	return config.keep_hp[keep_level] * dream(&"walls")


# --- El paso de los días --------------------------------------------------------------------


## La piedra fija del día la va soltando la horda según cae (`share`: qué parte del día ha caído
## ya), para poder construir en plena batalla. Devuelve la que acaba de salir.
func mine(share: float) -> int:
	var owed: int = floori(float(config.stone_per_day) * dream(&"stone") * clampf(share, 0.0, 1.0))
	var n: int = maxi(owed - mined, 0)
	mined += n
	stone += n
	return n


## Piedra que deja el día entero: la fija, la del escudo en pie y la del cristal intacto.
func stone_reward(shield_up: bool, untouched: bool) -> int:
	var n: int = config.stone_per_day + (config.stone_shield if shield_up else 0)
	if untouched:
		n += config.stone_untouched
	return roundi(float(n) * dream(&"stone"))


## `extra`: la de las oleadas llamadas con la campana. Devuelve toda la del día.
func finish_day(shield_up: bool, untouched: bool, extra: int = 0) -> int:
	var gain: int = stone_reward(shield_up, untouched) + extra
	stone += maxi(gain - mined, 0)
	mined = 0
	best_day = maxi(best_day, day)
	if day >= config.last_day:
		won = true
	day += 1
	night = true
	return gain


func start_day() -> void:
	night = false
	mined = 0


## El cristal se rompió: se vuelve a la noche de antes con parte del maná de ese día y la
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
		"shield": shield_level,
		"keep": keep_level,
		"turret_types": Array(turret_types),
		"turret_levels": Array(turret_levels),
		"traps": Array(trap_levels),
		"cannon": cannon_level,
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
	keep_level = clampi(VariantCast.to_int(d.get("keep", 0)), 0, config.keep_costs.size())
	_read(d.get("turret_types"), turret_types, -1, config.turrets.size() - 1)
	_read(d.get("turret_levels"), turret_levels, 0, config.turret_costs.size())
	_read(d.get("traps"), trap_levels, 0, config.trap_costs.size())
	cannon_level = clampi(VariantCast.to_int(d.get("cannon", 0)), 0, config.cannon_costs.size())
	dreamt_day = VariantCast.to_int(d.get("dreamt_day", 0))
	kills = VariantCast.to_int(d.get("kills", 0))
	falls = VariantCast.to_int(d.get("falls", 0))
	best_day = VariantCast.to_int(d.get("best_day", 0))
	won = d.get("won", false) == true
	stone += _old_stone(d)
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


## Las partidas de cuando cada puerta tenía su barrera: el escudo se queda con el nivel de la mejor
## y la piedra de las demás se devuelve.
func _old_stone(d: Dictionary) -> int:
	shield_level = clampi(VariantCast.to_int(d.get("shield", 0)), 0, config.shield_costs.size())
	var back: int = 0
	var best: int = 0
	for level: int in _list(d.get("gates")):
		var lvl: int = clampi(level, 0, OLD_GATE_COSTS.size())
		back += _spent(OLD_GATE_COSTS, mini(lvl, best))
		best = maxi(best, lvl)
	shield_level = maxi(shield_level, best)
	return back


static func _spent(costs: PackedInt32Array, level: int) -> int:
	var sum: int = 0
	for k: int in level:
		sum += costs[k]
	return sum


static func _list(from: Variant) -> PackedInt32Array:
	var out := PackedInt32Array()
	if from is Array:
		var list: Array = from
		for v: Variant in list:
			out.append(VariantCast.to_int(v))
	return out


static func _read(from: Variant, into: PackedInt32Array, low: int, high: int) -> void:
	if not from is Array:
		return
	var list: Array = from
	for i: int in mini(list.size(), into.size()):
		into[i] = clampi(VariantCast.to_int(list[i]), low, high)
