class_name WindBlades
extends Node3D
## Cuchillas de viento (Viento y Tornado): cada golpe abre tajos largos en el cristal que cruzan el
## impacto. La cuchilla recorre la cara de punta a punta, arranca cristal por donde pasa y deja una
## línea de luz que se cierra. Pool fijo: los tajos de más reutilizan el más viejo.

const POOL: int = 14
## Parte del daño del golpe que se lleva cada tajo entero, repartida entre sus muescas.
const CUT_FRACTION: float = 0.25
## Una muesca cada tantos metros de tajo, y cuántas como poco y como mucho.
const NOTCH_EVERY: float = 2.7
const MIN_NOTCHES: int = 3
const MAX_NOTCHES: int = 6
## Puntos de la línea, segundos que tarda en cruzarla y lo que tarda en cerrarse.
const POINTS: int = 9
const SWEEP_SEC: float = 0.14
const FADE_SEC: float = 1.1
## Segundos entre un tajo y el siguiente del mismo golpe.
const STAGGER: float = 0.1
## Espera a que se apague el destello del golpe: si no, la cuchilla no se veía.
const WAIT_SEC: float = 0.12
## Lo que se arquea la cuchilla (parte de su largo) y su medio ancho (m) por metro de largo.
const BOW: float = 0.12
const WIDTH: float = 0.035
## Hasta dónde se busca la cara por delante y por detrás del golpe (m).
const REACH: float = 9.0
const HIT_SFX: AudioStream = preload("res://audio/sfx/sfx_cut_launch_01.ogg")


class Blade:
	var mesh: MeshInstance3D
	var hit: SpellHit
	var at: Vector3
	## Hacia el mago: por ahí se proyecta el tajo sobre el cristal.
	var normal: Vector3
	var along: Vector3
	var length: float = 0.0
	var share: float = 0.0
	var age: float = 0.0
	var notches: int = MIN_NOTCHES
	var notched: int = 0
	var pts: PackedVector3Array = PackedVector3Array()


var _crystal: MotherCrystal
var _shards: ShardPool
var _blades: Array[Blade] = []
var _next: int = 0
var _rng := RandomNumberGenerator.new()


func setup(crystal: MotherCrystal, shards: ShardPool) -> void:
	_crystal = crystal
	_shards = shards
	top_level = true
	_rng.randomize()
	for i: int in POOL:
		var b := Blade.new()
		b.mesh = SpellArt.ribbon(1, 8)
		SpellArt.mat(b.mesh).set_shader_parameter(&"seed", float(i) * 1.3)
		add_child(b.mesh)
		_blades.append(b)
	set_process(false)


## Abre `count` tajos de `length` m que cruzan el golpe `hit` (ya con la mordida de su capa).
func cut(hit: SpellHit, count: int, length: float) -> void:
	# Los tajos se abren de cara al mago y se proyectan sobre la cara: así se leen también en una
	# pared muy ladeada.
	var cam: Camera3D = get_viewport().get_camera_3d()
	var n: Vector3 = cam.global_position - hit.position if cam else hit.normal
	n = n.normalized() if n.length_squared() > 0.01 else Vector3.BACK
	var side: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
	var up: Vector3 = side.cross(n).normalized()
	# Con varios, una estrella; con uno, cada golpe cruza el tajo del anterior.
	var phase: float = _rng.randf() * PI
	var color: Color = hit.tier.color_glow.darkened(0.3)
	var hot: Color = hit.tier.color_core
	for k: int in count:
		var b: Blade = _blades[_next]
		_next = (_next + 1) % POOL
		var a: float = phase + PI * float(k) / float(count) + _rng.randf_range(-0.15, 0.15)
		b.hit = hit
		b.at = hit.position
		b.normal = n
		b.along = side * cos(a) + up * sin(a)
		b.length = length * sqrt(hit.size) * _rng.randf_range(0.9, 1.1)
		b.notches = clampi(roundi(b.length / NOTCH_EVERY), MIN_NOTCHES, MAX_NOTCHES)
		b.share = float(hit.damage) * CUT_FRACTION / float(b.notches)
		b.age = -WAIT_SEC - STAGGER * float(k)
		b.notched = 0
		_trace(b)
		b.mesh.visible = false
		var m: ShaderMaterial = SpellArt.mat(b.mesh)
		m.set_shader_parameter(&"color", color)
		m.set_shader_parameter(&"hot", hot)
	set_process(true)


## La línea de la cuchilla pegada a la cara: un arco bajado a la superficie con un rayo cada dos
## puntos; donde no hay cristal (el borde), sigue a la altura del punto anterior.
func _trace(b: Blade) -> void:
	var space: PhysicsDirectSpaceState3D = _crystal.get_world_3d().direct_space_state
	var bow: Vector3 = b.normal.cross(b.along)
	var lift: float = 0.0
	b.pts.resize(POINTS)
	for i: int in range(0, POINTS, 2):
		var u: float = float(i) / float(POINTS - 1)
		var flat: Vector3 = (
			b.at + b.along * b.length * (u - 0.5) + bow * b.length * BOW * sin(u * PI)
		)
		var from: Vector3 = flat + b.normal * REACH
		var q := PhysicsRayQueryParameters3D.create(from, flat - b.normal * REACH, 1 << 1)
		var r: Dictionary = space.intersect_ray(q)
		if not r.is_empty():
			var face: Vector3 = r["position"]
			lift = REACH - from.distance_to(face)
		b.pts[i] = flat + b.normal * (lift + 0.25)
	for i: int in range(1, POINTS, 2):
		b.pts[i] = (b.pts[i - 1] + b.pts[i + 1]) * 0.5


func _process(delta: float) -> void:
	var busy: bool = false
	var cam: Camera3D = get_viewport().get_camera_3d()
	for b: Blade in _blades:
		if b.hit == null:
			continue
		busy = true
		var before: float = b.age
		b.age += delta
		if b.age < 0.0:
			continue
		if before <= 0.0 and b.hit.recipe:
			_crystal.play_accent(HIT_SFX, _rng.randf_range(1.1, 1.4), -9.0)
		_sweep(b, cam)
	if not busy:
		set_process(false)


func _sweep(b: Blade, cam: Camera3D) -> void:
	var k: float = clampf(b.age / SWEEP_SEC, 0.0, 1.0)
	while b.notched < b.notches and k >= (float(b.notched) + 0.5) / float(b.notches):
		_notch(b, b.notched)
		b.notched += 1
	var cool: float = clampf((b.age - SWEEP_SEC) / FADE_SEC, 0.0, 1.0)
	if cool >= 1.0:
		b.hit = null
		b.mesh.visible = false
		return
	var m: ShaderMaterial = SpellArt.mat(b.mesh)
	m.set_shader_parameter(&"drawn", k)
	m.set_shader_parameter(&"fade", 1.0 - cool)
	m.set_shader_parameter(&"clock", b.age)
	m.set_shader_parameter(&"energy", 0.9)
	if not b.mesh.visible:
		var eye: Vector3 = cam.global_position if cam else b.at + b.normal * 10.0
		# De lejos se ensancha: a 80 m un tajo fino no se veía.
		var far: float = maxf(1.0, eye.distance_to(b.at) / 30.0)
		SpellArt.draw_ribbon(b.mesh, b.pts, (0.2 + b.length * WIDTH) * far, eye)
		b.mesh.visible = true


## Una muesca del tajo: arranca cristal y suelta fragmentos por lo que ha arrancado.
func _notch(b: Blade, index: int) -> void:
	var u: float = (float(index) + 0.5) / float(b.notches)
	var p: Vector3 = b.pts[roundi(u * float(POINTS - 1))] - b.normal * 0.25
	var got: float = _crystal.dig_for(b.hit, p, b.normal, maxf(1.0, b.share))
	if got > 0.0:
		_shards.spawn_worth(p, b.normal, got, 1.0, _crystal.hit_layer())
		_crystal.add_crack(p, b.length * 0.16)


## Pantalla de carga: una cuchilla a la vista para compilar su material.
func warm_up(at: Vector3, normal: Vector3) -> void:
	var b: Blade = _blades[0]
	b.at = at
	b.normal = normal
	b.along = Vector3.RIGHT
	b.length = 2.0
	_trace(b)
	SpellArt.draw_ribbon(b.mesh, b.pts, 0.2, at + normal * 5.0)
	b.mesh.visible = true
	get_tree().create_timer(0.4).timeout.connect(func() -> void: b.mesh.visible = false)
