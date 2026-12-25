extends Node
## Actualizaciones automáticas (ver docs/actualizaciones.md). Al entrar, el título llama a
## `find()`; si lo publicado en Cloudflare es más nuevo, `install()` baja sólo los archivos que
## cambian, los junta en un paquete en user://updates/ y el juego se reinicia con él puesto.
##
## Es el primer autoload a propósito: `_init` monta el paquete antes de que se cargue nada más.
## Este archivo es lo único que siempre sale del juego instalado, así que no puede nombrar otras
## clases del proyecto. Si algo falla (sin red, archivo roto...) se juega con lo que ya hay.

## Avance de la descarga, de 0 a 1.
signal progressed(ratio: float)

const URL_SETTING: String = "application/updates/url"
const STAMP_PATH: String = "res://build.json"
## Nombres de los tipos de [shader_globals], en el orden de RenderingServer.GLOBAL_VAR_TYPE_*.
const SHADER_TYPES: PackedStringArray = [
	"bool",
	"bvec2",
	"bvec3",
	"bvec4",
	"int",
	"ivec2",
	"ivec3",
	"ivec4",
	"rect2i",
	"uint",
	"uvec2",
	"uvec3",
	"uvec4",
	"float",
	"vec2",
	"vec3",
	"vec4",
	"color",
	"rect2",
	"mat2",
	"mat3",
	"mat4",
	"transform_2d",
	"transform",
	"sampler2D",
	"sampler2DArray",
	"sampler3D",
	"samplerCube",
	"samplerExternalOES",
]
## Segundos que se espera a saber si hay algo nuevo, y a cada archivo.
const FIND_TIMEOUT: float = 5.0
const FILE_TIMEOUT: float = 60.0
const PARALLEL: int = 6
const TRIES: int = 3
## Arranques seguidos sin llegar al título tras los que se tira el paquete.
const MAX_FAILED_BOOTS: int = 2

## Carpeta de trabajo (los tests la cambian).
var dir: String = "user://updates"
## Dirección de lo publicado ("" = sin actualizaciones). `--updates-url=` la cambia para probar.
var url: String = ""
## Fecha de lo que se está ejecutando: el juego instalado o el paquete, si lo hay (0 = editor).
var built: int = 0
## El paquete se acaba de poner: el título lo cuenta una vez.
var just_updated: bool = false

## Autoloads del juego instalado: un paquete no puede añadir ni quitar ninguno.
var _autoloads: PackedStringArray = []
## Paquete en uso: {pack, built, files, boots, seen, bad}.
var _state: Dictionary = {}


func _init() -> void:
	_autoloads = _autoload_names()
	built = int(_read_json(STAMP_PATH).get("built", 0))
	if built > 0:
		_mount()
	url = str(ProjectSettings.get_setting(URL_SETTING, ""))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--updates-url="):
			url = arg.trim_prefix("--updates-url=")


## Pone el paquete guardado, si es más nuevo que el juego instalado y no ha roto el arranque.
func _mount() -> void:
	_state = _read_json(_state_path())
	var pack: String = str(_state.get("pack", ""))
	if pack == "":
		return
	var boots: int = int(_state.get("boots", 0))
	var usable: bool = (
		int(_state.get("built", 0)) > built
		and str(_state.get("engine", "")) == engine_version()
		and FileAccess.file_exists(dir.path_join(pack))
	)
	if usable and boots >= MAX_FAILED_BOOTS:
		push_warning("La actualización no arranca: se vuelve al juego instalado.")
		_state["bad"] = _state["built"]
		usable = false
	if usable:
		_state["boots"] = boots + 1
		_save_state()
		usable = ProjectSettings.load_resource_pack(dir.path_join(pack))
	if not usable:
		_state = {"bad": _state.get("bad", 0)}
		_save_state()
		return
	built = int(_state["built"])
	just_updated = not _state.get("seen", false)
	_apply_project_settings()


## El título ya se ve: el paquete funciona. Borra lo que sobra de actualizaciones anteriores.
func confirm_boot() -> void:
	if built == 0 or not DirAccess.dir_exists_absolute(dir):
		return
	if _state.has("pack"):
		_state["boots"] = 0
		_state["seen"] = true
		_save_state()
	for file: String in DirAccess.get_files_at(dir):
		if file.begins_with("pack_") and file != str(_state.get("pack", "")):
			DirAccess.remove_absolute(dir.path_join(file))


## Lo publicado, si es más nuevo que lo que se está ejecutando; si no, vacío.
func find() -> Dictionary:
	if url == "" or built == 0:
		return {}
	var body: PackedByteArray = await _fetch(url.path_join("manifest.json"), FIND_TIMEOUT)
	var manifest: Dictionary = _parse(body.get_string_from_utf8())
	if not manifest.get("files") is Dictionary:
		return {}
	var version: int = int(manifest.get("built", 0))
	if version <= built or version == int(_state.get("bad", 0)):
		return {}
	var names: PackedStringArray = PackedStringArray(manifest.get("autoloads", []))
	if str(manifest.get("engine", "")) != engine_version() or names != _autoloads:
		push_warning("Hay una versión nueva, pero hay que descargar el juego entero otra vez.")
		return {}
	return manifest


## Baja lo que cambia y deja listo el paquete. true: hay que reiniciar (`restart`).
func install(manifest: Dictionary) -> bool:
	var files: Dictionary = manifest["files"]
	var plan: Dictionary = {}
	var task: int = WorkerThreadPool.add_task(_plan.bind(files, plan))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	var cache: String = dir.path_join("files")
	DirAccess.make_dir_recursive_absolute(cache)
	if not await _download(plan["fetch"], cache):
		return false
	var pack: String = "pack_%d.pck" % int(manifest["built"])
	if not _write_pack(dir.path_join(pack), plan, cache):
		return false
	_state = {
		"pack": pack,
		"built": int(manifest["built"]),
		"engine": engine_version(),
		"files": (plan["fetch"] as Dictionary).keys() + (plan["keep"] as Array),
	}
	if not _save_state():
		return false
	for file: String in DirAccess.get_files_at(cache):
		DirAccess.remove_absolute(cache.path_join(file))
	return true


func restart() -> void:
	var args: PackedStringArray = OS.get_cmdline_args()
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if not user_args.is_empty():
		args.append("--")
		args.append_array(user_args)
	OS.set_restart_on_exit(true, args)
	get_tree().quit()


## Versión del motor sin la de parche: un paquete de 4.7 vale para 4.7.1.
static func engine_version() -> String:
	var info: Dictionary = Engine.get_version_info()
	return "%d.%d" % [info["major"], info["minor"]]


## Compara lo publicado con lo que ve el juego ahora. `fetch`: ruta -> huella de lo que hay que
## bajar; `keep`: lo que ya trajo el paquete anterior y sigue valiendo. (Corre en otro hilo.)
func _plan(files: Dictionary, plan: Dictionary) -> void:
	var fetch: Dictionary = {}
	var keep: Array = []
	var mine: Dictionary = {}
	for path: String in _state.get("files", []):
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
		var body: PackedByteArray = await _fetch(url.path_join("f").path_join(sha), FILE_TIMEOUT)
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
	add_child(http)
	var body: PackedByteArray = []
	if http.request(address) == OK:
		var answer: Array = await http.request_completed
		if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == HTTPClient.RESPONSE_OK:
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


## Los ajustes de project.godot (teclas nuevas, parámetros globales de los shaders...) se leen
## antes que cualquier paquete: se ponen aquí los que trae el paquete.
func _apply_project_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("res://project_settings.cfg") != OK:
		return
	for section: String in cfg.get_sections():
		if section == "autoload":
			continue
		for key: String in cfg.get_section_keys(section):
			var value: Variant = cfg.get_value(section, key)
			var setting: String = section.path_join(key)
			if section == "shader_globals" and not ProjectSettings.has_setting(setting):
				_add_shader_global(key, value)
			ProjectSettings.set_setting(setting, value)
	InputMap.load_from_project_settings()


func _add_shader_global(key: String, def: Dictionary) -> void:
	var type: int = SHADER_TYPES.find(str(def["type"]))
	if type < 0:
		push_warning("Parámetro global de shader sin tipo conocido: " + key)
		return
	var value: Variant = def["value"]
	if value is String:
		value = load(value as String) if value != "" else null
	RenderingServer.global_shader_parameter_add(
		key, type as RenderingServer.GlobalShaderParameterType, value
	)


func _autoload_names() -> PackedStringArray:
	var names: PackedStringArray = []
	for prop: Dictionary in ProjectSettings.get_property_list():
		var key: String = prop["name"]
		if key.begins_with("autoload/"):
			names.append(key.trim_prefix("autoload/"))
	names.sort()
	return names


func _state_path() -> String:
	return dir.path_join("state.json")


func _save_state() -> bool:
	var tmp: String = _state_path() + ".tmp"
	var file: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify(_state)):
		return false
	file.close()
	return DirAccess.rename_absolute(tmp, _state_path()) == OK


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	return _parse(FileAccess.get_file_as_string(path))


static func _parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) == OK and json.data is Dictionary:
		return json.data
	return {}
