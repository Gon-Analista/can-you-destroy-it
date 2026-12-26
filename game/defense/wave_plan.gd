class_name WavePlan
extends RefCounted
## El plan de un día del modo de defensa: qué viene, por qué camino y en qué oleada. Es siempre el
## mismo para el mismo día (así el parte de la noche anterior no miente y repetir un día perdido es
## repetir el mismo problema). Lógica pura: se prueba sin escena.
##
## El ritmo es el de los buenos juegos de hordas: cada oleada pesa más que la anterior, la última es
## el golpe fuerte, y entre una y otra se respira. Un papel nuevo manda en el día en que se estrena.


class Spawn:
	extends RefCounted
	## Segundo de la oleada en que sale, quién y por qué camino.
	var at: float = 0.0
	var foe: FoeDef
	var road: int = 0
	## Va suelto por el prado: sale del bosque mirando a `angle` (rad) y `road` es su puerta.
	var stray: bool = false
	var angle: float = 0.0
	## Los del mismo grupo llevan el escudo del mismo elemento.
	var group: int = 0


class Wave:
	extends RefCounted
	var spawns: Array[Spawn] = []


## Bichos de un mismo grupo que salen seguidos y segundos entre uno y otro.
const GROUP_MAX: int = 6
const GROUP_GAP: float = 0.55
## Cuánto pesa la primera oleada respecto a la última.
const FIRST_WAVE: float = 0.5
## Lo que se desperdiga un grupo suelto (rad) y lo que se aparta de los caminos como mucho.
const STRAY_SPREAD: float = 0.45
const STRAY_FAR: float = 1.7

var day: int = 1
var waves: Array[Wave] = []
## Peso de toda la horda (el maná del día se reparte por peso).
var total_weight: float = 0.0


static func build(cfg: DefenseConfig, p_day: int) -> WavePlan:
	var plan := WavePlan.new()
	plan.day = p_day
	var rng := RandomNumberGenerator.new()
	rng.seed = 9173 + p_day * 7919
	var n: int = cfg.waves(p_day)
	var share_sum: float = 0.0
	for w: int in n:
		share_sum += plan._share(w, n)
	var chief: FoeDef = plan.boss(cfg) if cfg.is_boss_day(p_day) else null
	for w: int in n:
		var budget: float = cfg.day_weight(p_day) * plan._share(w, n) / share_sum
		var last: bool = w == n - 1
		if last and chief:
			budget *= 0.65
		var wave: Wave = plan._fill(cfg, rng, budget, w)
		if last and chief:
			var b := Spawn.new()
			b.at = cfg.wave_spread_sec * 0.4
			b.foe = chief
			b.road = rng.randi() % cfg.roads(p_day)
			wave.spawns.append(b)
		wave.spawns.sort_custom(func(a: Spawn, b: Spawn) -> bool: return a.at < b.at)
		plan.waves.append(wave)
		for s: Spawn in wave.spawns:
			plan.total_weight += s.foe.weight
	return plan


func count() -> int:
	var n: int = 0
	for w: Wave in waves:
		n += w.spawns.size()
	return n


## Cuántos vienen de cada papel (en el orden de la lista de papeles) por el camino `road`, o por
## todos (-1).
func census(cfg: DefenseConfig, road: int = -1) -> Dictionary[FoeDef, int]:
	var out: Dictionary[FoeDef, int] = {}
	for f: FoeDef in cfg.foes:
		var n: int = 0
		for w: Wave in waves:
			for s: Spawn in w.spawns:
				if s.foe == f and (road < 0 or s.road == road):
					n += 1
		if n > 0:
			out[f] = n
	return out


## Hoy viene alguno con escudo elemental (o quien se los pone a los demás).
func has_wards(cfg: DefenseConfig) -> bool:
	for f: FoeDef in census(cfg):
		if f.bless_sec > 0.0 or (f.ward > 0 and f.ward_day <= day):
			return true
	return false


## Los papeles que se estrenan este día.
func debuts(cfg: DefenseConfig) -> Array[FoeDef]:
	var out: Array[FoeDef] = []
	for f: FoeDef in census(cfg):
		if f.first_day == day:
			out.append(f)
	return out


func _share(w: int, n: int) -> float:
	return lerpf(FIRST_WAVE, 1.0, float(w) / float(maxi(n - 1, 1)))


## Cada jefe a su turno.
func boss(cfg: DefenseConfig) -> FoeDef:
	var bosses: Array[FoeDef] = []
	for f: FoeDef in cfg.foes:
		if f.is_boss:
			bosses.append(f)
	if bosses.is_empty():
		return null
	@warning_ignore("integer_division")
	return bosses[(day / cfg.boss_every - 1) % bosses.size()]


func _fill(cfg: DefenseConfig, rng: RandomNumberGenerator, budget: float, w: int) -> Wave:
	var wave := Wave.new()
	var pool: Array[FoeDef] = []
	var fresh: FoeDef = null
	for f: FoeDef in cfg.foes:
		if f.is_boss or f.first_day > day:
			continue
		pool.append(f)
		if f.first_day == day and day > 1:
			fresh = f
	var roads: int = cfg.roads(day)
	var t: float = 0.0
	var left: float = budget
	var groups: int = 0
	var stray_weight: float = 0.0
	while left > 0.4 and groups < 60:
		var f: FoeDef = _pick(pool, rng)
		# El que se estrena abre la segunda oleada y la última, para que se le vea venir. Los que
		# traen escudo, con más calma: hay que aprender a romperlo.
		if fresh and groups % (3 if fresh.ward > 0 or fresh.bless_sec > 0.0 else 2) == 0 and w >= 1:
			f = fresh
		if f.weight > left + 0.6:
			f = _lightest(pool)
		var size: int = clampi(floori(left / f.weight), 1, maxi(1, roundi(GROUP_MAX / f.weight)))
		var road: int = (groups + w) % roads
		# Los sueltos no vienen en fila: cada grupo sale por su lado del bosque.
		var stray: bool = f.prowls or stray_weight < (budget - left) * cfg.stray_share(day)
		if stray:
			stray_weight += f.weight * float(size)
		var gate_dir: Vector3 = FortLayout.road_dir(road)
		var from: float = atan2(gate_dir.x, gate_dir.z)
		from += rng.randf_range(0.45, STRAY_FAR) * (1.0 if rng.randf() < 0.5 else -1.0)
		for k: int in size:
			var s := Spawn.new()
			s.at = t + float(k) * GROUP_GAP
			s.foe = f
			s.road = road
			s.group = groups + w
			if stray:
				s.stray = true
				s.angle = from + rng.randf_range(-STRAY_SPREAD, STRAY_SPREAD)
				s.road = StrayPath.road_for(s.angle, roads)
			wave.spawns.append(s)
		left -= f.weight * float(size)
		groups += 1
		t += rng.randf_range(1.4, 3.2)
	# Que la oleada entera quepa en su tiempo, venga lo que venga.
	var longest: float = 0.01
	for s: Spawn in wave.spawns:
		longest = maxf(longest, s.at)
	var squeeze: float = minf(1.0, cfg.wave_spread_sec / longest)
	for s: Spawn in wave.spawns:
		s.at *= squeeze
	return wave


func _pick(pool: Array[FoeDef], rng: RandomNumberGenerator) -> FoeDef:
	var total: float = 0.0
	for f: FoeDef in pool:
		total += f.often
	var roll: float = rng.randf() * total
	for f: FoeDef in pool:
		roll -= f.often
		if roll <= 0.0:
			return f
	return pool[0]


func _lightest(pool: Array[FoeDef]) -> FoeDef:
	var best: FoeDef = pool[0]
	for f: FoeDef in pool:
		if f.weight < best.weight:
			best = f
	return best
