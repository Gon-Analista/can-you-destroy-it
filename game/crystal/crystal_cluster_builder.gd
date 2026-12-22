class_name CrystalClusterBuilder
extends RefCounted
## Mallas de los fragmentos sueltos del cristal: modelos de Blender (`tools/blender/crystals.py`),
## varios por tipo y con las medidas de `data/shards/*.tres`. (El Cristal Madre ya no es una malla
## fija: es un volumen excavable, ver CrystalVolume y tools/crystal_volume.py.)

const MODEL: PackedScene = preload("res://crystal/models/crystals.glb")
## Fragmentos distintos que hay de cada tipo.
const VARIANTS: int = 3


## Malla de un fragmento suelto del tipo `type`; `seed_value` elige cuál de sus variantes.
static func build_shard_mesh(type: ShardType, seed_value: int) -> ArrayMesh:
	return ModelKit.mesh(MODEL, StringName("%s_%d" % [type.id, seed_value % VARIANTS]))
