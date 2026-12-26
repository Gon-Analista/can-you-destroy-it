class_name Doom
extends Node3D
## DOOM, el hechizo que no hay que usar. Se aprende del pergamino que cae al romper el Núcleo
## (`DoomScroll`) y se lanza manteniendo su tecla (R), con la pantalla pidiendo que no. Se acaba
## todo:
## 1. la mota: una semilla negra sale de las manos y sube al cielo;
## 2. el valle: se abre en un agujero negro, el cielo se rasga y el suelo entero sube en remolino,
##    contigo (`DoomHole`);
## 3. el planeta: desde el espacio, el agujero lo vacía (`doom_space.gdshader`) y luego te traga;
## 4. el negro, dos frases y el Altar del Renacer, ya sin vuelta atrás.
## Mientras dura manda él: el jugador no se mueve y ninguna tecla hace nada. Sólo se ve: la partida
## no cambia hasta renacer, así que cerrar el juego a medias no rompe nada.

signal finished

enum State { IDLE, HOLD, CAST, DONE }

const ACTION: StringName = &"cast_doom"
## Clave en `Progression.learned`.
const LEARNED: StringName = &"doom"
const SPACE_SHADER: Shader = preload("res://ending/doom/doom_space.gdshader")
const HOLD_SFX: AudioStream = preload("res://audio/sfx/sfx_doom_hold_01.ogg")
const CANCEL_SFX: AudioStream = preload("res://audio/sfx/sfx_spark_fizzle_01.ogg")
## La banda sonora entera, a la vez que las tomas de abajo.
const DOOM_SFX: AudioStream = preload("res://audio/sfx/sfx_doom_01.ogg")
const SPACE_SIZE := Vector2i(640, 360)
const HOLD_SEC: float = 2.6
## Dicho en voz alta (VoiceSpells): avisa este tiempo, con la barra a medias, y hay que repetirlo.
const SPOKEN_SEC: float = 6.0
const SPOKEN_RATIO: float = 0.6
## Momentos (s desde que se lanza), los mismos que `sfx_doom` en tools/sfx/world.py.
const BIRTH_AT: float = 1.7
const SPACE_AT: float = 11.0
const PLUNGE_AT: float = 20.0
const BLACK_AT: float = 23.0
const WORDS_AT: Array[float] = [24.4, 27.2]
const ALTAR_AT: float = 30.0
## Dónde se abre: delante del jugador y en alto (m).
const AHEAD_M: float = 95.0
const HEIGHT_M: float = 78.0
## Toma del espacio: [s, cámara, a dónde mira, comido, radio del horizonte].
const SHOTS: Array[Array] = [
	[0.0, Vector3(-3.5, 0.35, 1.35), Vector3(-2.9, 0.1, 0.0), 0.0, 0.1],
	[1.6, Vector3(-2.4, 0.9, 3.9), Vector3(-2.0, 0.0, 0.0), 0.05, 0.2],
	[4.0, Vector3(-0.3, 0.95, 3.1), Vector3(-1.75, 0.0, 0.0), 0.36, 0.3],
	[7.0, Vector3(0.9, 1.2, 3.7), Vector3(-1.1, 0.0, 0.0), 0.72, 0.44],
	[9.0, Vector3(0.7, 1.0, 5.2), Vector3(-0.15, 0.0, 0.0), 1.0, 0.62],
	[10.4, Vector3(0.35, 0.6, 3.3), Vector3.ZERO, 1.0, 0.7],
	[12.0, Vector3(0.0, 0.02, 0.1), Vector3.ZERO, 1.0, 0.8],
]

## Color de la imagen desde que se abre el agujero.
const GRADE: Dictionary[StringName, Variant] = {
	&"tonemap_mode": Environment.TONE_MAPPER_ACES,
	&"adjustment_color_correction": null,
	&"adjustment_saturation": 1.3,
	&"adjustment_contrast": 1.08,
	&"adjustment_brightness": 1.0,
}

var state: State = State.IDLE

var _main: Main
var _world: SubViewport
var _player: Player
var _hud: Hud
var _day_night: DayNight
var _hole: DoomHole
var _overlay: DoomOverlay
var _space: TextureRect
var _space_view: SubViewport
var _space_mat: ShaderMaterial
var _hold: float = 0.0
var _spoken_left: float = 0.0
var _hold_player: AudioStreamPlayer
var _t: float = 0.0
var _born: bool = false
var _in_space: bool = false
var _said: int = 0
var _from: Vector3
var _at: Vector3
var _start: Vector3
var _glare: OmniLight3D
## El entorno es un recurso de la escena, que sobrevive a recargarla: se deja como estaba.
var _env: Environment
var _env_was: Dictionary[StringName, Variant] = {}


func setup(main: Main, world: SubViewport, player: Player, hud: Hud, day_night: DayNight) -> void:
	_main = main
	_world = world
	_player = player
	_hud = hud
	_day_night = day_night


func _ready() -> void:
	add_to_group(&"doom")
	_hole = DoomHole.new()
	_hole.name = "DoomHole"
	add_child(_hole)
	_glare = OmniLight3D.new()
	_glare.light_color = Color(1.0, 0.36, 0.14)
	_glare.omni_range = 420.0
	_glare.omni_attenuation = 0.6
	_glare.shadow_enabled = false
	_glare.visible = false
	add_child(_glare)
	_hold_player = AudioStreamPlayer.new()
	_hold_player.stream = HOLD_SFX
	_hold_player.bus = &"SFX"
	add_child(_hold_player)
	_overlay = DoomOverlay.new()
	_overlay.name = "DoomOverlay"
	_build_space()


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


## La toma del espacio, en su ventana pequeña, dentro del valle y por debajo de las manos.
func _build_space() -> void:
	_space_view = SubViewport.new()
	_space_view.name = "SpaceViewport"
	_space_view.size = SPACE_SIZE
	_space_view.disable_3d = true
	_space_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_space_view)
	var rect := ColorRect.new()
	rect.size = Vector2(SPACE_SIZE)
	_space_mat = ShaderMaterial.new()
	_space_mat.shader = SPACE_SHADER
	rect.material = _space_mat
	_space_view.add_child(rect)
	var layer := CanvasLayer.new()
	layer.name = "SpaceLayer"
	layer.layer = -1
	layer.custom_viewport = _world
	add_child(layer)
	_space = TextureRect.new()
	_space.texture = _space_view.get_texture()
	_space.stretch_mode = TextureRect.STRETCH_SCALE
	_space.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_space.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_space.visible = false
	layer.add_child(_space)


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
	Events.hint.emit(tr("DI DOOM OTRA VEZ SI QUIERES QUE SE ACABE TODO"), Color("#ff2a22"))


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
		Events.hint.emit(tr("GRACIAS."), DoomOverlay.C_PAPER)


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
	caster.hands.play_cast(0)
	caster.hands.play_cast(1)
	caster.process_mode = Node.PROCESS_MODE_DISABLED
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_hide_hud()
	AudioDirector.play_sfx(DOOM_SFX, 0.0)
	AudioDirector.fade_theme(-60.0, 0.8)
	AudioDirector.set_music_layers(0, 1.2)
	var cam: Camera3D = _player.get_camera()
	var ahead: Vector3 = -cam.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.05 else -_player.global_basis.z
	_start = _player.global_position
	_from = _palms()
	_at = _start + ahead * AHEAD_M
	_at.y = maxf(Valley.ground_height(_at.x, _at.z), _start.y - 10.0) + HEIGHT_M
	_hole.appear(_from)


func _hide_hud() -> void:
	_hud.set_process(false)
	for c: Node in _hud.get_children():
		if c is CanvasItem and c != _overlay and not c is RebirthAltar:
			(c as CanvasItem).visible = false
			# Los que se enseñan solos (los botones del ratón libre) tampoco vuelven.
			c.process_mode = Node.PROCESS_MODE_DISABLED


func _play(delta: float) -> void:
	_player.get_caster().hands.hush = 1.0
	if _t < SPACE_AT:
		_play_valley(delta)
	elif _t < BLACK_AT:
		if not _in_space:
			_leave_world()
		_play_space(_t - SPACE_AT)
	elif _in_space:
		_in_space = false
		_overlay.set_black(1.0)
		_space.visible = false
		_space_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_player.get_caster().hands.visible = false
	while _said < WORDS_AT.size() and _t >= WORDS_AT[_said]:
		_overlay.say(tr(DoomOverlay.LAST_WORDS[_said]))
		_said += 1
	if _t >= ALTAR_AT:
		state = State.DONE
		_overlay.say("")
		finished.emit()


## La mota sube, revienta en un agujero negro y el valle se va detrás.
func _play_valley(delta: float) -> void:
	var up: float = clampf(_t / BIRTH_AT, 0.0, 1.0)
	_hole.global_position = _from.lerp(_at, up * up * up)
	_player.turn_to(_hole.global_position, 1.0 - exp(-delta * (1.2 + 3.0 * up)))
	if _t < BIRTH_AT:
		_hole.radius = lerpf(0.05, 0.9, up)
		return
	if not _born:
		_open_hole()
	var s: float = _t - BIRTH_AT
	var pop: float = 1.0 - pow(1.0 - minf(s / 0.7, 1.0), 3.0)
	_hole.radius = 0.9 + 9.0 * pop + 13.0 * smoothstep(1.0, 9.0, s)
	_hole.disk = 0.75 * smoothstep(0.3, 4.5, s)
	_hole.torn = pow(clampf(s / 3.4, 0.0, 1.0), 1.4)
	_hole.pull = pow(clampf((s - 0.9) / 8.2, 0.0, 1.0), 1.9)
	_hole.flash = maxf(0.0, 1.0 - s * 2.2) * 0.8
	_shake(delta * lerpf(2.6, 4.2, smoothstep(0.0, 9.0, s)))
	_darken(smoothstep(0.0, 2.6, s))
	# El suelo se va de debajo de los pies y tú detrás, cada vez más deprisa.
	var lift: float = clampf((_t - (SPACE_AT - 4.6)) / 4.6, 0.0, 1.0)
	_player.global_position = (
		_start.lerp(_at, 0.72 * pow(lift, 3.2)) + Vector3.UP * 9.0 * smoothstep(0.0, 0.7, lift)
	)
	var cam: CameraRig = _player.get_camera() as CameraRig
	if cam:
		cam.stretch = 22.0 * pow(lift, 2.0) * Settings.screen_shake
	# El corte al espacio va detrás de un fogonazo de brasa.
	_overlay.set_black(smoothstep(SPACE_AT - 0.22, SPACE_AT, _t))


func _open_hole() -> void:
	_born = true
	_hole.scatter(_start)
	ScreenDistortion.shock(_at, 160.0, 1.0, 1.6)
	_day_night.set_process(false)
	_glare.global_position = _at
	_glare.visible = true
	# AgX y el color de la noche lavan los naranjas del disco. El cambio lo tapa el fogonazo.
	_env = _environment()
	for key: StringName in GRADE:
		_env_was[key] = _env.get(key)
		_env.set(key, GRADE[key])
	# Lo que el remolino saca de su sitio no puede recortarse por donde estaba.
	for n: Node in _world.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n
		g.extra_cull_margin = maxf(g.extra_cull_margin, 600.0)
	for path: NodePath in [^"ValleyCelebration", ^"Fireflies", ^"CrystalClouds", ^"DoomScroll"]:
		var n3: Node3D = _world.get_node_or_null(path) as Node3D
		if n3:
			n3.visible = false
			n3.process_mode = Node.PROCESS_MODE_DISABLED
	var herd: CritterHerd = CritterHerd.instance()
	if herd:
		for c: Critter in herd.critters():
			if c.is_alive():
				c.startle(_at)
	for bus: StringName in [&"Ambience"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), true)


func _environment() -> Environment:
	return (_world.get_node(^"WorldEnvironment") as WorldEnvironment).environment


## El día se apaga: queda la brasa del disco como única luz.
func _darken(k: float) -> void:
	var env: Environment = _environment()
	env.ambient_light_color = env.ambient_light_color.lerp(Color(0.42, 0.13, 0.2), k * 0.2)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.42, k * 0.2)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.16, 0.02, 0.03), k * 0.2)
	var sun: DirectionalLight3D = _world.get_node(^"Sun") as DirectionalLight3D
	sun.light_energy = lerpf(sun.light_energy, 0.12, k * 0.2)
	sun.light_color = sun.light_color.lerp(Color(1.0, 0.4, 0.3), k * 0.2)
	_glare.light_energy = 5.0 * k


# --- El planeta ----------------------------------------------------------------------------------


func _leave_world() -> void:
	_in_space = true
	_hole.visible = false
	_world.disable_3d = true
	var magic: MagicLayer = _main.get_node(^"MagicView") as MagicLayer
	magic.set_drawing(false)
	magic.visible = false
	_space.visible = true
	_space_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam: CameraRig = _player.get_camera() as CameraRig
	if cam:
		cam.stretch = 0.0


func _play_space(s: float) -> void:
	_overlay.set_black(1.0 - smoothstep(0.0, 0.35, s))
	var i: int = 0
	while i < SHOTS.size() - 2 and s > (SHOTS[i + 1][0] as float):
		i += 1
	var a: Array = SHOTS[i]
	var b: Array = SHOTS[i + 1]
	var t0: float = a[0]
	var t1: float = b[0]
	var u: float = clampf((s - t0) / (t1 - t0), 0.0, 1.0)
	var pos: Vector3 = _spline(1, i, u)
	var look: Vector3 = _spline(2, i, u)
	var fall: float = clampf((_t - PLUNGE_AT) / (BLACK_AT - PLUNGE_AT), 0.0, 1.0)
	var basis_now := Basis.looking_at((look - pos).normalized(), Vector3.UP)
	basis_now = basis_now.rotated(basis_now.z, 0.12 * sin(s * 0.5) + 2.4 * fall * fall)
	var eaten0: float = a[3]
	var eaten1: float = b[3]
	var rs0: float = a[4]
	var rs1: float = b[4]
	_space_mat.set_shader_parameter(&"clock", s)
	_space_mat.set_shader_parameter(&"eaten", lerpf(eaten0, eaten1, u))
	_space_mat.set_shader_parameter(&"rs", lerpf(rs0, rs1, u))
	_space_mat.set_shader_parameter(&"cam_pos", pos)
	_space_mat.set_shader_parameter(&"cam_x", basis_now.x)
	_space_mat.set_shader_parameter(&"cam_y", basis_now.y)
	_space_mat.set_shader_parameter(&"cam_z", basis_now.z)
	_space_mat.set_shader_parameter(&"zoom", lerpf(1.3, 0.75, fall * fall))
	_space_mat.set_shader_parameter(&"planet", Vector3(-2.9 + 0.5 * smoothstep(2.0, 9.0, s), 0, 0))
	_stretch_hands(fall)


## Curva suave por los fotogramas clave de `SHOTS` (columna `col`).
func _spline(col: int, i: int, u: float) -> Vector3:
	var p0: Vector3 = SHOTS[maxi(i - 1, 0)][col]
	var p1: Vector3 = SHOTS[i][col]
	var p2: Vector3 = SHOTS[i + 1][col]
	var p3: Vector3 = SHOTS[mini(i + 2, SHOTS.size() - 1)][col]
	return p1.cubic_interpolate(p2, p0, p3, u)


## Las manos, que son lo único tuyo que ves, se estiran hacia el centro y se van por él.
func _stretch_hands(k: float) -> void:
	var hands: WizardHands = _player.get_caster().hands
	var c := Vector2(320.0, 180.0)
	var e: float = k * k
	var narrow := Vector2(
		1.0 - 0.97 * pow(e, 0.6), 1.0 + 0.7 * sin(minf(e * 2.2, 1.0) * PI) - 0.98 * e
	)
	var t := Transform2D(1.1 * e, narrow, 0.0, Vector2.ZERO)
	t.origin = c - t.basis_xform(c)
	hands.transform = t


## Pantalla de carga: compila los sombreadores (sin verse).
func warm_up(at: Vector3) -> void:
	_hole.warm_up(at)
	_space_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _exit_tree() -> void:
	for key: StringName in _env_was:
		_env.set(key, _env_was[key])
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"), false)
