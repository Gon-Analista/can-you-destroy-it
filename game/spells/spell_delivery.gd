class_name SpellDelivery
extends Node
## Cómo llega cada hechizo al cristal (ver SpellRecipe.Delivery), separado de SpellCaster: los
## pools de proyectiles, el proyectil desde las manos, lo que cae del cielo (Meteoro, Trueno,
## Glaciar), la lluvia, el haz de Plasma, la onda del Terremoto, el pozo de Gravedad, las losas del
## Magnetismo y las triples
## del báculo (la Tormenta Elemental y la Supernova). El lanzador decide qué y cuánto; esto, por
## dónde y cómo. Lo que sale de las manos lleva además las runas inscritas (RuneCaster).

const FIZZLE_SFX: AudioStream = preload("res://audio/sfx/sfx_spark_fizzle_01.ogg")
const PROJECTILE_POOL: int = 24
const COMBO_PROJECTILE_POOL: int = 6
## La nube de la Tormenta: metros por delante de la cara del cristal y cuánto sube sobre el
## blanco por metro de distancia al mago (con un mínimo).
const STORM_FRONT: float = 4.0
const STORM_RISE: float = 0.3
const STORM_MIN_RISE: float = 7.0
## Inclinación de la lluvia de las triples (m de lado por m de altura).
const RAIN_SLANT: float = 0.3
## Lado que usan las señales y las manos para el hechizo combinado.
const BOTH_HANDS: int = 2
## Velocidad de vuelo de lo que sale de las manos (x la de su `SpellTier`) sin cargar y con la
## carga completa: cuanto más cargado, más disparado sale (la Bola de Fuego iba lenta). Las
## lanzas ya eran rápidas; el peñasco del Terremoto rueda pesado (casi a su paso: si no, no se ve).
const FRONT_SPEED := Vector2(1.6, 3.4)
const LANCE_SPEED := Vector2(1.2, 2.2)
const GROUND_SPEED := Vector2(0.9, 1.2)
## Metros por delante del mago a los que brota el peñasco del Terremoto.
const GROUND_AHEAD: float = 6.0

var camera: Camera3D
## Proyectiles de los disparos sueltos (y de la lluvia y el granizo) y de los combinados.
var projectiles: Array[SparkProjectile] = []
var combo_projectiles: Array[SparkProjectile] = []
## Lado por el que entra el próximo hechizo del cielo (se alterna en cada lanzamiento).
var sky_side: float = 1.0
## Las runas de la Mesa de Runas (multidisparo, rebote, perforación, eco, cosecha).
var runes: RuneCaster
var _circles: MagicCircles
var _aim: Callable
var _hand_origin: Callable
var _gravity: GravityWell
var _storm: ElementalStorm
var _nova: Supernova
var _magnet: MagnetSlam
var _orbital: OrbitalBeam
var _spears: IceSpears
var _plasma: PlasmaBeam
var _sand: SandTwister
var _rng := RandomNumberGenerator.new()


## `aim` y `hand_origin` son del lanzador: apuntar por el centro de la pantalla y el punto de la
## pantalla de cada mano (o de las dos juntas).
func setup(cam: Camera3D, circles: MagicCircles, aim: Callable, hand_origin: Callable) -> void:
	camera = cam
	_circles = circles
	_aim = aim
	_hand_origin = hand_origin
	_rng.randomize()
	for i: int in PROJECTILE_POOL:
		projectiles.append(make_projectile("Spark%d" % i))
	for i: int in COMBO_PROJECTILE_POOL:
		combo_projectiles.append(make_projectile("Combo%d" % i))
	_gravity = GravityWell.new()
	_gravity.name = "GravityWell"
	add_child(_gravity)
	_storm = ElementalStorm.new()
	_storm.name = "ElementalStorm"
	add_child(_storm)
	_storm.setup(self, _circles)
	_orbital = OrbitalBeam.new()
	_orbital.name = "OrbitalBeam"
	add_child(_orbital)
	_nova = Supernova.new()
	_nova.name = "Supernova"
	add_child(_nova)
	_nova.circles = _circles
	_magnet = MagnetSlam.new()
	_magnet.name = "MagnetSlam"
	add_child(_magnet)
	runes = RuneCaster.new()
	runes.name = "Runes"
	add_child(runes)
	runes.setup(self, _hand_origin)
	_spears = IceSpears.new()
	_spears.name = "IceSpears"
	add_child(_spears)
	_spears.setup(self, _circles, _aim, _hand_origin)
	_plasma = PlasmaBeam.new()
	_plasma.name = "PlasmaBeam"
	add_child(_plasma)
	_plasma.setup(self, _aim, _hand_origin)
	_sand = SandTwister.new()
	_sand.name = "SandTwister"
	add_child(_sand)
	_sand.setup(self, _aim)


func make_projectile(node_name: String) -> SparkProjectile:
	var p := SparkProjectile.new()
	p.name = node_name
	p.top_level = true
	p.arrived.connect(_on_projectile_arrived)
	add_child(p)
	return p


static func free_projectile(pool: Array[SparkProjectile]) -> SparkProjectile:
	for p: SparkProjectile in pool:
		if not p.active:
			return p
	return null


## La Tormenta Elemental activa (o null), para la mira y los tests.
func storm() -> ElementalStorm:
	return _storm


func crystal() -> MotherCrystal:
	return get_tree().get_first_node_in_group(&"mother_crystal") as MotherCrystal


## Apunta por el centro de la pantalla y lanza el proyectil desde la mano `side`.
func launch(projectile: SparkProjectile, hit: SpellHit, side: int) -> void:
	var result: Dictionary = _aim.call()
	var target: Vector3 = result["position"]
	hit.normal = result["normal"]
	hit.position = target
	var origin: Vector3 = _hand_origin.call(side)
	hit.direction = (target - origin).normalized()
	var collider: Object = result["collider"]
	projectile.launch(origin, target, hit, collider)
	runes.on_launch(hit, side, origin, result)


## Cada combinación llega al cristal a su manera (ver SpellRecipe.Delivery).
func deliver(recipe: SpellRecipe, hit: SpellHit, charge: float) -> void:
	match recipe.delivery:
		SpellRecipe.Delivery.SKY:
			deliver_sky(recipe, hit, charge)
		SpellRecipe.Delivery.RAIN:
			_deliver_rain(recipe, hit)
		SpellRecipe.Delivery.BEAM:
			_plasma.start(hit, charge)
		SpellRecipe.Delivery.TWISTER:
			_sand.start(hit, charge)
		SpellRecipe.Delivery.GROUND:
			hit.speed_mult = _speed_for(GROUND_SPEED, charge)
			_deliver_ground(hit, charge)
		SpellRecipe.Delivery.GRAVITY:
			# El pozo se abre delante del mago, algo por encima de la mirada.
			var flat: Vector3 = -camera.global_basis.z
			flat.y = 0.0
			flat = flat.normalized() if flat.length() > 0.1 else Vector3.FORWARD
			var center: Vector3 = camera.global_position + flat * 6.0 + Vector3.UP * 0.6
			var target: MotherCrystal = crystal()
			if target:
				var looked: Vector3 = _aim.call()["position"]
				center = target.well_center(center, looked)
			_gravity.open(center, (camera.global_position - center).normalized(), recipe, _circles)
			shake(0.3)
		SpellRecipe.Delivery.STORM:
			var aim: Dictionary = _aim.call()
			var target: Vector3 = aim["position"]
			# La nube se queda delante de la cara del cristal y algo por encima del blanco, a una
			# altura que crece con la distancia: así se ve desde donde se lanzó, sobre la mira.
			var back: Vector3 = camera.global_position - target
			back.y = 0.0
			var dist: float = back.length()
			back = back / dist if dist > 0.1 else Vector3.BACK
			var cloud: Vector3 = (
				target + back * STORM_FRONT + Vector3.UP * maxf(STORM_MIN_RISE, dist * STORM_RISE)
			)
			var normal: Vector3 = aim["normal"]
			var hand: Vector3 = _hand_origin.call(BOTH_HANDS)
			var collider: Object = aim["collider"]
			_storm.start(recipe, hit, cloud, target, normal, hand, collider)
			shake(0.45)
		_:
			if recipe.grow_count.y > 0:
				hit.speed_mult = _speed_for(LANCE_SPEED, charge)
				_spears.cast(hit, charge)
				return
			var projectile: SparkProjectile = free_projectile(combo_projectiles)
			if projectile:
				# Misma carga que el orbe entre las manos (ver WizardHands): sale sin cambiar
				# de tamaño.
				projectile.orb_charge = lerpf(0.15, 1.0, charge)
				var lance: bool = recipe.delivery == SpellRecipe.Delivery.LANCE
				hit.speed_mult = _speed_for(LANCE_SPEED if lance else FRONT_SPEED, charge)
				launch(projectile, hit, BOTH_HANDS)


## Meteoro, Trueno, Glaciar: cae a plomo desde lo alto sobre el punto que miras (o sobre lo que
## haya encima, ver SkyPath). `aim` (opcional): otro blanco, como el de un eco.
func deliver_sky(
	recipe: SpellRecipe, hit: SpellHit, charge: float, aim: Dictionary = {}
) -> Vector3:
	if aim.is_empty():
		aim = _aim.call()
	var aim_at: Vector3 = aim["position"]
	var aim_normal: Vector3 = aim["normal"]
	var land: Dictionary = sky_landing(recipe, aim_at, aim_normal)
	var target: Vector3 = land["position"]
	var origin: Vector3 = SkyPath.origin(target, recipe.sky_height)
	hit.position = target
	hit.normal = land["normal"]
	hit.direction = Vector3.DOWN
	var collider: Object = land["collider"] if land["collider"] else aim["collider"]
	var projectile: SparkProjectile = free_projectile(combo_projectiles)
	if projectile:
		projectile.orb_charge = lerpf(0.4, 1.0, charge)
		projectile.launch(origin, target, hit, collider)
		# Lo que cae del cielo (no el Trueno, que es instantáneo): el valle se calla y toma aire
		# justo antes del golpe.
		if not hit.warmup and hit.by_player and recipe.fall_sec >= 0.3:
			AudioDirector.hush_before(projectile.flight_time(), AudioDirector.heaviness(hit))
	var c: MotherCrystal = crystal()
	if recipe.orbital:
		# Cañón Orbital: láser de puntería y, al llegar el golpe, el haz enorme.
		_orbital.fire(target, recipe.circle_color, recipe.circle_hot, hit.fx_scale, recipe.fall_sec)
	elif c and recipe.fall_sec < 0.3:
		# El Trueno: el rayo baja ya, del cielo al blanco (violeta si es un eco).
		var col: Color = recipe.circle_hot if hit.tier == recipe.tier else hit.tier.color_glow * 1.8
		c.sky_bolt(origin, target, col, hit.fx_scale)
	return origin


## Dónde aterriza un hechizo del cielo que cae a plomo sobre `target` (ver SkyPath.landing): sus
## círculos se apilan en la columna de encima.
func sky_landing(recipe: SpellRecipe, target: Vector3, normal: Vector3) -> Dictionary:
	return SkyPath.landing(
		camera.get_world_3d().direct_space_state, target, normal, recipe.sky_height
	)


## Lluvia (de Estalactitas, de Estrellas): cae escalonada del cielo sobre una zona alrededor
## del blanco.
func _deliver_rain(recipe: SpellRecipe, hit: SpellHit) -> void:
	var aim: Dictionary = _aim.call()
	var center: Vector3 = aim["position"]
	var n: int = maxi(recipe.rain_count, 1)
	var each: int = maxi(1, roundi(float(hit.damage) / float(n)))
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var element: StringName = recipe.strike_element if recipe.strike_element != &"" else &"frost"
	# Las estalactitas caen a plomo; lo de las triples (estrellas fugaces), en diagonal.
	var slant := Vector3.ZERO
	if recipe.is_triple():
		var side: Vector3 = camera.global_basis.x
		side.y = 0.0
		slant = side.normalized() * sky_side * recipe.sky_height * RAIN_SLANT
	for i: int in n:
		var a: float = _rng.randf() * TAU
		var rr: float = sqrt(_rng.randf()) * recipe.rain_radius * hit.size
		var ground: Vector3 = center + Vector3(cos(a), 0.0, sin(a)) * rr
		var sky: Vector3 = ground + Vector3.UP * recipe.sky_height + slant
		var end: Vector3 = ground + (ground - sky).normalized() * 30.0
		var q := PhysicsRayQueryParameters3D.create(sky, end, 1 | (1 << 1))
		var r: Dictionary = space.intersect_ray(q)
		if r.is_empty():
			continue
		var sub := SpellHit.new()
		sub.tier = recipe.tier
		sub.recipe = recipe
		sub.element = element
		sub.damage = each
		sub.minor = i > 0
		sub.size = hit.size
		sub.level = hit.level
		sub.fx_scale = hit.fx_scale
		sub.resonant = hit.resonant and i == 0
		sub.position = r["position"]
		sub.normal = r["normal"]
		sub.direction = (sub.position - sky).normalized()
		var delay: float = 0.08 * i + _rng.randf() * 0.05
		get_tree().create_timer(delay).timeout.connect(
			func() -> void:
				var p: SparkProjectile = free_projectile(projectiles)
				if p:
					var collider: Object = r["collider"]
					p.launch(sky, sub.position, sub, collider)
		)


## Terremoto: la onda sale de tus pies, corre por el suelo y revienta la base del cristal en la
## dirección en la que miras.
func _deliver_ground(hit: SpellHit, charge: float) -> void:
	var feet: Vector3 = camera.global_position - Vector3(0, 1.45, 0)
	var flat: Vector3 = -camera.global_basis.z
	flat.y = 0.0
	flat = flat.normalized()
	var from: Vector3 = feet + flat * 1.0 + Vector3.UP * 0.4
	var c: MotherCrystal = crystal()
	var r: Dictionary = c.ground_target(camera) if c else {}
	if r.is_empty():
		var q := PhysicsRayQueryParameters3D.create(from, from + flat * 120.0, 1 << 1)
		r = camera.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		AudioDirector.play_sfx(FIZZLE_SFX, -6.0)
		return
	hit.position = r["position"]
	hit.normal = r["normal"]
	hit.direction = flat
	# El peñasco brota unos metros por delante (pegado a la cámara taparía la pantalla).
	var ahead: float = minf(GROUND_AHEAD, from.distance_to(hit.position) * 0.4)
	var projectile: SparkProjectile = free_projectile(combo_projectiles)
	if projectile:
		projectile.orb_charge = lerpf(0.4, 1.0, charge)
		var collider: Object = r["collider"]
		projectile.launch(from + flat * ahead, hit.position, hit, collider)
	shake(0.5)


## Lo que se ve de un hechizo de nivel `level` soltado con carga `charge` (`SpellHit.fx_scale`):
## crece con el nivel aunque cargarlo apenas premie el daño (los de toque no crecían nada).
static func grown_fx(fx_scale: float, level: int, charge: float) -> float:
	return maxf(fx_scale, 1.0 + 0.9 * SpellRecipe.growth(level) * clampf(charge, 0.3, 1.0))


## Multiplicador de velocidad para la carga `charge` (0..1) entre `range.x` y `range.y`.
static func _speed_for(range_xy: Vector2, charge: float) -> float:
	return lerpf(range_xy.x, range_xy.y, clampf(charge, 0.0, 1.0))


func shake(amount: float) -> void:
	if camera is CameraRig:
		(camera as CameraRig).add_trauma(amount)


func _on_projectile_arrived(projectile: SparkProjectile) -> void:
	land(projectile.hit, projectile.target_collider)


## El golpe `hit` llega a `collider`: un bicho, el cristal o la hierba. True si dio en el cristal.
func land(hit: SpellHit, collider: Object) -> bool:
	if hit.warmup or CritterHerd.intercept(hit, collider):
		return false
	if collider is Node and (collider as Node).has_meta(&"mother_crystal"):
		var c: MotherCrystal = (collider as Node).get_meta(&"mother_crystal")
		var r: SpellRecipe = hit.recipe
		if r and r.delivery == SpellRecipe.Delivery.NOVA and not hit.minor:
			# La estrella no estalla al llegar: se contrae y luego revienta (ver Supernova).
			_nova.ignite(hit, c, camera)
			return true
		if r and r.delivery == SpellRecipe.Delivery.MAGNET and not hit.minor:
			# La carga imanta el cristal: le arranca losas y se las devuelve (ver MagnetSlam).
			_magnet.grip(hit, c, camera)
			return true
		c.receive_hit(hit)
		if r and r.delivery == SpellRecipe.Delivery.RESONANCE:
			c.resonance_pulse(hit)
		return true
	if hit.recipe and hit.recipe.delivery == SpellRecipe.Delivery.STORM:
		_storm.ground_impact(hit)
	else:
		AudioDirector.play_sfx(FIZZLE_SFX, -6.0)
		Events.spell_fizzled.emit(hit.position)
		# Un combinado en la hierba no daña, pero el valle sí se entera.
		WorldReactions.ground_hit(hit)
	return false


## Pantalla de carga: lanza un proyectil de cada aspecto distinto (niveles de cada elemento y
## combinaciones) hacia `target` sin efecto de juego, para compilar shaders y partículas.
func warm_up(target: Vector3, elements: Array[ElementDef], recipes: Array[SpellRecipe]) -> void:
	var from: Vector3 = camera.global_position + camera.global_basis * Vector3(0.0, -0.3, -1.5)
	var seen: Array[SpellVisualDef] = []
	var k: int = 0
	for p: SparkProjectile in combo_projectiles:
		p.prepare_combo()
	for el: ElementDef in elements:
		for tier: SpellTier in el.tiers:
			if seen.has(tier.visual) or k >= projectiles.size():
				continue
			seen.append(tier.visual)
			k += int(_warm(projectiles[k], from, target, tier, null))
	var j: int = 0
	for r: SpellRecipe in recipes:
		if r.is_reaction or r.tier == null:
			continue
		if j < combo_projectiles.size():
			j += int(_warm(combo_projectiles[j], from, target, r.tier, r))
		elif k < projectiles.size():
			k += int(_warm(projectiles[k], from, target, r.tier, r))
	_circles.charging(1.0, 2, from, target, Color.ORANGE, Color.WHITE)
	_circles.release()
	_storm.warm_up(target)
	_nova.warm_up(target, camera)
	_magnet.warm_up(target)
	_spears.warm_up(target)
	_plasma.warm_up(from, target)
	_sand.warm_up(target)
	runes.warm_up(target)


func _warm(
	p: SparkProjectile, from: Vector3, target: Vector3, tier: SpellTier, recipe: SpellRecipe
) -> bool:
	var hit := SpellHit.new()
	hit.tier = tier
	hit.recipe = recipe
	hit.warmup = true
	hit.position = target
	hit.normal = Vector3.BACK
	p.launch(from, target, hit, null)
	return true
