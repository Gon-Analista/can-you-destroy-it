class_name VoiceEarWorker
extends RefCounted
## Escucha en su propio hilo: carga el modelo, le va dando el sonido del micrófono y avisa de lo que
## entiende. El reconocedor es `VoiceEar`, una GDExtension que no viene con el juego: se carga de la
## carpeta de voz si está (ver docs/voz.md), así quien no la tenga juega igual.

## Lo que se entiende hasta ahora, a media frase.
signal partial(text: String)
## Lo entendido lleva `SETTLE_SEC` de sonido sin cambiar: ya se puede dar por dicho.
signal settled(text: String)
## La frase entera al soltar la tecla, con la confianza (0..1) de su palabra más dudosa.
signal finished(text: String, confidence: float)
signal opened(ok: bool)

const EXTENSION_FILE: String = "voice_ear.gdextension"
## Medido con 6 voces y ruido (docs/voz.md): con menos, a media palabra salía otra Arte el 2 % de
## las veces; con esto, ninguna, y sale justo al acabar de hablar.
const SETTLE_SEC: float = 0.25
const END: int = 1
const QUIT: int = 2

var _thread := Thread.new()
var _wake := Semaphore.new()
var _mutex := Mutex.new()
## Trozos de sonido (PackedVector2Array) y órdenes (`END`, `QUIT`), en orden.
var _queue: Array[Variant] = []


## Empieza a cargar. `dir`: carpeta de voz; `model`: la del idioma; `phrases`: lo que vale.
func start(dir: String, model: String, phrases: PackedStringArray, rate: float) -> bool:
	if not ClassDB.class_exists(&"VoiceEar"):
		var status: GDExtensionManager.LoadStatus = GDExtensionManager.load_extension(
			dir.path_join(EXTENSION_FILE)
		)
		if status != GDExtensionManager.LOAD_STATUS_OK:
			return false
	return _thread.start(_run.bind(model, phrases, rate)) == OK


func feed(frames: PackedVector2Array) -> void:
	_push(frames)


func end_phrase() -> void:
	_push(END)


func stop() -> void:
	if _thread.is_started():
		_push(QUIT)
		_thread.wait_to_finish()


func _push(item: Variant) -> void:
	_mutex.lock()
	_queue.append(item)
	_mutex.unlock()
	_wake.post()


func _run(model: String, phrases: PackedStringArray, rate: float) -> void:
	var ear: Object = ClassDB.instantiate(&"VoiceEar")
	# "[unk]": lo que no sea una de las frases, para no forzar la más parecida.
	var list: Array = Array(phrases) + ["[unk]"]
	var ok: bool = ear.call(&"open", model) and ear.call(&"set_phrases", JSON.stringify(list), rate)
	opened.emit.call_deferred(ok)
	var said: String = ""
	var worst: float = 1.0
	var last_partial: String = ""
	# Frames que faltan para dar por buena la frase a medias (< 0: ya se avisó).
	var settle: int = -1
	while true:
		_wake.wait()
		_mutex.lock()
		var item: Variant = _queue.pop_front()
		_mutex.unlock()
		if item is PackedVector2Array:
			if not ok:
				continue
			var heard: Dictionary = _parse(ear.call(&"feed", item))
			if heard.has("text"):
				# Un silencio a media frase la parte en dos.
				said = (said + " " + str(heard["text"])).strip_edges()
				worst = minf(worst, _confidence(heard))
			var now: String = (said + " " + str(heard.get("partial", ""))).strip_edges()
			if now != last_partial:
				last_partial = now
				partial.emit.call_deferred(now)
				settle = int(SETTLE_SEC * rate)
			elif settle >= 0:
				settle -= (item as PackedVector2Array).size()
				if settle < 0:
					settled.emit.call_deferred(now)
		elif item == END:
			var last: Dictionary = _parse(ear.call(&"finish")) if ok else {}
			said = (said + " " + str(last.get("text", ""))).strip_edges()
			finished.emit.call_deferred(said, minf(worst, _confidence(last)))
			said = ""
			worst = 1.0
			last_partial = ""
			settle = -1
			if ok:
				ear.call(&"reset")
		else:
			return


static func _confidence(heard: Dictionary) -> float:
	var worst: float = 1.0
	for word: Dictionary in heard.get("result", []):
		worst = minf(worst, VariantCast.to_float(word.get("conf", 1.0)))
	return worst


static func _parse(text: Variant) -> Dictionary:
	var data: Variant = JSON.parse_string(str(text)) if str(text) != "" else null
	return data if data is Dictionary else {}
