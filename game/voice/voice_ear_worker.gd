class_name VoiceEarWorker
extends RefCounted
## Escucha sin parar en su propio hilo: carga el modelo, lee el micrófono y avisa cuando se dice una
## de las frases. El reconocedor es `VoiceEar`, una GDExtension que no viene con el juego: se carga
## de la carpeta de voz si está (ver docs/voz.md), así quien no la tenga juega igual.
##
## El micrófono se lee aquí y no en `_process` porque Godot sólo guarda una décima de segundo: con
## un tirón de imagen se perdían trozos de palabra.

signal opened(ok: bool)
## Se ha dicho una frase de la lista.
signal said(phrase: String)
## Lo que se va entendiendo, sea o no de la lista.
signal understood(text: String)

const EXTENSION_FILE: String = "voice_ear.gdextension"
## Una frase de varias palabras vale en cuanto pasa este tiempo sin que cambie lo entendido. Con
## menos, a media palabra salía otra (docs/voz.md).
const SETTLE_SEC: float = 0.3
## Palabras que puede haber antes ("dale, bola de fuego"). Con más, es una charla.
const MAX_WORDS_BEFORE: int = 2
## Las de una sola palabra salen en cualquier charla: se espera al silencio y a estar seguro.
const MIN_CONFIDENCE: float = 0.8
## Las que suenan a otra casi igual reparten la confianza, aunque las dos valgan.
const CAREFUL_CONFIDENCE: float = 0.3
const POLL_MSEC: int = 8

## Volumen del micrófono (0..1).
var level: float = 0.0
## Palabras sueltas que valen sin estar seguro.
var loose: PackedStringArray = []
## Frases que se confunden con la charla: se tratan como las de una palabra (`_alone`).
var careful: PackedStringArray = []
## Apagado (menús, otra ventana), lo que se oye se tira.
var active: bool = false

var _thread := Thread.new()
var _mutex := Mutex.new()
var _quit: bool = false
## Sonido puesto por una prueba, en orden.
var _queue: Array[PackedVector2Array] = []

# Lo de aquí abajo sólo lo toca el hilo.
var _ear: Object
var _rate: float = 48000.0
var _phrases: PackedStringArray = []
var _hearing: bool = false
var _last: String = ""
## Frames que lleva lo entendido sin cambiar.
var _settled: int = 0


## Empieza a cargar. `dir`: carpeta de voz; `model`: la del idioma; `phrases`: lo que se busca;
## `fillers`: palabras corrientes, para que una charla no se entienda como la frase más parecida.
func start(
	dir: String, model: String, phrases: PackedStringArray, fillers: PackedStringArray, rate: float
) -> bool:
	if not ClassDB.class_exists(&"VoiceEar"):
		var status: GDExtensionManager.LoadStatus = GDExtensionManager.load_extension(
			dir.path_join(EXTENSION_FILE)
		)
		if status != GDExtensionManager.LOAD_STATUS_OK:
			return false
	_phrases = phrases
	_rate = rate
	return _thread.start(_run.bind(model, Array(phrases + fillers) + ["[unk]"])) == OK


## Sonido que no viene del micrófono (pruebas).
func feed(frames: PackedVector2Array) -> void:
	_mutex.lock()
	_queue.append(frames)
	_mutex.unlock()


func stop() -> void:
	_quit = true
	if _thread.is_started():
		_thread.wait_to_finish()


func _run(model: String, words: Array) -> void:
	_ear = ClassDB.instantiate(&"VoiceEar")
	var ok: bool = (
		_ear.call(&"open", model) and _ear.call(&"set_phrases", JSON.stringify(words), _rate)
	)
	opened.emit.call_deferred(ok)
	while ok and not _quit:
		_mutex.lock()
		var fed: Array[PackedVector2Array] = _queue
		_queue = []
		_mutex.unlock()
		for frames: PackedVector2Array in fed:
			_hear(frames)
		var count: int = AudioServer.get_input_frames_available()
		if count > 0:
			_hear(AudioServer.get_input_frames(count))
		OS.delay_msec(POLL_MSEC)


func _hear(frames: PackedVector2Array) -> void:
	var peak: float = 0.0
	for i: int in range(0, frames.size(), 8):
		peak = maxf(peak, absf(frames[i].x))
	level = maxf(peak, level * 0.9)
	if not active:
		if _hearing:
			_forget()
		_hearing = false
		return
	_hearing = true
	var heard: Dictionary = _parse(_ear.call(&"feed", frames))
	if heard.has("text"):
		# Un silencio cierra lo dicho.
		var phrase: String = _match(str(heard["text"]))
		_last = ""
		_settled = 0
		var need: float = CAREFUL_CONFIDENCE if careful.has(phrase) else MIN_CONFIDENCE
		if phrase != "" and (loose.has(phrase) or _confidence(heard) >= need):
			said.emit.call_deferred(phrase)
		return
	var now: String = str(heard.get("partial", ""))
	if now != _last:
		if now != "":
			understood.emit.call_deferred(now)
		_last = now
		_settled = 0
		return
	_settled += frames.size()
	if _settled < int(SETTLE_SEC * _rate):
		return
	var phrase: String = _match(now)
	if phrase != "" and not _alone(phrase):
		_forget()
		said.emit.call_deferred(phrase)


func _forget() -> void:
	_ear.call(&"reset")
	_last = ""
	_settled = 0


## Se dice sola, entre silencios y con seguridad.
func _alone(phrase: String) -> bool:
	return not phrase.contains(" ") or careful.has(phrase)


## Frase de la lista con la que acaba `text` ("" = ninguna).
func _match(text: String) -> String:
	if _phrases.has(text):
		return text
	var words: int = text.get_slice_count(" ")
	for phrase: String in _phrases:
		if not _alone(phrase) and text.ends_with(" " + phrase):
			if words - phrase.get_slice_count(" ") <= MAX_WORDS_BEFORE:
				return phrase
	return ""


static func _confidence(heard: Dictionary) -> float:
	var worst: float = 1.0
	for word: Dictionary in heard.get("result", []):
		worst = minf(worst, VariantCast.to_float(word.get("conf", 1.0)))
	return worst


static func _parse(text: Variant) -> Dictionary:
	var data: Variant = JSON.parse_string(str(text)) if str(text) != "" else null
	return data if data is Dictionary else {}
