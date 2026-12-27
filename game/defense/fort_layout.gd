class_name FortLayout
extends RefCounted
## Las medidas del castillo (m), las mismas que en `tools/blender/bulwark.py` y `fortress.py`: un
## desfiladero cerrado por acantilados con una sola muralla, recta y ancha, que lo cruza de lado a
## lado. Detrás, el patio y la torre del homenaje; delante, el campo por donde baja la horda. El
## frente mira a +Z. Todo sale de aquí: modelos, colisiones, la horda y los solares.

## El eje del adarve, media muralla (de roca a roca), su altura y sus caras respecto al eje.
const WALL_Z: float = 26.0
const WALL_HALF: float = 40.0
const WALK_Y: float = 7.0
const WALL_FRONT: float = 1.8
const WALL_BACK: float = -2.6
## El baluarte del centro, que sale hacia el foso con el cañón encima.
const BASTION_HALF: float = 4.3
const BASTION_FRONT: float = 5.6
## Las seis torres del frente, de izquierda a derecha según se mira al campo desde el castillo: su
## sitio, su alto y su radio.
const TOWERS: int = 6
const TOWER_X: PackedFloat32Array = [31.0, 19.0, 7.5, -7.5, -19.0, -31.0]
const TOWER_H: PackedFloat32Array = [13.5, 16.0, 19.0, 19.0, 16.0, 13.5]
const TOWER_Z: float = 28.6
const TOWER_R: float = 3.0
const MOAT_IN: float = 32.6
const MOAT_OUT: float = 37.2
## El escudo: una bóveda ancha y casi plana por delante (medio ancho, lo que sale y alto). Nace de
## la línea de losas de fuera del foso, así que quien lo golpea queda a tiro desde el adarve.
const DOME_W: float = 48.0
const DOME_D: float = 39.5
const DOME_H: float = 38.0
const DOME_POW: float = 6.0
## Escaleras: centro (desde el medio de la muralla), largo, ancho y sitio.
const STAIR_X: float = 7.6
const STAIR_RUN: float = 11.2
const STAIR_W: float = 2.0
const STAIR_Z: float = WALL_Z + WALL_BACK - STAIR_W * 0.5
const KEEP_HALF: float = 7.0
## La azotea, donde flota el cristal (a su centro apunta la horda).
const KEEP_H: float = 18.0
const CRYSTAL := Vector3(0.0, 24.8, 0.0)
## Lo que ocupa el altar en la azotea.
const ALTAR_R: float = 3.1
const HALL_HALF: float = 4.5
const HALL_BACK: float = -1.0
const HALL_H: float = 4.6
const BED := Vector3(0.0, 0.08, 0.9)
## Donde se despierta y donde se vuelve al dormir.
const WAKE := Vector3(0.0, 0.2, 3.4)
## Obeliscos del patio, a los lados de la alcoba: el del escudo y el del cristal.
const SHIELD_POST := Vector3(-5.7, 0.0, 10.0)
const CRYSTAL_POST := Vector3(5.7, 0.0, 10.0)
## Runas que suben a la azotea.
const LIFTS: PackedVector3Array = [Vector3(-9.6, 0.0, 1.5), Vector3(9.6, 0.0, 1.5)]
## El desfiladero: media anchura por la que se anda, dónde cierra por detrás y dónde por delante.
const FIELD_HALF: float = 35.0
const CLIFF_X: float = 40.0
const CLIFF_BACK: float = -13.0
const CLIFF_END: float = 138.0
## Los portales de la horda (hay uno por sector del campo) y dónde sale.
const SECTORS: int = 3
const SECTOR_X: PackedFloat32Array = [21.0, 0.0, -21.0]
const SECTOR_HALF: float = 10.0
const SPAWN_Z: float = 118.0
## Las runas del campo.
const TRAP_Z: float = 53.0
## El cañón (su eje de giro) y la campana (de dónde cuelga), a un lado del campo.
const CANNON := Vector3(0.0, WALK_Y + 2.0, 29.0)
const BELL := Vector3(-28.0, 0.0, 47.0)
const BELL_HANG: float = 11.0


## La terraza de la torre `i`, donde va su torreta.
static func tower_top(i: int) -> Vector3:
	return Vector3(TOWER_X[i], TOWER_H[i], TOWER_Z)


## El sitio del adarve al pie de la torre `i`, desde donde se construye.
static func tower_foot(i: int) -> Vector3:
	return Vector3(TOWER_X[i], WALK_Y, WALL_Z - 1.0)


static func trap_at(sector: int) -> Vector3:
	return Vector3(SECTOR_X[sector], 0.0, TRAP_Z)


static func sector_near(x: float) -> int:
	var best: int = 0
	for s: int in SECTORS:
		if absf(x - SECTOR_X[s]) < absf(x - SECTOR_X[best]):
			best = s
	return best


## Lo que `p` está por dentro del eje de la muralla (positivo: del lado del patio).
static func inside_by(p: Vector3) -> float:
	return WALL_Z - p.z


static func flat_length(p: Vector3) -> float:
	return Vector2(p.x, p.z).length()


## Lo que se encoge la bóveda a la altura `y`.
static func dome_k(y: float) -> float:
	return pow(maxf(0.0, 1.0 - pow(clampf(y / DOME_H, 0.0, 1.0), 3.0)), 1.0 / 3.0)


## Hasta qué z llega el escudo por delante, en `x` y a la altura `y`.
static func dome_z(x: float, y: float = 0.0) -> float:
	var k: float = dome_k(y)
	if k <= 0.0:
		return 0.0
	var u: float = pow(clampf(absf(x) / (DOME_W * k), 0.0, 1.0), DOME_POW)
	return DOME_D * k * pow(1.0 - u, 1.0 / DOME_POW)


## Lo que le falta a `p` para tocar el escudo por delante (negativo: ya está dentro).
static func gap(p: Vector3) -> float:
	return p.z - dome_z(p.x, maxf(p.y, 0.0))


## Bajo la bóveda (o donde estaría). Por los lados y por detrás hay roca: sólo cuenta el frente.
static func under_dome(p: Vector3) -> bool:
	return p.y < DOME_H and gap(p) < 0.0


## El punto del escudo que tiene delante quien viene del campo por `p`, a la altura `y`.
static func dome_point(p: Vector3, y: float) -> Vector3:
	var x: float = clampf(p.x, -FIELD_HALF, FIELD_HALF)
	return Vector3(x, y, dome_z(x, y))
