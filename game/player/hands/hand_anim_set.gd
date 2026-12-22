class_name HandAnimSet
extends Resource
## Hoja de sprites animada de la mano IZQUIERDA (la derecha es su reflejo). La escribe
## `tools/blender/make_hands.py`: no se edita a mano.

@export var texture: Texture2D
## Normal map con el mismo orden de cuadros (OpenGL, +Y arriba).
@export var normal_map: Texture2D
@export var columns: int = 1
@export var rows: int = 1
## Clip -> (primer cuadro, cuántos, cuadros por segundo; 0 = no lo mueve el reloj).
@export var clips: Dictionary[StringName, Vector3i] = {}
## Dónde flota la llama en cada cuadro (píxeles dentro del cuadro).
@export var flame: PackedVector2Array = PackedVector2Array()
## Alturas del cuadro a partir de las que `hand_rank.gdshader` busca la gema y la tela.
@export var gem_from: float = 85.0
@export var sleeve_from: float = 100.0
