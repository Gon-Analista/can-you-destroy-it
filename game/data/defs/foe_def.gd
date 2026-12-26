class_name FoeDef
extends Resource
## Un papel de la horda del modo de defensa (`defense/`): qué bicho es, cuánto aguanta, cómo ataca
## el castillo y qué lleva puesto. Cada uno pide una respuesta distinta y se ve de lejos cuál es
## (`data/defense/foes/*.tres`).

## Cómo ataca: a golpes contra la puerta, escupiendo desde lejos, estallando en ella o volando por
## encima de la muralla hasta la torre. Los jefes: saltan y caen a plomo (SLAM), lanzan peñascos con
## su catapulta (THROW) o echan un chorro de fuego (BREATH).
enum Attack { MELEE, SPIT, BLAST, FLY, SLAM, THROW, BREATH }

@export var id: StringName
## Nombre en la horda (en español; se traduce con tr()).
@export var display_name: String
## Qué hace y cómo pararlo, en una frase: sale la mañana en que aparece por primera vez.
@export var tip: String
## La especie: cuerpo, voz y colores.
@export var critter: CritterDef
@export var attack: Attack = Attack.MELEE
## Su cara para el parte del día y su retrato para cuando se presenta (los saca
## `tools/blender/horde.py --portraits`).
@export var icon: Texture2D
@export var portrait: Texture2D

@export_group("Aguante")
## Vida respecto a la del día (`DefenseConfig.foe_hp`).
@export var hp: float = 1.0
## Armadura, respecto a su vida: el casco se come la mitad del daño hasta que cae.
@export var armor: float = 0.0
## Cuánto lo empujan, frenan o aturden los hechizos (0 = nada).
@export_range(0.0, 1.0) var control: float = 1.0
@export var is_boss: bool = false

@export_group("Marcha")
@export var speed: float = 3.0
## Escala del bicho sobre su tamaño de siempre.
@export var scale: float = 1.0

@export_group("Ataque")
@export var damage: float = 5.0
@export var attack_sec: float = 1.3
## Desde dónde ataca (m).
@export var reach: float = 0.8
## Lo que dura el golpe entero, con su aviso (s).
@export var swing_sec: float = 0.55
## Giro de los brazos al coger impulso y al pegar (rad).
@export var arm_windup: float = 0.0
@export var arm_hit: float = 0.0
## Radio de su estallido (sólo BLAST).
@export var blast_radius: float = 0.0

@export_group("Jefe")
## A quién llama cada vez que pierde un cuarto de vida, y a cuántos.
@export var minions: StringName
@export var minion_count: int = 0
## Segundos que su bramido deja mudas las torretas (0 = no brama).
@export var roar_sec: float = 0.0

@export_group("En la horda")
## Lo que cuenta en la oleada y en el maná que suelta (un gelatín = 1).
@export var weight: float = 1.0
## Día en que aparece por primera vez y lo a menudo que sale después.
@export var first_day: int = 1
@export var often: float = 1.0
## Color con el que sale en el plano y en los avisos.
@export var icon_color: Color = Color("#7ee05a")
