extends SceneTree
## El Tragón y el Pilón solos (sin valle: arranca en segundos), para mirar el modelo, la boca, la
## panza y el tubo sin jugar. Saca una foto por instante de `--at` y, con `--film`, todos los
## fotogramas a 30 fps.
## xvfb-run godot --path game --script res://tests/tools/glutton_lab.gd -- --out=/tmp/tragon
##   [--meal=splinter:8,boulder:1] [--at=0.5,1.2,2] [--view=front|side|back|top] [--film=4]

const VIEWS: Dictionary[String, Array] = {
	"front": [Vector3(13.7, 1.9, -5.4), Vector3(7.3, 2.1, 0.1)],
	"face": [Vector3(12.8, 1.75, -3.2), Vector3(8.5, 2.0, 0.2)],
	"mouth": [Vector3(11.7, 2.45, -2.1), Vector3(9.86, 2.62, -0.68)],
	"lips": [Vector3(12.2, 1.9, -0.5), Vector3(9.86, 2.62, -0.68)],
	"side": [Vector3(9.1, 1.9, -8.2), Vector3(6.5, 2.2, 0.4)],
	"back": [Vector3(4.3, 2.2, 8.0), Vector3(6.9, 1.8, 0.6)],
	"gap": [Vector3(3.4, 2.0, -7.5), Vector3(6.5, 2.0, 0.6)],
}


func _initialize() -> void:
	_run()


func _arg(key: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	var out: String = _arg("out", "/tmp/tragon")
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var world := Node3D.new()
	root.add_child(world)
	_build_stage(world)
	var pylon: Node3D = (load("res://pylon/mana_pylon.gd") as GDScript).new()
	world.add_child(pylon)
	var glutton: Node3D = pylon.call(&"glutton")
	var view: Array = VIEWS[_arg("view", "front")]
	var eye: Vector3 = view[0]
	var aim: Vector3 = view[1]
	# El mago (un punto): el Tragón lo ve y lo sigue con los ojos.
	var wizard := Node3D.new()
	wizard.add_to_group(&"player")
	world.add_child(wizard)
	wizard.global_position = Vector3(eye.x, 0.0, eye.z)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	cam.look_at_from_position(eye, aim)
	cam.make_current()
	var film: float = float(_arg("film", "0"))
	var shots: PackedFloat64Array = []
	for s: String in _arg("at", "0.4,1.3,1.8,2.4,3.2").split(","):
		shots.append(float(s))
	var meal: Array[ShardType] = _meal(_arg("meal", "shard:4,chunk:2,block:1,boulder:1"))
	var t: float = 0.0
	var step: float = 1.0 / 30.0
	var frame: int = 0
	var fed: int = 0
	var length: float = maxf(film, shots[-1] if not shots.is_empty() else 0.0)
	var from: Vector3 = eye + (aim - eye).normalized() * 1.8 + Vector3.DOWN * 0.6
	while t <= length + step:
		await process_frame
		t += step
		# Empieza a comer a los 0,8 s, un cristal cada 0,12 s.
		while fed < meal.size() and t > 0.8 + float(fed) * 0.12:
			glutton.call(&"receive_direct", meal[fed], from)
			fed += 1
		var due: bool = not shots.is_empty() and t >= shots[0]
		if film > 0.0 or due:
			await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			if film > 0.0:
				img.save_jpg("%s/f_%04d.jpg" % [out, frame], 0.92)
				frame += 1
			if due:
				img.save_png("%s/t_%.1f.png" % [out, shots[0]])
				shots.remove_at(0)
	quit()


func _meal(text: String) -> Array[ShardType]:
	var out: Array[ShardType] = []
	for part: String in text.split(",", false):
		var type: ShardType = load("res://data/shards/%s.tres" % part.get_slice(":", 0))
		for i: int in int(part.get_slice(":", 1)):
			out.append(type)
	return out


func _build_stage(world: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#7fa8d8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8fa6e0")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 150.0, 0.0)
	sun.light_energy = 1.7
	sun.light_color = Color("#fff0d0")
	sun.shadow_enabled = true
	world.add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60, 60)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#4c8a4a")
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	ground.material_override = fm
	world.add_child(ground)
