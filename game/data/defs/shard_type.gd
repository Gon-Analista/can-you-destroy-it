class_name ShardType
extends Resource
## Tipo de fragmento que suelta el Cristal Madre. El tamaño depende del daño del golpe:
## se usa el tipo de mayor `min_damage` que el golpe alcance (un golpe resonante sube uno).

@export var id: StringName
@export var display_name: String
## Plural para el HUD ("3 astillas").
@export var display_name_plural: String
## Daño mínimo del golpe para soltar este tipo.
@export var min_damage: int = 0
## Valor del fragmento al entregarlo al Pilón (aún no se usa: M1b).
@export var value: int = 1
@export_group("Forma")
@export var radius: float = 0.25
@export var height: float = 0.45
@export var tip: float = 0.3
@export var sides: int = 5
@export_group("Sensación")
## Tono del sonido al recogerlo (más grande = más grave).
@export var pickup_pitch: float = 1.0
@export var launch_speed: float = 1.0

## Un fragmento de una capa dura es del mismo tamaño que `base` pero da más maná (`from_layer`).
var base: ShardType
var mana_mult: float = 1.0
var _bag_key: StringName


## Este mismo tamaño salido de la capa `layer_id`, que da `mult` veces su maná.
func from_layer(layer_id: StringName, mult: float) -> ShardType:
	var t: ShardType = duplicate()
	t.base = self
	t.mana_mult = mult
	t._bag_key = StringName("%s@%s" % [id, layer_id])
	return t


## El tipo de `ShardPool.ALL_TYPES` que le da forma, venga de la capa que venga.
func size_type() -> ShardType:
	return base if base else self


## Con qué nombre se guarda en la bolsa.
func bag_key() -> StringName:
	return _bag_key if base else id
