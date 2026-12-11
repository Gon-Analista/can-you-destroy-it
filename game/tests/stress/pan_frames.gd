extends SceneTree
## Fotogramas de un giro lento de cámara (para ver si el valle "hierve" al mirar alrededor):
## xvfb-run godot --path game --resolution 1280x720 --script res://tests/stress/pan_frames.gd \
##   -- --autoplay --no-cast --out=/tmp/pan [--no-pixel-snap]
## Gira 0,07° por fotograma (un giro lento de ratón) y guarda 48 PNG.

const FRAMES: int = 48
const STEP_DEG: float = 0.07


func _initialize() -> void:
	_run()


func _run() -> void:
	var out: String = "/tmp/pan"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 200:
		await process_frame
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var head: Node3D = player.get_node(^"Head")
	var world: SubViewport = main.get_node(^"WorldView/WorldViewport")
	var day: Node = world.get_node(^"DayNight")
	day.set_process(false)
	day.set(&"time_of_day", 0.42)
	day.call(&"_apply")
	var p := Vector3(40.0, 0.0, 70.0)
	p.y = Valley.ground_height(p.x, p.z) + 0.2
	player.global_position = p
	player.rotation.y = deg_to_rad(-100.0)
	head.rotation.x = deg_to_rad(-3.0)
	for i: int in 40:
		await process_frame
	for f: int in FRAMES:
		player.rotation.y += deg_to_rad(STEP_DEG)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(out.path_join("f%03d.png" % f))
	quit()
