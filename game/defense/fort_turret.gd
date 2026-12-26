class_name FortTurret
extends Node3D
## Una torreta sobre una torre de esquina: busca al bicho que más cerca está de hacer daño, se gira
## hacia él y dispara lo suyo (`TurretDef`): Brasas quema, Escarcha frena a un grupo, Trueno salta
## de uno a otro y Roca lanza un peñasco en parábola. Sin construir se ve sólo el solar.

const LEVEL_SCALE: float = 0.12
const HEAD_Y: float = 1.15
const SHOTS: int = 4
const ARC_LIFE: float = 0.28


class Shot:
	extends RefCounted
	var mesh: MeshInstance3D
	var foe: Foe
	var life: int = 0
	var from: Vector3
	var to: Vector3
	var t: float = -1.0
	var sec: float = 0.5


var fort: Fortress
var index: int = 0
var def: TurretDef
var level: int = 0

var _plot: MeshInstance3D
var _base: MeshInstance3D
var _head: Node3D
var _arm: MeshInstance3D
var _glow: MeshInstance3D
var _rings: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _shots: Array[Shot] = []
var _hush_t: float = 0.0
var _cool: float = 0.0
var _kick: float = 0.0
var _t: float = 0.0
var _look: float = 0.0
var _shot_mat: StandardMaterial3D
var _built: int = -1


func setup(p_fort: Fortress, i: int) -> void:
	fort = p_fort
	index = i
	transform = FortLayout.corner_frame(i)
	position.y = FortLayout.WALK_Y
	_look = PI
	_plot = ModelKit.add(self, Fortress.ENGINES, &"Plot", fort.toon)
	_base = ModelKit.add(self, Fortress.ENGINES, &"Base", fort.toon)
	_head = Node3D.new()
	_head.name = "Head"
	_head.position.y = HEAD_Y
	add_child(_head)
	for k: int in 4:
		var ring: MeshInstance3D = ModelKit.add(self, Fortress.ENGINES, &"Ring", fort.toon)
		ring.position.y = 0.32 + 0.2 * float(k)
		ring.scale = Vector3.ONE * 0.94
		_rings.append(ring)
	_light = OmniLight3D.new()
	_light.omni_range = 6.0
	_light.position.y = 2.6
	_light.shadow_enabled = false
	add_child(_light)
	_shot_mat = StandardMaterial3D.new()
	_shot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k: int in SHOTS:
		var s := Shot.new()
		s.mesh = MeshInstance3D.new()
		s.mesh.top_level = true
		s.mesh.visible = false
		s.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s.mesh)
		_shots.append(s)


func refresh(type: int, p_level: int) -> void:
	level = p_level
	def = fort.cfg.turrets[type] if type >= 0 and level > 0 else null
	var on: bool = def != null
	_plot.visible = not on
	_base.visible = on
	_head.visible = on
	_light.visible = on
	for k: int in _rings.size():
		_rings[k].visible = on and k < level
	if not on:
		_built = -1
		return
	_light.light_color = def.color
	_light.light_energy = 0.8
	_head.scale = Vector3.ONE * (1.0 + LEVEL_SCALE * float(level - 1))
	if _built != type:
		_built = type
		_mount()


func _mount() -> void:
	for c: Node in _head.get_children():
		c.queue_free()
	_arm = null
	_glow = null
	var parts: Array[StringName] = [&"Ember", &"Frost", &"Storm", &"Rock"]
	ModelKit.add(_head, Fortress.ENGINES, parts[def.kind], fort.toon)
	var shot: Mesh = null
	if def.kind == TurretDef.Kind.ROCK:
		_arm = ModelKit.add(
			_head, Fortress.ENGINES, &"RockArm", fort.toon, Vector3(0.0, 0.95, -0.1)
		)
		shot = ModelKit.mesh(Fortress.ENGINES, &"Boulder")
	else:
		_glow = ModelKit.add(
			_head, Fortress.ENGINES, StringName("%sGlow" % parts[def.kind]), fort.glow
		)
		var ball := SphereMesh.new()
		ball.radius = 0.26
		ball.height = 0.52
		ball.radial_segments = 12
		ball.rings = 6
		shot = ball
	_shot_mat.albedo_color = def.color.lightened(0.35) * 2.2
	for s: Shot in _shots:
		s.mesh.mesh = shot
		s.mesh.material_override = (
			fort.toon as Material if def.kind == TurretDef.Kind.ROCK else _shot_mat
		)
		s.mesh.scale = Vector3.ONE * (1.7 if def.kind == TurretDef.Kind.ROCK else 1.0)


func muzzle() -> Vector3:
	return global_position + Vector3.UP * (HEAD_Y + 1.4 * _head.scale.y)


func power() -> float:
	return (
		def.power * fort.cfg.turret_power[level - 1] * fort.hand_damage * fort.run.dream(&"turrets")
	)


## Muda durante `sec` segundos (el bramido de un jefe).
func hush(sec: float) -> void:
	_hush_t = maxf(_hush_t, sec)


func interval() -> float:
	return def.interval_sec / (fort.cfg.turret_haste[level - 1] * fort.run.dream(&"turret_haste"))


func _process(delta: float) -> void:
	_t += delta
	if def == null:
		return
	_tick_shots(delta)
	_hush_t -= delta
	if _hush_t > 0.0:
		# Aturdida: la cabeza da vueltas y se apaga.
		_head.rotation.y += delta * 5.0
		_light.light_energy = 0.1
		return
	_cool -= delta
	_kick = maxf(0.0, _kick - delta * 3.0)
	var foe: Foe = _pick()
	if foe:
		var d: Vector3 = foe.global_position - global_position
		_look = lerp_angle(_look, atan2(-d.x, -d.z) - global_rotation.y, minf(delta * 8.0, 1.0))
		if _cool <= 0.0:
			_cool = interval()
			_fire(foe)
	else:
		_look += sin(_t * 0.5) * delta * 0.25
	_head.rotation.y = _look
	_head.position.y = HEAD_Y + (sin(_t * 1.7) * 0.05 if _arm == null else 0.0)
	if _arm:
		_arm.rotation.x = lerpf(0.0, -1.5, smoothstep(0.0, 1.0, _kick))
	if _glow:
		_glow.scale = Vector3.ONE * (1.0 + 0.06 * sin(_t * 6.0) + _kick * 0.35)
	_light.light_energy = 0.8 + _kick * 2.0


## De los que tiene a tiro, el que más cerca está de la muralla (y el que ya la golpea, antes).
func _pick() -> Foe:
	var best: Foe = null
	var best_k: float = INF
	for f: Foe in fort.horde._alive:
		if not f.is_alive() or (f.flying() and not def.hits_air):
			continue
		if f.global_position.distance_to(global_position) > def.radius:
			continue
		var k: float = f.left_to_go()
		if def.kind == TurretDef.Kind.FROST and f._slow_t > 0.4:
			k += 20.0
		if k < best_k:
			best_k = k
			best = f
	return best


func _fire(foe: Foe) -> void:
	_kick = 1.0
	if def.shot_sfx:
		AudioDirector.play_sfx(
			def.shot_sfx,
			-20.0 if fort.horde.player_position().distance_to(global_position) > 25.0 else -14.0,
			randf_range(0.95, 1.1)
		)
	if def.kind == TurretDef.Kind.STORM:
		var col: Color = def.color * 1.8
		fort.target.draw_bolt(muzzle(), foe.center(), 0.14, col, ARC_LIFE)
		fort.smite(foe, power(), Critter.Flavor.BOLT, &"bolt", Vector3.UP)
		fort.target.shock_chain(foe, def.jumps + int(level >= 3), power() * 0.7, col, [foe], true)
		return
	for s: Shot in _shots:
		if s.t >= 0.0:
			continue
		s.t = 0.0
		s.foe = foe
		s.life = foe.life_id
		s.from = muzzle()
		s.to = foe.center()
		s.sec = maxf(0.12, s.from.distance_to(s.to) / def.shot_speed)
		s.mesh.global_position = s.from
		s.mesh.visible = true
		return


func _tick_shots(delta: float) -> void:
	for s: Shot in _shots:
		if s.t < 0.0:
			continue
		s.t += delta / s.sec
		if s.foe.is_alive() and s.foe.life_id == s.life:
			s.to = s.foe.center()
		var p: Vector3 = s.from.lerp(s.to, minf(s.t, 1.0))
		if def.kind == TurretDef.Kind.ROCK:
			p.y += sin(minf(s.t, 1.0) * PI) * 7.0
			s.mesh.rotation += Vector3(5.0, 3.0, 0.0) * delta
		s.mesh.global_position = p
		if s.t >= 1.0:
			s.t = -1.0
			s.mesh.visible = false
			_land(s)


func _land(s: Shot) -> void:
	var flavor: Critter.Flavor = Critter.Flavor.FIRE
	var element: StringName = &"spark"
	if def.kind == TurretDef.Kind.FROST:
		flavor = Critter.Flavor.FROST
		element = &"frost"
	elif def.kind == TurretDef.Kind.ROCK:
		flavor = Critter.Flavor.EARTH
		element = &"earth"
	var hits: Array[Foe] = []
	if def.splash > 0.0:
		hits = fort.horde.foes_near(s.to, def.splash)
	elif s.foe.is_alive() and s.foe.life_id == s.life:
		hits = [s.foe]
	for f: Foe in hits:
		if def.kind == TurretDef.Kind.FROST:
			f.chill(def.slow, def.slow_sec)
		elif def.kind == TurretDef.Kind.EMBER:
			f.burn(power() * 0.3, 2.0, true)
		else:
			f.stun(0.35)
		fort.smite(f, power(), flavor, element, s.to - s.from)
	fort.horde.puff(s.to, def.kind, def.splash)
