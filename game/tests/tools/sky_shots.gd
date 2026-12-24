extends SceneTree
## Capturas del cielo del valle: día, atardecer y noche desde varios puntos.
## xvfb-run godot --path game --script res://tests/tools/sky_shots.gd --
##   --autoplay --no-cast --backdrop --out=/tmp/sky --times=0.4,0.74,0.0 --views=valle,arriba
##   [--set=param:valor,...] [--style=0] [--finale=1]
##   [--film=N --film-step=0.5] (N fotogramas por vista, cada uno `film-step` segundos después)

const VIEWS: Dictionary = {
	"cristal": {"pos": Vector3(14.0, 0.2, 128.0), "yaw": 8.0, "pitch": 24.0},
	"castillo": {"pos": Vector3(75.0, 0.2, -50.0), "yaw": -8.0, "pitch": 18.0},
	"valle": {"pos": Vector3(-37.5, 0.2, 50.0), "yaw": 60.0, "pitch": 16.0},
	"poniente": {"pos": Vector3(-70.0, 0.2, 20.0), "yaw": 43.0, "pitch": 14.0},
	"levante": {"pos": Vector3(60.0, 0.2, 60.0), "yaw": -137.0, "pitch": 14.0},
	"luna": {"pos": Vector3(-37.5, 0.2, 60.0), "yaw": 133.0, "pitch": 34.0},
	"arriba": {"pos": Vector3(-6.0, 0.2, 110.0), "yaw": 180.0, "pitch": 62.0},
}


func _initialize() -> void:
	_run()


func _arg(key: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.trim_prefix("--%s=" % key)
	return def


func _run() -> void:
	var out: String = _arg("out", "/tmp/sky")
	DirAccess.make_dir_recursive_absolute(out)
	var film: int = _arg("film", "0").to_int()
	var film_step: float = _arg("film-step", "0.5").to_float()
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i: int in 60:
		await process_frame
	# La pantalla de carga tapa los primeros segundos.
	await create_timer(4.0).timeout
	if _arg("style", "") != "":
		RenderingServer.global_shader_parameter_set(&"art_style", _arg("style", "1").to_float())
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var head: Node3D = player.get_node(^"Head")
	var vp: SubViewport = main.get_node(^"WorldView/WorldViewport")
	var env: Environment = (vp.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	var sky: ShaderMaterial = env.sky.sky_material
	for kv: String in _arg("set", "").split(",", false):
		sky.set_shader_parameter(kv.get_slice(":", 0), kv.get_slice(":", 1).to_float())
	var dn: Node = get_first_node_in_group(&"day_night")
	dn.set(&"day_length_sec", 1.0e9)
	dn.set(&"finale", _arg("finale", "0").to_float())
	for vn: String in _arg("views", "cristal,arriba").split(","):
		var v: Dictionary = VIEWS[vn]
		var p: Vector3 = v["pos"]
		p.y = Valley.ground_height(p.x, p.z) + 0.2
		for t: String in _arg("times", "0.4,0.74,0.0").split(","):
			dn.set(&"time_of_day", t.to_float())
			player.global_position = p
			player.rotation.y = deg_to_rad(VariantCast.to_float(v["yaw"]))
			head.rotation.x = deg_to_rad(VariantCast.to_float(v["pitch"]))
			for i: int in 14:
				await process_frame
			for k: int in maxi(film, 1):
				if film > 0:
					sky.set_shader_parameter(&"time_shift", film_step * k)
					await process_frame
					await process_frame
				var tag: String = "_%03d" % k if film > 0 else ""
				var path: String = "%s/%s_%s%s.png" % [out, vn, t, tag]
				root.get_texture().get_image().save_png(path)
				print("shot ", path)
	quit(0)
