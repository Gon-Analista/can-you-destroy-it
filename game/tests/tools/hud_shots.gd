extends SceneTree
## Capturas del HUD en partida: al empezar, con hechizos recargando, con todo aprendido, juntando
## las manos, sin Reserva y de lejos (iconos de las estaciones).
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 30 --script
##   res://tests/tools/hud_shots.gd -- --autoplay --no-cast --out=/tmp/hud [--only=inicio,todo]
##   [--lang es] [--flat]
## `--flat`: sin dibujar el valle (sólo el HUD y las manos), mucho más rápido.

const OUT_DEFAULT: String = "/tmp/hud"

var _main: Node
var _caster: Node
var _out: String
var _only: PackedStringArray = []


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	_out = _arg("out", OUT_DEFAULT)
	_only = _arg("only", "").split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var state: Node = root.get_node(^"GameState")
	state.call(&"reset")
	root.get_node(^"Settings").set(&"fog_quality", 0)
	root.get_node(^"Settings").set(&"world_detail", 0)
	_main = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	# Sin dibujar mientras se apaga el calentamiento de los hechizos: con lavapipe tarda minutos.
	for i: int in 260:
		RenderingServer.render_loop_enabled = i < 1
		await process_frame
	print("cargado (%.0f s)" % (Time.get_ticks_msec() / 1000.0))
	if OS.get_cmdline_user_args().has("--flat"):
		var view: SubViewport = _main.get_node(^"WorldView/WorldViewport")
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	get_first_node_in_group(&"day_night").set(&"day_length_sec", 1.0e9)
	_caster = _main.get_node(^"WorldView/WorldViewport/Player").call(&"get_caster")
	var prog: Progression = state.get(&"progression")
	var glutton: Node3D = get_first_node_in_group(&"crystal_glutton")
	var sanctum: Node3D = get_first_node_in_group(&"sanctum")
	var g: Vector3 = glutton.global_position

	# Al empezar: una chispa por mano y unas astillas en la bolsa.
	_stand(Vector3(-6.0, 0.0, 104.0), Vector3(-6.0, 10.0, 0.0))
	for i: int in 4:
		prog.collect_shard(&"splinter")
	await _frames(100)
	await _shot("inicio")
	_caster.call(&"try_cast", 0)
	await _frames(9)
	_caster.call(&"try_cast", 1)
	await _frames(6)
	await _shot("inicio_recarga")
	await _frames(24)
	await _shot("inicio_listo")

	# Estaciones: cerca y lejos.
	for d: float in [14.0, 24.0, 45.0, 80.0]:
		var dir: Vector3 = (g * Vector3(1, 0, 1)).normalized()
		_stand(g + dir * d, g + Vector3.UP * 3.0)
		await _frames(20)
		await _shot("estaciones_%dm" % roundi(d))
	_stand(sanctum.global_position + Vector3(0.0, 0.0, 14.0), sanctum.global_position)
	await _frames(20)
	await _shot("santuario_14m")

	# Todo aprendido.
	for id: String in [
		"awaken_frost",
		"awaken_bolt",
		"awaken_wind",
		"awaken_earth",
		"awaken_arcane",
		"staff",
		"art_solar_forge",
		"art_frost_dragon",
		"art_constellation",
		"art_dimensional_cut",
		"art_stone_titan",
		"art_hurricane_eye"
	]:
		prog.upgrade_levels[StringName(id)] = 1
	var hands: Array = _caster.get(&"hand_element")
	hands[0] = 1
	hands[1] = 4
	for i: int in 9:
		prog.collect_shard(&"boulder")
	_stand(Vector3(-6.0, 0.0, 104.0), Vector3(-6.0, 10.0, 0.0))
	await _frames(100)
	await _shot("todo")
	var arts: Node = _caster.get(&"arts")
	var cd: PackedFloat32Array = arts.get(&"_cooldown")
	cd[0] = 24.0
	cd[1] = 6.4
	arts.set(&"_cooldown", cd)
	_caster.call(&"try_cast", 1)
	await _frames(12)
	await _shot("todo_recarga")
	root.get_node(^"Events").emit_signal(&"cast_denied", &"cast_right")
	root.get_node(^"Events").emit_signal(&"cast_denied", &"art_solar")
	await _frames(3)
	await _shot("todo_denegado")
	await _frames(90)
	_caster.call(&"try_begin_combine")
	await _frames(20)
	await _shot("todo_combinar")
	await _frames(20)
	_caster.call(&"try_release_combine")
	await _frames(45)
	await _shot("todo_combinado_recarga")
	(state.get(&"reserve") as Object).set(&"value", 1.0)
	await _frames(70)
	(state.get(&"reserve") as Object).set(&"value", 1.0)
	await _frames(1)
	await _shot("sin_reserva")
	quit(0)


func _stand(at: Vector3, look: Vector3) -> void:
	at.y = Valley.ground_height(at.x, at.z) + 0.2
	_main.call(&"debug_teleport", at, look)


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


## Sólo se dibuja lo que se va a guardar: con lavapipe cada fotograma cuesta.
func _shot(name: String) -> void:
	if not _only.is_empty() and not _only.has(name):
		return
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	RenderingServer.render_loop_enabled = false
	print("%s (%.0f s)" % [name, Time.get_ticks_msec() / 1000.0])
