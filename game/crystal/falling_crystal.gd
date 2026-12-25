class_name FallingCrystal
extends Node3D
## Las piezas que un tajo separa del Cristal Madre (`CrystalCleaver`). Se calculan en otro hilo en
## cuanto sale el tajo; al soltarlas (`drop`) el hueco se quita del cristal y la pieza, idéntica a
## lo que había, se queda un instante en su sitio, resbala despacio por el corte, se vence y cae
## rodando por la ladera hasta romperse contra el suelo.

## Una pieza de `radius` m se ha roto en `at` (global); `worth`: la esencia que tenía.
signal shattered(at: Vector3, radius: float, layer: int, worth: float)
## Una pieza se ha soltado del cristal.
signal parted(at: Vector3, normal: Vector3, essence: float, layer: int)

enum State { FREE, CUTTING, READY, HANG, SLIDE_OFF, FALL }

const POOL: int = 10
## Segundos quieta tras el corte, entre pieza y pieza, y lo más que se espera a que el cristal
## rehaga su malla.
const HANG_SEC: float = 0.16
const STAGGER: float = 0.14
const REMESH_MAX: float = 0.5
## Resbala por el corte: aceleración (m/s2; más si es grande, que se note de lejos), hasta
## cuánto (parte de su radio) y como mucho cuántos segundos.
const SLIDE: float = 15.0
const SLIDE_PART: float = 0.2
const SLIDE_MAX: float = 1.1
const GRAVITY: float = 13.0
## Vuelta (rad/s2) con la que se vence hacia delante, y tope (rad/s).
const TIP: float = 0.8
const TIP_MAX: float = 1.3
## Parte de su lado más corto con la que choca, velocidad (m/s) a la que se parte contra el propio
## cristal y segundos hasta que se rompe donde esté.
const BODY: float = 0.42
const CRASH: float = 17.0
## Segundos de caída antes de poder romperse así: que se la vea vencerse.
const CRASH_AFTER: float = 1.2
const LIFE: float = 6.5
## Más cerca de la cámara (m, además de su radio) se rompe: que no se la trague.
const KEEP_OFF: float = 9.0


class Part:
	var state: State = State.FREE
	var piece: CrystalCleaver.Piece
	var mesh: MeshInstance3D
	var occluder: MeshInstance3D
	var material: ShaderMaterial
	var age: float = 0.0
	var delay: float = 0.0
	## Dónde estaba y dónde está su centro (global), y cuánto ha girado.
	var from: Vector3
	var at: Vector3
	var turn := Basis.IDENTITY
	var vel: Vector3
	var spin: float = 0.0
	var axis: Vector3
	var slide: Vector3
	var radius: float = 1.0
	var body: float = 1.0
	var task: int = -1


var _crystal: MotherCrystal
var _chunks: CrystalChunks
var _parts: Array[Part] = []
## Los tajos en marcha: la tarea, lo que devuelve y si ya se pueden soltar.
var _task: int = -1
var _found: Array[CrystalCleaver.Piece] = []
var _drop: bool = false
var _wait: float = 0.0


func _ready() -> void:
	top_level = true
	# Como el del cristal (CrystalChunks): la magia de detrás queda tapada por la pieza.
	var hidden := ShaderMaterial.new()
	hidden.shader = preload("res://crystal/crystal_occluder.gdshader")
	hidden.render_priority = Material.RENDER_PRIORITY_MIN
	for i: int in POOL:
		var p := Part.new()
		p.mesh = MeshInstance3D.new()
		p.occluder = MeshInstance3D.new()
		p.occluder.material_override = hidden
		p.occluder.layers = MagicLayer.MAGIC_LAYER
		p.occluder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for mi: MeshInstance3D in [p.mesh, p.occluder]:
			mi.top_level = true
			mi.visible = false
			add_child(mi)
		_parts.append(p)
	set_process(false)


## Quedan piezas por salir o cayendo.
func is_busy() -> bool:
	return is_processing()


## Empieza a calcular los tajos, en orden: cada uno corta lo que han dejado los anteriores. Las
## piezas no se mueven hasta `drop`.
func cut(crystal: MotherCrystal, slashes: Array[CrystalCleaver.Slash]) -> void:
	_finish_tasks()
	for p: Part in _parts:
		if p.state >= State.HANG:
			_shatter(p)  # las del tajo anterior, si aún caían
		_release(p)
	_crystal = crystal
	_chunks = crystal.get_node(^"Chunks") as CrystalChunks
	_drop = false
	_found = []
	var v: CrystalVolume = crystal.volume
	var live: PackedFloat32Array = v.sdf
	var out: Array[CrystalCleaver.Piece] = _found
	_task = WorkerThreadPool.add_task(
		func() -> void:
			var field: PackedFloat32Array = live.duplicate()
			for s: CrystalCleaver.Slash in slashes:
				var piece: CrystalCleaver.Piece = CrystalCleaver.cleave(v, field, s)
				if piece:
					out.append(piece),
		false,
		"crystal_cleave"
	)
	set_process(true)


## El tajo ya ha pasado: cada pieza se suelta en cuanto esté lista, una detrás de otra.
func drop() -> void:
	_drop = true
	_wait = 0.0


func _process(delta: float) -> void:
	_poll_cut()
	_wait -= delta
	var any: bool = _task >= 0
	for p: Part in _parts:
		if p.state == State.FREE:
			continue
		any = true
		p.age += delta
		match p.state:
			State.CUTTING:
				if WorkerThreadPool.is_task_completed(p.task):
					WorkerThreadPool.wait_for_task_completion(p.task)
					p.task = -1
					p.state = State.READY
			State.READY:
				if _drop and _wait <= 0.0:
					_wait = STAGGER
					_part(p)
			State.HANG:
				# La pieza tapa el hueco: no se mueve hasta que el cristal lo tenga hecho.
				if (p.age >= HANG_SEC and not _chunks.is_busy()) or p.age >= REMESH_MAX:
					p.state = State.SLIDE_OFF
					p.age = 0.0
			State.SLIDE_OFF:
				_slide(p, delta)
			State.FALL:
				_fall(p, delta)
	if not any:
		set_process(false)


func _poll_cut() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var cell: float = _crystal.volume.cell
	for i: int in mini(_found.size(), POOL):
		var p: Part = _parts[i]
		var piece: CrystalCleaver.Piece = _found[i]
		p.piece = piece
		p.state = State.CUTTING
		p.task = WorkerThreadPool.add_task(
			func() -> void: piece.arrays = CrystalCleaver.mesh(piece, cell), false, "crystal_piece"
		)


## Se quita del cristal y aparece, en el mismo sitio, la pieza suelta.
func _part(p: Part) -> void:
	var piece: CrystalCleaver.Piece = p.piece
	var s: CrystalCleaver.Slash = piece.slash
	CrystalCleaver.apply(_crystal.volume, piece)
	p.radius = maxf(piece.extent.length() * 0.5, 1.0)
	# Si la pieza vale menos que el tajo (las hay enormes, pero con tope), lo que sobra muerde en
	# lo más duro que ceda y se viene abajo después, en réplicas de sólo polvo.
	var essence: float = piece.hole["essence"]
	essence += maxf(s.budget - essence, 0.0) * s.rest
	var after := _crystal.get_node(^"Aftershocks") as CrystalAftershocks
	after.aim(piece.center, s.allowed)
	after.quiet = true
	p.body = piece.extent[piece.extent.min_axis_index()] * BODY
	_crystal.apply_carve(piece.hole, piece.center, p.radius, essence)
	var frame: Basis = _crystal.global_basis
	parted.emit(_crystal.to_global(s.at), -(frame * s.inward), essence, _layer(piece))
	if piece.arrays.is_empty():
		_release(p)
		return
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece.arrays)
	p.mesh.mesh = shape
	p.occluder.mesh = shape
	# El material del cristal tal y como está ahora: paleta, grietas y quemaduras.
	p.material = _chunks.material.duplicate() as ShaderMaterial
	p.material.set_shader_parameter(&"detached", true)
	p.material.set_shader_parameter(&"rest_pose", _crystal.global_transform)
	p.mesh.material_override = p.material
	p.from = _crystal.to_global(piece.center)
	p.at = p.from
	p.turn = Basis.IDENTITY
	p.spin = 0.0
	p.age = 0.0
	p.state = State.HANG
	# Cuesta abajo por el corte y, si es casi llano, hacia fuera.
	var up: Vector3 = (frame * s.up).normalized()
	var out: Vector3 = -(frame * s.inward).normalized()
	var way: Vector3 = Vector3.DOWN * 0.8 + out * 0.6
	p.slide = (way - up * minf(way.dot(up), 0.0)).normalized()
	p.vel = Vector3.ZERO
	p.axis = Vector3.UP.cross(out)
	p.axis = p.axis.normalized() if p.axis.length_squared() > 0.01 else Vector3.RIGHT
	_place(p)
	p.mesh.visible = true
	p.occluder.visible = true


func _layer(piece: CrystalCleaver.Piece) -> int:
	var by_layer: PackedFloat32Array = piece.hole["by_layer"]
	var best: int = 0
	for i: int in by_layer.size():
		if by_layer[i] > by_layer[best]:
			best = i
	return best


func _slide(p: Part, delta: float) -> void:
	# Arranca muy despacio: se ve la línea antes de que se mueva.
	p.vel += p.slide * SLIDE * maxf(1.0, p.radius / 18.0) * delta * smoothstep(0.0, 0.35, p.age)
	p.at += p.vel * delta
	_place(p)
	if p.at.distance_to(p.from) >= p.radius * SLIDE_PART or p.age >= SLIDE_MAX:
		p.state = State.FALL
		p.age = 0.0


## Cae y se vence hacia delante; si da con el cristal, resbala por la ladera sin meterse en ella.
func _fall(p: Part, delta: float) -> void:
	p.vel.y -= GRAVITY * delta
	p.spin = minf(p.spin + TIP * delta, TIP_MAX)
	var v: CrystalVolume = _crystal.volume
	var local: Vector3 = _crystal.to_local(p.at)
	var gap: float = v.sample(v.sdf, local, INF)
	var crash: bool = false
	if gap < p.body:
		var n: Vector3 = (_crystal.global_basis * v.normal_at(local)).normalized()
		crash = p.vel.dot(n) < -CRASH and p.age > CRASH_AFTER
		# La empuja hacia fuera (en una repisa, hacia donde ya iba), casi nada hacia arriba: que
		# caiga por la ladera y no se quede posada ni salga disparada.
		var flat: Vector3 = n * Vector3(1.0, 0.0, 1.0)
		if flat.length() < 0.35:
			flat = p.axis.cross(Vector3.UP)
		n = (flat.normalized() + Vector3.UP * 0.25).normalized()
		var into: float = p.vel.dot(n)
		if into < 0.0:
			p.vel -= n * into
		p.vel += n * minf(p.body - gap, 4.0) * delta * 3.0
		p.vel.y = minf(p.vel.y, 0.0)
		p.spin = minf(p.spin + TIP * delta * 1.5, TIP_MAX)
	p.at += p.vel * delta
	p.turn = Basis(p.axis, p.spin * delta) * p.turn
	_place(p)
	var floor_y: float = Valley.ground_height(p.at.x, p.at.z)
	var eye: Camera3D = get_viewport().get_camera_3d()
	var near: float = p.radius * 0.6 + KEEP_OFF
	var close: bool = eye != null and eye.global_position.distance_to(p.at) < near
	if crash or close or p.at.y - p.body <= floor_y or p.age >= LIFE:
		_shatter(p)


func _place(p: Part) -> void:
	var pose := Transform3D(p.turn, p.at) * Transform3D(Basis.IDENTITY, -p.from)
	p.mesh.global_transform = pose * _crystal.global_transform
	p.occluder.global_transform = p.mesh.global_transform


func _shatter(p: Part) -> void:
	var worth: float = p.piece.hole["essence"]
	var low := Vector3(p.at.x, maxf(p.at.y - p.radius * 0.4, 0.0), p.at.z)
	low.y = maxf(low.y, Valley.ground_height(low.x, low.z))
	shattered.emit(low, p.radius, _layer(p.piece), worth)
	_release(p)


func _release(p: Part) -> void:
	p.state = State.FREE
	p.piece = null
	p.mesh.visible = false
	p.occluder.visible = false
	p.mesh.mesh = null
	p.occluder.mesh = null
	p.material = null
	p.mesh.material_override = null


func _finish_tasks() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	for p: Part in _parts:
		if p.task >= 0:
			WorkerThreadPool.wait_for_task_completion(p.task)
			p.task = -1


## Sin hilos sueltos al salir (ver CrystalChunks).
func _exit_tree() -> void:
	_finish_tasks()
