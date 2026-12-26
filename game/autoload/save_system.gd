extends Node
## Guardado en JSON con versión y escritura atómica. Autoguardado periódico.

const SAVE_PATH: String = "user://save.json"
const TMP_PATH: String = "user://save.json.tmp"
const SAVE_VERSION: int = 2

## En el modo demo (`-- --autoplay`) no se toca la partida guardada: las capturas empiezan de
## cero y sus trucos (--mana, --bag) no ensucian la partida del jugador.
var enabled: bool = not OS.get_cmdline_user_args().has("--autoplay")

## Con otra partida en marcha (el modo de defensa del castillo), quién guarda en lugar de ésta: la
## del cristal no se toca. Vacío = lo de siempre.
var redirect := Callable()

var _autosave: Timer


func _ready() -> void:
	# Una Lágrima del Núcleo es rara: se guarda en cuanto se recoge (save_game no hace nada si el
	# guardado está apagado).
	Events.tear_collected.connect(_on_tear_collected)
	if not enabled:
		return
	load_game()
	_autosave = Timer.new()
	_autosave.wait_time = GameState.BALANCE.autosave_interval_sec
	_autosave.autostart = true
	_autosave.timeout.connect(save_game)
	add_child(_autosave)
	Events.upgrade_bought.connect(func(_id: StringName, _lvl: int) -> void: save_game())
	Events.recipe_discovered.connect(func(_r: SpellRecipe) -> void: save_game())
	Events.rank_changed.connect(func(_r: int, _p: int) -> void: save_game())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func _on_tear_collected(_at: Vector3) -> void:
	save_game()


func save_game() -> bool:
	if redirect.is_valid():
		return redirect.call()
	if not enabled:
		return false
	# El cristal excavado va en su propio archivo binario (sólo si ha cambiado).
	var crystal: Node = get_tree().get_first_node_in_group(&"mother_crystal")
	if crystal:
		crystal.call("save_state")
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"progression": GameState.progression.to_dict(),
		"legacy": GameState.legacy.to_dict(),
	}
	var file: FileAccess = FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("No se pudo escribir el guardado: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(payload))
	file.close()
	var err: Error = DirAccess.rename_absolute(
		ProjectSettings.globalize_path(TMP_PATH), ProjectSettings.globalize_path(SAVE_PATH)
	)
	if err != OK:
		push_error("No se pudo reemplazar el guardado: %s" % error_string(err))
		return false
	return true


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not parsed is Dictionary:
		push_warning("Guardado corrupto; se empieza partida nueva.")
		return
	var data: Dictionary = parsed
	var saved: Dictionary = data.get("progression", {})
	GameState.progression.load_dict(saved)
	if VariantCast.to_int(data.get("version", 1)) < 2:
		GameState.return_early_direct_send()
	var legacy: Variant = data.get("legacy", {})
	if legacy is Dictionary:
		GameState.legacy.load_dict(legacy)
	GameState.emit_all()
