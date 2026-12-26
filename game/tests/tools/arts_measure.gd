extends SceneTree
## Mide lo que arranca cada Arte de verdad: esencia y fotograma más lento, a varios niveles.
## godot --headless --path game --fixed-fps 30 -s res://tests/tools/arts_measure.gd --
##   [--levels=8,11,15] [--arts=solar_forge,...] [--trim=1.5] [--yaw=0.1]
## `--trim` sustituye al ajuste por nivel del Arte (`trim_by_level`): para buscar el que toca.
## `--yaw` fija hacia dónde mira (si no, al azar): para comparar todas en el mismo sitio.
## Con XDG_DATA_HOME en una carpeta vacía: si no, sigue la partida guardada y mide un cristal
## ya gastado.
## Sin tipos de las Artes: un script de arranque no puede nombrar clases que usan autoloads.

var _arts: Node
var _defs: Array


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(260)
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	player.global_position = Vector3(-6.0, Valley.ground_height(-6.0, 104.0) + 0.2, 104.0)
	player.rotation.y = deg_to_rad(-3.0)
	var head: Node3D = player.get_node(^"Head")
	head.rotation.x = deg_to_rad(9.0)
	var caster: Node = player.call(&"get_caster")
	_arts = caster.get(&"arts")
	var script: Script = _arts.get_script()
	_defs = script.get_script_constant_map()["DEFS"]
	_arts.set(&"free_cast", true)
	var trim: float = float(_arg("trim", "0"))
	if trim > 0.0:
		for d: ArtDef in _defs:
			d.trim_by_level = PackedFloat32Array([trim])
	var progression: Object = root.get_node(^"GameState").get(&"progression")
	for text: String in _arg("levels", "8,11,15").split(","):
		var level: int = int(text)
		caster.call(&"set_debug_level", level)
		for name: String in _arg("arts", _names()).split(","):
			# A un lado cada vez, para no caer en el hoyo del anterior.
			head.rotation.y = float(_arg("yaw", str(randf_range(-0.12, 0.12))))
			await _wait(10)
			var before: int = progression.get(&"essence")
			var worst: float = await _play(StringName(name))
			var got: int = before - VariantCast.to_int(progression.get(&"essence"))
			print("%s nivel %d: esencia %d, peor fotograma %.0f ms" % [name, level, got, worst])
	quit(0)


func _names() -> String:
	var out: PackedStringArray = []
	for d: ArtDef in _defs:
		out.append(d.id)
	return ",".join(out)


func _play(id: StringName) -> float:
	for i: int in _defs.size():
		var def: ArtDef = _defs[i]
		if def.id == id:
			_arts.call(&"try_begin", i)
	var art: Node = _arts.call(&"art", id)
	var pips: Vector2i = art.call(&"pips")
	var total: int = pips.y
	match id:
		&"solar_forge":
			art.call(&"feed", true)
			art.call(&"press", true)
			await _wait(156)
			_arts.call(&"finish")
		&"stone_titan":
			art.call(&"press", 0, true)
			art.call(&"press", 1, true)
			while VariantCast.to_bool(_arts.call(&"is_channeling")):
				await process_frame
		&"hurricane_eye":
			for k: int in 150:
				art.call(&"swirl", Vector2.from_angle(float(k) * 0.4) * 12.0)
				await process_frame
			_arts.call(&"finish")
		&"constellation":
			art.call(&"press", true)
			for k: int in total:
				art.call(&"point", art.call(&"star_uv", k + 1))
				await _wait(3)
		&"dimensional_cut":
			for k: int in total:
				var half := Vector2.from_angle(float(k) * 2.2) * 0.2
				art.call(&"point", Vector2(0.5, 0.4) - half)
				art.call(&"start_cut")
				for j: int in 6:
					art.call(&"point", Vector2(0.5, 0.4) - half + half * float(j + 1) / 3.0)
					await _wait(1)
				art.call(&"end_cut")
			_arts.call(&"finish")
			await _wait(60)
			# Las piezas se calculan en otro hilo y aquí los fotogramas vuelan.
			var falling: Node = art.get_node(^"FallingCrystal")
			var end: int = Time.get_ticks_msec() + 40000
			while Time.get_ticks_msec() < end and VariantCast.to_bool(falling.call(&"is_busy")):
				await process_frame
	return await _wait(330)


## Espera y devuelve el fotograma más lento (ms).
func _wait(frames: int) -> float:
	var worst: float = 0.0
	for i: int in frames:
		var t: int = Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, float(Time.get_ticks_usec() - t) / 1000.0)
	return worst
