class_name FortLayout
extends RefCounted
## Las medidas del castillo (m), las mismas que en `tools/blender/fortress.py`: un hexágono de
## murallas con la torre del homenaje en el centro. Los paños de `GATE_SIDES` tienen puerta; por
## cada una entra un camino. Todo sale de aquí: modelos, colisiones, la horda y los solares.

const SIDES: int = 6
const APOTHEM: float = 24.0
const CORNER_R: float = 27.713
const TOWER_R: float = 3.6
const WALK_Y: float = 5.0
const WALL_HALF: float = 11.156
const WALL_FRONT: float = 1.3
const GATE_HALF: float = 3.0
const GATE_TOP: float = 3.8
## La barrera sale por delante de la muralla, entre los dos torreones: así quien la golpea queda a
## la vista (y a tiro) del mago asomado al adarve. Distancia al centro y media anchura.
const WARD_R: float = APOTHEM + 2.7
const WARD_HALF: float = 3.5
## Escaleras: centro (en el paño, desde su mitad), largo y ancho.
const STAIR_X: float = 4.2
const STAIR_RUN: float = 8.4
const STAIR_W: float = 2.0
const KEEP_HALF: float = 7.0
const KEEP_H: float = 13.0
const HALL_HALF: float = 4.5
const HALL_BACK: float = -1.0
const HALL_H: float = 4.6
const BED := Vector3(0.0, 0.08, 0.9)
## Donde se despierta y donde se vuelve al dormir.
const WAKE := Vector3(0.0, 0.2, 3.4)
## Donde sale la horda (m del centro).
const SPAWN_R: float = 98.0
## Runas de los caminos: a esta distancia del centro.
const TRAP_R: float = 41.0
const GATES: int = 2
## El sur (donde mira la alcoba) y el este: desde la esquina de en medio se ven las dos.
const GATE_SIDES: PackedInt32Array = [0, 2]


## Hacia fuera del paño `side`.
static func out(side: int) -> Vector3:
	var a: float = TAU * float(side) / float(SIDES)
	return Vector3(sin(a), 0.0, cos(a))


## Marco del paño: +Z hacia fuera, X a lo largo de la muralla, origen en su mitad a ras de suelo.
static func wall_frame(side: int) -> Transform3D:
	var a: float = TAU * float(side) / float(SIDES)
	return Transform3D(Basis(Vector3.UP, a), out(side) * APOTHEM)


## Marco de la torre de esquina entre el paño `i` y el siguiente.
static func corner_frame(i: int) -> Transform3D:
	var a: float = TAU * (float(i) + 0.5) / float(SIDES)
	return Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0.0, cos(a)) * CORNER_R)


static func gate_side(road: int) -> int:
	return GATE_SIDES[road]


static func road_dir(road: int) -> Vector3:
	return out(gate_side(road))


## A la derecha del camino (mirando hacia fuera).
static func road_side(road: int) -> Vector3:
	return wall_frame(gate_side(road)).basis.x


static func trap_at(road: int) -> Vector3:
	return road_dir(road) * TRAP_R


## Camino al que mira `p` (el de la puerta más cercana en ángulo).
static func road_near(p: Vector3) -> int:
	var best: int = 0
	var best_dot: float = -INF
	var d := Vector3(p.x, 0.0, p.z)
	for r: int in GATES:
		var k: float = d.dot(road_dir(r))
		if k > best_dot:
			best_dot = k
			best = r
	return best


## El paño al que mira `p`.
static func side_near(p: Vector3) -> int:
	return posmod(roundi(atan2(p.x, p.z) / TAU * float(SIDES)), SIDES)


## Distancia de `p` a la muralla por dentro (positiva: dentro del hexágono).
static func inside_by(p: Vector3) -> float:
	var worst: float = INF
	for s: int in SIDES:
		worst = minf(worst, APOTHEM - Vector3(p.x, 0.0, p.z).dot(out(s)))
	return worst
