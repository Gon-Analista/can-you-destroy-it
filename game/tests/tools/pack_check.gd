extends SceneTree
## Comprueba el juego ya empaquetado, que es el que tienen los jugadores: al exportar, los recursos
## se convierten y pueden perder datos que en el proyecto están. Dos pasadas del mismo script:
##   godot --headless --path game --script res://tests/tools/pack_check.gd -- --save=/tmp/datos.json
##   godot --headless --fixed-fps 60 --main-pack juego.zip --script <ruta>/pack_check.gd \
##       -- --compare=/tmp/datos.json
## La primera apunta lo que vale cada dato del proyecto; la segunda lo compara con el del paquete y
## juega la primera noche del castillo: el mago llega andando a la torre por la escalera y por el
## adarve, levanta la torreta con F, duerme y empieza el día 1.

const FREE_MOUSE: String = "res://ui/free_mouse.gd"
const DEFENSE: String = "res://defense/defense.tscn"
const PLOT: int = 2
const WALK_SEC: float = 14.0
const DAWN_SEC: int = 60

var _ok: bool = true
var _game: Node
var _player: CharacterBody3D
var _layout: GDScript


func _initialize() -> void:
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):
			var values: Dictionary = {}
			for path: String in _data_files("res://"):
				values[path] = _values(path)
			var out: FileAccess = FileAccess.open(arg.trim_prefix("--save="), FileAccess.WRITE)
			out.store_string(JSON.stringify(values))
			out.close()
			print("pack_check: ", values.size(), " ficheros de datos apuntados")
			quit(0 if values.size() > 0 else 1)
			return
		if arg.begins_with("--compare="):
			_compare(arg.trim_prefix("--compare="))
			await _first_night()
			print("pack_check: ", "OK" if _ok else "FALLO")
			quit(0 if _ok else 1)
			return
	print("pack_check: falta --save= o --compare=")
	quit(1)


func _check(cond: bool, what: String) -> void:
	if cond:
		return
	_ok = false
	print("  FALLO: ", what)


# --- Datos ----------------------------------------------------------------------------------


func _data_files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".tres"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		# Las pruebas no viajan en el paquete.
		if d == "tests" or d.begins_with("."):
			continue
		out.append_array(_data_files(dir.path_join(d)))
	return out


func _values(path: String) -> Dictionary:
	var res: Resource = load(path)
	var out: Dictionary = {}
	if res == null:
		return out
	var wanted: int = PROPERTY_USAGE_SCRIPT_VARIABLE | PROPERTY_USAGE_STORAGE
	for p: Dictionary in res.get_property_list():
		if int(p["usage"]) & wanted == wanted:
			out[p["name"]] = _text(res.get(p["name"]))
	return out


## Un recurso suelto se compara por su ruta; los que van dentro de otro, sólo por su clase.
func _text(v: Variant) -> String:
	if v is Resource:
		var r: Resource = v
		return r.get_class() if r.resource_path.contains("::") else r.resource_path
	if v is Array:
		var parts := PackedStringArray()
		for item: Variant in v as Array:
			parts.append(_text(item))
		return "[%s]" % ", ".join(parts)
	return var_to_str(v)


func _compare(path: String) -> void:
	var wanted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(not wanted.is_empty(), "hay datos con los que comparar")
	for file: String in wanted:
		var here: Dictionary = _values(file)
		var there: Dictionary = wanted[file]
		for key: String in there:
			var got: String = here.get(key, "(no está)")
			_check(
				got == there[key],
				"%s: %s vale %s y debería valer %s" % [file, key, got.left(60), there[key].left(60)]
			)
	print("  ", wanted.size(), " ficheros de datos comparados")


# --- La primera noche -----------------------------------------------------------------------


func _first_night() -> void:
	_layout = load("res://defense/fort_layout.gd")
	for route: Array in _routes():
		await _open()
		await _walk(route)
		await _close()
	await _open()
	await _sleep()
	await _close()


func _open() -> void:
	_game = (load(DEFENSE) as PackedScene).instantiate()
	_game.set(&"fresh", true)
	root.add_child(_game)
	await create_timer(1.0).timeout
	_player = _game.get(&"_player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	load(FREE_MOUSE).set(&"active", true)


func _close() -> void:
	load(FREE_MOUSE).set(&"active", false)
	_game.queue_free()
	for i: int in 3:
		await process_frame


## Los caminos hasta la torre señalada: nombre, dónde se sale y por dónde se pasa.
func _routes() -> Array[Array]:
	var y: float = _layout.WALK_Y
	var tower: Vector3 = _layout.tower_foot(PLOT)
	var hall := Vector3(0.0, 0.2, 10.0)
	var stair: float = _layout.STAIR_Z
	var foot := Vector3(_layout.STAIR_X + _layout.STAIR_RUN * 0.5 + 1.2, 0.0, stair)
	var top := Vector3(_layout.STAIR_X - _layout.STAIR_RUN * 0.5 + 1.1, y, stair)
	var walk := Vector3(top.x, y, _layout.WALL_Z)
	return [
		["por la escalera", _layout.WAKE, hall, Vector3(foot.x, 0.0, 14.0), foot, top, walk, tower],
		["por la muralla", Vector3(-3.0, y + 0.2, _layout.WALL_Z), tower],
	]


func _walk(route: Array) -> void:
	var run: Object = _game.get(&"run")
	var sites: Node = _game.get(&"sites")
	_player.global_position = route[1]
	_player.velocity = Vector3.ZERO
	var at: String = route[0]
	for i: int in range(2, route.size()):
		var left: float = WALK_SEC
		Input.action_press(&"move_forward")
		while left > 0.0 and not _near(route[i], i == route.size() - 1):
			var d: Vector3 = route[i] - _player.global_position
			_player.rotation.y = atan2(-d.x, -d.z)
			await physics_frame
			left -= 1.0 / 60.0
		Input.action_release(&"move_forward")
		_check(left > 0.0, "%s: se llega al punto %d (%s)" % [at, i - 1, _player.global_position])
	await create_timer(0.4).timeout
	_check(sites.call(&"on_empty_plot"), "%s: al llegar a la torre, se puede construir" % at)
	_check(String(sites.call(&"prompt")).contains("[F]"), "%s: y lo dice" % at)
	var stone: int = run.get(&"stone")
	await _press(KEY_F)
	_check(run.get(&"turret_types")[PLOT] >= 0, "%s: F levanta la torreta" % at)
	_check(int(run.get(&"stone")) < stone, "%s: y cuesta piedra" % at)


## Al último punto basta con llegar a donde sale el cartel de construir, y algo dentro.
func _near(at: Vector3, last: bool) -> bool:
	var d: Vector3 = at - _player.global_position
	var l: float = Vector2(d.x, d.z).length()
	if last:
		return l < 3.4 and _game.get(&"sites").call(&"on_empty_plot")
	return l < 0.6


func _press(key: Key) -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = on
		Input.parse_input_event(e)
		await process_frame
	await process_frame


func _sleep() -> void:
	var run: Object = _game.get(&"run")
	_check(float(_game.get(&"fort").get(&"keep_hp")) > 0.0, "el cristal tiene aguante")
	run.call(&"upgrade_turret", PLOT, 0)
	_game.call(&"sleep")
	await create_timer(1.5).timeout
	var dreams: Array = run.call(&"dream_choices", 3)
	if run.get(&"night") and not dreams.is_empty():
		_game.call(&"_on_dreamt", dreams[0])
	_check(not run.get(&"night"), "al dormir, amanece")
	var left: int = DAWN_SEC
	while left > 0 and int(_game.get(&"horde").call(&"count_alive")) == 0:
		await create_timer(1.0).timeout
		left -= 1
	_check(left > 0, "y llega la horda")
