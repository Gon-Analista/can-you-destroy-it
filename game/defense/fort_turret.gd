class_name FortTurret
extends Node3D
## Una torreta sobre una torre de esquina: busca al bicho que más cerca está de hacer daño, se gira
## hacia él y dispara lo suyo (`TurretDef`): Brasas quema, Escarcha frena a un grupo, Trueno salta
## de uno a otro y Roca lanza un peñasco en parábola. Sin construir se ve sólo el solar.

const LEVEL_SCALE: float = 0.12
const HEAD_Y: float = 1.15
const SHOTS: int = 4
const ARC_LIFE: float = 0.28
## El elemento de cada torreta (en el orden de `TurretDef.Kind`): decide contra qué escudos puede.
const ELEMENTS: Array[StringName] = [&"spark", &"frost", &"bolt", &"earth"]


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
## Por dónde va su obra (0..1); a partir de 1, terminada. `_new_ring`: el aro que estrena.
var _work: float = 2.0
var _from_zero: bool = true
var _new_ring: int = 0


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


## Se acaba de construir (o de mejorar): las piezas se montan delante del mago.
func raise_up() -> void:
	_work = 0.0
	_from_zero = level == 1
	_new_ring = level - 1
	_plot.visible = _from_zero
	_pose_work()


func working() -> bool:
	return _work < 1.0


## Recién hecha: la peana brota de la piedra, los aros caen y se clavan y la cabeza baja girando
## hasta asentarse. Al mejorar, la cabeza salta para dejar sitio al aro nuevo.
func _pose_work() -> void:
	var land: float = FortWorks.LAND
	var head: float = HEAD_Y
	var turn: float = 0.0
	var grow: float = 1.0 + LEVEL_SCALE * float(level - 1)
	if _from_zero:
		var up: float = FortWorks.snap(_work, 0.18, 0.46)
		_base.position.y = lerpf(-1.3, 0.0, up)
		_base.scale = Vector3(1.0, lerpf(0.75, 1.0, up), 1.0)
		var fall: float = clampf((_work - 0.42) / (land - 0.42), 0.0, 1.0)
		head = lerpf(HEAD_Y + 4.2, HEAD_Y, fall * fall)
		turn = (1.0 - fall) * -9.0
		grow *= smoothstep(0.0, 0.35, fall)
	else:
		var u: float = clampf((_work - 0.12) / (land - 0.12), 0.0, 1.0)
		head = HEAD_Y + 2.1 * sin(PI * pow(u, 0.7))
		turn = TAU * smoothstep(0.0, 1.0, u)
		# El tamaño nuevo se nota en el aire.
		grow = lerpf(grow - LEVEL_SCALE, grow, FortWorks.snap(u, 0.3, 0.7))
	# Al tocar, se aplasta y rebota.
	var after: float = maxf(0.0, _work - land) / (1.0 - land)
	var squash: float = 0.24 * exp(-after * 5.0) * cos(after * 16.0) if _work >= land else 0.0
	_head.position.y = head
	_head.scale = Vector3(1.0 + squash * 0.6, 1.0 - squash, 1.0 + squash * 0.6) * maxf(grow, 0.01)
	_head.rotation.y = _look + turn
	for k: int in _rings.size():
		var y: float = 0.32 + 0.2 * float(k)
		if k == _new_ring:
			var drop: float = clampf((_work - 0.4) / 0.24, 0.0, 1.0)
			_rings[k].visible = drop > 0.0
			_rings[k].position.y = y + (1.0 - drop * drop) * 2.4
			_rings[k].rotation.y = (1.0 - drop) * 6.0
			_rings[k].scale = Vector3.ONE * lerpf(1.5, 0.94, drop)
	_light.light_energy = 0.8 * smoothstep(0.4, land, _work)
	if _glow:
		_glow.scale = Vector3.ONE * smoothstep(land - 0.05, land + 0.16, _work)
	if _work < 1.0:
		return
	_plot.visible = false
	_base.position.y = 0.0
	_base.scale = Vector3.ONE
	_head.scale = Vector3.ONE * grow
	for ring: MeshInstance3D in _rings:
		ring.rotation.y = 0.0
		ring.scale = Vector3.ONE * 0.94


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
	if _work < 1.0:
		_work += delta / FortWorks.SEC
		_pose_work()
		return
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
		if f.ward.is_up() and f.ward.element != ELEMENTS[def.kind]:
			# Contra ese escudo no puede: sólo si no hay otro.
			k += 200.0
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
