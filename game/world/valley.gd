@tool
class_name Valley
extends Node3D
## El Valle del Cristal. El suelo ondulado sale de una cuenta (`ground_height`, la misma que usan
## los caminos y todo lo que se planta); la sierra nevada, el peñón con su castillo, las casas de
## la aldea y los árboles son modelos de Blender (`tools/blender/land.py`) que aquí se colocan.

const NATURE: PackedScene = preload("res://world/models/nature.glb")
const REALM: PackedScene = preload("res://world/models/realm.glb")
const C_GRASS := Color("#3f9a3c")
const C_DIRT := Color("#b98d5a")
## Barrios de la aldea (los mismos centros que en ValleyMilestones, que les pone faroles).
const VILLAGE: Array[Vector3] = [Vector3(-85, 0, -105), Vector3(-130, 0, -30), Vector3(75, 0, -135)]
const HOUSES_PER_BARRIO: int = 6
## Suelo: lado (m) y celdas por lado.
const GROUND_SIZE_M: float = 480.0
const GROUND_CELLS: int = 96

## Lado de los trozos del bosque (ver ChunkedMultiMesh).
const FOREST_CELL_M: float = 48.0

@export var seed_value: int = 7
@export var tree_count: int = 900
## Anillo de tierra pisada alrededor del cristal; sin cristal (el castillo) no pinta nada.
@export var crystal_ring: bool = true
@export var rebuild: bool = false:
	set(value):
		if value:
			_build()

var _toon: ShaderMaterial


func _ready() -> void:
	_build()


## Altura del terreno: llano en el claro del cristal, sube hacia los bordes del valle.
static func ground_height(x: float, z: float) -> float:
	var r: float = Vector2(x, z).length()
	var edge: float = r - WorldLayout.CRYSTAL_FOOTPRINT
	var rise: float = smoothstep(38.0, 148.0, edge) * 24.0
	var waves: float = sin(x * 0.045) * cos(z * 0.05) * 2.2 + sin(x * 0.11 + z * 0.07) * 0.8
	return rise + waves * smoothstep(28.0, 68.0, edge)


## Altura del suelo tal como se ve y se pisa: la de los triángulos de la malla, que entre vértice
## y vértice se aparta hasta 15 cm de `ground_height` (bastante para enterrar una mata de hierba).
static func surface_height(x: float, z: float) -> float:
	var cell: float = GROUND_SIZE_M / GROUND_CELLS
	var x0: float = floorf(x / cell) * cell
	var z0: float = floorf(z / cell) * cell
	var u: float = (x - x0) / cell
	var v: float = (z - z0) / cell
	var a: float = ground_height(x0, z0)
	var c: float = ground_height(x0 + cell, z0 + cell)
	if u > v:
		var b: float = ground_height(x0 + cell, z0)
		return a + (b - a) * u + (c - b) * v
	var d: float = ground_height(x0, z0 + cell)
	return a + (c - d) * u + (d - a) * v


func _build() -> void:
	for child: Node in get_children():
		child.queue_free()
	# Toon con textura pixel art procedural (hierba, roca, hojas...; ver terrain.gdshader).
	_toon = ShaderMaterial.new()
	_toon.shader = preload("res://world/terrain.gdshader")
	_toon.set_shader_parameter("rim", 0.25)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var ground: MeshInstance3D = _add_mesh("Ground", _build_ground(rng))
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundBody"
	ground_body.collision_layer = 1
	ground_body.collision_mask = 0
	var ground_col := CollisionShape3D.new()
	ground_col.shape = ground.mesh.create_trimesh_shape()
	ground_body.add_child(ground_col)
	add_child(ground_body)
	ModelKit.add(self, REALM, &"Mountains", _toon)
	ModelKit.add(self, REALM, &"CastleHill", _toon)
	ModelKit.add(self, REALM, &"Castle", _toon)
	_add_village(rng)
	_add_forest(rng)


func _add_mesh(node_name: String, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = _toon
	add_child(mi)
	return mi


func _build_ground(rng: RandomNumberGenerator) -> ArrayMesh:
	var st: SurfaceTool = MeshKit.begin()
	var size: float = GROUND_SIZE_M
	var cells: int = GROUND_CELLS
	var step_size: float = size / cells
	var grass: Color = MeshKit.tag(C_GRASS, MeshKit.PAT_GRASS)
	var dirt: Color = MeshKit.tag(C_DIRT, MeshKit.PAT_DIRT)
	for iz: int in cells:
		for ix: int in cells:
			var x0: float = -size * 0.5 + ix * step_size
			var z0: float = -size * 0.5 + iz * step_size
			var p: Array[Vector3] = [
				Vector3(x0, 0, z0),
				Vector3(x0 + step_size, 0, z0),
				Vector3(x0 + step_size, 0, z0 + step_size),
				Vector3(x0, 0, z0 + step_size),
			]
			var nrm: Array[Vector3] = []
			for i: int in 4:
				var q: Vector3 = p[i]
				q.y = ground_height(q.x, q.z)
				p[i] = q
				nrm.append(ground_normal(q.x, q.z))
			var center: Vector3 = (p[0] + p[2]) * 0.5
			# El color sólo dice qué dibujar: las manchas de hierba las pone el shader.
			var col: Color = grass
			# Claro alrededor del cristal: tierra pisada en anillo.
			var r: float = Vector2(center.x, center.z).length()
			if (
				r > WorldLayout.CRYSTAL_FOOTPRINT - 2.0
				and r < WorldLayout.CRYSTAL_FOOTPRINT + 3.0
				and rng.randf() < 0.55
				and crystal_ring
			):
				col = dirt
			var below: Vector3 = center - Vector3(0, 5, 0)
			MeshKit.add_tri_smooth(st, p[0], p[1], p[2], nrm[0], nrm[1], nrm[2], col, below)
			MeshKit.add_tri_smooth(st, p[0], p[2], p[3], nrm[0], nrm[2], nrm[3], col, below)
	return MeshKit.commit(st)


## Normal suave del terreno (diferencias centradas): el suelo deja de verse a facetas.
static func ground_normal(x: float, z: float) -> Vector3:
	var e: float = 0.5
	var dx: float = ground_height(x + e, z) - ground_height(x - e, z)
	var dz: float = ground_height(x, z + e) - ground_height(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


## Cada barrio: un campanario y seis casas en corro, con la puerta hacia él.
func _add_village(rng: RandomNumberGenerator) -> void:
	var houses: Array[Array] = [[], [], []]
	var belfries: Array[Transform3D] = []
	for c: Vector3 in VILLAGE:
		belfries.append(Transform3D(Basis.IDENTITY, Vector3(c.x, ground_height(c.x, c.z), c.z)))
		for i: int in HOUSES_PER_BARRIO:
			var a: float = TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / float(HOUSES_PER_BARRIO)
			var p: Vector3 = c + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(10.5, 14.5)
			p.y = ground_height(p.x, p.z)
			var yaw: float = -a - PI * 0.5 + rng.randf_range(-0.35, 0.35)
			var s: float = rng.randf_range(0.95, 1.2)
			var list: Array = houses[i % houses.size()]
			list.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p))
	for k: int in houses.size():
		_scatter("Houses%d" % k, StringName("House%d" % k), houses[k])
	_scatter("Belfries", &"Belfry", belfries)


## Varias copias de una pieza de la aldea.
func _scatter(node_name: String, part: StringName, xforms: Array) -> void:
	ChunkedMultiMesh.build(
		self,
		node_name,
		ModelKit.mesh(REALM, part),
		xforms,
		[],
		_toon,
		FOREST_CELL_M,
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)


## Si (x, z) cae entre las casas de un barrio.
func _in_village(x: float, z: float) -> bool:
	for c: Vector3 in VILLAGE:
		if Vector2(x - c.x, z - c.z).length() < 25.0:
			return true
	return false


func _add_forest(rng: RandomNumberGenerator) -> void:
	# Cuatro modelos: dos abetos y dos árboles de copa redonda, cada uno en su MultiMesh.
	var meshes: Array[ArrayMesh] = []
	for part: StringName in [&"FirA", &"FirB", &"OakA", &"OakB"]:
		meshes.append(ModelKit.mesh(NATURE, part))
	var xforms: Array[Array] = [[], [], [], []]
	var tints: Array[Array] = [[], [], [], []]
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.02
	var placed: int = 0
	var attempts: int = 0
	while placed < tree_count and attempts < tree_count * 8:
		attempts += 1
		var ang: float = rng.randf() * TAU
		var r: float = rng.randf_range(WorldLayout.CRYSTAL_FOOTPRINT + 26.0, 220.0)
		var x: float = cos(ang) * r
		var z: float = sin(ang) * r
		# El bosque se agrupa en manchas y deja libre la vista hacia el castillo y el cristal.
		if noise.get_noise_2d(x, z) < -0.05:
			continue
		if z > 10.0 and absf(x) < 60.0:
			continue
		# Ni encima del Pilón ni del Santuario.
		if (
			Vector2(x - WorldLayout.PYLON.x, z - WorldLayout.PYLON.z).length() < 9.0
			or Vector2(x - WorldLayout.SANCTUM.x, z - WorldLayout.SANCTUM.z).length() < 10.0
		):
			continue
		if _in_village(x, z):
			continue
		# Copas redondas sobre todo en el linde del claro; abetos más adentro y monte arriba.
		var broad_chance: float = lerpf(0.6, 0.15, smoothstep(122.0, 196.0, r))
		var kind: int = (2 if rng.randf() < broad_chance else 0) + rng.randi_range(0, 1)
		var s: float = rng.randf_range(1.6, 3.0) if kind < 2 else rng.randf_range(1.3, 2.1)
		var rot := Basis(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3(s, s * rng.randf_range(0.9, 1.2), s)
		)
		var list: Array = xforms[kind]
		list.append(Transform3D(rot, Vector3(x, ground_height(x, z) - 0.2, z)))
		var v: float = rng.randf_range(0.88, 1.08)
		var tint_list: Array = tints[kind]
		tint_list.append(Color(v, v * rng.randf_range(0.97, 1.03), v * 0.97, 1.0))
		placed += 1
	# Los árboles se mecen con las ondas de choque de los hechizos (el suelo, no: otro material).
	var forest_mat: ShaderMaterial = _toon.duplicate() as ShaderMaterial
	forest_mat.set_shader_parameter("bend", 0.025)
	# Por trozos de 48 m: la cámara y las sombras descartan los que no ven.
	for k: int in meshes.size():
		var chunks: Array[MultiMeshInstance3D] = ChunkedMultiMesh.build(
			self,
			"Forest%d" % k,
			meshes[k],
			xforms[k],
			tints[k],
			forest_mat,
			FOREST_CELL_M,
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		)
		# Cambian antes al modelo sencillo: son cientos y se dibujan también en cada sombra.
		for chunk: MultiMeshInstance3D in chunks:
			chunk.lod_bias = 0.6
