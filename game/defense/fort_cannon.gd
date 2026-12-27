class_name FortCannon
extends Node3D
## El cañón desintegrador, sobre el baluarte: el mago se sube con F, tarda en cargarse, se queda
## todo en silencio y revienta: un rayo que barre el campo donde se mire y deshace lo que pilla. Un
## disparo al día. Con piedra se mejora: rayo más ancho y más largo, más daño a los jefes y un aro
## más en la boca. Lo que mata cuenta como del mago.

signal fired
signal released

enum State { READY, CHARGE, HUSH, FIRE, COOL, SPENT }

const PARTS: PackedScene = preload("res://defense/models/warworks.glb")
const BEAM: Shader = preload("res://defense/cannon_beam.gdshader")
const SCORCH: Shader = preload("res://defense/scorch.gdshader")
const GLOW: Shader = preload("res://fx/hd/hd_glow.gdshader")
const CIRCLE: Shader = preload("res://fx/hd/hd_magic_circle.gdshader")
const START_SFX: AudioStream = preload("res://audio/sfx/sfx_charge_orbital_cannon_start_01.ogg")
const LOOP_SFX: AudioStream = preload("res://audio/sfx/amb_charge_orbital_cannon_loop.ogg")
const RING_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_charge_orbital_cannon_ring_01.ogg"),
	preload("res://audio/sfx/sfx_charge_orbital_cannon_ring_02.ogg"),
	preload("res://audio/sfx/sfx_charge_orbital_cannon_ring_03.ogg"),
	preload("res://audio/sfx/sfx_charge_orbital_cannon_ring_04.ogg"),
	preload("res://audio/sfx/sfx_charge_orbital_cannon_ring_05.ogg"),
]
const FULL_SFX: AudioStream = preload("res://audio/sfx/sfx_charge_orbital_cannon_full_01.ogg")
const HUSH_SFX: AudioStream = preload("res://audio/sfx/sfx_cannon_hush_01.ogg")
const FIRE_SFX: AudioStream = preload("res://audio/sfx/sfx_cannon_fire_01.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_nuke_boom_01.ogg")
const SUB_SFX: AudioStream = preload("res://audio/sfx/sfx_sub_tail_02.ogg")
const READY_SFX: AudioStream = preload("res://audio/sfx/sfx_cannon_ready_01.ogg")
const CHARGE_SEC: float = 4.4
const HUSH_SEC: float = 0.55
const COOL_SEC: float = 1.9
## Parada en seco al disparar (s reales).
const STOP_SEC: float = 0.34
const REACH: float = 128.0
const MUZZLE: float = 6.6
## Dónde va el mago, respecto al eje del cañón, y a qué altura sobre él le quedan los ojos: alto y
## por detrás, para ver el rayo entero y no la culata.
const SEAT := Vector3(0.0, 1.75, -4.6)
const EYE: float = 3.35
## Hasta dónde gira y se inclina, y lo deprisa que sigue la mirada: cargando y disparando.
const YAW_MAX: float = 1.13
const PITCH_LOW: float = -0.6
const PITCH_HIGH: float = 0.2
const TURN_AIM: float = 2.6
const TURN_FIRE: float = 0.85
const TICK: float = 0.08
## Por debajo del rayo el suelo hierve: a los que van por tierra les vale con estar debajo.
const UNDER: float = 1.1
const PAST: float = 9.0
const RINGS: int = 4
const FAR: float = 1.0e6
const C_CORE := Color("#b06bff")
const C_HOT := Color(1.9, 1.7, 2.4)
const TRAIL: int = 60
const TRAIL_GAP: float = 0.9

var state: State = State.READY
var level: int = 0
## A cuántos se ha llevado el último disparo.
var toll: int = 0

var _fort: Fortress
var _player: Player
var _cinema: SpellCinema
var _yaw_node: Node3D
var _pitch_node: Node3D
var _seat: Node3D
var _rings: Array[Node3D] = []
var _hot: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _glow: MeshInstance3D
var _seal: MeshInstance3D
var _core: MeshInstance3D
var _sheath: MeshInstance3D
var _halo: MeshInstance3D
var _beam_root: Node3D
var _suck: GPUParticles3D
var _spray: GPUParticles3D
var _smoke: GPUParticles3D
var _light: OmniLight3D
var _splash: OmniLight3D
var _loop: AudioStreamPlayer
var _scorch: MeshInstance3D
var _scorch_mesh: ImmediateMesh
var _scorch_mat: ShaderMaterial
var _trail: Array[Vector4] = []
var _yaw: float = 0.0
var _pitch: float = -0.05
var _kick: float = 0.0
var _kick_v: float = 0.0
var _spin: float = 0.0
var _heat: float = 0.0
var _t: float = 0.0
var _clock: float = 0.0
var _tick_t: float = 0.0
var _rung: int = 0
var _boss_ate: Dictionary[int, float] = {}


func setup(fort: Fortress) -> void:
	_fort = fort
	position = FortLayout.CANNON
	_hot = StandardMaterial3D.new()
	_hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat = _hot.duplicate() as StandardMaterial3D
	_yaw_node = Node3D.new()
	add_child(_yaw_node)
	ModelKit.add(_yaw_node, PARTS, &"Mount", fort.toon)
	_seat = Node3D.new()
	_seat.position = SEAT
	_yaw_node.add_child(_seat)
	_pitch_node = Node3D.new()
	_yaw_node.add_child(_pitch_node)
	ModelKit.add(_pitch_node, PARTS, &"Barrel", fort.toon)
	ModelKit.add(_pitch_node, PARTS, &"Veins", _hot)
	ModelKit.add(_pitch_node, PARTS, &"Core", _core_mat)
	for k: int in RINGS:
		var r := Node3D.new()
		r.position.z = 4.2 + 0.75 * float(k)
		_pitch_node.add_child(r)
		ModelKit.add(r, PARTS, StringName("Ring%d" % k), fort.toon)
		ModelKit.add(r, PARTS, StringName("RingGlow%d" % k), _hot)
		_rings.append(r)
	_glow = HdFx.quad(GLOW, 1.0, 4)
	_glow.position.z = MUZZLE
	(_glow.material_override as ShaderMaterial).set_shader_parameter("color", C_CORE)
	(_glow.material_override as ShaderMaterial).set_shader_parameter("rays", 0.7)
	_pitch_node.add_child(_glow)
	_seal = HdFx.quad(CIRCLE, 1.0, 2)
	_seal.position.z = MUZZLE + 1.6
	_seal.rotation.y = PI
	var sm: ShaderMaterial = _seal.material_override as ShaderMaterial
	sm.set_shader_parameter("color", C_CORE)
	sm.set_shader_parameter("color_hot", Color("#f0e0ff"))
	sm.set_shader_parameter("rune_seed", 71.0)
	sm.set_shader_parameter("ink_alpha", 0.0)
	sm.set_shader_parameter("hollow", 1.0)
	_pitch_node.add_child(_seal)
	_build_beam()
	_build_particles()
	_light = OmniLight3D.new()
	_light.light_color = C_CORE
	_light.omni_range = 17.0
	_light.shadow_enabled = false
	_light.position.z = MUZZLE
	_pitch_node.add_child(_light)
	_splash = OmniLight3D.new()
	_splash.light_color = C_CORE.lightened(0.25)
	_splash.omni_range = 26.0
	_splash.shadow_enabled = false
	_splash.top_level = true
	_splash.visible = false
	add_child(_splash)
	_loop = AudioStreamPlayer.new()
	_loop.bus = &"SFX"
	_loop.stream = LOOP_SFX
	add_child(_loop)
	_add_body()
	refresh(0)
	_show(0.0)


func _add_body() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Fortress.RAIL_LAYER
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = 1.9
	drum.height = 3.0
	c.shape = drum
	c.position.y = -0.5
	body.add_child(c)
	add_child(body)


func _build_beam() -> void:
	_beam_root = Node3D.new()
	_beam_root.position.z = MUZZLE
	_pitch_node.add_child(_beam_root)
	_core = _tube(0.0, 1.0, 70.0, 3)
	_sheath = _tube(1.7, 0.45, 55.0, 2)
	_halo = _tube(4.1, 0.0, 34.0, 5)
	_scorch_mesh = ImmediateMesh.new()
	_scorch_mat = ShaderMaterial.new()
	_scorch_mat.shader = SCORCH
	_scorch = MeshInstance3D.new()
	_scorch.mesh = _scorch_mesh
	_scorch.material_override = _scorch_mat
	_scorch.top_level = true
	_scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scorch.custom_aabb = AABB(Vector3(-50, -5, 20), Vector3(100, 20, 130))
	add_child(_scorch)


## Un tubo de radio y largo 1 a lo largo de +Z desde la boca; se escala al disparar.
func _tube(tint_seed: float, cover: float, speed: float, priority: int) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 24
	mesh.rings = 48
	mesh.cap_top = false
	mesh.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = BEAM
	m.render_priority = priority
	m.set_shader_parameter("color", C_CORE)
	m.set_shader_parameter("seed", tint_seed)
	m.set_shader_parameter("cover", cover)
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("tall", REACH)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.layers = MagicLayer.MAGIC_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = REACH
	# La punta de arriba del cilindro (UV.y = 0) queda en la boca.
	mi.rotation.x = -PI * 0.5
	mi.visible = false
	_beam_root.add_child(mi)
	return mi


func _build_particles() -> void:
	# Lo que chupa la boca mientras carga.
	_suck = HdFx.sparks(150, 1.0, 0.12, PackedColorArray([C_CORE, Color("#8fe6ff"), Color.WHITE]))
	_suck.one_shot = false
	_suck.explosiveness = 0.0
	_suck.lifetime = 0.75
	_suck.local_coords = true
	_suck.position.z = MUZZLE + 0.6
	var pm: ParticleProcessMaterial = _suck.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	pm.emission_sphere_radius = 7.0
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3.ZERO
	pm.radial_accel_min = -30.0
	pm.radial_accel_max = -22.0
	pm.damping_min = 0.0
	pm.damping_max = 0.0
	_pitch_node.add_child(_suck)
	# Lo que salta donde el rayo toca el suelo.
	_spray = HdFx.sparks(220, 26.0, 0.3, PackedColorArray([C_HOT, C_CORE, Color("#5a2ac0")]))
	_spray.one_shot = false
	_spray.explosiveness = 0.0
	_spray.top_level = true
	(_spray.process_material as ParticleProcessMaterial).spread = 70.0
	(_spray.process_material as ParticleProcessMaterial).emission_sphere_radius = 3.0
	add_child(_spray)
	_smoke = HdFx.smoke(26, 2.4, Color(0.42, 0.36, 0.55))
	_smoke.one_shot = false
	_smoke.explosiveness = 0.0
	_smoke.lifetime = 2.4
	_smoke.position.z = MUZZLE - 0.6
	_smoke.emitting = false
	_pitch_node.add_child(_smoke)


func bind(player: Player, cinema: SpellCinema) -> void:
	_player = player
	_cinema = cinema


# --- Las mejoras ----------------------------------------------------------------------------


func refresh(p_level: int) -> void:
	level = p_level
	for k: int in RINGS:
		_rings[k].visible = k <= level - 1 or k == 0


func color() -> Color:
	return C_CORE


## Acaban de mejorarlo: da una vuelta de prueba.
func raise_up() -> void:
	_heat = 0.8
	_kick_v += 2.0


func radius() -> float:
	return _at(_fort.cfg.cannon_radius)


func fire_sec() -> float:
	return _at(_fort.cfg.cannon_sec)


func _at(table: PackedFloat32Array) -> float:
	return table[clampi(level, 0, table.size() - 1)]


# --- El disparo -----------------------------------------------------------------------------


## Un día nuevo: vuelve a estar cargado.
func rearm() -> void:
	release()
	state = State.READY
	toll = 0


func busy() -> bool:
	return state in [State.CHARGE, State.HUSH, State.FIRE, State.COOL]


func ready_to_fire() -> bool:
	return state == State.READY


## Lo que lleva cargado (0..1).
func charge() -> float:
	return clampf(_t / CHARGE_SEC, 0.0, 1.0) if state == State.CHARGE else 0.0


## El mago se sube y empieza a cargar.
func operate() -> bool:
	if state != State.READY or _player == null:
		return false
	_player.mount(_seat)
	_player.rotation.y = _yaw + PI
	state = State.CHARGE
	_t = 0.0
	_rung = 0
	toll = 0
	_boss_ate.clear()
	AudioDirector.play_sfx(START_SFX, -1.0, 0.8)
	_loop.volume_db = -14.0
	_loop.pitch_scale = 0.6
	_loop.play()
	_suck.emitting = true
	return true


## Se baja sin disparar (sólo mientras carga): no se gasta.
func cancel() -> void:
	if state == State.CHARGE:
		state = State.READY
		release()


## Baja al mago y apaga todo, esté como esté.
func release() -> void:
	var was: bool = busy()
	if was:
		state = State.SPENT
	_loop.stop()
	_suck.emitting = false
	_spray.emitting = false
	_smoke.emitting = false
	_splash.visible = false
	_beam(0.0)
	if _cinema:
		_cinema.focus_uv = Vector2.INF
		_cinema.set_charge(-1.0, C_CORE)
	if _player and _player.is_mounted():
		_player.dismount()
	if was:
		released.emit()


func _process(delta: float) -> void:
	_clock += delta
	_t += delta
	match state:
		State.CHARGE:
			_tick_charge(delta)
		State.HUSH:
			if _t >= HUSH_SEC:
				_open_fire()
		State.FIRE:
			_tick_fire(delta)
		State.COOL:
			_shake(0.12 * (1.0 - _t / COOL_SEC), delta)
			_smoke.emitting = _t < COOL_SEC * 0.75
			if _t >= COOL_SEC:
				release()
	_follow(delta)
	_kick_v += (-_kick * 70.0 - _kick_v * 9.0) * minf(delta, 0.04)
	_kick += _kick_v * minf(delta, 0.04)
	var want: float = 0.12 if state == State.READY else 0.0
	if state == State.CHARGE:
		want = 0.25 + 0.75 * charge()
	elif state in [State.HUSH, State.FIRE]:
		want = 1.0
	_heat = move_toward(_heat, want, delta * (3.0 if want > _heat else 0.6))
	_show(delta)
	if not _trail.is_empty():
		_draw_trail()


## El cañón sigue la mirada del mago con su peso; al disparar, mucho más despacio.
func _follow(delta: float) -> void:
	if _player == null or not _player.is_mounted():
		_pitch = lerpf(_pitch, 0.1 if state == State.SPENT else -0.05, minf(delta * 1.2, 1.0))
	else:
		var look: float = clampf(angle_difference(PI, _player.rotation.y), -YAW_MAX, YAW_MAX)
		_player.rotation.y = PI + look
		var up: float = clampf(_aim_pitch(_player.gaze_pitch()), PITCH_LOW, PITCH_HIGH)
		var turn: float = (TURN_FIRE if state == State.FIRE else TURN_AIM) * delta
		if state != State.HUSH:
			_yaw = move_toward(_yaw, look, turn)
			_pitch = move_toward(_pitch, up, turn)
	_yaw_node.rotation.y = _yaw
	# +Z hacia delante: inclinar hacia abajo es girar en positivo sobre X.
	_pitch_node.rotation.x = -_pitch
	_pitch_node.position = _pitch_node.basis.z * -_kick
	if _cinema and state in [State.CHARGE, State.HUSH, State.FIRE]:
		_cinema.focus_uv = _cinema.screen_uv(_glow.global_position)


## Lo que hay que inclinar el cañón para dar donde mira el mago, que mira desde más arriba.
func _aim_pitch(gaze: float) -> float:
	var flat: float = REACH
	if gaze < -0.01:
		flat = minf(REACH, (global_position.y + EYE) / tan(-gaze) + SEAT.z)
	flat = maxf(flat, 6.0)
	return atan2(EYE + tan(gaze) * (flat - SEAT.z), flat)


func _tick_charge(delta: float) -> void:
	var k: float = charge()
	_loop.pitch_scale = lerpf(0.6, 1.7, k * k)
	_loop.volume_db = lerpf(-14.0, 0.0, k)
	_shake(0.1 + 0.42 * k * k, delta)
	if _cinema:
		_cinema.set_charge(0.2 + 0.8 * k, C_CORE)
	# Un aro que encaja, y una nota, en cada quinto de la carga.
	if _rung < RING_SFX.size() and k * float(RING_SFX.size()) >= float(_rung) + 0.6:
		AudioDirector.play_sfx(RING_SFX[_rung], -1.0, 0.9)
		_kick_v += 0.5
		_rung += 1
	if k >= 1.0:
		state = State.HUSH
		_t = 0.0
		_loop.stop()
		_suck.emitting = false
		AudioDirector.play_sfx(FULL_SFX, 1.0, 0.8)
		AudioDirector.play_sfx(HUSH_SFX, 0.0)


func _open_fire() -> void:
	state = State.FIRE
	_t = 0.0
	_tick_t = 0.0
	fired.emit()
	_kick_v = 13.0
	var uv := Vector2(0.5, 0.45)
	if _cinema:
		uv = _cinema.screen_uv(_glow.global_position)
		_cinema.set_charge(-1.0, C_CORE)
		_cinema.focus_uv = Vector2.INF
		_cinema.play_blast(uv, C_CORE)
	HitStop.trigger(get_tree(), STOP_SEC, 0.03)
	var cam: CameraRig = _camera()
	if cam:
		cam.recoil(2.5)
		cam.add_trauma(1.0)
	AudioDirector.play_sfx(FIRE_SFX, 3.0, 0.85)
	AudioDirector.play_sfx(BOOM_SFX, 1.0, 0.8)
	AudioDirector.play_sfx(SUB_SFX, 2.0, 0.8)
	ScreenDistortion.shock(_glow.global_position, 30.0, 1.0, 0.9)
	_spray.emitting = true
	_splash.visible = true


func _tick_fire(delta: float) -> void:
	var sec: float = fire_sec()
	var open: float = 1.0 + 0.9 * exp(-_t * 9.0)
	var close: float = smoothstep(sec, sec - 0.25, _t)
	var at: Vector3 = _aim_end()
	_beam(radius() * smoothstep(0.0, 0.06, _t) * open * close, at)
	_shake(0.75 * close, delta)
	# El campo se queda a oscuras: sólo hay rayo.
	if _cinema:
		_cinema.set_charge(0.75 * close if _t < sec - 0.05 else -1.0, C_CORE)
	_kick_v += 1.6 * delta * 60.0 * 0.35
	_spray.global_position = at + Vector3.UP * 0.4
	_splash.global_position = at + Vector3.UP * 3.0
	_splash.light_energy = 7.0 * close * HdFx.flash_scale
	_scar(at)
	_tick_t -= delta
	if _tick_t <= 0.0:
		_tick_t += TICK
		_burn_all(at, TICK)
	if _t >= sec:
		state = State.COOL
		_t = 0.0
		_beam(0.0)
		_spray.emitting = false
		_splash.visible = false
		AudioDirector.play_sfx(READY_SFX, -4.0, 0.55)


## Dónde muere el rayo: en el suelo, en la roca o donde ya no alcanza.
func _aim_end() -> Vector3:
	var from: Vector3 = _pitch_node.global_position
	var dir: Vector3 = _pitch_node.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from + dir * MUZZLE, from + dir * REACH, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else from + dir * REACH


func _burn_all(at: Vector3, step: float) -> void:
	var from: Vector3 = _pitch_node.global_position
	var a := Vector2(from.x, from.z)
	var flat: Vector2 = Vector2(at.x, at.z) - a
	var dir: Vector2 = flat.normalized()
	var reach: float = flat.length() + PAST
	var wide: float = radius()
	for f: Foe in _fort.horde.standing():
		var c: Vector3 = f.center()
		var off: Vector2 = Vector2(c.x, c.z) - a
		var along: float = off.dot(dir)
		if along < 0.0 or along > reach + f.body_radius():
			continue
		if absf(off.cross(dir)) > wide * UNDER + f.body_radius() * 0.8:
			continue
		if f.flying():
			var near: Vector3 = Geometry3D.get_closest_point_to_segment(c, from, at)
			if near.distance_to(c) > wide * 1.6 + f.body_radius():
				continue
		if f.foe.is_boss:
			_bite_boss(f, step)
			continue
		_fort.horde.disintegrate(f, FAR)
		toll += 1


## A un jefe le quita, como mucho, una parte de su vida por disparo.
func _bite_boss(f: Foe, step: float) -> void:
	var most: float = _at(_fort.cfg.cannon_boss)
	var had: float = _boss_ate.get(f.life_id, 0.0)
	var share: float = minf(most * step / (fire_sec() * 0.6), most - had)
	if share <= 0.0:
		return
	_boss_ate[f.life_id] = had + share
	_fort.horde.disintegrate(f, f.max_hp * share)


# --- Lo que se ve ---------------------------------------------------------------------------


func _camera() -> CameraRig:
	return _player.get_camera() as CameraRig if _player else null


## Mantiene la sacudida en `amount` (la cámara la va gastando).
func _shake(amount: float, delta: float) -> void:
	var cam: CameraRig = _camera()
	if cam and _player.is_mounted():
		cam.add_trauma((cam.decay * delta) * clampf(amount * 1.6, 0.0, 1.0))


func _show(delta: float) -> void:
	var k: float = _heat
	_spin += delta * lerpf(0.25, 15.0, k * k)
	for i: int in RINGS:
		_rings[i].rotation.z = _spin * (1.0 if i % 2 == 0 else -0.8) / (1.0 + 0.25 * float(i))
		# Al cargar se abren hacia la punta; al callarse todo, se juntan de golpe.
		var spread: float = 0.75 * (1.0 + 0.35 * k) if state != State.HUSH else 0.3
		var z: float = 4.2 + spread * float(i) + 0.9 * k
		_rings[i].position.z = lerpf(_rings[i].position.z, z, minf(delta * 9.0, 1.0))
	var beat: float = 0.85 + 0.15 * sin(_clock * lerpf(2.0, 40.0, k))
	var hue: Color = C_CORE.lerp(Color("#d9b8ff"), k * 0.5)
	_hot.albedo_color = hue * (0.35 + 1.7 * k * beat)
	_core_mat.albedo_color = C_CORE * (0.45 + 0.75 * k * beat)
	var size: float = 0.4 + 5.5 * k * k * beat
	if state == State.HUSH:
		size *= maxf(0.12, 1.0 - _t / HUSH_SEC)
	elif state == State.FIRE:
		size = radius() * 2.2 * (1.0 + 0.9 * exp(-_t * 8.0))
	elif state == State.COOL or state == State.SPENT:
		size *= 0.4
	_glow.scale = Vector3.ONE * size
	(_glow.material_override as ShaderMaterial).set_shader_parameter(
		"intensity", (0.3 + 1.3 * k) * HdFx.flash_scale
	)
	_light.light_energy = 6.0 * k * k * beat
	var seal: float = (
		charge() if state == State.CHARGE else float(state in [State.HUSH, State.FIRE])
	)
	_seal.visible = seal > 0.02
	_seal.scale = Vector3.ONE * (3.0 + 5.0 * seal) * (1.35 if state == State.FIRE else 1.0)
	var sm: ShaderMaterial = _seal.material_override as ShaderMaterial
	sm.set_shader_parameter("appear", seal)
	sm.set_shader_parameter("spin", _spin * 0.35)
	sm.set_shader_parameter("intensity", 0.45 + 0.5 * seal)


## El rayo, con `r` m de radio, hasta `at`. Con 0 se apaga.
func _beam(r: float, at: Vector3 = Vector3.ZERO) -> void:
	var on: bool = r > 0.02
	for mi: MeshInstance3D in [_core, _sheath, _halo]:
		mi.visible = on
	if not on:
		return
	var from: Vector3 = _pitch_node.global_position + _pitch_node.global_basis.z * MUZZLE
	var l: float = maxf(from.distance_to(at) + 1.5, 2.0)
	var pulse: float = 1.0 + 0.07 * sin(_clock * 47.0)
	var widths: PackedFloat32Array = [0.55, 0.92, 1.3]
	var lights: PackedFloat32Array = [1.0, 0.7, 0.4]
	var tubes: Array[MeshInstance3D] = [_core, _sheath, _halo]
	for i: int in tubes.size():
		var w: float = r * widths[i] * pulse
		tubes[i].scale = Vector3(w, l, w)
		tubes[i].position.z = l * 0.5
		var m: ShaderMaterial = tubes[i].material_override as ShaderMaterial
		m.set_shader_parameter("tall", l)
		m.set_shader_parameter("intensity", lights[i] * lerpf(0.7, 1.0, HdFx.flash_scale))


## El surco: se va apuntando por dónde pasa la punta del rayo.
func _scar(at: Vector3) -> void:
	if at.y > Valley.ground_height(at.x, at.z) + 1.5:
		return
	var p := Vector3(at.x, Valley.ground_height(at.x, at.z) + 0.16, at.z)
	if not _trail.is_empty():
		var last: Vector4 = _trail[-1]
		if Vector3(last.x, last.y, last.z).distance_to(p) < TRAIL_GAP:
			return
	_trail.append(Vector4(p.x, p.y, p.z, _clock))
	if _trail.size() > TRAIL:
		_trail.pop_front()


func _draw_trail() -> void:
	_scorch_mat.set_shader_parameter("now", _clock)
	if _clock - _trail[-1].w > 9.0:
		_trail.clear()
		_scorch_mesh.clear_surfaces()
		return
	if state != State.FIRE or _trail.size() < 2:
		return
	_scorch_mesh.clear_surfaces()
	_scorch_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var along: float = 0.0
	for i: int in _trail.size():
		var v: Vector4 = _trail[i]
		var p := Vector3(v.x, v.y, v.z)
		var a: Vector4 = _trail[maxi(i - 1, 0)]
		var b: Vector4 = _trail[mini(i + 1, _trail.size() - 1)]
		var d: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
		var side: Vector3 = d.cross(Vector3.UP) * radius() * 1.15
		along += Vector3(v.x - a.x, 0.0, v.z - a.z).length()
		for s: float in [-1.0, 1.0]:
			_scorch_mesh.surface_set_uv2(Vector2(v.w, 0.0))
			_scorch_mesh.surface_set_uv(Vector2(0.5 + 0.5 * s, along * 0.35))
			var q: Vector3 = p + side * s
			_scorch_mesh.surface_add_vertex(
				Vector3(q.x, Valley.ground_height(q.x, q.z) + 0.16, q.z)
			)
	_scorch_mesh.surface_end()
