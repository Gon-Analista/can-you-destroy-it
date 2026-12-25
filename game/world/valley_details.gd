class_name ValleyDetails
extends Node3D
## Detalle cercano del claro, barato de dibujar (cada cosa es un modelo de Blender repetido con
## `ChunkedMultiMesh`; ver `tools/blender/land.py` y `crystals.py`): caminos de tierra con losas
## entre el cristal, el Pilón y el Santuario;
## hierba y flores; rocas; cristales que brotan del suelo alrededor del Cristal Madre; setas,
## tocones y faroles en los caminos; y motas mágicas flotando alrededor del cristal.

const TOON_SHADER: Shader = preload("res://fx/toon.gdshader")
const NATURE: PackedScene = preload("res://world/models/nature.glb")
const PLANTS: PackedScene = preload("res://world/models/plants.glb")
const CRYSTALS: PackedScene = preload("res://crystal/models/crystals.glb")
const TERRAIN_SHADER: Shader = preload("res://world/terrain.gdshader")
const SHARD_SHADER: Shader = preload("res://crystal/shard.gdshader")
## A partir de ~40% de esta distancia (m) la hierba y las flores se encogen; a ella ya no están.
const PLANT_FADE_M: float = 40.0
## Lado de los trozos de hierba y flores (ver ChunkedMultiMesh).
const PLANT_CELL_M: float = 24.0
const C_DIRT := Color("#b98d5a")
## Modelos distintos de cada cosa en los .glb.
const ROCKS: int = 3
const PATH_STONES: int = 3
const OUTCROPS: int = 4
const GRASSES: int = 3
const FLOWERS: int = 5
## Lado de los trozos de lo que hay poco (rocas, setas, faroles).
const PROP_CELL_M: float = 48.0

@export var seed_value: int = 17
@export var grass_count: int = 5200
@export var flower_count: int = 900

var _toon: ShaderMaterial
## Toon con textura pixel art (caminos, rocas, tocones; ver terrain.gdshader).
var _terrain: ShaderMaterial
## Toon de las plantas: igual, pero se encogen de lejos (ver `PLANT_FADE_M`).
var _plant: ShaderMaterial
var _rng := RandomNumberGenerator.new()
## Tramos de camino (pares de puntos) para no plantar hierba encima.
var _paths: Array[PackedVector2Array] = []
var _lamp_mat: StandardMaterial3D
var _lamp_lights: Array[OmniLight3D] = []


func _ready() -> void:
	add_to_group(&"night_listeners")
	_rng.seed = seed_value
	_toon = ShaderMaterial.new()
	_toon.shader = TOON_SHADER
	_toon.set_shader_parameter("rim", 0.2)
	_toon.set_shader_parameter("gloss_map", 1.0)
	_plant = _toon.duplicate() as ShaderMaterial
	_plant.set_shader_parameter("shrink_far", PLANT_FADE_M)
	# La hierba y las flores se aplastan al paso de las ondas de choque (`WorldReactions`).
	_plant.set_shader_parameter("bend", 2.6)
	# Sus normales miran al cielo: el borde iluminado y el brillo las blanqueaban enteras.
	_plant.set_shader_parameter("rim", 0.0)
	_plant.set_shader_parameter("gloss_map", 0.0)
	_plant.set_shader_parameter("sheen", 0.0)
	_terrain = ShaderMaterial.new()
	_terrain.shader = TERRAIN_SHADER
	_terrain.set_shader_parameter("rim", 0.2)
	_build_paths()
	_build_rocks_and_props()
	_build_crystal_outcrops()
	_build_grass()
	_build_flowers()
	_build_motes()


## De noche los faroles brillan más y alumbran el camino.
func set_night(k: float) -> void:
	_lamp_mat.albedo_color = Color(1.5, 1.3, 0.9) * (1.0 + k * 1.2)
	for l: OmniLight3D in _lamp_lights:
		l.light_energy = k * 1.6
		l.visible = k > 0.05


## Puntos del claro.
func _hub() -> Vector3:
	# Donde se juntan los caminos: delante del cristal, a la vista desde el inicio.
	return Vector3(0.0, 0.0, WorldLayout.CRYSTAL_FOOTPRINT + 5.0)


func _ground(x: float, z: float) -> float:
	return Valley.surface_height(x, z)


func _near_path(x: float, z: float, margin: float) -> bool:
	var p := Vector2(x, z)
	for seg: PackedVector2Array in _paths:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var ab: Vector2 = b - a
		var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if p.distance_to(a + ab * t) < margin:
			return true
	return false


## True si (x, z) está libre para plantar algo (no en el cristal, caminos ni edificios).
func _free(x: float, z: float, margin: float) -> bool:
	if Vector2(x, z).length() < WorldLayout.CRYSTAL_FOOTPRINT + 1.0:
		return false
	if Vector2(x - WorldLayout.PYLON.x, z - WorldLayout.PYLON.z).length() < 3.0 + margin:
		return false
	# El Tragón y el sitio delante de su boca.
	var glutton: Vector3 = WorldLayout.pylon_point(WorldLayout.GLUTTON_LOCAL)
	if Vector2(x - glutton.x, z - glutton.z).length() < 2.8 + margin:
		return false
	var yard: Vector3 = WorldLayout.pylon_point(WorldLayout.GLUTTON_YARD_LOCAL)
	if Vector2(x - yard.x, z - yard.z).length() < 3.8 + margin:
		return false
	if WorldLayout.hose_distance(x, z) < 0.6 + margin:
		return false
	var front: Vector3 = WorldLayout.pylon_point(WorldLayout.PYLON_FRONT_LOCAL)
	if Vector2(x - front.x, z - front.z).length() < 2.0 + margin:
		return false
	if Vector2(x - WorldLayout.SANCTUM.x, z - WorldLayout.SANCTUM.z).length() < 4.6 + margin:
		return false
	if Vector2(x - WorldLayout.HUT.x, z - WorldLayout.HUT.z).length() < 4.6 + margin:
		return false
	# La Jaula de Familiares y el Espejo del Archimago, junto al Santuario.
	var p := Vector2(x, z)
	var nest := Vector2(WorldLayout.FAMILIAR_NEST.x, WorldLayout.FAMILIAR_NEST.z)
	var mirror := Vector2(WorldLayout.ARCHMAGE_MIRROR.x, WorldLayout.ARCHMAGE_MIRROR.z)
	var runes := Vector2(WorldLayout.RUNE_TABLE.x, WorldLayout.RUNE_TABLE.z)
	var vitrine := Vector2(WorldLayout.STAFF_VITRINE.x, WorldLayout.STAFF_VITRINE.z)
	return (
		p.distance_to(nest) >= 2.2 + margin
		and p.distance_to(mirror) >= 1.6 + margin
		and p.distance_to(runes) >= 2.0 + margin
		and p.distance_to(vitrine) >= 1.8 + margin
		and not _near_path(x, z, 1.6 + margin)
	)


## True si algo alto en (x, z) taparía al Tragón a quien sale de la casucha o viene por el camino.
func _blocks_glutton_view(x: float, z: float) -> bool:
	var glutton: Vector3 = WorldLayout.pylon_point(WorldLayout.GLUTTON_LOCAL)
	var fan := PackedVector2Array(
		[
			Vector2(glutton.x, glutton.z + 3.0),
			Vector2(glutton.x, glutton.z - 5.0),
			Vector2(WorldLayout.HUT.x, _hub().z),
			Vector2(WorldLayout.HUT.x, WorldLayout.HUT.z - 3.0),
		]
	)
	return Geometry2D.is_point_in_polygon(Vector2(x, z), fan)


func _build_paths() -> void:
	var hub: Vector3 = _hub()
	var ends: Array[Vector3] = [
		# Desde la puerta de la casucha.
		WorldLayout.HUT + Vector3(0, 0, -3.2),
		# El camino del Pilón llega delante de la boca del Tragón.
		WorldLayout.pylon_point(WorldLayout.PYLON_FRONT_LOCAL),
		WorldLayout.SANCTUM + (hub - WorldLayout.SANCTUM).normalized() * 4.2,
	]
	var dirt: SurfaceTool = MeshKit.begin()
	var stones: Array[Array] = [[], [], []]
	for e: Vector3 in ends:
		_paths.append(PackedVector2Array([Vector2(hub.x, hub.z), Vector2(e.x, e.z)]))
		_add_path(dirt, stones, hub, e)
	# Explanada de tierra donde se cruzan.
	_add_patch(dirt, hub, 3.2)
	_add_patch(dirt, WorldLayout.pylon_point(WorldLayout.GLUTTON_YARD_LOCAL), 4.4)
	_add_patch(dirt, WorldLayout.PYLON, 3.0)
	var d := MeshInstance3D.new()
	d.name = "Paths"
	d.mesh = MeshKit.commit(dirt)
	d.material_override = _terrain
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(d)
	for k: int in PATH_STONES:
		_scatter("Stones%d" % k, NATURE, StringName("PathStone%d" % k), stones[k], _terrain)


## Camino de tierra con bordes irregulares y losas planas de piedra salteadas.
func _add_path(dirt: SurfaceTool, stones: Array[Array], a: Vector3, b: Vector3) -> void:
	var flat: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	var length: float = flat.length()
	var dir: Vector3 = flat / length
	var side := Vector3(-dir.z, 0.0, dir.x)
	var step: float = 1.2
	var n: int = int(length / step)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i: int in n + 1:
		var c: Vector3 = a + dir * (float(i) * step)
		var w: float = 1.1 + _rng.randf_range(-0.25, 0.3)
		var l: Vector3 = c + side * w
		var r: Vector3 = c - side * w
		l.y = _ground(l.x, l.z) + 0.04
		r.y = _ground(r.x, r.z) + 0.04
		if i > 0:
			# Un solo color: las vetas y los guijarros los dibuja el shader.
			var col: Color = MeshKit.tag(C_DIRT, MeshKit.PAT_DIRT)
			MeshKit.add_quad(dirt, prev_l, l, r, prev_r, col, c + Vector3.DOWN * 3.0)
		prev_l = l
		prev_r = r
		if i % 2 == 0 and _rng.randf() < 0.75:
			var off: Vector3 = side * _rng.randf_range(-0.5, 0.5)
			var p: Vector3 = c + off
			p.y = _ground(p.x, p.z) + 0.02
			var size: float = _rng.randf_range(0.24, 0.4)
			var list: Array = stones[_rng.randi_range(0, PATH_STONES - 1)]
			list.append(_planted(p, Vector3(size, 1.0, size)))


func _add_patch(dirt: SurfaceTool, center: Vector3, radius: float) -> void:
	var sides: int = 32
	var phase: float = _rng.randf() * TAU
	var ring: PackedVector3Array = []
	for i: int in sides:
		var a: float = TAU * float(i) / float(sides)
		# Borde ondulado, sin picos.
		var wob: float = 1.0 + 0.09 * sin(a * 3.0 + phase) + 0.05 * sin(a * 7.0 - phase)
		var p: Vector3 = center + Vector3(cos(a), 0.0, sin(a)) * radius * wob
		p.y = _ground(p.x, p.z) + 0.035
		ring.append(p)
	var c: Vector3 = center
	c.y = _ground(c.x, c.z) + 0.035
	for i: int in sides:
		MeshKit.add_tri(
			dirt,
			c,
			ring[i],
			ring[(i + 1) % sides],
			MeshKit.tag(C_DIRT, MeshKit.PAT_DIRT),
			c + Vector3.DOWN * 3.0
		)


## Una pieza de `scene` repetida en `xforms`.
func _scatter(
	node_name: String,
	scene: PackedScene,
	part: StringName,
	xforms: Array,
	material: Material,
	shadow: bool = true
) -> void:
	ChunkedMultiMesh.build(
		self,
		node_name,
		ModelKit.mesh(scene, part),
		xforms,
		[],
		material,
		PROP_CELL_M,
		(
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if shadow
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
	)


## De pie en `p`, girado al azar y con esa escala.
func _planted(p: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(size), p)


func _build_rocks_and_props() -> void:
	# Rocas: grupos en el borde del claro y alguna suelta.
	var rocks: Array[Array] = [[], [], []]
	for g: int in 16:
		var ang: float = _rng.randf() * TAU
		var r: float = WorldLayout.CRYSTAL_FOOTPRINT + _rng.randf_range(4.0, 26.0)
		var center := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		for k: int in _rng.randi_range(1, 4):
			var p: Vector3 = (
				center + Vector3(_rng.randf_range(-2.5, 2.5), 0, _rng.randf_range(-2.5, 2.5))
			)
			if not _free(p.x, p.z, 1.0):
				continue
			var size: float = _rng.randf_range(0.4, 1.4) * (1.5 if k == 0 else 1.0)
			p.y = _ground(p.x, p.z) + size * 0.12
			var list: Array = rocks[_rng.randi_range(0, ROCKS - 1)]
			var rock := _planted(p, Vector3(size, size * _rng.randf_range(0.8, 1.1), size))
			if not _blocks_glutton_view(p.x, p.z):
				list.append(rock)
	for k: int in ROCKS:
		_scatter("Rocks%d" % k, NATURE, StringName("Rock%d" % k), rocks[k], _terrain)
	# Setas rojas en corros cerca del bosque.
	var mushrooms: Array[Transform3D] = []
	for g: int in 12:
		var ang: float = _rng.randf() * TAU
		var r: float = WorldLayout.CRYSTAL_FOOTPRINT + _rng.randf_range(8.0, 30.0)
		for k: int in _rng.randi_range(1, 3):
			var p := (
				Vector3(cos(ang) * r, 0, sin(ang) * r)
				+ Vector3(_rng.randf_range(-1.0, 1.0), 0, _rng.randf_range(-1.0, 1.0))
			)
			if not _free(p.x, p.z, 0.3):
				continue
			p.y = _ground(p.x, p.z)
			mushrooms.append(_planted(p, Vector3.ONE * _rng.randf_range(0.7, 1.35)))
	_scatter("Mushrooms", NATURE, &"Mushrooms", mushrooms, _toon)
	# Tocones y troncos caídos en el linde del bosque.
	var stumps: Array[Transform3D] = []
	var logs: Array[Transform3D] = []
	for g: int in 7:
		var ang: float = _rng.randf() * TAU
		var r: float = WorldLayout.CRYSTAL_FOOTPRINT + _rng.randf_range(14.0, 30.0)
		var p := Vector3(cos(ang) * r, 0, sin(ang) * r)
		if not _free(p.x, p.z, 1.5):
			continue
		p.y = _ground(p.x, p.z) - 0.05
		if g % 2 == 0:
			stumps.append(_planted(p, Vector3.ONE * _rng.randf_range(0.9, 1.25)))
		else:
			logs.append(_planted(p, Vector3.ONE * _rng.randf_range(0.9, 1.2)))
	_scatter("Stumps", NATURE, &"Stump", stumps, _terrain)
	_scatter("Logs", NATURE, &"Log", logs, _terrain)
	_build_lamps()


func _build_lamps() -> void:
	# Faroles a lo largo de los caminos (de piedra, con la luz pintada: sin coste de luces).
	var lamp_mat := StandardMaterial3D.new()
	_lamp_mat = lamp_mat
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.vertex_color_use_as_albedo = true
	lamp_mat.vertex_color_is_srgb = true
	lamp_mat.albedo_color = Color(1.5, 1.3, 0.9)
	var posts: Array[Transform3D] = []
	for seg: PackedVector2Array in _paths:
		var a := Vector3(seg[0].x, 0, seg[0].y)
		var b := Vector3(seg[1].x, 0, seg[1].y)
		var dir: Vector3 = (b - a).normalized()
		var side := Vector3(-dir.z, 0, dir.x)
		var length: float = a.distance_to(b)
		var k: int = 0
		var d: float = 4.0
		while d < length - 2.0:
			var p: Vector3 = a + dir * d + side * (1.9 if k % 2 == 0 else -1.9)
			p.y = _ground(p.x, p.z)
			if p.distance_to(WorldLayout.HUT) < 5.5:
				d += 6.5
				k += 1
				continue
			posts.append(_planted(p, Vector3.ONE))
			# Luz cálida que sólo se enciende de noche (ver set_night).
			var l := OmniLight3D.new()
			l.light_color = Color("#ffc46b")
			l.omni_range = 7.0
			l.light_energy = 0.0
			l.shadow_enabled = false
			l.visible = false
			l.position = p + Vector3.UP * 1.75
			add_child(l)
			_lamp_lights.append(l)
			d += 6.5
			k += 1
	# Sin sombra: con el sol bajo dejaban rayas larguísimas por el valle.
	_scatter("LampPosts", NATURE, &"LampPost", posts, _toon, false)
	_scatter("LanternGlow", NATURE, &"LampGlow", posts, lamp_mat, false)


## Cristales que brotan del suelo alrededor del Cristal Madre (como raíces que asoman).
func _build_crystal_outcrops() -> void:
	var groups: Array[Array] = [[], [], [], []]
	for g: int in 22:
		var ang: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(
			WorldLayout.CRYSTAL_FOOTPRINT + 2.0, WorldLayout.CRYSTAL_FOOTPRINT + 14.0
		)
		var p := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		if not _free(p.x, p.z, 1.0):
			continue
		p.y = _ground(p.x, p.z)
		# El racimo se vence hacia fuera (+X del modelo), como si el Cristal Madre lo empujara.
		var turn := Basis(Vector3.UP, -ang + _rng.randf_range(-0.4, 0.4))
		var size: float = _rng.randf_range(0.6, 1.4)
		var list: Array = groups[g % OUTCROPS]
		list.append(Transform3D(turn * Basis.from_scale(Vector3.ONE * size), p))
	var m := ShaderMaterial.new()
	m.shader = SHARD_SHADER
	for k: int in OUTCROPS:
		_scatter("CrystalOutcrops%d" % k, CRYSTALS, StringName("Outcrop%d" % k), groups[k], m)


func _build_grass() -> void:
	for c: int in GRASSES:
		var mesh: ArrayMesh = ModelKit.mesh(PLANTS, StringName("Grass%d" % c))
		var xforms: Array[Transform3D] = []
		@warning_ignore("integer_division")
		var target: int = grass_count / GRASSES
		var attempts: int = 0
		while xforms.size() < target and attempts < target * 6:
			attempts += 1
			# Más densa cerca del claro y en manchas.
			var r: float = lerpf(WorldLayout.CRYSTAL_FOOTPRINT, 156.0, pow(_rng.randf(), 1.6))
			var ang: float = _rng.randf() * TAU
			var x: float = cos(ang) * r
			var z: float = sin(ang) * r
			if not _free(x, z, 0.0):
				continue
			var s: float = _rng.randf_range(0.7, 1.4)
			var rot := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s))
			xforms.append(Transform3D(rot, Vector3(x, _ground(x, z) - 0.02, z)))
		# Por trozos y cortados a la distancia en que el shader ya las ha encogido a cero.
		ChunkedMultiMesh.build(
			self,
			"Grass%d" % c,
			mesh,
			xforms,
			[],
			_plant,
			PLANT_CELL_M,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			PLANT_FADE_M
		)


func _build_flowers() -> void:
	for c: int in FLOWERS:
		var mesh: ArrayMesh = ModelKit.mesh(PLANTS, StringName("Flower%d" % c))
		var xforms: Array[Transform3D] = []
		@warning_ignore("integer_division")
		var target: int = flower_count / FLOWERS
		var attempts: int = 0
		while xforms.size() < target and attempts < target * 8:
			attempts += 1
			# En corros: un centro y varias flores alrededor.
			var r: float = _rng.randf_range(WorldLayout.CRYSTAL_FOOTPRINT + 3.0, 126.0)
			var ang: float = _rng.randf() * TAU
			var cx: float = cos(ang) * r
			var cz: float = sin(ang) * r
			for k: int in _rng.randi_range(4, 9):
				var x: float = cx + _rng.randf_range(-1.6, 1.6)
				var z: float = cz + _rng.randf_range(-1.6, 1.6)
				if not _free(x, z, 0.0):
					continue
				var s: float = _rng.randf_range(0.8, 1.3)
				var rot := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s))
				xforms.append(Transform3D(rot, Vector3(x, _ground(x, z), z)))
		# Por trozos y cortados a la distancia en que el shader ya las ha encogido a cero.
		ChunkedMultiMesh.build(
			self,
			"Flowers%d" % c,
			mesh,
			xforms,
			[],
			_plant,
			PLANT_CELL_M,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			PLANT_FADE_M
		)


## Motas de maná que flotan y suben despacio alrededor del cristal (y alguna luciérnaga).
func _build_motes() -> void:
	var p := GPUParticles3D.new()
	p.name = "ManaMotes"
	p.amount = 90
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.fixed_fps = 12
	p.interpolate = false
	p.visibility_aabb = AABB(Vector3(-50, -2, -50), Vector3(100, 70, 100))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 6.0
	pm.emission_ring_radius = WorldLayout.CRYSTAL_FOOTPRINT + 10.0
	pm.emission_ring_inner_radius = WorldLayout.CRYSTAL_FOOTPRINT - 2.0
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0, 0.05, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 6.0
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.4, 0.75])
	colors.colors = PackedColorArray([Color("#c9f6ff"), Color("#c79bff"), Color("#ff7ad9")])
	var ctex := GradientTexture1D.new()
	ctex.gradient = colors
	pm.color_initial_ramp = ctex
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.15, 1.0))
	fade.add_point(Vector2(0.85, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	var ftex := CurveTexture.new()
	ftex.curve = fade
	pm.scale_curve = ftex
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = PixelTextures.star()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = m
	p.draw_pass_1 = q
	p.position.y = 1.0
	add_child(p)
