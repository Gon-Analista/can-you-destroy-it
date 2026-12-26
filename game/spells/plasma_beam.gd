class_name PlasmaBeam
extends Node3D
## Haz de Plasma (Chispa + Rayo). De cada mano sale un haz trenzado (fuego la izquierda, rayo la
## derecha); los dos se juntan sobre el cristal y alimentan un orbe que se
## hincha sobre el cristal mientras dura el haz; sigue la mirilla con peso, funde por donde pasa
## y al acabar revienta. Con el nivel, más hebras y un orbe mayor (`grow_count`, `grow_size`).

const MAX_STRANDS: int = 8
const POINTS: int = 34
## Cada cuánto golpea (s) y parte del daño que se guarda para el estallido del orbe.
const TICK: float = 0.09
const BURST_SHARE: float = 0.3
## Vueltas de cada hebra hasta el blanco, giro (rad/s) y lo que se separan (m), de nivel 1 a 15.
const TURNS: float = 2.5
const SPIN: float = 16.0
const BRAID := Vector2(1.1, 2.6)
## Medio ancho (m) del núcleo y de las hebras a `SEEN_FROM` m; más cerca se afinan con la distancia,
## o junto a las manos el haz era un triángulo que tapaba la pantalla.
const CORE_WIDTH := Vector2(0.5, 1.5)
const STRAND_WIDTH := Vector2(0.2, 0.42)
const FIRE := Color(1.6, 0.55, 0.15)
const FIRE_HOT := Color(1.6, 1.15, 0.6)
const SEEN_FROM: float = 45.0
## Lo que tarda el orbe en alcanzar la mira (1/s).
const FOLLOW: float = 7.0
const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")

var _delivery: SpellDelivery
var _aim: Callable
var _hand_origin: Callable
## Núcleo del haz de cada mano.
var _cores: Array[MeshInstance3D] = []
var _strands: Array[MeshInstance3D] = []
var _ball: MeshInstance3D
var _ball_mat: ShaderMaterial
var _halo: MeshInstance3D
var _halo_mat: ShaderMaterial
var _voice: AudioStreamPlayer
var _hit: SpellHit
var _left: float = 0.0
var _clock: float = 0.0
var _tick: float = 0.0
## Daño de los golpes que aún no llega a un entero, y lo que ya se ha dado.
var _owed: float = 0.0
var _count: int = 0
var _orb: Vector3
var _orb_normal: Vector3
var _rng := RandomNumberGenerator.new()


func setup(delivery: SpellDelivery, aim: Callable, hand_origin: Callable) -> void:
	_delivery = delivery
	_aim = aim
	_hand_origin = hand_origin
	top_level = true
	for side: int in 2:
		_cores.append(_ribbon(7))
	for i: int in MAX_STRANDS:
		_strands.append(_ribbon(8))
	_halo = HdFx.quad(GLOW_SHADER, 2.0, 4)
	_halo_mat = _halo.material_override
	_ball = HdFx.quad(HdFx.FIRE_SHADER, 2.0, 6)
	_ball_mat = _ball.material_override
	_ball_mat.set_shader_parameter(&"style", ImpactStyle.BOLT)
	_ball_mat.set_shader_parameter(&"turbulence", 0.6)
	_ball_mat.set_shader_parameter(&"flow_strength", 0.0)
	for mi: MeshInstance3D in [_halo, _ball]:
		mi.top_level = true
		mi.visible = false
		add_child(mi)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	_voice.volume_db = -4.0
	add_child(_voice)
	set_process(false)


func _ribbon(priority: int) -> MeshInstance3D:
	var r: MeshInstance3D = SpellArt.ribbon(2, priority)
	add_child(r)
	return r


## Hebras a la vista (tests).
func strands() -> int:
	return _count if is_processing() else 0


func start(hit: SpellHit, charge: float) -> void:
	hit.fx_scale = SpellDelivery.grown_fx(hit.fx_scale, hit.level, charge)
	_hit = hit
	_left = hit.recipe.beam_sec
	_clock = 0.0
	_tick = 0.0
	_owed = 0.0
	_count = clampi(hit.recipe.count_at(hit.level), 1, MAX_STRANDS)
	var aim: Dictionary = _aim.call()
	_orb = aim["position"]
	_orb_normal = aim["normal"]
	_dress(hit.recipe.circle_color, hit.recipe.circle_hot, hit.tier.trail_ramp)
	_voice.stream = hit.recipe.charge_loop_sfx
	_voice.play()
	set_process(true)


func _dress(col: Color, hot: Color, ramp: Gradient) -> void:
	for side: int in 2:
		SpellArt.mat(_cores[side]).set_shader_parameter(&"color", FIRE if side == 0 else col)
		SpellArt.mat(_cores[side]).set_shader_parameter(&"hot", FIRE_HOT if side == 0 else hot)
	for k: int in MAX_STRANDS:
		var m: ShaderMaterial = SpellArt.mat(_strands[k])
		m.set_shader_parameter(&"color", FIRE if k % 2 == 0 else col)
		m.set_shader_parameter(&"hot", FIRE_HOT if k % 2 == 0 else hot)
		m.set_shader_parameter(&"seed", float(k))
	_ball_mat.set_shader_parameter(&"ramp", HdFx.smooth_ramp(ramp))
	_halo_mat.set_shader_parameter(&"color", col)
	_halo_mat.set_shader_parameter(&"cover", 0.7)


func _process(delta: float) -> void:
	_clock += delta
	_left -= delta
	var hand: Vector3 = _hand_origin.call(SpellDelivery.BOTH_HANDS)
	var aim: Dictionary = _aim.call()
	var aim_at: Vector3 = aim["position"]
	_orb = _orb.lerp(aim_at, 1.0 - exp(-FOLLOW * delta))
	_orb_normal = aim["normal"]
	var eye: Vector3 = _delivery.camera.global_position
	var far: float = clampf(eye.distance_to(_orb) / SEEN_FROM, 0.3, 2.0)
	var grown: float = clampf(_clock / _hit.recipe.beam_sec, 0.0, 1.0)
	var radius: float = _hit.recipe.size_at(_hit.level) * sqrt(_hit.size) * far
	radius *= lerpf(0.3, 1.0, sqrt(grown))
	# El orbe queda delante de la cara, no enterrado en ella.
	var center: Vector3 = _orb + (eye - _orb).normalized() * radius * 0.5
	for side: int in 2:
		var palm: Vector3 = _hand_origin.call(side)
		_draw(side, palm, center, eye)
	_place_ball(center, radius, grown)
	_tick -= delta
	if _tick <= 0.0:
		_tick += TICK
		_burn(aim, hand, radius)
	_delivery.shake(delta * 0.6)
	if _left <= 0.0:
		_finish(aim, center, radius)


func _place_ball(center: Vector3, radius: float, grown: float) -> void:
	var beat: float = 1.0 + 0.06 * sin(_clock * 31.0)
	_ball.visible = true
	_halo.visible = true
	_ball.global_position = center
	_halo.global_position = center
	_ball.scale = Vector3.ONE * maxf(radius * 1.5 * beat, 0.01)
	_halo.scale = Vector3.ONE * maxf(radius * 2.4, 0.01)
	_ball_mat.set_shader_parameter(&"intensity", lerpf(0.55, 0.85, grown))
	_halo_mat.set_shader_parameter(&"intensity", lerpf(0.2, 0.45, grown) * HdFx.flash_scale)


## El haz de la mano `side`: el núcleo recto y sus hebras, que se le enroscan.
func _draw(side: int, from: Vector3, to: Vector3, eye: Vector3) -> void:
	var g: float = SpellRecipe.growth(_hit.level)
	var dir: Vector3 = (to - from).normalized()
	var right: Vector3 = dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	right = right.normalized()
	var up: Vector3 = right.cross(dir)
	var braid: float = lerpf(BRAID.x, BRAID.y, g)
	var pts := PackedVector3Array()
	pts.resize(POINTS)
	# Más puntos cerca de las manos, donde la perspectiva los separa.
	for i: int in POINTS:
		pts[i] = from.lerp(to, pow(float(i) / float(POINTS - 1), 2.0))
	_draw_tapered(_cores[side], pts, lerpf(CORE_WIDTH.x, CORE_WIDTH.y, g), eye)
	for k: int in range(side, MAX_STRANDS, 2):
		var mi: MeshInstance3D = _strands[k]
		mi.visible = k < _count
		if k >= _count:
			continue
		var phase: float = TAU * float(k) / float(_count) - _clock * SPIN
		for i: int in POINTS:
			var u: float = pow(float(i) / float(POINTS - 1), 2.0)
			var p: Vector3 = from.lerp(to, u)
			var near: float = clampf(eye.distance_to(p) / SEEN_FROM, 0.0, 1.5)
			var r: float = braid * near * (1.0 - smoothstep(0.85, 1.0, u) * 0.6)
			var a: float = phase + sqrt(u) * TURNS * TAU
			pts[i] = p + (right * cos(a) + up * sin(a)) * r
		_draw_tapered(mi, pts, lerpf(STRAND_WIDTH.x, STRAND_WIDTH.y, g), eye)


func _draw_tapered(mi: MeshInstance3D, pts: PackedVector3Array, half: float, eye: Vector3) -> void:
	mi.visible = true
	SpellArt.mat(mi).set_shader_parameter(&"clock", _clock)
	var mesh: ImmediateMesh = mi.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n: int = pts.size()
	for i: int in n:
		var along: Vector3 = pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var side: Vector3 = along.cross(eye - pts[i])
		side = side.normalized() if side.length_squared() > 1e-8 else Vector3.UP
		var w: float = half * clampf(eye.distance_to(pts[i]) / SEEN_FROM, 0.0, 1.5)
		var u: float = float(i) / float(n - 1)
		mesh.surface_set_uv(Vector2(u, 0.0))
		mesh.surface_add_vertex(pts[i] + side * w)
		mesh.surface_set_uv(Vector2(u, 1.0))
		mesh.surface_add_vertex(pts[i] - side * w)
	mesh.surface_end()


func _burn(aim: Dictionary, hand: Vector3, radius: float) -> void:
	_owed += float(_hit.damage) * (1.0 - BURST_SHARE) * TICK / maxf(_hit.recipe.beam_sec, 0.1)
	var dmg: int = floori(_owed)
	if dmg < 1 or CritterHerd.beam(_hit, aim):
		return
	var c: MotherCrystal = struck_by(aim, _delivery)
	if c == null:
		return
	_owed -= float(dmg)
	var sub: SpellHit = _hit.part(dmg)
	sub.position = aim["position"]
	sub.normal = aim["normal"]
	sub.direction = (sub.position - hand).normalized()
	sub.fx_scale = 0.6
	c.receive_hit(sub)
	# Del orbe saltan arcos a la cara de alrededor.
	var off := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * radius * 1.3
	c.draw_bolt(_orb, sub.position + off, 0.06 + 0.04 * radius, _hit.recipe.circle_color, 0.18)


func _finish(aim: Dictionary, center: Vector3, radius: float) -> void:
	_stop()
	if CritterHerd.beam(_hit, aim):
		return
	var c: MotherCrystal = struck_by(aim, _delivery)
	if c == null:
		return
	var sub: SpellHit = _hit.part(maxi(1, roundi(float(_hit.damage) * BURST_SHARE + _owed)))
	sub.minor = _hit.minor
	sub.resonant = _hit.resonant
	sub.position = aim["position"]
	sub.normal = aim["normal"]
	sub.direction = -sub.normal
	c.receive_hit(sub)
	c.burst(center, sub.normal, _hit.tier, radius * 0.35, ImpactStyle.FIRE)
	_delivery.shake(0.35 + 0.35 * SpellRecipe.growth(_hit.level))


func _stop() -> void:
	set_process(false)
	_voice.stop()
	_ball.visible = false
	_halo.visible = false
	for s: MeshInstance3D in _strands + _cores:
		s.visible = false


## A quién le pega lo que se apunta: al cristal si se le da; en el modo de defensa, a la horda que
## haya alrededor aunque se apunte al suelo. Si no, null.
static func struck_by(aim: Dictionary, delivery: SpellDelivery) -> MotherCrystal:
	var collider: Object = aim["collider"]
	var c: MotherCrystal = crystal_of(collider)
	if c == null and collider != null:
		c = delivery.crystal()
		if c and c.cleaves():
			c = null
	return c


## El cristal si `collider` es suyo, o null.
static func crystal_of(collider: Object) -> MotherCrystal:
	if collider is Node and (collider as Node).has_meta(&"mother_crystal"):
		return (collider as Node).get_meta(&"mother_crystal")
	return null


## Pantalla de carga: el haz y su orbe una vez, sin golpe, para compilar sus materiales.
func warm_up(from: Vector3, to: Vector3) -> void:
	var recipe: SpellRecipe = preload("res://data/spells/recipe_plasma.tres")
	_hit = SpellHit.new()
	_hit.recipe = recipe
	_count = 2
	_dress(recipe.circle_color, recipe.circle_hot, recipe.tier.trail_ramp)
	_draw(0, from, to, _delivery.camera.global_position)
	_place_ball(to, 0.3, 0.2)
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if not is_processing():
				_stop()
	)
