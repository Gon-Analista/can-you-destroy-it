class_name TitleScreen
extends Control
## Pantalla de título: ligera (sin mundo 3D) para que el juego arranque al instante. La
## ilustración (el aprendiz con su chispita ante el Cristal Madre) va en tres capas que se mueven
## un poco con el ratón; la pintan `tools/blender/title_scene.py` y `tools/title_art.py`. Encima,
## destellos en el cristal, motas de maná y la chispa que arde en la mano. A la izquierda, el
## logo (`TitleLogo`) y el menú CONTINUAR / NUEVA PARTIDA / DEFENDER EL CASTILLO / OPCIONES /
## SALIR y los idiomas (`LanguagePicker`). Mientras se ve, el juego se carga en otro hilo
## (`SceneFlow.preload_game`). Opciones y colores son los del menú del juego (`GameMenu`,
## `OptionsMenu`).

const SKY: Texture2D = preload("res://title/title_sky.png")
const WORLD: Texture2D = preload("res://title/title_world.png")
const FRONT: Texture2D = preload("res://title/title_front.png")
const BUTTON: Texture2D = preload("res://title/title_button.png")
## Margen de las capas por lado: no pueden moverse más.
const PAD: float = 8.0
## Cuánto se mueve cada capa (px) con el ratón en un borde de la pantalla.
const SHIFT_SKY: float = 1.5
const SHIFT_WORLD: float = 3.0
const SHIFT_FRONT: float = 7.0
const MENU_AT := Vector2(28, 118)
const MENU_W: float = 176.0
const MENU_GAP: int = 3
## Caras del cristal donde brillan los destellos.
const CRYSTAL_GLINTS: Array[Rect2] = [
	Rect2(454, 66, 62, 150),
	Rect2(394, 140, 26, 50),
	Rect2(446, 178, 18, 50),
	Rect2(550, 160, 30, 40)
]
## La mano del aprendiz (en la capa de delante) y la zona donde titilan las estrellas.
const HAND := Vector2(449, 236)
const STARS := Rect2(4, 4, 630, 80)
const MOTES: int = 46
const C_FLAME := Color("#ff8a2a")
const C_FLAME_LIGHT := Color("#ffd257")

var _logo: TitleLogo
## Hacia dónde mira la ilustración (-1 a 1).
var _look := Vector2.ZERO
var _main_box: VBoxContainer
var _options_box: OptionsMenu
var _t: float = 0.0
var _leaving: bool = false
## Se pulsó JUGAR mientras aún se buscaban novedades.
var _play_after_check: bool = false
var _updater: Updater
var _version: Label
var _confirm_new: bool = false
## Se está mirando el menú del modo de defensa.
var _castle: bool = false
## Pulsó jugar a la defensa mientras se buscaban novedades (-1 = no; 1 = de cero).
var _castle_after_check: int = -1
var _motes: Array[Vector4] = []
var _glints: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# Modo demo (capturas, sólo debug): directo al juego, como antes de existir el título.
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--autoplay"):
		get_tree().change_scene_to_file.call_deferred(SceneFlow.GAME_SCENE)
		visible = false
		set_process(false)
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = GameMenu.make_theme()
	_rng.randomize()
	for i: int in MOTES:
		_motes.append(_new_mote(true))
	for i: int in 5:
		_glints.append(_new_glint())
	_logo = TitleLogo.new()
	_logo.name = "TitleLogo"
	add_child(_logo)
	_main_box = VBoxContainer.new()
	_main_box.name = "Menu"
	_main_box.position = MENU_AT
	_main_box.size = Vector2(MENU_W, 120)
	_main_box.theme = _menu_theme()
	_main_box.add_theme_constant_override(&"separation", MENU_GAP)
	add_child(_main_box)
	_options_box = OptionsMenu.new()
	_options_box.name = "Options"
	_options_box.position = Vector2(roundf((640.0 - OptionsMenu.W) * 0.5), 82)
	_options_box.visible = false
	add_child(_options_box)
	_options_box.back_requested.connect(_show_main)
	_options_box.locale_switched.connect(_relocalize)
	AudioDirector.stop_world()
	AudioDirector.play_theme(GameMenu.TITLE_MUSIC)
	_updater = Updater.new()
	add_child(_updater)
	_version = _label("")
	_version.add_theme_font_override(&"font", UiFonts.BOLD)
	_version.add_theme_font_size_override(&"font_size", UiFonts.SMALL)
	_version.position = Vector2(TitleLogo.TAG_AT.x, 338)
	UiFonts.outline(_version, GameMenu.C_BG)
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(_version)
	_updater.status_changed.connect(_show_version)
	_show_version()
	_rebuild()
	_start_loading()
	# --title-play (sólo debug): pulsa JUGAR solo a los 1,5 s (capturas de la pantalla de carga).
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--title-play"):
		get_tree().create_timer(1.5).timeout.connect(_play)


## Botones del título: placa con las esquinas cortadas (`title_button.png`, un estado bajo otro).
func _menu_theme() -> Theme:
	var t: Theme = GameMenu.make_theme()
	var states: Array[StringName] = [&"normal", &"hover", &"pressed"]
	for i: int in states.size():
		var box := StyleBoxTexture.new()
		box.texture = BUTTON
		box.region_rect = Rect2(0, i * 20, 28, 20)
		box.set_texture_margin_all(8)
		box.set_content_margin_all(4)
		if i == 1:
			t.set_stylebox(&"focus", &"Button", box)
		t.set_stylebox(states[i], &"Button", box)
	return t


## Con el título ya a la vista: busca novedades (`Updater`) y, si no hay, empieza a cargar el
## juego en otro hilo. Si se pulsa JUGAR antes de saberlo, se espera aquí (`_play`).
func _start_loading() -> void:
	await get_tree().process_frame
	Updates.confirm_boot()
	var news: Dictionary = await _updater.find()
	if not is_inside_tree():
		return
	if not news.is_empty() and await _install(news):
		return
	VoicePack.prepare(get_tree())
	if _play_after_check:
		SceneFlow.to_game(get_tree())
	elif _castle_after_check >= 0:
		SceneFlow.to_defense(get_tree(), _castle_after_check == 1)
	else:
		SceneFlow.preload_game()


## Baja las novedades con la pantalla de carga y reinicia. false: no se pudo, se sigue como estaba.
func _install(news: Dictionary) -> bool:
	_leaving = true
	var cover: LoadingCover = LoadingCover.open(get_tree(), true)
	cover.set_progress(0.02, "TRAYENDO LAS NOVEDADES")
	_updater.progressed.connect(cover.set_progress)
	if await _updater.install(news):
		Updates.restart()
		return true
	_updater.progressed.disconnect(cover.set_progress)
	if not _play_after_check and _castle_after_check < 0:
		cover.finish()
		_leaving = false
	return false


func _show_version() -> void:
	_version.text = _updater.describe()
	var urgent: bool = _updater.status == Updater.Status.REINSTALL
	_version.add_theme_color_override(
		&"font_color", GameMenu.C_GOLD_LIGHT if urgent else GameMenu.C_CYAN
	)


## Hay partida que continuar.
static func has_save() -> bool:
	var prog: Progression = GameState.progression
	return (
		prog.pylon_progress > 0
		or GameState.total_upgrade_levels() > 0
		or prog.essence < prog.total_essence
		or prog.game_complete
	)


func _rebuild() -> void:
	for c: Node in _main_box.get_children():
		_main_box.remove_child(c)
		c.queue_free()
	_logo.visible = true
	if Updates.just_updated and not _confirm_new:
		var news: Label = _label("¡EL VALLE TIENE NOVEDADES!")
		news.custom_minimum_size = Vector2(MENU_W, 20)
		_main_box.add_child(news)
	if _confirm_new:
		var q: Label = _label("¿EMPEZAR DE CERO?")
		q.custom_minimum_size = Vector2(MENU_W, 20)
		_main_box.add_child(q)
		_button("SÍ, BORRAR LA PARTIDA", _new_game)
		_button("NO, VOLVER", _cancel_new, true)
	elif _castle:
		_build_castle_menu()
	else:
		var save: bool = has_save()
		if save:
			_button("CONTINUAR", _play, true)
		_button("NUEVA PARTIDA", _ask_new_game, not save)
		_button("DEFENDER EL CASTILLO", _ask_castle)
		_button("OPCIONES", _show_options)
		_button("SALIR", get_tree().quit)
		var languages := LanguagePicker.new(MENU_W)
		_main_box.add_child(languages)
		languages.picked.connect(_pick_language)
	_focus_first.call_deferred()


## El otro modo de juego, con su partida aparte: seguir por la noche guardada o empezar de cero.
func _build_castle_menu() -> void:
	var title: Label = _label("DEFENDER EL CASTILLO")
	title.custom_minimum_size = Vector2(MENU_W, 20)
	_main_box.add_child(title)
	var day: int = DefenseSave.saved_day()
	if day > 0:
		_button(tr("CONTINUAR EL DÍA %d") % day, _defend.bind(false), true)
	_button("NUEVA DEFENSA", _defend.bind(true), day <= 0)
	_button("VOLVER", _leave_castle)


func _ask_castle() -> void:
	_castle = true
	_rebuild()


func _leave_castle() -> void:
	_castle = false
	_rebuild()


func _defend(fresh: bool) -> void:
	_leaving = true
	if _updater.status == Updater.Status.CHECKING:
		_castle_after_check = 1 if fresh else 0
		LoadingCover.open(get_tree(), true).set_progress(0.02, "BUSCANDO NOVEDADES")
	else:
		SceneFlow.to_defense(get_tree(), fresh)


func _focus_first() -> void:
	for c: Node in _main_box.get_children():
		if c is Button:
			(c as Button).grab_focus()
			return


func _button(text: String, action: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = tr(text)
	b.custom_minimum_size = Vector2(MENU_W, 20)
	b.focus_mode = Control.FOCUS_ALL
	if primary:
		b.add_theme_color_override(&"font_color", GameMenu.C_GOLD_LIGHT)
	b.pressed.connect(
		func() -> void:
			if _leaving:
				return
			AudioDirector.play_sfx(GameMenu.OK_SFX, -10.0)
			action.call()
	)
	# El ratón elige igual que el teclado: así sólo hay un botón encendido.
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void: AudioDirector.play_sfx(GameMenu.TICK_SFX, -12.0))
	_main_box.add_child(b)
	return b


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = tr(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override(&"font", UiFonts.TITLE)
	l.add_theme_font_size_override(&"font_size", UiFonts.HEAD)
	l.add_theme_color_override(&"font_color", GameMenu.C_GOLD_LIGHT)
	UiFonts.outline(l, GameMenu.C_BG)
	return l


func _play() -> void:
	_leaving = true
	if _updater.status == Updater.Status.CHECKING:
		_play_after_check = true
		LoadingCover.open(get_tree(), true).set_progress(0.02, "BUSCANDO NOVEDADES")
	else:
		SceneFlow.to_game(get_tree())


func _ask_new_game() -> void:
	if has_save():
		_confirm_new = true
		_rebuild()
	else:
		_new_game()


func _cancel_new() -> void:
	_confirm_new = false
	_rebuild()


func _new_game() -> void:
	GameState.legacy.close_run(GameState.progression, GameState.BALANCE)
	GameState.reset(true)
	SaveSystem.save_game()
	# El cristal excavado de la partida vieja ya no vale (lo protege la esencia, pero mejor no
	# dejarlo por ahí).
	if FileAccess.file_exists(CrystalPrebuild.STATE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CrystalPrebuild.STATE_PATH))
	_play()


func _show_options() -> void:
	_main_box.visible = false
	_logo.visible = false
	_options_box.visible = true
	_version.visible = false
	_options_box.focus_first()


func _show_main() -> void:
	Settings.save_settings()
	_options_box.visible = false
	_main_box.visible = true
	_version.visible = true
	_rebuild()


## (Con el juego a punto de entrar ya no se rehace el menú.)
func _pick_language() -> void:
	if not _leaving:
		_relocalize()


func _relocalize() -> void:
	_rebuild()
	_logo.relocalize()
	_show_version()
	Events.locale_changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel") or _leaving:
		return
	if _options_box.visible:
		AudioDirector.play_sfx(GameMenu.TICK_SFX, -10.0)
		_show_main()
		get_viewport().set_input_as_handled()
	elif _castle:
		_leave_castle()
		get_viewport().set_input_as_handled()
	elif _confirm_new:
		_cancel_new()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_t += delta
	# De -1 a 1 según el ratón; sin moverlo, un vaivén muy lento.
	var aim: Vector2 = get_local_mouse_position() / size * 2.0 - Vector2.ONE
	aim = aim.clampf(-1.0, 1.0) + Vector2(sin(_t * 0.21), cos(_t * 0.17)) * 0.14
	_look = _look.lerp(aim, 1.0 - exp(-delta * 3.0))
	for i: int in _motes.size():
		var m: Vector4 = _motes[i]
		m.y -= m.z * delta
		m.x += sin(_t * 0.7 + m.w * 6.0) * 4.0 * delta
		_motes[i] = m if m.y > 150.0 else _new_mote(false)
	for i: int in _glints.size():
		var g: Vector3 = _glints[i]
		g.z += delta * 1.6
		_glints[i] = g if g.z < 1.0 else _new_glint()
	queue_redraw()


## Mota de maná: x, y, velocidad, fase (y = 360 + algo al nacer, salvo al principio).
func _new_mote(anywhere: bool) -> Vector4:
	var y: float = _rng.randf_range(150.0, 360.0) if anywhere else _rng.randf_range(362.0, 380.0)
	return Vector4(_rng.randf_range(0.0, 640.0), y, _rng.randf_range(6.0, 16.0), _rng.randf())


## Destello sobre el cristal: x, y, edad (0..1; empieza escalonado).
func _new_glint() -> Vector3:
	var r: Rect2 = CRYSTAL_GLINTS[_rng.randi() % CRYSTAL_GLINTS.size()]
	return Vector3(
		_rng.randf_range(r.position.x, r.end.x),
		_rng.randf_range(r.position.y, r.end.y),
		-_rng.randf_range(0.0, 1.6)
	)


## Desplazamiento de una capa, a píxel entero y sin pasarse del margen.
func _shift(amount: float) -> Vector2:
	return (-_look * Vector2(amount, amount * 0.5)).clampf(-PAD, PAD).round()


func _draw() -> void:
	var margin := Vector2(PAD, PAD)
	var world: Vector2 = _shift(SHIFT_WORLD)
	var front: Vector2 = _shift(SHIFT_FRONT)
	draw_texture(SKY, _shift(SHIFT_SKY) - margin)
	_draw_stars()
	draw_texture(WORLD, world - margin)
	for g: Vector3 in _glints:
		if g.z >= 0.0:
			var k: float = sin(g.z * PI)
			_cross(Vector2(g.x, g.y) + world, roundi(k * 4.0), Color.WHITE, k)
	# Motas de maná que suben del valle, por detrás de la loma.
	for m: Vector4 in _motes:
		var a: float = clampf((360.0 - m.y) / 60.0, 0.0, 1.0) * clampf((m.y - 150.0) / 50.0, 0, 1)
		var col: Color = GameMenu.C_CYAN if m.w < 0.6 else GameMenu.C_PINK
		draw_rect(Rect2(roundf(m.x), roundf(m.y), 1, 1), Color(col, 0.85 * a))
	draw_texture(FRONT, front - margin)
	_draw_flame(HAND + front)
	# Velo a la izquierda y abajo para que el menú y las frases se lean.
	for x: int in range(0, 260, 4):
		draw_rect(Rect2(x, 0, 4, 360), Color(GameMenu.C_BG, 0.5 * pow(1.0 - x / 260.0, 1.2)))
	for y: int in range(300, 360, 2):
		draw_rect(Rect2(0, y, 640, 2), Color(GameMenu.C_BG, 0.6 * pow((y - 300) / 60.0, 1.2)))
	if _options_box.visible:
		var box: Vector2 = _options_box.position - Vector2(12, 10)
		var tall: float = _options_box.get_combined_minimum_size().y + 20
		GameMenu.draw_panel(self, Rect2(box, Vector2(_options_box.size.x + 24, tall)))
	else:
		_draw_marker()


## Estrellas que titilan sobre las pintadas (sitios fijos).
func _draw_stars() -> void:
	for i: int in 16:
		var at := Vector2(fmod(i * 137.5, STARS.size.x), fmod(i * 61.8, STARS.size.y))
		var k: float = sin(_t * (0.8 + i % 5 * 0.23) + i * 1.9)
		if k > 0.2:
			_cross(STARS.position + at, 0 if k < 0.8 else 1, GameMenu.C_TEXT, k * 0.8)


## Cruz de luz de radio `r`, a píxel entero.
func _cross(at: Vector2, r: int, col: Color, alpha: float) -> void:
	var c: Vector2 = at.round()
	draw_rect(Rect2(c.x - r, c.y, r * 2 + 1, 1), Color(col, alpha))
	draw_rect(Rect2(c.x, c.y - r, 1, r * 2 + 1), Color(col, alpha))


## La chispita del aprendiz: resplandor, estrella de cuatro puntas que late y brasas que suben.
func _draw_flame(at: Vector2) -> void:
	var beat: int = int(_t * 10.0)
	var r: int = 5 + beat % 2 + int(beat * 0.37) % 2
	for glow: int in [15, 11, 7]:
		_disc(at, glow, Color(C_FLAME, 0.14))
	for k: int in range(-r, r + 1):
		var half: int = floori((r - absi(k)) * 0.5)
		draw_rect(Rect2(at.x - half, at.y + k, half * 2 + 1, 1), C_FLAME)
	_cross(at, r + 1, C_FLAME_LIGHT, 1.0)
	draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), Color.WHITE)
	for k: int in 4:
		var age: float = fmod(_t * 0.7 + k * 0.27, 1.0)
		var ember := Vector2(roundf(sin(age * 7.0 + k * 2.0) * 5.0), roundf(-6.0 - age * 22.0))
		draw_rect(Rect2(at + ember, Vector2.ONE), Color(C_FLAME_LIGHT, 1.0 - age))


## Disco de píxeles de radio `r`.
func _disc(at: Vector2, r: int, col: Color) -> void:
	for k: int in range(-r, r + 1):
		var half: int = roundi(sqrt(float(r * r - k * k)))
		draw_rect(Rect2(at.x - half, at.y + k, half * 2 + 1, 1), col)


## Rombo de cristal que señala el botón elegido.
func _draw_marker() -> void:
	var on: Control = get_viewport().gui_get_focus_owner()
	if on == null or on.get_parent() != _main_box:
		return
	var at: Vector2 = on.global_position - global_position + Vector2(-9, roundf(on.size.y * 0.5))
	at.x += roundf(sin(floorf(_t * 8.0) * 0.6))
	for k: int in range(-5, 6):
		var half: int = floori((5 - absi(k)) * 0.5)
		draw_rect(Rect2(at.x - half - 1, at.y + k, half * 2 + 3, 1), GameMenu.C_BG)
	for k: int in range(-4, 5):
		var half: int = floori((5 - absi(k)) * 0.5)
		draw_rect(Rect2(at.x - half, at.y + k, half * 2 + 1, 1), GameMenu.C_CYAN)
		draw_rect(Rect2(at.x - half, at.y + k, half, 1), GameMenu.C_TEXT)
