extends SceneTree
## Comprueba lo que hay publicado en Cloudflare con el mismo código que usa el juego (`Updater`):
## lo encuentra, baja una muestra de archivos, comprueba sus huellas y monta el paquete.
## godot --headless --path game --script res://tests/tools/updates_live.gd -- --built=<fecha>
## `--built=` es la fecha que tiene que estar publicada (la de build/updates/manifest.json).

const DIR: String = "user://updates_live"
const SAMPLE: int = 60
## Una subida tarda unos segundos en verse en todas partes.
const TRIES: int = 12
const WAIT_SEC: float = 5.0


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var expected: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--built="):
			expected = int(arg.trim_prefix("--built="))
	var updates: Node = root.get_node(^"Updates")
	await process_frame
	updates.set(&"dir", DIR)
	updates.set(&"enabled", true)
	var updater: Node = (load("res://title/updater.gd") as GDScript).new()
	root.add_child(updater)
	var ok: bool = false
	for i: int in TRIES:
		var manifest: Dictionary = await updater.call(&"find")
		if int(manifest.get("built", 0)) == expected:
			ok = await _install_sample(updates, updater, manifest)
			break
		await create_timer(WAIT_SEC).timeout
	print("updates_live: ", updates.get(&"url"), " ", "OK" if ok else "FALLO")
	quit(0 if ok else 1)


func _install_sample(updates: Node, updater: Node, manifest: Dictionary) -> bool:
	var all: Dictionary = manifest["files"]
	var paths: Array = all.keys()
	paths.shuffle()
	var some: Dictionary = {}
	for path: String in paths.slice(0, SAMPLE):
		some[path] = all[path]
	manifest["files"] = some
	if not await updater.call(&"install", manifest):
		return false
	updates.call(&"_mount")
	return updates.get(&"built") == int(manifest["built"])
