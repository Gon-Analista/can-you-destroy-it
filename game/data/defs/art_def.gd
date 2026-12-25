class_name ArtDef
extends Resource
## Un Arte: hechizo grande con tecla propia que no es cargar y soltar, sino hacer algo mientras dura
## (dibujar cortes con el tiempo parado, moldear un sol, unir estrellas, guiar un dragón). Se
## aprende en el Grimorio (`unlock_upgrade`), sube con la Potencia de su elemento (niveles 1 a 15) y
## tiene su propia recarga larga y su coste de Reserva. Lo lleva `SpellArts`.

@export var id: StringName
@export var display_name: String
## Frase corta al empezar: qué hacer con el ratón.
@export var how: String
## Id de su ElementDef: de su Potencia salen el nivel y el daño.
@export var element: StringName
@export var unlock_upgrade: StringName
## Acción de `project.godot` que lo lanza.
@export var action: StringName
## Script del Arte (extiende `SpellArt`).
@export var script_path: String
## Golpe en el cristal: aspecto, sonido, área y quemadura (no se lanza ni sale en el Libro).
@export var recipe: SpellRecipe
@export_group("Reglas")
## Reserva que gasta al empezar.
@export var mana_cost: float = 100.0
## Segundos hasta poder repetirlo, desde que termina de canalizarse.
@export var cooldown_sec: float = 30.0
## Segundos (reales) que se puede estar canalizando.
@export var channel_sec: float = 6.0
## Velocidad del juego mientras se canaliza (1 = normal; 0,02 = tiempo parado).
@export_range(0.01, 1.0) var world_scale: float = 1.0
## Daño total bien ejecutado, en veces el de dos manos de ese nivel cargadas a tope.
@export var damage_mult: float = 10.0
## Ajuste del daño por nivel (1..15): un Arte que da de lleno en las capas duras aprovecha menos que
## otro el mismo daño. Vacío, 1.
@export var trim_by_level: PackedFloat32Array = PackedFloat32Array()
## Cortes, metros del haz, metros del sol o segundos del dragón: uno por nivel (1..15).
@export var amount_by_level: PackedFloat32Array = PackedFloat32Array()
## Suena al empezarla, por encima de todo (`tools/sfx/world.py`).
@export var begin_sfx: AudioStream
@export_group("Aspecto")
@export var color: Color = Color(1.0, 0.6, 0.2)
@export var hot: Color = Color(1.0, 0.95, 0.8)


func amount(level: int) -> float:
	if amount_by_level.is_empty():
		return 1.0
	return amount_by_level[clampi(level, 1, amount_by_level.size()) - 1]


## Daño de nivel `level`, en veces el de dos manos.
func strength(level: int) -> float:
	if trim_by_level.is_empty():
		return damage_mult
	return damage_mult * trim_by_level[clampi(level, 1, trim_by_level.size()) - 1]
