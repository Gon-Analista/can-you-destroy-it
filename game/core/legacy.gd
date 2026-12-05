class_name Legacy
extends RefCounted
## Reglas puras del Renacer (modo de mejoras permanentes). Sin nodos: se puede testear aislado
## (tests/smoke/legacy_smoke.gd).
##
## - Al renacer, la partida se gana unos Ecos del Cristal (`echoes_for_run`): por lo destruido, por
##   terminarla y por terminarla deprisa. Se suman a `echoes`.
## - Los Ecos se gastan en el Altar del Renacer (`RebirthAltar`) en mejoras permanentes
##   (`LegacyPerk`, `data/legacy/`), que se quedan para todas las partidas siguientes.
## - `start_run` prepara una partida nueva con lo heredado (maná, Lágrimas, niveles regalados del
##   Grimorio, combinaciones recordadas y sin tutorial).
## Se guarda dentro de `user://save.json` (clave "legacy") y `GameState.reset()` no lo toca.

## `Tutorial.Step.DONE` (sin depender de la UI; lo comprueba legacy_smoke).
const TUTORIAL_DONE: int = 9
## Las mejoras permanentes, en el orden del Altar.
const PERKS: Array[LegacyPerk] = [
	preload("res://data/legacy/damage.tres"),
	preload("res://data/legacy/purity.tres"),
	preload("res://data/legacy/mana.tres"),
	preload("res://data/legacy/spark.tres"),
	preload("res://data/legacy/bag.tres"),
	preload("res://data/legacy/telekinesis.tres"),
	preload("res://data/legacy/speed.tres"),
	preload("res://data/legacy/tears.tres"),
	preload("res://data/legacy/memory.tres"),
]

var echoes: int = 0
var echoes_total: int = 0
var rebirths: int = 0
## Mejor tiempo de una partida terminada (s), 0 = ninguna.
var best_time: float = 0.0
var levels: Dictionary[StringName, int] = {}
## Combinaciones descubiertas en cualquier partida (para la Memoria del mago).
var remembered_recipes: Array[StringName] = []


func duplicate_legacy() -> Legacy:
	var l := Legacy.new()
	l.load_dict(to_dict())
	return l


func get_level(perk_id: StringName) -> int:
	return levels.get(perk_id, 0)


func value_of(perk: LegacyPerk) -> float:
	return perk.value_at(get_level(perk.id))


## Valor de la estadística `stat_id` (p. ej. &"legacy_damage"), o `fallback` si ningún perk la da.
## Varios perks de la misma: multiplicadores (fallback 1) se multiplican; el resto se suman.
func value(stat_id: StringName, fallback: float = 1.0) -> float:
	var out: float = fallback
	var found: bool = false
	for p: LegacyPerk in PERKS:
		if p.stat != stat_id:
			continue
		var v: float = value_of(p)
		if not found:
			out = v
			found = true
		elif fallback == 1.0:
			out *= v
		else:
			out += v
	return out


## "" si se puede comprar el siguiente nivel; si no, por qué (&"max" o &"echoes").
func purchase_block(perk: LegacyPerk) -> StringName:
	var lvl: int = get_level(perk.id)
	if lvl >= perk.get_max_level():
		return &"max"
	if echoes < perk.cost_for_level(lvl):
		return &"echoes"
	return &""


func buy(perk: LegacyPerk) -> bool:
	if purchase_block(perk) != &"":
		return false
	var lvl: int = get_level(perk.id)
	echoes -= perk.cost_for_level(lvl)
	levels[perk.id] = lvl + 1
	return true


## Ecos que da renacer ahora con la partida `prog`, por partes (para enseñarlo en el Altar):
## {"progress", "complete", "speed", "total"}.
static func echoes_for_run(prog: Progression, balance: BalanceConfig) -> Dictionary[String, int]:
	var destroyed: float = 1.0 - float(prog.essence) / float(maxi(prog.total_essence, 1))
	if prog.game_complete:
		destroyed = 1.0
	var progress: int = floori(balance.legacy_echoes_progress * clampf(destroyed, 0.0, 1.0))
	var complete: int = balance.legacy_echoes_complete if prog.game_complete else 0
	var speed: int = 0
	if prog.game_complete and balance.legacy_speed_step_min > 0.0:
		var minutes_left: float = balance.legacy_speed_par_min - prog.time_played / 60.0
		speed = clampi(
			floori(minutes_left / balance.legacy_speed_step_min), 0, balance.legacy_speed_max
		)
	return {
		"progress": progress,
		"complete": complete,
		"speed": speed,
		"total": progress + complete + speed,
	}


## Cierra la partida `prog`: suma sus Ecos y guarda lo que hay que recordar. Devuelve los Ecos.
func bank_run(prog: Progression, balance: BalanceConfig) -> int:
	var gained: int = echoes_for_run(prog, balance)["total"]
	echoes += gained
	echoes_total += gained
	rebirths += 1
	if prog.game_complete and (best_time <= 0.0 or prog.time_played < best_time):
		best_time = prog.time_played
	remember_recipes(prog)
	return gained


func remember_recipes(prog: Progression) -> void:
	for r: StringName in prog.discovered_recipes:
		if not remembered_recipes.has(r):
			remembered_recipes.append(r)


## Una partida que se abandona (nueva partida desde el título o la pausa): si estaba terminada se
## cobra igual (terminarla siempre da Ecos). Devuelve los Ecos.
func close_run(prog: Progression, balance: BalanceConfig) -> int:
	return bank_run(prog, balance) if prog.game_complete else 0


## Prepara la partida nueva `prog` con lo heredado.
func start_run(prog: Progression, upgrades: Array[UpgradeNode]) -> void:
	if rebirths <= 0:
		return
	# Ya sabe jugar: sin tutorial (la casucha y su puerta siguen, es el momento de volver a verlo).
	prog.tutorial_step = TUTORIAL_DONE
	prog.mana += roundi(value(&"legacy_mana", 0.0))
	var tears: int = roundi(value(&"legacy_tears", 0.0))
	prog.tears += tears
	prog.tears_total += tears
	if value(&"legacy_memory", 0.0) >= 1.0:
		for r: StringName in remembered_recipes:
			if not prog.discovered_recipes.has(r):
				prog.discovered_recipes.append(r)
	for p: LegacyPerk in PERKS:
		if p.stat != &"legacy_grant" or p.grants == &"":
			continue
		var give: int = roundi(value_of(p))
		if give <= 0:
			continue
		for node: UpgradeNode in upgrades:
			if node.id == p.grants:
				var lvl: int = mini(node.get_max_level(), prog.get_level(node.id) + give)
				prog.upgrade_levels[node.id] = lvl
				prog.seen_upgrades[node.id] = lvl


func to_dict() -> Dictionary:
	return {
		"echoes": echoes,
		"echoes_total": echoes_total,
		"rebirths": rebirths,
		"best_time": best_time,
		"levels": levels.duplicate(),
		"remembered_recipes": remembered_recipes.map(func(r: StringName) -> String: return str(r)),
	}


func load_dict(data: Dictionary) -> void:
	echoes = maxi(0, VariantCast.to_int(data.get("echoes", 0)))
	echoes_total = maxi(echoes, VariantCast.to_int(data.get("echoes_total", 0)))
	rebirths = maxi(0, VariantCast.to_int(data.get("rebirths", 0)))
	best_time = maxf(0.0, VariantCast.to_float(data.get("best_time", 0.0)))
	levels.clear()
	var saved: Dictionary = data.get("levels", {})
	for key: Variant in saved:
		levels[StringName(str(key))] = maxi(0, VariantCast.to_int(saved[key]))
	remembered_recipes.clear()
	var recipes: Array = data.get("remembered_recipes", [])
	for r: Variant in recipes:
		remembered_recipes.append(StringName(str(r)))
