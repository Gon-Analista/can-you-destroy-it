class_name SkyLifeConfig
extends Resource
## Cada cuánto pasa algo por el cielo y quién puede pasar (`data/sky_life/sky_life_config.tres`).

@export var visitors: Array[SkyVisitorDef] = []
## Segundos hasta la primera, ya fuera de la casucha, y de cielo vacío entre una y otra.
@export var first_wait := Vector2(18.0, 35.0)
@export var wait := Vector2(60.0, 130.0)
## Con qué frecuencia pasan por delante de donde mira el mago, y a cuántos grados como mucho.
@export_range(0.0, 1.0) var in_view_chance: float = 0.8
@export var in_view_deg: float = 45.0
## Aire (m) que dejan alrededor del Cristal Madre.
@export var crystal_margin: float = 14.0
