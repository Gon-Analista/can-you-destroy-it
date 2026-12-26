class_name Doom
extends Node3D
## DOOM, el hechizo que no hay que usar. Se aprende del pergamino que cae al romper el Núcleo
## (`DoomScroll`) y se lanza manteniendo su tecla (R). Lo conjuras tú, con las manos (`DoomHands`):
## 1. en el valle abres los sellos del suelo y del cielo, y saltas a través de ellos (`DoomValley`);
## 2. en el espacio, tras unos segundos de vacío sin un solo sonido, abres otros tres y los aprietas
##    hasta que nace el agujero negro (`DoomSpace`);
## 3. se come la Tierra, rompe los sellos que lo sujetaban y te traga;
## 4. queda la energía para renacer: el Altar del Renacer o cerrar el juego.
## Mientras dura manda él: el jugador no se mueve y ninguna tecla hace nada. Sólo se ve: la partida
## no cambia hasta renacer, así que cerrar el juego a medias no rompe nada.

signal finished

enum State { IDLE, HOLD, CAST, DONE }

const ACTION: StringName = &"cast_doom"
## Clave en `Progression.learned`.
const LEARNED: StringName = &"doom"
const HOLD_SFX: AudioStream = preload("res://audio/sfx/sfx_doom_hold_01.ogg")
const CANCEL_SFX: AudioStream = preload("res://audio/sfx/sfx_spark_fizzle_01.ogg")
## La banda sonora entera, a la vez que la imagen.
const DOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_doom_01.ogg")
const HOLD_SEC: float = 2.6
## Dicho en voz alta (VoiceSpells): avisa este tiempo, con la barra a medias, y hay que repetirlo.
const SPOKEN_SEC: float = 6.0
const SPOKEN_RATIO: float = 0.6
## Momentos (s desde que se lanza), los mismos que `sfx_doom` en tools/sfx/world.py.
## Los tres gestos del valle, las palmas que se juntan y el salto.
const SEAL_1: float = 1.1
const SEAL_2: float = 2.3
const SEAL_3: float = 3.3
const CLAP: float = 4.4
const JUMP: float = 5.5
## El espacio: silencio hasta el primer sello.
const SPACE: float = 8.5
const RING_1: float = 12.4
const RING_2: float = 13.8
const RING_3: float = 15.1
const SQUEEZE: float = 16.3
const BORN: float = 18.2
## Se rompen los sellos, empieza a deshacerte y ya no queda nada.
const BREAK: float = 26.6
const TAKEN: float = 28.6
const BLACK: float = 33.0
const CHOICE: float = 35.2

var state: State = State.IDLE

var _main: Main
var _world: SubViewport
var _player: Player
var _hud: Hud
var _day_night: DayNight
var _overlay: DoomOverlay
var _valley: DoomValley
var _space: DoomSpace
var _hands: DoomHands
var _hold: float = 0.0
var _spoken_left: float = 0.0
var _hold_player: AudioStreamPlayer
var _t: float = 0.0
var _in_space: bool = false
var _dark: bool = false
var _start: Vector3
var _ahead: Vector3


func setup(main: Main, world: SubViewport, player: Player, hud: Hud, day_night: DayNight) -> void:
	_main = main
	_world = world
	_player = player
	_hud = hud
	_day_night = day_night


func _ready() -> void:
	add_to_group(&"doom")
	_valley = DoomValley.new()
	_valley.name = "DoomValley"
	add_child(_valley)
	_space = DoomSpace.new()
	_space.name = "DoomSpace"
	add_child(_space)
	_space.build(_world)
	_hold_player = AudioStreamPlayer.new()
	_hold_player.stream = HOLD_SFX
	_hold_player.bus = &"SFX"
	add_child(_hold_player)
	_overlay = DoomOverlay.new()
	_overlay.name = "DoomOverlay"
	_overlay.reborn.connect(finished.emit)


func overlay() -> DoomOverlay:
	return _overlay


## Ya se ha cogido el pergamino (y el Núcleo sigue roto: al renacer hay que volver a ganárselo).
static func is_known() -> bool:
	var prog: Progression = GameState.progression
	return prog.game_complete and prog.times(LEARNED) > 0


## 0..1: cuánto se lleva mantenida la tecla (para la barra de hechizos).
func hold_ratio() -> float:
	return clampf(_hold / HOLD_SEC, 0.0, 1.0)


## Avisando o en marcha: nada más puede abrirse.
func is_busy() -> bool:
	return state != State.IDLE


func learn() -> void:
	GameState.progression.learn(LEARNED)
	SaveSystem.save_game()
	_overlay.show_learned(SpellBar.key_of(ACTION))


## Con DOOM en marcha, ni pausa ni hechizos ni ratón: no hay vuelta atrás.
func _input(event: InputEvent) -> void:
	if state == State.CAST:
		var key := event as InputEventKey
		if key == null or key.keycode != KEY_F4:
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	match state:
		State.IDLE, State.HOLD:
			_update_hold(delta)
		State.CAST:
			_t += delta
			_play(delta)


# --- La tecla ------------------------------------------------------------------------------------


func _can_hold() -> bool:
	var caster: SpellCaster = _player.get_caster()
	return (
		is_known()
		and FreeMouse.playing()
		and not _hud.mouse_screen_open()
		and not caster.is_combining()
		and not caster.arts.is_channeling()
	)


## Se ha dicho su nombre. La primera vez sólo avisa, como al empezar a mantener la tecla; si se
## repite mientras avisa, se acaba todo. Si no se sabe, nada.
func speak() -> void:
	if state == State.CAST or state == State.DONE or not _can_hold():
		return
	if _spoken_left > 0.0:
		cast()
		return
	_spoken_left = SPOKEN_SEC
	Events.hint.emit(tr("DI DOOM OTRA VEZ PARA USAR"), Color("#ff2a22"))


func _update_hold(delta: float) -> void:
	var pressed: bool = Input.is_action_pressed(ACTION)
	_spoken_left = maxf(0.0, _spoken_left - delta)
	if (pressed or _spoken_left > 0.0) and _can_hold():
		if state == State.IDLE:
			state = State.HOLD
			_hold_player.play()
			_player.get_caster().hush()
		_hold += delta
		if not pressed:
			_hold = minf(_hold, HOLD_SEC * SPOKEN_RATIO)
		var k: float = hold_ratio()
		_overlay.warn(maxf(k, 0.001))
		_shake(delta * (0.6 + 2.4 * k))
		ScreenDistortion.pinch(_palms(), 3.0, 0.5 * k)
		if _hold >= HOLD_SEC:
			cast()
	elif state == State.HOLD:
		state = State.IDLE
		_hold = 0.0
		_spoken_left = 0.0
		_hold_player.stop()
		_overlay.warn(0.0)
		AudioDirector.play_sfx(CANCEL_SFX, -6.0, 0.6)


func _shake(amount: float) -> void:
	var cam: CameraRig = _player.get_camera() as CameraRig
	if cam:
		cam.add_trauma(amount)


## Entre las dos manos.
func _palms() -> Vector3:
	var cam: Camera3D = _player.get_camera()
	return cam.global_position - cam.global_basis.z * 1.6 - cam.global_basis.y * 0.35


# --- Se acaba todo -------------------------------------------------------------------------------


func cast() -> void:
	if state == State.CAST or state == State.DONE:
		return
	state = State.CAST
	_t = 0.0
	_hold = HOLD_SEC
	_hold_player.stop()
	_overlay.warn(0.0)
	GameState.progression.spells_cast += 1
	var caster: SpellCaster = _player.get_caster()
	caster.hush()
	caster.process_mode = Node.PROCESS_MODE_DISABLED
	caster.hands.process_mode = Node.PROCESS_MODE_ALWAYS
	_hands = DoomHands.new(caster.hands.take_over())
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_hide_hud()
	_hush_valley()
	AudioDirector.play_sfx(DOOM_SFX, 0.0)
	_start = _player.global_position
	_ahead = -_player.global_basis.z
	_valley.begin(_world, _start)


func _hide_hud() -> void:
	_hud.set_process(false)
	for c: Node in _hud.get_children():
		if c is CanvasItem and c != _overlay and not c is RebirthAltar:
			(c as CanvasItem).visible = false
			# Los que se enseñan solos (los botones del ratón libre) tampoco vuelven.
			c.process_mode = Node.PROCESS_MODE_DISABLED


## Se para la fiesta y calla todo lo demás: sólo suena el conjuro.
func _hush_valley() -> void:
	AudioDirector.fade_theme(-60.0, 0.8)
	AudioDirector.set_music_layers(0, 1.2)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"), true)
	_day_night.set_process(false)
	# Lo que el remolino saca de su sitio no puede recortarse por donde estaba.
	for n: Node in _world.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n
		g.extra_cull_margin = maxf(g.extra_cull_margin, 500.0)
	for path: NodePath in [^"ValleyCelebration", ^"Fireflies", ^"CrystalClouds", ^"DoomScroll"]:
		var n3: Node3D = _world.get_node_or_null(path) as Node3D
		if n3:
			n3.visible = false
			n3.process_mode = Node.PROCESS_MODE_DISABLED
	# La criatura que cruce el cielo se desvanece y no viene ninguna más.
	var sky: SkyLife = SkyLife.instance()
	if sky:
		sky.set_process(false)
		if sky.current():
			sky.current().leave()
	var herd: CritterHerd = CritterHerd.instance()
	if herd:
		for c: Critter in herd.critters():
			if c.is_alive():
				c.startle(_start)


func _play(delta: float) -> void:
	if _t < BLACK:
		_hands.play(_t, delta)
	if _t < SPACE:
		_play_valley(delta)
	elif _t < BLACK:
		if not _in_space:
			_leave_world()
		_space.play(_t)
		# El corte: del cielo rasgado al vacío. Al final, el negro del agujero.
		_overlay.set_black(1.0 - smoothstep(SPACE, SPACE + 0.5, _t))
	elif not _dark:
		_dark = true
		_overlay.set_black(1.0)
		_space.set_on(false)
		_player.get_caster().hands.visible = false
	if _t >= CHOICE:
		state = State.DONE
		_overlay.offer()


func _play_valley(delta: float) -> void:
	var cam: CameraRig = _player.get_camera() as CameraRig
	_player.global_position = _valley.player_at(_t)
	_player.turn_to(cam.global_position + _look(), 1.0 - exp(-delta * 5.0))
	_valley.play(_t, delta, cam)
	var jump: float = clampf((_t - JUMP) / (SPACE - JUMP), 0.0, 1.0)
	cam.stretch = 24.0 * sin(minf(jump * 1.6, 1.0) * PI * 0.5) * Settings.screen_shake
	for beat: float in [SEAL_1, SEAL_2, SEAL_3, JUMP]:
		if _t >= beat and _t - delta < beat:
			_shake(0.75 if beat < JUMP else 1.0)
			ScreenDistortion.shock(_start + _ahead * 8.0, 60.0, 0.6, 0.9)
	_shake(delta * (1.2 * smoothstep(SEAL_3, JUMP, _t) + 1.6 * jump))
	_overlay.set_black(smoothstep(SPACE - 0.45, SPACE - 0.05, _t))


## Hacia dónde miras: al sello del suelo, al cielo que se abre, al frente al juntar las manos,
## arriba al saltar y, ya en lo alto, abajo: el valle entero ardiendo bajo tus pies.
func _look() -> Vector3:
	if _t < SEAL_2 - 0.5:
		return _ahead * 1.0 + Vector3.DOWN * (0.42 if _t > 0.5 else 0.1)
	if _t < CLAP - 0.4:
		return _ahead + Vector3.UP * 1.25
	if _t < JUMP - 0.1:
		return _ahead + Vector3.UP * 0.12
	if _t < JUMP + 1.35:
		return _ahead + Vector3.UP * 3.2
	return _ahead + Vector3.DOWN * 2.6


func _leave_world() -> void:
	_in_space = true
	_valley.visible = false
	_world.disable_3d = true
	var magic: MagicLayer = _main.get_node(^"MagicView") as MagicLayer
	magic.set_drawing(false)
	magic.visible = false
	_space.set_on(true)
	var cam: CameraRig = _player.get_camera() as CameraRig
	if cam:
		cam.stretch = 0.0


## Pantalla de carga: compila los sombreadores (sin verse).
func warm_up(at: Vector3) -> void:
	_valley.warm_up(at)
	_space.warm_up()


func _exit_tree() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"), false)
