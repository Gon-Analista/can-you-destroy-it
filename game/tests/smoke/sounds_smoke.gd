extends SceneTree
## Los sonidos no se repiten: cada combinación carga con sus propios sonidos (ninguna comparte los
## círculos, el bucle ni el lanzamiento con otra), las tomas `_b`, `_c`... se descubren solas y no
## sale la misma dos veces seguidas, todos los bucles están importados como bucles y absorber muchos
## fragmentos seguidos no amontona sonidos.
## godot --headless --path game --script res://tests/smoke/sounds_smoke.gd

const DIR: String = "res://audio/sfx/"
const RINGS: int = 5

var _ok: bool = true


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame  # los autoloads existen a partir de aquí
	_check_recipes()
	_check_arts()
	_check_takes()
	_check_files()
	_check_pickups()
	print("SOUNDS ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _check_recipes() -> void:
	var seen: Dictionary[String, StringName] = {}
	var count: int = 0
	for file: String in ResourceLoader.list_directory("res://data/spells/"):
		if not file.begins_with("recipe_"):
			continue
		var r: SpellRecipe = load("res://data/spells/" + file)
		if r.is_reaction:
			continue
		count += 1
		_check(r.charge_ring_sfx.size() == RINGS, "%s: un golpe por círculo" % r.id)
		_check(r.cast_sfx.size() >= 3, "%s: varios lanzamientos" % r.id)
		var own: Array[AudioStream] = [r.combine_sfx, r.charge_full_sfx, r.charge_loop_sfx]
		own.append_array(r.charge_ring_sfx)
		own.append_array(r.cast_sfx)
		own.append_array(r.impact_sfx)
		for s: AudioStream in own:
			if s == null:
				_check(false, "%s: le falta un sonido" % r.id)
				continue
			var path: String = s.resource_path
			_check(not seen.has(path), "%s no lo usa nadie más que %s" % [path.get_file(), r.id])
			seen[path] = r.id
		_check_stages(r)
	_check(count >= 26, "todas las combinaciones (%d)" % count)


## Con pocas etapas se usan los círculos mayores; la última es siempre la potencia completa.
func _check_stages(r: SpellRecipe) -> void:
	var fx: Node = (load("res://player/charge_feedback.gd") as GDScript).new()
	fx.set(&"_recipe", r)
	for total: int in range(1, RINGS + 2):
		var last: AudioStream = null
		for i: int in range(1, total + 1):
			var s: AudioStream = fx.call(&"stage_sound", i, total)
			_check(s != null and s != last, "%s: etapa %d de %d distinta" % [r.id, i, total])
			last = s
		_check(last == r.charge_full_sfx, "%s: %d etapas acaban a plena potencia" % [r.id, total])
	fx.free()


## Cada Arte (Z, X, C, V, T, G) tiene su entrada, y su golpe pesa más que el de cualquier combinación.
func _check_arts() -> void:
	var audio: Node = root.get_node(^"AudioDirector")
	var seen: Array[AudioStream] = []
	for file: String in ResourceLoader.list_directory("res://data/arts/"):
		var d: ArtDef = load("res://data/arts/" + file)
		_check(d.begin_sfx != null and d.begin_sfx not in seen, "%s: entrada propia" % d.id)
		seen.append(d.begin_sfx)
		var hit := SpellHit.new()
		hit.recipe = d.recipe
		hit.fx_scale = 1.0
		var weight: float = audio.call(&"heaviness", hit)
		_check(is_equal_approx(weight, 1.0), "%s: golpe máximo" % d.id)
	_check(seen.size() == 6, "las seis Artes (%d)" % seen.size())


func _check_takes() -> void:
	var step: AudioStream = load(DIR + "sfx_step_grass_01.ogg")
	var takes: Array[AudioStream] = SoundTakes.takes_of(step)
	_check(takes.size() == 3, "la pisada tiene tres tomas (%d)" % takes.size())
	var bag := SoundTakes.of(step) as AudioStreamRandomizer
	_check(bag != null and bag.streams_count == takes.size(), "y la bolsa las lleva todas")
	_check(
		bag.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
		"sin repetir la última"
	)
	_check(SoundTakes.of(step) == bag, "la bolsa se crea una sola vez")
	_check(SoundTakes.of(bag) == bag, "una bolsa se queda como está")
	var lonely: AudioStream = load(DIR + "sfx_reveal_01.ogg")
	_check(SoundTakes.of(lonely) == lonely, "un sonido sin más tomas suena tal cual")
	_check(SoundTakes.pool([step, lonely]).streams_count == 4, "una lista suma todas las tomas")


func _check_files() -> void:
	var loops: int = 0
	for file: String in ResourceLoader.list_directory(DIR):
		var s := load(DIR + file) as AudioStreamOggVorbis
		var looped: bool = file.get_basename().ends_with("_loop")
		loops += int(looped)
		if s == null or s.loop != looped or s.get_length() < 0.05:
			_check(false, "%s: bien importado (bucle: %s)" % [file, looped])
	_check(loops >= 26, "hay un bucle por combinación (%d bucles)" % loops)


## Diez segundos absorbiendo 20 fragmentos por segundo: un murmullo cada vez más bajo.
func _check_pickups() -> void:
	var voice: AudioStreamPlayer = (load("res://crystal/pickup_voice.gd") as GDScript).new()
	root.add_child(voice)
	voice.set_process(false)  # aquí el tiempo lo lleva la prueba
	var type: ShardType = load("res://data/shards/splinter.tres")
	voice.call(&"absorb", type)
	var once: int = voice.get(&"played")
	_check(once == 1, "el primer fragmento suena al momento")
	var first_db: float = voice.volume_db
	for i: int in 200:
		voice.call(&"_process", 0.05)
		voice.call(&"absorb", type)
	var played: int = voice.get(&"played")
	_check(played >= 10 and played <= 25, "200 fragmentos en 10 s: %d sonidos" % played)
	_check(voice.volume_db < first_db - 6.0, "y la racha baja el volumen")
	_check(voice.pitch_scale < 1.1, "ni una astilla suena aguda")
	voice.call(&"_process", 5.0)
	voice.call(&"absorb", type)
	_check(is_equal_approx(voice.volume_db, first_db), "tras una pausa vuelve a empezar")
	voice.free()


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)
		print("FALLO: ", what)
