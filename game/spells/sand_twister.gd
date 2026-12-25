class_name SandTwister
extends Node3D
## Tormenta de Arena (Viento + Tierra). Remolinos de arena y piedras brotan del suelo delante del
## mago, corren hasta el pie del cristal y lo muelen a la altura a la que mires. Al acabar chocan
## en uno solo y revientan en una lluvia de piedras. Con el nivel, más remolinos y más altos
## (`grow_count`, `grow_size`).

const MAX_FUNNELS: int = 5
const RINGS: int = 16
const SEGMENTS: int = 22
const STONES: int = 12
const TICK: float = 0.09
## Lo que tardan en llegar al cristal (s), lo que dura el choque y lo que tardan en deshacerse.
const TRAVEL_SEC: float = 0.5
const MERGE_SEC: float = 0.28
const FADE_SEC: float = 0.5
## Parte del daño que se guarda para el choque.
const CRASH_SHARE: float = 0.25
## Metros por delante del mago a los que brotan; radio arriba por metro de alto; separación del
## corro en radios; lo que siguen a la mira (1/s).
const AHEAD: float = 7.0
const WIDE: float = 0.25
const RING_GAP: float = 1.35
const FOLLOW: float = 6.0
## Si miras muy arriba, crecen hasta ahí: como mucho, estas veces su alto.
const MAX_STRETCH: float = 1.8
## Alto máximo por metro que haya hasta el cristal; lo que el corro se acerca al mago, igual.
const ROOM: float = 0.7
const NEAR_ROOM: float = 0.12
const FUNNEL_SHADER: Shader = preload("res://fx/hd/hd_sand_funnel.gdshader")


class Funnel:
	var root: Node3D
	var mats: Array[ShaderMaterial] = []
	var stones: MultiMeshInstance3D
	var dust: GPUParticles3D


static var _shape: ArrayMesh

var _delivery: SpellDelivery
var _aim: Callable
var _funnels: Array[Funnel] = []
var _debris: GPUParticles3D
var _voice: AudioStreamPlayer
var _hit: SpellHit
var _count: int = 0
var _clock: float = 0.0
var _tick: float = 0.0
var _owed: float = 0.0
var _height: float = 10.0
var _start: Vector3
var _center: Vector3
## Distancia (m) del mago al cristal en este conjuro: sólo puede menguar.
var _reach: float = INF
var _crashed: bool = false
var _rng := RandomNumberGenerator.new()


func setup(delivery: SpellDelivery, aim: Callable) -> void:
	_delivery = delivery
	_aim = aim
	top_level = true
	_rng.randomize()
	for i: int in MAX_FUNNELS:
		_funnels.append(_build(i))
	_debris = SpellModel.bits(&"bits_rock", 60, 1.6, Color(0.95, 0.75, 0.48), Color(0.5, 0.34, 0.2))
	_debris.top_level = true
	add_child(_debris)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	_voice.volume_db = -4.0
	add_child(_voice)
	set_process(false)


func _build(i: int) -> Funnel:
	var f := Funnel.new()
	f.root = Node3D.new()
	f.root.top_level = true
	f.root.visible = false
	add_child(f.root)
	# Dos pieles: una por dentro, más densa, y otra ancha y rota por fuera.
	for k: int in 2:
		var mi: MeshInstance3D = SpellModel.instance(_funnel_mesh(), FUNNEL_SHADER, 4 + k)
		mi.scale = Vector3(0.62, 0.94, 0.62) if k == 0 else Vector3.ONE
		mi.extra_cull_margin = 2.0
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter(&"seed", float(i) * 2.3 + float(k) * 5.1)
		m.set_shader_parameter(&"density", 1.25 if k == 0 else 0.85)
		f.mats.append(m)
		f.root.add_child(mi)
	f.stones = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = SpellModel.mesh(&"stone")
	mm.instance_count = STONES
	f.stones.multimesh = mm
	var proto: MeshInstance3D = SpellModel.boulder(0.25, &"stone")
	f.stones.material_override = proto.material_override
	proto.free()
	f.stones.layers = MagicLayer.MAGIC_LAYER
	f.stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.stones.top_level = true
	f.stones.custom_aabb = AABB(Vector3(-400, -200, -400), Vector3(800, 600, 800))
	f.stones.visible = false
	add_child(f.stones)
	f.dust = HdFx.smoke(26, 4.0, Color(0.82, 0.64, 0.42))
	f.dust.one_shot = false
	f.dust.explosiveness = 0.0
	f.dust.lifetime = 0.9
	f.dust.top_level = true
	add_child(f.dust)
	return f


## Embudo de alto 1 y radio 1 arriba: estrecho en el suelo, se abre hacia arriba.
static func _funnel_mesh() -> ArrayMesh:
	if _shape:
		return _shape
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for r: int in RINGS + 1:
		var h: float = float(r) / float(RINGS)
		var wide: float = 0.2 + 0.8 * pow(h, 1.25) + 0.12 * exp(-h * 22.0)
		for s: int in SEGMENTS + 1:
			var a: float = TAU * float(s) / float(SEGMENTS)
			verts.append(Vector3(cos(a) * wide, h, sin(a) * wide))
			normals.append(Vector3(cos(a), -0.3, sin(a)).normalized())
			uvs.append(Vector2(float(s) / float(SEGMENTS), h))
	for r: int in RINGS:
		for s: int in SEGMENTS:
			var i: int = r * (SEGMENTS + 1) + s
			var up: int = i + SEGMENTS + 1
			idx.append_array([i, up, i + 1, i + 1, up, up + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	_shape = ArrayMesh.new()
	_shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _shape


## Remolinos girando ahora mismo (tests).
func spinning() -> int:
	return _count if is_processing() else 0


func start(hit: SpellHit, charge: float) -> void:
	hit.fx_scale = SpellDelivery.grown_fx(hit.fx_scale, hit.level, charge)
	_hit = hit
	_clock = 0.0
	_tick = 0.0
	_owed = 0.0
	_crashed = false
	_reach = INF
	_count = clampi(hit.recipe.count_at(hit.level), 1, MAX_FUNNELS)
	# Brotan pequeños junto al mago y crecen al alejarse (ver `_follow`).
	_height = minf(hit.recipe.size_at(hit.level) * sqrt(hit.size), AHEAD * 1.4)
	var cam: Transform3D = _delivery.camera.global_transform
	var flat := Vector3(-cam.basis.z.x, 0.0, -cam.basis.z.z).normalized()
	_start = _grounded(cam.origin + flat * AHEAD)
	_center = _start
	for i: int in MAX_FUNNELS:
		var f: Funnel = _funnels[i]
		f.root.visible = i < _count
		f.stones.visible = i < _count
		f.dust.emitting = i < _count
	_voice.stream = hit.recipe.charge_loop_sfx
	_voice.play()
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	var aim: Dictionary = _aim.call()
	var grind_end: float = TRAVEL_SEC + _hit.recipe.beam_sec
	var end: float = grind_end + MERGE_SEC
	if not _crashed:
		_follow(aim, delta)
	var merge: float = smoothstep(grind_end, end, _clock)
	var gone: float = clampf((_clock - end) / FADE_SEC, 0.0, 1.0)
	for i: int in _count:
		_place(_funnels[i], i, merge, gone)
	if _clock > TRAVEL_SEC and _clock <= grind_end:
		_tick -= delta
		while _tick <= 0.0:
			_tick += TICK
			_grind(aim)
		_delivery.shake(delta * 0.5)
	if _clock >= end and not _crashed:
		_crashed = true
		_crash(aim)
	if gone >= 1.0:
		_stop()


## El corro va del mago al pie de lo que se mira y después lo sigue.
func _follow(aim: Dictionary, delta: float) -> void:
	var at: Vector3 = aim["position"]
	var eye: Vector3 = _delivery.camera.global_position
	var back := Vector3(eye.x - at.x, 0.0, eye.z - at.z)
	# Mientras muelen no avanzan: si no, se meterían en el hoyo que abren y no se verían.
	_reach = minf(_reach, _face_distance(eye, -back.normalized(), back.length()))
	# Pegados a la cara, sin echarse encima del mago.
	var gap: float = minf(_height * WIDE * 1.1, _reach * 0.4)
	var foot: Vector3 = _grounded(eye - back.normalized() * (_reach - gap))
	if _clock < TRAVEL_SEC:
		var k: float = _clock / TRAVEL_SEC
		_center = _grounded(_start.lerp(foot, k * k * (3.0 - 2.0 * k)))
	else:
		_center = _grounded(_center.lerp(foot, 1.0 - exp(-FOLLOW * delta)))
	# Con el cristal encima no caben enteros: se achican para no taparle la vista al mago.
	var base: float = _hit.recipe.size_at(_hit.level) * sqrt(_hit.size)
	base = minf(base, maxf(_reach * ROOM, 6.0))
	var want: float = clampf(
		((aim["position"] as Vector3).y - _center.y) * 1.35,
		base,
		maxf(base, minf(base * MAX_STRETCH, _reach * ROOM * 1.4))
	)
	_height = lerpf(_height, want, 1.0 - exp(-FOLLOW * delta))


## Hasta dónde llega el cristal a ras de suelo hacia `dir`. Se mira también a los lados: el pie sale
## más que lo que se apunta, y delante puede haber ya un hoyo de otro hechizo.
func _face_distance(eye: Vector3, dir: Vector3, most: float) -> float:
	var space: PhysicsDirectSpaceState3D = _delivery.camera.get_world_3d().direct_space_state
	var low: Vector3 = _grounded(eye) + Vector3.UP * 2.0
	var side := Vector3(-dir.z, 0.0, dir.x)
	var best: float = most
	for k: int in range(-2, 3):
		var from: Vector3 = low + side * float(k) * _height * WIDE
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * most, 1 << 1)
		var r: Dictionary = space.intersect_ray(q)
		if not r.is_empty():
			best = minf(best, (r["position"] as Vector3 - from).dot(dir))
	return best


func _place(f: Funnel, i: int, merge: float, gone: float) -> void:
	var rise: float = smoothstep(0.0, TRAVEL_SEC * 0.8, _clock)
	var main: bool = i == 0
	var tall: float = _height * (1.0 if main else 0.62 + 0.07 * float(i)) * lerpf(0.25, 1.0, rise)
	tall *= 1.0 + 0.25 * merge if main else 1.0 - 0.5 * merge
	var wide: float = tall * WIDE * (1.0 + gone * 1.8)
	var at: Vector3 = _center
	if not main:
		var a: float = TAU * float(i) / float(maxi(_count - 1, 1)) + _clock * 1.8
		var orbit: float = _height * WIDE * RING_GAP * rise * (1.0 - merge)
		var side: Vector3 = _delivery.camera.global_basis.x
		# Un corro aplastado: se abre a los lados, que es como se ve desde el mago.
		var deep := Vector3(-side.z, 0.0, side.x).normalized()
		var near: float = minf(orbit * 0.5, _reach * NEAR_ROOM)
		at = _grounded(_center + side * cos(a) * orbit * 1.5 + deep * sin(a) * near)
	f.root.global_transform = Transform3D(
		Basis.from_scale(Vector3(wide, tall * (1.0 - 0.45 * gone), wide)), at - Vector3.UP * 0.3
	)
	for m: ShaderMaterial in f.mats:
		m.set_shader_parameter(&"clock", _clock + float(i) * 1.7)
		m.set_shader_parameter(&"fade", (1.0 - gone) * rise)
	f.dust.global_position = at + Vector3.UP * 0.5
	f.dust.emitting = gone <= 0.0
	HdFx.set_smoke_size(f.dust, maxf(1.2, wide * 0.55))
	f.stones.visible = gone <= 0.0
	for k: int in STONES:
		var u: float = fmod(float(k) * 0.618 + _clock * 0.22, 1.0)
		var turn: float = float(k) * 2.4 + _clock * lerpf(9.0, 5.0, u)
		var r: float = wide * (0.35 + 0.95 * pow(u, 1.25))
		var size: float = tall * lerpf(0.012, 0.03, fmod(float(k) * 0.37, 1.0)) * rise
		var b := Basis(Vector3(0.6, 0.7, 0.4).normalized(), turn * 1.7).scaled(Vector3.ONE * size)
		var p: Vector3 = at + Vector3(cos(turn) * r, tall * u * 0.85, sin(turn) * r)
		f.stones.multimesh.set_instance_transform(k, Transform3D(b, p))


## Un mordisco en la zona que cubren los remolinos, alrededor de donde miras.
func _grind(aim: Dictionary) -> void:
	_owed += float(_hit.damage) * (1.0 - CRASH_SHARE) * TICK / maxf(_hit.recipe.beam_sec, 0.1)
	var dmg: int = floori(_owed)
	if dmg < 1 or CritterHerd.beam(_hit, aim):
		return
	var c: MotherCrystal = PlasmaBeam.crystal_of(aim["collider"])
	if c == null:
		return
	_owed -= float(dmg)
	var sub: SpellHit = _hit.part(dmg)
	sub.position = aim["position"]
	sub.normal = aim["normal"]
	var cam: Camera3D = _delivery.camera
	var reach: float = _height * WIDE * (0.7 + 0.2 * float(_count))
	var off: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * reach * sqrt(_rng.randf())
	var eye: Vector3 = cam.global_position
	var at: Vector3 = sub.position + cam.global_basis.x * off.x + cam.global_basis.y * off.y * 0.7
	var q := PhysicsRayQueryParameters3D.create(eye, eye + (at - eye) * 1.4, 1 | (1 << 1))
	var r: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty() and PlasmaBeam.crystal_of(r["collider"]):
		sub.position = r["position"]
		sub.normal = r["normal"]
	sub.direction = -sub.normal
	sub.fx_scale = 0.6
	c.receive_hit(sub)


## Los remolinos chocan: el golpe grande y una lluvia de piedras.
func _crash(aim: Dictionary) -> void:
	_voice.stop()
	var pm: ParticleProcessMaterial = _debris.process_material
	pm.emission_sphere_radius = _height * WIDE
	pm.initial_velocity_min = 6.0 + _height * 0.3
	pm.initial_velocity_max = 14.0 + _height * 0.7
	pm.scale_min = _height * 0.015
	pm.scale_max = _height * 0.06
	_debris.amount_ratio = lerpf(0.35, 1.0, SpellRecipe.growth(_hit.level))
	_debris.global_position = _center + Vector3.UP * _height * 0.45
	_debris.restart()
	_delivery.shake(0.3 + 0.4 * SpellRecipe.growth(_hit.level))
	if CritterHerd.beam(_hit, aim):
		return
	var c: MotherCrystal = PlasmaBeam.crystal_of(aim["collider"])
	if c == null:
		return
	var sub: SpellHit = _hit.part(maxi(1, roundi(float(_hit.damage) * CRASH_SHARE + _owed)))
	sub.minor = _hit.minor
	sub.resonant = _hit.resonant
	sub.position = aim["position"]
	sub.normal = aim["normal"]
	sub.direction = -sub.normal
	c.receive_hit(sub)


func _stop() -> void:
	set_process(false)
	_voice.stop()
	for f: Funnel in _funnels:
		f.root.visible = false
		f.stones.visible = false
		f.dust.emitting = false


static func _grounded(at: Vector3) -> Vector3:
	return Vector3(at.x, Valley.ground_height(at.x, at.z), at.z)


## Pantalla de carga: un remolino pequeño en `at`, sin golpe, para compilar sus materiales.
func warm_up(at: Vector3) -> void:
	var f: Funnel = _funnels[0]
	f.root.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.5), at)
	f.stones.multimesh.set_instance_transform(
		0, Transform3D(Basis.from_scale(Vector3.ONE * 0.1), at)
	)
	f.root.visible = true
	f.stones.visible = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if not is_processing():
				_stop()
	)
