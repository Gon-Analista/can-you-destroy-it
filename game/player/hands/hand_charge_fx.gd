class_name HandChargeFx
extends MeshInstance3D
## Lo que le va saliendo a una mano 3D mientras carga un hechizo, por capas que se suman:
## chispas que suben de las yemas, hilos de energía hacia el orbe, un aro de runas en la muñeca,
## llamas en los dedos, un segundo aro que gira al revés y rayos de dedo a dedo.
## Cada etapa completada suelta un anillo y una lluvia de chispas.
## Va en el espacio de la cámara del visor (que está en el origen) y se rehace cada fotograma.

enum Shape { SPARK, FLAME, THREAD, RUNES }

const SHADER: Shader = preload("res://player/hands/hand_charge_fx.gdshader")
const TIPS: Array[StringName] = [&"thumb_3", &"index_3", &"middle_3", &"ring_3", &"pinky_3"]
## De la articulación del último hueso a la yema (m).
const TIP_LENGTH: float = 0.024
## Carga (0..1) a la que empieza y a la que está entera cada capa.
const SPARKS_AT := Vector2(0.0, 0.7)
const THREADS_AT := Vector2(0.12, 0.35)
const RING_AT := Vector2(0.28, 0.45)
const FLAMES_AT := Vector2(0.45, 0.9)
const RING2_AT := Vector2(0.6, 0.75)
const ARCS_AT := Vector2(0.78, 0.95)
const MAX_SPARKS: int = 48
const SPARKS_PER_SEC: float = 34.0
const RING_STEPS: int = 36
## Chispas por yema que viajan al orbe (`_draw_threads`) y vueltas por segundo.
const THREAD_MOTES: int = 4
const MOTE_SPEED: float = 1.4

## Formas dibujadas en el último fotograma.
var shapes: int = 0

var _skeleton: Skeleton3D
var _tip_bones: PackedInt32Array = PackedInt32Array()
var _hand_bone: int = -1
var _mesh := ImmediateMesh.new()
var _level: float = 0.0
var _color := Color.WHITE
var _t: float = 0.0
var _spawn: float = 0.0
## Anillo que se abre al completar una etapa (1 recién salido, 0 apagado).
var _wave: float = 0.0
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
## Vida que le queda a cada chispa (s) y la que tenía al salir.
var _life := PackedFloat32Array()
var _span := PackedFloat32Array()


func _init(rig: Skeleton3D) -> void:
	name = "ChargeFx"
	_skeleton = rig
	for bone: StringName in TIPS:
		_tip_bones.append(rig.find_bone(bone))
	_hand_bone = rig.find_bone("hand")
	mesh = _mesh
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material_override = mat
	custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Etapa completada: anillo y chispas (`strength` 0..1).
func burst(strength: float) -> void:
	_wave = 1.0
	for i: int in roundi(lerpf(6.0, 18.0, strength)):
		_add_spark(_tip(i % TIPS.size()), lerpf(0.12, 0.26, strength))


## `level`: carga del hechizo (0..1). `orb`: dónde se forma (espacio de la cámara) y cuánto se le
## da ya la energía (`feed`, 0 con las manos separadas).
func update(level: float, color: Color, orb: Vector3, feed: float, delta: float) -> void:
	_t += delta
	# Sube con la carga y, al soltar, se apaga en un cuarto de segundo.
	_level = level if level > _level else move_toward(_level, level, delta * 4.0)
	# Las luces de los hechizos son pálidas; aquí el color tiene que leerse sobre la piel.
	var vivid: float = clampf(color.s * 1.9, 0.0, 0.88)
	_color = Color.from_hsv(color.h, vivid, 1.0)
	_wave = maxf(0.0, _wave - delta * 2.6)
	_step_sparks(delta)
	_mesh.clear_surfaces()
	shapes = 0
	visible = _level > 0.01 or not _pos.is_empty() or _wave > 0.0
	if not visible:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var tips := PackedVector3Array()
	for i: int in TIPS.size():
		tips.append(_tip(i))
	_draw_rings()
	_draw_flames(tips)
	if feed > 0.0:
		_draw_threads(tips, orb, feed)
	_draw_arcs(tips)
	for i: int in _pos.size():
		var k: float = _life[i] / _span[i]
		_billboard(_pos[i], 0.013 * minf(k * 2.0, 1.0) * (0.7 + 0.6 * _seed(i)), minf(k * 3.0, 1.0))
	# Godot no admite una superficie vacía.
	_triangle_pad()
	_mesh.surface_end()


func _amount(range_at: Vector2) -> float:
	return smoothstep(range_at.x, range_at.y, _level)


func _seed(i: int) -> float:
	return fposmod(float(i) * 0.618, 1.0)


func _tip(i: int) -> Vector3:
	var pose: Transform3D = _skeleton.get_bone_global_pose(_tip_bones[i])
	return _skeleton.global_transform * (pose * Vector3(0.0, TIP_LENGTH, 0.0))


func _step_sparks(delta: float) -> void:
	for i: int in range(_pos.size() - 1, -1, -1):
		_life[i] -= delta
		if _life[i] <= 0.0:
			_pos.remove_at(i)
			_vel.remove_at(i)
			_life.remove_at(i)
			_span.remove_at(i)
			continue
		_vel[i] = _vel[i] * exp(-2.5 * delta) + Vector3(0.0, 0.16 * delta, 0.0)
		_pos[i] += _vel[i] * delta
	if _level <= 0.01:
		return
	_spawn += delta * SPARKS_PER_SEC * lerpf(0.25, 1.0, _amount(SPARKS_AT))
	while _spawn >= 1.0:
		_spawn -= 1.0
		_add_spark(_tip(randi() % TIPS.size()), 0.045)


func _add_spark(at: Vector3, speed: float) -> void:
	if _pos.size() >= MAX_SPARKS:
		return
	var angle: float = randf() * TAU
	_pos.append(at)
	_vel.append(Vector3(cos(angle), sin(angle) + 0.5, 0.3) * speed * randf_range(0.5, 1.0))
	var span: float = randf_range(0.35, 0.8)
	_life.append(span)
	_span.append(span)


## Aros de runas alrededor de la muñeca y de la palma, y el anillo de cada etapa.
func _draw_rings() -> void:
	var wrist: Vector3 = (
		_skeleton.global_transform * _skeleton.get_bone_global_pose(_hand_bone).origin
	)
	var axis: Vector3 = _finger_axis()
	var one: Vector3 = axis.cross(Vector3.BACK).normalized()
	var k: float = _amount(RING_AT)
	if k > 0.0:
		_ring(wrist + axis * 0.012, axis, one, 0.058 * (0.6 + 0.4 * k), 0.017, _t * 1.3, k, 1.0)
	k = _amount(RING2_AT)
	if k > 0.0:
		var tilt: Vector3 = axis.rotated(one, 0.28 * sin(_t * 2.1))
		var side: Vector3 = tilt.cross(Vector3.BACK).normalized()
		_ring(wrist + axis * 0.066, tilt, side, 0.074 * (0.6 + 0.4 * k), 0.013, -_t * 1.9, k, 2.0)
	if _wave > 0.0:
		var out: float = 1.0 - _wave * _wave
		_ring(wrist + axis * 0.04, axis, one, lerpf(0.05, 0.13, out), 0.015 * _wave, _t, _wave, 3.0)


## De la muñeca a la yema del corazón, sin contar lo doblado que esté el dedo.
func _finger_axis() -> Vector3:
	var root: Transform3D = _skeleton.global_transform
	var base: int = _skeleton.find_bone("middle_1")
	var from: Vector3 = root * _skeleton.get_bone_global_pose(_hand_bone).origin
	return (root * _skeleton.get_bone_global_pose(base).origin - from).normalized()


func _ring(
	center: Vector3,
	axis: Vector3,
	one: Vector3,
	radius: float,
	height: float,
	spin: float,
	alpha: float,
	seed_id: float
) -> void:
	var two: Vector3 = axis.cross(one)
	var rise: Vector3 = axis * height * 0.5
	var before := Vector3.ZERO
	for i: int in RING_STEPS + 1:
		var a: float = TAU * float(i) / float(RING_STEPS) + spin
		var at: Vector3 = center + (one * cos(a) + two * sin(a)) * radius
		if i > 0:
			var u := Vector2(float(i - 1), float(i)) / float(RING_STEPS)
			_quad(
				[before - rise, at - rise, at + rise, before + rise],
				[Vector2(u.x, 0.0), Vector2(u.y, 0.0), Vector2(u.y, 1.0), Vector2(u.x, 1.0)],
				Shape.RUNES,
				seed_id,
				alpha
			)
		before = at


func _draw_flames(tips: PackedVector3Array) -> void:
	var k: float = _amount(FLAMES_AT)
	if k <= 0.0:
		return
	for i: int in tips.size():
		var beat: float = 0.85 + 0.15 * sin(_t * 11.0 + float(i) * 1.9)
		var height: float = lerpf(0.022, 0.072, k) * beat
		var half: float = height * 0.36
		var foot: Vector3 = tips[i] + Vector3(0.0, -0.008, 0.012)
		var right := Vector3(half, 0.0, 0.0)
		var up := Vector3(0.0, height, 0.0)
		_quad(
			[foot - right, foot + right, foot + right + up, foot - right + up],
			[Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)],
			Shape.FLAME,
			_seed(i),
			minf(k * 2.0, 1.0)
		)


## Energía de cada yema al orbe: chispas que viajan por una curva y se paran antes de su centro
## para no taparlo. (Eran cintas finas, «hilos»; con la carga baja se veían como rayas sueltas:
## el equipo, 2026-12-22, «las chispas como unas líneas se ven muy mal».)
func _draw_threads(tips: PackedVector3Array, orb: Vector3, feed: float) -> void:
	var k: float = _amount(THREADS_AT) * feed
	if k <= 0.0:
		return
	for i: int in tips.size():
		var from: Vector3 = tips[i]
		var to: Vector3 = from.lerp(orb, 0.72)
		var bend := Vector3(0.0, 0.03 * sin(_t * 2.6 + float(i) * 1.3) + 0.012, 0.0)
		for m: int in THREAD_MOTES:
			var u: float = fposmod(_t * MOTE_SPEED + float(m) / THREAD_MOTES + _seed(i), 1.0)
			var at: Vector3 = from.lerp(to, u) + bend * 4.0 * u * (1.0 - u)
			# Nacen pequeñas en la yema, crecen al acercarse y se funden al llegar.
			var fade: float = minf(u * 5.0, 1.0) * minf((1.0 - u) * 5.0, 1.0)
			_billboard(at, lerpf(0.006, 0.011, u), k * fade)


## Rayos quebrados entre yemas vecinas: saltan de sitio veinte veces por segundo.
func _draw_arcs(tips: PackedVector3Array) -> void:
	var k: float = _amount(ARCS_AT)
	if k <= 0.0:
		return
	var tick: int = floori(_t * 20.0)
	for i: int in tips.size() - 1:
		if hash(tick * 7 + i) % 100 > 65:
			continue
		var points := PackedVector3Array()
		for s: int in 6:
			var u: float = float(s) / 5.0
			var jag := Vector2(hash(tick * 31 + i * 7 + s) % 100, hash(tick * 17 + i * 5 + s) % 100)
			jag = (jag / 50.0 - Vector2.ONE) * 0.011 * (1.0 if s > 0 and s < 5 else 0.0)
			points.append(tips[i].lerp(tips[i + 1], u) + Vector3(jag.x, jag.y, 0.006))
		_ribbon(points, 0.0075, _seed(i + tick), k)


## Cinta de cara a la cámara que pasa por `points`.
func _ribbon(points: PackedVector3Array, width: float, seed_id: float, alpha: float) -> void:
	var last: int = points.size() - 1
	var before := Vector3.ZERO
	for i: int in points.size():
		var along: Vector3 = points[mini(i + 1, last)] - points[maxi(i - 1, 0)]
		var side: Vector3 = Vector3(-along.y, along.x, 0.0).normalized() * width * 0.5
		if i > 0:
			var u := Vector2(float(i - 1), float(i)) / float(last)
			_quad(
				[
					points[i - 1] - before,
					points[i] - side,
					points[i] + side,
					points[i - 1] + before
				],
				[Vector2(u.x, 0.0), Vector2(u.y, 0.0), Vector2(u.y, 1.0), Vector2(u.x, 1.0)],
				Shape.THREAD,
				seed_id,
				alpha
			)
		before = side


func _billboard(at: Vector3, half: float, alpha: float) -> void:
	var r := Vector3(half, 0.0, 0.0)
	var u := Vector3(0.0, half, 0.0)
	_quad(
		[at - r - u, at + r - u, at + r + u, at - r + u],
		[Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)],
		Shape.SPARK,
		0.0,
		alpha
	)


func _quad(
	at: Array[Vector3], uv: Array[Vector2], shape: Shape, seed_id: float, alpha: float
) -> void:
	shapes += 1
	_mesh.surface_set_color(Color(_color.r, _color.g, _color.b, alpha))
	_mesh.surface_set_uv2(Vector2(float(shape), seed_id))
	for i: int in [0, 1, 2, 0, 2, 3]:
		_mesh.surface_set_uv(uv[i])
		_mesh.surface_add_vertex(at[i])


func _triangle_pad() -> void:
	_mesh.surface_set_color(Color(0.0, 0.0, 0.0, 0.0))
	_mesh.surface_set_uv(Vector2.ZERO)
	_mesh.surface_set_uv2(Vector2.ZERO)
	for i: int in 3:
		_mesh.surface_add_vertex(Vector3.ZERO)
