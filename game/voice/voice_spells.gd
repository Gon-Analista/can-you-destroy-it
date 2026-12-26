class_name VoiceSpells
extends Node
## Hechizos por voz: se mantiene `ACTION`, se dice el nombre de un hechizo y sale: un Arte, una
## combinación (Bola de Fuego) o un elemento (Rayo). Sólo existe si está la carpeta de voz
## (`pack_dir`) y la opción encendida; las teclas de siempre siguen valiendo. Hijo de
## `SpellCaster`. El sonido no sale del ordenador ni se guarda.

## Cambia lo que se enseña en `VoiceBadge`.
signal changed

enum State { OFF, LOADING, READY, LISTENING, THINKING, NO_MIC }

const ACTION: StringName = &"voice_cast"
const PACK_NAME: String = "voz"
const DENY_SFX: AudioStream = preload("res://audio/sfx/sfx_spark_fizzle_01.ogg")
const LISTEN_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
## Por debajo, no se fía de lo que ha entendido.
const MIN_CONFIDENCE: float = 0.4
## El juego baja mientras se habla, para que no se cuele por los altavoces.
const DUCK_DB: float = -14.0

var caster: SpellCaster
var state: State = State.OFF
## Lo último entendido y si valió, para enseñarlo.
var heard: String = ""
var matched: bool = false
## Volumen del micrófono (0..1).
var level: float:
	get:
		return _worker.level if _worker else 0.0

var _worker: VoiceEarWorker
## Frase -> lo que lanza: ArtDef, SpellRecipe o ElementDef.
var _phrases: Dictionary[String, Resource] = {}
var _cast_done: bool = false


func setup(p_caster: SpellCaster) -> void:
	caster = p_caster
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.changed.connect(_apply_option)
	Events.locale_changed.connect(_reload)
	_apply_option()


func _exit_tree() -> void:
	_close()


## Carpeta con el reconocedor y los modelos: junto al ejecutable, o la bajada ("" = no hay).
static func pack_dir() -> String:
	for dir: String in [OS.get_executable_path().get_base_dir(), OS.get_user_data_dir()]:
		var path: String = dir.path_join(PACK_NAME)
		if FileAccess.file_exists(path.path_join(VoiceEarWorker.EXTENSION_FILE)):
			return path
	return ""


## Nombre de un hechizo tal como se dice: en minúsculas y sin signos.
static func spoken(text: String) -> String:
	return " ".join(text.to_lower().replace("-", " ").split(" ", false))


## Todo lo que se puede decir (las reacciones no se lanzan).
static func spells() -> Array[Resource]:
	var out: Array[Resource] = []
	out.append_array(SpellArts.DEFS)
	out.append_array(SpellCaster.ELEMENTS)
	for r: SpellRecipe in SpellCaster.RECIPES:
		if not r.is_reaction:
			out.append(r)
	return out


func _apply_option() -> void:
	if Settings.voice_cast and state == State.OFF:
		_open()
	elif not Settings.voice_cast and state != State.OFF:
		_close()


func _reload() -> void:
	if state != State.OFF:
		_close()
		_apply_option()


func _open() -> void:
	var dir: String = pack_dir()
	if dir == "":
		return
	# Sin modelo del idioma del juego, los nombres se dicen en español.
	var locale: String = TranslationServer.get_locale().get_slice("_", 0)
	var model: String = dir.path_join("modelo-" + locale)
	var translated: bool = DirAccess.dir_exists_absolute(model)
	if not translated:
		model = dir.path_join("modelo-es")
	_phrases.clear()
	for spell: Resource in spells():
		var said: String = str(spell.get(&"display_name"))
		_phrases[spoken(tr(said) if translated else said)] = spell
	# El ajuste se mira al abrir el micrófono; así no hace falta para quien no usa la voz.
	ProjectSettings.set_setting("audio/driver/enable_input", true)
	var mic: Error = AudioServer.set_input_device_active(true)
	_worker = VoiceEarWorker.new()
	_worker.opened.connect(_on_opened.bind(mic == OK))
	_worker.partial.connect(_on_partial)
	_worker.settled.connect(_on_settled)
	_worker.finished.connect(_on_finished)
	var words := PackedStringArray(_phrases.keys())
	if _worker.start(dir, model, words, AudioServer.get_input_mix_rate()):
		_set_state(State.LOADING)
	else:
		_close()


func _close() -> void:
	if state == State.LISTENING:
		_duck(false)
	if _worker:
		_worker.stop()
		_worker = null
		AudioServer.set_input_device_active(false)
	_set_state(State.OFF)


func _on_opened(ok: bool, mic: bool) -> void:
	if not ok:
		_close()
	elif state == State.LOADING:
		_set_state(State.READY if mic else State.NO_MIC)


func _set_state(value: State) -> void:
	state = value
	changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if state == State.NO_MIC:
			Events.hint.emit(tr("NO HAY MICRÓFONO"), Color("#ff5a4a"))
		listen()
	elif event.is_action_released(ACTION):
		release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release()


## Empieza a escuchar.
func listen() -> void:
	if state != State.READY:
		return
	heard = ""
	matched = false
	_cast_done = false
	AudioDirector.play_sfx(LISTEN_SFX, -12.0, 1.5)
	_duck(true)
	_worker.begin_phrase()
	_set_state(State.LISTENING)


## Se suelta la tecla: un momento más de sonido y se decide.
func release() -> void:
	if state == State.LISTENING:
		_duck(false)
		_worker.end_phrase()
		_set_state(State.THINKING)


## Sonido que no viene del micrófono (pruebas).
func hear(frames: PackedVector2Array) -> void:
	_worker.feed(frames)


## Hechizo que nombra `text`, o null. Puede haber algo antes ("eh, bola de fuego"), menos con los
## de una palabra: "hace mucho viento" no es un hechizo.
func find(text: String) -> Resource:
	if _phrases.has(text):
		return _phrases[text]
	for phrase: String in _phrases:
		if phrase.contains(" ") and text.ends_with(" " + phrase):
			return _phrases[phrase]
	return null


func _on_partial(text: String) -> void:
	if state != State.LISTENING and state != State.THINKING:
		return
	heard = text.replace("[unk]", "").strip_edges()
	changed.emit()


## Con el nombre entero no se espera a que suelte la tecla.
func _on_settled(text: String) -> void:
	if state == State.LISTENING:
		_try_cast(text)


func _on_finished(text: String, confidence: float) -> void:
	if state != State.THINKING:
		return
	if not _cast_done:
		heard = text.replace("[unk]", "").strip_edges()
		if confidence < MIN_CONFIDENCE or not _try_cast(text):
			AudioDirector.play_sfx(DENY_SFX, -10.0, 0.9)
	_set_state(State.READY)


func _try_cast(text: String) -> bool:
	var spell: Resource = find(text)
	if spell == null or _cast_done:
		return false
	_cast_done = true
	matched = true
	# El hechizo suena entero aunque se siga apretando la tecla.
	_duck(false)
	var known: bool = true
	if spell is ArtDef:
		known = caster.arts.is_known(spell as ArtDef)
		caster.arts.try_begin(SpellArts.DEFS.find(spell), true)
	else:
		known = caster.speak(spell)
	if not known:
		Events.hint.emit(tr("ESE HECHIZO AÚN NO LO CONOCES"), Color("#a5dae5"))
	changed.emit()
	return true


func _duck(on: bool) -> void:
	var bus: int = AudioServer.get_bus_index(&"Master")
	var volume: float = linear_to_db(Settings.bus_volumes["Master"])
	AudioServer.set_bus_volume_db(bus, volume + (DUCK_DB if on else 0.0))
