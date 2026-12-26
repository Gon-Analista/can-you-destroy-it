class_name VoiceEarWorker
extends RefCounted
## Escucha en su propio hilo: carga el modelo, lee el micrófono y avisa de lo que entiende. El
## reconocedor es `VoiceEar`, una GDExtension que no viene con el juego: se carga de la carpeta de
## voz si está (ver docs/voz.md), así quien no la tenga juega igual.
##
## El micrófono se lee aquí y no en `_process` porque Godot sólo guarda una décima de segundo: con
## un tirón de imagen se perdían trozos de palabra.

## Lo que se entiende hasta ahora, a media frase.
signal partial(text: String)
## Lo entendido lleva `SETTLE_SEC` de sonido sin cambiar: ya se puede dar por dicho.
signal settled(text: String)
## La frase entera al soltar la tecla, con la confianza (0..1) de su palabra más dudosa.
signal finished(text: String, confidence: float)
signal opened(ok: bool)

enum Order { BEGIN, END, QUIT }

const EXTENSION_FILE: String = "voice_ear.gdextension"
## Medido con 6 voces y ruido (docs/voz.md): con menos, a media palabra salía otra Arte el 2 % de
## las veces; con esto, ninguna, y sale justo al acabar de hablar.
const SETTLE_SEC: float = 0.25
## Sonido de antes de pulsar que también se oye: se suele empezar a hablar a la vez que se pulsa.
const PRE_ROLL_SEC: float = 0.35
## Y de después de soltar: el final de la última palabra.
const TAIL_SEC: float = 0.2
const POLL_MSEC: int = 8

## Volumen del micrófono (0..1).
var level: float = 0.0

var _thread := Thread.new()
var _mutex := Mutex.new()
## Órdenes (`Order`) y sonido puesto por una prueba (PackedVector2Array), en orden.
var _queue: Array[Variant] = []

# Lo de aquí abajo sólo lo toca el hilo.
var _ear: Object
var _rate: float = 48000.0
var _listening: bool = false
var _recent: Array[PackedVector2Array] = []
var _recent_frames: int = 0
var _said: String = ""
var _worst: float = 1.0
var _last_partial: String = ""
## Frames que faltan para dar por buena la frase a medias (< 0: ya se avisó).
var _settle: int = -1
## Momento (ms) en que se deja de escuchar (< 0: sigue pulsada).
var _end_at: int = -1


## Empieza a cargar. `dir`: carpeta de voz; `model`: la del idioma; `phrases`: lo que vale.
func start(dir: String, model: String, phrases: PackedStringArray, rate: float) -> bool:
	if not ClassDB.class_exists(&"VoiceEar"):
		var status: GDExtensionManager.LoadStatus = GDExtensionManager.load_extension(
			dir.path_join(EXTENSION_FILE)
		)
		if status != GDExtensionManager.LOAD_STATUS_OK:
			return false
	return _thread.start(_run.bind(model, phrases, rate)) == OK


## Sonido que no viene del micrófono (pruebas).
func feed(frames: PackedVector2Array) -> void:
	_push(frames)


func begin_phrase() -> void:
	_push(Order.BEGIN)


func end_phrase() -> void:
	_push(Order.END)


func stop() -> void:
	if _thread.is_started():
		_push(Order.QUIT)
		_thread.wait_to_finish()


func _push(item: Variant) -> void:
	_mutex.lock()
	_queue.append(item)
	_mutex.unlock()


func _pop() -> Variant:
	_mutex.lock()
	var item: Variant = _queue.pop_front()
	_mutex.unlock()
	return item


func _run(model: String, phrases: PackedStringArray, rate: float) -> void:
	_rate = rate
	_ear = ClassDB.instantiate(&"VoiceEar")
	# "[unk]": lo que no sea una de las frases, para no forzar la más parecida.
	var list: Array = Array(phrases) + ["[unk]"]
	var ok: bool = (
		_ear.call(&"open", model) and _ear.call(&"set_phrases", JSON.stringify(list), rate)
	)
	opened.emit.call_deferred(ok)
	while true:
		var item: Variant = _pop()
		while item != null:
			if item is PackedVector2Array:
				_hear(item as PackedVector2Array)
			elif item == Order.BEGIN and ok:
				_begin()
			elif item == Order.END:
				_end_at = Time.get_ticks_msec() + int(TAIL_SEC * 1000.0)
			elif item == Order.QUIT:
				return
			item = _pop()
		var count: int = AudioServer.get_input_frames_available()
		if count > 0:
			_hear(AudioServer.get_input_frames(count))
		if _listening and _end_at >= 0 and Time.get_ticks_msec() >= _end_at:
			_finish()
		OS.delay_msec(POLL_MSEC)


func _begin() -> void:
	_listening = true
	_said = ""
	_worst = 1.0
	_last_partial = ""
	_settle = -1
	_end_at = -1
	for frames: PackedVector2Array in _recent:
		_recognize(frames)


func _hear(frames: PackedVector2Array) -> void:
	var peak: float = 0.0
	for i: int in range(0, frames.size(), 8):
		peak = maxf(peak, absf(frames[i].x))
	level = maxf(peak, level * 0.9)
	if _listening:
		_recognize(frames)
	_recent.append(frames)
	_recent_frames += frames.size()
	while _recent.size() > 1 and _recent_frames - _recent[0].size() >= int(PRE_ROLL_SEC * _rate):
		_recent_frames -= _recent[0].size()
		_recent.pop_front()


func _recognize(frames: PackedVector2Array) -> void:
	var heard: Dictionary = _parse(_ear.call(&"feed", frames))
	if heard.has("text"):
		# Un silencio a media frase la parte en dos.
		_said = (_said + " " + str(heard["text"])).strip_edges()
		_worst = minf(_worst, _confidence(heard))
	var now: String = (_said + " " + str(heard.get("partial", ""))).strip_edges()
	if now != _last_partial:
		_last_partial = now
		partial.emit.call_deferred(now)
		_settle = int(SETTLE_SEC * _rate)
	elif _settle >= 0:
		_settle -= frames.size()
		if _settle < 0:
			settled.emit.call_deferred(now)


func _finish() -> void:
	_listening = false
	var last: Dictionary = _parse(_ear.call(&"finish"))
	_said = (_said + " " + str(last.get("text", ""))).strip_edges()
	finished.emit.call_deferred(_said, minf(_worst, _confidence(last)))
	_ear.call(&"reset")


static func _confidence(heard: Dictionary) -> float:
	var worst: float = 1.0
	for word: Dictionary in heard.get("result", []):
		worst = minf(worst, VariantCast.to_float(word.get("conf", 1.0)))
	return worst


static func _parse(text: Variant) -> Dictionary:
	var data: Variant = JSON.parse_string(str(text)) if str(text) != "" else null
	return data if data is Dictionary else {}
