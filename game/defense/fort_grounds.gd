class_name FortGrounds
extends ValleyDetails
## El suelo alrededor del castillo: lo mismo que en el claro del cristal (caminos de tierra con
## losas, hierba, flores, rocas y faroles), repartido para el modo de defensa: tres caminos
## anchos que llegan del bosque a las puertas y un patio de tierra dentro de las murallas.

const ROAD_HALF: float = 3.1
const YARD_R: float = 14.0


func _hub() -> Vector3:
	return Vector3.ZERO


func _free(x: float, z: float, margin: float) -> bool:
	var p := Vector3(x, 0.0, z)
	var inside: float = FortLayout.inside_by(p)
	# Ni en la muralla (con sus escaleras) ni en la torre, ni pisando el patio.
	if inside > -3.2 - margin and inside < 4.6 + margin:
		return false
	if (
		absf(x) < FortLayout.KEEP_HALF + 2.0 + margin
		and absf(z) < FortLayout.KEEP_HALF + 2.0 + margin
	):
		return false
	if inside > 0.0 and p.length() < YARD_R + margin * 0.5:
		return false
	return not _near_path(x, z, ROAD_HALF + margin)


func _blocks_glutton_view(_x: float, _z: float) -> bool:
	return false


func _build_paths() -> void:
	var dirt: SurfaceTool = MeshKit.begin()
	var stones: Array[Array] = [[], [], []]
	for r: int in FortLayout.GATES:
		var d: Vector3 = FortLayout.road_dir(r)
		var from: Vector3 = d * 12.0
		var to: Vector3 = d * 108.0
		_paths.append(PackedVector2Array([Vector2(from.x, from.z), Vector2(to.x, to.z)]))
		_road(dirt, stones, from, to)
	_add_patch(dirt, Vector3.ZERO, YARD_R)
	var mi := MeshInstance3D.new()
	mi.name = "Paths"
	mi.mesh = MeshKit.commit(dirt)
	mi.material_override = _terrain
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for k: int in PATH_STONES:
		_scatter("Stones%d" % k, NATURE, StringName("PathStone%d" % k), stones[k], _terrain)


## Camino ancho: dos rodadas de losas y los bordes comidos por la hierba.
func _road(dirt: SurfaceTool, stones: Array[Array], a: Vector3, b: Vector3) -> void:
	var dir: Vector3 = (b - a).normalized()
	var side := Vector3(-dir.z, 0.0, dir.x)
	var step: float = 1.6
	var n: int = int(a.distance_to(b) / step)
	var col: Color = MeshKit.tag(C_DIRT, MeshKit.PAT_DIRT)
	var prev: PackedVector3Array = []
	for i: int in n + 1:
		var c: Vector3 = a + dir * (float(i) * step)
		# Cuatro tiras: el suelo ondula y una sola lo cortaría.
		var row: PackedVector3Array = []
		for k: int in 5:
			var w: float = lerpf(-ROAD_HALF, ROAD_HALF, float(k) / 4.0)
			if k == 0 or k == 4:
				w *= _rng.randf_range(0.86, 1.14)
			var p: Vector3 = c + side * w
			p.y = _ground(p.x, p.z) + 0.05
			row.append(p)
		if i > 0:
			for k: int in 4:
				MeshKit.add_quad(
					dirt, prev[k], row[k], row[k + 1], prev[k + 1], col, c + Vector3.DOWN * 3.0
				)
		prev = row
		for s: float in [-1.0, 1.0]:
			if _rng.randf() < 0.45:
				var p: Vector3 = c + side * (s * 1.35 + _rng.randf_range(-0.4, 0.4))
				p.y = _ground(p.x, p.z) + 0.03
				var size: float = _rng.randf_range(0.3, 0.55)
				var list: Array = stones[_rng.randi_range(0, PATH_STONES - 1)]
				list.append(_planted(p, Vector3(size, 1.0, size)))


func _build_rocks_and_props() -> void:
	var rocks: Array[Array] = [[], [], []]
	for g: int in 30:
		var ang: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(33.0, 100.0)
		var center := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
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
		var ang: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(36.0, 104.0)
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
				var p: Vector3 = d * (33.0 + 11.0 * float(k)) + side * (ROAD_HALF + 0.9) * s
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
