extends Node
## Opciones del jugador (vídeo, audio, controles, accesibilidad). Se guardan en
## user://settings.cfg. Quien cambie una opción llama a `apply_all()` (o a la de su grupo) y
## `changed` avisa a lo que la lee de forma diferida (resplandor de la magia, FPS del HUD...).

signal changed

const PATH: String = "user://settings.cfg"
## Carpeta con los idiomas: `strings.csv` (una columna por idioma) que Godot importa como
## `strings.<código>.translation`. Se cargan todos los que haya: añadir un idioma es sólo añadir
## una columna al CSV (ver localization/README.md).
const LOCALIZATION_DIR: String = "res://localization"
const DEFAULT_LOCALE: String = "en"
## Campo de visión vertical de la cámara (grados) y sus límites en Opciones.
const DEFAULT_FOV: float = 70.0
const FOV_MIN: float = 60.0
const FOV_MAX: float = 110.0
## Límites de FPS que ofrece Opciones (0 = sin límite).
const FPS_LIMITS: PackedInt32Array = [30, 60, 120, 144, 0]
## Con "reducir destellos", cuánto queda de cada destello (luz de impacto, cristal, resplandor).
const REDUCED_FLASH: float = 0.35
## Estilos gráficos (ver `art_style`).
const ART_PIXEL: int = 0
const ART_PAINTED: int = 1
## Manos del mago (ver `hand_style`).
const HANDS_CLASSIC: int = 0
const HANDS_BLENDER: int = 1
## Versión de los volúmenes de serie, guardada en las opciones (sin ella, es la 1).
const AUDIO_DEFAULTS_VERSION: int = 2
## Volúmenes de serie de la versión 1 que cambiaron en la 2.
const VOLUMES_V1: Dictionary[String, float] = {"Music": 0.8, "SFX": 1.0, "UI": 1.0, "Ambience": 0.8}

## Archivo de opciones (los tests lo cambian para no tocar el del jugador).
var path: String = PATH
var screen_shake: float = 1.0
## Los efectos leen la escala de destellos de `HdFx.flash_scale` (no pueden nombrar el autoload).
var reduce_flashes: bool = false:
	set(value):
		reduce_flashes = value
		HdFx.flash_scale = REDUCED_FLASH if value else 1.0
## Números de daño que saltan del cristal.
var damage_numbers: bool = true
## Los bichos revientan en baba, ojos y huesitos (gore de dibujos); si no, en confeti y estrellas.
var cartoon_gore: bool = true
## true: se mantiene el clic para cargar el combinado y sale al soltar; false: un clic lo
## empieza a cargar y el siguiente lo lanza.
var hold_to_charge: bool = true
## Multiplicador de la sensibilidad del ratón (1 = la de serie).
var mouse_sensitivity: float = 1.0
var invert_y: bool = false
## Hechizos por voz (VoiceSpells). Sólo cuenta, y sólo sale en Opciones, si está la carpeta de voz.
var voice_cast: bool = false
var fullscreen: bool = false
var vsync: bool = true
## FPS máximos (0 = sin límite).
var fps_limit: int = 0
var show_fps: bool = false
var fov: float = DEFAULT_FOV
## Niebla volumétrica y rayos de sol (VolumetricHaze): 0 no, 1 baja, 2 alta. En la Steam Deck
## empieza en baja.
var fog_quality: int = default_fog_quality()
## Detalle del valle: resolución a la que se dibuja el mundo 3D (`WORLD_RES`). 0 pixel
## (640x360, el pixel art grueso de antes), 1 nítido (1280x720), 2 ultra (1920x1080). Siempre
## múltiplos enteros de 640x360 para que las manos (2D, dentro del valle) sigan a píxel entero.
## De lejos, a 640x360 un árbol o una arista eran 2-3 píxeles que saltaban al moverse y mareaban.
var world_detail: int = default_world_detail()
## Estilo gráfico del mundo 3D: ART_PIXEL (bandas, trama y contorno oscuro, el de siempre) o
## ART_PAINTED (3D pintado: luz suave, manchas y suciedad, aristas gastadas y calima). Llega a
## los shaders por el parámetro global `art_style` (fx/art_style/art_style.gdshaderinc).
var art_style: int = ART_PAINTED
## Manos del mago: HANDS_BLENDER (en 3D, hechas en Blender, de serie) o HANDS_CLASSIC
## (7 poses de Sprite AI). Las aplica `WizardHands`.
var hand_style: int = HANDS_BLENDER
## Truco del menú de depuración: el cristal se regenera solo (CrystalRegrowth). Se guarda: una vez
## activado, sigue así hasta que se apague.
var crystal_regrow: bool = false
## Ya se abrió alguna vez el menú con Esc (deja de enseñarse la ayuda "ESC: MENÚ").
var menu_hint_seen: bool = false
## Código del idioma elegido ("" = el del sistema si lo tenemos, si no inglés).
var locale: String = ""
var bus_volumes: Dictionary[String, float] = default_bus_volumes()


func _ready() -> void:
	load_translations()
	load_settings()
	apply_locale()
	apply_audio()
	apply_video()
	apply_art_style()
	changed.connect(apply_art_style)
	GameCursor.install(get_tree())


## Pasa el estilo gráfico a los shaders.
func apply_art_style() -> void:
	RenderingServer.global_shader_parameter_set(
		&"art_style", 1.0 if art_style == ART_PAINTED else 0.0
	)


## Registra todos los `.translation` de la carpeta de idiomas.
func load_translations() -> void:
	var dir := DirAccess.open(LOCALIZATION_DIR)
	if dir == null:
		return
	for file: String in dir.get_files():
		var file_path: String = LOCALIZATION_DIR.path_join(file.trim_suffix(".remap"))
		if not file_path.ends_with(".translation"):
			continue
		var t := load(file_path) as Translation
		if t and not TranslationServer.get_loaded_locales().has(t.locale):
			TranslationServer.add_translation(t)


## Idiomas disponibles, en el orden del CSV no garantizado: ordenados por código.
func locales() -> PackedStringArray:
	var out := PackedStringArray(TranslationServer.get_loaded_locales())
	out.sort()
	return out


## Nombre de un idioma tal como se muestra en Opciones (la fila LANGUAGE_NAME del CSV).
func language_name(code: String) -> String:
	for t: Translation in _translations():
		if t.locale == code:
			return String(t.get_message(&"LANGUAGE_NAME"))
	return code.to_upper()


func apply_locale() -> void:
	var available: PackedStringArray = locales()
	if available.is_empty():
		return
	var code: String = locale
	# `-- --lang en` fuerza un idioma sin tocar las opciones guardadas (capturas, pruebas).
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = args.find("--lang")
	if i >= 0 and i + 1 < args.size():
		code = args[i + 1]
	if not available.has(code):
		code = _best_match(OS.get_locale(), available)
	TranslationServer.set_locale(code)


func set_locale(code: String) -> void:
	locale = code
	apply_locale()
	save_settings()


func current_locale() -> String:
	return TranslationServer.get_locale()


## El idioma del sistema si lo tenemos (es_AR -> es), si no inglés, si no el primero.
func _best_match(os_locale: String, available: PackedStringArray) -> String:
	if available.has(os_locale):
		return os_locale
	var lang: String = os_locale.get_slice("_", 0)
	if available.has(lang):
		return lang
	for code: String in available:
		if code.get_slice("_", 0) == lang:
			return code
	return DEFAULT_LOCALE if available.has(DEFAULT_LOCALE) else available[0]


func _translations() -> Array[Translation]:
	var out: Array[Translation] = []
	for code: String in TranslationServer.get_loaded_locales():
		var t: Translation = TranslationServer.get_translation_object(code)
		if t:
			out.append(t)
	return out


## Vuelve a los valores de serie (menos el idioma) y los aplica.
func restore_defaults() -> void:
	screen_shake = 1.0
	reduce_flashes = false
	damage_numbers = true
	cartoon_gore = true
	hold_to_charge = true
	mouse_sensitivity = 1.0
	invert_y = false
	voice_cast = false
	fullscreen = false
	vsync = true
	fps_limit = 0
	show_fps = false
	fov = DEFAULT_FOV
	fog_quality = default_fog_quality()
	world_detail = default_world_detail()
	art_style = ART_PAINTED
	hand_style = HANDS_BLENDER
	crystal_regrow = false
	bus_volumes = default_bus_volumes()
	apply_all()


func apply_all() -> void:
	apply_audio()
	apply_video()
	changed.emit()


## Volúmenes de serie: efectos e interfaz, a la mitad que al principio (-6 dB).
static func default_bus_volumes() -> Dictionary[String, float]:
	return {"Master": 1.0, "Music": 0.7, "SFX": 0.5, "UI": 0.5, "Ambience": 0.6}


## Calidad de la niebla de serie: baja en la Steam Deck (Steam pone `SteamDeck=1`), alta en PC.
static func default_fog_quality() -> int:
	return 1 if OS.get_environment("SteamDeck") == "1" else 2


## Resoluciones del valle por `world_detail` (todas 16:9; la interfaz sigue a 640x360).
const WORLD_RES: Array[Vector2i] = [Vector2i(640, 360), Vector2i(1280, 720), Vector2i(1920, 1080)]


## Detalle del valle de serie: nítido (1280x720, la pantalla de la Steam Deck).
static func default_world_detail() -> int:
	return 1


## Resolución a la que se dibuja el valle ahora.
func world_resolution() -> Vector2i:
	return WORLD_RES[clampi(world_detail, 0, WORLD_RES.size() - 1)]


## Cuánto queda de un destello con la opción de accesibilidad (1 = entero).
func flash_scale() -> float:
	return REDUCED_FLASH if reduce_flashes else 1.0


func apply_video() -> void:
	Engine.max_fps = maxi(fps_limit, 0)
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	var mode: DisplayServer.WindowMode = (
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func apply_audio() -> void:
	for bus_name: String in bus_volumes:
		var idx: int = AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, linear_to_db(bus_volumes[bus_name]))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("accessibility", "screen_shake", screen_shake)
	cfg.set_value("accessibility", "reduce_flashes", reduce_flashes)
	cfg.set_value("accessibility", "damage_numbers", damage_numbers)
	cfg.set_value("accessibility", "cartoon_gore", cartoon_gore)
	cfg.set_value("controls", "hold_to_charge", hold_to_charge)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "voice_cast", voice_cast)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "fps_limit", fps_limit)
	cfg.set_value("video", "show_fps", show_fps)
	cfg.set_value("video", "fov", fov)
	cfg.set_value("video", "fog_quality", fog_quality)
	cfg.set_value("video", "world_detail", world_detail)
	cfg.set_value("video", "art_style", art_style)
	cfg.set_value("video", "hand_style", hand_style)
	cfg.set_value("debug", "crystal_regrow", crystal_regrow)
	cfg.set_value("general", "locale", locale)
	cfg.set_value("general", "menu_hint_seen", menu_hint_seen)
	cfg.set_value("audio", "defaults_version", AUDIO_DEFAULTS_VERSION)
	for bus_name: String in bus_volumes:
		cfg.set_value("audio", bus_name, bus_volumes[bus_name])
	cfg.save(path)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	screen_shake = VariantCast.to_float(
		cfg.get_value("accessibility", "screen_shake", screen_shake)
	)
	reduce_flashes = VariantCast.to_bool(
		cfg.get_value("accessibility", "reduce_flashes", reduce_flashes)
	)
	damage_numbers = VariantCast.to_bool(
		cfg.get_value("accessibility", "damage_numbers", damage_numbers)
	)
	cartoon_gore = VariantCast.to_bool(cfg.get_value("accessibility", "cartoon_gore", cartoon_gore))
	hold_to_charge = VariantCast.to_bool(
		cfg.get_value("controls", "hold_to_charge", hold_to_charge)
	)
	mouse_sensitivity = VariantCast.to_float(
		cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)
	)
	invert_y = VariantCast.to_bool(cfg.get_value("controls", "invert_y", invert_y))
	voice_cast = VariantCast.to_bool(cfg.get_value("controls", "voice_cast", voice_cast))
	fullscreen = VariantCast.to_bool(cfg.get_value("video", "fullscreen", fullscreen))
	vsync = VariantCast.to_bool(cfg.get_value("video", "vsync", vsync))
	fps_limit = maxi(VariantCast.to_int(cfg.get_value("video", "fps_limit", fps_limit)), 0)
	show_fps = VariantCast.to_bool(cfg.get_value("video", "show_fps", show_fps))
	fov = clampf(VariantCast.to_float(cfg.get_value("video", "fov", fov)), FOV_MIN, FOV_MAX)
	fog_quality = clampi(
		VariantCast.to_int(cfg.get_value("video", "fog_quality", fog_quality)), 0, 2
	)
	world_detail = clampi(
		VariantCast.to_int(cfg.get_value("video", "world_detail", world_detail)), 0, 2
	)
	art_style = clampi(
		VariantCast.to_int(cfg.get_value("video", "art_style", art_style)), ART_PIXEL, ART_PAINTED
	)
	hand_style = clampi(
		VariantCast.to_int(cfg.get_value("video", "hand_style", hand_style)),
		HANDS_CLASSIC,
		HANDS_BLENDER
	)
	crystal_regrow = VariantCast.to_bool(cfg.get_value("debug", "crystal_regrow", crystal_regrow))
	locale = str(cfg.get_value("general", "locale", locale))
	menu_hint_seen = VariantCast.to_bool(cfg.get_value("general", "menu_hint_seen", menu_hint_seen))
	var audio_version: int = VariantCast.to_int(cfg.get_value("audio", "defaults_version", 1))
	for bus_name: String in bus_volumes:
		var saved: float = VariantCast.to_float(
			cfg.get_value("audio", bus_name, bus_volumes[bus_name])
		)
		# El archivo guarda todos los volúmenes, también los que nadie tocó: uno que siga en el
		# valor de serie antiguo pasa al nuevo; los elegidos por el jugador se respetan.
		if audio_version < 2 and VOLUMES_V1.has(bus_name):
			if is_equal_approx(saved, VOLUMES_V1[bus_name]):
				continue
		bus_volumes[bus_name] = saved
