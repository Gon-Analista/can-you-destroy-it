class_name IceSpears
extends Node3D
## Lanzas de hielo de verdad, que se forman, vuelan, se quedan clavadas en el cristal y revientan.
## Las tres lanzas eran un destello igual con otro color; ahora cada una hace lo suyo:
## - Lanza de Hielo: andanada. Las lanzas se abren en arco sobre las manos, salen una tras otra, se
##   clavan alrededor del blanco y estallan todas a la vez.
## - Lanza Cargada (`SpellRecipe.lightning_rod`): una sola, enorme, que hace de pararrayos. Le
##   caen rayos desde todo el cielo, cada uno la hunde más, y al final descarga por el cristal.
## - Eco de Hielo: tras la andanada, cada eco cerca el blanco con círculos arcanos y sus lanzas
##   fantasma se clavan a la vez desde todos los lados.
## Cuántas y cómo de grandes, según el nivel (`grow_count`, `grow_size`). El daño del golpe se
## reparte entre ellas. Pool fijo.

enum State { FREE, FORM, FLY, STUCK, GONE }

const POOL: int = 30
const SALVOS: int = 6
## Largo del modelo (`ice_lance.glb`) y dónde queda su centro respecto a la punta, en sus unidades.
const MODEL_LENGTH: float = 2.3
const TIP: float = 1.3
## Parte de la lanza que se hunde en el cristal.
const BURIED: float = 0.3
## Formación: segundos hasta la primera, entre una y otra, radio del arco (m) y largo en la mano.
const FORM_SEC: float = 0.14
const STAGGER_SEC: float = 0.06
const ARC := Vector2(1.5, 0.85)
const HAND_DEPTH: float = 2.4
const HAND_LENGTH: float = 0.95
const MIN_FLIGHT_SEC: float = 0.16
## A partir de esta distancia (m) todo crece con ella: desde el campamento también se ve.
const SEEN_FROM: float = 45.0
## Daño de la andanada que queda para el estallido final, y espera hasta él.
const SHATTER_SHARE: float = 0.35
const SHATTER_WAIT: float = 0.32
## Radio (m) en que se reparten las lanzas a nivel 1 y al máximo.
const SPREAD := Vector2(0.0, 6.5)
## Lo que se abren las lanzas en vuelo, por metro de distancia al blanco. La del pararrayos sube
## y cae.
const BEND := Vector2(0.3, 0.5)
## Pararrayos: daño de la lanza, de todos los rayos y de la descarga; ritmo de los rayos.
const ROD_SHARES := Vector3(0.35, 0.4, 0.25)
const STRIKE_WAIT: float = 0.22
const STRIKE_EVERY: float = 0.13
const BOLT_HEIGHT: float = 70.0
const WEB_REACH := Vector2(5.0, 17.0)
## Cerco del eco: lanzas a nivel 1 y al máximo, radio (m) y espera con los círculos abiertos.
const RING_COUNT := Vector2i(3, 9)
const RING_RADIUS := Vector2(7.0, 15.0)
const RING_WAIT: float = 0.3
const DISSOLVE_SEC: float = 0.22


class Spear:
	var mesh: MeshInstance3D
	var mat: ShaderMaterial
	var trail: SpellTrail
	var state: State = State.FREE
	var salvo: Salvo
	var age: float = 0.0
	var delay: float = 0.0
	var flight: float = 0.3
	## En la formación: hueco respecto a la cámara, o el punto del mundo si `anchored`.
	var slot: Vector3
	var anchored: bool = false
	var from: Vector3
	var to: Vector3
	var normal: Vector3
	var dir: Vector3
	## Hacia dónde se abre la curva del vuelo (m): llegan de lado y, clavadas, se ven enteras.
	var bend: Vector3
	var length: float = 3.0
	var hand_length: float = 1.0
	var damage: int = 0
	var collider: Object
	var in_crystal: bool = false


class Salvo:
	var hit: SpellHit
	var crystal: MotherCrystal
	var spears: Array[Spear] = []
	var flying: int = 0
	var rod: bool = false
	var ring: bool = false
	var strikes: PackedInt32Array = PackedInt32Array()
	var struck: int = 0
	var finale: int = 0
	var clock: float = 0.0


var _spears: Array[Spear] = []
var _salvos: Array[Salvo] = []
var _delivery: SpellDelivery
var _circles: MagicCircles
var _aim: Callable
var _hand_origin: Callable
var _rng := RandomNumberGenerator.new()


func setup(
	delivery: SpellDelivery, circles: MagicCircles, aim: Callable, hand_origin: Callable
) -> void:
	_delivery = delivery
	_circles = circles
	_aim = aim
	_hand_origin = hand_origin
	top_level = true
	_rng.randomize()
	for i: int in POOL:
		var s := Spear.new()
		s.mesh = SpellModel.ice(&"ice_lance")
		s.mesh.top_level = true
		s.mesh.visible = false
		s.mat = s.mesh.material_override
		s.mat.set_shader_parameter(&"seed", float(i) * 1.37)
		add_child(s.mesh)
		s.trail = SpellTrail.new()
		s.trail.hd = true
		s.trail.visible = false
		s.mesh.add_child(s.trail)
		_spears.append(s)
	set_process(false)


## Lanzas a la vista ahora mismo (tests).
func alive() -> int:
	var n: int = 0
	for s: Spear in _spears:
		n += int(s.state != State.FREE)
	return n


## Lanza `hit` (con su receta y nivel): andanada, pararrayos o, si es un eco, cerco.
func cast(hit: SpellHit, charge: float) -> void:
	var aim: Dictionary = _aim.call()
	hit.position = aim["position"]
	hit.normal = aim["normal"]
	hit.fx_scale = SpellDelivery.grown_fx(hit.fx_scale, hit.level, charge)
	if hit.echo:
		_surround(hit, aim)
		return
	var hand: Vector3 = _hand_origin.call(SpellDelivery.BOTH_HANDS)
	hit.direction = (hit.position - hand).normalized()
	_delivery.runes.on_launch(hit, SpellDelivery.BOTH_HANDS, hand, aim)
	if hit.recipe.lightning_rod:
		_cast_rod(hit, aim)
	else:
		_cast_volley(hit, aim)


func _cast_volley(hit: SpellHit, aim: Dictionary) -> void:
	var v: Salvo = _new_salvo(hit)
	# La chispita de aprendiz (tamaño < 0,6) sigue siendo una lanza lamentable.
	var n: int = hit.recipe.count_at(hit.level) if hit.size >= 0.6 else 1
	n = mini(n, hit.damage)
	var weights := PackedFloat32Array()
	for k: int in n:
		weights.append((1.0 - SHATTER_SHARE) / float(n))
	weights.append(SHATTER_SHARE)
	var parts: PackedInt32Array = SpellRecipe.split_damage(hit.damage, weights)
	v.finale = parts[n]
	var spread: float = lerpf(SPREAD.x, SPREAD.y, SpellRecipe.growth(hit.level)) * _far(hit)
	for k: int in n:
		var s: Spear = _take(v)
		if s == null:
			v.finale += parts[k]
			continue
		# La primera, al centro; las demás se abren a los lados alternando.
		var step: float = ceilf(float(k) * 0.5) * (1.0 if k % 2 == 1 else -1.0)
		var a: float = step * lerpf(0.5, 0.3, float(n) / 9.0)
		s.slot = Vector3(sin(a) * ARC.x, cos(a) * ARC.y, -HAND_DEPTH)
		s.delay = FORM_SEC + STAGGER_SEC * float(k)
		s.length = hit.recipe.size_at(hit.level) * sqrt(hit.size) * _far(hit)
		s.length *= 1.15 if k == 0 else _rng.randf_range(0.75, 1.0)
		s.hand_length = HAND_LENGTH * lerpf(0.9, 1.3, SpellRecipe.growth(hit.level))
		s.damage = parts[k]
		var off := Vector2.ZERO
		if k > 0:
			# Repartidas en girasol: llenan la zona sin pisarse.
			off = Vector2.from_angle(float(k) * 2.4) * spread * sqrt(float(k) / float(n))
		_aim_spear(s, aim, off)
		var open: Vector2 = off.normalized() + Vector2(0.0, 0.45) if k > 0 else Vector2(0.35, 0.9)
		s.bend = _on_screen(open) * BEND.x * _distance(hit)
	_launch_salvo(v)


func _cast_rod(hit: SpellHit, aim: Dictionary) -> void:
	var v: Salvo = _new_salvo(hit)
	v.rod = true
	var n: int = hit.recipe.count_at(hit.level) if hit.size >= 0.6 else 1
	var weights := PackedFloat32Array([ROD_SHARES.x])
	for k: int in n:
		weights.append(ROD_SHARES.y / float(n))
	weights.append(ROD_SHARES.z)
	var parts: PackedInt32Array = SpellRecipe.split_damage(hit.damage, weights)
	v.strikes = parts.slice(1, n + 1)
	v.finale = parts[n + 1]
	var s: Spear = _take(v)
	if s:
		s.slot = Vector3(0.0, 0.5, -HAND_DEPTH)
		s.delay = FORM_SEC
		s.length = hit.recipe.size_at(hit.level) * sqrt(hit.size) * _far(hit)
		s.hand_length = HAND_LENGTH * lerpf(1.3, 2.0, SpellRecipe.growth(hit.level))
		s.damage = parts[0]
		_aim_spear(s, aim, Vector2.ZERO)
		s.bend = _on_screen(Vector2(0.3, 1.0)) * BEND.y * _distance(hit)
	_launch_salvo(v)


## Eco de Hielo: círculos arcanos alrededor del blanco, del lado del mago, y una lanza de cada uno.
func _surround(hit: SpellHit, aim: Dictionary) -> void:
	var v: Salvo = _new_salvo(hit)
	v.ring = true
	var g: float = SpellRecipe.growth(hit.level)
	var n: int = mini(roundi(lerpf(RING_COUNT.x, RING_COUNT.y, g)), maxi(hit.damage, 1))
	var weights := PackedFloat32Array()
	weights.resize(n)
	weights.fill(1.0)
	var parts: PackedInt32Array = SpellRecipe.split_damage(hit.damage, weights)
	var cam: Basis = _delivery.camera.global_basis
	var radius: float = lerpf(RING_RADIUS.x, RING_RADIUS.y, g) * _far(hit)
	var phase: float = _rng.randf() * TAU
	var glow: Color = hit.tier.color_glow
	for k: int in n:
		var s: Spear = _take(v)
		if s == null:
			parts[0] += parts[k] if k > 0 else 0
			continue
		var a: float = phase + TAU * float(k) / float(n)
		var ring: Vector3 = cam.x * cos(a) + cam.y * sin(a)
		s.anchored = true
		s.slot = hit.position + (ring + cam.z * 0.75) * radius
		var floor_y: float = Valley.ground_height(s.slot.x, s.slot.z) + 1.5
		s.slot.y = maxf(s.slot.y, floor_y)
		s.delay = RING_WAIT
		s.length = hit.recipe.size_at(hit.level) * sqrt(hit.size) * _far(hit) * 0.8
		s.hand_length = s.length
		s.damage = parts[k]
		_aim_spear(s, aim, Vector2.from_angle(a) * radius * 0.12)
		var dir: Vector3 = (s.to - s.slot).normalized()
		_circles.stamp(s.slot, dir, s.length * 0.4, glow, Color(1.8, 1.6, 2.4), 0.65, 6.0)
	_launch_salvo(v)


func _distance(hit: SpellHit) -> float:
	return _delivery.camera.global_position.distance_to(hit.position)


## Cuánto se agranda todo por lo lejos que queda el blanco.
func _far(hit: SpellHit) -> float:
	return clampf(_distance(hit) / SEEN_FROM, 0.5, 2.0)


## Un desplazamiento de la pantalla (derecha, arriba) en el mundo.
func _on_screen(off: Vector2) -> Vector3:
	var b: Basis = _delivery.camera.global_basis
	return b.x * off.x + b.y * off.y


## Blanco de `s`: donde se apunta, desplazado `off` m en el plano de la pantalla.
func _aim_spear(s: Spear, aim: Dictionary, off: Vector2) -> void:
	s.to = aim["position"]
	s.normal = aim["normal"]
	s.collider = aim["collider"]
	if off.length_squared() < 0.0001:
		return
	var cam: Camera3D = _delivery.camera
	var at: Vector3 = s.to + cam.global_basis.x * off.x + cam.global_basis.y * off.y
	var eye: Vector3 = cam.global_position
	var q := PhysicsRayQueryParameters3D.create(
		eye, eye + (at - eye).normalized() * SpellCaster.RAY_LENGTH, 1 | (1 << 1)
	)
	var r: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
	# Por el borde del cristal se iría a la montaña de detrás: mejor al centro.
	if r.is_empty() or (r["position"] as Vector3).distance_to(s.to) > off.length() * 3.0 + 6.0:
		return
	s.to = r["position"]
	s.normal = r["normal"]
	s.collider = r["collider"]


func _new_salvo(hit: SpellHit) -> Salvo:
	var v := Salvo.new()
	v.hit = hit
	if _salvos.size() >= SALVOS:
		_drop(_salvos[0])
	_salvos.append(v)
	return v


func _take(v: Salvo) -> Spear:
	for s: Spear in _spears:
		if s.state != State.FREE:
			continue
		s.state = State.FORM
		s.salvo = v
		s.age = 0.0
		s.anchored = false
		s.bend = Vector3.ZERO
		s.in_crystal = false
		s.mat.set_shader_parameter(&"ramp", HdFx.smooth_ramp(v.hit.tier.trail_ramp))
		s.mat.set_shader_parameter(&"dissolve", 0.0)
		s.mat.set_shader_parameter(&"intensity", 1.5 if v.hit.recipe.lightning_rod else 1.15)
		s.mesh.scale = Vector3.ONE * 0.001
		s.mesh.visible = true
		s.trail.set_ramp(v.hit.tier.trail_ramp)
		v.spears.append(s)
		v.flying += 1
		return s
	return null


func _launch_salvo(v: Salvo) -> void:
	if v.spears.is_empty():
		# Sin lanzas libres: el golpe no se pierde.
		_delivery.land(v.hit, (_aim.call() as Dictionary)["collider"])
		_salvos.erase(v)
		return
	set_process(true)


func _process(delta: float) -> void:
	for s: Spear in _spears:
		match s.state:
			State.FORM:
				_form(s, delta)
			State.FLY:
				_fly(s, delta)
			State.GONE:
				s.age += delta
				s.mat.set_shader_parameter(&"dissolve", clampf(s.age / DISSOLVE_SEC, 0.0, 1.0))
				if s.age >= DISSOLVE_SEC:
					_free(s)
	for k: int in range(_salvos.size() - 1, -1, -1):
		_run(_salvos[k], delta)
	if _salvos.is_empty() and alive() == 0:
		set_process(false)


func _form(s: Spear, delta: float) -> void:
	s.age += delta
	var at: Vector3 = s.slot
	if not s.anchored:
		at = _delivery.camera.global_transform * s.slot
	var grow: float = 1.0 - pow(1.0 - clampf(s.age / minf(s.delay, FORM_SEC), 0.0, 1.0), 3.0)
	_pose(s, at, (s.to - at).normalized(), s.hand_length * maxf(grow, 0.01))
	if s.age < s.delay:
		return
	s.state = State.FLY
	s.age = 0.0
	s.from = at
	s.dir = (s.to - at).normalized()
	var speed: float = s.salvo.hit.tier.speed * maxf(s.salvo.hit.speed_mult, 0.5)
	s.flight = maxf(MIN_FLIGHT_SEC, at.distance_to(s.to) / speed)
	s.trail.width = s.length * 0.09
	s.trail.length_sec = 0.2
	s.trail.near_depth = HAND_DEPTH
	s.trail.max_scale = maxf(1.0, s.length / s.hand_length)
	s.trail.start(at)


func _fly(s: Spear, delta: float) -> void:
	s.age += delta
	var k: float = clampf(s.age / s.flight, 0.0, 1.0)
	var size: float = lerpf(s.hand_length, s.length, smoothstep(0.0, 0.7, k))
	# Curva con el punto de control abierto hacia `bend`: la tangente es hacia donde mira.
	var ctrl: Vector3 = s.from.lerp(s.to, 0.6) + s.bend
	var tangent: Vector3 = (ctrl - s.from).lerp(s.to - ctrl, k)
	s.dir = tangent.normalized()
	# Al final, la punta entra: el centro se queda fuera.
	var out: float = size / MODEL_LENGTH * (TIP - BURIED * MODEL_LENGTH)
	var at: Vector3 = s.from.lerp(ctrl, k).lerp(ctrl.lerp(s.to, k), k)
	_pose(s, at - s.dir * out * k, s.dir, size)
	if k >= 1.0:
		_strike(s)


func _pose(s: Spear, at: Vector3, dir: Vector3, length: float) -> void:
	var b: Basis = SpellModel.aim(dir if dir.length_squared() > 0.01 else Vector3.FORWARD)
	s.mesh.global_transform = Transform3D(b.scaled(Vector3.ONE * length / MODEL_LENGTH), at)


## La lanza llega: su parte del golpe y se queda clavada hasta que reviente la andanada.
func _strike(s: Spear) -> void:
	var v: Salvo = s.salvo
	s.trail.stop()
	s.state = State.STUCK
	v.flying -= 1
	v.clock = 0.0
	if s.damage <= 0:
		return
	var sub: SpellHit = v.hit.part(s.damage)
	sub.position = s.to
	sub.normal = s.normal
	sub.direction = s.dir
	# Nueve estallidos a tamaño entero lo taparían todo: el grande es el del final.
	sub.fx_scale = 0.8 if v.rod else 0.5
	s.in_crystal = _delivery.land(sub, s.collider)
	if s.in_crystal:
		v.crystal = (s.collider as Node).get_meta(&"mother_crystal")
	_delivery.shake(0.3 if v.rod else 0.1)


func _run(v: Salvo, delta: float) -> void:
	if v.flying > 0:
		return
	v.clock += delta
	if v.crystal == null or not is_instance_valid(v.crystal):
		# Se clavaron en la hierba o en un bicho: se deshacen sin más.
		if v.clock >= SHATTER_WAIT:
			_drop(v)
		return
	if v.ring:
		if v.clock >= 0.12:
			_shatter(v, 3)
		return
	if not v.rod:
		if v.clock >= SHATTER_WAIT:
			_finale(v)
			_shatter(v, 5)
		return
	while v.struck < v.strikes.size():
		if v.clock < STRIKE_WAIT + STRIKE_EVERY * float(v.struck):
			return
		_bolt(v)
	if v.clock >= STRIKE_WAIT + STRIKE_EVERY * float(v.struck) + 0.12:
		_discharge(v)
		_finale(v)
		_shatter(v, 1)


## Un rayo cae en la lanza desde un punto del cielo (cada uno, de otro lado) y la hunde.
func _bolt(v: Salvo) -> void:
	var s: Spear = v.spears[0]
	var k: int = v.struck
	v.struck += 1
	var g: float = SpellRecipe.growth(v.hit.level)
	var tail: Vector3 = s.mesh.global_position - s.dir * s.length * 0.35
	var a: float = float(k) * 2.4 + 0.6
	var sky: Vector3 = tail + Vector3(cos(a) * 34.0, BOLT_HEIGHT, sin(a) * 34.0 + 12.0)
	var col: Color = v.hit.recipe.circle_hot
	var width: float = lerpf(0.4, 1.1, g) * _far(v.hit)
	v.crystal.draw_bolt(sky, tail, width * 2.2, v.hit.recipe.circle_color * 0.6, 0.2)
	v.crystal.draw_bolt(sky, tail, width, col, 0.26)
	_web(v, 2 + roundi(2.0 * g), 0.35 + 0.65 * float(k + 1) / float(v.strikes.size()))
	s.mat.set_shader_parameter(&"intensity", 1.5 + 1.4 * float(k + 1) / float(v.strikes.size()))
	s.mesh.global_position += s.dir * s.length * 0.25 / float(v.strikes.size())
	if v.strikes[k] > 0:
		var sub: SpellHit = _resurfaced(v, v.strikes[k])
		sub.fx_scale = 0.55
		v.crystal.receive_hit(sub)
	_delivery.shake(0.16 + 0.12 * g)


## Rayos de la lanza a la cara del cristal, hasta `reach` (0..1) del alcance de su nivel.
func _web(v: Salvo, count: int, reach: float) -> void:
	var cam: Camera3D = _delivery.camera
	var g: float = SpellRecipe.growth(v.hit.level)
	var radius: float = lerpf(WEB_REACH.x, WEB_REACH.y, g) * reach * _far(v.hit)
	var eye: Vector3 = cam.global_position
	var root: Vector3 = v.hit.position + (eye - v.hit.position).normalized() * 0.6
	for i: int in count:
		var off: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * radius
		off *= _rng.randf_range(0.6, 1.0)
		var at: Vector3 = v.hit.position + cam.global_basis.x * off.x + cam.global_basis.y * off.y
		var q := PhysicsRayQueryParameters3D.create(eye, eye + (at - eye) * 1.6, 1 << 1)
		var r: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
		if r.is_empty():
			continue
		var p: Vector3 = r["position"]
		var col: Color = v.hit.recipe.circle_color
		v.crystal.draw_bolt(root, p, 0.16 + 0.24 * g, col, 0.35)


func _discharge(v: Salvo) -> void:
	_web(v, 6 + roundi(12.0 * SpellRecipe.growth(v.hit.level)), 1.0)
	v.crystal.flash(0.35)


## El golpe de verdad: el que congela el tiempo y dispara la toma de cine.
func _finale(v: Salvo) -> void:
	if v.finale <= 0:
		return
	var sub: SpellHit = _resurfaced(v, v.finale)
	sub.minor = v.hit.minor
	sub.resonant = v.hit.resonant
	sub.rune_bounces = v.hit.rune_bounces
	# El rebote es una fracción de este golpe: que siga saliendo del hechizo entero.
	sub.rune_bounce_frac = v.hit.rune_bounce_frac * float(v.hit.damage) / float(v.finale)
	v.crystal.receive_hit(sub)


## Una parte del golpe donde esté ahora la cara: las anteriores ya la han hundido.
func _resurfaced(v: Salvo, damage: int) -> SpellHit:
	var sub: SpellHit = v.hit.part(damage)
	var dir: Vector3 = v.hit.direction
	var from: Vector3 = v.hit.position - dir * 6.0
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 40.0, 1 << 1)
	var r: Dictionary = v.crystal.get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		sub.position = r["position"]
		sub.normal = r["normal"]
	return sub


## Las lanzas revientan (`bursts` como mucho con su propio estallido).
func _shatter(v: Salvo, bursts: int) -> void:
	for k: int in v.spears.size():
		var s: Spear = v.spears[k]
		if k < bursts and s.in_crystal:
			var at: Vector3 = s.mesh.global_position
			v.crystal.burst(at, -s.dir, v.hit.tier, s.length * 0.12, ImpactStyle.ICE)
	_drop(v)


func _drop(v: Salvo) -> void:
	for s: Spear in v.spears:
		s.state = State.GONE
		s.age = 0.0
		s.trail.stop()
	_salvos.erase(v)


func _free(s: Spear) -> void:
	s.state = State.FREE
	s.salvo = null
	s.collider = null
	s.mesh.visible = false


## Pantalla de carga: una lanza en `at` compila su material.
func warm_up(at: Vector3) -> void:
	var s: Spear = _spears[0]
	_pose(s, at, Vector3.FORWARD, 0.5)
	s.mesh.visible = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if s.state == State.FREE:
				s.mesh.visible = false
	)
