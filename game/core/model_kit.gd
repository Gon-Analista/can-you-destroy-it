class_name ModelKit
extends RefCounted
## Mallas de los modelos de Blender (`tools/blender/*.py` -> `<sitio>/models/*.glb`). Cada .glb trae
## varias piezas con nombre; el juego coge la que quiere y le pone su material (los modelos vienen
## sin él): color por vértice con la sombra de los rincones ya pintada, UV.y = brillo.

static var _cache: Dictionary[PackedScene, Dictionary] = {}


## La malla de la pieza `part` del modelo `scene`.
static func mesh(scene: PackedScene, part: StringName) -> ArrayMesh:
	if not _cache.has(scene):
		var found: Dictionary[StringName, ArrayMesh] = {}
		var root: Node = scene.instantiate()
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			found[StringName(n.name)] = (n as MeshInstance3D).mesh as ArrayMesh
		root.free()
		_cache[scene] = found
	var parts: Dictionary[StringName, ArrayMesh] = _cache[scene]
	assert(parts.has(part), "%s no tiene la pieza %s" % [scene.resource_path, part])
	return parts[part]


## Añade la pieza a `parent` como nodo con ese mismo nombre.
static func add(
	parent: Node,
	scene: PackedScene,
	part: StringName,
	material: Material,
	at: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = String(part)
	mi.mesh = mesh(scene, part)
	mi.material_override = material
	mi.position = at
	parent.add_child(mi)
	return mi
