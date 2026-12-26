class_name Foe
extends Critter
## Un bicho de la horda: el mismo monstruito gracioso del valle (`Critter`), pero con vida, papel
## (`FoeDef`) y malas intenciones. Marcha por su camino hasta la puerta, la golpea (o le escupe, o
## revienta contra ella, o la pasa volando) y, cuando cae, sigue hasta la torre. Los hechizos le
## hacen daño y algo más: quemarse, frenarse, congelarse, aturdirse o salir empujado. Al quedarse
## sin vida, el final cómico de siempre. Lo maneja la `Horde`.

const BAR_SHADER: Shader = preload("res://defense/foe_bar.gdshader")
const GLOW_SHADER: Shader = preload("res://defense/foe_glow.gdshader")
const FLY_Y: float = 6.8
const FLY_RING: float = 9.4
## Los que escupen se paran a esta distancia (m) de la muralla.
const SPIT_STAND: float = 13.0
const KEEP_GAP: float = 0.5
## Sitios para golpear la puerta, uno al lado del otro.
const LANE_MAX: float = 2.1
const BUMP_SEC: float = 1.3
## La catapulta tira desde lejos; el dragón echa fuego desde más cerca.
const THROW_STAND: float = 27.0
const BREATH_STAND: float = 8.5
## Lo que salta el que cae a plomo (m).
const LEAP: float = 5.0
const C_HURT := Color("#ff4a4a")
const C_CHILL := Color("#8fd8ff")
const C_BURN := Color("#ff8a2a")
const SP_HP: StringName = &"hp"
const SP_ARMOR: StringName = &"armor"
const SP_LAG: StringName = &"lag"
const SP_POWER: StringName = &"power"
## Las piezas pequeñas no se dibujan más allá (m): son muchos.
const DETAIL_END: float = 52.0

static var _glow_mat: ShaderMaterial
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

## El último golpe se lo dio el castillo.
var by_castle: bool = false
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
var _bump_t: float = 0.0
var _lag: float = 1.0
var _was_tinted: bool = false
var _flap: float = 0.0
## Cuartos de vida que ya ha perdido (los jefes llaman a los suyos en cada uno).
var _quarters: int = 0
var _roar_t: float = 0.0
var _arm_rot: float = 0.0
var _arm_to: float = 0.0
var _wing_open: float = 0.0
var _glow_power: float = 1.0
## Todas las piezas propias de su modelo cuelgan de aquí.
var _kit: Node3D
var _armor_mi: MeshInstance3D
var _glow_mi: MeshInstance3D
var _wings: Array[MeshInstance3D] = []
var _arms: Array[MeshInstance3D] = []
var _bar: MeshInstance3D


func setup(herd: CritterHerd, index: int) -> void:
	super(herd, index)
	_horde = herd as Horde
	_hitbox.set_meta(&"foe", self)
	_hitbox.set_meta(&"mother_crystal", _horde.target)
	if _glow_mat == null:
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = GLOW_SHADER
		_bar_mat = ShaderMaterial.new()
		_bar_mat.shader = BAR_SHADER
		_bar_mesh = QuadMesh.new()
		_bar_mesh.size = Vector2(1.0, 0.16)
	_kit = Node3D.new()
	_kit.name = "Kit"
	_model.add_child(_kit)
	_armor_mi = _mesh_child(_kit, "Armor", herd.body_material)
	_glow_mi = _mesh_child(_kit, "Glow", _glow_mat)
	_glow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side: String in ["R", "L"]:
		_wings.append(_mesh_child(_kit, "Wing" + side, herd.body_material))
		_arms.append(_mesh_child(_kit, "Arm" + side, herd.body_material))
	_tintables.append_array([_armor_mi] + _wings + _arms)
	_bar = MeshInstance3D.new()
	_bar.name = "Bar"
	_bar.mesh = _bar_mesh
	_bar.material_override = _bar_mat
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.custom_aabb = AABB(Vector3(-1.5, -1, -1.5), Vector3(3, 2, 3))
	add_child(_bar)
	for m: MeshInstance3D in _pupils + _glints + _lids + _stalks:
		m.visibility_range_end = DETAIL_END
	for m: MeshInstance3D in _leg_mis + _scleras + _stalks:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	_arm_rot = 0.0
	_wing_open = 0.0
	_glow_power = 1.0
	_lane = 0.0 if foe.is_boss else _rng.randf_range(-LANE_MAX, LANE_MAX)
	spawn(foe.critter, at, false, Vector3.ZERO)
	_hitbox.collision_layer = LAYER | (1 << 1)
	_shape.radius = rig.hit_radius * foe.scale
	(_hitbox.get_child(0) as Node3D).position = rig.hit_center * foe.scale
	_kit.visible = true
	_armor_mi.visible = rig.armor != null and armor > 0.0
	_set_state(State.MOVE, 1.0e9)
	if flying():
		global_position.y += FLY_Y
	_show_bar()
	_apply_pose(0.0)


## Las piezas propias de su modelo: armadura, brasas, alas y brazos.
func _set_species(p_def: CritterDef) -> void:
	super(p_def)
	_armor_mi.mesh = rig.armor
	_glow_mi.mesh = rig.glow
	_glow_mi.visible = rig.glow != null
	_fit(_wings, rig.wings, rig.wing_pos)
	_fit(_arms, rig.arms, rig.arm_pos)


## `at.x` dice de qué lado es la pieza: hay quien sólo trae un brazo suelto.
func _fit(nodes: Array[MeshInstance3D], meshes: Array[ArrayMesh], at: PackedVector3Array) -> void:
	for i: int in nodes.size():
		nodes[i].visible = i < meshes.size()
		nodes[i].rotation = Vector3.ZERO
		if nodes[i].visible:
			nodes[i].mesh = meshes[i]
			nodes[i].position = at[i]


func flying() -> bool:
	return foe != null and foe.attack == FoeDef.Attack.FLY


## Ataca sin arrimarse.
func ranged() -> bool:
	return foe.attack in [FoeDef.Attack.SPIT, FoeDef.Attack.THROW, FoeDef.Attack.BREATH]


## De dónde le sale lo que echa por la boca.
func mouth_at() -> Vector3:
	return _mouth.global_position


## La cuchara de la catapulta.
func sling_at() -> Vector3:
	return _arms[0].global_transform * Vector3(0.0, 0.1, 0.36) if _arms[0].visible else center()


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


# --- Daño y castigos ------------------------------------------------------------------------


## Le quita `amount` de vida (la mitad mientras lleve la armadura) y devuelve lo que ha perdido.
## `castle`: lo hacen las torretas, las runas o los sueños, no los hechizos del mago.
func hurt(
	amount: float,
	p_flavor: Flavor,
	element: StringName,
	p_by_player: bool,
	p_push: Vector3,
	castle: bool = false
) -> int:
	if not is_alive() or amount <= 0.0:
		return 0
	var took: float = amount
	if armor > 0.0:
		# La Tierra y el Arcano la rompen el doble de rápido.
		var strong: bool = element == &"earth" or element == &"arcane"
		armor -= amount * (2.0 if strong else 1.0)
		took = amount * 0.5
		if armor <= 0.0:
			armor = 0.0
			_armor_mi.visible = false
			_horde.armor_off(self, _armor_mi)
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
	_hit_t = maxf(_hit_t, 1.2)
	_horde.boss_roar(self)


## Muere sin que nadie lo mate (estalla contra la puerta, se acaba el día).
func expire(p_flavor: Flavor) -> void:
	if not is_alive():
		return
	spent = true
	_release_look()
	doom(p_flavor, 0.0, false, foe.attack == FoeDef.Attack.BLAST, Vector3.UP)


func _release_look() -> void:
	_bar.visible = false
	_set_tint(Color(1, 1, 1, 0), 0.0)


func burn(dps: float, sec: float, castle: bool = false) -> void:
	if _burn_t <= 0.0 or dps >= _burn_dps:
		_burn_castle = castle
	_burn_dps = maxf(_burn_dps if _burn_t > 0.0 else 0.0, dps)
	_burn_t = maxf(_burn_t, sec)


func chill(k: float, sec: float) -> void:
	_slow = lerpf(1.0, k, lerpf(0.4, 1.0, foe.control))
	_slow_t = maxf(_slow_t, sec)


func freeze(sec: float) -> void:
	_freeze_t = maxf(_freeze_t, sec * foe.control)


func stun(sec: float) -> void:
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
	if state == State.DOOMED:
		_tick_doomed()
		_kit.visible = _body.visible
		if _state_t >= _dur:
			_horde.burst(self)
			return
		_tick_blink(delta)
		_tick_eyes(delta, cam)
		_apply_pose(delta)
		return
	_tick_afflictions(delta)
	if not is_alive():
		return
	var near: bool = global_position.distance_squared_to(cam) < DETAIL_END * DETAIL_END
	if _freeze_t <= 0.0:
		if _stun_t > 0.0:
			_roll = sin(_t * 9.0) * 0.2
			_cross_eyed = 1.0
			_mouth_open = 1.8
		else:
			if _roar_t > 0.0:
				_tick_roar(delta)
			else:
				_think(delta)
			_bump(delta, player)
		_yaw = lerp_angle(_yaw, _target_yaw, minf(delta * 6.0, 1.0))
		rotation.y = _yaw
		if near:
			_tick_blink(delta)
			_look_player = global_position.distance_squared_to(player) < 400.0
			_tick_eyes(delta, cam)
		_apply_pose(delta)
	_slide(delta)
	_paint()
	_lag = maxf(hp / max_hp, _lag - delta * 0.5)
	if _bar.visible:
		_bar.set_instance_shader_parameter(SP_LAG, _lag)
	if _glow_mi.visible:
		var p: float = _glow_power
		if foe.attack == FoeDef.Attack.BLAST:
			# La mecha parpadea más deprisa cuanto más cerca está de reventar.
			p = 1.5 + 0.9 * sin(_t * (34.0 if _swing_t >= 0.0 else 14.0))
		_glow_mi.set_instance_shader_parameter(SP_POWER, p)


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
	_breathe()
	var face: Vector3 = -global_position
	if not _inside and not flying():
		face = -FortLayout.road_dir(road)
	_target_yaw = atan2(-face.x, -face.z)
	if _hit_t <= 0.0:
		_swing_t = 0.0
		_marks = 0


## El golpe: coge aire, se lanza y rebota. Los jefes, cada uno a su manera.
func _swing(delta: float) -> void:
	_swing_t += delta * (0.6 if _slow_t > 0.0 else 1.0)
	var k: float = _swing_t / foe.swing_sec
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
	if k < 0.55:
		var u: float = k / 0.55
		_lean_z = 0.3 * u
		_pitch = 0.3 * u
		_sy = 1.0 - 0.18 * u
		_sx = 1.0 + 0.1 * u
		_bulge_to = 1.2
		_arm_to = foe.arm_windup
		return
	_arm_to = foe.arm_hit
	if _once(1):
		_arm_rot = foe.arm_hit
		_strike()
		if not is_alive():
			return
	var v: float = clampf((k - 0.55) / 0.45, 0.0, 1.0)
	_lean_z = lerpf(-0.55, 0.0, v)
	_pitch = lerpf(-0.4, 0.0, v)
	_sy = lerpf(1.12, 1.0, v)
	_mouth_open = lerpf(2.2, 1.0, v)


## Se aplasta, salta hasta tapar el sol y cae a plomo.
func _pose_slam(k: float) -> void:
	if k < 0.38:
		var u: float = smoothstep(0.0, 0.38, k)
		_sy = 1.0 - 0.34 * u
		_sx = 1.0 + 0.2 * u
		_sz = _sx
		_roll = sin(_t * 40.0) * 0.02 * u
		_bulge_to = 1.35
		_arm_to = foe.arm_windup
	elif k < 0.72:
		var u: float = (k - 0.38) / 0.34
		_py = LEAP / foe.scale * sin(PI * u)
		_sy = 1.2 - 0.1 * u
		_sx = 0.9
		_sz = 0.9
		_mouth_open = 2.9
		_arm_to = foe.arm_windup
		if _once(1):
			_horde.voices.play(CritterVoices.Kind.BOING, center(), 4.0, 0.45)
	else:
		if _once(2):
			_jig_v = -9.0
			_arm_rot = foe.arm_hit
			_strike()
		_arm_to = foe.arm_hit
		_sy = lerpf(0.72, 1.0, (k - 0.72) / 0.28)
		_sx = lerpf(1.18, 1.0, (k - 0.72) / 0.28)
		_sz = _sx


## Tensa la catapulta de la torre, esconde los ojos y la suelta.
func _pose_throw(k: float) -> void:
	if k < 0.55:
		_arm_to = foe.arm_windup
		_pitch = -0.05 * k
		_blink_force = 0.6
		return
	_arm_to = foe.arm_hit if k < 0.8 else 0.0
	if k > 0.6 and _once(1):
		_arm_rot = foe.arm_hit
		_jig_v = -3.0
		_strike()


## Se yergue con las alas abiertas y el pecho encendido, y suelta el chorro.
func _pose_breath(k: float) -> void:
	_wing_open = minf(_wing_open + 0.05, 1.0)
	if k < 0.34:
		var u: float = smoothstep(0.0, 0.34, k)
		_pitch = 0.16 * u
		_lean_z = 0.5 * u
		_sy = 1.0 + 0.06 * u
		_glow_power = 1.0 + 4.0 * u
		_arm_to = foe.arm_windup
		if _once(1):
			_horde.inhale(self)
		return
	_arm_to = foe.arm_hit
	_pitch = -0.12 + 0.02 * sin(_t * 31.0)
	_lean_z = -0.4
	_mouth_open = 2.9
	_glow_power = 4.0
	if k < 0.92:
		_horde.breathe(self, _at_keep(), _once(2))


func _at_keep() -> bool:
	return _inside or flying() or not _horde.fort.gate_up(road)


## El bramido: brazos arriba, alas abiertas y a temblar.
func _tick_roar(delta: float) -> void:
	_roar_t -= delta
	_mouth_open = 2.9
	_sy = 1.08 + 0.03 * sin(_t * 44.0)
	_roll = sin(_t * 38.0) * 0.03
	_pitch = 0.14
	_bulge_to = 1.4
	_arm_to = foe.arm_windup
	_wing_open = minf(_wing_open + delta * 6.0, 1.0)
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
	var speed: float = foe.speed * (_slow if _slow_t > 0.0 else 1.0)
	var step: float = speed * delta
	# El paso se ve a la velocidad a la que va, sin patinar.
	var beat: float = delta * speed / maxf(foe.scale, 0.6)
	if flying():
		_py = 0.0
		_pitch = -0.22
	elif def.gait == CritterDef.Gait.HOP:
		_cycle += beat * 0.55
		var c: float = fmod(_cycle, 1.0)
		if c < 0.22:
			_sy = 1.0 - 0.22 * sin(PI * c / 0.22)
			_sx = 1.0 + 0.11 * sin(PI * c / 0.22)
			step *= 0.35
		else:
			var u: float = (c - 0.22) / 0.78
			_py = def.hop_height * sin(PI * u)
			_sy = 1.0 + 0.14 * cos(PI * u)
			_sx = 1.0 - 0.06 * cos(PI * u)
			_legs_swing = -0.5 * cos(PI * u)
			step *= 1.18
		_sz = _sx
		if c < 0.1 and fmod(_cycle - beat * 0.55, 1.0) > 0.5:
			_jig_v -= 3.0
			_horde.stomp(self)
	else:
		_phase += beat * (9.0 if def.gait == CritterDef.Gait.WADDLE else 7.0)
		_roll = sin(_phase) * (0.15 if def.gait == CritterDef.Gait.WADDLE else 0.05)
		_py = absf(sin(_phase)) * 0.06
		_legs_swing = sin(_phase) * 0.8
		if def.gait == CritterDef.Gait.SLIDE:
			_sz = 1.0 + 0.14 * sin(_phase)
			_sy = 1.0 - 0.07 * sin(_phase)
		if foe.is_boss and signf(sin(_phase)) != signf(sin(_phase - beat * 9.0)):
			_horde.stomp(self)
	_move(dir * minf(step, dist) + _spread * delta)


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


## Pegado al mago: empujón y Reserva que se escapa.
func _bump(delta: float, player: Vector3) -> void:
	_bump_t -= delta
	if _bump_t > 0.0 or flying():
		return
	var d: Vector3 = player - global_position
	if absf(d.y) < 1.6 and Vector2(d.x, d.z).length() < body_radius() + 0.75:
		_bump_t = BUMP_SEC
		_jig_v += 5.0
		_horde.bump_player(self)


## Alas y brazos: los que vuelan aletean; el dragón las lleva plegadas y las abre para impresionar.
func _tick_limbs(delta: float) -> void:
	if not rig.wings.is_empty():
		var fold: float = 0.0
		var beat: float = 0.75
		if flying():
			_flap += delta * (18.0 if _swing_t < 0.0 else 9.0)
		else:
			_flap += delta * lerpf(1.6, 7.0, _wing_open)
			fold = lerpf(1.05, 0.1, smoothstep(0.0, 1.0, _wing_open))
			beat = lerpf(0.06, 0.4, _wing_open)
			_wing_open = maxf(0.0, _wing_open - delta * 0.8)
		var a: float = sin(_flap) * beat
		_wings[0].rotation = Vector3(0.0, -fold, a)
		_wings[1].rotation = Vector3(0.0, fold, -a)
	if not rig.arms.is_empty():
		_arm_rot = lerpf(_arm_rot, _arm_to, minf(delta * 13.0, 1.0))
		var walk: float = 0.0 if foe.attack == FoeDef.Attack.THROW else _legs_swing * 0.4
		_arms[0].rotation.x = _arm_rot + walk
		_arms[1].rotation.x = _arm_rot - walk
	_arm_to = 0.0
	_glow_power = lerpf(_glow_power, 1.0, minf(delta * 3.0, 1.0))


func _apply_pose(delta: float) -> void:
	super(delta)
	if foe == null or _frozen:
		return
	_tick_limbs(delta)
	_model.scale *= foe.scale
	_model.position *= foe.scale


func _show_bar() -> void:
	var on: bool = is_alive() and (hp < max_hp or armor < armor_max or foe.is_boss)
	_bar.visible = on
	if not on:
		return
	_bar.position = Vector3(0.0, (rig.height + 0.45) * foe.scale, 0.0)
	_bar.scale = Vector3.ONE * (2.4 if foe.is_boss else clampf(foe.scale, 0.9, 1.6))
	_bar.set_instance_shader_parameter(SP_HP, clampf(hp / max_hp, 0.0, 1.0))
	_bar.set_instance_shader_parameter(SP_ARMOR, armor / armor_max if armor_max > 0.0 else 0.0)
