class_name FoeRoute
extends RefCounted
## Por dónde va un bicho de la horda y dónde se planta. Baja derecho por su calle del campo hasta el
## escudo y le pega ahí. Con el escudo caído, salta de un brinco el foso y la muralla, cruza el
## patio, de otro brinco sube a la azotea y va a por el cristal; los jefes le pegan desde el patio y
## los que atacan de lejos, por encima de la muralla. Lo usa `Foe`, que pone el cuerpo; aquí sólo se
## decide el sitio y la altura.

const FLY_Y: float = 11.0
## Con el escudo caído, los que vuelan suben a la altura del cristal y se le ponen alrededor.
const HIGH_Y: float = 23.4
const HIGH_RING: float = 4.6
const RISE_FROM: float = 44.0
const RISE_SPEED: float = 7.0
## Los que escupen se paran a esta distancia (m) del escudo; la catapulta tira desde lejos y el
## dragón echa fuego desde más cerca.
const SPIT_STAND: float = 8.0
const THROW_STAND: float = 20.0
const BREATH_STAND: float = 8.0
const KEEP_GAP: float = 0.5
## Los de la segunda fila también alcanzan el escudo, por encima de los de delante (m).
const PRESS: float = 1.9
## Lo que serpentean los sueltos.
const SWAY: float = 5.0
## El borde del foso: de ahí saltan la muralla, y desde un poco antes le tiran al cristal los de
## lejos.
const EDGE_Z: float = FortLayout.MOAT_OUT + 1.2
const OVER_WALL_Z: float = EDGE_Z + 1.6
## Los brincos: lo que dura cada uno y lo que pasa por encima de las almenas.
const VAULT_SEC: float = 1.25
const CLIMB_SEC: float = 1.05
const OVER: float = 3.4
## Dónde se cae: en el patio (z) y en la azotea (del centro).
const YARD_Z := Vector2(15.5, 20.0)
const CLIMB_LAND: float = 3.9
const FALL_G: float = 24.0
## Ve al mago desde aquí y se cansa a esta otra distancia; más arriba de `REACH_Y` no lo alcanza.
const SEE: float = 14.0
const LOSE: float = 20.0
const REACH_Y: float = 2.4

## Ya ha pasado el escudo (caído): si se levanta otra vez, se queda dentro.
var inside: bool = false
## Ya está en el patio.
var over_wall: bool = false
## Está en la azotea, con el cristal.
var aloft: bool = false
## Lo alto que está sobre el suelo.
var high: float = 0.0
## Por dónde va el brinco (-1 = no salta).
var climb_t: float = -1.0
## Su calle: la x por la que baja.
var lane: float = 0.0

var _f: Foe
var _horde: Horde
var _fall_v: float = 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _fly_y: float = FLY_Y


func _init(f: Foe, horde: Horde) -> void:
	_f = f
	_horde = horde


func start(p_lane: float) -> void:
	inside = false
	over_wall = false
	aloft = false
	high = 0.0
	climb_t = -1.0
	lane = p_lane
	_fall_v = 0.0
	_fly_y = FLY_Y


## Lo suyo es el cristal, no el escudo.
func at_keep() -> bool:
	return inside or not _horde.fort.shield_up()


## Se mira a cada paso si ha cruzado el escudo.
func notice() -> void:
	if not inside and not _horde.fort.shield_up():
		inside = FortLayout.under_dome(_f.global_position)


# --- Adónde va ------------------------------------------------------------------------------


func goal(t: float, seed_t: float) -> Vector3:
	var here := Vector3(_f.global_position.x, 0.0, _f.global_position.z)
	var r: float = _f.body_radius()
	if at_keep():
		if _f.flying():
			return here.normalized() * (fly_stand() - 0.3)
		if aloft:
			return here.normalized() * (FortLayout.ALTAR_R + r)
		if over_wall:
			return _by_the_keep(here, FortLayout.KEEP_HALF + KEEP_GAP + r)
		return Vector3(_lane_x(t, seed_t), 0.0, OVER_WALL_Z - 1.0 if _f.ranged() else EDGE_Z)
	var x: float = _lane_x(t, seed_t)
	if _f.flying():
		return Vector3(x, 0.0, FortLayout.dome_z(x, FLY_Y) + r + 0.1)
	var far: float = far_stand()
	return Vector3(x, 0.0, FortLayout.dome_z(x) + (far if far > 0.0 else _f.foe.reach + r))


## Los sueltos bajan culebreando; los demás, derechos.
func _lane_x(t: float, seed_t: float) -> float:
	var x: float = lane
	if _f.stray:
		var near: float = smoothstep(
			FortLayout.DOME_D + 6.0, FortLayout.SPAWN_Z, _f.global_position.z
		)
		x += SWAY * sin(seed_t + t * 0.5) * near
	var side: float = FortLayout.FIELD_HALF - minf(_f.body_radius(), 6.0)
	return clampf(x, -side, side)


## El sitio junto a la torre que le pilla más a mano.
static func _by_the_keep(here: Vector3, edge: float) -> Vector3:
	var p := Vector3(clampf(here.x, -edge, edge), 0.0, clampf(here.z, -edge, edge))
	if absf(p.x) < edge and absf(p.z) < edge:
		if absf(p.x) > absf(p.z):
			p.x = signf(p.x) * edge
		else:
			p.z = signf(p.z) * edge
	return p


## A qué distancia del centro se planta el que vuela, ya con el cristal.
func fly_stand() -> float:
	return HIGH_RING + _f.body_radius()


## A cuánto del escudo se planta quien ataca de lejos (0 = se arrima).
func far_stand() -> float:
	match _f.foe.attack:
		FoeDef.Attack.SPIT:
			return SPIT_STAND
		FoeDef.Attack.THROW:
			return THROW_STAND
		FoeDef.Attack.BREATH:
			return BREATH_STAND
	return 0.0


## Ya tiene a tiro lo que ha venido a romper (con los de delante parados, pega desde detrás).
func in_reach() -> bool:
	var p: Vector3 = _f.global_position
	var r: float = _f.body_radius()
	if at_keep():
		if _f.flying():
			return FortLayout.flat_length(p) < fly_stand() + 0.6
		if aloft:
			return FortLayout.flat_length(p) < FortLayout.ALTAR_R + r + _f.foe.reach + 0.6
		if must_vault() or must_climb():
			return false
		if _f.ranged():
			return p.z < OVER_WALL_Z
		return maxf(absf(p.x), absf(p.z)) < FortLayout.KEEP_HALF + KEEP_GAP + r + _f.foe.reach
	if _f.flying():
		return p.z - FortLayout.dome_z(p.x, FLY_Y) < r + 0.7
	var far: float = far_stand()
	var stand: float = far + 0.4 if far > 0.0 else _f.foe.reach + r + PRESS
	return p.z - FortLayout.dome_z(p.x) < stand


## El mago está a mano: en el campo, cerca y sin volar.
func can_chase(mage: Vector3, already: bool) -> bool:
	if mage.z < FortLayout.MOAT_IN or over_wall:
		return false
	var d: Vector3 = mage - _f.global_position
	return d.y < REACH_Y and Vector2(d.x, d.z).length() < (LOSE if already else SEE)


# --- Los brincos ----------------------------------------------------------------------------


## Le toca saltar el foso y la muralla.
func must_vault() -> bool:
	return at_keep() and not over_wall and not (_f.ranged() or _f.flying())


## Le toca subir a la azotea (los jefes, no: llegan desde abajo).
func must_climb() -> bool:
	return at_keep() and over_wall and not aloft and not (_f.foe.is_boss or _f.flying())


## En el aire no se coge impulso: antes tiene que tocar el suelo.
func can_leap() -> bool:
	return high <= 0.0 and (must_vault() or must_climb())


func climb() -> void:
	climb_t = 0.0
	_from = _f.global_position
	if not over_wall:
		_to = Vector3(_from.x * 0.86, 0.0, randf_range(YARD_Z.x, YARD_Z.y))
		if _f.foe.is_boss:
			_to.z = YARD_Z.x
		return
	var d := Vector3(_from.x, 0.0, _from.z).normalized()
	# Cada uno cae en un sitio, para que no se amontonen.
	d = d.rotated(Vector3.UP, randf_range(-0.8, 0.8))
	_to = d * (CLIMB_LAND + _f.body_radius())


## Dónde está en el brinco. Al caer, `climb_t` vuelve a -1.
func climbing(delta: float) -> Vector3:
	climb_t += delta / (CLIMB_SEC if over_wall else VAULT_SEC)
	var u: float = clampf(climb_t, 0.0, 1.0)
	var p: Vector3
	if over_wall:
		p = _from.lerp(_to, smoothstep(0.35, 1.0, u))
		high = FortLayout.KEEP_H * sin(minf(u * 1.35, 1.0) * PI * 0.5) + OVER * sin(PI * u)
	else:
		p = _from.lerp(_to, u)
		high = (FortLayout.WALK_Y + OVER) * sin(PI * u)
	if u >= 1.0:
		climb_t = -1.0
		aloft = over_wall
		over_wall = true
		inside = true
		high = FortLayout.KEEP_H if aloft else 0.0
	return Vector3(p.x, high, p.z)


# --- Dónde puede pisar ----------------------------------------------------------------------


func fly_height(p: Vector3, delta: float) -> float:
	var top: bool = at_keep() and FortLayout.flat_length(p) < RISE_FROM
	_fly_y = move_toward(_fly_y, HIGH_Y if top else FLY_Y, RISE_SPEED * delta)
	return _fly_y


## `p` sacado del escudo, del foso, de la muralla o de la roca si se ha metido en ellos.
func keep_out(p: Vector3) -> Vector3:
	var out: Vector3 = p
	var side: float = FortLayout.FIELD_HALF + 2.0
	out.x = clampf(out.x, -side, side)
	if aloft or (at_keep() and _f.flying()):
		return out
	if over_wall:
		out.z = clampf(
			out.z, FortLayout.CLIFF_BACK + 1.0, FortLayout.WALL_Z + FortLayout.WALL_BACK - 0.6
		)
		return out
	var front: float = EDGE_Z - 0.4
	if not at_keep():
		front = FortLayout.dome_z(out.x, FLY_Y if _f.flying() else 0.0) + _f.body_radius()
	out.z = maxf(out.z, front)
	return out


## Si lo sacan de la azotea a empujones, cae al patio (y vuelve a saltar). True al tocar el suelo.
func settle(p: Vector3, delta: float) -> bool:
	if aloft and maxf(absf(p.x), absf(p.z)) > FortLayout.KEEP_HALF + 0.4:
		aloft = false
		_fall_v = 0.0
	if aloft or high <= 0.0:
		return false
	_fall_v += FALL_G * delta
	high = maxf(0.0, high - _fall_v * delta)
	return high <= 0.0
