class_name ManaReserve
extends RefCounted
## La Reserva: el maná con el que se lanza (el Maná a secas es la moneda del Grimorio). Cada
## hechizo gasta lo suyo y se rellena sola: despacio mientras se lanza y mucho más deprisa al
## parar un momento. Reglas puras; los números, en `BalanceConfig` y en las mejoras `reserve` y
## `reserve_flow`. La lleva `GameState.reserve`. No se guarda: cada sesión empieza llena.

var value: float
var max_value: float
## Lo que se rellena por segundo mientras se lanza.
var flow: float
## Segundos sin gastar tras los que se rellena `rest_mult` veces más deprisa.
var rest_delay: float
var rest_mult: float
var _since_spend: float = INF


func _init(p_max: float, p_flow: float, p_rest_delay: float, p_rest_mult: float) -> void:
	max_value = p_max
	value = p_max
	flow = p_flow
	rest_delay = p_rest_delay
	rest_mult = p_rest_mult


func ratio() -> float:
	return clampf(value / maxf(max_value, 0.001), 0.0, 1.0)


func can_afford(cost: float) -> bool:
	return value + 0.001 >= cost


## Gasta `cost`. Si no llega, no gasta nada y devuelve false.
func spend(cost: float) -> bool:
	if not can_afford(cost):
		return false
	if cost > 0.0:
		value = maxf(0.0, value - cost)
		_since_spend = 0.0
	return true


## Devuelve parte de lo gastado (golpes resonantes).
func refund(amount: float) -> void:
	value = minf(max_value, value + maxf(amount, 0.0))


func is_resting() -> bool:
	return _since_spend >= rest_delay


func tick(delta: float) -> void:
	_since_spend += delta
	value = minf(max_value, value + flow * (rest_mult if is_resting() else 1.0) * delta)


## Una mejora cambia el tope o el caudal: lo que crece el tope llega ya lleno.
func resize(p_max: float, p_flow: float) -> void:
	value = clampf(value + maxf(p_max - max_value, 0.0), 0.0, p_max)
	max_value = p_max
	flow = p_flow


func fill() -> void:
	value = max_value
	_since_spend = INF
