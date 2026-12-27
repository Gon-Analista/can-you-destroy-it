class_name Player
extends CharacterBody3D
## Mago en primera persona: mirar con el ratón, caminar con WASD. Monta cámara, manos 2D,
## lanzador de hechizos y el post-proceso de contorno.

const OUTLINE_SHADER: Shader = preload("res://fx/outline.gdshader")
const STEP_SFX: Array[AudioStream] = [
	preload("res://audio/sfx/sfx_step_grass_01.ogg"),
	preload("res://audio/sfx/sfx_step_grass_02.ogg"),
	preload("res://audio/sfx/sfx_step_grass_03.ogg"),
	preload("res://audio/sfx/sfx_step_grass_04.ogg"),
]
const JUMP_SFX: AudioStream = preload("res://audio/sfx/sfx_jump_01.ogg")
const LAND_SFX: AudioStream = preload("res://audio/sfx/sfx_land_01.ogg")
const DOUBLE_JUMP_SFX: AudioStream = preload("res://audio/sfx/sfx_double_jump_01.ogg")
const LEVITATE_SFX: AudioStream = preload("res://audio/sfx/amb_levitate_loop.ogg")
const LEVITATE_EMPTY_SFX: AudioStream = preload("res://audio/sfx/sfx_levitate_empty_01.ogg")

## Hacia dónde mira al abrir el Grimorio (el cielo de las constelaciones).
const STARGAZE_PITCH_DEG: float = 76.0

@export var walk_speed: float = 4.5
@export var sprint_speed: float = 8.0
@export var jump_velocity: float = 5.4
## Margen para saltar justo después de dejar el suelo y para un salto pulsado antes de tocarlo.
@export var coyote_sec: float = 0.12
## Mejoras de movimiento (Grimorio, constelación del Mago). En este juego no hay daño por caída.
@export var double_jump_velocity: float = 6.2
## Velocidad de subida que busca la levitación y lo rápido que la alcanza.
@export var levitate_speed: float = 6.25
@export var levitate_accel: float = 20.0
## Segundos de suelo para recargar la levitación entera.
@export var levitate_recharge_sec: float = 1.1
## Vuelo libre (mejora): se vuela hacia donde se mira, a esta velocidad (con Shift, la segunda).
@export var flight_speed: float = 10.0
@export var flight_sprint_speed: float = 14.0
@export var flight_accel: float = 38.0
## Al soltar Espacio con Vuelo libre se planea: caída máxima (m/s) y segundos para recargar entera.
@export var glide_fall_speed: float = 5.0
@export var glide_recharge_sec: float = 8.0
## Mirando más abajo que esto (grados), volar contra el suelo es aterrizar.
@export var flight_land_pitch_deg: float = -20.0
@export var jump_buffer_sec: float = 0.12
## Distancia entre pasos (m) andando; corriendo los pasos se alargan.
@export var step_length: float = 1.7
@export var acceleration: float = 30.0
@export var mouse_sensitivity: float = 0.0022
@export var start_pitch_deg: float = 20.0
## Distancia máxima para recoger un fragmento apuntándolo.
@export var pickup_range: float = 4.5
## Si no apuntas a ninguno, se recoge el más cercano a este radio delante de ti.
@export var pickup_assist_radius: float = 1.6
## Mantener F recoge en cadena con este intervalo.
@export var pickup_repeat_sec: float = 0.12
## Cada cuánto la telequinesis atrae un fragmento cercano (s).
@export var telekinesis_interval_sec: float = 0.14

## Levitación (mejora): segundos de vuelo que caben y los que quedan.
var levitation_max: float = 0.0
var levitation_fuel: float = 0.0
var levitating: bool = false
## Destello de la barra al recargar con el Impulso del cristal (1 -> 0).
var refill_flash: float = 0.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _shards: ShardPool
var _target_shard: int = -1
## Lágrimas del Núcleo (CoreTears): se recogen con F antes que cualquier fragmento.
var _tears: CoreTears
var _target_tear: int = -1
var _pickup_cooldown: float = 0.0
var _grab_point: Marker3D
## Con el Grimorio abierto el mago no se mueve ni mira.
var _locked: bool = false
## A lo que va subido (null = a pie).
var _seat: Node3D
## Mirada al cielo del Grimorio en marcha (null: ninguna) y la inclinación a la que volver.
var _gaze_tween: Tween
var _gaze_pitch: float = 0.0
var _telekinesis_timer: float = 0.0
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _step_dist: float = 0.0
var _bob_phase: float = 0.0
var _steps: AudioStreamRandomizer
var _has_double_jump: bool = false
var _air_jumps: int = 0
var _double_jumped: bool = false
## Paso veloz (mejora): multiplica la carrera y la levitación; andar sube la mitad, para no pasarse
## de largo en las estaciones.
var _speed_mult: float = 1.0
var _walk_mult: float = 1.0
var _has_flight: bool = false
var _gliding: bool = false
## Flanco de Espacio a mano: `is_action_just_pressed` se pierde a veces entre fotogramas de física.
var _jump_was_held: bool = false
var _jump_tap: bool = false
var _jet: GPUParticles3D
var _jump_burst: GPUParticles3D
var _jet_audio: AudioStreamPlayer

@onready var _head: Node3D = $Head
@onready var _camera: CameraRig = $Head/Camera
@onready var _hands: WizardHands = $Hands
@onready var _caster: SpellCaster = $SpellCaster


func _ready() -> void:
	add_to_group(&"player")
	_steps = SoundTakes.pool(STEP_SFX, 1.12, 2.0)
	Events.grimoire_opened.connect(func() -> void: _locked = true)
	Events.grimoire_closed.connect(func() -> void: _locked = false)
	Events.stargaze_changed.connect(_stargaze)
	Events.menu_opened.connect(func() -> void: _locked = true)
	Events.menu_closed.connect(func() -> void: _locked = false)
	Events.upgrade_bought.connect(func(_id: StringName, _l: int) -> void: _apply_upgrades(true))
	_head.rotation.x = deg_to_rad(start_pitch_deg)
	_caster.camera = _camera
	_hands.attach_camera(_camera, SpellCaster.ELEMENT.hand_visual, SpellCaster.RECIPE.visual)
	_caster.hands = _hands
	_add_outline()
	_build_jet()
	Events.spell_impacted.connect(_on_spell_impacted)
	_grab_point = Marker3D.new()
	_grab_point.position = Vector3(-0.18, -0.32, -0.55)
	_camera.add_child(_grab_point)
	_shards = get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
	# El Vórtice (nodo hito): gira a su alrededor y aspira los fragmentos sueltos.
	var vortex := ManaVortex.new()
	vortex.name = "ManaVortex"
	add_child(vortex)
	_apply_upgrades()


## Las mejoras que tocan los hechizos: el nivel de la Chispa sale de la Potencia.
func _apply_upgrades(celebrate: bool = false) -> void:
	_caster.set_tier(roundi(GameState.stat(&"spark_tier", 0.0)), celebrate)
	_has_double_jump = GameState.stat(&"double_jump", 0.0) > 0.5
	var lev: float = GameState.stat(&"levitation_sec", 0.0)
	if lev > levitation_max:
		levitation_fuel = lev
	levitation_max = lev
	_speed_mult = GameState.stat(&"move_speed_mult", 1.0)
	_walk_mult = 1.0 + (_speed_mult - 1.0) * 0.5
	_has_flight = GameState.stat(&"free_flight", 0.0) > 0.5


## Impulso del cristal (mejora): cada golpe que llega al cristal estando en el aire devuelve
## carga de levitación. Así se sube hasta la punta golpeando.
func _on_spell_impacted(hit: SpellHit) -> void:
	if not hit.by_player or is_on_floor() or levitation_max <= 0.0:
		return
	var refill: float = GameState.stat(&"levitation_refill", 0.0)
	if refill > 0.0:
		levitation_fuel = minf(levitation_max, levitation_fuel + refill)
		refill_flash = 1.0


## Gravedad (Arcano + Tierra): un fragmento llegó al pozo. A la bolsa si cabe (o al Tragón con
## Envío directo); con la bolsa llena, el pozo lo lanza al Tragón igualmente.
func gravity_collect(index: int) -> void:
	if _shards == null:
		return
	if GameState.has_direct_send() or not GameState.is_bag_full():
		_collect(index)
		return
	var pos: Vector3 = _shards.position_of(index)
	var t: ShardType = _shards.collect(index, null)
	GameState.send_direct(t, pos)


## Carga de levitación (0..1) para el HUD.
func fuel_ratio() -> float:
	return levitation_fuel / levitation_max if levitation_max > 0.0 else 0.0


## Chorro de magia bajo los pies al levitar y estallido del doble salto (capa de magia HD).
func _build_jet() -> void:
	var cols := PackedColorArray([Color(1.4, 1.9, 2.2), Color(0.9, 0.5, 1.8), Color(0.5, 0.3, 1.2)])
	_jet = HdFx.embers(70, 0.12, cols)
	_jet.name = "Jet"
	_jet.lifetime = 0.55
	var pm: ParticleProcessMaterial = _jet.process_material
	pm.direction = Vector3.DOWN
	pm.spread = 22.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 5.5
	pm.gravity = Vector3(0, -2.0, 0)
	pm.emission_sphere_radius = 0.22
	_jet.emitting = false
	_jet.position = Vector3(0, 0.05, 0)
	add_child(_jet)
	_jump_burst = HdFx.sparks(36, 4.5, 0.035, cols)
	_jump_burst.name = "JumpBurst"
	(_jump_burst.process_material as ParticleProcessMaterial).direction = Vector3.DOWN
	(_jump_burst.process_material as ParticleProcessMaterial).spread = 70.0
	_jump_burst.position = Vector3(0, 0.05, 0)
	add_child(_jump_burst)
	_jet_audio = AudioStreamPlayer.new()
	_jet_audio.name = "JetAudio"
	_jet_audio.bus = &"SFX"
	_jet_audio.stream = LEVITATE_SFX  # bucle activado en la importación
	_jet_audio.volume_db = -60.0
	add_child(_jet_audio)


## Doble salto, levitación y vuelo libre (mejoras del Grimorio).
func _air_moves(on_floor: bool, delta: float) -> void:
	if on_floor:
		_air_jumps = 1 if _has_double_jump else 0
		_double_jumped = false
		levitation_fuel = minf(
			levitation_max, levitation_fuel + levitation_max / levitate_recharge_sec * delta
		)
	elif not _locked and _coyote <= 0.0 and _air_jumps > 0 and _jump_tap:
		_air_jumps -= 1
		_double_jumped = true
		velocity.y = double_jump_velocity
		_jump_buffer = 0.0
		_fall_speed = 0.0
		_jump_burst.restart()
		AudioDirector.play_sfx(DOUBLE_JUMP_SFX, -5.0)
		_camera.add_trauma(0.08)
	# Levitar: tras el doble salto, mantener Espacio cuando el impulso ya se acaba.
	var want: bool = (
		not on_floor
		and not _locked
		and _double_jumped
		and levitation_max > 0.0
		and levitation_fuel > 0.0
		and Input.is_action_pressed(&"jump")
		and (levitating or _has_flight or velocity.y < 2.0)
	)
	if want:
		if not _has_flight:
			velocity.y = move_toward(
				velocity.y, levitate_speed * _speed_mult, levitate_accel * _speed_mult * delta
			)
		levitation_fuel = maxf(0.0, levitation_fuel - delta)
		_fall_speed = 0.0
		if levitation_fuel <= 0.0:
			AudioDirector.play_sfx(LEVITATE_EMPTY_SFX, -6.0)
			want = false
	if want != levitating:
		levitating = want
		_jet.emitting = want
		var tw := create_tween()
		if want:
			if not _jet_audio.playing:
				_jet_audio.play()
			tw.tween_property(_jet_audio, "volume_db", -6.0, 0.15)
		else:
			tw.tween_property(_jet_audio, "volume_db", -60.0, 0.35)
			tw.tween_callback(_jet_audio.stop)
	# Planear: al soltar Espacio se cae despacio y la carga vuelve poco a poco.
	_gliding = _has_flight and _double_jumped and not on_floor and not levitating
	if _gliding:
		velocity.y = maxf(velocity.y, -glide_fall_speed)
		if not Input.is_action_pressed(&"jump"):
			levitation_fuel = minf(
				levitation_max, levitation_fuel + levitation_max / glide_recharge_sec * delta
			)
	refill_flash = maxf(0.0, refill_flash - delta * 4.0)
	if levitating:
		# Más agudo cuanto menos carga queda: se nota que se acaba.
		_jet_audio.pitch_scale = lerpf(1.25, 0.95, fuel_ratio())


## Empujón de un hechizo que sale de las manos (`impulse` en m/s, en el mundo): el rozamiento
## de siempre lo frena (en el suelo, en un instante; en el aire, algo más).
func knockback(impulse: Vector3) -> void:
	velocity += impulse


## Se sube a algo que lo lleva (el cañón del castillo): va pegado a `seat`, puede mirar pero ni
## andar ni lanzar, y las manos no se ven.
func mount(seat: Node3D) -> void:
	_seat = seat
	velocity = Vector3.ZERO
	_caster.hush()
	_caster.set_process_unhandled_input(false)
	_hands.visible = false
	_hands.orb_enabled = false


func dismount() -> void:
	_seat = null
	velocity = Vector3.ZERO
	_fall_speed = 0.0
	_caster.set_process_unhandled_input(true)
	_hands.visible = true
	_hands.orb_enabled = true


func is_mounted() -> bool:
	return _seat != null


## Lo que mira hacia arriba (rad).
func gaze_pitch() -> float:
	return _head.rotation.x


func get_caster() -> SpellCaster:
	return _caster


func get_camera() -> Camera3D:
	return _camera


## Punto delante de la mano izquierda al que vuela lo que se recoge.
func grab_point() -> Node3D:
	return _grab_point


func _unhandled_input(event: InputEvent) -> void:
	if (
		OS.is_debug_build()
		and event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
		and (event as InputEventKey).physical_keycode == KEY_H
	):
		# Debug: maná gratis para probar el Grimorio.
		GameState.deliver(100)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not _locked:
			look((event as InputEventMouseMotion).relative)


## Gira la mirada con un movimiento de ratón de `relative` píxeles (también la empujan las Artes
## cuando su cursor llega al borde de la pantalla).
func look(relative: Vector2) -> void:
	var sens: float = mouse_sensitivity * Settings.mouse_sensitivity
	rotate_y(-relative.x * sens)
	var dy: float = relative.y * (-1.0 if Settings.invert_y else 1.0)
	_head.rotation.x = clampf(_head.rotation.x - dy * sens, deg_to_rad(-80), deg_to_rad(80))


## Acerca la mirada a un punto (`amount` 0..1 de lo que falta): las minicinemáticas de las Artes. No
## la bloquea, y con un menú abierto no hace nada.
func turn_to(at: Vector3, amount: float) -> void:
	if _locked or _gaze_tween:
		return
	var d: Vector3 = at - _head.global_position
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), amount)
	var pitch: float = atan2(d.y, Vector2(d.x, d.z).length())
	pitch = clampf(pitch, deg_to_rad(-80), deg_to_rad(80))
	_head.rotation.x = lerpf(_head.rotation.x, pitch, amount)


## Abrir el Grimorio: levanta la cabeza al cielo; al cerrarlo, vuelve a mirar donde miraba.
func _stargaze(on: bool, sec: float) -> void:
	if _gaze_tween:
		_gaze_tween.kill()
	elif on:
		_gaze_pitch = _head.rotation.x
	_gaze_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var to: float = deg_to_rad(STARGAZE_PITCH_DEG) if on else _gaze_pitch
	_gaze_tween.tween_property(_head, ^"rotation:x", to, sec)
	if not on:
		_gaze_tween.tween_callback(func() -> void: _gaze_tween = null)


## Vuelo libre: hacia donde se mira (WASD); sin teclas de dirección, hacia arriba.
func _fly(input: Vector2, sprinting: bool, delta: float) -> void:
	var wish := Vector3.UP * levitate_speed
	if input != Vector2.ZERO:
		var gaze: Basis = global_basis * Basis(Vector3.RIGHT, _head.rotation.x)
		wish = (gaze * Vector3(input.x, 0.0, input.y)).normalized()
		wish *= flight_sprint_speed if sprinting else flight_speed
	velocity = velocity.move_toward(wish * _speed_mult, flight_accel * _speed_mult * delta)


## El valle se acaba en un borde sin suelo y el cielo no tiene nada más arriba: ahí se frena.
func _keep_in_valley() -> void:
	var edge: float = WorldLayout.VALLEY_LIMIT
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		if absf(global_position[axis]) > edge:
			global_position[axis] = clampf(global_position[axis], -edge, edge)
			velocity[axis] = 0.0
	if global_position.y > WorldLayout.SKY_LIMIT:
		velocity.y = minf(velocity.y, 0.0)


func _physics_process(delta: float) -> void:
	if _seat:
		var to: Vector3 = _seat.global_position
		global_position = global_position.lerp(to, 1.0 - exp(-delta * 14.0))
		_camera.bob = Vector2.ZERO
		_hands.move_speed = 0.0
		return
	# Volando se roza el cristal sin aterrizar, salvo que se baje a propósito.
	var skimming: bool = (
		levitating
		and _has_flight
		and rad_to_deg(_head.rotation.x) > flight_land_pitch_deg
		and Input.is_action_pressed(&"jump")
	)
	var on_floor: bool = is_on_floor() and not skimming
	if not on_floor and not (levitating and _has_flight):
		velocity.y -= _gravity * delta
		_fall_speed = maxf(_fall_speed, -velocity.y)
	_coyote = coyote_sec if on_floor else maxf(0.0, _coyote - delta)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	var held: bool = Input.is_action_pressed(&"jump")
	_jump_tap = held and not _jump_was_held and not _locked
	_jump_was_held = held
	if _jump_tap:
		_jump_buffer = jump_buffer_sec
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
		_fall_speed = 0.0
		AudioDirector.play_sfx(JUMP_SFX, -6.0)
	_air_moves(on_floor, delta)
	var input: Vector2 = (
		Vector2.ZERO
		if _locked
		else Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	)
	# Correr: sólo hacia delante (como en casi todos los FPS). También en el aire: saltar no frena.
	var sprinting: bool = not _locked and Input.is_action_pressed(&"sprint") and input.y < -0.3
	if levitating and _has_flight:
		_fly(input, sprinting, delta)
	else:
		var speed: float = sprint_speed * _speed_mult if sprinting else walk_speed * _walk_mult
		var wish: Vector3 = (global_basis * Vector3(input.x, 0.0, input.y)).normalized() * speed
		# En el aire se controla menos (levitando o planeando, algo más).
		var grip: float = 1.0 if on_floor else (0.7 if levitating or _gliding else 0.35)
		var accel: float = acceleration * _speed_mult * grip
		var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(wish, accel * delta)
		velocity.x = flat.x
		velocity.z = flat.z
	var pace: float = Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	_keep_in_valley()
	_land_and_steps(pace, sprinting, delta)
	# Más deprisa se dan zancadas más largas, no más pasos por segundo.
	_hands.move_speed = pace / _stride_mult(sprinting) if is_on_floor() else 0.0
	_hands.airborne = not is_on_floor()
	_update_pickup(delta)


func _stride_mult(sprinting: bool) -> float:
	return _speed_mult if sprinting else _walk_mult


## Pasos sobre la hierba, cabeceo de cámara, campo de visión al correr y caída al aterrizar.
func _land_and_steps(speed: float, sprinting: bool, delta: float) -> void:
	var on_floor: bool = is_on_floor()
	if on_floor and not _was_on_floor:
		var strength: float = clampf((_fall_speed - 2.0) / 8.0, 0.0, 1.0)
		if _fall_speed > 2.5:
			_camera.land(strength)
			AudioDirector.play_sfx(LAND_SFX, lerpf(-10.0, -2.0, strength))
			_hands.play_grab()
		_fall_speed = 0.0
		_step_dist = 0.0
	_was_on_floor = on_floor
	# Cuanto más rápido se corre, más se abre la vista.
	var rush: float = _speed_mult if sprinting else 0.0
	_camera.sprint = move_toward(_camera.sprint, rush, delta * 4.0)
	var longer: float = _stride_mult(sprinting)
	if on_floor and speed > 0.5:
		_step_dist += speed * delta
		_bob_phase += speed * delta * PI / (step_length * longer)
		var stride: float = step_length * longer * (1.25 if sprinting else 1.0)
		if _step_dist >= stride:
			_step_dist = 0.0
			AudioDirector.play_sfx(_steps, -8.0 if sprinting else -11.0)
	var amp: float = clampf(speed / (walk_speed * longer), 0.0, 1.8) if on_floor else 0.0
	_camera.bob = Vector2(cos(_bob_phase) * 0.012, absf(sin(_bob_phase)) * 0.02) * amp


## Resalta el fragmento al que apuntas (o el más cercano delante) y lo recoge con F.
func _update_pickup(delta: float) -> void:
	if _shards == null:
		_shards = get_tree().get_first_node_in_group(&"shard_pool") as ShardPool
		if _shards == null:
			return
	var from: Vector3 = _camera.global_position
	var forward: Vector3 = -_camera.global_basis.z
	if _update_tear_pickup(from, forward, delta):
		return
	var query := PhysicsRayQueryParameters3D.create(
		from, from + forward * pickup_range, ShardPool.SHARD_LAYER | 1 | (1 << 1)
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var target: int = -1
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		target = _shards.index_of(collider)
	if target < 0:
		var ahead: Vector3 = global_position + Vector3(forward.x, 0.0, forward.z).normalized() * 1.2
		target = _shards.nearest(ahead, pickup_assist_radius)
	if target != _target_shard:
		_target_shard = target
		_shards.set_highlight(target)
		Events.shard_targeted.emit(_shards.type_of(target) if target >= 0 else null)
	_pickup_cooldown = maxf(0.0, _pickup_cooldown - delta)
	if (
		target >= 0
		and not _locked
		and _pickup_cooldown <= 0.0
		and Input.is_action_pressed(&"interact")
	):
		_pickup_cooldown = pickup_repeat_sec
		if GameState.is_bag_full() and not GameState.has_direct_send():
			# No cabe: el fragmento se queda en el suelo y el HUD avisa.
			Events.bag_full.emit()
			_pickup_cooldown = 0.4
		else:
			_collect(target)
			# Recogido con la tecla: el aviso "[F] RECOGER" se va retirando (ver Hud).
			GameState.progression.learn(&"pickup")
	_update_telekinesis(delta)


## Una Lágrima del Núcleo a la vista tiene prioridad: se resalta y F la recoge (no ocupa la
## bolsa). Devuelve true si hay una apuntada (entonces no se miran los fragmentos).
func _update_tear_pickup(from: Vector3, forward: Vector3, delta: float) -> bool:
	if _tears == null:
		_tears = get_tree().get_first_node_in_group(&"core_tears") as CoreTears
		if _tears == null:
			return false
	var tear: int = _tears.target(from, forward, pickup_range * 1.6)
	if tear < 0:
		var ahead: Vector3 = global_position + Vector3(forward.x, 0.0, forward.z).normalized() * 1.2
		tear = _tears.nearest(ahead, pickup_assist_radius * 1.4)
	if tear != _target_tear:
		_target_tear = tear
		_tears.set_highlight(tear)
		if tear >= 0 and _target_shard >= 0:
			_target_shard = -1
			_shards.set_highlight(-1)
		Events.shard_targeted.emit(CoreTears.TEAR_TYPE if tear >= 0 else null)
	if tear < 0:
		return false
	_pickup_cooldown = maxf(0.0, _pickup_cooldown - delta)
	if not _locked and _pickup_cooldown <= 0.0 and Input.is_action_pressed(&"interact"):
		_pickup_cooldown = pickup_repeat_sec * 2.0
		_tears.collect(tear, _grab_point)
		_hands.play_grab()
		_camera.punch_fov(-2.5)
		_target_tear = -1
		Events.shard_targeted.emit(null)
	_update_telekinesis(delta)
	return true


func _collect(index: int) -> void:
	var pos: Vector3 = _shards.position_of(index)
	if GameState.has_direct_send():
		# Envío directo: el fragmento desaparece del suelo y vuela solo al Tragón.
		var t: ShardType = _shards.collect(index, null)
		GameState.send_direct(t, pos)
		if index == _target_shard:
			_target_shard = -1
			Events.shard_targeted.emit(null)
		return
	var type: ShardType = _shards.collect(index, _grab_point)
	GameState.collect_shard(type, pos)
	_hands.play_grab()
	if index == _target_shard:
		_target_shard = -1
		Events.shard_targeted.emit(null)


## Telequinesis (mejora): los fragmentos cercanos vuelan solos a la mano mientras quepan.
func _update_telekinesis(delta: float) -> void:
	var radius: float = GameState.stat(&"telekinesis_radius", 0.0)
	if radius <= 0.0 or _locked or (GameState.is_bag_full() and not GameState.has_direct_send()):
		return
	_telekinesis_timer = maxf(0.0, _telekinesis_timer - delta)
	if _telekinesis_timer > 0.0:
		return
	var i: int = _shards.nearest(global_position, radius)
	if i >= 0:
		_telekinesis_timer = telekinesis_interval_sec
		_collect(i)


func _add_outline() -> void:
	var quad := MeshInstance3D.new()
	quad.name = "OutlinePost"
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	quad.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	# Antes que el resto de transparentes: así las partículas quedan por encima del contorno.
	mat.render_priority = -100
	quad.material_override = mat
	quad.extra_cull_margin = 16384.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_camera.add_child(quad)
