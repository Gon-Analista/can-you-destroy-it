class_name WavePlan
extends RefCounted
## El plan de un día del modo de defensa: qué viene, en qué formación y en qué oleada. Es siempre el
## mismo para el mismo día (así el parte de la noche anterior no miente y repetir un día perdido es
## repetir el mismo problema). Lógica pura: se prueba sin escena.
##
## El ritmo es el de los buenos juegos de hordas: cada oleada pesa más que la anterior, la última es
## el golpe fuerte, y entre una y otra se respira. Un papel nuevo manda en el día en que se estrena.
## Vienen siempre de frente y en formación: filas anchas, cuñas, columnas o en tropel.


class Spawn:
	extends RefCounted
	## Segundo de la oleada en que sale, quién y por qué calle del campo (x).
	var at: float = 0.0
	var foe: FoeDef
	var x: float = 0.0
	## Va suelto: culebrea y, si ve al mago, va a por él.
	var stray: bool = false
	## Los del mismo grupo llevan el escudo del mismo elemento.
	var group: int = 0


class Wave:
	extends RefCounted
	var spawns: Array[Spawn] = []


enum Shape { LINE, WEDGE, COLUMN, SWARM }

## Lo que pesa como mucho un grupo y lo que se estira la oleada para que salgan en filas.
const GROUP_WEIGHT: float = 13.0
const GROUP_MAX: int = 20
## Metros entre fila y fila y entre dos de la misma, en tamaños del bicho.
const ROW_GAP: float = 2.5
const FILE_GAP: float = 2.4
## Cuánto pesa la primera oleada respecto a la última.
const FIRST_WAVE: float = 0.5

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


## Cuántos vienen de cada papel (en el orden de la lista de papeles) por el tercio `sector` del
## campo, o por todo él (-1).
func census(cfg: DefenseConfig, sector: int = -1) -> Dictionary[FoeDef, int]:
	var seen: Dictionary[FoeDef, int] = {}
	for w: Wave in waves:
		for s: Spawn in w.spawns:
			if sector < 0 or FortLayout.sector_near(s.x) == sector:
				seen[s.foe] = seen.get(s.foe, 0) + 1
	var out: Dictionary[FoeDef, int] = {}
	for f: FoeDef in cfg.foes:
		if seen.has(f):
			out[f] = seen[f]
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
		var most: int = clampi(roundi(GROUP_WEIGHT / f.weight), 1, GROUP_MAX)
		var size: int = clampi(floori(left / f.weight), 1, most)
		# Cada grupo sale por su portal; los tres van a la par, así llenan el campo.
		var center: float = FortLayout.SECTOR_X[(groups + w) % FortLayout.SECTORS]
		var stray: bool = f.prowls or stray_weight < (budget - left) * cfg.stray_share(day)
		if stray:
			stray_weight += f.weight * float(size)
		var shape: Shape = Shape.SWARM if stray else rng.randi_range(0, 2) as Shape
		for k: int in size:
			var spot: Vector2 = _spot(shape, k, size, rng)
			var step: float = maxf(CritterRig.for_def(f.critter).hit_radius * f.scale, 0.7)
			var s := Spawn.new()
			s.foe = f
			s.group = groups + w
			s.stray = stray
			s.at = t + spot.y * ROW_GAP * step / maxf(f.speed, 0.5)
			var half: float = FortLayout.SECTOR_HALF
			s.x = center + clampf(spot.x * FILE_GAP * step, -half, half)
			wave.spawns.append(s)
		left -= f.weight * float(size)
		groups += 1
		if groups % FortLayout.SECTORS == 0:
			t += rng.randf_range(2.6, 4.2)
	# Que la oleada entera quepa en su tiempo, venga lo que venga.
	var longest: float = 0.01
	for s: Spawn in wave.spawns:
		longest = maxf(longest, s.at)
	var squeeze: float = minf(1.0, cfg.wave_spread_sec / longest)
	for s: Spawn in wave.spawns:
		s.at *= squeeze
	return wave


## El sitio de `k` en su formación: x en puestos desde el centro e y en filas desde la cabeza.
static func _spot(shape: Shape, k: int, size: int, rng: RandomNumberGenerator) -> Vector2:
	match shape:
		Shape.LINE:
			# Dos o tres filas anchas.
			var wide: int = clampi(ceili(float(size) / 2.0), 3, 8)
			@warning_ignore("integer_division")
			var row: int = k / wide
			var n: int = mini(size - row * wide, wide)
			return Vector2(float(k % wide) - float(n - 1) * 0.5, float(row))
		Shape.WEDGE:
			# Uno delante, dos detrás, tres...
			var row: int = 0
			var first: int = 0
			while k >= first + row + 1:
				first += row + 1
				row += 1
			return Vector2(float(k - first) - float(row) * 0.5, float(row))
		Shape.COLUMN:
			@warning_ignore("integer_division")
			return Vector2(float(k % 3) - 1.0, float(k / 3))
	return Vector2(rng.randf_range(-3.5, 3.5), rng.randf_range(0.0, sqrt(float(size)) * 1.3))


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
