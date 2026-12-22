extends SceneTree
## Enseña un .glb del mapa sin cargar el juego (para mirar un modelo mientras se hace).
## xvfb-run godot --path game --resolution 1280x720 --script res://tests/tools/model_gallery.gd --
##   --glb=res://world/models/hut.glb --out=/tmp/g --shader=res://world/hut_toon.gdshader
##   --views=x,y,z,ax,ay,az;... (ojo y punto al que mira) [--hide=Roof,Door] [--only=Bed]
##   [--grid=2.0] (en fila, separados eso) [--sun=x,y,z] [--inside] (sin sol y con una luz de fuego)

const SHARD := "res://crystal/shard.gdshader"


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	var out: String = _arg("out", "/tmp/g")
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.global_shader_parameter_set(&"art_style", 1.0)
	RenderingServer.global_shader_parameter_set(&"terrain_calm", 1.0)
	RenderingServer.global_shader_parameter_set(&"world_tint", Color.WHITE)
	var world := Node3D.new()
	root.add_child(world)
	var hide: PackedStringArray = _arg("hide", "").split(",", false)
	var only: PackedStringArray = _arg("only", "").split(",", false)
	var grid: float = float(_arg("grid", "0"))
	var mat := ShaderMaterial.new()
	mat.shader = load(_arg("shader", "res://fx/toon.gdshader")) as Shader
	mat.set_shader_parameter(&"rim", 0.2)
	mat.set_shader_parameter(&"gloss_map", 1.0)
	var scene: PackedScene = load(_arg("glb", "")) as PackedScene
	var inst: Node = scene.instantiate()
	world.add_child(inst)
	var k: int = 0
	for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		mi.visible = (
			not hide.has(String(mi.name)) and (only.is_empty() or only.has(String(mi.name)))
		)
		if not mi.visible:
			continue
		mi.material_override = mat
		if grid > 0.0:
			mi.position = Vector3(grid * float(k), 0.0, 0.0)
		k += 1
	if _arg("floor", "1") == "1":
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(400, 400)
		ground.mesh = pm
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color("#2f7a36")
		gm.roughness = 1.0
		ground.material_override = gm
		world.add_child(ground)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#7fa6d8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8fa4d8")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff0d0")
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = float(_arg("shadow", "60"))
	world.add_child(sun)
	var sd: PackedFloat64Array = _arg("sun", "-0.6,-0.8,0.6").split_floats(",")
	sun.look_at_from_position(Vector3.ZERO, Vector3(sd[0], sd[1], sd[2]), Vector3.UP)
	if OS.get_cmdline_user_args().has("--inside"):
		sun.visible = false
		var fire := OmniLight3D.new()
		fire.light_color = Color("#ffb36b")
		fire.light_energy = 1.6
		fire.omni_range = 7.5
		fire.shadow_enabled = true
		fire.position = Vector3(1.3, 0.9, 1.2)
		world.add_child(fire)
	var cam := Camera3D.new()
	cam.fov = float(_arg("fov", "70"))
	cam.far = 2000.0
	world.add_child(cam)
	cam.current = true
	var i: int = 0
	for spec: String in _arg("views", "3,2,-4,0,1,0").split(";"):
		var v: PackedFloat64Array = spec.split_floats(",")
		cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
		for f: int in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/%d.png" % [out, i])
		i += 1
	quit()
