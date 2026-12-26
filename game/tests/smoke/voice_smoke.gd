extends SceneTree
## Hechizos por voz (VoiceSpells). Sin la carpeta de voz, el juego va igual y la opción no sale.
## Con ella (y grabaciones con el id del hechizo delante: `solar_forge__x.wav`; `no__x.wav`, lo
## que no es un hechizo; `doom__x.wav`, que sólo se entiende), cada una lanza el suyo.
## godot --headless --path game --script res://tests/smoke/voice_smoke.gd -- --wavs=DIR [--lang=en]

var _ok: bool = true
var _progression: Progression
var _reserve: ManaReserve
var _heard: Array[Resource] = []
var _said: PackedStringArray = []
var _understood: String = ""


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 60:
		await process_frame
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var caster: Node = player.call(&"get_caster")
	var voice: Node = caster.get(&"voice")
	var arts: Node = caster.get(&"arts")
	arts.set(&"free_cast", true)
	var states: Dictionary = (voice.get_script() as Script).get_script_constant_map()["State"]
	var settings: Node = root.get_node(^"Settings")
	settings.set(&"locale", _arg("lang", "es"))
	settings.call(&"apply_locale")
	settings.set(&"voice_cast", false)
	settings.emit_signal(&"changed")
	_check(voice.get(&"state") == states["OFF"], "sin encenderla, no escucha")
	settings.set(&"voice_cast", true)
	if str((load("res://voice/voice_pack.gd") as GDScript).call(&"dir")) == "":
		_check(voice.get(&"state") == states["OFF"], "sin carpeta de voz, apagado")
		_check(not VariantCast.to_bool(voice.call(&"is_listening")), "y no escucha")
	else:
		var game: Node = root.get_node(^"GameState")
		_progression = game.get(&"progression")
		_reserve = game.get(&"reserve")
		settings.emit_signal(&"changed")
		var before: Dictionary = _progression.to_dict()
		for el: ElementDef in (caster.get_script() as Script).get_script_constant_map()["ELEMENTS"]:
			_progression.upgrade_levels[el.unlock_upgrade] = 1
		await _with_pack(voice, arts, states)
		_progression.load_dict(before)
		root.get_node(^"SaveSystem").call(&"save_game")
	print("voice_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _arg(name: String, def: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % name):
			return arg.get_slice("=", 1)
	return def


func _with_pack(voice: Node, arts: Node, states: Dictionary) -> void:
	for i: int in 600:
		if voice.get(&"state") != states["LOADING"]:
			break
		await create_timer(0.02).timeout
	# En headless no hay micrófono: el sonido lo pone la prueba.
	_check(voice.get(&"state") != states["OFF"], "el modelo carga")
	voice.set(&"state", states["READY"])
	voice.connect(&"heard", func(spell: Resource, _known: bool) -> void: _heard.append(spell))
	var worker: Object = voice.get(&"_worker")
	voice.connect(&"understood", func(text: String) -> void: _understood = text)
	worker.connect(&"said", func(phrase: String) -> void: _said.append(phrase))
	_check(not VariantCast.to_bool(voice.call(&"is_listening")), "sin jugar no escucha")
	voice.set(&"always_listen", true)
	await process_frame
	var dir: String = _arg("wavs", "")
	for file: String in DirAccess.get_files_at(dir) if dir != "" else PackedStringArray():
		if not file.ends_with(".wav"):
			continue
		var want: String = file.get_slice("__", 0)
		_reserve.fill()
		_understood = ""
		var casts: int = _progression.spells_cast
		var got: Dictionary = await _say(voice, arts, _frames(dir.path_join(file)))
		var spell: Resource = got["spell"]
		var id: String = str(spell.get(&"id")) if spell else ""
		if want == "doom":
			_check(
				not _said.is_empty() and _said[-1] in ["doom", "dum", "dome"], file + ": entendido"
			)
			want = "no"
		_check(
			id == ("" if want.begins_with("no") else want),
			"%s: %s, a %.2f s de callarse" % [file, id, got["delay"]]
		)
		_check(_understood != "", "  se enseña lo entendido: " + _understood)
		# Los combinados se cargan antes de salir.
		for i: int in 300:
			if spell == null or _progression.spells_cast > casts:
				break
			await create_timer(0.02).timeout
		_check(_progression.spells_cast == casts + int(spell != null), "  y se lanza una vez")


## Dice una grabación a tiempo real. Devuelve el hechizo que salió y cuánto después de callarse.
func _say(voice: Node, arts: Node, sound: PackedVector2Array) -> Dictionary:
	var rate: float = AudioServer.get_input_mix_rate()
	var lead: int = int(rate * 0.5)
	var all := PackedVector2Array()
	all.resize(lead)
	all.append_array(sound)
	all.resize(all.size() + int(rate * 1.5))
	# Un micrófono nunca da silencio perfecto.
	for i: int in all.size():
		all[i] += Vector2.ONE * randf_range(-0.004, 0.004)
	_heard.clear()
	var start: int = Time.get_ticks_msec()
	var sent: int = 0
	var out: Dictionary = {"spell": null, "delay": 0.0}
	while sent < all.size():
		await process_frame
		var spent: float = float(Time.get_ticks_msec() - start) / 1000.0
		var until: int = mini(int(spent * rate), all.size())
		voice.call(&"hear", all.slice(sent, until))
		sent = until
		if out["spell"] == null and not _heard.is_empty():
			out["spell"] = _heard[0]
			out["delay"] = spent - float(lead + sound.size()) / rate
			if arts.call(&"is_channeling"):
				arts.call(&"cancel")
	_check(_heard.size() < 2, "  sin repetirse")
	return out


func _frames(path: String) -> PackedVector2Array:
	var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
	var step: float = float(wav.mix_rate) / AudioServer.get_input_mix_rate()
	var out := PackedVector2Array()
	for i: int in int(float(wav.data.size() / 2) / step):
		out.append(Vector2.ONE * float(wav.data.decode_s16(int(i * step) * 2)) / 32768.0)
	return out


func _check(cond: bool, what: String) -> void:
	print("  ", "ok  " if cond else "MAL ", what)
	_ok = _ok and cond
