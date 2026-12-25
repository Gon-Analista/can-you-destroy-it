class_name WorldLayout
extends RefCounted
## Dónde está cada cosa en el claro del valle (m). Un solo sitio para que el valle, los caminos,
## el Pilón, el Santuario y el jugador estén de acuerdo.
## El Cristal Madre está en el origen: un racimo que se puede excavar (crystal/data, horneado
## con tools/crystal_volume.py), de ~210 m de alto y una base de ~150 m de ancho (tres veces un
## 25 % más grande que el primero). Las estaciones comparten el claro al norte de la casucha; al
## crecer el cristal, todas (y la casucha) se corrieron 16 m hacia el sur (+z) a la vez, así que
## quedan igual entre sí y a la misma distancia de la cara del cristal que tienen delante.
## El aprendiz empieza dentro de su casucha (`HUT`), con la puerta mirando al cristal.

## Radio aproximado de la base del racimo (m), para dejar libre el suelo a su alrededor.
const CRYSTAL_FOOTPRINT: float = 78.0
## Hasta dónde se puede ir desde el centro: el suelo (480 m de lado) se acaba poco después. Y lo
## más alto que se vuela: algo por encima de la punta del cristal.
const VALLEY_LIMIT: float = 230.0
const SKY_LIMIT: float = 240.0
## La casucha del aprendiz: la puerta (lado -z) da al cristal.
const HUT := Vector3(0.0, 0.0, 109.0)
## Dentro de la casucha, mirando a la puerta.
const PLAYER_START := Vector3(0.0, 0.2, 111.2)
## El Pilón y su Tragón: al oeste del camino, en un claro libre de los racimos del pie del
## cristal (antes, en (5, 58), quedaba encajado detrás de uno). Su frente (la boca del
## Tragón, `PYLON_FRONT`) mira al cristal: se llega con la bolsa llena de frente, sin rodearlo.
const PYLON := Vector3(-22.0, 0.0, 88.5)
## El Tragón, entre el camino y el Pilón y girado hacia fuera: enseña la cara a quien llega y el
## trasero al Pilón (local del Pilón), con sitio de sobra para ver el tubo entre los dos.
## El de `tools/blender/glutton.py` cuenta con este sitio y este giro.
const GLUTTON_LOCAL := Vector3(8.6, 0.0, 0.3)
const GLUTTON_YAW_DEG: float = -52.0
## Donde se planta el jugador: delante del Tragón, del lado del cristal (local del Pilón).
const PYLON_FRONT_LOCAL := Vector3(10.5, 0.0, -3.4)
## La explanada del Tragón: la tierra delante y debajo de él (local del Pilón).
const GLUTTON_YARD_LOCAL := Vector3(8.3, 0.0, -1.2)
## El tramo del tubo que va por el suelo, del Tragón al Pilón (local del Pilón).
const HOSE_FROM_LOCAL := Vector3(6.7, 0.0, 1.8)
const HOSE_TO_LOCAL := Vector3(2.0, 0.0, 0.4)
const SANCTUM := Vector3(21.0, 0.0, 88.5)
## La Jaula de Familiares (GDD 4.3): al oeste de la casucha, a más de 10 m del Tragón y del Pilón,
## a la vista desde el camino y sin pisarlo. Aparece al comprar el primer familiar.
const FAMILIAR_NEST := Vector3(-12.5, 0.0, 101.5)


## Giro del Pilón (radianes): su -z local apunta al centro del cristal.
static func pylon_yaw() -> float:
	return atan2(PYLON.x, PYLON.z)


## Un punto local del Pilón (`GLUTTON_LOCAL`, `PYLON_FRONT_LOCAL`...) en el mundo.
static func pylon_point(local: Vector3) -> Vector3:
	return PYLON + Basis(Vector3.UP, pylon_yaw()) * local


## Metros de (x, z) al tubo que va por el suelo del Tragón al Pilón.
static func hose_distance(x: float, z: float) -> float:
	var a: Vector3 = pylon_point(HOSE_FROM_LOCAL)
	var b: Vector3 = pylon_point(HOSE_TO_LOCAL)
	var p := Vector2(x, z)
	return p.distance_to(
		Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
	)


## Orientación del Santuario: el lado abierto del templete mira al cristal.
const SANCTUM_YAW_DEG: float = 50.0
## El Espejo del Archimago (GDD 4.3): junto al Santuario, en el lado del cristal y a más de 6 m
## del atril (no se pisan los dos "F"), mirando hacia el claro.
const ARCHMAGE_MIRROR := Vector3(25.8, 0.0, 83.1)
const ARCHMAGE_MIRROR_YAW_DEG: float = -130.0
## La Mesa de Runas (GDD 4.3): al otro lado del Santuario, junto al final de su camino (a más
## de 6 m del atril y del espejo), con su frente hacia el claro.
const RUNE_TABLE := Vector3(14.8, 0.0, 93.9)
const RUNE_TABLE_YAW_DEG: float = -104.0
## La Vitrina del Báculo (GDD 4.3): al sur del final del camino del Santuario, a la vista al
## llegar y a más de 6 m del atril, del espejo y de la mesa, con su frente hacia el camino.
const STAFF_VITRINE := Vector3(13.5, 0.0, 82.0)
const STAFF_VITRINE_YAW_DEG: float = -60.0
