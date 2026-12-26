extends SceneTree
## La descarga de la carpeta de voz (VoicePack): sin red o con otro archivo no deja nada a medias.
## Con `--net`, además baja la publicada de verdad y la descomprime (unos 60 MB).
## godot --headless --path game --script res://tests/smoke/voice_pack_smoke.gd [-- --net]

const ROOT: String = "user://voz_prueba"

var _ok: bool = true
var _pack: GDScript
var _result: Array[bool] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_pack = load("res://voice/voice_pack.gd") as GDScript
	_pack.set(&"root", ROOT)
	var good_url: String = str(_pack.get(&"url"))
	var base: String = ProjectSettings.globalize_path(ROOT)
	var home: String = str(_pack.call(&"_home"))
	DirAccess.make_dir_recursive_absolute(base.path_join("0/vieja"))
	_pack.set(&"url", "http://127.0.0.1:9/voz.zip")
	_check(not await _download(), "sin red, falla y avisa")
	_check(not DirAccess.dir_exists_absolute(base.path_join("0")), "la versión vieja se borra")
	var other: String = base.path_join("voz.zip")
	var packer := ZIPPacker.new()
	packer.open(other)
	packer.start_file("voice_ear.gdextension")
	packer.close()
	var half: String = base.path_join("a_medias")
	_check(not VariantCast.to_bool(_pack.call(&"_unpack", other, half, home)), "otro zip no vale")
	_check(not DirAccess.dir_exists_absolute(home), "y no se usa")
	if OS.get_cmdline_user_args().has("--net"):
		_pack.set(&"url", good_url)
		var start: int = Time.get_ticks_msec()
		# En Windows, como al abrir el juego.
		var start_by: StringName = &"prepare" if OS.get_name() == "Windows" else &"download"
		_check(await _download(start_by), "la publicada baja entera")
		print("  en %.1f s" % (float(Time.get_ticks_msec() - start) / 1000.0))
		for file: String in [
			"voice_ear.gdextension", "modelo-es/am/final.mdl", "modelo-en/am/final.mdl"
		]:
			_check(FileAccess.file_exists(home.path_join(file)), file)
		_check(DirAccess.get_files_at(base).is_empty(), "sin restos")
	_pack.call(&"_remove", base)
	print("voice_pack_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _download(how: StringName = &"download") -> bool:
	var pack: Node = _pack.call(&"shared", self)
	_result.clear()
	pack.connect(&"finished", func(ok: bool) -> void: _result.append(ok), CONNECT_ONE_SHOT)
	if how == &"prepare":
		_pack.call(how, self)
	else:
		pack.call(how)
	while _result.is_empty():
		await process_frame
	return _result[0]


func _check(cond: bool, what: String) -> void:
	print("  ", "ok  " if cond else "MAL ", what)
	_ok = _ok and cond
