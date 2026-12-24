class_name SoundTakes
extends RefCounted
## Tomas de un mismo sonido. `sfx_quake_01.ogg` puede tener hermanas `sfx_quake_01_b.ogg`, `_c`...
## (otra mezcla de lo mismo, ver `tools/sfx/build.py`): aquí se buscan solas y se reparten al azar
## sin que salga la misma dos veces seguidas. El código sigue nombrando sólo la primera.
##
## `AudioDirector.play_sfx` ya lo hace por su cuenta. Los reproductores propios (3D, polifónicos)
## usan `of` para un sonido y `pool` para una lista.

const DIR: String = "res://audio/sfx/"
const LETTERS: String = "bcdefgh"
## Variación de volumen (dB) entre tomas del mismo sonido.
const VOLUME_DB: float = 1.0
## Tomas que se cargan a la vez de fondo.
const AT_ONCE: int = 4
const LOADING := ResourceLoader.THREAD_LOAD_IN_PROGRESS

static var _of: Dictionary[AudioStream, AudioStream] = {}
## Tomas ya cargadas: se quedan en memoria para que nada se lea del disco en plena acción.
static var _kept: Array[AudioStream] = []
static var _listed: bool = false
static var _waiting: PackedStringArray = []
static var _loading: PackedStringArray = []


## El sonido con todas sus tomas (sin repetir la última), o él mismo si no tiene más que una.
static func of(stream: AudioStream) -> AudioStream:
	if stream == null or stream is AudioStreamRandomizer:
		return stream
	var known: AudioStream = _of.get(stream)
	if known:
		return known
	var takes: Array[AudioStream] = takes_of(stream)
	var out: AudioStream = stream if takes.size() == 1 else _randomizer(takes, 1.0, VOLUME_DB)
	_of[stream] = out
	return out


## Una bolsa con todos los sonidos de la lista y todas sus tomas. `pitch` y `volume_db`: cuánto
## varían además al azar (como en `AudioStreamRandomizer`).
static func pool(
	streams: Array, pitch: float = 1.0, volume_db: float = 0.0
) -> AudioStreamRandomizer:
	var all: Array[AudioStream] = []
	for s: AudioStream in streams:
		all.append_array(takes_of(s))
	return _randomizer(all, pitch, volume_db)


## La primera toma y las demás, en orden.
static func takes_of(stream: AudioStream) -> Array[AudioStream]:
	var out: Array[AudioStream] = [stream]
	if not stream.resource_path.begins_with(DIR):
		return out
	var base: String = stream.resource_path.get_basename()
	for letter: String in LETTERS:
		var path: String = "%s_%s.ogg" % [base, letter]
		if not ResourceLoader.exists(path):
			break
		out.append(load(path) as AudioStream)
	return out


## Carga todas las tomas de fondo, unas pocas a la vez. Lo llama `AudioDirector` en cada fotograma;
## devuelve false cuando ya están todas.
static func preload_step() -> bool:
	if not _listed:
		_listed = true
		for file: String in ResourceLoader.list_directory(DIR):
			var stem: String = file.get_basename()
			if stem[-2] == "_" and stem[-1] in LETTERS:
				_waiting.append(DIR + file)
	for i: int in range(_loading.size() - 1, -1, -1):
		if ResourceLoader.load_threaded_get_status(_loading[i]) == LOADING:
			continue
		_kept.append(ResourceLoader.load_threaded_get(_loading[i]) as AudioStream)
		_loading.remove_at(i)
	while _loading.size() < AT_ONCE and not _waiting.is_empty():
		var path: String = _waiting[-1]
		_waiting.resize(_waiting.size() - 1)
		if ResourceLoader.load_threaded_request(path) == OK:
			_loading.append(path)
	return not _loading.is_empty()


static func _randomizer(
	streams: Array[AudioStream], pitch: float, volume_db: float
) -> AudioStreamRandomizer:
	var r := AudioStreamRandomizer.new()
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	r.random_pitch = pitch
	r.random_volume_offset_db = volume_db
	for s: AudioStream in streams:
		r.add_stream(-1, s)
	return r
