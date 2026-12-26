class_name FoeRoute
extends RefCounted
## Por dónde va un bicho de la horda y dónde se planta. Con el escudo en pie, hasta él: por el camino
## (y allí se abren en abanico), derecho desde el bosque si va suelto o volando a su altura. Con el
## escudo caído, por la puerta al patio, de un brinco a la azotea y a por el cristal; los gigantes le
## pegan desde abajo y los que atacan de lejos, por encima de la muralla. Lo usa `Foe`, que pone el
## cuerpo; aquí sólo se decide el sitio y la altura.

const FLY_Y: float = 7.6
## Con el escudo caído, los que vuelan suben a la altura del cristal y se le ponen alrededor.
const HIGH_Y: float = 18.4
const HIGH_RING: float = 4.6
const RISE_FROM: float = 34.0
const RISE_SPEED: float = 7.0
## Los que escupen se paran a esta distancia (m) del escudo; la catapulta tira desde lejos y el
## dragón echa fuego desde más cerca.
const SPIT_STAND: float = 8.0
const THROW_STAND: float = 20.0
const BREATH_STAND: float = 8.0
const KEEP_GAP: float = 0.5
## Lo que se apartan del eje del camino y lo que se abren (rad) al llegar al escudo.
const LANE_MAX: float = 2.1
const FAN: float = 0.22
const FAN_FROM: float = 45.0
## Desde aquí (m del centro) le tiran al cristal los de lejos.
const OVER_WALL: float = 29.0
## El brinco del patio a la azotea: lo que dura, lo que pasa por encima de las almenas y dónde cae.
const CLIMB_SEC: float = 0.95
const CLIMB_OVER: float = 2.6
const CLIMB_LAND: float = 3.9
const FALL_G: float = 24.0

## Ya ha pasado el escudo (caído): si se levanta otra vez, se queda dentro.
var inside: bool = false
## Está en la azotea, con el cristal.
var aloft: bool = false
## Lo alto que está sobre el suelo del patio.
var high: float = 0.0
## Por dónde va el brinco (-1 = no salta).
var climb_t: float = -1.0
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
		inside = FortLayout.under_dome(_f.global_position + Vector3.UP * 0.1)


# --- Adónde va ------------------------------------------------------------------------------


func goal(t: float, seed_t: float) -> Vector3:
	var here := Vector3(_f.global_position.x, 0.0, _f.global_position.z)
	if _f.flying():
		return here.normalized() * (fly_stand() - 0.3)
	if aloft:
		return here.normalized() * (FortLayout.ALTAR_R + _f.body_radius())
	if not at_keep():
		return _to_shield(here)
	if off_road():
		return StrayPath.goal(here, _f.road, seed_t, t)
	var d: Vector3 = FortLayout.road_dir(_f.road)
	var side: Vector3 = FortLayout.road_side(_f.road)
	var r: float = _f.body_radius()
	var wide: float = maxf(LANE_MAX - r * 0.4, 0.0)
	var off: Vector3 = side * clampf(lane, -wide, wide)
	if _f.ranged():
		return d * (OVER_WALL - 1.0) + off
	if here.dot(d) > 16.0:
		return d * 14.0 + off
	# Junto a la pared de la torre que le pilla de cara.
	var edge: float = FortLayout.KEEP_HALF + KEEP_GAP + r
	return d * (edge / maxf(maxf(absf(d.x), absf(d.z)), 0.1) + 0.1) + off


## Por el camino hasta cerca del escudo y, allí, en abanico; los sueltos, derechos a él.
func _to_shield(here: Vector3) -> Vector3:
	var far: float = far_stand()
	var stand: float = FortLayout.DOME_R + (far if far > 0.0 else _f.foe.reach + _f.body_radius())
	if _f.stray:
		return here.normalized() * stand
	var d: Vector3 = FortLayout.road_dir(_f.road)
	if here.dot(d) > maxf(stand + 2.0, FAN_FROM):
		return d * stand + FortLayout.road_side(_f.road) * lane
	return d.rotated(Vector3.UP, FAN * lane / LANE_MAX) * stand


## Tiene que rodear el foso para dar con su puerta.
func off_road() -> bool:
	if _f.flying() or aloft or climb_t >= 0.0:
		return false
	var p: Vector3 = _f.global_position
	return FortLayout.inside_by(p) < 1.5 and StrayPath.loose(p, _f.road)


## A qué distancia del centro se planta el que vuela.
func fly_stand() -> float:
	if at_keep():
		return HIGH_RING + _f.body_radius()
	return FortLayout.dome_r(FLY_Y) + _f.body_radius() + 0.4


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
	var out: float = FortLayout.flat_length(_f.global_position)
	var r: float = _f.body_radius()
	if _f.flying():
		return out < fly_stand() + 0.6
	if aloft:
		return out < FortLayout.ALTAR_R + r + _f.foe.reach + 0.6
	if not at_keep():
		var far: float = far_stand()
		return out < FortLayout.DOME_R + (far + 0.4 if far > 0.0 else _f.foe.reach + r + 0.7)
	if off_road() or must_climb():
		return false
	if _f.ranged():
		return out < OVER_WALL
	var gap: float = maxf(absf(_f.global_position.x), absf(_f.global_position.z))
	return gap < FortLayout.KEEP_HALF + KEEP_GAP + r + _f.foe.reach


# --- A la azotea ----------------------------------------------------------------------------


## Le toca subir de un brinco (los gigantes y los que atacan de lejos, no).
func must_climb() -> bool:
	return at_keep() and not aloft and not (_f.foe.is_boss or _f.ranged() or _f.flying())


## En el aire no se coge impulso: antes tiene que tocar el suelo.
func can_leap() -> bool:
	return must_climb() and high <= 0.0 and not off_road()


func climb() -> void:
	climb_t = 0.0
	_from = _f.global_position
	var d := Vector3(_from.x, 0.0, _from.z).normalized()
	# Cada uno cae en un sitio, para que no se amontonen.
	d = d.rotated(Vector3.UP, randf_range(-0.8, 0.8))
	_to = d * (CLIMB_LAND + _f.body_radius())


## Dónde está en el brinco. Al caer en la azotea, `climb_t` vuelve a -1.
func climbing(delta: float) -> Vector3:
	climb_t += delta / CLIMB_SEC
	var u: float = clampf(climb_t, 0.0, 1.0)
	var p: Vector3 = _from.lerp(_to, smoothstep(0.35, 1.0, u))
	high = FortLayout.KEEP_H * sin(minf(u * 1.35, 1.0) * PI * 0.5) + CLIMB_OVER * sin(PI * u)
	if u >= 1.0:
		climb_t = -1.0
		aloft = true
		high = FortLayout.KEEP_H
	return Vector3(p.x, high, p.z)


# --- Dónde puede pisar ----------------------------------------------------------------------


func fly_height(p: Vector3, delta: float) -> float:
	var top: bool = at_keep() and FortLayout.flat_length(p) < RISE_FROM
	_fly_y = move_toward(_fly_y, HIGH_Y if top else FLY_Y, RISE_SPEED * delta)
	return _fly_y


## `p` sacado del escudo o de la muralla si se ha metido en ellos.
func keep_out(p: Vector3) -> Vector3:
	if at_keep():
		return StrayPath.keep_out(p, _f.body_radius()) if off_road() else p
	var stand: float = fly_stand() - 0.3 if _f.flying() else FortLayout.DOME_R + _f.body_radius()
	var gap: float = stand - FortLayout.flat_length(p)
	return p + Vector3(p.x, 0.0, p.z).normalized() * gap if gap > 0.0 else p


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
