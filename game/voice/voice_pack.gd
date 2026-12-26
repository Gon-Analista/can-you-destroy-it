class_name VoicePack
extends Node
## La carpeta de voz (el reconocedor y su modelo): dónde está y, si falta, bajarla. No viene con el
## juego porque pesa y porque una GDExtension obligaría a descargarlo entero otra vez (docs/voz.md).

## `ok`: ya está en `dir()`.
signal finished(ok: bool)

const FOLDER: String = "voz"
## La publica .github/workflows/voz.yml. Al cambiar algo de tools/voice/ se sube su VERSION y, ya
## publicada, se ponen aquí el número, el tamaño y la huella.
const VERSION: int = 2
const RELEASES: String = "https://github.com/Gon-Analista/can-you-destroy-it/releases/download"
const SIZE: int = 95223480
const SHA256: String = "9dfe76fbcf810cce3494ef3d50d535fdf0c1a5d638165e8f05e69970489bec27"

## Las pruebas bajan de otro sitio y a otra carpeta.
static var url: String = "%s/voz-%d/voz-windows.zip" % [RELEASES, VERSION]
static var root: String = "user://" + FOLDER

static var _shared: VoicePack

var _http: HTTPRequest
var _busy: bool = false


## Uno para todo el juego, colgado de la raíz: la descarga sigue aunque se cambie de escena.
static func shared(tree: SceneTree) -> VoicePack:
	if not is_instance_valid(_shared):
		_shared = VoicePack.new()
		_shared.name = "VoicePack"
		_shared.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(_shared)
	return _shared


## Carpeta lista para usar: la que haya junto al ejecutable o la bajada ("" = no hay).
static func dir() -> String:
	var beside: String = OS.get_executable_path().get_base_dir().path_join(FOLDER)
	for path: String in [beside, _home()]:
		if FileAccess.file_exists(path.path_join(VoiceEarWorker.EXTENSION_FILE)):
			return path
	return ""


## Si en este ordenador puede haber voz: ya está, o se puede bajar.
static func available() -> bool:
	return dir() != "" or (OS.get_name() == "Windows" and OS.has_feature("x86_64"))


static func _home() -> String:
	return ProjectSettings.globalize_path(root).path_join(str(VERSION))


## 0..1 de la descarga.
func progress() -> float:
	if _http == null:
		return 0.0
	return clampf(float(_http.get_downloaded_bytes()) / float(SIZE), 0.0, 1.0)


## Al abrir el juego: si falta, se va bajando de fondo mientras se juega.
static func prepare(tree: SceneTree) -> void:
	if Settings.voice_cast and dir() == "" and available():
		shared(tree).download()


## Avisa con `finished`. Si ya se estaba bajando, sigue con esa descarga.
func download() -> void:
	if _busy:
		return
	_busy = true
	if not is_inside_tree():
		await ready
	var ok: bool = await _download()
	_busy = false
	if _http:
		_http.queue_free()
		_http = null
	finished.emit(ok)


func _download() -> bool:
	var base: String = ProjectSettings.globalize_path(root)
	_remove(base)
	if DirAccess.make_dir_recursive_absolute(base) != OK:
		return false
	var zip: String = base.path_join("voz.zip")
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.download_file = zip
	add_child(_http)
	if _http.request(url) != OK:
		return false
	var answer: Array = await _http.request_completed
	if answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200:
		return false
	var done: Array[bool] = [false]
	var task: int = WorkerThreadPool.add_task(
		func() -> void: done[0] = _unpack(zip, base.path_join("a_medias"), _home())
	)
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return done[0]


## Comprueba la huella y descomprime; la carpeta sólo toma su nombre cuando está entera. (Corre en
## otro hilo.)
static func _unpack(zip: String, half: String, home: String) -> bool:
	if FileAccess.get_sha256(zip) != SHA256:
		push_warning("La carpeta de voz bajada no es la que se esperaba.")
		DirAccess.remove_absolute(zip)
		return false
	var reader := ZIPReader.new()
	if reader.open(zip) != OK:
		return false
	for name: String in reader.get_files():
		var path: String = half.path_join(name)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file == null or not file.store_buffer(reader.read_file(name)):
			return false
	reader.close()
	DirAccess.remove_absolute(zip)
	return DirAccess.rename_absolute(half, home) == OK


## Lo que quede de otras versiones o de una descarga cortada. Sólo toca `root`.
static func _remove(path: String) -> void:
	for name: String in DirAccess.get_directories_at(path):
		_remove(path.path_join(name))
	for name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(name))
	DirAccess.remove_absolute(path)
