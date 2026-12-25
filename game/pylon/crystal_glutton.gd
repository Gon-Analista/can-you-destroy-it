class_name CrystalGlutton
extends Node3D
## El Tragón: un bicho enorme y gordo que se come los cristales; así se entrega (GDD 2.2: la entrega
## es parte del juego). Sustituye a la trituradora y su palanca.
## 1. Al acercarte abre la boca con un "¡iip, iiip!" y te sigue con los ojos.
## 2. Un toque de F en cualquier sitio cerca de él, sin mirarlo, y toda la bolsa sale volando a su
##    boca, cada vez más deprisa. Cada cristal conserva su tamaño de verdad de la mano a la panza.
## 3. Los mastica (un ruido por tamaño: de un "ñic" con la astilla a los mofletes a reventar con el
##    pedrusco), se le van llenando los mofletes y caen a su panza transparente, donde se amontonan
##    y se deshacen. Al acabarse la bolsa se lo traga todo de un gran "GLUP", salta y baila.
## 4. Cada uno sale como un bulto de maná por la ventosa de su trasero y el tubo (`ManaHose`) lo
##    lleva al Pilón, que lo cobra al llegar (`ManaPylon.receive_mana`).
## Aquí está la lógica (bolsa, bocados, digestión, sonidos); el cuerpo es `GluttonBody`.

signal digested(type: ShardType)

enum Phase { FREE, FLYING, SWALLOWED, BELLY, MELTING }

const SHARD_SHADER: Shader = preload("res://crystal/shard.gdshader")
## Cuándo se deja de explicar la tecla (ver `Guidance.prompt_mode`).
const GUIDE: GuidanceDef = preload("res://data/ui/guidance.tres")
## Lo que suena al tragar cada tamaño.
const EAT_SFX: Dictionary[StringName, AudioStream] = {
	&"splinter": preload("res://audio/sfx/sfx_glutton_eat_splinter_01.ogg"),
	&"shard": preload("res://audio/sfx/sfx_glutton_eat_shard_01.ogg"),
	&"chunk": preload("res://audio/sfx/sfx_glutton_eat_chunk_01.ogg"),
	&"resonant": preload("res://audio/sfx/sfx_glutton_eat_resonant_01.ogg"),
	&"block": preload("res://audio/sfx/sfx_glutton_eat_block_01.ogg"),
	&"boulder": preload("res://audio/sfx/sfx_glutton_eat_boulder_01.ogg"),
}
const OPEN_SFX: AudioStream = preload("res://audio/sfx/sfx_glutton_open_01.ogg")
## Chorrito, chorro y reventón del trasero, y eructos: de pequeño a grande.
const SQUIRT_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_glutton_squirt_01.ogg"),
	preload("res://audio/sfx/sfx_glutton_squirt_02.ogg"),
	preload("res://audio/sfx/sfx_glutton_squirt_03.ogg"),
]
const BURP_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_glutton_burp_01.ogg"),
	preload("res://audio/sfx/sfx_glutton_burp_02.ogg"),
	preload("res://audio/sfx/sfx_glutton_burp_03.ogg"),
	preload("res://audio/sfx/sfx_glutton_burp_04.ogg"),
	preload("res://audio/sfx/sfx_glutton_burp_05.ogg"),
]
## El gran trago (corto y largo), la risita de contento y el culetazo al caer del salto.
const GULP_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_glutton_gulp_01.ogg"),
	preload("res://audio/sfx/sfx_glutton_gulp_02.ogg"),
]
const HAPPY_SFX: AudioStream = preload("res://audio/sfx/sfx_glutton_happy_01.ogg")
const LAND_SFX: AudioStream = preload("res://audio/sfx/sfx_glutton_land_01.ogg")
## Cristales (de los pequeños; un pedrusco cuenta por varios) del primer eructo y del más bestia.
const BURP_MIN: float = 4.0
const BURP_MAX: float = 240.0
const BELLY_SFX: AudioStream = preload("res://audio/sfx/amb_glutton_belly_loop.ogg")
const MORSELS: int = 96
## Lo que hay que comer (suma de radios, m) para llenar los mofletes, y para que haya gran trago.
const STUFF_LOAD: float = 3.2
const GULP_LOAD: float = 0.5
## Sin bocados nuevos durante este rato (s), traga.
const GULP_WAIT: float = 0.22
## Radio (m) del cristal más grande: con él se miden el bocado, el ruido y el respingo (0..1).
const BIG_RADIUS: float = 1.1
## Capa propia: frena al mago y a los fragmentos, pero los hechizos lo atraviesan (es grande, está
## entre el camino y el cristal y no debe comerse un disparo).
const BODY_LAYER: int = 1 << 5
## Un cristal en la panza cae, choca con las paredes y se aparta de los demás.
const GRAVITY: float = 13.0

## Modo demo (capturas sin ratón): acepta F aunque el ratón no esté capturado.
static var demo_input: bool = false

static var _shapes: Dictionary[ShardType, ShardShape] = {}

## Distancia (m, desde su centro) a la que basta F, sin mirarlo, y a la que abre la boca.
@export var use_radius: float = 6.5
@export var greet_radius: float = 9.0
## Intervalo entre cristales al empezar y el mínimo al que acelera, y segundos hasta llegar a él.
@export var feed_interval_start: float = 0.13
@export var feed_interval_min: float = 0.03
@export var feed_ramp_sec: float = 0.9
## Por llena que vaya la bolsa, se vacía a este ritmo como poco (lo que queda / esto, por segundo).
@export var feed_empty_sec: float = 1.6
## Vuelo de la mano a la boca (s).
@export var flight_sec: float = 0.5
## Lo mínimo que se ve un cristal entero en la panza, y lo que tarda en deshacerse (s).
@export var belly_sec: float = 0.45
@export var melt_sec: float = 0.3
## Digiere al menos tantos por segundo; con la panza llena, todo lo que haya en `digest_all_sec`.
@export var digest_rate_min: float = 7.0
@export var digest_all_sec: float = 0.8

var pylon: ManaPylon
var _body: GluttonBody
var _hose: ManaHose
var _morsels: Array[Morsel] = []
var _incoming: int = 0
var _inside: int = 0
var _player: Node3D
var _feeding: bool = false
var _feed_t: float = 0.0
var _feed_timer: float = 0.0
var _digest_acc: float = 0.0
## Cristales de esta comilona, lo que pesan todos y el tamaño del mayor (0..1), para el eructo.
var _meal: int = 0
var _meal_big: float = 0.0
var _meal_weight: float = 0.0
var _burp_in: float = -1.0
## Lo que lleva en los mofletes (suma de radios, m) y lo que falta para tragárselo (s).
var _stuff: float = 0.0
var _gulp_in: float = 0.0
var _was_near: bool = false
var _greet_t: float = 0.0
var _eat_gap: float = 0.0
var _eat_size: float = 0.0
var _chomp_gap: float = 0.0
var _squirt_gap: float = 0.0
var _crumbs: GPUParticles3D
var _stars: GPUParticles3D
var _hearts: GPUParticles3D
var _dust: GPUParticles3D
var _mouth_player: AudioStreamPlayer3D
var _voice_player: AudioStreamPlayer3D
var _rump_player: AudioStreamPlayer3D
var _belly_player: AudioStreamPlayer3D
var _burp_player: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


## Un cristal camino de la boca, cayendo por la garganta, en la panza o deshaciéndose.
class Morsel:
	extends RefCounted
	var node: MeshInstance3D
	var type: ShardType
	var phase: Phase = Phase.FREE
	## Pantalla de carga: se come pero no da nada.
	var warm: bool = false
	var t: float = 0.0
	var dur: float = 1.0
	var from := Vector3.ZERO
	var ctrl := Vector3.ZERO
	var to := Vector3.ZERO
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var rot := Quaternion.IDENTITY
	var spin := Vector3.ZERO
	var shape: ShardShape


## Centro y radio de la malla de un tipo de cristal (su origen no está en el centro).
class ShardShape:
	extends RefCounted
	var mesh: ArrayMesh
	var center := Vector3.ZERO
	var radius: float = 0.1


func _ready() -> void:
	add_to_group(&"crystal_glutton")
	_rng.randomize()
	_body = GluttonBody.new()
	_body.name = "Body"
	add_child(_body)
	_body.gulped.connect(_on_gulped)
	_body.landed.connect(_on_landed)
	_hose = ManaHose.new()
	_hose.name = "Hose"
	add_child(_hose)
	# La malla del tubo está en coordenadas del Pilón (nuestro padre).
	_hose.transform = transform.affine_inverse()
	_hose.setup(GluttonBody.MODEL, _body.toon())
	_hose.arrived.connect(_on_mana_arrived)
	_build_morsels()
	_build_fx()
	_build_audio()
	_build_collision()


## Cristales que aún no han dado su maná al Pilón (volando, en la panza o deshaciéndose).
func queued_count() -> int:
	return _incoming + _inside


func is_busy() -> bool:
	return queued_count() > 0 or _hose.is_busy()


func player_in_range() -> bool:
	return _player_distance() <= use_radius


func _player_distance() -> float:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if _player == null:
		return INF
	var d: Vector3 = _player.global_position - global_position
	d.y = 0.0
	return d.length()


## Texto para el HUD: la tecla se explica sólo mientras el jugador no la conoce; después queda la
## tecla pequeña (`prompt_icon`) o nada.
func prompt() -> String:
	if not player_in_range() or _prompt_mode() != Guidance.Prompt.FULL:
		return ""
	var bag: int = GameState.progression.bag_count()
	if bag > 0 and not _feeding:
		return tr("[F] DAR DE COMER (%d)") % bag
	if queued_count() > 0:
		return tr("ÑAM, ÑAM...  %d") % queued_count()
	return tr("TRAE CRISTALES PARA EL TRAGÓN")


func prompt_icon() -> bool:
	return (
		player_in_range()
		and not _feeding
		and GameState.progression.bag_count() > 0
		and _prompt_mode() == Guidance.Prompt.ICON
	)


static func _prompt_mode() -> int:
	return Guidance.prompt_mode(
		GameState.progression.times(&"feed"), GUIDE.feed_learn, GUIDE.feed_forget
	)


## Donde entran los cristales, en el mundo.
func mouth_position() -> Vector3:
	return _body.mouth_position()


## Punto al que apunta el marcador del HUD.
func marker_position() -> Vector3:
	return global_position + Vector3.UP * 4.9


## Envío directo, Vórtice y familiares: un cristal vuela desde `from` hasta la boca.
func receive_direct(type: ShardType, from: Vector3) -> void:
	_launch(type, to_local(from))


## Pantalla de carga: se come uno de cada tamaño sin cobrar nada (así se compila todo).
func warm_up() -> void:
	for type: ShardType in ShardPool.ALL_TYPES:
		_launch(type, GluttonBody.MOUTH + Vector3(0.0, 1.0, -3.0), true)


func _process(delta: float) -> void:
	_hose.lift(_body.lift())
	_eat_gap = maxf(0.0, _eat_gap - delta)
	_chomp_gap = maxf(0.0, _chomp_gap - delta)
	_squirt_gap = maxf(0.0, _squirt_gap - delta)
	_update_feeding(delta)
	_update_morsels(delta)
	_update_digestion(delta)
	_update_mood(delta)


# --- Dar de comer ---------------------------------------------------------------------------


## Un toque de F (o tenerla ya pulsada al llegar) vacía la bolsa entera mientras sigas cerca.
func _update_feeding(delta: float) -> void:
	var bag: int = GameState.progression.bag_count()
	var listening: bool = FreeMouse.playing() or demo_input
	if bag == 0 or not listening or not player_in_range():
		_feeding = false
		return
	if not _feeding:
		if not Input.is_action_pressed(&"interact"):
			return
		_feeding = true
		_feed_t = 0.0
		_feed_timer = 0.0
		GameState.progression.learn(&"feed")
	_feed_t += delta
	_feed_timer -= delta
	while _feed_timer <= 0.0:
		var type: ShardType = GameState.take_for_delivery()
		if type == null:
			return
		_feed_timer += _feed_interval(bag)
		bag -= 1
		_launch(type, _hand_position())
		Events.shard_sent_to_pylon.emit(type)
		var hands := get_tree().get_first_node_in_group(&"wizard_hands") as WizardHands
		if hands:
			hands.play_toss()


func _feed_interval(left: int) -> float:
	var ramp: float = lerpf(
		feed_interval_start, feed_interval_min, smoothstep(0.0, feed_ramp_sec, _feed_t)
	)
	return minf(ramp, feed_empty_sec / float(left)) / GameState.stat(&"glutton_speed", 1.0)


func _hand_position() -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return to_local(_player.global_position + Vector3.UP * 1.1)
	var off := Vector3(_rng.randf_range(-0.45, 0.45), -0.55, -1.7)
	return to_local(cam.global_transform * off)


# --- Bocados --------------------------------------------------------------------------------


func _launch(type: ShardType, from: Vector3, warm: bool = false) -> void:
	var m: Morsel = null
	for c: Morsel in _morsels:
		if c.phase == Phase.FREE:
			m = c
			break
	if m == null:
		# Muchísimos a la vez: pasa directo al tubo.
		if not warm:
			_hose.push(type, _shape_of(type).radius)
		return
	m.type = type
	m.warm = warm
	m.shape = _shape_of(type)
	m.phase = Phase.FLYING
	m.t = 0.0
	m.from = from
	m.pos = from
	m.to = GluttonBody.way_in(m.shape.radius)
	var far: float = from.distance_to(m.to)
	m.dur = flight_sec * _rng.randf_range(0.85, 1.15) * clampf(far / 6.0, 0.8, 2.4)
	# Entran siempre de frente: el arco pasa por delante de la cara, y si vienen de detrás la rodean.
	var behind: float = smoothstep(-2.0, 2.0, from.z)
	var side: float = signf(from.x) if absf(from.x) > 0.3 else signf(_rng.randf() - 0.5)
	m.ctrl = Vector3(
		from.x * 0.4 + side * 4.5 * behind + _rng.randf_range(-0.6, 0.6),
		maxf(from.y * 0.5 + 2.0, m.to.y) + _rng.randf_range(0.3, 1.0),
		minf(from.z * 0.45, -3.2) - 2.5 * behind
	)
	m.spin = Vector3(_rng.randf_range(-7, 7), _rng.randf_range(-7, 7), _rng.randf_range(-7, 7))
	m.rot = Quaternion.from_euler(m.spin)
	m.node.mesh = m.shape.mesh
	m.node.set_instance_shader_parameter(&"spawn_flash", 0.0)
	m.node.visible = true
	_place(m, 0.2)
	_incoming += 1


func _update_morsels(delta: float) -> void:
	if queued_count() == 0:
		return
	var dt: float = minf(delta, 0.033)
	for m: Morsel in _morsels:
		match m.phase:
			Phase.FLYING:
				_fly(m, delta)
			Phase.SWALLOWED:
				# Baja por la garganta hasta asomar en la panza.
				m.vel.y -= GRAVITY * dt
				m.pos += m.vel * dt
				# Hacia dentro: que un pedrusco no asome por la papada.
				m.pos.z = lerpf(m.pos.z, -0.45, 1.0 - exp(-dt * 12.0))
				m.t += delta
				_turn(m, dt)
				if m.pos.y < GluttonBody.BELLY_CENTER.y + 0.35:
					m.phase = Phase.BELLY
					m.t = 0.0
				_place(m, 1.0)
			Phase.BELLY:
				m.t += delta
				_settle(m, dt)
				_place(m, 1.0)
			Phase.MELTING:
				m.t += delta / melt_sec
				_settle(m, dt)
				var k: float = clampf(m.t, 0.0, 1.0)
				m.node.set_instance_shader_parameter(&"spawn_flash", smoothstep(0.0, 0.5, k) * 0.7)
				_place(m, 1.0 - k * k)
				if k >= 1.0:
					_expel(m)


## De la mano a la boca en arco. Sale pequeño (pegado a la cámara taparía la pantalla) y enseguida
## toma su tamaño, que ya no cambia hasta que se deshace.
func _fly(m: Morsel, delta: float) -> void:
	m.t += delta / m.dur
	var k: float = minf(m.t, 1.0)
	var a: Vector3 = m.from.lerp(m.ctrl, k)
	var b: Vector3 = m.ctrl.lerp(m.to, k)
	m.pos = a.lerp(b, k)
	_turn(m, delta)
	_place(m, lerpf(0.2, 1.0, smoothstep(0.0, 0.4, k)))
	if m.t >= 1.0:
		_swallow(m)


func _swallow(m: Morsel) -> void:
	_incoming -= 1
	_inside += 1
	m.phase = Phase.SWALLOWED
	m.t = 0.0
	m.vel = Vector3(-m.pos.x * 0.8, -3.2, 0.3)
	m.spin *= 0.5
	var size: float = _size_of(m.shape)
	if not m.warm:
		_meal += 1
		_meal_weight += 1.0 + 3.0 * size
		_meal_big = maxf(_meal_big, size)
		_stuff += m.shape.radius
		_gulp_in = GULP_WAIT
		_body.stuffed = 1.0 - exp(-_stuff / STUFF_LOAD)
	_burp_in = -1.0
	# Muerde a un ritmo que se lee (ñam, ñam, ñam), y siempre con los grandes.
	if (_chomp_gap <= 0.0 or size > 0.45) and not _big_one_coming():
		_chomp_gap = 0.2
		_body.chomp(size)
	_play_eat(m.type, size)
	_crumbs.amount_ratio = lerpf(0.25, 1.0, size)
	_crumbs.restart()
	# Un pedrusco se nota en el suelo (respeta la opción de accesibilidad).
	var cam := get_viewport().get_camera_3d() as CameraRig
	if cam and size > 0.6 and player_in_range():
		cam.add_trauma(0.12 * size)


## Con un cristal grande a punto de entrar no cierra la boca.
func _big_one_coming() -> bool:
	for m: Morsel in _morsels:
		if m.phase == Phase.FLYING and m.t > 0.4 and _size_of(m.shape) > 0.45:
			return true
	return false


## Un ruido por tamaño. Si llegan muy seguidos manda el más grande: un pedrusco no se calla porque
## justo antes cayera una astilla.
func _play_eat(type: ShardType, size: float) -> void:
	if _eat_gap > 0.0 and size <= _eat_size + 0.05:
		return
	_eat_gap = lerpf(0.22, 0.45, size)
	_eat_size = size
	_mouth_player.stream = SoundTakes.of(EAT_SFX[type.id])
	# Con la boca llena suena más gordo.
	_mouth_player.pitch_scale = _rng.randf_range(0.96, 1.07) * lerpf(1.04, 0.84, _body.stuffed)
	_mouth_player.play()


## Dentro de la panza: cae, choca con la pared (un elipsoide) y empuja a los demás.
func _settle(m: Morsel, dt: float) -> void:
	var c: Vector3 = GluttonBody.BELLY_CENTER
	m.vel.y -= GRAVITY * 0.55 * dt
	m.vel *= exp(-2.2 * dt)
	for o: Morsel in _morsels:
		if o == m or (o.phase != Phase.BELLY and o.phase != Phase.MELTING):
			continue
		var gap: Vector3 = m.pos - o.pos
		var need: float = (m.shape.radius + o.shape.radius) * 0.72
		var d: float = gap.length()
		if d < need and d > 0.001:
			# El más pequeño se aparta más.
			var share: float = o.shape.radius / (m.shape.radius + o.shape.radius)
			m.vel += gap / d * (need - d) * 60.0 * share * dt
	m.pos += m.vel * dt
	var radii: Vector3 = _body.belly_radii() - Vector3.ONE * m.shape.radius * 0.8
	radii = radii.max(Vector3.ONE * 0.06)
	var q: Vector3 = (m.pos - c) / radii
	if q.length() > 1.0:
		q = q.normalized()
		m.pos = c + q * radii
		var n: Vector3 = (q / radii).normalized()
		var into: float = m.vel.dot(n)
		if into > 0.0:
			m.vel -= n * into * 1.35
		m.spin = m.spin.lerp(m.vel.cross(n), 0.2)
	_turn(m, dt)


func _turn(m: Morsel, dt: float) -> void:
	var speed: float = m.spin.length()
	if speed > 0.01:
		m.rot = (Quaternion(m.spin / speed, speed * dt) * m.rot).normalized()
	if m.phase == Phase.BELLY or m.phase == Phase.MELTING:
		m.spin *= exp(-2.0 * dt)


func _place(m: Morsel, k: float) -> void:
	var b := Basis(m.rot).scaled(Vector3.ONE * maxf(k, 0.001))
	var at: Vector3 = m.pos - b * m.shape.center
	if m.phase != Phase.FLYING:
		# Lo que lleva dentro salta con él.
		at.y += _body.lift()
	m.node.transform = Transform3D(b, at)


# --- Digestión ------------------------------------------------------------------------------


func _update_digestion(delta: float) -> void:
	var load_m2: float = 0.0
	var done: Array[Morsel] = []
	for m: Morsel in _morsels:
		if m.phase == Phase.FREE or m.phase == Phase.FLYING:
			continue
		load_m2 += m.shape.radius * m.shape.radius
		if m.phase == Phase.BELLY and m.t >= belly_sec / GameState.stat(&"glutton_speed", 1.0):
			done.append(m)
	_body.fullness = 1.0 - exp(-load_m2 / 1.3)
	if done.is_empty():
		_digest_acc = 0.0
		return
	var rate: float = maxf(digest_rate_min, float(_inside) / digest_all_sec)
	_digest_acc += rate * GameState.stat(&"glutton_speed", 1.0) * delta
	_digest_acc = maxf(_digest_acc, 0.0)
	# Primero el que más lleva dentro.
	done.sort_custom(func(a: Morsel, b: Morsel) -> bool: return a.t > b.t)
	for m: Morsel in done:
		if _digest_acc < 1.0:
			break
		_digest_acc -= 1.0
		m.phase = Phase.MELTING
		m.t = 0.0


## Ya es maná: sale por la ventosa del trasero.
func _expel(m: Morsel) -> void:
	m.phase = Phase.FREE
	m.node.visible = false
	_inside -= 1
	var size: float = _size_of(m.shape)
	_body.rump_kick(size)
	if _squirt_gap <= 0.0:
		_squirt_gap = lerpf(0.1, 0.3, size)
		var i: int = 0 if size < 0.35 else (1 if size < 0.7 else 2)
		_rump_player.stream = SoundTakes.of(SQUIRT_SFX[i])
		_rump_player.pitch_scale = _rng.randf_range(0.9, 1.12)
		_rump_player.play()
	if not m.warm:
		_hose.push(m.type, m.shape.radius)
		digested.emit(m.type)
	if queued_count() == 0:
		_burp_in = 0.35


func _on_mana_arrived(types: Array[ShardType]) -> void:
	if pylon == null:
		return
	pylon.pour()
	for type: ShardType in types:
		pylon.receive_mana(type)


# --- Humor ----------------------------------------------------------------------------------


func _update_mood(delta: float) -> void:
	var dist: float = _player_distance()
	var bag: int = GameState.progression.bag_count()
	var near: bool = dist < (greet_radius if not _was_near else greet_radius + 2.0)
	if near and not _was_near:
		# "¿Uuh?": abre la boca al verte llegar, traigas algo o no.
		_greet_t = 2.6
		_body.perk()
		_say(OPEN_SFX, _rng.randf_range(0.95, 1.06))
	_was_near = near
	_greet_t = maxf(0.0, _greet_t - delta)
	# La boca se abre lo que pide el cristal más grande que viene de camino.
	var gape: float = 0.0
	var next: Morsel = null
	for m: Morsel in _morsels:
		if m.phase != Phase.FLYING or m.t < 0.25:
			continue
		gape = maxf(gape, GluttonBody.open_for(m.shape.radius))
		if next == null or m.t > next.t:
			next = m
	var hungry: bool = near and bag > 0
	if hungry or _greet_t > 0.0:
		gape = maxf(gape, 0.4)
	_body.mouth_open = gape
	_body.eager = hungry or _incoming > 0
	_body.awake = near or queued_count() > 0
	if next:
		_body.look_at_point = to_global(next.pos)
	elif _player:
		_body.look_at_point = _player.global_position + Vector3.UP * 1.5
	_update_gulp(delta)
	_update_burp(delta)
	# Las tripas suenan mientras digiere.
	var want: float = -7.0 if _inside > 0 else -50.0
	_belly_player.volume_db = lerpf(_belly_player.volume_db, want, 1.0 - exp(-delta * 6.0))
	if _inside > 0 and not _belly_player.playing:
		_belly_player.play()
	elif _belly_player.playing and _belly_player.volume_db < -45.0:
		_belly_player.stop()


## Se acabó la bolsa: vacía los mofletes de un gran trago. Lo poco que trae un familiar, sin fiesta.
func _update_gulp(delta: float) -> void:
	if _stuff <= 0.0 or _incoming > 0 or _feeding:
		return
	_gulp_in -= delta
	if _gulp_in > 0.0:
		return
	if _stuff >= GULP_LOAD:
		var power: float = clampf(_stuff / (STUFF_LOAD * 1.6), 0.0, 1.0)
		_body.gulp(maxf(power, _meal_big * 0.8))
		_say(GULP_SFX[0 if power < 0.4 else 1], 1.0)
	else:
		_body.stuffed = 0.0
	_stuff = 0.0


## El trago llega a la panza: salta de contento y suelta corazones.
func _on_gulped(power: float) -> void:
	_body.celebrate(power)
	_hearts.amount_ratio = lerpf(0.2, 1.0, power)
	_hearts.restart()
	_mouth_player.stream = SoundTakes.of(HAPPY_SFX)
	_mouth_player.pitch_scale = lerpf(1.12, 0.96, power)
	_mouth_player.play()


## Cae del salto: tiembla el suelo y levanta polvo (la sacudida respeta la accesibilidad).
func _on_landed(power: float) -> void:
	if power < 0.3:
		return
	_dust.amount_ratio = power
	_dust.restart()
	_rump_player.stream = SoundTakes.of(LAND_SFX)
	_rump_player.pitch_scale = lerpf(1.15, 0.92, power)
	_rump_player.play()
	var cam := get_viewport().get_camera_3d() as CameraRig
	if cam and player_in_range():
		cam.add_trauma(0.16 * power)


## Cuando se lo acaba todo, eructa tan fuerte como lo que ha comido (`burp_power`).
func _update_burp(delta: float) -> void:
	if _burp_in < 0.0 or _meal == 0:
		return
	_burp_in -= delta
	if _burp_in > 0.0:
		return
	_burp_in = -1.0
	# Un par de astillas que trae un familiar no dan para eructar.
	if _meal >= 3 or _meal_big > 0.4:
		_burp(burp_power(_meal_weight))
	_meal = 0
	_meal_big = 0.0
	_meal_weight = 0.0


## Fuerza del eructo (0..1) según lo que pesa la comilona. En logaritmo: de 5 a 15 cristales se nota
## tanto como de 50 a 150.
static func burp_power(weight: float) -> float:
	return clampf(log(maxf(weight, 1.0) / BURP_MIN) / log(BURP_MAX / BURP_MIN), 0.0, 1.0)


## Más cristales: más volumen, más grave y largo, la boca más abierta, y a partir de una bolsa
## buena tiembla la cámara, se ondula el aire y se tumba la hierba.
func _burp(power: float) -> void:
	_body.burp(power)
	_burp_player.stream = SoundTakes.of(BURP_SFX[mini(int(power * 5.0), 4)])
	_burp_player.volume_db = lerpf(-9.0, 3.0, power)
	_burp_player.unit_size = lerpf(10.0, 40.0, power)
	_burp_player.play()
	_stars.amount_ratio = lerpf(0.15, 1.0, power)
	_stars.explosiveness = lerpf(0.9, 0.2, power)
	var push: ParticleProcessMaterial = _stars.process_material
	push.initial_velocity_max = lerpf(3.0, 11.0, power)
	_stars.restart()
	if power > 0.35:
		var mouth: Vector3 = mouth_position()
		var k: float = inverse_lerp(0.35, 1.0, power)
		ScreenDistortion.shock(mouth, lerpf(3.0, 14.0, k), lerpf(0.25, 0.9, k), lerpf(0.5, 1.1, k))
		WorldReactions.gust(mouth, lerpf(8.0, 40.0, k), lerpf(0.25, 0.9, k))
		var cam := get_viewport().get_camera_3d() as CameraRig
		if cam and _player_distance() < greet_radius * 2.0:
			cam.add_trauma(lerpf(0.12, 0.6, k))
	if player_in_range():
		var text: String = tr("¡BUUURP! %d CRISTALES") % _meal
		Events.hint.emit(
			text.replace("UUU", "U".repeat(1 + roundi(power * 11.0))), Color("#ff7ad9")
		)


func _say(sound: AudioStream, pitch: float) -> void:
	_voice_player.stream = SoundTakes.of(sound)
	_voice_player.pitch_scale = pitch
	_voice_player.play()


# --- Piezas ---------------------------------------------------------------------------------


## Lo grande que es un cristal, de 0 (astilla) a 1 (pedrusco).
static func _size_of(shape: ShardShape) -> float:
	return clampf(shape.radius / BIG_RADIUS, 0.0, 1.0)


static func _shape_of(type: ShardType) -> ShardShape:
	type = type.size_type()
	if not _shapes.has(type):
		var s := ShardShape.new()
		s.mesh = CrystalClusterBuilder.build_shard_mesh(type, 1)
		var box: AABB = s.mesh.get_aabb()
		s.center = box.get_center()
		s.radius = (box.size.x + box.size.y + box.size.z) / 6.0
		_shapes[type] = s
	return _shapes[type]


func _build_morsels() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHARD_SHADER
	for i: int in MORSELS:
		var m := Morsel.new()
		m.node = MeshInstance3D.new()
		m.node.name = "Morsel%d" % i
		m.node.material_override = mat
		m.node.visible = false
		m.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.node.set_instance_shader_parameter(&"facets", 1.0)
		m.node.set_instance_shader_parameter(&"glint_seed", float(i) / float(MORSELS))
		add_child(m.node)
		_morsels.append(m)
	for type: ShardType in ShardPool.ALL_TYPES:
		_shape_of(type)


func _build_fx() -> void:
	# Migas de cristal al morder y destellos en el eructo.
	_crumbs = _particles(
		26, 0.7, PackedColorArray([Color("#c9f6ff"), Color("#a5dae5"), Color("#c79bff")]), 0.14
	)
	_crumbs.position = GluttonBody.MOUTH + Vector3(0.0, -0.1, -0.7)
	_stars = _particles(
		34, 1.2, PackedColorArray([Color("#ff7ad9"), Color("#c9f6ff"), Color("#ffd27a")]), 0.24
	)
	_stars.position = _crumbs.position
	var pm: ParticleProcessMaterial = _stars.process_material
	pm.gravity = Vector3(0.0, 1.2, 0.0)
	pm.initial_velocity_min = 2.5
	pm.initial_velocity_max = 5.5
	pm.spread = 24.0
	pm.damping_min = 2.0
	pm.damping_max = 3.5
	# Corazones que suben despacio al tragar y polvo al caer del salto.
	_hearts = _particles(
		16, 1.7, PackedColorArray([Color("#ff2f6a"), Color("#ff5f92"), Color("#ff3fb4")]), 0.36
	)
	_hearts.position = GluttonBody.HEAD_CENTER + Vector3(0.0, 0.9, -0.9)
	_hearts.explosiveness = 0.55
	_set_texture(_hearts, PixelTextures.heart())
	pm = _hearts.process_material
	pm.emission_sphere_radius = 1.1
	pm.direction = Vector3.UP
	pm.spread = 40.0
	pm.gravity = Vector3(0.0, 0.8, 0.0)
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 2.6
	pm.damping_min = 0.8
	pm.damping_max = 1.4
	_dust = _particles(
		30, 0.8, PackedColorArray([Color("#d9c09a"), Color("#c2a47c"), Color("#efe0c0")]), 0.17
	)
	_dust.position = Vector3(0.0, 0.15, 0.0)
	_set_texture(_dust, PixelTextures.chip())
	pm = _dust.process_material
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 2.2
	pm.emission_ring_inner_radius = 1.7
	pm.emission_ring_height = 0.1
	pm.direction = Vector3.UP
	pm.spread = 80.0
	pm.gravity = Vector3(0.0, -3.0, 0.0)
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.6
	pm.radial_velocity_min = 1.5
	pm.radial_velocity_max = 3.0


static func _set_texture(p: GPUParticles3D, texture: Texture2D) -> void:
	var mat: StandardMaterial3D = (p.draw_pass_1 as QuadMesh).material
	mat.albedo_texture = texture


func _particles(
	amount: int, lifetime: float, colors: PackedColorArray, size: float
) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = false
	p.fixed_fps = 24
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.4
	pm.direction = Vector3(0.0, 0.5, -1.0)
	pm.spread = 55.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 4.0
	pm.gravity = Vector3(0.0, -8.0, 0.0)
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offs := PackedFloat32Array()
	for i: int in colors.size():
		offs.append(float(i) / float(colors.size()))
	g.offsets = offs
	g.colors = colors
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_initial_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = PixelTextures.star()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = m
	p.draw_pass_1 = q
	add_child(p)
	return p


func _build_audio() -> void:
	_mouth_player = _speaker("Mouth", GluttonBody.MOUTH, 14.0, -4.0)
	_mouth_player.max_polyphony = 4
	_voice_player = _speaker("Voice", GluttonBody.MOUTH, 16.0, -3.0)
	_voice_player.max_polyphony = 2
	_rump_player = _speaker("Rump", Vector3(0.0, 1.0, 2.2), 12.0, -8.0)
	_rump_player.max_polyphony = 3
	_burp_player = _speaker("Burp", GluttonBody.MOUTH, 16.0, -3.0)
	_belly_player = _speaker("Belly", GluttonBody.BELLY_CENTER, 9.0, -50.0)
	_belly_player.stream = BELLY_SFX  # bucle activado en la importación


func _speaker(label: String, at: Vector3, unit: float, volume: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.name = label
	a.bus = &"SFX"
	a.unit_size = unit
	a.volume_db = volume
	a.position = at
	add_child(a)
	return a


func _build_collision() -> void:
	var sb := StaticBody3D.new()
	sb.name = "Collision"
	sb.collision_layer = BODY_LAYER
	sb.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = 1.95
	shape.height = 3.8
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 1.9
	sb.add_child(col)
	add_child(sb)
