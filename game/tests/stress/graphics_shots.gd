extends SceneTree
## Capturas de las mejoras gráficas (cámara estable, cristal, magia tapada por el valle, niebla).
## Necesita ventana:
## xvfb-run godot --path game --resolution 1280x720 --script res://tests/stress/graphics_shots.gd \
##   -- --autoplay --no-cast --out=/tmp/shots [--shot=nombre] [demás opciones del modo demo]
## Cada vista: posición, giro, hora del día y, si lleva `magic`, un halo HD detrás de algo.
## Guarda <out>/<nombre>.png a la resolución de la ventana.

const SHOTS: Array[Dictionary] = [
	# Halo de magia detrás de la casucha: antes se veía por encima de la pared.
	{
		"name": "magia_tras_casucha",
		"pos": Vector3(0.0, 0.2, 96.0),
		"yaw": 180.0,
		"pitch": 2.0,
		"time": 0.42,
		"magic": Vector3(0.0, 2.2, 115.0),
	},
	# Halo que estalla a ras de suelo: el borde inferior se funde con la hierba.
	{
		"name": "magia_en_el_suelo",
		"pos": Vector3(6.0, 0.2, 78.0),
		"yaw": 0.0,
		"pitch": -8.0,
		"time": 0.42,
		"magic": Vector3(6.0, 0.4, 68.0),
	},
	{
		"name": "cristal_dia",
		"pos": Vector3(-8.0, 0.2, 100.0),
		"yaw": 4.0,
		"pitch": 16.0,
		"time": 0.42
	},
	{
		"name": "cristal_cerca",
		"pos": Vector3(37.5, 0.2, 77.5),
		"yaw": 28.0,
		"pitch": 12.0,
		"time": 0.4
	},
	{
		"name": "pie_del_cristal",
		"pos": Vector3(-72.5, 0.2, 72.5),
		"yaw": 45.0,
		"pitch": -10.0,
		"time": 0.36
	},
	# Con el sol justo detrás del cristal: rayos de luz por sus bordes.
	{
		"name": "amanecer",
		"pos": Vector3(-70.0, 0.2, -72.5),
		"yaw": -136.0,
		"pitch": 22.0,
		"time": 0.27
	},
	{
		"name": "atardecer",
		"pos": Vector3(82.5, 0.2, 87.5),
		"yaw": 43.0,
		"pitch": 14.0,
		"time": 0.735
	},
	{"name": "valle", "pos": Vector3(-37.5, 0.2, 50.0), "yaw": 60.0, "pitch": -5.0, "time": 0.42},
]


func _initialize() -> void:
	_run()


func _arg(prefix: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback


func _run() -> void:
	var out: String = _arg("--out=", "/tmp/shots")
	var only: String = _arg("--shot=", "")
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
	var glow: MeshInstance3D = HdFx.quad(preload("res://fx/hd/hd_glow.gdshader"), 7.0, 10)
	var gm: ShaderMaterial = glow.material_override
	gm.set_shader_parameter(&"color", Color(1.0, 0.45, 0.9))
	gm.set_shader_parameter(&"intensity", 2.5)
	gm.set_shader_parameter(&"cover", 0.8)
	gm.set_shader_parameter(&"rays", 0.6)
	world.add_child(glow)
	for v: Dictionary in SHOTS:
		var shot_name: String = v["name"]
		if only != "" and only != shot_name:
			continue
		var p: Vector3 = v["pos"]
		p.y = Valley.ground_height(p.x, p.z) + 0.2
		player.global_position = p
		player.rotation.y = deg_to_rad(VariantCast.to_float(v["yaw"]))
		head.rotation.x = deg_to_rad(VariantCast.to_float(v["pitch"]))
		day.set(&"time_of_day", VariantCast.to_float(v["time"]))
		day.call(&"_apply")
		glow.visible = v.has("magic")
		if glow.visible:
			glow.global_position = v["magic"]
		for i: int in 45:
			await process_frame
		var img: Image = root.get_texture().get_image()
		img.save_png(out.path_join(shot_name + ".png"))
		print("shot ", shot_name)
	quit()
