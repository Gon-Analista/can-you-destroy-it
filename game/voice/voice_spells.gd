class_name VoiceSpells
extends Node
## Hechizos por voz: se mantiene `ACTION`, se dice el nombre de un Arte y sale. Sólo existe si está
## la carpeta de voz (`pack_dir`) y la opción encendida; las teclas de siempre siguen valiendo. Hijo
## de `SpellCaster`. El sonido no sale del ordenador ni se guarda.

## Cambia lo que se enseña en `VoiceBadge`.
signal changed

enum State { OFF, LOADING, READY, LISTENING, THINKING, NO_MIC }

const ACTION: StringName = &"voice_cast"
const PACK_NAME: String = "voz"
const DENY_SFX: AudioStream = preload("res://audio/sfx/sfx_spark_fizzle_01.ogg")
const LISTEN_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
## Sonido de antes de pulsar que también se oye: se suele empezar a hablar a la vez que se pulsa.
const PRE_ROLL_SEC: float = 0.35
## Y de después de soltar: el final de la última palabra.
const TAIL_SEC: float = 0.2
## Por debajo, no se fía de lo que ha entendido.
const MIN_CONFIDENCE: float = 0.4
## El juego baja mientras se habla, para que no se cuele por los altavoces.
const DUCK_DB: float = -14.0

var arts: SpellArts
var state: State = State.OFF
## Lo último entendido y si valió, para enseñarlo.
var heard: String = ""
var matched: bool = false
## Volumen del micrófono (0..1).
var level: float = 0.0
## Segundos desde que se calla (o se suelta) hasta que sale el hechizo, para medir.
var last_delay: float = -1.0

var _worker: VoiceEarWorker
## Frase -> índice en `SpellArts.DEFS`.
var _phrases: Dictionary[String, int] = {}
var _recent: Array[PackedVector2Array] = []
var _recent_frames: int = 0
var _tail: float = -1.0
var _cast_done: bool = false
var _quiet_at: int = 0


func setup(p_arts: SpellArts) -> void:
	arts = p_arts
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


## Nombre de un Arte tal como se dice: en minúsculas y sin signos.
static func spoken(text: String) -> String:
	return " ".join(text.to_lower().replace("-", " ").split(" ", false))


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
	for i: int in SpellArts.DEFS.size():
		var said: String = SpellArts.DEFS[i].display_name
		_phrases[spoken(tr(said) if translated else said)] = i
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
	_recent.clear()
	_recent_frames = 0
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
	_tail = -1.0
	_quiet_at = Time.get_ticks_usec()
	AudioDirector.play_sfx(LISTEN_SFX, -12.0, 1.5)
	_duck(true)
	for frames: PackedVector2Array in _recent:
		_worker.feed(frames)
	_set_state(State.LISTENING)


## Se suelta la tecla: un momento más de sonido y se decide.
func release() -> void:
	if state == State.LISTENING and _tail < 0.0:
		_tail = TAIL_SEC


func _process(delta: float) -> void:
	if state == State.OFF or state == State.NO_MIC:
		return
	var count: int = AudioServer.get_input_frames_available()
	if count > 0:
		take(AudioServer.get_input_frames(count))
	if state == State.LISTENING and _tail >= 0.0:
		_tail -= HitStop.real(delta)
		if _tail < 0.0:
			_duck(false)
			_worker.end_phrase()
			_set_state(State.THINKING)


## Un trozo de sonido del micrófono (o de una prueba).
func take(frames: PackedVector2Array) -> void:
	var peak: float = 0.0
	for i: int in range(0, frames.size(), 8):
		peak = maxf(peak, absf(frames[i].x))
	level = maxf(peak, level * 0.85)
	if state == State.LISTENING:
		if peak > 0.04:
			_quiet_at = Time.get_ticks_usec()
		_worker.feed(frames)
	_recent.append(frames)
	_recent_frames += frames.size()
	var keep: int = int(PRE_ROLL_SEC * AudioServer.get_input_mix_rate())
	while _recent.size() > 1 and _recent_frames - _recent[0].size() >= keep:
		_recent_frames -= _recent.pop_front().size()


## Arte que nombra `text` (-1: ninguna).
func find(text: String) -> int:
	for phrase: String in _phrases:
		if text == phrase or text.ends_with(" " + phrase):
			return _phrases[phrase]
	return -1


func _on_partial(text: String) -> void:
	if state != State.LISTENING:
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
	var i: int = find(text)
	if i < 0 or _cast_done:
		return false
	_cast_done = true
	matched = true
	last_delay = float(Time.get_ticks_usec() - _quiet_at) / 1e6
	if not arts.is_known(SpellArts.DEFS[i]):
		Events.hint.emit(tr("ESA AÚN NO LA HAS APRENDIDO"), SpellArts.DEFS[i].color)
	else:
		arts.try_begin(i, true)
	changed.emit()
	return true


func _duck(on: bool) -> void:
	var bus: int = AudioServer.get_bus_index(&"Master")
	var volume: float = linear_to_db(Settings.bus_volumes["Master"])
	AudioServer.set_bus_volume_db(bus, volume + (DUCK_DB if on else 0.0))
