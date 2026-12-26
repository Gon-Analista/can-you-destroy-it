class_name StrayPath
extends RefCounted
## Por dónde anda un bicho suelto: no viene por el camino, sale de cualquier parte del bosque y da
## un rodeo por el prado, alrededor de la muralla, hasta la puerta que le toca. Si por el camino se
## cruza con el mago fuera del castillo, va a por él. Cuentas puras: las usa `Foe`.

## A esta distancia del centro rodea la muralla (sus torres de esquina llegan a 31 m).
const RING: float = 40.0
## Lo que cabecea hacia dentro y hacia fuera, y lo que adelanta (rad) en cada paso.
const SWAY: float = 5.0
const AHEAD: float = 0.32
## Más cerca que esto (m) del eje del camino, ya está en la puerta.
const JOIN: float = 5.0
## Ve al mago desde aquí y se cansa a esta otra distancia; más arriba de `HIGH` no lo alcanza.
const SEE: float = 14.0
const LOSE: float = 20.0
const HIGH: float = 2.4


## Aún va por el prado, sin haber llegado a su puerta.
static func loose(p: Vector3, road: int) -> bool:
	return (
		p.dot(FortLayout.road_dir(road)) < FortLayout.APOTHEM - 1.5
		or absf(p.dot(FortLayout.road_side(road))) > JOIN
	)


## El siguiente punto del rodeo. `seed_t` hace que no vayan todos por el mismo sitio.
static func goal(p: Vector3, road: int, seed_t: float, t: float) -> Vector3:
	var here: float = atan2(p.x, p.z)
	var d: Vector3 = FortLayout.road_dir(road)
	var turn: float = angle_difference(here, atan2(d.x, d.z))
	var next: float = here + clampf(turn, -AHEAD, AHEAD)
	var wide: float = RING + SWAY * sin(seed_t + t * 0.45)
	# De lejos se acerca en diagonal, no en línea recta.
	var r: float = lerpf(Vector2(p.x, p.z).length(), wide, 0.45)
	return Vector3(sin(next), 0.0, cos(next)) * maxf(r, wide - 2.0)


## El camino más corto para quien sale mirando a `angle`, de los `roads` que hay abiertos.
static func road_for(angle: float, roads: int) -> int:
	var best: int = 0
	var best_turn: float = INF
	for r: int in roads:
		var d: Vector3 = FortLayout.road_dir(r)
		var turn: float = absf(angle_difference(angle, atan2(d.x, d.z)))
		if turn < best_turn:
			best_turn = turn
			best = r
	return best


## El mago está a mano: fuera de la muralla, cerca y sin volar.
static func can_chase(p: Vector3, mage: Vector3, already: bool) -> bool:
	if FortLayout.inside_by(mage) > -FortLayout.WALL_FRONT:
		return false
	var d: Vector3 = mage - p
	return d.y < HIGH and Vector2(d.x, d.z).length() < (LOSE if already else SEE)


## `p` sacado de la muralla y de sus torres si se ha metido en ellas (`r`: lo que abulta).
static func keep_out(p: Vector3, r: float) -> Vector3:
	var out: Vector3 = p
	for s: int in FortLayout.SIDES:
		var c: Vector3 = FortLayout.corner_frame(s).origin
		var d := Vector3(out.x - c.x, 0.0, out.z - c.z)
		var gap: float = FortLayout.TOWER_R + 0.6 + r - d.length()
		if gap > 0.0:
			out += d.normalized() * gap
	var deep: float = FortLayout.inside_by(out) + FortLayout.WALL_FRONT + 0.4 + r
	if deep > 0.0:
		out += FortLayout.out(FortLayout.side_near(out)) * deep
	return out
