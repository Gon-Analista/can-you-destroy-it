class_name FortGrounds
extends ValleyDetails
## El castillo y sus alrededores, de fuera adentro: islas flotantes en el cielo, los portales por
## donde sale la horda, una pradera con ruinas, menhires, campos de lavanda y árboles en flor, dos
## calzadas de losas, el foso con sus puentes y un patio con fuente. Las piezas son de
## `tools/blender/grounds.py`; el foso, el patio y el aro del escudo ya traen su sitio puesto y lo
## demás se reparte aquí. Los dos caminos son rectos: por ellos marcha la horda.

const PARTS: PackedScene = preload("res://defense/models/grounds.glb")
const WATER: Shader = preload("res://defense/moat.gdshader")
const CIRCLE: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const ROAD_HALF: float = 3.1
const YARD_R: float = 18.5
## Losas de la calzada: del puente hasta donde el suelo empieza a ondular (m del centro).
const PAVED_TO: float = 103.0
const COBBLE: float = 6.0
const WATER_Y: float = 0.1
## Por dónde andan los que rodean el castillo: ahí no se planta nada alto.
const CLEAR_R: float = 50.0
const FOUNTAIN := Vector3(-14.2, 0.0, 1.5)
## Arriates del patio: ángulo (grados desde el sur) y distancia.
const PLANTERS: PackedVector2Array = [
	Vector2(38, 15.6), Vector2(82, 15.8), Vector2(160, 16.4), Vector2(200, 16.4), Vector2(318, 15.6)
]
## Campos: ángulo, distancia, hileras y 0 = lavanda, 1 = trigo.
const FIELDS: PackedVector4Array = [
	Vector4(42, 66, 7, 0),
	Vector4(76, 70, 6, 1),
	Vector4(172, 68, 7, 0),
	Vector4(214, 72, 6, 1),
	Vector4(258, 66, 7, 0),
	Vector4(312, 70, 7, 1)
]
const RUINS: PackedVector2Array = [Vector2(59, 57), Vector2(196, 60), Vector2(286, 58)]
const MENHIRS: int = 11
const BLOSSOMS: int = 34
## Islas: ángulo, distancia, altura y modelo.
const ISLANDS: PackedVector4Array = [
	Vector4(28, 96, 34, 0),
	Vector4(-34, 118, 44, 0),
	Vector4(64, 78, 42, 2),
	Vector4(92, 128, 38, 1),
	Vector4(150, 92, 40, 0),
	Vector4(188, 124, 48, 1),
	Vector4(226, 86, 36, 2),
	Vector4(262, 110, 44, 0),
	Vector4(-62, 84, 47, 1)
]

var _glow: StandardMaterial3D
var _isles: Array[Node3D] = []
var _seals: Array[ShaderMaterial] = []
var _props: StaticBody3D
var _t: float = 0.0


func _hub() -> Vector3:
	return Vector3.ZERO


func _free(x: float, z: float, margin: float) -> bool:
	var p := Vector3(x, 0.0, z)
	var inside: float = FortLayout.inside_by(p)
	# Ni en la muralla (con sus escaleras) ni en la torre, ni pisando el patio.
	if inside > -3.2 - margin and inside < 4.6 + margin:
		return false
	var r: float = p.length()
	if r > FortLayout.MOAT_IN - 0.6 - margin and r < FortLayout.DOME_R + 0.8 + margin:
		return false
	if (
		absf(x) < FortLayout.KEEP_HALF + 2.0 + margin
		and absf(z) < FortLayout.KEEP_HALF + 2.0 + margin
	):
		return false
	if inside > 0.0 and r < YARD_R + margin * 0.5:
		return false
	return not _near_path(x, z, ROAD_HALF + margin)


func _blocks_glutton_view(_x: float, _z: float) -> bool:
	return false


## Dirección a `deg` grados desde el sur (0 = +Z, 90 = +X), como los paños de la muralla.
static func _dir(deg: float) -> Vector3:
	var a: float = deg_to_rad(deg)
	return Vector3(sin(a), 0.0, cos(a))


## Lejos de los dos caminos: por ahí pasan hasta los gigantes.
func _off_roads(p: Vector3, gap: float) -> bool:
	for r: int in FortLayout.GATES:
		var d: Vector3 = FortLayout.road_dir(r)
		if p.dot(d) > 0.0 and absf(p.dot(FortLayout.road_side(r))) < gap:
			return false
	return true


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
	for r: int in FortLayout.GATES:
		var d: Vector3 = FortLayout.road_dir(r)
		var from: Vector3 = d * 17.0
		var to: Vector3 = d * 110.0
		_paths.append(PackedVector2Array([Vector2(from.x, from.z), Vector2(to.x, to.z)]))
		_road(dirt, d * 17.0, d * (FortLayout.MOAT_IN - 1.4))
		_road(dirt, d * (FortLayout.DOME_R - 0.4), to)
		_pave(tiles, d, 20.6, FortLayout.MOAT_IN - 1.6)
		_pave(tiles, d, FortLayout.DOME_R + 0.7, PAVED_TO)
	var mi := MeshInstance3D.new()
	mi.name = "Paths"
	mi.mesh = MeshKit.commit(dirt)
	mi.material_override = _terrain
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for k: int in tiles.size():
		_scatter("Cobble%d" % k, PARTS, StringName("Cobble%d" % k), tiles[k], _terrain, false)
	_build_castle_ring()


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


## Patio, foso, puentes y el aro de donde nace el escudo.
func _build_castle_ring() -> void:
	for part: StringName in [&"Plaza", &"Moat", &"DomeRing"]:
		var m: MeshInstance3D = ModelKit.add(self, PARTS, part, _terrain)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = _water_mesh()
	var wm := ShaderMaterial.new()
	wm.shader = WATER
	water.material_override = wm
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	var mid: float = (FortLayout.MOAT_IN + FortLayout.MOAT_OUT) * 0.5
	for r: int in FortLayout.GATES:
		var d: Vector3 = FortLayout.road_dir(r)
		var frame := Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), d * mid)
		ModelKit.add(self, PARTS, &"Bridge", _terrain).transform = frame
		for s: float in [-1.0, 1.0]:
			var x: float = (FortLayout.BRIDGE_HALF + 0.08) * s
			_block(frame, Vector3(x, 0.4, 0.0), Vector3(0.5, 0.9, 7.6))
	# Los pretiles del foso, con el canto en rampa: se pasan andando.
	for ring: float in [FortLayout.MOAT_IN, FortLayout.MOAT_OUT]:
		for k: int in 48:
			var a: float = TAU * (float(k) + 0.5) / 48.0
			var out := Vector3(sin(a), 0.0, cos(a))
			if _off_roads(out * ring, FortLayout.BRIDGE_HALF + 2.0):
				_curb(Transform3D(Basis(Vector3.UP, a), out * ring), TAU * ring / 96.0 + 0.1)
	var pads: Array[Transform3D] = []
	for k: int in 26:
		var p: Vector3 = _dir(_rng.randf() * 360.0) * _rng.randf_range(33.6, 35.9)
		if _off_roads(p, FortLayout.BRIDGE_HALF + 1.6):
			p.y = WATER_Y + 0.02
			pads.append(_planted(p, Vector3.ONE * _rng.randf_range(0.9, 1.5)))
	_scatter("Lilies", PARTS, &"Lily", pads, _toon, false)


## Media corona de agua entre puente y puente. UV.x cruza el foso y UV.y lo recorre, en metros.
func _water_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var rows: PackedFloat32Array = [
		FortLayout.MOAT_IN + 0.2,
		(FortLayout.MOAT_IN + FortLayout.MOAT_OUT) * 0.5,
		FortLayout.MOAT_OUT - 0.2
	]
	for g: int in FortLayout.GATES:
		var a0: float = TAU * float(FortLayout.gate_side(g)) / float(FortLayout.SIDES)
		var next: int = FortLayout.gate_side((g + 1) % FortLayout.GATES)
		var a1: float = TAU * float(next) / float(FortLayout.SIDES)
		if a1 <= a0:
			a1 += TAU
		var n: int = 56
		var base: int = 0 if g == 0 else 3 * 57
		for i: int in n + 1:
			for j: int in 3:
				var r: float = rows[j]
				var cut: float = asin((FortLayout.BRIDGE_HALF - 0.1) / r)
				var a: float = lerpf(a0 + cut, a1 - cut, float(i) / float(n))
				st.set_uv(Vector2(float(j) * 0.5, a * rows[1]))
				st.add_vertex(Vector3(sin(a) * r, WATER_Y, cos(a) * r))
		for i: int in n:
			for j: int in 2:
				var v: int = base + i * 3 + j
				for idx: int in [v, v + 3, v + 1, v + 1, v + 3, v + 4]:
					st.add_index(idx)
	return st.commit()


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


func _build_rocks_and_props() -> void:
	var rocks: Array[Array] = [[], [], []]
	for g: int in 30:
		var ang: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(33.0, 100.0)
		var center := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		for k: int in _rng.randi_range(1, 4):
			var off := Vector3(_rng.randf_range(-2.5, 2.5), 0.0, _rng.randf_range(-2.5, 2.5))
			var p: Vector3 = center + off
			if not _free(p.x, p.z, 1.4) or center.length() < CLEAR_R:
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
		var ang: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(44.0, 104.0)
		var p := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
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
	for s: int in FortLayout.SIDES:
		var f: Transform3D = FortLayout.wall_frame(s)
		for x: float in [-9.6, -7.4, -5.6, -2.4, 0.4, 2.9, 5.8, 7.7, 9.8]:
			if FortLayout.GATE_SIDES.has(s) and absf(x) < 7.0:
				continue
			var at: Vector3 = f * Vector3(x + _rng.randf_range(-0.5, 0.5), 0.0, 2.3)
			var size: float = _rng.randf_range(0.8, 1.35)
			bushes[_rng.randi_range(0, 2)].append(_planted(at, Vector3.ONE * size))
	for k: int in 22:
		var p: Vector3 = _dir(float(k) * 16.36 + _rng.randf_range(-3, 3)) * 30.6
		if _off_roads(p, 7.0) and FortLayout.inside_by(p) < -2.6 and _clear_of_towers(p):
			var size: float = _rng.randf_range(0.7, 1.2)
			bushes[_rng.randi_range(0, 2)].append(_planted(p, Vector3.ONE * size))
	for k: int in bushes.size():
		_scatter("Bushes%d" % k, PARTS, StringName("Bush%d" % k), bushes[k], _terrain)


func _clear_of_towers(p: Vector3) -> bool:
	for i: int in FortLayout.SIDES:
		if p.distance_to(FortLayout.corner_frame(i).origin) < FortLayout.TOWER_R + 0.9:
			return false
	return true


## Campos con su valla y árboles en flor, sueltos y en corros.
func _build_meadow() -> void:
	var rows: Array[Array] = [[], []]
	var fences: Array[Transform3D] = []
	for f: Vector4 in FIELDS:
		var c: Vector3 = _dir(f.x) * f.y
		var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(f.x + 90.0)), c)
		for i: int in int(f.z):
			for j: int in 4:
				var at: Vector3 = (
					frame * Vector3((float(j) - 1.5) * 4.0, 0.0, (float(i) - f.z * 0.5) * 1.35)
				)
				at.y = _ground(at.x, at.z)
				rows[int(f.w)].append(Transform3D(frame.basis, at))
		var deep: float = f.z * 0.675 + 1.1
		for j: int in 6:
			for z: float in [-deep, deep]:
				var at: Vector3 = frame * Vector3((float(j) - 2.5) * 3.0, 0.0, z - 0.6)
				if _rng.randf() < 0.82:
					fences.append(Transform3D(frame.basis, at))
	_scatter("Lavender", PARTS, &"Lavender", rows[0], _toon, false)
	_scatter("Wheat", PARTS, &"Wheat", rows[1], _toon, false)
	_scatter("Fences", PARTS, &"Fence", fences, _terrain)
	var trees: Array[Array] = [[], []]
	for k: int in BLOSSOMS:
		var p: Vector3 = _dir(float(k) * 137.5) * _rng.randf_range(54.0, 92.0)
		if _off_roads(p, 11.0) and _clear_of_fields(p, 9.0):
			p.y = _ground(p.x, p.z)
			var size: float = _rng.randf_range(1.0, 1.7)
			trees[k % 2].append(_planted(p, Vector3.ONE * size))
			_round(p, 0.4 * size, 3.0)
	_scatter("BlossomA", PARTS, &"BlossomA", trees[0], _terrain)
	_scatter("BlossomB", PARTS, &"BlossomB", trees[1], _terrain)


func _clear_of_fields(p: Vector3, gap: float) -> bool:
	for f: Vector4 in FIELDS:
		if p.distance_to(_dir(f.x) * f.y) < gap:
			return false
	for v: Vector2 in RUINS:
		if p.distance_to(_dir(v.x) * v.y) < 7.0:
			return false
	return true


## Lo que queda de un reino más viejo: arcos, columnas y menhires con runas encendidas.
func _build_ruins() -> void:
	var arches: Array[Transform3D] = []
	var columns: Array[Transform3D] = []
	for v: Vector2 in RUINS:
		var c: Vector3 = _dir(v.x) * v.y
		var b := Basis(Vector3.UP, deg_to_rad(v.x + _rng.randf_range(-25, 25)))
		arches.append(Transform3D(b * Basis.from_scale(Vector3.ONE * 1.2), c))
		for x: float in [-2.8, 2.8]:
			_round(c + b * Vector3(x, 0, 0), 0.8, 5.0)
		for x: float in [-6.0, 5.6]:
			var at: Vector3 = c + b * Vector3(x, 0.0, _rng.randf_range(-2.5, 2.5))
			columns.append(_planted(at, Vector3.ONE * 1.15))
			_round(at, 0.7, 4.0)
	_scatter("Arches", PARTS, &"Arch", arches, _terrain)
	_scatter("Columns", PARTS, &"Column", columns, _terrain)
	var stones: Array[Array] = [[], [], []]
	for r: int in FortLayout.GATES:
		var d: Vector3 = FortLayout.road_dir(r)
		var side: Vector3 = FortLayout.road_side(r)
		for k: int in 2:
			for s: float in [-1.0, 1.0]:
				var at: Vector3 = d * (57.0 + 24.0 * float(k)) + side * 8.4 * s
				stones[(k + int(s > 0.0)) % 3].append(_menhir(at))
	for k: int in MENHIRS:
		var p: Vector3 = _dir(float(k) * 360.0 / float(MENHIRS) + 14.0) * _rng.randf_range(52, 60)
		if _off_roads(p, 10.0) and _clear_of_fields(p, 9.0):
			stones[k % 3].append(_menhir(p))
	for k: int in stones.size():
		_scatter("Menhirs%d" % k, PARTS, StringName("Menhir%d" % k), stones[k], _terrain)
		_scatter("Runes%d" % k, PARTS, StringName("MenhirGlow%d" % k), stones[k], _glow, false)


## Uno en pie, con las runas mirando al castillo.
func _menhir(at: Vector3) -> Transform3D:
	var size: float = _rng.randf_range(1.1, 1.6)
	_round(at, 0.8 * size, 4.0)
	var yaw: float = atan2(-at.x, -at.z) + _rng.randf_range(-0.35, 0.35)
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * size), at)


## De dónde sale la horda: un portal al final de cada camino, con sus estacas y estandartes.
func _build_portals() -> void:
	var stakes: Array[Transform3D] = []
	var banners: Array[Transform3D] = []
	for r: int in FortLayout.GATES:
		var d: Vector3 = FortLayout.road_dir(r)
		var side: Vector3 = FortLayout.road_side(r)
		var yaw := Basis(Vector3.UP, atan2(-d.x, -d.z))
		var at: Vector3 = d * (FortLayout.SPAWN_R + 5.0)
		at.y = _ground(at.x, at.z) - 0.3
		var frame := Transform3D(yaw * Basis.from_scale(Vector3.ONE * 1.35), at)
		ModelKit.add(self, PARTS, &"Portal", _terrain).transform = frame
		ModelKit.add(self, PARTS, &"PortalGlow", _glow).transform = frame
		var seal: MeshInstance3D = HdFx.quad(CIRCLE, 13.5, 1)
		seal.layers = 1
		var m: ShaderMaterial = seal.material_override as ShaderMaterial
		m.set_shader_parameter("color", Color("#c04bff"))
		m.set_shader_parameter("color_hot", Color("#ffc4ff"))
		m.set_shader_parameter("rune_seed", 31.0 + float(r))
		m.set_shader_parameter("ink_alpha", 0.75)
		_seals.append(m)
		add_child(seal)
		seal.transform = Transform3D(yaw, at + Vector3.UP * 6.3)
		for s: float in [-1.0, 1.0]:
			for k: int in 3:
				var p: Vector3 = d * (84.0 + 6.5 * float(k)) + side * s * (7.6 + 1.3 * float(k))
				p.y = _ground(p.x, p.z)
				stakes.append(Transform3D(yaw * Basis.from_scale(Vector3.ONE * 1.3), p))
			var q: Vector3 = d * 96.0 + side * s * 8.0
			q.y = _ground(q.x, q.z)
			banners.append(Transform3D(yaw * Basis.from_scale(Vector3.ONE * 1.3), q))
	_scatter("Stakes", PARTS, &"Stakes", stakes, _terrain)
	_scatter("HordeBanners", PARTS, &"HordeBanner", banners, _terrain)


func _build_islands() -> void:
	for v: Vector4 in ISLANDS:
		var isle := Node3D.new()
		isle.name = "Island%d" % _isles.size()
		isle.position = _dir(v.x) * v.y + Vector3.UP * v.z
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


## Faroles a los lados de cada camino: de noche dicen por dónde vendrá la horda.
func _build_lamps() -> void:
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_mat.vertex_color_use_as_albedo = true
	_lamp_mat.vertex_color_is_srgb = true
	_lamp_mat.albedo_color = Color(1.5, 1.3, 0.9)
	var posts: Array[Transform3D] = []
	for r: int in FortLayout.GATES:
		var d: Vector3 = FortLayout.road_dir(r)
		var side: Vector3 = FortLayout.road_side(r)
		for k: int in 5:
			for s: float in [-1.0, 1.0]:
				var p: Vector3 = d * (43.0 + 11.0 * float(k)) + side * (ROAD_HALF + 0.9) * s
				p.y = _ground(p.x, p.z)
				posts.append(_planted(p, Vector3.ONE * 1.25))
				if (k + int(s)) % 2 == 0 and k < 4:
					_add_lamp_light(p + Vector3.UP * 2.1)
		# Y los dos de dentro, junto a la puerta.
		for s: float in [-1.0, 1.0]:
			var p: Vector3 = d * 18.5 + side * 4.4 * s
			posts.append(_planted(p, Vector3.ONE * 1.25))
			if s > 0.0:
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
			var r: float = lerpf(15.0, 120.0, pow(_rng.randf(), 0.8))
			_plant_at(xforms, r, 0.0, 0.7, 1.4)
		_plant_out("Grass%d" % c, StringName("Grass%d" % c), xforms)


func _build_flowers() -> void:
	for c: int in FLOWERS:
		var xforms: Array[Transform3D] = []
		@warning_ignore("integer_division")
		for i: int in flower_count / FLOWERS:
			_plant_at(xforms, _rng.randf_range(16.0, 90.0), 0.0, 0.8, 1.3)
		_plant_out("Flowers%d" % c, StringName("Flower%d" % c), xforms)


func _plant_at(out: Array[Transform3D], r: float, margin: float, low: float, high: float) -> void:
	var a: float = _rng.randf() * TAU
	var x: float = cos(a) * r
	var z: float = sin(a) * r
	if _free(x, z, margin):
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
