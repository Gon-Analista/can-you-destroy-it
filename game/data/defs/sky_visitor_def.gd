class_name SkyVisitorDef
extends Resource
## Una criatura que cruza el cielo de vez en cuando (`SkyLife`): cómo es, cuándo sale, por dónde
## pasa y cómo se mueve (`data/sky_life/*.tres`). Modelos: `tools/blender/sky_creatures.py`.

@export var id: StringName = &""
@export var model: PackedScene
## Metros que mide en el valle cada unidad del modelo.
@export var scale: float = 20.0

@export_group("Cuándo")
## Probabilidad relativa de que le toque de día, al amanecer o al atardecer, y de noche.
@export var weight_day: float = 1.0
@export var weight_dusk: float = 1.0
@export var weight_night: float = 1.0

@export_group("Grupo")
## Cuántas van juntas.
@export var count_min: int = 1
@export var count_max: int = 1
## Tamaño de las que siguen a la primera, respecto a ella (al azar en el rango).
@export var follower_scale := Vector2(1.0, 1.0)
## Separación entre ellas (m): de lado, en altura y hacia atrás.
@export var spacing := Vector3(20.0, 5.0, 20.0)
## Van revueltas en vez de en punta de flecha.
@export var loose: bool = false

@export_group("Paso")
## Altura (m) y distancia al mago (m, en horizontal) por la que pasan.
@export var height := Vector2(80.0, 130.0)
@export var distance := Vector2(150.0, 240.0)
@export var speed: float = 10.0
## Metros de recorrido a cada lado del punto más vistoso; al principio y al final se funden.
@export var reach: float = 340.0
@export var fade_distance: float = 90.0
## Serpenteo del rumbo y sube y baja (m).
@export var weave: float = 10.0
@export var bob: float = 4.0
## Flotan derechas en vez de mirar hacia donde van.
@export var upright: bool = false

@export_group("Movimiento del cuerpo")
## Onda que recorre el cuerpo (unidades del modelo): de lado y en vertical, su largo y a cuánto
## corre respecto al avance (1 = el cuerpo pasa por donde pasó la cabeza).
@export var wave := Vector2.ZERO
@export var wave_length: float = 3.0
@export var wave_rate: float = 1.0
## Desde qué z del modelo ondula y hasta cuál crece (la cabeza va quieta).
@export var wave_from: float = -1.0
@export var wave_to: float = 1.0
## Aleteo: ángulo (grados), veces por segundo, retraso de la punta (rad) y dónde nace el ala.
@export var flap_deg: float = 0.0
@export var flap_hz: float = 0.3
@export var flap_lag: float = 1.2
@export var wing_root: float = 0.1
## 0 aletea siempre; 1 planea a ratos.
@export var glide: float = 0.0
## Vaivén de lo que cuelga (tentáculos, bigotes) y latido de la campana (medusas).
@export var sway: float = 0.0
@export var pulse: float = 0.0

@export_group("Luz y estela")
## Luz propia (UV.y del modelo) de día y de noche.
@export var glow_day: float = 0.5
@export var glow_night: float = 2.0
## 1 = opaca.
@export_range(0.0, 1.0) var opacity: float = 1.0
## Motas que deja cada una: cuántas, de qué color, de qué tamaño (m) y cuánto caen (m/s).
@export var motes: int = 0
@export var mote_color := Color(1.0, 0.9, 0.6)
@export var mote_size: float = 1.6
@export var mote_fall: float = 1.0

@export_group("Voz")
@export var voice: AudioStream
@export var voice_db: float = -6.0
## Segundos entre una llamada y la siguiente (al azar en el rango).
@export var voice_every := Vector2(12.0, 22.0)
