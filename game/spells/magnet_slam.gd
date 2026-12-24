class_name MagnetSlam
extends Node3D
## Magnetismo (Tierra + Rayo). La carga llega al cristal y lo imanta: le arranca unas cuantas losas
## enteras, que se quedan flotando delante de la cara, girando y unidas por rayos rojos y azules
## (los dos polos). Pasados `SpellRecipe.slab_sec` s el imán se invierte: las losas salen disparadas
## una tras otra de vuelta contra el cristal y la última, la mayor, da el golpe de verdad.
## Dos imanes a la vez como mucho; las losas son un pool fijo.

const POOL: int = 2
const MAX_SLABS: int = 9
const TEAR_SFX: AudioStream = preload("res://audio/sfx/sfx_quake_01.ogg")
const HUM_SFX: AudioStream = preload("res://audio/sfx/sfx_magnet_01.ogg")
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
## Parte del daño que hace el tirón que arranca las losas; el resto lo reparten ellas, y la
## última vale por LAST_SHARE.
const TEAR_FRACTION: float = 0.2
const LAST_SHARE: float = 2.5
## Radio (m) del corro de losas en la cara y hasta dónde salen, para un hechizo de tamaño 1.
const RING: float = 4.2
const LIFT: float = 6.5
## Lado (m) de una losa y cuánto más grande es la última.
const SLAB: float = 1.5
const LAST_SCALE: float = 2.0
## Segundos que tarda en salir, en caer y entre una y la siguiente.
const RISE_SEC: float = 0.38
const DROP_SEC: float = 0.17
const STAGGER: float = 0.1
## A partir de esta distancia (m) todo crece con ella: desde el campamento también se ve.
const SEEN_FROM: float = 45.0
const RED := Color(2.2, 0.35, 0.4)
const BLUE := Color(0.4, 0.7, 2.4)


class Slab:
	var mesh: MeshInstance3D
	var halo: MeshInstance3D
	var root: Vector3
	var target: Vector3
	var from: Vector3
	var spin: Vector3 = Vector3.UP
	var angle: float = 0.0
	var size: float = 1.0
	var aimed: bool = false
	var landed: bool = true


class Magnet:
	var hit: SpellHit
	var normal: Vector3
	## Hacia dónde salen las losas: la cara, inclinada hacia el mago para que las vea de frente.
	var out: Vector3
	var crystal: MotherCrystal
	var slabs: Array[Slab] = []
	var count: int = 0
	var age: float = 0.0
	var arc_in: float = 0.0
	var side: Vector3
	var up: Vector3
	var reach: float = 1.0


var _magnets: Array[Magnet] = []
var _shards: ShardPool
var _tear_voice: AudioStreamPlayer3D
var _hum_voice: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	_rng.randomize()
	for i: int in POOL:
		var g := Magnet.new()
		for k: int in MAX_SLABS:
			var s := Slab.new()
			s.mesh = MeshInstance3D.new()
			s.mesh.top_level = true
			s.mesh.visible = false
			add_child(s.mesh)
			s.halo = HdFx.quad(GLOW_SHADER, 1.0, 3)
			s.halo.top_level = true
			s.halo.visible = false
			var m: ShaderMaterial = s.halo.material_override
			m.set_shader_parameter(&"color", RED if k % 2 == 0 else BLUE)
			m.set_shader_parameter(&"intensity", 0.9)
			add_child(s.halo)
			g.slabs.append(s)
		_magnets.append(g)
	_tear_voice = _make_voice(TEAR_SFX)
	_hum_voice = _make_voice(HUM_SFX)
	set_process(false)


## Losas en el aire ahora mismo (tests).
func flying() -> int:
	var n: int = 0
	for g: Magnet in _magnets:
		for s: Slab in g.slabs:
			n += int(not s.landed)
	return n


## La carga ha llegado a `crystal` con el golpe `hit`: arranca las losas. Si la capa no cede (o los
## dos imanes están ocupados) es un golpe normal, que rebota y dice por qué.
func grip(hit: SpellHit, crystal: MotherCrystal, camera: Camera3D) -> void:
	var g: Magnet = _free()
	var layer: int = crystal.layer_under(hit.position, hit.normal)
	if g == null or (CrystalHardness.mask(true, hit.level) >> layer) & 1 == 0:
		crystal.receive_hit(hit)
		return
	if _shards == null:
		_shards = get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	var n: Vector3 = hit.normal if hit.normal.length_squared() > 0.01 else Vector3.BACK
	g.hit = hit
	g.crystal = crystal
	g.normal = n
	g.age = 0.0
	g.arc_in = 0.0
	var eye: Vector3 = camera.global_position - hit.position if camera else n
	g.out = (n * 0.6 + eye.normalized() + Vector3.UP * 0.25).normalized()
	g.side = g.out.cross(Vector3.UP if absf(g.out.y) < 0.95 else Vector3.RIGHT).normalized()
	g.up = g.side.cross(g.out).normalized()
	g.count = clampi(hit.recipe.slab_count, 2, MAX_SLABS)
	var far: float = camera.global_position.distance_to(hit.position) / SEEN_FROM if camera else 1.0
	g.reach = sqrt(hit.size) * clampf(far, 1.0, 2.0)
	var tear: SpellHit = _part(hit, TEAR_FRACTION)
	tear.resonant = hit.resonant
	crystal.receive_hit(tear)
	for k: int in g.count:
		_tear_off(g, k, n, layer)
	_play(_tear_voice, hit.position, -4.0, 1.25)
	_play(_hum_voice, hit.position, 0.0, 0.9)
	set_process(true)


func _tear_off(g: Magnet, k: int, n: Vector3, layer: int) -> void:
	var s: Slab = g.slabs[k]
	var last: bool = k == g.count - 1
	s.landed = false
	s.size = SLAB * g.reach * (LAST_SCALE if last else _rng.randf_range(0.85, 1.2))
	s.angle = TAU * float(k) / float(maxi(g.count - 1, 1))
	var ring: float = 0.0 if last else RING * g.reach * _rng.randf_range(0.8, 1.15)
	var flat: Vector3 = (g.side * cos(s.angle) + g.up * sin(s.angle)) * ring
	s.root = _surface(g, g.hit.position + flat, n)
	s.spin = Vector3(_rng.randf(), _rng.randf(), _rng.randf()).normalized()
	s.aimed = false
	if _shards:
		s.mesh.mesh = _shards.debris_mesh(k)
		s.mesh.material_override = _shards.debris_material(layer)
	s.mesh.visible = true
	s.halo.visible = true
	_place(s, s.root, 0.0, 0.0)
	if not last:
		g.crystal.add_crack(s.root, s.size * 1.2)


## Punto de la cara a la altura de `at` mirando por `-n` (o el mismo `at` si ahí no hay nada).
func _surface(g: Magnet, at: Vector3, n: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + n * 8.0, at - n * 14.0, 1 << 1)
	var r: Dictionary = g.crystal.get_world_3d().direct_space_state.intersect_ray(q)
	return at if r.is_empty() else r["position"]


func _process(delta: float) -> void:
	var busy: bool = false
	for g: Magnet in _magnets:
		if g.hit == null:
			continue
		busy = true
		if is_instance_valid(g.crystal):
			_run(g, delta)
		else:
			_let_go(g)
	if not busy:
		set_process(false)


func _run(g: Magnet, delta: float) -> void:
	g.age += delta
	var hold: float = RISE_SEC + g.hit.recipe.slab_sec
	var left: int = 0
	for k: int in g.count:
		var s: Slab = g.slabs[k]
		if s.landed:
			continue
		left += 1
		var last: bool = k == g.count - 1
		var fall: float = g.age - hold - STAGGER * (float(k) + (1.5 if last else 0.0))
		if fall < 0.0:
			# Sale de un tirón, se frena y gira en corro alrededor del imán, temblando al final.
			var out: float = 1.0 - pow(1.0 - clampf(g.age / RISE_SEC, 0.0, 1.0), 3.0)
			var turn: float = s.angle + g.age * 1.1
			var ring: float = 0.0 if last else RING * g.reach * 1.15
			var strain: float = smoothstep(hold - 0.3, hold, g.age)
			var float_at: Vector3 = (
				g.hit.position
				+ g.out * LIFT * g.reach * (1.25 if last else 1.0) * (1.0 + 0.18 * strain)
				+ (g.side * cos(turn) + g.up * sin(turn)) * ring
			)
			var at: Vector3 = s.root.lerp(float_at, out)
			at += Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * strain * 0.25
			s.from = at
			_place(s, at, g.age, out)
			continue
		if not s.aimed:
			s.aimed = true
			s.target = _surface(g, s.root, g.normal) - g.normal * 0.4
		var d: float = clampf(fall / DROP_SEC, 0.0, 1.0)
		_place(s, s.from.lerp(s.target, d * d * d), g.age, 1.0)
		if d >= 1.0:
			_slam(g, s, last)
	_arc(g, delta)
	if left == 0:
		_let_go(g)


func _place(s: Slab, at: Vector3, t: float, glow: float) -> void:
	s.mesh.global_transform = Transform3D(Basis(s.spin, t * 2.4).scaled(Vector3.ONE * s.size), at)
	s.halo.global_position = at
	s.halo.scale = Vector3.ONE * s.size * 3.2 * maxf(glow, 0.05)


## Rayos entre losas vecinas y hasta el imán, del color de su polo.
func _arc(g: Magnet, delta: float) -> void:
	g.arc_in -= delta
	if g.arc_in > 0.0 or g.age < 0.08:
		return
	g.arc_in = 0.07
	var k: int = _rng.randi_range(0, g.count - 1)
	var s: Slab = g.slabs[k]
	if s.landed:
		return
	var other: Slab = g.slabs[(k + 1) % g.count]
	var at: Vector3 = s.mesh.global_position
	var col: Color = RED if k % 2 == 0 else BLUE
	g.crystal.draw_bolt(g.hit.position, at, 0.16 * g.reach, col, 0.16)
	if not other.landed:
		g.crystal.draw_bolt(at, other.mesh.global_position, 0.12 * g.reach, col, 0.16)


## Una losa vuelve a su sitio a toda velocidad: un golpe de verdad donde cae.
func _slam(g: Magnet, s: Slab, last: bool) -> void:
	s.landed = true
	s.mesh.visible = false
	s.halo.visible = false
	var shares: float = float(g.count - 1) + LAST_SHARE
	var part: float = (1.0 - TEAR_FRACTION) * (LAST_SHARE if last else 1.0) / shares
	var sub: SpellHit = _part(g.hit, part)
	sub.minor = not last
	sub.position = s.target + g.normal * 0.4
	sub.direction = -g.normal
	if not last:
		# Siete estallidos a tamaño entero lo tapaban todo de blanco: el grande es el último.
		sub.fx_scale = 0.55
	g.crystal.receive_hit(sub)
	if last:
		g.crystal.flash(0.5)
		_play(_tear_voice, sub.position, 0.0, 0.9)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam is CameraRig:
		(cam as CameraRig).add_trauma(0.6 if last else 0.18)


## Un golpe con `fraction` del daño de `hit`.
func _part(hit: SpellHit, fraction: float) -> SpellHit:
	var sub := SpellHit.new()
	sub.tier = hit.tier
	sub.recipe = hit.recipe
	sub.element = hit.element
	sub.damage = maxi(1, roundi(float(hit.damage) * fraction))
	sub.minor = true
	sub.size = hit.size
	sub.level = hit.level
	sub.fx_scale = hit.fx_scale
	sub.apotheosis = hit.apotheosis
	sub.echo = hit.echo
	sub.by_player = hit.by_player
	sub.position = hit.position
	sub.normal = hit.normal
	sub.direction = hit.direction
	return sub


func _let_go(g: Magnet) -> void:
	g.hit = null
	for s: Slab in g.slabs:
		s.landed = true
		s.mesh.visible = false
		s.halo.visible = false


func _free() -> Magnet:
	for g: Magnet in _magnets:
		if g.hit == null:
			return g
	return null


func _make_voice(stream: AudioStream) -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.stream = SoundTakes.of(stream)
	v.bus = &"SFX"
	v.unit_size = 40.0
	v.max_polyphony = 2
	add_child(v)
	return v


func _play(voice: AudioStreamPlayer3D, at: Vector3, db: float, pitch: float) -> void:
	voice.global_position = at
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.play()


## Pantalla de carga: una losa con su halo delante de la cámara (compila sus materiales).
func warm_up(at: Vector3) -> void:
	var s: Slab = _magnets[0].slabs[0]
	_shards = get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	if _shards:
		s.mesh.mesh = _shards.debris_mesh(0)
		s.mesh.material_override = _shards.debris_material(0)
	s.size = 0.5
	_place(s, at, 0.0, 1.0)
	s.mesh.visible = true
	s.halo.visible = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			s.mesh.visible = false
			s.halo.visible = false
	)
