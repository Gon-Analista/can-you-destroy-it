class_name DreamDef
extends Resource
## Un sueño del modo de defensa: al dormir se elige uno de tres y dura toda la partida
## (`data/defense/dreams/*.tres`). `stat` lo lee `DefenseRun.dream()`.

@export var id: StringName
@export var display_name: String
## Con un %s donde va el número de la tabla.
@export var description: String
@export var stat: StringName
## Valor en cada nivel (su tamaño es cuántas veces se puede soñar).
@export var values: PackedFloat32Array = PackedFloat32Array([1.0])
## El número que se enseña de cada nivel ("+20 %").
@export var shown: PackedStringArray = PackedStringArray()
@export var color: Color = Color("#c79bff")
## Dibujo de su carta (ver `DreamScreen.ICONS`).
@export var icon: StringName = &"moon"
