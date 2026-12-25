class_name StarFigures
extends RefCounted
## Las figuras que hace dibujar la Constelación: puntos (x a la derecha, y arriba, de -1 a 1) en el
## orden de un solo trazo que acaba donde empezó. Con el nivel salen otras más enrevesadas.

## Las estrellas que tiene la mayor.
const MAX_POINTS: int = 9

const GEM: Array[Vector2] = [
	Vector2(0.0, -1.0),
	Vector2(-1.0, 0.25),
	Vector2(-0.5, 0.8),
	Vector2(0.5, 0.8),
	Vector2(1.0, 0.25)
]
const BOLT: Array[Vector2] = [
	Vector2(0.3, 1.0),
	Vector2(-0.65, -0.12),
	Vector2(-0.02, -0.12),
	Vector2(-0.35, -1.0),
	Vector2(0.65, 0.24),
	Vector2(0.02, 0.24)
]
const CROWN: Array[Vector2] = [
	Vector2(0.0, 0.9),
	Vector2(-0.45, 0.0),
	Vector2(-1.0, 0.55),
	Vector2(-0.8, -0.7),
	Vector2(0.8, -0.7),
	Vector2(1.0, 0.55),
	Vector2(0.45, 0.0)
]
const HEART: Array[Vector2] = [
	Vector2(0.0, 0.35),
	Vector2(-0.45, 0.85),
	Vector2(-0.98, 0.5),
	Vector2(-0.85, -0.1),
	Vector2(0.0, -1.0),
	Vector2(0.85, -0.1),
	Vector2(0.98, 0.5),
	Vector2(0.45, 0.85)
]
const CAT: Array[Vector2] = [
	Vector2(-0.8, 1.0),
	Vector2(-0.35, 0.45),
	Vector2(0.35, 0.45),
	Vector2(0.8, 1.0),
	Vector2(0.95, -0.1),
	Vector2(0.45, -0.8),
	Vector2(-0.45, -0.8),
	Vector2(-0.95, -0.1)
]
## Nivel desde el que sale cada una, de la más fácil a la más difícil.
const FROM: Array[int] = [1, 1, 1, 3, 4, 6, 8, 10, 13]
## Las dibujadas a mano, y las estrellas: puntas y de cuántas en cuántas salta el trazo.
const DRAWN: Dictionary[int, Array] = {1: GEM, 2: BOLT, 3: CROWN, 4: HEART, 5: CAT}
const STARS: Dictionary[int, Vector2i] = {
	0: Vector2i(5, 2), 6: Vector2i(7, 3), 7: Vector2i(8, 3), 8: Vector2i(9, 4)
}
## De cuántas se elige: a niveles altos ya no salen las primeras.
const CHOICES: int = 5


## Los puntos de la figura `i` (en el orden de `FROM`).
static func points(i: int) -> Array[Vector2]:
	if DRAWN.has(i):
		return DRAWN[i]
	var star: Vector2i = STARS[i]
	return _star(star.x, star.y)


## Una figura para ese nivel, distinta de la última (`last`, -1 si es la primera: la estrella).
static func pick(level: int, last: int) -> int:
	var known: int = FROM.size()
	while FROM[known - 1] > level:
		known -= 1
	if last < 0:
		return 0
	var out: Array[int] = []
	for i: int in range(maxi(known - CHOICES, 0), known):
		if i != last:
			out.append(i)
	return out.pick_random()


## Estrella de `n` puntas saltando de `skip` en `skip`, con una punta arriba.
static func _star(n: int, skip: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in n:
		out.append(Vector2.from_angle(PI * 0.5 + TAU * float(i * skip) / float(n)))
	return out
