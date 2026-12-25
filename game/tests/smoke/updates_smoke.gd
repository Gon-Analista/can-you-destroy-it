extends SceneTree
## Actualizaciones automáticas (`Updates` y `Updater`), sin red: el editor no busca nada; se baja
## sólo lo que cambia; un archivo a medias o corrupto no vale; el paquete se monta con lo nuevo y
## con lo que siga valiendo del anterior; y uno que no llega al título dos veces se descarta.
## godot --headless --path game --script res://tests/smoke/updates_smoke.gd

const DIR: String = "user://updates_smoke"
const SCRIPT: String = "res://title/updater.gd"
## `Updater.Status`.
const OFFLINE: int = 2
const EDITOR: int = 6
const SAME: String = "autoload/events.gd"
const NEW: String = "updates_smoke_new.txt"

var _ok: bool = true


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	_clean()
	var cache: String = DIR.path_join("files")
	DirAccess.make_dir_recursive_absolute(cache)
	var updates: Node = root.get_node(^"Updates")
	updates.set(&"dir", DIR)
	var updater: Node = (load(SCRIPT) as GDScript).new()
	root.add_child(updater)
	var found: Dictionary = await updater.call(&"find")
	_check(found.is_empty(), "el editor no busca actualizaciones")
	_check(updater.get(&"status") == EDITOR, "y lo dice")
	updates.set(&"enabled", true)
	updates.set(&"url", "http://127.0.0.1:1")
	await updater.call(&"find")
	_check(updater.get(&"status") == OFFLINE, "sin red, lo dice")

	var sha: String = "novedad".sha256_text()
	var files: Dictionary = {SAME: FileAccess.get_sha256("res://" + SAME), NEW: sha}
	var plan: Dictionary = {}
	updates.set(&"_state", {"files": [SAME]})
	updater.call(&"_plan", files, plan)
	_check(plan["fetch"] == {NEW: sha}, "sólo se baja lo que cambia")
	_check(plan["keep"] == [SAME], "se conserva lo del paquete anterior")

	_write(cache.path_join(sha), "nov")
	var half: bool = await updater.call(&"_download", plan["fetch"], cache)
	_check(not half, "un archivo a medias no vale")
	_write(cache.path_join(sha), "novedad")
	var whole: bool = await updater.call(&"_download", plan["fetch"], cache)
	_check(whole, "lo ya bajado se aprovecha")

	_check(updater.call(&"_write_pack", DIR.path_join("pack_9.pck"), plan, cache), "paquete")
	var state: Dictionary = {
		"pack": "pack_9.pck",
		"base": "otra copia",
		"built": 9,
		"engine": updates.call(&"engine_version"),
		"boots": 0,
	}
	_write(DIR.path_join("state.json"), JSON.stringify(state))
	_mount(updates)
	_check(updates.get(&"built") == 0, "con otra copia del juego, el paquete no vale")
	state["base"] = updates.call(&"base_id")
	state["boots"] = 2
	_write(DIR.path_join("state.json"), JSON.stringify(state))
	_mount(updates)
	_check(updates.get(&"built") == 0, "un paquete que no arranca se descarta")
	state["boots"] = 0
	_write(DIR.path_join("state.json"), JSON.stringify(state))
	_mount(updates)
	_check(updates.get(&"built") == 9, "el paquete se monta")
	_check(FileAccess.get_file_as_string("res://" + NEW) == "novedad", "trae lo nuevo")
	_clean()
	print("updates_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _mount(updates: Node) -> void:
	updates.set(&"built", 0)
	updates.call(&"_mount")


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


func _clean() -> void:
	for sub: String in [DIR.path_join("files"), DIR]:
		for file: String in DirAccess.get_files_at(sub):
			DirAccess.remove_absolute(sub.path_join(file))
		if DirAccess.dir_exists_absolute(sub):
			DirAccess.remove_absolute(sub)


func _check(good: bool, what: String) -> void:
	if not good:
		_ok = false
		push_error("updates_smoke: " + what)
