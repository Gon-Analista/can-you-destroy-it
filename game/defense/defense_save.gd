class_name DefenseSave
extends RefCounted
## La partida del modo de defensa en su propio archivo, aparte de la del cristal: JSON con versión y
## escritura atómica, como `SaveSystem`. Mientras se defiende el castillo, `begin` pone en
## `GameState` otra `Progression` (y otro legado) y manda aquí los guardados; `end` lo devuelve
## todo a su sitio. Así la partida del cristal ni se lee ni se escribe.

const VERSION: int = 1
const CONFIG: DefenseConfig = preload("res://data/defense/defense_config.tres")
## Mejoras del Grimorio que aquí no pintan nada (son del cristal, la bolsa o el Pilón).
const BANNED: Array[StringName] = [
	&"bag",
	&"purity",
	&"pylon_resonance",
	&"telekinesis",
	&"gears",
	&"direct_send",
	&"vortex",
	&"facet_break",
	&"crystal_impulse",
	&"familiar",
	&"familiar_wings",
	&"familiar_caster",
	&"core_eye",
	&"heart_fracture",
	&"grand_convergence",
	&"heart_seer",
]
## Con lo que se empieza: una Chispa que ya hace daño, volar (un rato: la carga se mejora) y las dos
## primeras combinaciones. A una partida empezada antes se le da lo que le falte.
const GIFTS: Dictionary[StringName, int] = {
	&"spark_power": 2, &"double_jump": 1, &"levitation": 2, &"free_flight": 1
}
const KNOWN_RECIPES: Array[StringName] = [&"fireball", &"thermal_shock"]

## La partida en marcha (null fuera del modo) y lo que se guarda mientras es de día: la foto del
## amanecer, porque un día a medias se juega entero otra vez.
static var run: DefenseRun
## Dónde se guarda (las pruebas usan otro sitio).
static var path: String = "user://defense.json"
static var _persist: bool = true
static var _dawn: Dictionary = {}
static var _main_progression: Progression
static var _main_legacy: Legacy


static func has_save() -> bool:
	return FileAccess.file_exists(path)


## Empieza (o sigue) la partida de defensa: `GameState` pasa a ser el del castillo.
static func begin(fresh: bool, persist: bool = true) -> DefenseRun:
	if run == null:
		_main_progression = GameState.progression
		_main_legacy = GameState.legacy
	run = DefenseRun.new(CONFIG)
	_dawn = {}
	_persist = persist
	GameState.legacy = Legacy.new()
	GameState.progression = new_progression()
	if persist and not fresh:
		_load()
	SaveSystem.redirect = save
	sync_progress()
	return run


static func end() -> void:
	if run == null:
		return
	SaveSystem.redirect = Callable()
	GameState.progression = _main_progression
	GameState.legacy = _main_legacy
	run = null
	_main_progression = null
	_main_legacy = null
	GameState.emit_all()


static func new_progression() -> Progression:
	var p := Progression.new(GameState.BALANCE.total_essence)
	p.hut_door_open = true
	p.tutorial_step = Tutorial.Step.DONE
	p.mana = CONFIG.start_mana
	_give(p)
	for id: StringName in KNOWN_RECIPES:
		p.discover_recipe(id)
	for id: StringName in BANNED:
		p.banned[id] = true
	return p


static func _give(p: Progression) -> void:
	for id: StringName in GIFTS:
		p.upgrade_levels[id] = maxi(p.get_level(id), GIFTS[id])


## Las estrellas que piden Pilón o cristal destruido se abren con los días: el mismo camino, contado
## en noches.
static func sync_progress() -> void:
	var p: Progression = GameState.progression
	var k: float = clampf(float(run.day - 1) / float(CONFIG.last_day), 0.0, 1.0)
	p.pylon_progress = roundi(float(p.total_essence) * k)
	p.essence = roundi(float(p.total_essence) * (1.0 - 0.8 * k * k))


## Al amanecer: desde aquí hasta la noche se guarda esto.
static func mark_dawn() -> void:
	_dawn = _snapshot()
	save()


static func mark_night() -> void:
	_dawn = {}
	save()


static func save() -> bool:
	if run == null or not _persist or not SaveSystem.enabled:
		return false
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_error("No se pudo escribir la defensa: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(_dawn if not _dawn.is_empty() else _snapshot()))
	file.close()
	var err: Error = DirAccess.rename_absolute(
		ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)
	)
	if err != OK:
		push_error("No se pudo reemplazar la defensa: %s" % error_string(err))
	return err == OK


static func _snapshot() -> Dictionary:
	return {
		"version": VERSION,
		"run": run.to_dict(),
		"progression": GameState.progression.to_dict(),
	}


static func _load() -> void:
	if not has_save():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("Partida de defensa corrupta; se empieza de cero.")
		return
	var data: Dictionary = parsed
	var saved_run: Dictionary = data.get("run", {})
	run.load_dict(saved_run)
	var saved: Dictionary = data.get("progression", {})
	GameState.progression.load_dict(saved)
	_give(GameState.progression)


## El día por el que va la partida guardada (para el botón del título), o 0 si no hay.
static func saved_day() -> int:
	if not has_save():
		return 0
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return 0
	var file: Dictionary = parsed
	var saved_run: Dictionary = file.get("run", {})
	return maxi(1, VariantCast.to_int(saved_run.get("day", 1)))
