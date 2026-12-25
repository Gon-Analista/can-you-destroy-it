extends Node
## Actualizaciones automáticas, la parte fija (ver docs/actualizaciones.md): al arrancar monta el
## paquete que bajó `Updater` (title/updater.gd) y lleva la cuenta de cuál es.
##
## Es el primer autoload a propósito: `_init` monta el paquete antes de que se cargue nada más.
## Este archivo es lo único que siempre sale del juego instalado: no puede nombrar otras clases
## del proyecto y sus cambios no llegan con las actualizaciones. Por eso lo demás está en
## `Updater`, que sí llega, y que convive con cualquier versión anterior de este archivo: no
## renombrar ni quitar nada de aquí, tampoco lo que empieza por `_`.

const URL_SETTING: String = "application/updates/url"
## Sólo existe en los paquetes. Con la ruta entera a la vista, el servicio que compila el .exe lo
## echa en falta y no compila (tools/check_parzel.py).
const SETTINGS_PATH: String = "res://" + "project_settings.cfg"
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
## Arranques seguidos sin llegar al título tras los que se tira el paquete.
const MAX_FAILED_BOOTS: int = 2

## Carpeta de trabajo (los tests la cambian).
var dir: String = "user://updates"
## Dirección de lo publicado ("" = sin actualizaciones). `--updates-url=` la cambia para probar.
var url: String = ""
## Sólo se actualiza el juego exportado: en el editor manda el código del disco.
var enabled: bool = OS.has_feature("template")
## Fecha del paquete en uso (0 = ninguno: el juego tal como se descargó, que no lleva fecha).
var built: int = 0
## El paquete se acaba de poner: el título lo cuenta una vez.
var just_updated: bool = false

## Autoloads del juego instalado: un paquete no puede añadir ni quitar ninguno.
var _autoloads: PackedStringArray = []
## Paquete en uso: {pack, base, built, engine, files, boots, seen, bad}.
var _state: Dictionary = {}


func _init() -> void:
	_autoloads = _autoload_names()
	if enabled:
		_mount()
	url = str(ProjectSettings.get_setting(URL_SETTING, ""))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--updates-url="):
			url = arg.trim_prefix("--updates-url=")


## Pone el paquete guardado, si se hizo para esta copia del juego y no ha roto el arranque.
func _mount() -> void:
	_state = _read_json(_state_path())
	if str(_state.get("base", "")) != base_id():
		# Copia recién descargada: puede ser más nueva que el paquete.
		_state = {}
	var pack: String = str(_state.get("pack", ""))
	if pack == "":
		return
	var boots: int = int(_state.get("boots", 0))
	var usable: bool = (
		str(_state.get("engine", "")) == engine_version()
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
		_state = {"bad": _state.get("bad", 0), "base": base_id()}
		_save_state()
		return
	built = int(_state["built"])
	just_updated = not _state.get("seen", false)
	_apply_project_settings()


## El título ya se ve: el paquete funciona. Borra lo que sobra de actualizaciones anteriores.
func confirm_boot() -> void:
	if not enabled or not DirAccess.dir_exists_absolute(dir):
		return
	if _state.has("pack"):
		_state["boots"] = 0
		_state["seen"] = true
		_save_state()
	for file: String in DirAccess.get_files_at(dir):
		if file.begins_with("pack_") and file != str(_state.get("pack", "")):
			DirAccess.remove_absolute(dir.path_join(file))


func restart() -> void:
	var args: PackedStringArray = OS.get_cmdline_args()
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if not user_args.is_empty():
		args.append("--")
		args.append_array(user_args)
	OS.set_restart_on_exit(true, args)
	get_tree().quit()


## Identifica la copia descargada por el tamaño y la fecha de su .pck.
static func base_id() -> String:
	var exe: String = OS.get_executable_path()
	var pck: String = exe.get_basename() + ".pck"
	var path: String = pck if FileAccess.file_exists(pck) else exe
	return "%d-%d" % [FileAccess.get_size(path), FileAccess.get_modified_time(path)]


## Versión del motor sin la de parche: un paquete de 4.7 vale para 4.7.1.
static func engine_version() -> String:
	var info: Dictionary = Engine.get_version_info()
	return "%d.%d" % [info["major"], info["minor"]]


## Los ajustes de project.godot (teclas nuevas, parámetros globales de los shaders...) se leen
## antes que cualquier paquete: se ponen aquí los que trae el paquete.
func _apply_project_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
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
