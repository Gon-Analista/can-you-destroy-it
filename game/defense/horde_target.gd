class_name HordeTarget
extends MotherCrystal
## El blanco de los hechizos en el modo de defensa. Todo lo que lanza el mago (proyectiles, lluvias,
## haces, Artes, runas) sabe hablar con el `MotherCrystal`; aquí ocupa su sitio y reparte cada golpe
## entre la horda: el suelo, las murallas y los propios bichos llevan la marca `mother_crystal`
## apuntando aquí. No hay cristal que excavar: `receive_hit` busca a quién pilla el golpe, le quita
## vida, lo quema, lo frena, lo aturde o lo empuja según el elemento, y pone los mismos estallidos,
## sonidos, pausas y racha que en el valle.

## Todo lo que da en el blanco pasa por aquí (la campana escucha).
signal struck(hit: SpellHit)

## Media anchura (m) de la onda del Terremoto.
const CORRIDOR_HALF: float = 2.2
const FIZZLE: AudioStream = preload("res://audio/sfx/sfx_spark_fizzle_01.ogg")
const BOLT_COLOR := Color(1.8, 1.7, 0.9)
## Tamaño de los impactos respecto al que tienen contra el cristal.
const FX_SINGLE: float = 0.5
const FX_COMBO: float = 0.7
## Gravedad: hasta dónde atrae (m), a qué velocidad y cuánto duele al cerrarse (golpes de mano).
const WELL_R: float = 11.0
const WELL_SPEED: float = 9.0
const WELL_POWER: float = 5.0

var horde: Horde
var config: DefenseConfig
## Daño que se ha llevado la horda hoy (para el parte y los tests).
var dealt: float = 0.0

var _echo_left: int = 0
var _well := Vector3.ZERO
var _well_t: float = 0.0
## A quién le tocó el último golpe de Arte que iba a caer en vacío.
var _guided: int = 0


## El "volumen" del cristal cuando no hay cristal: sólido es la horda y lo que hay bajo tierra.
class Ground:
	extends CrystalVolume
	var target: HordeTarget

	func is_solid(p: Vector3) -> bool:
		if p.y < Valley.ground_height(p.x, p.z) + 0.2:
			return true
		return target.horde != null and target.horde.nearest(p, 1.6) != null

	func layer_at(_p: Vector3) -> int:
		return 0

	func normal_at(_p: Vector3) -> Vector3:
		return Vector3.UP


func setup(p_horde: Horde, p_config: DefenseConfig) -> void:
	horde = p_horde
	config = p_config


func _ready() -> void:
	add_to_group(&"mother_crystal")
	_rng.randomize()
	_streak = StreakTracker.new(GameState.BALANCE.streak_window_sec)
	var ground := Ground.new()
	ground.target = self
	volume = ground
	_fx = ImpactFx.new()
	_fx.name = "ImpactFx"
	add_child(_fx)
	_hd_fx = HdImpact.new()
	_hd_fx.name = "HdImpact"
	add_child(_hd_fx)
	_arcs = CrystalArcs.new()
	_arcs.name = "Arcs"
	add_child(_arcs)
	# Aquí no se recogen fragmentos, pero las Artes y los golpes grandes lanzan trozos de los suyos.
	_shards = ShardPool.new()
	_shards.name = "ShardPool"
	_shards.pool_size = 4
	add_child(_shards)
	_shards.set_layer_palettes(GameState.LAYERS)
	_accent_player = AudioStreamPlayer.new()
	_accent_player.bus = &"SFX"
	add_child(_accent_player)


func _exit_tree() -> void:
	# Los dos que `MotherCrystal` crea al nacer y aquí no hacen falta.
	_facets.free()
	_aftershocks.free()


func _process(delta: float) -> void:
	_now += delta
	if _well_t > 0.0:
		_tick_well(delta)
	if _streak.expire(_now):
		Events.streak_broken.emit(_streak.streak)


func _unhandled_input(_event: InputEvent) -> void:
	pass


# --- El golpe -------------------------------------------------------------------------------


func receive_hit(hit: SpellHit) -> void:
	if hit.warmup:
		return
	struck.emit(hit)
	if hit.damage <= 0:
		_fx.play(hit.position, hit.normal, hit.tier, false, 0.25)
		AudioDirector.play_sfx(FIZZLE, -14.0, 1.4)
		return
	hit.streak = _streak.register_hit(_now) if hit.by_player else 0
	var dreamt: float = horde.run.dream(&"power") * config.mage_power
	if hit.recipe != null:
		dreamt *= horde.run.dream(&"combo")
	hit.damage = maxi(1, roundi(float(hit.damage) * dreamt))
	var full: int = hit.damage
	var radius: float = reach_of(hit)
	var flavor: Critter.Flavor = horde.flavor_of(hit)
	var caught: Array[Foe] = horde.foes_near(hit.position, radius)
	if _is_quake(hit):
		_corridor(hit, caught)
	if hit.recipe == null and caught.size() > 1:
		# Un golpe suelto es para uno: el que tiene más encima.
		caught.resize(1)
	var first: bool = true
	var ward_hits: float = 1.0 if hit.recipe == null or hit.minor else config.ward_combo_hits
	for foe: Foe in caught:
		var d: float = maxf(0.0, foe.center().distance_to(hit.position) - foe.body_radius())
		var k: float = (
			1.0 if first else lerpf(1.0, config.edge_damage, clampf(d / radius, 0.0, 1.0))
		)
		var push: Vector3 = foe.global_position - hit.position
		if hit.recipe == null or push.length_squared() < 0.04:
			push = hit.direction
		var shielded: bool = foe.ward.is_up()
		var element: StringName = FoeWard.key_of(hit, foe.ward.element) if shielded else hit.element
		var got: int = foe.hurt(
			float(full) * k, flavor, element, hit.by_player, push, false, ward_hits
		)
		dealt += got
		if shielded and foe.ward.is_up():
			# Lo ha parado el escudo: ni número ni castigo.
			if first:
				var cracked: bool = element == foe.ward.element
				hit.ward = SpellHit.Ward.CRACKED if cracked else SpellHit.Ward.BOUNCED
			first = false
			continue
		_afflict(foe, hit, float(full) * k, push)
		if first:
			hit.damage = maxi(got, 1)
		elif got > 0:
			Events.crystal_burned.emit(got, foe.center() + Vector3.UP * 0.4)
		first = false
	if not caught.is_empty():
		_chain(hit, full, caught)
		if hit.element == &"arcane" and hit.recipe == null and not hit.echo:
			_echo(caught[0], full)
	_show(hit, caught.is_empty())
	horde.frighten(hit.position, radius)


## Hasta dónde llega un golpe: el suelto, casi a quemarropa; los combinados, su estallido.
func reach_of(hit: SpellHit) -> float:
	if hit.recipe == null:
		return config.point_radius * maxf(1.0, sqrt(hit.size))
	var r: float = horde.blast_radius(hit) * config.blast_scale
	match hit.recipe.delivery:
		SpellRecipe.Delivery.BEAM, SpellRecipe.Delivery.LANCE:
			r = maxf(r, 1.8)
		SpellRecipe.Delivery.RAIN:
			r = maxf(r, 2.0)
		_:
			r = maxf(r, 2.6)
	return r


func _is_quake(hit: SpellHit) -> bool:
	return hit.recipe != null and hit.recipe.delivery == SpellRecipe.Delivery.GROUND


## Terremoto: la onda corre por el suelo desde el mago; pilla a todos los del camino.
func _corridor(hit: SpellHit, caught: Array[Foe]) -> void:
	var from: Vector3 = horde.player_position()
	var a := Vector2(from.x, from.z)
	var ab: Vector2 = Vector2(hit.position.x, hit.position.z) - a
	if ab.length_squared() < 1.0:
		return
	for foe: Foe in horde.standing():
		if foe.flying() or caught.has(foe):
			continue
		var p := Vector2(foe.global_position.x, foe.global_position.z)
		var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if p.distance_to(a + ab * t) < CORRIDOR_HALF + foe.body_radius():
			caught.append(foe)


## Lo que deja cada elemento: el fuego quema, la Escarcha frena (y con combinado, congela), el
## Rayo y la Tierra aturden, el Viento empuja.
func _afflict(foe: Foe, hit: SpellHit, amount: float, push: Vector3) -> void:
	if not foe.is_alive():
		return
	var combo: bool = hit.recipe != null
	var hold: float = horde.run.dream(&"chill")
	match hit.element:
		&"spark":
			if combo:
				foe.burn(
					amount * config.burn_share * horde.run.dream(&"burn") / config.burn_sec,
					config.burn_sec
				)
		&"frost":
			foe.chill(config.chill_slow, config.chill_sec * hold * (1.6 if combo else 1.0))
			if combo and not hit.minor:
				foe.freeze(config.freeze_sec * hold)
		&"bolt":
			if combo or _rng.randf() < 0.25:
				foe.stun(config.stun_sec)
		&"earth":
			foe.stun(config.stun_sec * (1.5 if combo else 0.6))
		&"wind":
			var away := Vector3(push.x, 0.0, push.z).normalized()
			foe.shove(away * config.gust_push * (1.8 if combo else 1.0))


## Rayo: salta a los de al lado.
func _chain(hit: SpellHit, full: int, caught: Array[Foe]) -> void:
	var jumps: int = 0
	if hit.recipe:
		jumps = mini(hit.recipe.chain_count, config.bolt_jumps + 2)
	elif hit.element_def:
		jumps = mini(hit.element_def.chain_count, config.bolt_jumps)
	if jumps <= 0:
		return
	var col: Color = hit.tier.color_glow * 1.8 if hit.tier else BOLT_COLOR
	shock_chain(caught[caught.size() - 1], jumps, float(full) * config.bolt_share, col, caught)


## Una descarga que salta de `from` a `jumps` más (también la usa la torreta de Trueno).
func shock_chain(
	from: Foe, jumps: int, damage: float, col: Color, seen: Array[Foe], castle: bool = false
) -> void:
	var at: Vector3 = from.center()
	for k: int in jumps:
		var next: Foe = null
		var best: float = config.bolt_reach
		for foe: Foe in horde.standing():
			var d: float = foe.center().distance_to(at)
			if d < best and not seen.has(foe):
				best = d
				next = foe
		if next == null:
			return
		seen.append(next)
		draw_bolt(at, next.center(), 0.1, col, 0.3)
		at = next.center()
		var got: int = next.hurt(damage, Critter.Flavor.BOLT, &"bolt", true, Vector3.UP, castle)
		dealt += got
		if got > 0:
			Events.crystal_burned.emit(got, at + Vector3.UP * 0.4)


## Arcano: un eco vuelve a golpear al mismo.
func _echo(foe: Foe, full: int) -> void:
	if _echo_left > 12:
		return
	_echo_left += 1
	get_tree().create_timer(0.25).timeout.connect(_echo_lands.bind(foe, foe.life_id, full))


func _echo_lands(foe: Foe, life: int, full: int) -> void:
	_echo_left -= 1
	if not foe.is_alive() or foe.life_id != life:
		return
	var got: int = foe.hurt(
		float(full) * config.arcane_share, Critter.Flavor.ARCANE, &"arcane", true, Vector3.UP
	)
	dealt += got
	_arcs.strike(foe.center(), Vector3.UP, 0.5, ARC_COLORS[1])
	if got > 0:
		Events.crystal_burned.emit(got, foe.center() + Vector3.UP * 0.4)


# --- Lo que se ve y se oye ------------------------------------------------------------------


func _show(hit: SpellHit, missed: bool) -> void:
	# Más pequeños que contra el cristal: aquí taparían al bicho.
	var size: float = hit.size * hit.fx_scale * (FX_COMBO if hit.recipe else FX_SINGLE)
	_fx.play(hit.position, hit.normal, hit.tier, hit.resonant, size)
	if hit.resonant or hit.recipe != null or _now - _last_hd >= 0.12:
		_last_hd = _now
		_hd_fx.play_hit(hit, hit.tier, size)
	if hit.recipe and hit.recipe.delivery == SpellRecipe.Delivery.SKY:
		_hd_fx.play(hit.position, hit.normal, hit.tier, false, true, size * 1.6)
		_arcs.storm(hit.position, 14.0, 6.0, hit.recipe.circle_color * 1.2)
	_sound(hit)
	if missed and hit.recipe == null:
		# Al suelo: se oye y se ve, pero ni número ni pausa.
		Events.spell_fizzled.emit(hit.position)
		WorldReactions.ground_hit(hit)
		return
	if not hit.minor and hit.by_player and not missed:
		if hit.resonant:
			HitStop.trigger(get_tree(), 0.09)
			play_accent(RESONANT_SFX, 1.0, -3.0)
		elif hit.recipe:
			HitStop.trigger(get_tree(), minf(ImpactStyle.combo_stop_sec(hit), 0.09))
		elif hit.tier.damage >= 3:
			HitStop.trigger(get_tree(), minf(ImpactStyle.stop_sec(hit), 0.04))
	if hit.by_player:
		var balance: BalanceConfig = GameState.BALANCE
		if balance.streak_milestones.has(hit.streak):
			play_accent(STREAK_SFX, 1.0, -5.0)
			Events.streak_milestone.emit(hit.streak)
		Events.streak_changed.emit(hit.streak)
	if missed:
		WorldReactions.ground_hit(hit)
	else:
		Events.spell_impacted.emit(hit)


func _sound(hit: SpellHit) -> void:
	var list: Array[AudioStream] = []
	if hit.recipe:
		if hit.minor and _rng.randf() > 0.3:
			return
		list = hit.recipe.impact_sfx
	elif hit.element_def:
		list = hit.element_def.impact_sfx
	if list.is_empty():
		return
	var s: AudioStream = list[_rng.randi() % list.size()]
	AudioDirector.play_sfx(s, -6.0 if hit.recipe else -9.0, _rng.randf_range(0.94, 1.08))


# --- Lo que los hechizos le piden al cristal ------------------------------------------------


func sky_bolt(from: Vector3, to: Vector3, col: Color, power: float = 1.0) -> void:
	for k: int in 3:
		_arcs.bolt_between(from, to, (0.5 - 0.12 * k) * power, col * 1.6, 0.35, 0.6)
	_arcs.strike(to, Vector3.UP, power, col)


## Resonancia Arcana: la vibración corre por toda la horda.
func resonance_pulse(hit: SpellHit) -> void:
	for foe: Foe in horde.standing():
		if foe.center().distance_to(hit.position) < 16.0:
			var got: int = foe.hurt(
				float(hit.damage) * 0.4, Critter.Flavor.ARCANE, &"arcane", true, Vector3.UP
			)
			dealt += got
			if got > 0:
				Events.crystal_burned.emit(got, foe.center() + Vector3.UP * 0.4)


## Lo que excavaría en el cristal, aquí muerde a la horda que haya en ese punto. Así pegan las
## Artes entre golpe y golpe: valen contra cualquier escudo.
func dig(
	at: Vector3, _normal: Vector3, damage: float, combo: bool, size: float = 1.0, _level: int = 1
) -> float:
	var total: float = 0.0
	for foe: Foe in horde.foes_near(at, (2.2 if combo else 1.0) * size):
		total += foe.hurt(damage, Critter.Flavor.GOO, FoeWard.ANY, true, Vector3.UP)
	dealt += total
	return total


func dig_for(hit: SpellHit, at: Vector3, normal: Vector3, damage: float) -> float:
	return dig(at, normal, damage, hit.recipe != null, hit.size, hit.level)


func add_weak_zone(at: Vector3, radius: float, _mult: float, sec: float) -> void:
	for foe: Foe in horde.foes_near(at, radius):
		foe.chill(config.chill_slow, sec)


func layer_under(_at: Vector3, _normal: Vector3) -> int:
	return 0


func surface_toward(from: Vector3) -> Dictionary:
	var foe: Foe = horde.nearest(from, 14.0)
	if foe == null:
		return {}
	return {"position": foe.center(), "normal": Vector3.UP}


## La onda del Terremoto va a donde se mira, por el suelo.
func ground_target(cam: Camera3D) -> Dictionary:
	var from: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_basis.z
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	var far: float = 40.0
	if dir.y < -0.02:
		far = clampf((from.y / -dir.y) * Vector2(dir.x, dir.z).length(), 8.0, 60.0)
	var at: Vector3 = from + flat * far
	at.y = Valley.ground_height(at.x, at.z) + 0.3
	return {"position": at, "normal": Vector3.UP, "collider": get_node_or_null(^"Body")}


## Las Artes no fallan mientras quede alguien en pie: el golpe que iba al suelo vacío baja como un
## rayo sobre uno de la horda.
func guide_art(hit: SpellHit) -> void:
	if not horde.foes_near(hit.position, reach_of(hit)).is_empty():
		return
	var foes: Array[Foe] = horde.standing()
	if foes.is_empty():
		return
	_guided = (_guided + 1) % foes.size()
	var at: Vector3 = foes[_guided].center()
	var col: Color = hit.recipe.circle_color if hit.recipe else BOLT_COLOR
	sky_bolt(at + Vector3.UP * 30.0, at, col)
	hit.position = at
	hit.normal = Vector3.UP


## La Constelación apunta sola a donde más juntos van.
func seek_target(radius: float) -> Dictionary:
	var best: Foe = null
	var most: int = 0
	for foe: Foe in horde.standing():
		var n: int = horde.foes_near(foe.center(), radius).size() + (6 if foe.foe.is_boss else 0)
		if n > most:
			most = n
			best = foe
	if best == null:
		return {}
	var body: Node = get_node_or_null(^"Body")
	return {"position": best.center(), "normal": Vector3.UP, "collider": body}


## Gravedad: el pozo se abre a la altura del pecho de la horda, donde se mira.
func well_center(_ahead: Vector3, aim_at: Vector3) -> Vector3:
	var foe: Foe = horde.nearest(aim_at, WELL_R)
	var at: Vector3 = foe.center() if foe else aim_at
	return Vector3(at.x, maxf(aim_at.y, 0.0) + 2.4, at.z)


func well_pull(center: Vector3, sec: float) -> int:
	_well = center
	_well_t = sec
	return horde.foes_near(center, WELL_R).size()


## El pozo junta a la horda y, al cerrarse, la estruja.
func _tick_well(delta: float) -> void:
	_well_t -= delta
	var closed: bool = _well_t <= 0.0
	for foe: Foe in horde.foes_near(_well, WELL_R):
		var to: Vector3 = _well - foe.global_position
		to.y = 0.0
		if closed:
			var hurt: float = horde.fort.hand_damage * WELL_POWER
			horde.fort.smite(foe, hurt, Critter.Flavor.ARCANE, &"arcane", to, false)
		elif to.length() > 1.0:
			foe.shove(to.limit_length(WELL_SPEED) * delta)
			foe.stun(0.15)


## El Corte Dimensional no arranca bloques: cada corte es un golpe a lo que cruza.
func cleaves() -> bool:
	return false


func add_crack(_at: Vector3, _radius: float) -> void:
	pass


func apply_carve(_r: Dictionary, _p: Vector3, _radius: float, _credit: float = -1.0) -> float:
	return 0.0


func aftershock(_p: Vector3, _radius: float, _allowed: int, _full: bool) -> void:
	pass


func is_crumbling() -> bool:
	return false


func mend() -> void:
	pass


func save_state() -> void:
	pass


func flash(_amount: float) -> void:
	pass


func set_crystal_param(_param: StringName, _value: Variant) -> void:
	pass


func hot_burn_near(_at: Vector3, _slack: float, _consume: bool) -> Vector4:
	return Vector4(0, 0, 0, -1)


func warm_up(at: Vector3, normal: Vector3, tier: SpellTier, big_tier: SpellTier) -> void:
	_fx.play(at, normal, tier, true)
	_arcs.strike(at, normal, 1.0, ARC_COLORS[0])
	_hd_fx.play(at, normal, tier, false)
	_hd_fx.play(at, normal, big_tier, true, true)
