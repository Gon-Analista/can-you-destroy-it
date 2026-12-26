class_name Foe
extends Critter
## Un bicho de la horda: el mismo monstruito gracioso del valle (`Critter`), pero con vida, papel
## (`FoeDef`) y malas intenciones. Marcha por su camino hasta la puerta, la golpea (o le escupe, o
## revienta contra ella, o la pasa volando) y, cuando cae, sigue hasta la torre. Los hechizos le
## hacen daño y algo más: quemarse, frenarse, congelarse, aturdirse o salir empujado. Al quedarse
## sin vida, el final cómico de siempre. Si el mago se le arrima, se vuelve y le pega (`_claw`).
##
## Su cuerpo es un `FoeBody` (modelo con esqueleto y animaciones) que le presta la `Horde` según la
## especie; aquí se decide qué animación toca y por dónde va. Lo maneja la `Horde`.

const BAR_SHADER: Shader = preload("res://defense/foe_bar.gdshader")
const FLY_Y: float = 7.6
const FLY_RING: float = 9.4
## Los que escupen se paran a esta distancia (m) de la muralla.
const SPIT_STAND: float = 14.0
const KEEP_GAP: float = 0.5
## Sitios para golpear la puerta, uno al lado del otro.
const LANE_MAX: float = 2.1
## La catapulta tira desde lejos; el dragón echa fuego desde más cerca.
const THROW_STAND: float = 33.0
const BREATH_STAND: float = 15.0
## Lo que salta el que cae a plomo (m).
const LEAP: float = 9.0
const C_HURT := Color("#ff4a4a")
const C_CHILL := Color("#8fd8ff")
const C_BURN := Color("#ff8a2a")
const SP_HP: StringName = &"hp"
const SP_ARMOR: StringName = &"armor"
const SP_LAG: StringName = &"lag"
const SP_POWER: StringName = &"power"
## Más allá (m) no se le mueven los ojos: son muchos.
const DETAIL_END: float = 52.0
## A partir de estas distancias (m), el cuerpo se anima a saltos de tantos segundos.
const FAR_FROM: PackedFloat32Array = [15.0, 32.0]
const FAR_EVERY: PackedFloat32Array = [0.03, 0.055]
## Momento de la animación en que pega (los golpes de siempre y el que le da al mago).
const HIT_AT: float = 0.55
## Un saltito: entre estas partes de la vuelta va por el aire; en el suelo avanza `HOP_DRAG` veces
## la media.
const HOP_UP: float = 0.2
const HOP_DOWN: float = 0.9
const HOP_DRAG: float = 0.25
## Lo alto (m) que salta la muralla un jefe que entra en el patio.
const WALL_HOP: float = 7.5

static var _bar_mat: ShaderMaterial
static var _bar_mesh: QuadMesh

var foe: FoeDef
var road: int = 0
## Va suelto por el prado (`StrayPath`) hasta llegar a su puerta.
var stray: bool = false
## Suelto y a por el mago.
var hunting: bool = false
var hp: float = 1.0
var max_hp: float = 1.0
var armor: float = 0.0
var armor_max: float = 0.0
## Cambia con cada aparición: un eco que llega tarde no le da al siguiente del pool.
var life_id: int = 0
## Reventó contra la puerta (no lo mató nadie): no suelta maná.
var spent: bool = false

## El cuerpo que lleva puesto.
var shell: FoeBody
## El último golpe se lo dio el castillo.
var by_castle: bool = false
## Su escudo elemental (vacío si no lleva).
var ward: FoeWard
var _horde: Horde
var _lane: float = 0.0
var _hit_t: float = 0.0
var _inside: bool = false
var _slow: float = 1.0
var _slow_t: float = 0.0
var _freeze_t: float = 0.0
var _stun_t: float = 0.0
var _burn_t: float = 0.0
var _burn_dps: float = 0.0
var _burn_acc: float = 0.0
## La quemadura la puso el castillo (torreta de Brasas), no un hechizo.
var _burn_castle: bool = false
var _shove := Vector3.ZERO
var _spread := Vector3.ZERO
var _hurt_t: float = 0.0
var _swing_t: float = -1.0
var _lag: float = 1.0
var _was_tinted: bool = false
## Cuartos de vida que ya ha perdido (los jefes llaman a los suyos en cada uno).
var _quarters: int = 0
var _roar_t: float = 0.0
var _glow_power: float = 1.0
var _power_was: float = -1.0
## Animación que toca en este fotograma y las vueltas que da.
var _act: StringName = &"idle"
var _turns: float = 0.0
## Lo que lleva sin animarse (los de lejos van a saltos).
var _far_dt: float = 0.0
var _far_turns: float = 0.0
## El golpe al mago: por dónde va (-1 = no está pegando), cuándo puede repetir, desde dónde se
## lanzó y si le escupe en vez de tocarlo.
var _claw_t: float = -1.0
var _claw_cool: float = 0.0
var _claw_from := Vector3.ZERO
var _claw_far: bool = false
var _step_foot: int = 0
var _call_t: float = 0.0
var _tint_was := Color(-1, 0, 0, 0)
var _flash_was: float = -1.0
var _bar: MeshInstance3D
## Lo que le falta (s) para escudar a uno de los suyos y por dónde va el gesto (-1 = no está).
var _bless_t: float = 0.0
var _bless_k: float = -1.0


func setup(herd: CritterHerd, index: int) -> void:
	super(herd, index)
	_horde = herd as Horde
	_hitbox.set_meta(&"foe", self)
	_hitbox.set_meta(&"mother_crystal", _horde.target)
	if _bar_mat == null:
		_bar_mat = ShaderMaterial.new()
		_bar_mat.shader = BAR_SHADER
		_bar_mesh = QuadMesh.new()
		_bar_mesh.size = Vector2(1.0, 0.16)
	_bar = MeshInstance3D.new()
	_bar.name = "Bar"
	_bar.mesh = _bar_mesh
	_bar.material_override = _bar_mat
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.custom_aabb = AABB(Vector3(-1.5, -1, -1.5), Vector3(3, 2, 3))
	add_child(_bar)
	ward = FoeWard.new()
	ward.name = "Ward"
	ward.raised.connect(_on_ward_up)
	add_child(ward)


## Su cuerpo se lo presta la horda al salir.
func _build_body(_herd_ref: CritterHerd) -> void:
	pass


## Sale por el camino `p_road` con `p_hp` de vida.
func march(p_foe: FoeDef, p_road: int, p_hp: float, at: Vector3, p_stray: bool = false) -> void:
	foe = p_foe
	road = p_road
	stray = p_stray
	hunting = false
	life_id += 1
	max_hp = p_hp
	hp = p_hp
	armor_max = p_hp * foe.armor
	armor = armor_max
	spent = false
	_inside = false
	_hit_t = 0.0
	_swing_t = -1.0
	_slow_t = 0.0
	_freeze_t = 0.0
	_stun_t = 0.0
	_burn_t = 0.0
	_shove = Vector3.ZERO
	_spread = Vector3.ZERO
	_lag = 1.0
	_quarters = 0
	_roar_t = 0.0
	_glow_power = 1.0
	_power_was = -1.0
	_claw_t = -1.0
	_claw_cool = _rng.randf_range(0.2, 0.8)
	_call_t = _rng.randf_range(1.0, 7.0)
	_bless_t = foe.bless_sec * 0.5
	_bless_k = -1.0
	ward.drop()
	_wear(foe.critter)
	_lane = 0.0 if foe.is_boss else _rng.randf_range(-LANE_MAX, LANE_MAX)
	spawn(foe.critter, at, false, Vector3.ZERO)
	# Un gigante suelta trozos de gigante.
	gore_size = foe.critter.size * minf(foe.scale, 4.0)
	_hitbox.collision_layer = LAYER | (1 << 1)
	_shape.radius = rig.hit_radius * foe.scale
	(_hitbox.get_child(0) as Node3D).position = rig.hit_center * foe.scale
	if shell.armor:
		shell.armor.visible = armor > 0.0
	_set_state(State.MOVE, 1.0e9)
	if flying():
		global_position.y += FLY_Y
	_show_bar()
	_apply_pose(0.0)


## Se pone el cuerpo de la especie (y devuelve el que llevara puesto).
func _wear(p_def: CritterDef) -> void:
	_undress()
	shell = _horde.take_body(p_def)
	_tint_was = Color(-1, 0, 0, 0)
	_model.add_child(shell)
	shell.act(&"walk", 0.0, true)
	shell.tick(0.01, _rng.randf())


func _undress() -> void:
	if shell:
		_model.remove_child(shell)
		_horde.give_body(shell)
		shell = null


func hide_now() -> void:
	super()
	_undress()


func _set_species(p_def: CritterDef) -> void:
	def = p_def
	rig = CritterRig.for_def(def)
	_eye_count = mini(rig.eye_pos.size(), MAX_EYES)
	_fit_hitbox()


func flying() -> bool:
	return foe != null and foe.attack == FoeDef.Attack.FLY


## Ataca sin arrimarse.
func ranged() -> bool:
	return foe.attack in [FoeDef.Attack.SPIT, FoeDef.Attack.THROW, FoeDef.Attack.BREATH]


func eye_position(i: int) -> Vector3:
	return shell.eye_at(i)


func _eye_basis(i: int) -> Basis:
	return shell.eye_basis(i)


func body_radius() -> float:
	return rig.hit_radius * foe.scale


func center() -> Vector3:
	if rig == null or foe == null:
		return super()
	return global_position + global_basis * (rig.hit_center * foe.scale)


func is_attacking() -> bool:
	return is_alive() and _hit_t > 0.0


## Lo cerca que está de hacer daño (m que le quedan; para que las torretas elijan).
func left_to_go() -> float:
	return Vector2(global_position.x, global_position.z).length() - (0.0 if _inside else -5.0)


# --- El escudo ------------------------------------------------------------------------------


## Se lo acaban de poner: se apaga lo que ardiera y manda el icono, no la barra.
func _on_ward_up() -> void:
	_burn_t = 0.0
	_show_bar()


## Un golpe contra el escudo. Devuelve si lo para (y si es el que lo rompe, pasa).
func _ward_stops(element: StringName, hits: float, p_push: Vector3, castle: bool) -> bool:
	var worth: float = hits * (_horde.cfg.ward_castle_hits if castle else 1.0)
	var got: FoeWard.Result = ward.take(element, worth, -p_push)
	_horde.ward_struck(self, got, castle)
	if got != FoeWard.Result.BROKEN:
		return true
	hp = maxf(1.0, hp - _horde.shatter(self, castle))
	stun(_horde.cfg.ward_stun_sec)
	return false


# --- Daño y castigos ------------------------------------------------------------------------


## Le quita `amount` de vida (la mitad mientras lleve la armadura) y devuelve lo que ha perdido.
## `castle`: lo hacen las torretas, las runas o los sueños, no los hechizos del mago. `ward_hits`:
## por cuántos golpes vale contra un escudo, que lo para todo mientras no se rompa.
func hurt(
	amount: float,
	p_flavor: Flavor,
	element: StringName,
	p_by_player: bool,
	p_push: Vector3,
	castle: bool = false,
	ward_hits: float = 1.0
) -> int:
	if not is_alive() or amount <= 0.0:
		return 0
	if ward.is_up() and _ward_stops(element, ward_hits, p_push, castle):
		return 0
	var took: float = amount
	if armor > 0.0:
		# La Tierra y el Arcano la rompen el doble de rápido.
		var strong: bool = element == &"earth" or element == &"arcane"
		armor -= amount * (2.0 if strong else 1.0)
		took = amount * 0.5
		if armor <= 0.0:
			armor = 0.0
			if shell.armor:
				_horde.armor_off(self, shell.armor)
				shell.armor.visible = false
	if not castle:
		took = maxf(took, 1.0)
	var had: float = hp
	hp = maxf(0.0, hp - took)
	if hp < max_hp * _horde.execute_at and not foe.is_boss:
		hp = 0.0
	by_castle = castle
	_horde.tally(had - hp, castle)
	_hurt_t = 0.16
	_jig_v -= clampf(took / max_hp * 14.0, 1.2, 6.0)
	_kick_pupils(0.7)
	if hp > 0.0 and (not foe.is_boss or took > max_hp * 0.02):
		_horde.cries.play(self, FoeVoices.Kind.HURT)
	_show_bar()
	if foe.is_boss and hp > 0.0:
		_call_help()
	if hp <= 0.0:
		_horde.on_killed(self)
		var bomb: bool = foe.attack == FoeDef.Attack.BLAST
		var dir := Vector3(p_push.x, maxf(p_push.y, 0.0), p_push.z).normalized()
		_release_look()
		doom(p_flavor, 0.0, p_by_player, bomb, dir)
	return roundi(took)


## A cada cuarto de vida perdido, el jefe brama y llama a los suyos.
func _call_help() -> void:
	var q: int = floori((1.0 - hp / max_hp) * 4.0)
	if q <= _quarters:
		return
	_quarters = q
	_roar_t = 1.1
	_swing_t = -1.0
	_claw_t = -1.0
	_hit_t = maxf(_hit_t, 1.2)
	_bless_k = -1.0
	_horde.boss_roar(self)
	if foe.ward_again:
		_horde.ward_up(self, q)


## Muere sin que nadie lo mate (estalla contra la puerta, se acaba el día).
func expire(p_flavor: Flavor) -> void:
	if not is_alive():
		return
	spent = true
	_release_look()
	doom(p_flavor, 0.0, false, foe.attack == FoeDef.Attack.BLAST, Vector3.UP)


func _release_look() -> void:
	_bar.visible = false
	ward.drop()
	_set_tint(Color(1, 1, 1, 0), 0.0)


## Con el escudo puesto no hay quemadura, frío ni golpe que lo aturda.
func burn(dps: float, sec: float, castle: bool = false) -> void:
	if ward.is_up():
		return
	if _burn_t <= 0.0 or dps >= _burn_dps:
		_burn_castle = castle
	_burn_dps = maxf(_burn_dps if _burn_t > 0.0 else 0.0, dps)
	_burn_t = maxf(_burn_t, sec)


func chill(k: float, sec: float) -> void:
	if ward.is_up():
		return
	_slow = lerpf(1.0, k, lerpf(0.4, 1.0, foe.control))
	_slow_t = maxf(_slow_t, sec)


func freeze(sec: float) -> void:
	if ward.is_up():
		return
	_freeze_t = maxf(_freeze_t, sec * foe.control)


func stun(sec: float) -> void:
	if ward.is_up():
		return
	_stun_t = maxf(_stun_t, sec * foe.control)


## Empujón (m): lo echa hacia atrás, sin sacarlo del camino.
func shove(by: Vector3) -> void:
	_shove += by * foe.control


func startle(_from: Vector3) -> void:
	pass


# --- Cada fotograma -------------------------------------------------------------------------


func tick(delta: float, cam: Vector3, player: Vector3) -> void:
	_t += delta
	_state_t += delta
	_reset_pose()
	_do(&"idle", delta)
	if state == State.DOOMED:
		_tick_doomed()
		if _state_t >= _dur:
			_horde.burst(self)
			return
		_do(&"flail", delta)
		_tick_blink(delta)
		_tick_eyes(delta, cam)
		_apply_pose(delta)
		return
	ward.tick(delta)
	_tick_afflictions(delta)
	if not is_alive():
		return
	if _freeze_t <= 0.0:
		_act_out(delta, player)
		if not is_alive():
			return
		_yaw = lerp_angle(_yaw, _target_yaw, minf(delta * 6.0, 1.0))
		rotation.y = _yaw
		# Un gigante se ve de cerca desde más lejos.
		var far2: float = global_position.distance_squared_to(cam) / (foe.scale * foe.scale)
		if far2 < DETAIL_END * DETAIL_END:
			_tick_blink(delta)
			_look_player = global_position.distance_squared_to(player) < 400.0
			_tick_eyes(delta, cam)
		_animate(delta, far2)
	_slide(delta)
	_paint()
	_lag = maxf(hp / max_hp, _lag - delta * 0.5)
	if _bar.visible:
		_bar.set_instance_shader_parameter(SP_LAG, _lag)


## Lo que hace ahora: dar vueltas aturdido, bramar, pegarle al mago o ir a lo suyo.
func _act_out(delta: float, player: Vector3) -> void:
	if _stun_t > 0.0:
		_claw_t = -1.0
		_bless_k = -1.0
		_do(&"stun", delta)
		_cross_eyed = 1.0
		_mouth_open = 1.8
		if flying():
			_move(Vector3.ZERO)
	elif _roar_t > 0.0:
		_tick_roar(delta)
	elif not _bless(delta) and not _claw(delta, player):
		_think(delta)
		_chatter(delta)


## El chamán: de vez en cuando se para, alza el báculo y le pone un escudo a uno de los suyos.
func _bless(delta: float) -> bool:
	if foe.bless_sec <= 0.0:
		return false
	_bless_t -= delta
	if _bless_k < 0.0:
		if _bless_t > 0.0 or _swing_t >= 0.0 or _claw_t >= 0.0:
			return false
		if _horde.ward_friend(self) == null:
			_bless_t = 1.0
			return false
		_bless_k = 0.0
		_marks = 0
		shell.act(&"attack", 0.12, true)
		_horde.cries.play(self, FoeVoices.Kind.CALL, true)
	_bless_k += delta / foe.swing_sec
	_act = &"attack"
	_turns = delta / foe.swing_sec
	_glow_power = 4.0
	if flying():
		_move(Vector3.ZERO)
	if _bless_k >= HIT_AT and _once(1):
		_horde.bless(self)
	if _bless_k >= 1.0:
		_bless_k = -1.0
		_bless_t = foe.bless_sec
	return true


## La animación `id`, a su ritmo (los pasos y los golpes ponen el suyo).
func _do(id: StringName, delta: float) -> void:
	_act = id if shell.has(id) else &"idle"
	_turns = delta / shell.clip_sec(_act)


## Lo que brilla solo: la mecha parpadea más deprisa cuanto más cerca está de reventar.
func _glow(delta: float) -> void:
	_glow_power = lerpf(_glow_power, 1.0, minf(delta * 3.0, 1.0))
	var p: float = _glow_power
	if foe.attack == FoeDef.Attack.BLAST:
		p = 1.5 + 0.9 * sin(_t * (34.0 if _swing_t >= 0.0 else 14.0))
	if absf(p - _power_was) > 0.05:
		_power_was = p
		shell.paint(SP_POWER, p)


func _tick_afflictions(delta: float) -> void:
	_slow_t -= delta
	_freeze_t -= delta
	_stun_t -= delta
	_hurt_t -= delta
	if _burn_t > 0.0:
		_burn_t -= delta
		_burn_acc += delta
		if _burn_acc >= 0.5:
			_burn_acc = 0.0
			var got: int = hurt(
				_burn_dps * 0.5, Flavor.FIRE, &"spark", true, Vector3.UP, _burn_castle
			)
			_horde.count_damage(got)
			if got > 0:
				Events.crystal_burned.emit(got, center() + Vector3.UP * 0.4)


## Quieto del todo si está congelado; si no, su color dice qué le pasa.
func _paint() -> void:
	var tint := Color(1, 1, 1, 0)
	if _freeze_t > 0.0:
		tint = Color(C_ICE, 0.75)
	elif _hurt_t > 0.0:
		tint = Color(C_HURT, 0.55 * _hurt_t / 0.16)
	elif _burn_t > 0.0:
		tint = Color(C_BURN, 0.3 + 0.15 * sin(_t * 18.0))
	elif _slow_t > 0.0:
		tint = Color(C_CHILL, 0.4)
	var on: bool = tint.a > 0.0
	if on or _was_tinted:
		_set_tint(tint, 0.5 * maxf(_hurt_t, 0.0) / 0.16)
	_was_tinted = on


func _think(delta: float) -> void:
	_hit_t = maxf(0.0, _hit_t - delta)
	if _swing_t >= 0.0:
		_swing(delta)
		return
	var goal: Vector3 = _goal()
	var to: Vector3 = goal - global_position
	to.y = 0.0
	if to.length() < 0.35 or _in_reach():
		_attack_or_wait()
		return
	_walk(to, delta)


## De vez en cuando suelta su gruñido (la horda sólo deja sonar a los más cercanos).
func _chatter(delta: float) -> void:
	_call_t -= delta
	if _call_t <= 0.0:
		_call_t = _rng.randf_range(4.0, 11.0)
		_horde.cries.play(self, FoeVoices.Kind.CALL)


## Adónde va ahora: a su sitio delante de la puerta; con la puerta rota, por dentro hasta la torre.
func _goal() -> Vector3:
	var d: Vector3 = FortLayout.road_dir(road)
	var side: Vector3 = FortLayout.road_side(road)
	if flying():
		if stray:
			return Vector3(global_position.x, 0.0, global_position.z).normalized() * FLY_RING
		return d * FLY_RING + side * _lane * 1.6
	if _on_the_loose():
		var mage: Vector3 = _horde.player_position()
		hunting = StrayPath.can_chase(global_position, mage, hunting)
		return mage if hunting else StrayPath.goal(global_position, road, _seed_t, _t)
	hunting = false
	var r: float = body_radius()
	var along: float = Vector3(global_position.x, 0, global_position.z).dot(d)
	var lane: float = clampf(_lane, -maxf(LANE_MAX - r * 0.4, 0.0), maxf(LANE_MAX - r * 0.4, 0.0))
	if along < FortLayout.APOTHEM - 1.5:
		_inside = true
	if _inside or not _horde.fort.gate_up(road):
		if ranged() and not _inside:
			return d * (FortLayout.APOTHEM + 4.0) + side * lane
		if along > 16.0:
			return d * 14.0 + side * lane
		# Junto a la pared de la torre que le pilla de cara.
		var flat: Vector3 = d * 0.1 + side * lane
		var edge: float = FortLayout.KEEP_HALF + KEEP_GAP + r
		var k: float = edge / maxf(maxf(absf(d.x), absf(d.z)), 0.1)
		return d * k + flat
	var stand: float = FortLayout.WARD_R + foe.reach + r
	if foe.attack == FoeDef.Attack.SPIT:
		return d * (FortLayout.APOTHEM + SPIT_STAND) + side * _lane * 1.7
	if _far_stand() > 0.0:
		return d * (FortLayout.APOTHEM + _far_stand())
	return d * stand + side * lane


## Suelto por el prado, sin haber entrado ni llegado a su puerta.
func _on_the_loose() -> bool:
	return stray and not _inside and not flying() and StrayPath.loose(global_position, road)


## Ya tiene a tiro lo que ha venido a romper (con los de delante parados, pega desde detrás).
func _in_reach() -> bool:
	if flying():
		return Vector2(global_position.x, global_position.z).length() < FLY_RING + 0.6
	if hunting or _on_the_loose():
		return false
	var d: Vector3 = FortLayout.road_dir(road)
	var r: float = body_radius()
	if _inside or not _horde.fort.gate_up(road):
		if ranged():
			return Vector2(global_position.x, global_position.z).length() < 20.0
		var gap: float = maxf(absf(global_position.x), absf(global_position.z))
		return gap < FortLayout.KEEP_HALF + KEEP_GAP + r + foe.reach
	var along: float = global_position.dot(d) - FortLayout.WARD_R
	return along < (_far_stand() - 1.4 if _far_stand() > 0.0 else foe.reach + r + 0.7)


## A cuánto de la muralla se planta quien ataca de lejos (0 = se arrima).
func _far_stand() -> float:
	match foe.attack:
		FoeDef.Attack.SPIT:
			return SPIT_STAND
		FoeDef.Attack.THROW:
			return THROW_STAND
		FoeDef.Attack.BREATH:
			return BREATH_STAND
	return 0.0


func _attack_or_wait() -> void:
	if flying():
		_move(Vector3.ZERO)
	var face: Vector3 = -global_position
	if not _inside and not flying():
		face = -FortLayout.road_dir(road)
	_target_yaw = atan2(-face.x, -face.z)
	if _hit_t <= 0.0:
		_swing_t = 0.0
		_marks = 0
		shell.act(&"attack", 0.12, true)
		_horde.cries.play(self, FoeVoices.Kind.ATTACK)


## El golpe: coge aire, se lanza y rebota. Los jefes, cada uno a su manera.
func _swing(delta: float) -> void:
	var dt: float = delta * (0.6 if _slow_t > 0.0 else 1.0)
	_swing_t += dt
	var k: float = _swing_t / foe.swing_sec
	_act = &"attack"
	_turns = dt / foe.swing_sec
	if flying():
		_move(Vector3.ZERO)
	match foe.attack:
		FoeDef.Attack.SLAM:
			_pose_slam(k)
		FoeDef.Attack.THROW:
			_pose_throw(k)
		FoeDef.Attack.BREATH:
			_pose_breath(k)
		_:
			_pose_hit(k)
	if not is_alive():
		return
	if k >= 1.0:
		_swing_t = -1.0
		_hit_t = maxf(foe.attack_sec - foe.swing_sec, 0.05)


func _pose_hit(k: float) -> void:
	if k < HIT_AT:
		_bulge_to = 1.2
		_mouth_open = 1.0 + 0.8 * k / HIT_AT
		return
	_mouth_open = lerpf(2.6, 1.0, clampf((k - HIT_AT) / (1.0 - HIT_AT), 0.0, 1.0))
	if _once(1):
		_strike()


## Se aplasta, salta hasta tapar el sol y cae a plomo.
func _pose_slam(k: float) -> void:
	if k < 0.38:
		var u: float = smoothstep(0.0, 0.38, k)
		_sy = 1.0 - 0.22 * u
		_sx = 1.0 + 0.14 * u
		_roll = sin(_t * 40.0) * 0.02 * u
		_bulge_to = 1.2
	elif k < 0.72:
		var u: float = (k - 0.38) / 0.34
		_py = LEAP / foe.scale * sin(PI * u)
		_sy = 1.14 - 0.08 * u
		_sx = 0.93
		_mouth_open = 2.9
		if _once(1):
			_horde.voices.play(CritterVoices.Kind.BOING, center(), 4.0, 0.45)
	else:
		if _once(2):
			_jig_v = -7.0
			_strike()
		var u: float = (k - 0.72) / 0.28
		_sy = lerpf(0.8, 1.0, u)
		_sx = lerpf(1.12, 1.0, u)
	_sz = _sx


## Tensa la catapulta de la torre, esconde los ojos y la suelta.
func _pose_throw(k: float) -> void:
	if k < HIT_AT:
		_blink_force = 0.6
	elif k > 0.6 and _once(1):
		_jig_v = -2.0
		_strike()


## Se yergue con las alas abiertas y el pecho encendido, y suelta el chorro.
func _pose_breath(k: float) -> void:
	if k < 0.34:
		_glow_power = 1.0 + 4.0 * smoothstep(0.0, 0.34, k)
		_mouth_open = 1.6
		if _once(1):
			_horde.inhale(self)
		return
	_glow_power = 4.0
	if k < 0.92:
		_mouth_open = 2.9
		_horde.breathe(self, _at_keep(), _once(2))


func _at_keep() -> bool:
	return _inside or flying() or not _horde.fort.gate_up(road)


## El bramido: brazos arriba, alas abiertas y a temblar.
func _tick_roar(delta: float) -> void:
	_roar_t -= delta
	_do(&"roar", delta)
	_mouth_open = 2.9
	_bulge_to = 1.2
	_glow_power = 3.0


func _strike() -> void:
	_kick_pupils(1.0)
	if foe.attack == FoeDef.Attack.BLAST:
		expire(Flavor.FIRE)
		return
	_horde.strike(self, _at_keep())


func _walk(to: Vector3, delta: float) -> void:
	var dist: float = to.length()
	var dir: Vector3 = to / maxf(dist, 0.001)
	_target_yaw = atan2(-dir.x, -dir.z)
	var step: float = foe.speed * (_slow if _slow_t > 0.0 else 1.0) * delta
	_do(&"walk", delta)
	if not flying():
		# Las patas van a lo que avanza: los pies no patinan.
		_turns = step / (shell.stride * foe.scale)
	if def.gait == CritterDef.Gait.HOP:
		step *= _hop(dist)
	elif not flying():
		_footsteps()
	_move(dir * minf(step, dist) + _spread * delta)


## A saltos: apenas avanza mientras toca el suelo. Devuelve cuánto corre en este fotograma.
func _hop(dist: float) -> float:
	var c: float = shell.phase() if shell.action == &"walk" else 0.0
	if c < HOP_UP or c > HOP_DOWN:
		if _step_foot == 1:
			_step_foot = 0
			_jig_v -= 3.0
			_horde.stomp(self)
		return HOP_DRAG
	_step_foot = 1
	var high: float = def.hop_height
	if foe.is_boss:
		# Un jefe que entra en el patio pasa por encima de la muralla, no a través.
		var out: float = Vector2(global_position.x, global_position.z).length()
		if absf(out - FortLayout.APOTHEM) < body_radius() + 2.0:
			high = maxf(high, WALL_HOP / foe.scale)
	_py = high * sin(PI * (c - HOP_UP) / (HOP_DOWN - HOP_UP)) * minf(dist, 1.0)
	var on_floor: float = 1.0 - (HOP_DOWN - HOP_UP)
	return (1.0 - HOP_DRAG * on_floor) / (1.0 - on_floor)


## Una pisada cada vez que apoya un pie (la babosa, cada vez que le pasa la onda).
func _footsteps() -> void:
	if shell.action != &"walk":
		return
	var feet: float = 1.0 if def.gait == CritterDef.Gait.SLIDE else 2.0
	var foot: int = floori(shell.phase() * feet)
	if foot != _step_foot:
		_step_foot = foot
		_horde.stomp(self)


func _move(by: Vector3) -> void:
	var p: Vector3 = global_position + by
	if flying():
		p.y = Valley.ground_height(p.x, p.z) + FLY_Y + sin(_t * 2.6 + _seed_t) * 0.5
	else:
		if _on_the_loose():
			p = StrayPath.keep_out(p, body_radius())
		p = _on_ground(p)
	global_position = p


## Los empujones se gastan solos.
func _slide(delta: float) -> void:
	if _shove.length_squared() < 0.0025:
		return
	var by: Vector3 = _shove * minf(delta * 7.0, 1.0)
	_shove -= by
	# Nunca hacia dentro de la muralla: el empujón no le hace el trabajo.
	var p: Vector3 = global_position + by
	var d: Vector3 = FortLayout.road_dir(road)
	if not _inside and not flying() and not _on_the_loose():
		var floor_at: float = FortLayout.WARD_R + body_radius()
		if p.dot(d) < floor_at:
			by += d * (floor_at - p.dot(d))
	_move(by)


## La horda le dice hacia dónde apartarse de los que tiene pegados (m/s).
func set_spread(v: Vector3) -> void:
	_spread = v


# --- Contra el mago -------------------------------------------------------------------------


## Si el mago se le arrima, se vuelve, avisa con un gesto y un gruñido, y le pega. Devuelve si está
## en ello (mientras tanto no marcha ni golpea la puerta).
func _claw(delta: float, player: Vector3) -> bool:
	_claw_cool -= delta
	if _claw_t < 0.0:
		if _claw_cool > 0.0 or _swing_t >= 0.0 or not _reaches(player):
			return false
		_claw_t = 0.0
		_marks = 0
		_claw_from = global_position
		_claw_far = foe.claw_range > 0.0 and _gap(player) > foe.claw_reach
		shell.act(&"claw", 0.1, true)
		_horde.cries.play(self, FoeVoices.Kind.ATTACK, true)
	var dt: float = delta * (0.6 if _slow_t > 0.0 else 1.0)
	_claw_t += dt
	var k: float = _claw_t / foe.claw_sec
	_act = &"claw"
	_turns = dt / foe.claw_sec
	if k < HIT_AT:
		var to: Vector3 = player - global_position
		_target_yaw = atan2(-to.x, -to.z)
		_bulge_to = 1.25
	_mouth_open = 1.0 + 1.9 * sin(PI * clampf(k, 0.0, 1.0))
	if flying():
		_dive(k, player)
	if k >= HIT_AT and _once(1):
		_claw_hit(player)
	if k >= 1.0:
		_claw_t = -1.0
		_claw_cool = foe.claw_every
	return true


## Lo que le falta (m) para tocar al mago.
func _gap(player: Vector3) -> float:
	return (player + Vector3.UP * 0.9).distance_to(center()) - body_radius()


## Lo tiene a tiro y no hay muralla de por medio.
func _reaches(player: Vector3) -> bool:
	if foe.claw_damage <= 0.0 or _gap(player) > maxf(foe.claw_reach, foe.claw_range):
		return false
	if foe.is_boss or flying():
		return true
	# Con el mago en el patio y él fuera, la puerta y la muralla lo tapan.
	var hidden: bool = player.y < FortLayout.WALK_Y - 1.0 and FortLayout.inside_by(player) > 0.0
	return not hidden or FortLayout.inside_by(global_position) > 0.0


## El que vuela se lanza en picado a por él y vuelve a su altura.
func _dive(k: float, player: Vector3) -> void:
	var u: float = smoothstep(0.15, HIT_AT, k) * (1.0 - smoothstep(HIT_AT, 1.0, k))
	var low: Vector3 = player + Vector3.UP * 0.4
	low += (_claw_from - low).normalized() * (body_radius() + 0.4)
	global_position = _claw_from.lerp(low, u)


func _claw_hit(player: Vector3) -> void:
	_kick_pupils(1.0)
	if foe.attack == FoeDef.Attack.BLAST:
		# La bomba se lleva por delante al mago y a los suyos.
		_horde.mage.hit(center(), foe.claw_push, foe.claw_damage)
		expire(Flavor.FIRE)
		return
	if _claw_far and not flying():
		_horde.spit_at(self, player)
		return
	# El que se aparta a tiempo se libra.
	if _gap(player) <= foe.claw_reach * 1.25 + 0.3:
		_horde.mage.hit(center(), foe.claw_push, foe.claw_damage)
	if foe.is_boss:
		_horde.stomp(self, 0.8)


# --- El cuerpo ------------------------------------------------------------------------------


## Los de cerca, en cada fotograma; los de lejos, a saltos: a esa distancia no se nota.
func _animate(delta: float, far2: float) -> void:
	_far_dt += delta
	_far_turns += _turns
	var wait: float = 0.0
	for i: int in FAR_FROM.size():
		if far2 > FAR_FROM[i] * FAR_FROM[i]:
			wait = FAR_EVERY[i]
	if _far_dt < wait and _act == shell.action:
		_place()
		return
	_apply_pose(_far_dt)


func _apply_pose(delta: float) -> void:
	if shell == null:
		return
	if state == State.DOOMED:
		_far_turns = _turns
	_glow(delta)
	if _frozen:
		_model.position.x = _lean_z
		return
	# Muelle de gelatina encima de la animación (pasos cortos: los de lejos van a saltos).
	var dt: float = minf(delta, 0.04)
	_jig_v += (-_jig * JIG_K - _jig_v * JIG_DAMP) * dt
	_jig += _jig_v * dt
	_place()
	shell.act(_act, 0.18)
	shell.tick(delta, _far_turns)
	_far_dt = 0.0
	_far_turns = 0.0
	shell.mouth((_mouth_open - 1.0) / 1.9)
	_tick_drag(delta)


func _place() -> void:
	var j: float = clampf(_jig, -0.3, 0.4) * (0.4 if foe.is_boss else 0.7)
	var k: float = foe.scale
	_model.position = Vector3(0.0, _py, _lean_z) * k
	_model.rotation = Vector3(_pitch, 0.0, _roll)
	_model.scale = Vector3(_sx * (1.0 - j * 0.5), _sy * (1.0 + j), _sz * (1.0 - j * 0.5)) * k


func _paint_body(param: StringName, value: Variant) -> void:
	if shell:
		shell.paint(param, value)


func _show_bones(on: bool) -> void:
	if shell:
		shell.show_bones(on)


func _set_tint(c: Color, flash: float) -> void:
	if shell == null or (c == _tint_was and is_equal_approx(flash, _flash_was)):
		return
	_tint_was = c
	_flash_was = flash
	shell.paint(SP_TINT, c)
	shell.paint(SP_FLASH, flash)


func _pose_lids(closed: float) -> void:
	# Con los ojos fuera, los párpados se retiran; si no, siguen un poco a la pupila.
	var fear: float = clampf((_bulge - 1.0) / 0.4, 0.0, 1.0)
	for i: int in _eye_count:
		var open: float = lerpf(def.lid_open_deg + _pupil[i].y * 22.0, 88.0, fear)
		shell.eye(i, _pupil[i], _bulge, _pupil_scale, open, closed)


func _place_pupil(_i: int) -> void:
	pass


func _show_bar() -> void:
	var hurt_once: bool = hp < max_hp or armor < armor_max or foe.is_boss
	# Con el escudo puesto, encima va su icono: la barra, después.
	var on: bool = is_alive() and hurt_once and not ward.is_up()
	_bar.visible = on
	if not on:
		return
	_bar.position = Vector3(0.0, (rig.height + 0.45) * foe.scale, 0.0)
	_bar.scale = Vector3.ONE * (5.0 if foe.is_boss else clampf(foe.scale, 1.0, 2.0))
	_bar.set_instance_shader_parameter(SP_HP, clampf(hp / max_hp, 0.0, 1.0))
	_bar.set_instance_shader_parameter(SP_ARMOR, armor / armor_max if armor_max > 0.0 else 0.0)
