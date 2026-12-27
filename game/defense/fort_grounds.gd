class_name FortGrounds
extends ValleyDetails
## El castillo y su desfiladero: dos paredes de roca que cierran los lados, la espalda y el fondo;
## los tres portales por donde sale la horda, un campo ancho con ruinas, menhires, lavanda y árboles
## en flor en las orillas, el foso recto al pie de la muralla y el patio con su fuente. Las piezas
## son de `tools/blender/grounds.py` y `bulwark.py`. El campo es llano de lado a lado: por él baja
## la horda a lo ancho.

const PARTS: PackedScene = preload("res://defense/models/grounds.glb")
const BULWARK: PackedScene = preload("res://defense/models/bulwark.glb")
const WATER: Shader = preload("res://defense/moat.gdshader")
const CIRCLE: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const ROAD_HALF: float = 3.1
const YARD_R: float = 18.5
const COBBLE: float = 6.0
const WATER_Y: float = 0.1
## Lo que se aparta de las orillas lo que estorba a la vista: el campo queda despejado.
const OPEN_X: float = 29.5
const FOUNTAIN := Vector3(-14.2, 0.0, 1.5)
## Arriates del patio: ángulo (grados desde el frente) y distancia.
const PLANTERS: PackedVector2Array = [
	Vector2(60, 16.0), Vector2(100, 17.0), Vector2(262, 21.0), Vector2(300, 16.0)
]
## Campos de lavanda (0) y trigo (1) en las orillas: x, z, hileras y cuál.
const FIELDS: PackedVector4Array = [
	Vector4(31, 62, 6, 0), Vector4(31, 88, 6, 1), Vector4(-31, 74, 6, 0), Vector4(-31, 100, 6, 1)
]
const RUINS: PackedVector2Array = [Vector2(33, 75), Vector2(-33, 88)]
const BLOSSOMS: int = 26
## La pared de roca: cada cuánto va un paño, lo que se mete en la montaña la segunda fila y su
## talla.
const CLIFF_STEP: float = 17.5
const CLIFF_DEEP: float = 13.0
const CLIFF_TALL: float = 1.45
const CLIFF_SET: float = 2.2
## El tope para el mago: por encima de la roca no se sale del desfiladero.
const SKY_LID: float = 90.0
## Islas: x, z, altura y modelo.
const ISLANDS: PackedVector4Array = [
	Vector4(58, 74, 46, 0),
	Vector4(-62, 96, 52, 1),
	Vector4(24, 150, 58, 2),
	Vector4(-20, 176, 48, 0),
	Vector4(70, 128, 62, 1),
	Vector4(-70, 40, 58, 2),
	Vector4(64, -20, 50, 0),
	Vector4(-46, -60, 54, 1)
]

var _glow: StandardMaterial3D
var _isles: Array[Node3D] = []
var _seals: Array[ShaderMaterial] = []
var _props: StaticBody3D
var _t: float = 0.0


func _hub() -> Vector3:
	return Vector3.ZERO


func _free(x: float, z: float, margin: float) -> bool:
	if absf(x) > FortLayout.CLIFF_X - 1.0 or z < FortLayout.CLIFF_BACK + 1.0:
		return false
	if z > FortLayout.CLIFF_END - 2.0:
		return false
	# Ni en la muralla, ni en el foso, ni pisando el patio o la torre.
	if z > FortLayout.STAIR_Z - 1.6 - margin and z < FortLayout.DOME_D + 0.9 + margin:
		return false
	if z < FortLayout.WALL_Z:
		if Vector2(x, z).length() < YARD_R + margin * 0.5:
			return false
	return not _near_path(x, z, ROAD_HALF + margin)


func _blocks_glutton_view(_x: float, _z: float) -> bool:
	return false


## Dirección a `deg` grados desde el sur (0 = +Z, 90 = +X), como los paños de la muralla.
static func _dir(deg: float) -> Vector3:
	var a: float = deg_to_rad(deg)
	return Vector3(sin(a), 0.0, cos(a))


func _build_paths() -> void:
	_props = StaticBody3D.new()
	_props.name = "Props"
	_props.collision_layer = Fortress.RAIL_LAYER
	_props.collision_mask = 0
	add_child(_props)
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.vertex_color_use_as_albedo = true
	_glow.vertex_color_is_srgb = true
	_glow.albedo_color = Color(1.35, 1.35, 1.35)
	var dirt: SurfaceTool = MeshKit.begin()
	var tiles: Array[Array] = [[], [], []]
	# De la alcoba a la muralla, y tres sendas pisadas que bajan de los portales y se juntan.
	_track(dirt, Vector3(0, 0, 15.0), Vector3(0, 0, FortLayout.STAIR_Z - 1.0))
	for k: int in FortLayout.SECTORS:
		var x: float = FortLayout.SECTOR_X[k]
		var mid := Vector3(x * 0.72, 0.0, 74.0)
		_track(dirt, Vector3(x, 0.0, FortLayout.SPAWN_Z + 4.0), mid)
		_track(dirt, mid, Vector3(x * 0.3, 0.0, FortLayout.DOME_D + 1.0))
	_pave(tiles, Vector3.BACK, 16.0, FortLayout.STAIR_Z - 1.4)
	_pave(tiles, Vector3.BACK, FortLayout.DOME_D + 1.0, 74.0)
	var mi := MeshInstance3D.new()
	mi.name = "Paths"
	mi.mesh = MeshKit.commit(dirt)
	mi.material_override = _terrain
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for k: int in tiles.size():
		_scatter("Cobble%d" % k, PARTS, StringName("Cobble%d" % k), tiles[k], _terrain, false)
	_build_moat()
	_build_cliffs()


func _track(dirt: SurfaceTool, a: Vector3, b: Vector3) -> void:
	_paths.append(PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z)]))
	_road(dirt, a, b)


## Losas del camino, en tramos de `COBBLE` m; el último se encoge lo justo para acabar en `to`.
func _pave(tiles: Array[Array], d: Vector3, from: float, to: float) -> void:
	var n: int = maxi(1, roundi((to - from) / COBBLE))
	var step: float = (to - from) / float(n)
	for i: int in n:
		var at: Vector3 = d * (from + step * (float(i) + 0.5))
		at.y = _ground(at.x, at.z)
		var yaw: float = atan2(d.x, d.z) + PI * float(_rng.randi_range(0, 1))
		var b: Basis = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1, 1, step / COBBLE))
		tiles[_rng.randi_range(0, tiles.size() - 1)].append(Transform3D(b, at))


## El patio y el foso recto, con la línea de donde nace el escudo.
func _build_moat() -> void:
	var plaza: MeshInstance3D = ModelKit.add(self, PARTS, &"Plaza", _terrain)
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var edge: MeshInstance3D = ModelKit.add(
		self, BULWARK, &"Moat", _terrain, Vector3(0.0, 0.0, FortLayout.WALL_Z)
	)
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = _water_mesh()
	var wm := ShaderMaterial.new()
	wm.shader = WATER
	water.material_override = wm
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# Los pretiles del foso, con el canto en rampa: se pasan andando.
	for z: float in [FortLayout.MOAT_IN, FortLayout.MOAT_OUT]:
		_curb(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), FortLayout.WALL_HALF + 2.0)
	var pads: Array[Transform3D] = []
	for k: int in 30:
		var p := Vector3(
			_rng.randf_range(-FortLayout.WALL_HALF, FortLayout.WALL_HALF),
			WATER_Y + 0.02,
			_rng.randf_range(FortLayout.MOAT_IN + 0.9, FortLayout.MOAT_OUT - 0.9)
		)
		pads.append(_planted(p, Vector3.ONE * _rng.randf_range(0.9, 1.5)))
	_scatter("Lilies", PARTS, &"Lily", pads, _toon, false)


## El agua, de roca a roca. UV.x cruza el foso y UV.y lo recorre, en metros.
func _water_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var w: float = FortLayout.WALL_HALF + 3.0
	for x: float in [-w, w]:
		for z: float in [FortLayout.MOAT_IN + 0.2, FortLayout.MOAT_OUT - 0.2]:
			st.set_uv(Vector2(0.0 if z < FortLayout.MOAT_IN + 1.0 else 1.0, x))
			st.add_vertex(Vector3(x, WATER_Y, z))
	for i: int in [0, 2, 1, 1, 2, 3]:
		st.add_index(i)
	return st.commit()


## Las paredes: una fila a cada lado, detrás de la torre y al fondo, y otra más alta por detrás
## para que no se vea nada más allá.
func _build_cliffs() -> void:
	var gems := ShaderMaterial.new()
	gems.shader = SHARD_SHADER
	var span: float = FortLayout.CLIFF_END - FortLayout.CLIFF_BACK
	var rows: int = ceili(span / CLIFF_STEP) + 1
	for i: int in rows:
		var z: float = FortLayout.CLIFF_BACK + CLIFF_STEP * float(i)
		for side: float in [-1.0, 1.0]:
			_cliff(Vector3(side * (FortLayout.CLIFF_X + CLIFF_SET), 0.0, z), -side * PI * 0.5, gems)
	var across: int = ceili(FortLayout.CLIFF_X * 2.0 / CLIFF_STEP)
	for i: int in across:
		var x: float = (float(i) - float(across - 1) * 0.5) * CLIFF_STEP
		_cliff(Vector3(x, 0.0, FortLayout.CLIFF_BACK - CLIFF_SET), 0.0, gems)
		_cliff(Vector3(x, 0.0, FortLayout.CLIFF_END + CLIFF_SET), PI, gems)
	var body := StaticBody3D.new()
	body.name = "Cliffs"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var mid: float = (FortLayout.CLIFF_BACK + FortLayout.CLIFF_END) * 0.5
	var x_wall: float = FortLayout.CLIFF_X + 6.0
	for side: float in [-1.0, 1.0]:
		_wall_box(body, Vector3(side * x_wall, 0.0, mid), Vector3(12.0, SKY_LID, span + 24.0))
	for z: float in [FortLayout.CLIFF_BACK - 6.0, FortLayout.CLIFF_END + 6.0]:
		_wall_box(body, Vector3(0.0, 0.0, z), Vector3(FortLayout.CLIFF_X * 2.0, SKY_LID, 12.0))


## Un paño de roca con la cara hacia `yaw`, y otro detrás, más alto.
func _cliff(at: Vector3, yaw: float, gems: ShaderMaterial) -> void:
	for back: int in 2:
		var kind: int = _rng.randi_range(0, 2)
		var b := Basis(Vector3.UP, yaw)
		var tall: float = _rng.randf_range(0.92, 1.15) * (CLIFF_TALL if back == 1 else 1.0)
		var wide: float = 1.35 if back == 1 else 1.0
		var p: Vector3 = at - b.z * CLIFF_DEEP * float(back)
		p.y = -0.4
		var flip: float = -1.0 if _rng.randf() < 0.5 else 1.0
		var frame := Transform3D(b * Basis.from_scale(Vector3(wide, tall, 1.0)), p)
		frame.basis = frame.basis.rotated(Vector3.UP, 0.05 * flip)
		var rock: MeshInstance3D = ModelKit.add(
			self, BULWARK, StringName("Cliff%d" % kind), _terrain
		)
		rock.transform = frame
		if back == 1:
			rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var glow: MeshInstance3D = ModelKit.add(
			self, BULWARK, StringName("CliffGems%d" % kind), gems
		)
		glow.transform = frame
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.set_instance_shader_parameter(
			&"vein_glow", Color("#e58bff") if _rng.randf() < 0.4 else Color("#6fe0ff")
		)


static func _wall_box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at + Vector3.UP * (size.y * 0.5 - 2.0)
	body.add_child(c)


func _block(frame: Transform3D, at: Vector3, size: Vector3) -> void:
	var b := BoxShape3D.new()
	b.size = size
	_add_shape(b, frame * Transform3D(Basis.IDENTITY, at))


func _curb(frame: Transform3D, half: float) -> void:
	var c := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for s: float in [-half, half]:
		for z: float in [-1.0, 1.0]:
			pts.append(Vector3(s, -0.05, z * 1.0))
			pts.append(Vector3(s, 0.46, z * 0.32))
	c.points = pts
	_add_shape(c, frame)


func _round(at: Vector3, radius: float, height: float) -> void:
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	_add_shape(c, Transform3D(Basis.IDENTITY, at + Vector3.UP * height * 0.5))


func _add_shape(shape: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = at
	_props.add_child(c)


## El firme de tierra bajo las losas, con los bordes comidos por la hierba.
func _road(dirt: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var dir: Vector3 = (b - a).normalized()
	var side := Vector3(-dir.z, 0.0, dir.x)
	var n: int = ceili(a.distance_to(b) / 1.6)
	var step: float = a.distance_to(b) / float(n)
	var col: Color = MeshKit.tag(C_DIRT.darkened(0.12), MeshKit.PAT_DIRT)
	var prev: PackedVector3Array = []
	for i: int in n + 1:
		var c: Vector3 = a + dir * (float(i) * step)
		# Cuatro tiras: el suelo ondula y una sola lo cortaría.
		var row: PackedVector3Array = []
		for k: int in 5:
			var w: float = lerpf(-ROAD_HALF, ROAD_HALF, float(k) / 4.0)
			if k == 0 or k == 4:
				w *= _rng.randf_range(0.94, 1.18)
			var p: Vector3 = c + side * w
			p.y = _ground(p.x, p.z) + 0.03
			row.append(p)
		if i > 0:
			for k: int in 4:
				MeshKit.add_quad(
					dirt, prev[k], row[k], row[k + 1], prev[k + 1], col, c + Vector3.DOWN * 3.0
				)
		prev = row


## Un sitio cualquiera de las orillas del campo.
func _bank() -> Vector3:
	var x: float = _rng.randf_range(OPEN_X, FortLayout.CLIFF_X - 1.5)
	return Vector3(
		x if _rng.randf() < 0.5 else -x, 0.0, _rng.randf_range(44.0, FortLayout.CLIFF_END - 6.0)
	)


func _build_rocks_and_props() -> void:
	var rocks: Array[Array] = [[], [], []]
	for g: int in 34:
		var center: Vector3 = _bank()
		for k: int in _rng.randi_range(1, 4):
			var off := Vector3(_rng.randf_range(-2.5, 2.5), 0.0, _rng.randf_range(-2.5, 2.5))
			var p: Vector3 = center + off
			if not _free(p.x, p.z, 1.4):
				continue
			var size: float = _rng.randf_range(0.4, 1.4) * (1.5 if k == 0 else 1.0)
			p.y = _ground(p.x, p.z) + size * 0.12
			rocks[_rng.randi_range(0, ROCKS - 1)].append(
				_planted(p, Vector3(size, size * _rng.randf_range(0.8, 1.1), size))
			)
	for k: int in ROCKS:
		_scatter("Rocks%d" % k, NATURE, StringName("Rock%d" % k), rocks[k], _terrain)
	var mushrooms: Array[Transform3D] = []
	var stumps: Array[Transform3D] = []
	for g: int in 40:
		var p: Vector3 = _bank()
		if not _free(p.x, p.z, 1.0):
			continue
		p.y = _ground(p.x, p.z)
		if g % 4 == 0:
			stumps.append(_planted(p, Vector3.ONE * _rng.randf_range(0.9, 1.25)))
		else:
			mushrooms.append(_planted(p, Vector3.ONE * _rng.randf_range(0.7, 1.35)))
	_scatter("Mushrooms", NATURE, &"Mushrooms", mushrooms, _toon)
	_scatter("Stumps", NATURE, &"Stump", stumps, _terrain)
	_build_lamps()
	_build_yard()
	_build_meadow()
	_build_ruins()
	_build_portals()
	_build_islands()


## El patio: la fuente, los arriates y matas al pie de la muralla y a la orilla del foso.
func _build_yard() -> void:
	ModelKit.add(self, PARTS, &"Fountain", _terrain, FOUNTAIN)
	_round(FOUNTAIN, 2.1, 0.75)
	_round(FOUNTAIN, 0.6, 3.0)
	var jet: GPUParticles3D = HdFx.sparks(
		46, 2.6, 0.07, PackedColorArray([Color(0.85, 1.1, 1.3), Color("#6fc4f0")])
	)
	jet.one_shot = false
	jet.explosiveness = 0.0
	jet.position = FOUNTAIN + Vector3.UP * 2.75
	jet.layers = 1
	var pm: ParticleProcessMaterial = jet.process_material as ParticleProcessMaterial
	pm.direction = Vector3.UP
	pm.spread = 24.0
	pm.gravity = Vector3.DOWN * 7.0
	jet.emitting = true
	add_child(jet)
	var planters: Array[Transform3D] = []
	for v: Vector2 in PLANTERS:
		var at: Vector3 = _dir(v.x) * v.y
		planters.append(_planted(at, Vector3.ONE))
		_round(at, 1.5, 0.6)
	_scatter("Planters", PARTS, &"Planter", planters, _terrain)
	var bushes: Array[Array] = [[], [], []]
	var foot: float = FortLayout.WALL_Z + FortLayout.WALL_BACK - 0.9
	for k: int in 26:
		var x: float = lerpf(15.5, FortLayout.WALL_HALF - 1.5, floorf(float(k) * 0.5) / 12.0)
		x = (x + _rng.randf_range(-0.6, 0.6)) * (1.0 if k % 2 == 0 else -1.0)
		var size: float = _rng.randf_range(0.8, 1.35)
		bushes[_rng.randi_range(0, 2)].append(_planted(Vector3(x, 0.0, foot), Vector3.ONE * size))
	# Y los de los rincones del patio, contra la roca.
	for k: int in 30:
		var x: float = _rng.randf_range(24.0, 37.0) * (1.0 if k % 2 == 0 else -1.0)
		var p := Vector3(x, 0.0, _rng.randf_range(-10.0, 20.0))
		var size: float = _rng.randf_range(0.7, 1.4)
		bushes[_rng.randi_range(0, 2)].append(_planted(p, Vector3.ONE * size))
	for k: int in bushes.size():
		_scatter("Bushes%d" % k, PARTS, StringName("Bush%d" % k), bushes[k], _terrain)


## Campos con su valla y árboles en flor, sueltos y en corros.
func _build_meadow() -> void:
	var rows: Array[Array] = [[], []]
	var fences: Array[Transform3D] = []
	for f: Vector4 in FIELDS:
		var c := Vector3(f.x, 0.0, f.y)
		var frame := Transform3D(Basis.IDENTITY, c)
		for i: int in int(f.z):
			for j: int in 2:
				var at: Vector3 = (
					frame * Vector3((float(j) - 0.5) * 4.0, 0.0, (float(i) - f.z * 0.5) * 1.35)
				)
				at.y = _ground(at.x, at.z)
				rows[int(f.w)].append(Transform3D(frame.basis, at))
		var deep: float = f.z * 0.675 + 1.1
		for j: int in 3:
			for z: float in [-deep, deep]:
				var at: Vector3 = frame * Vector3((float(j) - 1.0) * 3.0, 0.0, z - 0.6)
				if _rng.randf() < 0.82:
					fences.append(Transform3D(frame.basis, at))
	_scatter("Lavender", PARTS, &"Lavender", rows[0], _toon, false)
	_scatter("Wheat", PARTS, &"Wheat", rows[1], _toon, false)
	_scatter("Fences", PARTS, &"Fence", fences, _terrain)
	var trees: Array[Array] = [[], []]
	for k: int in BLOSSOMS:
		# En las orillas y, unos pocos, en los rincones del patio.
		var p: Vector3 = _bank()
		if k % 4 == 0:
			p = Vector3((28.0 + float(k)) * 0.8, 0.0, _rng.randf_range(-8.0, 14.0))
			p.x *= 1.0 if k % 8 == 0 else -1.0
		if _clear_of_fields(p, 7.5) and p.distance_to(FortLayout.BELL) > 11.0:
			p.y = _ground(p.x, p.z)
			var size: float = _rng.randf_range(1.0, 1.7)
			trees[k % 2].append(_planted(p, Vector3.ONE * size))
			_round(p, 0.4 * size, 3.0)
	_scatter("BlossomA", PARTS, &"BlossomA", trees[0], _terrain)
	_scatter("BlossomB", PARTS, &"BlossomB", trees[1], _terrain)


func _clear_of_fields(p: Vector3, gap: float) -> bool:
	for f: Vector4 in FIELDS:
		if p.distance_to(Vector3(f.x, 0.0, f.y)) < gap:
			return false
	for v: Vector2 in RUINS:
		if p.distance_to(Vector3(v.x, 0.0, v.y)) < 7.0:
			return false
	return true


## Lo que queda de un reino más viejo: arcos, columnas y menhires con runas encendidas.
func _build_ruins() -> void:
	var arches: Array[Transform3D] = []
	var columns: Array[Transform3D] = []
	for v: Vector2 in RUINS:
		var c := Vector3(v.x, 0.0, v.y)
		var b := Basis(Vector3.UP, PI * 0.5 + _rng.randf_range(-0.4, 0.4))
		arches.append(Transform3D(b * Basis.from_scale(Vector3.ONE * 1.2), c))
		for x: float in [-2.8, 2.8]:
			_round(c + b * Vector3(x, 0, 0), 0.8, 5.0)
		for x: float in [-6.4, 6.0]:
			var at: Vector3 = c + b * Vector3(x, 0.0, _rng.randf_range(-2.5, 2.5))
			columns.append(_planted(at, Vector3.ONE * 1.15))
			_round(at, 0.7, 4.0)
	_scatter("Arches", PARTS, &"Arch", arches, _terrain)
	_scatter("Columns", PARTS, &"Column", columns, _terrain)
	var stones: Array[Array] = [[], [], []]
	for k: int in 7:
		for side: float in [-1.0, 1.0]:
			var p := Vector3(side * _rng.randf_range(32.0, 35.0), 0.0, 45.0 + 12.5 * float(k))
			if _clear_of_fields(p, 7.0) and p.distance_to(FortLayout.BELL) > 7.0:
				stones[(k + int(side > 0.0)) % 3].append(_menhir(p))
	for k: int in stones.size():
		_scatter("Menhirs%d" % k, PARTS, StringName("Menhir%d" % k), stones[k], _terrain)
		_scatter("Runes%d" % k, PARTS, StringName("MenhirGlow%d" % k), stones[k], _glow, false)


## Uno en pie, con las runas mirando al campo.
func _menhir(at: Vector3) -> Transform3D:
	var size: float = _rng.randf_range(1.1, 1.6)
	_round(at, 0.8 * size, 4.0)
	var yaw: float = atan2(-at.x, -at.z) + _rng.randf_range(-0.35, 0.35)
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * size), at)


## De dónde sale la horda: tres portales al fondo, con sus estacas y estandartes.
func _build_portals() -> void:
	var stakes: Array[Transform3D] = []
	var banners: Array[Transform3D] = []
	var yaw := Basis(Vector3.UP, PI)
	for r: int in FortLayout.SECTORS:
		var x: float = FortLayout.SECTOR_X[r]
		var size: float = 2.05 if r == 1 else 1.7
		var at := Vector3(x, 0.0, FortLayout.SPAWN_Z + (9.0 if r == 1 else 6.0))
		at.y = _ground(at.x, at.z) - 0.4
		var frame := Transform3D(
			yaw.rotated(Vector3.UP, -0.012 * x) * Basis.from_scale(Vector3.ONE * size), at
		)
		ModelKit.add(self, PARTS, &"Portal", _terrain).transform = frame
		ModelKit.add(self, PARTS, &"PortalGlow", _glow).transform = frame
		var seal: MeshInstance3D = HdFx.quad(CIRCLE, 10.0 * size, 1)
		seal.layers = 1
		var m: ShaderMaterial = seal.material_override as ShaderMaterial
		m.set_shader_parameter("color", Color("#c04bff"))
		m.set_shader_parameter("color_hot", Color("#ffc4ff"))
		m.set_shader_parameter("rune_seed", 31.0 + float(r))
		m.set_shader_parameter("ink_alpha", 0.75)
		_seals.append(m)
		add_child(seal)
		seal.transform = Transform3D(frame.basis.orthonormalized(), at + Vector3.UP * 4.65 * size)
	for k: int in 14:
		var p := Vector3(-34.0 + 5.2 * float(k), 0.0, 108.0 + 3.0 * float(k % 2))
		if absf(p.x) < 4.0 or absf(absf(p.x) - 21.0) < 4.0:
			continue
		p.y = _ground(p.x, p.z)
		var list: Array[Transform3D] = banners if k % 3 == 0 else stakes
		list.append(Transform3D(yaw * Basis.from_scale(Vector3.ONE * 1.5), p))
	_scatter("Stakes", PARTS, &"Stakes", stakes, _terrain)
	_scatter("HordeBanners", PARTS, &"HordeBanner", banners, _terrain)


func _build_islands() -> void:
	for v: Vector4 in ISLANDS:
		var isle := Node3D.new()
		isle.name = "Island%d" % _isles.size()
		isle.position = Vector3(v.x, v.z, v.y)
		isle.rotation.y = _rng.randf() * TAU
		isle.scale = Vector3.ONE * _rng.randf_range(0.9, 1.25)
		isle.set_meta(&"y", v.z)
		add_child(isle)
		ModelKit.add(isle, PARTS, StringName("Island%d" % int(v.w)), _terrain)
		var skin := ShaderMaterial.new()
		skin.shader = SHARD_SHADER
		var gems: MeshInstance3D = ModelKit.add(
			isle, PARTS, StringName("IslandCrystals%d" % int(v.w)), skin
		)
		var warm: bool = _isles.size() % 3 == 2
		gems.set_instance_shader_parameter(
			&"vein_glow", Color("#e58bff") if warm else Color("#6fe0ff")
		)
		_isles.append(isle)


func _process(delta: float) -> void:
	_t += delta
	for i: int in _isles.size():
		var y: float = _isles[i].get_meta(&"y")
		_isles[i].position.y = y + sin(_t * 0.35 + float(i) * 1.7) * 0.9
		_isles[i].rotate_y(delta * 0.012)
	for m: ShaderMaterial in _seals:
		m.set_shader_parameter("spin", _t * 0.35)


## Faroles: en el patio, a lo largo de la muralla y a los lados de la calzada del campo.
func _build_lamps() -> void:
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_mat.vertex_color_use_as_albedo = true
	_lamp_mat.vertex_color_is_srgb = true
	_lamp_mat.albedo_color = Color(1.5, 1.3, 0.9)
	var posts: Array[Transform3D] = []
	for s: float in [-1.0, 1.0]:
		for k: int in 5:
			var p := Vector3((ROAD_HALF + 0.9) * s, 0.0, 43.0 + 11.0 * float(k))
			p.y = _ground(p.x, p.z)
			posts.append(_planted(p, Vector3.ONE * 1.25))
			if (k + int(s)) % 2 == 0 and k < 4:
				_add_lamp_light(p + Vector3.UP * 2.1)
		for x: float in [4.4, 17.0, 29.0]:
			var p := Vector3(x * s, 0.0, 18.8)
			posts.append(_planted(p, Vector3.ONE * 1.25))
			if x > 5.0 or s > 0.0:
				_add_lamp_light(p + Vector3.UP * 2.1)
	_scatter("LampPosts", NATURE, &"LampPost", posts, _toon, false)
	_scatter("LanternGlow", NATURE, &"LampGlow", posts, _lamp_mat, false)


func _add_lamp_light(at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color("#ffc46b")
	l.omni_range = 10.0
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.visible = false
	l.position = at
	add_child(l)
	_lamp_lights.append(l)


func _build_crystal_outcrops() -> void:
	pass


func _build_grass() -> void:
	for c: int in GRASSES:
		var xforms: Array[Transform3D] = []
		for i: int in grass_count:
			_plant_at(xforms, 0.7, 1.4)
		_plant_out("Grass%d" % c, StringName("Grass%d" % c), xforms)


func _build_flowers() -> void:
	for c: int in FLOWERS:
		var xforms: Array[Transform3D] = []
		@warning_ignore("integer_division")
		for i: int in flower_count / FLOWERS:
			_plant_at(xforms, 0.8, 1.3)
		_plant_out("Flowers%d" % c, StringName("Flower%d" % c), xforms)


## Más mata cerca de la muralla, que es de donde se mira.
func _plant_at(out: Array[Transform3D], low: float, high: float) -> void:
	var x: float = _rng.randf_range(-FortLayout.CLIFF_X, FortLayout.CLIFF_X)
	var z: float = lerpf(FortLayout.CLIFF_BACK, FortLayout.CLIFF_END, pow(_rng.randf(), 1.3))
	if _free(x, z, 0.0):
		var s: float = _rng.randf_range(low, high)
		out.append(_planted(Vector3(x, _ground(x, z) - 0.02, z), Vector3.ONE * s))


func _plant_out(node_name: String, part: StringName, xforms: Array[Transform3D]) -> void:
	ChunkedMultiMesh.build(
		self,
		node_name,
		ModelKit.mesh(PLANTS, part),
		xforms,
		[],
		_plant,
		PLANT_CELL_M,
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		PLANT_FADE_M
	)


func _build_motes() -> void:
	pass
