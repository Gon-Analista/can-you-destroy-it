class_name StoneTitan
extends SpellArt
## Titán de Piedra (Tierra): el prado se abre y sale un gigante de roca que te mira, ruge y se da
## la vuelta hacia el cristal. Sus puños son tus manos: cada clic (o mantenido) manda uno a donde
## miras, por lejos que esté, porque sus piezas flotan sueltas unidas por hilos de tierra viva. Al
## acabar los golpes (tecla, tiempo o ya dados todos) arranca una montaña del valle, la levanta
## sobre su cabeza y la tira donde mires, mientras tú vuelves a lanzar. Después se desmorona.
## Las medidas del cuerpo van en tallas (`_size`): 1 es, más o menos, medio pecho.

enum Phase { NONE, RISE, FIGHT, LIFT, THROW, CRUMBLE }

const GLOW_SHADER: Shader = preload("res://fx/hd/hd_glow.gdshader")
const ROAR_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_roar_01.ogg")
const SWING_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_swing_01.ogg")
const PUNCH_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_punch_01.ogg")
const LIFT_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_lift_01.ogg")
const BOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_burst_01.ogg")
const CRUMBLE_SFX: AudioStream = preload("res://audio/sfx/sfx_titan_crumble_01.ogg")
## Talla (m): parte de la distancia al blanco (que quepa en pantalla), y tope a nivel 1 y a 15.
## Si algún cristal lo taparía ahí, se acerca (`NEARER`) y encoge lo mismo: en pantalla ocupa igual.
const SIZE_BY_FAR: float = 0.115
const SIZE_MIN: float = 1.6
const NEARER: Array[float] = [1.0, 0.85, 0.7, 0.58, 0.48, 0.4, 0.32]
const SIZE_MAX := Vector2(18.0, 26.0)
## Sitio: cuánto del camino al blanco y cuánto a la derecha, para no taparlo.
const STAND := Vector2(0.76, 0.37)
## Cuánto se vuelve hacia el mago mientras pelea (0: de perfil; 1: de frente): se le ven la
## cara y el pecho, no la espalda.
const TO_CAMERA: float = 0.78
## Segundos que tarda en salir y a partir de cuándo se da la vuelta.
const RISE_SEC: float = 1.7
const TURN_AT: float = 1.05
const DEPTH: float = 5.0
## Puñetazo: segundos de coger impulso, de ir, de quedarse clavado y de volver.
const WIND_UP: float = 0.27
const STRIKE: float = 0.1
const STUCK: float = 0.17
const BACK: float = 0.38
## Lo que crece el puño al llegar: se tiene que ver enorme contra el cristal.
const FIST_GROW: float = 1.75
## Los golpes se reparten alrededor de la mira: metros a nivel 1 y a nivel 15. En un solo hoyo, el
## daño de los niveles altos se perdería.
const SCATTER := Vector2(6.0, 27.0)
const LIFT_SEC: float = 1.5
const THROW_SEC: float = 0.62
const CRUMBLE_SEC: float = 1.9
## Medio ancho de la montaña, en tallas, y altura a la que la levanta.
const PEAK: float = 1.7
const PEAK_UP: float = 4.8
## Reparto del daño: los puñetazos (entre los que tocan por nivel) y la montaña.
const PUNCH_SHARE: float = 0.6
## El último puñetazo vale por varios: congela más, suena más y abre más.
const LAST: float = 3.0
## Segundos que se para el mundo con cada puñetazo y con el último, y lo que dura su fogonazo.
const FREEZE := Vector2(0.055, 0.16)
const FLASH_SEC: float = 0.38
const PEAK_SHARE: float = 0.22
const ROCK_SHARE: float = 0.18
## La montaña se parte al caer y sus peñas siguen golpeando alrededor: cuántas, segundos hasta la
## primera y entre una y otra.
const ROCKS: int = 8
const ROCK_FIRST: float = 0.16
const ROCK_EVERY: float = 0.11
## Púas de roca que brotan donde cae la montaña, y lo que duran.
const SPIKES: int = 11
const SPIKES_SEC: float = 3.6
const HEAD_AT := Vector3(0.0, 1.78, -0.25)
const HEAD: float = 1.15
## Peñas que le dan vueltas, arrancadas del prado al salir.
const ORBIT: int = 14
const CHEST_AT: float = 1.75
const SHOULDER_AT := Vector3(1.75, 0.62, 0.05)
const LEVITATE: float = 0.09

var phase: Phase = Phase.NONE
## Puñetazos lanzados.
var punches: int = 0
var _hold: Array[bool] = [false, false]
var _age: float = 0.0
var _clock: float = 0.0
var _size: float = 10.0
var _base: Vector3
## Hacia dónde mira (plano), y lo que se inclina y gira el torso con cada golpe.
var _face: Vector3 = Vector3.FORWARD
var _twist: float = 0.0
var _parts: Dictionary[StringName, MeshInstance3D] = {}
var _mats: Array[ShaderMaterial] = []
var _threads: Array[MeshInstance3D] = []
var _eyes: Array[MeshInstance3D] = []
var _heart: MeshInstance3D
var _orbit: Array[MeshInstance3D] = []
## 0..1: lo encendido que está. Sale frío y cada golpe le abre más vetas; con la montaña, arde.
var _fury: float = 0.0
## 0..1: lo abierta que tiene la boca.
var _jaw: float = 0.0
var _dust: Array[GPUParticles3D] = []
var _bits: Array[GPUParticles3D] = []
var _next_puff: int = 0
## Por mano: segundos del golpe en curso (-1: quieta), blanco, si ya ha dado, y dónde está.
var _swing: PackedFloat32Array = PackedFloat32Array([-1.0, -1.0])
var _goal: Array[Dictionary] = [{}, {}]
var _landed: Array[bool] = [true, true]
var _fists: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _aims: PackedVector3Array = PackedVector3Array([Vector3.FORWARD, Vector3.FORWARD])
var _next_hand: int = 0
## Fogonazo de cada puño al dar: segundos (-1: ninguno) y si era el último.
var _flash_age: PackedFloat32Array = PackedFloat32Array([-1.0, -1.0])
var _flash_big: Array[bool] = [false, false]
var _flashes: Array[MeshInstance3D] = []
## Mano que lleva el último puñetazo (-1: aún no toca).
var _last_side: int = -1
var _peak_from: Vector3
var _target: Dictionary = {}
var _spikes: Array[MeshInstance3D] = []
var _spike_dirs: PackedVector3Array = PackedVector3Array()
var _spike_at: Vector3
var _spike_long: float = 10.0
var _spike_age: float = -1.0
## Peñas que ya han caído (`ROCKS`: todas).
var _rocks: int = ROCKS
## Al desmoronarse, la velocidad y el giro de cada pieza.
var _fall: Dictionary[StringName, Vector3] = {}


func _ready() -> void:
	top_level = true
	for part: StringName in [&"head", &"jaw", &"chest", &"peak"]:
		_add_part(part, StringName("titan_" + part))
	for side: int in 2:
		for part: StringName in [&"shoulder", &"arm", &"forearm", &"fist"]:
			_add_part(_key(part, side), StringName("titan_" + part))
	for i: int in 2:
		var thread: MeshInstance3D = SpellArt.ribbon(2, 4)
		SpellArt.mat(thread).set_shader_parameter(&"color", def.color)
		SpellArt.mat(thread).set_shader_parameter(&"hot", def.hot)
		SpellArt.mat(thread).set_shader_parameter(&"seed", float(i) * 4.0)
		add_child(thread)
		_threads.append(thread)
		_eyes.append(_glow(0.75))
		_flashes.append(_glow(1.0))
		var dust: GPUParticles3D = HdFx.smoke(34, 8.0, Color(0.66, 0.54, 0.4))
		dust.lifetime = 2.4
		dust.top_level = true
		add_child(dust)
		_dust.append(dust)
	for i: int in 3:
		var bits: GPUParticles3D = SpellModel.bits(
			&"bits_rock", 44, 2.0, Color(0.72, 0.57, 0.4), Color(0.42, 0.32, 0.22)
		)
		(bits.material_override as ShaderMaterial).set_shader_parameter(&"behind_hands", 1.0)
		bits.top_level = true
		add_child(bits)
		_bits.append(bits)
	_heart = _glow(0.35)
	for i: int in SPIKES:
		var spike: MeshInstance3D = _rock(&"rock_bloom" if i % 4 == 0 else &"titan_shoulder")
		_spikes.append(spike)
	_spike_dirs.resize(SPIKES)
	for i: int in ORBIT:
		_orbit.append(_rock(&"boulder" if i % 3 > 0 else &"stone"))
	set_process(false)


func _glow(rays: float) -> MeshInstance3D:
	var g: MeshInstance3D = HdFx.quad(GLOW_SHADER, 2.0, 9)
	SpellArt.mat(g).set_shader_parameter(&"color", def.color)
	SpellArt.mat(g).set_shader_parameter(&"rays", rays)
	g.top_level = true
	g.visible = false
	add_child(g)
	return g


func _rock(model: StringName) -> MeshInstance3D:
	var mi: MeshInstance3D = SpellModel.boulder(0.85, model)
	mi.top_level = true
	mi.visible = false
	mi.extra_cull_margin = 4.0
	var m: ShaderMaterial = SpellArt.mat(mi)
	# Piedra fría y oscura: contra el cielo de ámbar se tiene que recortar.
	m.set_shader_parameter(&"rock_color", Color(0.09, 0.075, 0.09))
	m.set_shader_parameter(&"rock_light", Color(0.47, 0.42, 0.41))
	m.set_shader_parameter(&"crack_energy", 1.9)
	m.set_shader_parameter(&"hot_color", Color(1.0, 0.3, 0.05))
	m.set_shader_parameter(&"crack_color", Color(1.0, 0.7, 0.24))
	m.set_shader_parameter(&"moss", 0.9)
	m.set_shader_parameter(&"seed", float(_mats.size()) * 1.7)
	m.set_shader_parameter(&"burn", 0.0)
	m.set_shader_parameter(&"behind_hands", 1.0)
	m.set_shader_parameter(&"rim_light", 0.45)
	add_child(mi)
	return mi


func _add_part(key: StringName, model: StringName) -> void:
	var mi: MeshInstance3D = _rock(model)
	_parts[key] = mi
	_mats.append(SpellArt.mat(mi))


static func _key(part: StringName, side: int) -> StringName:
	return StringName("%s_%d" % [part, side])


## Puñetazos que da a este nivel.
func total() -> int:
	return roundi(def.amount(level))


func pips() -> Vector2i:
	return Vector2i(punches, total())


func needs_view() -> bool:
	return true


func begin() -> bool:
	if phase != Phase.NONE:
		return false  # el anterior aún está en pie
	_target = _aim()
	var eye: Vector3 = arts.camera.global_position
	var at: Vector3 = _target["position"]
	var flat: Vector3 = (at - eye) * Vector3(1.0, 0.0, 1.0)
	if flat.length() < 1.0:
		flat = -arts.camera.global_basis.z * Vector3(1.0, 0.0, 1.0)
	var far: float = clampf(flat.length(), 30.0, 150.0)
	_face = flat.normalized()
	var top: float = lerpf(SIZE_MAX.x, SIZE_MAX.y, float(level - 1) / 14.0)
	var right: Vector3 = _face.cross(Vector3.UP)
	_stand(eye, _face * far, right * far, clampf(far * SIZE_BY_FAR, SIZE_MIN, top))
	phase = Phase.RISE
	_age = 0.0
	punches = 0
	_twist = 0.0
	_last_side = -1
	_fury = 0.0
	_jaw = 0.0
	_next_hand = 0
	# El clic que ya venga apretado cuenta.
	_hold = [Input.is_action_pressed(&"cast_left"), Input.is_action_pressed(&"cast_right")]
	_landed = [true, true]
	for side: int in 2:
		_swing[side] = -1.0
		_flash_age[side] = -1.0
		_fists[side] = _rest(side)
	for key: StringName in _parts:
		_parts[key].visible = key != &"peak"
	for mi: MeshInstance3D in _threads + _eyes + _orbit + [_heart]:
		mi.visible = true
	arts.stage.enter(self, ArtStage.Backdrop.STRATA, _base + Vector3.UP * _size * 3.0, 0.62)
	if arts.circles():
		arts.circles().stamp(
			_base + Vector3.UP * 0.6, Vector3.UP, _size * 2.4, def.color, def.hot, 2.4, 1.5
		)
	_puff(_base, _size * 2.2, _size * 1.2)
	# El prado revienta en púas a su alrededor.
	_raise_spikes(_base, Vector3.UP, 1.25)
	WorldReactions.gust(_base, _size * 9.0, 1.0)
	arts.shake(0.6)
	if arts.hands:
		arts.hands.play_cast(0)
		arts.hands.play_cast(1)
	set_process(true)
	return true


## Busca dónde ponerse para que nada lo tape: a la derecha o a la izquierda del blanco, y cada vez
## más cerca del mago.
func _stand(eye: Vector3, ahead: Vector3, right: Vector3, size: float) -> void:
	for k: float in NEARER:
		for side: float in [1.0, -1.0]:
			_size = size * k
			_base = eye + (ahead * STAND.x + right * side * STAND.y) * k
			# Volando, sale a la altura del mago: si no, sería una mancha allá abajo.
			_base.y = maxf(Valley.ground_height(_base.x, _base.z), eye.y - _size * 3.2)
			if _in_sight(eye, right.normalized()):
				return


## Si desde `eye` se le vería entero: cabeza, pecho y hombros, sin nada por medio.
func _in_sight(eye: Vector3, right: Vector3) -> bool:
	for spot: Vector2 in [
		Vector2(0, 1.2), Vector2(0, 3.6), Vector2(-2.0, 2.4), Vector2(2.0, 2.4), Vector2(0, 5.0)
	]:
		var to: Vector3 = _base + (right * spot.x + Vector3.UP * spot.y) * _size
		if not arts.cast_ray(eye, to).is_empty():
			return false
	return true


## Lo que se mira; mirando al cielo, lo que haya debajo.
func _aim() -> Dictionary:
	var a: Dictionary = arts.aim()
	if a["collider"] == null:
		var sky: Vector3 = a["position"]
		a = arts.landing(sky)
	return a


func input(event: InputEvent) -> bool:
	for side: int in 2:
		if event.is_action(&"cast_left" if side == 0 else &"cast_right"):
			press(side, event.is_pressed())
			return true
	return false


## Aprieta o suelta la mano `side` (0 izquierda, 1 derecha).
func press(side: int, on: bool) -> void:
	_hold[side] = on
	if on and phase == Phase.FIGHT:
		_punch(side)


func channel(_dt: float) -> bool:
	if phase == Phase.FIGHT:
		# Con los dos apretados, uno y otro: nunca los dos a la vez.
		var side: int = _next_hand
		if not _hold[side]:
			side = 1 - side
		var other: float = _swing[1 - side]
		if _hold[side] and (other < 0.0 or other > WIND_UP + STRIKE):
			_punch(side)
	return punches < total() or _swinging()


func _swinging() -> bool:
	return _swing[0] >= 0.0 or _swing[1] >= 0.0


func _punch(side: int) -> void:
	if _swing[side] >= 0.0 or punches >= total():
		return
	punches += 1
	if punches >= total():
		_last_side = side
	_next_hand = 1 - side
	_swing[side] = 0.0
	_landed[side] = false
	_goal[side] = _spot(_aim())
	AudioDirector.play_sfx(SWING_SFX, -6.0, randf_range(0.85, 1.1), AudioDirector.VALLEY_BUS)
	if arts.hands:
		arts.hands.play_cast(side)


func _scatter() -> float:
	return lerpf(SCATTER.x, SCATTER.y, float(level - 1) / 14.0)


## Un punto cerca de `a`: cada golpe abre su propio boquete.
func _spot(a: Dictionary) -> Dictionary:
	var eye: Vector3 = arts.camera.global_position
	var at: Vector3 = a["position"]
	var cam: Basis = arts.camera.global_basis
	var off: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * _scatter()
	var over: Vector3 = at + cam.x * off.x + cam.y * off.y
	var ray: Dictionary = arts.cast_ray(eye, eye + (over - eye).normalized() * 400.0)
	# Al cielo no hay nada: se queda en el punto de siempre.
	if ray.is_empty():
		return a
	return ray if SpellArts.on_crystal(ray) or not SpellArts.on_crystal(a) else a


func release() -> void:
	_target = _aim()
	phase = Phase.LIFT
	_age = 0.0
	_hold = [false, false]
	AudioDirector.play_sfx(LIFT_SFX, 0.0, 1.0, AudioDirector.VALLEY_BUS)
	AudioDirector.hush_before(LIFT_SEC + THROW_SEC, 1.0)
	var pit: Vector3 = _pit()
	_puff(pit, _size * 2.0, _size * 1.4)
	if arts.circles():
		arts.circles().stamp(
			pit + Vector3.UP * 0.5, Vector3.UP, _size * 2.2, def.color, def.hot, LIFT_SEC, 5.0
		)
	arts.shake(0.5)


## De dónde arranca la montaña: delante de él.
func _pit() -> Vector3:
	var at: Vector3 = _base + _face * _size * 2.6
	at.y = maxf(Valley.ground_height(at.x, at.z), _base.y)
	return at


func cancel() -> void:
	arts.stage.leave(self)
	_start_crumble()


func _process(delta: float) -> void:
	_clock += delta
	_age += delta
	_show_flashes(delta)
	if _spike_age >= 0.0:
		_grow_spikes(delta)
		if _rocks < ROCKS and _spike_age >= ROCK_FIRST + ROCK_EVERY * float(_rocks):
			_drop_rock()
	match phase:
		Phase.NONE:
			if _spike_age < 0.0:
				set_process(false)
			return
		Phase.RISE:
			_rise(delta)
		Phase.FIGHT:
			_turn_to(_aim(), delta)
		Phase.LIFT:
			_target = _aim()
			_turn_to(_target, delta)
			if _age >= LIFT_SEC:
				_start_throw()
		Phase.THROW:
			_fly_peak()
		Phase.CRUMBLE:
			_tumble(delta)
			return
	for side: int in 2:
		_move_fist(side, delta)
	_twist = lerpf(_twist, 0.0, 1.0 - exp(-delta * 5.0))
	_burn(delta)
	_place()


func _rise(delta: float) -> void:
	arts.shake(delta * 1.6)
	var eye: Vector3 = arts.camera.global_position
	var was: float = _age - delta
	if was < TURN_AT * 0.55 and _age >= TURN_AT * 0.55:
		AudioDirector.play_sfx(ROAR_SFX, 0.0, 1.0, AudioDirector.VALLEY_BUS)
		ScreenDistortion.shock(_head_at(), _size * 5.0, 0.6, 0.7)
		arts.shake(0.5)
	if was < 0.5 and _age >= 0.5:
		_puff(_base + _face * _size, _size * 1.8, _size)
	if _age < TURN_AT:
		var back: Vector3 = (eye - _base) * Vector3(1.0, 0.0, 1.0)
		_face = back.normalized() if back.length() > 1.0 else _face
	else:
		_turn_to(_target, delta * 2.2)
	if _age >= RISE_SEC:
		phase = Phase.FIGHT


## Cada golpe lo enciende un poco más, y abre la boca para rugir y para tirar la montaña.
func _burn(delta: float) -> void:
	var want: float = 0.2 + 0.55 * float(punches) / float(maxi(total(), 1))
	var open: float = 0.12 if _swinging() else 0.0
	match phase:
		Phase.RISE:
			want = 0.7 if _age > TURN_AT * 0.5 else 0.0
			open = smoothstep(0.5, 0.62, _age) * (1.0 - smoothstep(1.35, 1.65, _age))
		Phase.LIFT:
			want = 1.0
			open = smoothstep(0.6, 1.0, _age / LIFT_SEC)
		Phase.THROW:
			want = 1.0
			open = 1.0
	_fury = lerpf(_fury, want, 1.0 - exp(-delta * 4.0))
	_jaw = lerpf(_jaw, open, 1.0 - exp(-delta * 14.0))
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter(&"veins", _fury)
		m.set_shader_parameter(&"heat", lerpf(0.75, 1.0, _fury))
	# La montaña se pone al rojo mientras la levanta.
	if phase == Phase.LIFT or phase == Phase.THROW:
		var hot: float = 1.0 if phase == Phase.THROW else smoothstep(0.35, 1.0, _age / LIFT_SEC)
		var peak: ShaderMaterial = SpellArt.mat(_parts[&"peak"])
		peak.set_shader_parameter(&"burn", hot * 0.8)
		peak.set_shader_parameter(&"travel_dir", _face * 0.6 - Vector3.UP)


## Gira el cuerpo, pesado, hacia `at`, a tres cuartos.
func _turn_to(a: Dictionary, delta: float) -> void:
	var at: Vector3 = a["position"]
	var want: Vector3 = (at - _base) * Vector3(1.0, 0.0, 1.0)
	if want.length() < 1.0:
		return
	var to_eye: Vector3 = (arts.camera.global_position - _base) * Vector3(1.0, 0.0, 1.0)
	if to_eye.length() > 1.0:
		want = want.normalized().lerp(to_eye.normalized(), TO_CAMERA)
	if want.length() < 0.05:
		return
	var angle: float = _face.signed_angle_to(want.normalized(), Vector3.UP)
	_face = _face.rotated(Vector3.UP, angle * (1.0 - exp(-delta * 4.5))).normalized()


## El cuerpo ya colocado (sin la escala): el origen, en el centro del pecho.
func _body() -> Transform3D:
	var up: float = CHEST_AT
	if phase == Phase.RISE:
		up -= DEPTH * pow(1.0 - clampf(_age / TURN_AT, 0.0, 1.0), 2.2)
	elif phase == Phase.LIFT:
		# Se agacha a por ella y se estira al alzarla.
		up -= 0.55 * sin(clampf(_age / LIFT_SEC * 1.6, 0.0, 1.0) * PI)
	var lean: float = -0.1
	if phase == Phase.LIFT:
		lean = lerpf(-0.35, 0.3, smoothstep(0.3, 0.95, _age / LIFT_SEC))
	elif phase == Phase.THROW:
		lean = lerpf(0.3, -0.5, clampf(_age / 0.2, 0.0, 1.0))
	var face_basis: Basis = Basis.looking_at(_face, Vector3.UP)
	face_basis = face_basis * Basis(Vector3.UP, _twist) * Basis(Vector3.RIGHT, lean)
	var bob: float = sin(_clock * 1.7) * LEVITATE
	return Transform3D(face_basis, _base + Vector3.UP * (up + bob) * _size)


func _head_at() -> Vector3:
	return _body() * (HEAD_AT * _size)


## Dónde descansa el puño (global).
func _rest(side: int) -> Vector3:
	var s: float = -1.0 if side == 0 else 1.0
	var at := Vector3(2.35 * s, -0.55 + 0.12 * sin(_clock * 1.9 + float(side) * 2.0), -1.25)
	match phase:
		Phase.RISE:
			# Se apoya en el suelo para salir.
			var out: float = smoothstep(TURN_AT * 0.75, RISE_SEC, _age)
			var push: Vector3 = Basis.looking_at(_face) * Vector3(2.5 * s, 0.35, -0.9) * _size
			return (_base + push).lerp(_body() * (at * _size), out)
		Phase.LIFT:
			var k: float = _age / LIFT_SEC
			var hold: Vector3 = _peak_at(k) + Basis.looking_at(_face).x * s * _size * PEAK * 0.85
			hold.y -= _size * PEAK * 0.45
			return (_body() * (at * _size)).lerp(hold, smoothstep(0.0, 0.25, k))
		Phase.THROW:
			at = Vector3(1.5 * s, 0.6, -2.9)
	return _body() * (at * _size)


## La montaña sale del suelo y sube hasta encima de su cabeza.
func _peak_at(k: float) -> Vector3:
	var up: Vector3 = _base + Vector3.UP * _size * PEAK_UP + _face * _size * 1.1
	var from: Vector3 = _pit() - Vector3.UP * _size * PEAK * 0.9
	var u: float = smoothstep(0.12, 0.9, k)
	return from.lerp(up, u) + _face * sin(u * PI) * _size * 0.9


func _move_fist(side: int, delta: float) -> void:
	var rest: Vector3 = _rest(side)
	var t: float = _swing[side]
	if t < 0.0:
		_fists[side] = _fists[side].lerp(rest, 1.0 - exp(-delta * 13.0))
		var lift: bool = phase == Phase.LIFT
		_aims[side] = _aims[side].lerp(Vector3.UP if lift else _face, 1.0 - exp(-delta * 8.0))
		return
	t += delta
	_swing[side] = t
	var hit_at: Vector3 = _goal[side]["position"]
	var normal: Vector3 = _goal[side]["normal"]
	hit_at += normal * _size * 0.35
	var s: float = -1.0 if side == 0 else 1.0
	var back: Vector3 = _body() * (Vector3(2.9 * s, 1.1, 1.3) * _size)
	var dir: Vector3 = (hit_at - back).normalized()
	_aims[side] = dir
	if t < WIND_UP:
		_twist = lerpf(_twist, -0.45 * s, 1.0 - exp(-delta * 12.0))
		_fists[side] = _fists[side].lerp(back, 1.0 - exp(-delta * 24.0))
	elif t < WIND_UP + STRIKE:
		var k: float = (t - WIND_UP) / STRIKE
		_fists[side] = back.lerp(hit_at, k * k)
		_twist = move_toward(_twist, 0.8 * s, delta * 14.0)
	elif t < WIND_UP + STRIKE + STUCK:
		_fists[side] = hit_at
		_connect(side)
	elif t < WIND_UP + STRIKE + STUCK + BACK:
		_connect(side)
		var k: float = (t - WIND_UP - STRIKE - STUCK) / BACK
		_fists[side] = hit_at.lerp(rest, smoothstep(0.0, 1.0, k))
	else:
		_connect(side)
		_swing[side] = -1.0


func _connect(side: int) -> void:
	if _landed[side]:
		return
	_landed[side] = true
	var at: Vector3 = _goal[side]["position"]
	var normal: Vector3 = _goal[side]["normal"]
	var big: bool = side == _last_side
	# De cerca, el mismo estallido taparía la vista.
	var near: float = clampf(arts.camera.global_position.distance_to(at) / 90.0, 0.4, 1.0)
	var share: float = PUNCH_SHARE / (float(total()) - 1.0 + LAST)
	var hit: SpellHit = arts.make_hit(self, at, normal, share * (LAST if big else 1.0), true)
	hit.direction = _aims[side]
	hit.fx_scale *= (2.6 if big else 1.7) * near
	hit.size = 1.7 if big else 1.25
	var collider: Object = _goal[side]["collider"]
	arts.strike(hit, collider if is_instance_valid(collider) else arts.crystal())
	if SpellArts.is_crystal(collider):
		arts.crystal().add_crack(at, _size * (1.1 if big else 0.7))
		arts.stage.chip(at, normal, 14 if big else 6, (3.2 if big else 2.0) * near)
	_puff(at, _size * 0.7, _size * (1.1 if big else 0.7))
	_flash_age[side] = 0.0
	_flash_big[side] = big
	_flashes[side].global_position = at + normal * _size * 0.6
	ScreenDistortion.shock(at, _size * (6.0 if big else 3.8), 0.75, 0.55)
	WorldReactions.gust(at, _size * 5.0, 0.7)
	arts.shake(0.9 if big else 0.55)
	if arts.camera is CameraRig:
		(arts.camera as CameraRig).punch_fov(-5.0 if big else -2.4)
	HitStop.trigger(get_tree(), FREEZE.y if big else FREEZE.x)
	var pitch: float = 0.7 if big else randf_range(0.8, 0.98)
	AudioDirector.play_sfx(PUNCH_SFX, 1.0, pitch, AudioDirector.VALLEY_BUS)
	# Debajo, el derrumbe: es lo que le da peso.
	AudioDirector.play_sfx(
		BOOM_SFX, -4.0 if big else -11.0, 0.85 if big else 1.25, AudioDirector.VALLEY_BUS
	)


## El fogonazo de cada puñetazo: nace enorme y se cierra.
func _show_flashes(delta: float) -> void:
	for side: int in 2:
		if _flash_age[side] < 0.0:
			_flashes[side].visible = false
			continue
		_flash_age[side] += HitStop.real(delta)
		var k: float = _flash_age[side] / FLASH_SEC
		_flashes[side].visible = k < 1.0
		if k >= 1.0:
			_flash_age[side] = -1.0
			continue
		var wide: float = _size * (7.0 if _flash_big[side] else 4.0)
		_flashes[side].scale = Vector3.ONE * wide * pow(1.0 - k, 1.5) * HdFx.flash_scale


func _start_throw() -> void:
	phase = Phase.THROW
	_age = 0.0
	_peak_from = _peak_at(1.0)
	AudioDirector.play_sfx(SWING_SFX, 0.0, 0.6, AudioDirector.VALLEY_BUS)
	arts.shake(0.4)


func _fly_peak() -> void:
	if _age < THROW_SEC:
		return
	var at: Vector3 = _target["position"]
	var normal: Vector3 = _target["normal"]
	var collider: Object = _target["collider"]
	var hit: SpellHit = arts.make_hit(self, at, normal, PEAK_SHARE, false)
	hit.direction = (at - _peak_from).normalized()
	hit.size = 1.7
	arts.strike(hit, collider if is_instance_valid(collider) else arts.crystal())
	AudioDirector.play_sfx(BOOM_SFX, 1.0, 1.0, AudioDirector.VALLEY_BUS)
	_parts[&"peak"].visible = false
	for i: int in _bits.size():
		_throw_bits(at + normal * 3.0, normal, _size * (0.3 + 0.12 * float(i)))
	var foot := Vector3(at.x, Valley.ground_height(at.x, at.z), at.z) + normal * _size
	_puff(foot, _size * 2.6, _size * 1.6)
	_raise_spikes(at, normal)
	_rocks = 0
	arts.stage.finale(self, at, normal)
	arts.stage.leave(self, 2.4)
	WorldReactions.gust(foot, _size * 14.0, 1.0)
	_start_crumble()


# --- Cómo se ve ----------------------------------------------------------------------------------


func _put(
	key: StringName, basis_to: Basis, at: Vector3, k: float = 1.0, flip: bool = false
) -> void:
	var s: float = _size * k
	# La pieza del otro lado es la misma en un espejo.
	_parts[key].global_transform = Transform3D(
		basis_to * Basis.from_scale(Vector3(-s if flip else s, s, s)), at
	)


func _place() -> void:
	var body: Transform3D = _body()
	var eye: Vector3 = arts.camera.global_position
	_put(&"chest", body.basis, body.origin)
	# La cabeza va por delante del cuerpo: mira antes de girarse.
	var look: Vector3 = (_look_at() - _head_at()).normalized()
	var facing: Vector3 = (
		(-body.basis.z).slerp(look, 0.3 if phase != Phase.RISE else 0.8).normalized()
	)
	var head: Transform3D = Transform3D(SpellModel.aim(facing), _head_at())
	_put(&"head", head.basis, head.origin, HEAD)
	_put(
		&"jaw",
		head.basis * Basis(Vector3.RIGHT, -0.75 * _jaw),
		head * (Vector3(0.0, -0.27, 0.05) * _size * HEAD),
		HEAD
	)
	for i: int in 2:
		var x: float = 0.2 if i == 0 else -0.2
		_eyes[i].global_position = head * (Vector3(x, 0.05, -0.66) * _size * HEAD)
		_eyes[i].scale = Vector3.ONE * _size * lerpf(0.34, 0.6, _fury)
	_heart.global_position = body * (Vector3(0.0, 0.3, -1.0) * _size)
	_heart.scale = Vector3.ONE * _size * (lerpf(0.8, 1.5, _fury) + 0.12 * sin(_clock * 5.0))
	_place_orbit()
	for side: int in 2:
		_place_arm(side, body, eye)
	if phase == Phase.LIFT:
		_show_peak(_peak_at(_age / LIFT_SEC), _age * 0.5)
	elif phase == Phase.THROW:
		var k: float = clampf(_age / THROW_SEC, 0.0, 1.0)
		var to: Vector3 = _target["position"]
		var arc: Vector3 = Vector3.UP * sin(k * PI) * _peak_from.distance_to(to) * 0.16
		_show_peak(_peak_from.lerp(to, pow(k, 1.5)) + arc, LIFT_SEC * 0.5 + _age * 3.0)
		ScreenDistortion.pinch(_parts[&"peak"].global_position, _size * 3.0, 0.25)


## Un anillo de peñas flotando alrededor de la cintura; suben con él y se agitan con la furia.
func _place_orbit() -> void:
	var out: float = 1.0
	if phase == Phase.RISE:
		out = smoothstep(0.1, 1.0, _age / RISE_SEC)
	for i: int in ORBIT:
		var f: float = float(i)
		var a: float = f * 2.39996 + _clock * (0.35 + 0.5 * _fury)
		var wide: float = (2.9 + 1.1 * fposmod(f * 0.618, 1.0)) * _size * lerpf(0.4, 1.0, out)
		var high: float = (0.35 + 2.2 * fposmod(f * 0.377, 1.0)) * _size * out
		high += sin(_clock * 1.3 + f) * 0.12 * _size
		var s: float = _size * (0.12 + 0.2 * fposmod(f * 0.73, 1.0))
		_orbit[i].global_transform = Transform3D(
			Basis(Vector3(1.0, f, 0.5).normalized(), _clock * 0.8 + f).scaled(Vector3.ONE * s),
			_base + Vector3(cos(a) * wide, high, sin(a) * wide)
		)


func _look_at() -> Vector3:
	if phase == Phase.RISE and _age < TURN_AT:
		return arts.camera.global_position
	return _aim()["position"] if phase != Phase.THROW else _target["position"]


func _show_peak(at: Vector3, turn: float) -> void:
	_parts[&"peak"].visible = true
	var roll: Basis = Basis(Vector3.UP, turn)
	if phase == Phase.THROW:
		roll = Basis(_face.cross(Vector3.UP), -_age * 3.2) * roll
	_put(&"peak", roll, at, PEAK)


## El hombro, dos tramos y el puño, repartidos por una curva del hombro al puño con el codo fuera.
func _place_arm(side: int, body: Transform3D, eye: Vector3) -> void:
	var s: float = -1.0 if side == 0 else 1.0
	var root: Vector3 = body * (SHOULDER_AT * Vector3(s, 1.0, 1.0) * _size)
	var fist: Vector3 = _fists[side]
	var out: Vector3 = body.basis.x * s
	var long: float = root.distance_to(fist)
	var elbow: Vector3 = root.lerp(fist, 0.45) + (out * 0.8 - body.basis.y * 0.5) * _size
	var wrist: Vector3 = fist - _aims[side] * _size * 1.35
	_put(_key(&"shoulder", side), body.basis, root, 1.05, side == 0)
	var pts := PackedVector3Array()
	for i: int in 13:
		pts.append(_bow(root, elbow, fist, float(i) / 12.0))
	SpellArt.draw_ribbon(_threads[side], pts, _size * 0.3, eye, false)
	SpellArt.mat(_threads[side]).set_shader_parameter(&"clock", _clock)
	SpellArt.mat(_threads[side]).set_shader_parameter(&"energy", 1.2)
	SpellArt.mat(_threads[side]).set_shader_parameter(&"fade", 1.0)
	var arm: Vector3 = _bow(root, elbow, fist, 0.36)
	var fore: Vector3 = _bow(root, elbow, fist, 0.7).lerp(wrist, 0.6)
	_put(_key(&"arm", side), SpellModel.aim(fore - root), arm, 1.15, side == 0)
	_put(_key(&"forearm", side), SpellModel.aim(fist - arm), fore, 1.15, side == 0)
	# Lejos del cuerpo el puño crece: contra el cristal se tiene que ver enorme.
	var reach: float = clampf((long / _size - 2.5) / 4.0, 0.0, 1.0)
	var grow: float = lerpf(1.1, FIST_GROW, reach)
	# Contra un cristal cercano no puede tapar la pantalla entera.
	grow = minf(grow, eye.distance_to(fist) * 0.14 / _size)
	_put(_key(&"fist", side), SpellModel.aim(_aims[side]), fist, grow, side == 0)


static func _bow(a: Vector3, mid: Vector3, b: Vector3, u: float) -> Vector3:
	return a.lerp(mid, u).lerp(mid.lerp(b, u), u)


func _puff(at: Vector3, wide: float, size: float) -> void:
	var dust: GPUParticles3D = _dust[_next_puff % _dust.size()]
	dust.global_position = at + Vector3.UP * size * 0.3
	HdFx.set_smoke_size(dust, clampf(size, 3.0, 18.0))
	var pm: ParticleProcessMaterial = dust.process_material
	pm.emission_sphere_radius = wide
	pm.initial_velocity_max = 3.0 + wide * 0.3
	dust.restart()
	dust.emitting = true
	_throw_bits(at, Vector3.UP, size * 0.18)


func _throw_bits(at: Vector3, normal: Vector3, size: float) -> void:
	var bits: GPUParticles3D = _bits[_next_puff % _bits.size()]
	_next_puff += 1
	bits.global_position = at
	var pm: ParticleProcessMaterial = bits.process_material
	pm.direction = (normal + Vector3.UP * 0.6).normalized()
	pm.emission_sphere_radius = size * 2.0
	pm.scale_min = size * 0.35
	pm.scale_max = size * 1.5
	pm.initial_velocity_min = 8.0
	pm.initial_velocity_max = 16.0 + size * 5.0
	bits.restart()
	bits.emitting = true


# --- Se desmorona --------------------------------------------------------------------------------


func _start_crumble() -> void:
	phase = Phase.CRUMBLE
	_age = 0.0
	for mi: MeshInstance3D in _threads + _eyes + _orbit + [_heart]:
		mi.visible = false
	for key: StringName in _parts:
		_fall[key] = (
			Vector3(randf_range(-1, 1), randf_range(0.0, 0.8), randf_range(-1, 1)) * _size * 0.35
		)
	AudioDirector.play_sfx(CRUMBLE_SFX, -4.0, 1.0, AudioDirector.VALLEY_BUS)
	_puff(_base, _size * 2.0, _size * 1.2)


## Ya sin magia, cada pieza cae por su cuenta y se hunde en el prado.
func _tumble(delta: float) -> void:
	var gone: float = smoothstep(CRUMBLE_SEC * 0.55, CRUMBLE_SEC, _age)
	for key: StringName in _parts:
		var mi: MeshInstance3D = _parts[key]
		if not mi.visible:
			continue
		var vel: Vector3 = _fall[key]
		vel.y -= 26.0 * delta
		var at: Vector3 = mi.global_position + vel * delta
		var ground: float = Valley.ground_height(at.x, at.z) + _size * (0.35 - 1.6 * gone)
		if at.y < ground:
			at.y = ground
			vel = Vector3(vel.x * 0.5, 0.0, vel.z * 0.5)
		else:
			mi.global_basis = (
				Basis(vel.cross(Vector3.UP + Vector3.RIGHT * 0.1).normalized(), -delta * 0.9)
				* mi.global_basis
			)
		_fall[key] = vel
		mi.global_position = at
	if _age >= CRUMBLE_SEC:
		_hide()


func _hide() -> void:
	phase = Phase.NONE
	for key: StringName in _parts:
		_parts[key].visible = false
	for mi: MeshInstance3D in _threads + _eyes + _orbit + [_heart]:
		mi.visible = false


# --- Las púas de la montaña ----------------------------------------------------------------------


func _raise_spikes(at: Vector3, normal: Vector3, long: float = 1.5) -> void:
	_spike_age = 0.0
	_spike_at = at - normal * 2.0
	_spike_long = _size * long
	var axis: Vector3 = (normal + Vector3.UP * 0.4).normalized()
	var side: Vector3 = axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	for i: int in SPIKES:
		var ring: float = 0.0 if i == 0 else (0.7 if i < 5 else 1.15)
		var dir: Vector3 = axis.rotated(side, ring + randf_range(-0.12, 0.12))
		_spike_dirs[i] = dir.rotated(axis, TAU * float(i) * 0.382).normalized()
		_spikes[i].visible = true


## Una peña de la montaña partida cae cerca del golpe.
func _drop_rock() -> void:
	_rocks += 1
	var spot: Dictionary = _spot(_target)
	var at: Vector3 = spot["position"]
	var normal: Vector3 = spot["normal"]
	var collider: Object = spot["collider"]
	var hit: SpellHit = arts.make_hit(self, at, normal, ROCK_SHARE / float(ROCKS), true)
	arts.strike(hit, collider if is_instance_valid(collider) else arts.crystal())
	_throw_bits(at + normal * 2.0, normal, _size * 0.25)
	AudioDirector.play_sfx(PUNCH_SFX, -7.0, randf_range(0.7, 0.95), AudioDirector.VALLEY_BUS)
	arts.shake(0.2)


func _grow_spikes(delta: float) -> void:
	_spike_age += delta
	var sink: float = smoothstep(SPIKES_SEC * 0.6, SPIKES_SEC, _spike_age)
	for i: int in SPIKES:
		var up: float = (
			1.0 - pow(1.0 - clampf((_spike_age - 0.015 * float(i)) / 0.2, 0.0, 1.0), 3.0)
		)
		var s: float = _spike_long * (1.0 if i % 4 == 0 else 0.55) * maxf(up * (1.0 - sink), 0.01)
		var dir: Vector3 = _spike_dirs[i]
		# El modelo crece hacia +Y.
		var stand: Basis = SpellModel.aim(dir) * Basis(Vector3.RIGHT, -PI * 0.5)
		_spikes[i].global_transform = Transform3D(
			stand * Basis.from_scale(Vector3.ONE * s), _spike_at + dir * _spike_long * 0.55 * up
		)
	if _spike_age >= SPIKES_SEC:
		_spike_age = -1.0
		for mi: MeshInstance3D in _spikes:
			mi.visible = false


func warm_up(at: Vector3) -> void:
	_parts[&"head"].visible = true
	_parts[&"head"].global_position = at
	_eyes[0].visible = true
	_eyes[0].global_position = at
	_dust[0].global_position = at
	_bits[0].global_position = at
	for p: GPUParticles3D in [_dust[0], _bits[0]]:
		p.restart()
		p.emitting = true
	get_tree().create_timer(0.4).timeout.connect(
		func() -> void:
			if phase == Phase.NONE:
				_hide()
	)
