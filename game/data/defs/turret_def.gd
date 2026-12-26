class_name TurretDef
extends Resource
## Una torreta del castillo (`data/defense/turrets/*.tres`). Pega en proporción a la magia del mago
## (el golpe de su mejor mano), así que sigue sirviendo el último día.

enum Kind { EMBER, FROST, STORM, ROCK }

@export var id: StringName
@export var display_name: String
@export var tip: String
@export var kind: Kind = Kind.EMBER
@export var color: Color = Color("#ff8a2a")
## Daño por disparo, en golpes de la mano del mago.
@export var power: float = 0.5
@export var interval_sec: float = 1.0
@export var radius: float = 30.0
## Radio del golpe (0 = a uno solo) y a cuántos salta (Trueno).
@export var splash: float = 0.0
@export var jumps: int = 0
## Cuánto frena (0,5 = a la mitad) y durante cuántos segundos (Escarcha).
@export var slow: float = 0.0
@export var slow_sec: float = 0.0
## Vuelo del proyectil (m/s; 0 = instantáneo) y si puede dar a los que vuelan.
@export var shot_speed: float = 30.0
@export var hits_air: bool = true
@export var shot_sfx: AudioStream
