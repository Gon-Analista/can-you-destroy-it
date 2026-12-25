class_name Updater
extends Node
## Busca lo publicado en Cloudflare, baja sólo los archivos que cambian y prepara el paquete que
## `Updates` monta al reiniciar (ver docs/actualizaciones.md). Llega con las actualizaciones, así
## que de `Updates` sólo puede usar lo que ya tenía su primera versión.
## Si algo falla (sin red, archivo roto...) se juega con lo que ya hay y `status` dice por qué.

signal status_changed
## Avance de la descarga, de 0 a 1.
signal progressed(ratio: float)

enum Status { CHECKING, CURRENT, OFFLINE, FAILED, REJECTED, REINSTALL, EDITOR, UNSTAMPED }

## Lo que cuenta el título de cada `Status`.
# i18n
const STATUS_TEXTS: PackedStringArray = [
	"BUSCANDO NOVEDADES",
	"AL DÍA",
	"SIN CONEXIÓN CON LAS ACTUALIZACIONES",
	"NO SE PUDO BAJAR LA ACTUALIZACIÓN",
	"LA ÚLTIMA ACTUALIZACIÓN NO ARRANCABA",
	"HAY UNA VERSIÓN NUEVA: DESCARGA EL JUEGO OTRA VEZ",
	"DESDE EL EDITOR NO SE ACTUALIZA SOLO",
	"ESTA COPIA NO SE ACTUALIZA SOLA",
]
## Segundos que se espera a saber si hay algo nuevo, y a cada archivo.
const FIND_TIMEOUT: float = 8.0
const FILE_TIMEOUT: float = 60.0
## Certificados raíz de Mozilla (paquete certifi). Windows sólo instala los suyos cuando los usa un
## programa propio, así que en muchos PC falta el de Cloudflare y Godot no podía conectar.
const CA_BUNDLE: String = "res://title/ca_bundle.crt"
const PARALLEL: int = 6
const TRIES: int = 3

var status: Status = Status.CHECKING:
	set(value):
		status = value
		print("Actualizaciones: ", describe())
		status_changed.emit()


## "VERSIÓN 25/12 03:33 - AL DÍA", con la hora del jugador.
func describe() -> String:
	var text: String = tr(STATUS_TEXTS[status])
	if Updates.built == 0:
		return text
	var zone: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var at: Dictionary = Time.get_datetime_dict_from_unix_time(Updates.built + zone)
	var stamp: String = "%02d/%02d %02d:%02d" % [at["day"], at["month"], at["hour"], at["minute"]]
	return tr("VERSIÓN %s") % stamp + " - " + text


## Lo publicado, si es más nuevo que lo que se está ejecutando; si no, vacío. Deja en `status` el
## porqué (CHECKING si hay algo que instalar).
func find() -> Dictionary:
	status = Status.CHECKING
	if Updates.url == "" or Updates.built == 0:
		status = Status.EDITOR if OS.has_feature("editor") else Status.UNSTAMPED
		return {}
	var body: PackedByteArray = await _fetch(Updates.url.path_join("manifest.json"), FIND_TIMEOUT)
	var json := JSON.new()
	var manifest: Dictionary = {}
	if json.parse(body.get_string_from_utf8()) == OK and json.data is Dictionary:
		manifest = json.data
	if not manifest.get("files") is Dictionary:
		status = Status.OFFLINE
		return {}
	var version: int = int(manifest.get("built", 0))
	var names: PackedStringArray = PackedStringArray(manifest.get("autoloads", []))
	if version <= Updates.built:
		status = Status.CURRENT
	elif version == int(Updates._state.get("bad", 0)):
		status = Status.REJECTED
	elif str(manifest.get("engine", "")) != Updates.engine_version() or names != Updates._autoloads:
		status = Status.REINSTALL
	else:
		return manifest
	return {}


## Baja lo que cambia y deja listo el paquete. true: hay que reiniciar (`Updates.restart`).
func install(manifest: Dictionary) -> bool:
	if await _install(manifest):
		return true
	status = Status.FAILED
	return false


func _install(manifest: Dictionary) -> bool:
	var files: Dictionary = manifest["files"]
	var plan: Dictionary = {}
	var task: int = WorkerThreadPool.add_task(_plan.bind(files, plan))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	var cache: String = Updates.dir.path_join("files")
	DirAccess.make_dir_recursive_absolute(cache)
	if not await _download(plan["fetch"], cache):
		return false
	var pack: String = "pack_%d.pck" % int(manifest["built"])
	if not _write_pack(Updates.dir.path_join(pack), plan, cache):
		return false
	Updates._state = {
		"pack": pack,
		"built": int(manifest["built"]),
		"engine": Updates.engine_version(),
		"files": (plan["fetch"] as Dictionary).keys() + (plan["keep"] as Array),
	}
	if not Updates.call(&"_save_state"):
		return false
	for file: String in DirAccess.get_files_at(cache):
		DirAccess.remove_absolute(cache.path_join(file))
	return true


## Compara lo publicado con lo que ve el juego ahora. `fetch`: ruta -> huella de lo que hay que
## bajar; `keep`: lo que ya trajo el paquete anterior y sigue valiendo. (Corre en otro hilo.)
func _plan(files: Dictionary, plan: Dictionary) -> void:
	var fetch: Dictionary = {}
	var keep: Array = []
	var mine: Dictionary = {}
	for path: String in Updates._state.get("files", []):
		mine[path] = true
	for path: String in files:
		var here: String = "res://" + path
		if not FileAccess.file_exists(here) or FileAccess.get_sha256(here) != files[path]:
			fetch[path] = files[path]
		elif mine.has(path):
			keep.append(path)
	plan["fetch"] = fetch
	plan["keep"] = keep


## Baja a `cache` lo que falte, varios archivos a la vez. Lo ya bajado se aprovecha si se cortó.
func _download(fetch: Dictionary, cache: String) -> bool:
	var pending: Array[String] = []
	for sha: String in fetch.values():
		if sha not in pending and FileAccess.get_sha256(cache.path_join(sha)) != sha:
			pending.append(sha)
	var job: Dictionary = {"left": pending, "total": pending.size(), "active": 0, "ok": true}
	for i: int in mini(PARALLEL, pending.size()):
		job["active"] += 1
		_download_worker(job, cache)
	while job["active"] > 0:
		await get_tree().process_frame
	return job["ok"]


func _download_worker(job: Dictionary, cache: String) -> void:
	var left: Array[String] = job["left"]
	while job["ok"] and not left.is_empty():
		var sha: String = left.pop_back()
		if not await _download_file(sha, cache.path_join(sha)):
			job["ok"] = false
		progressed.emit(1.0 - float(left.size() + job["active"] - 1) / job["total"])
	job["active"] -= 1


func _download_file(sha: String, to: String) -> bool:
	for i: int in TRIES:
		var body: PackedByteArray = await _fetch(
			Updates.url.path_join("f").path_join(sha), FILE_TIMEOUT
		)
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		if not body.is_empty():
			ctx.update(body)
		if ctx.finish().hex_encode() != sha:
			continue
		var file: FileAccess = FileAccess.open(to, FileAccess.WRITE)
		return file != null and (body.is_empty() or file.store_buffer(body))
	return false


## GET sencillo; vacío si algo va mal.
func _fetch(address: String, timeout: float) -> PackedByteArray:
	var http := HTTPRequest.new()
	http.timeout = timeout
	http.use_threads = true
	http.set_tls_options(TLSOptions.client(load(CA_BUNDLE) as X509Certificate))
	add_child(http)
	var body: PackedByteArray = []
	if http.request(address) == OK:
		var answer: Array = await http.request_completed
		if answer[0] != HTTPRequest.RESULT_SUCCESS:
			print("Actualizaciones: sin respuesta de ", address, " (error ", answer[0], ")")
		elif answer[1] == HTTPClient.RESPONSE_OK:
			body = answer[3]
	http.queue_free()
	return body


func _write_pack(path: String, plan: Dictionary, cache: String) -> bool:
	var packer := PCKPacker.new()
	if packer.pck_start(path) != OK:
		return false
	var fetch: Dictionary = plan["fetch"]
	for file: String in fetch:
		if packer.add_file("res://" + file, cache.path_join(fetch[file])) != OK:
			return false
	for file: String in plan["keep"]:
		if packer.add_file("res://" + file, "res://" + file) != OK:
			return false
	return packer.flush() == OK
