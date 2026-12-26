extends SceneTree
## Capturas de lo que cruza el cielo (SkyLife), siempre por el mismo sitio.
## xvfb-run godot --path game --script res://tests/tools/sky_life_shots.gd --
##   --autoplay --no-cast --backdrop --no-ambient-critters --out=/tmp/cielo
##   [--only=whale,serpent,...] [--times=0.42,0.0] [--close] [--film=N] (N fotogramas a 10 por s)

## Levitando sobre el claro, con el cristal a la derecha y sin árboles delante.
const FROM := Vector3(-4.0, 16.0, 98.0)
const YAW: float = 84.0
const PITCH: float = 18.0

var _player: Node3D
var _head: Node3D


func _initialize() -> void:
	_run()


func _arg(key: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.trim_prefix("--%s=" % key)
	return def


func _run() -> void:
	var out: String = _arg("out", "/tmp/cielo")
	DirAccess.make_dir_recursive_absolute(out)
	var film: int = _arg("film", "0").to_int()
	var close: bool = OS.get_cmdline_user_args().has("--close")
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 60:
		await process_frame
	await create_timer(4.0).timeout
	_player = main.get_node(^"WorldView/WorldViewport/Player")
	_player.set_physics_process(false)
	_head = _player.get_node(^"Head")
	var day: Node = get_first_node_in_group(&"day_night")
	day.set(&"day_length_sec", 1.0e9)
	var sky: Node = get_first_node_in_group(&"sky_life")
	var names: PackedStringArray = _arg("only", "").split(",", false)
	var look: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(YAW))
	_player.global_position = FROM
	_player.rotation.y = deg_to_rad(YAW)
	_head.rotation.x = deg_to_rad(PITCH)
	for v: Node3D in sky.get_children():
		var def: Resource = v.get(&"def")
		var id: String = str(def.get(&"id"))
		if not names.is_empty() and not names.has(id):
			continue
		for t: String in _arg("times", "0.42,0.0").split(","):
			day.set(&"time_of_day", t.to_float())
			sky.call(&"summon", StringName(id))
			v.set_process(false)
			var span: Vector2 = def.get(&"distance")
			var size: float = VariantCast.to_float(def.get(&"scale"))
			var dist: float = size * 2.4 if close else (span.x + span.y) * 0.5
			var dir: Vector3 = look.rotated(Vector3.UP, deg_to_rad(-78.0))
			var at: Vector3 = _head.global_position + look * dist
			at.y += dist * tan(deg_to_rad(PITCH + 4.0))
			v.call(&"fly", at, dir)
			v.set_process(false)
			v.set(&"_along", -3.0 if close else -VariantCast.to_float(def.get(&"speed")) * 2.0)
			v.set(&"_clock", 8.0)
			for i: int in 5:
				v.call(&"_pose")
				await process_frame
			for k: int in maxi(film, 1):
				if film > 0:
					v.call(&"_process", 1.0 / 10.0)
					await process_frame
					await process_frame
				var path: String = "%s/%s_%s%s.png" % [out, id, t, "_%03d" % k if film > 0 else ""]
				root.get_texture().get_image().save_png(path)
			var with: Vector2i = _cost()
			v.call(&"stop")
			for i: int in 3:
				await process_frame
			var cost: Vector2i = with - _cost()
			print("shot %s %s: +%d draw calls, +%d triángulos" % [id, t, cost.x, cost.y])
	quit(0)


## Draw calls y triángulos del último fotograma.
func _cost() -> Vector2i:
	return Vector2i(
		RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	)
