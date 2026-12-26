extends SceneTree
## Los de la horda de cerca y sin montar el juego (tarda segundos), para mirar los modelos.
## xvfb-run godot --path game --fixed-fps 30 --script res://tests/tools/horde_lab.gd --
##   --only=grumo,trol --out=/tmp/horda [--clips=walk,attack] [--frames=6] [--turn=25]
##   [--film] [--family] [--night]
## Por especie, una tira con cada animación: `frames` momentos repartidos por la vuelta.
## `--film`: en su lugar, todos los fotogramas de cada animación (dos vueltas si se repite).
## `--family`: las diez juntas, a su tamaño de juego.

const BG := Color("#8fa6b8")

var _out: String
var _cam: Camera3D
var _mat: ShaderMaterial


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	await process_frame
	_out = _arg("out", "/tmp/horda")
	DirAccess.make_dir_recursive_absolute(_out)
	_stage(OS.get_cmdline_user_args().has("--night"))
	var cfg: Resource = load("res://data/defense/defense_config.tres")
	var only: PackedStringArray = _arg("only", "").split(",", false)
	var foes: Array = cfg.get(&"foes")
	if OS.get_cmdline_user_args().has("--family"):
		await _family(foes)
		quit()
		return
	for f: Resource in foes:
		var id: String = f.get(&"id")
		if only.is_empty() or only.has(id):
			await _sheet(f)
	quit()


func _stage(night: bool) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#26305a") if night else BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#6f7fc8") if night else Color("#b9cbe6")
	env.ambient_light_energy = 0.5 if night else 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 38.0, 0.0)
	sun.light_energy = 0.7 if night else 2.1
	sun.light_color = Color("#a9b8ff") if night else Color("#fff0d8")
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 80.0)
	floor_mi.mesh = plane
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#5f7f52")
	floor_mi.material_override = fm
	root.add_child(floor_mi)
	_cam = Camera3D.new()
	root.add_child(_cam)
	_cam.current = true
	root.mesh_lod_threshold = float(_arg("lod", "1"))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://defense/foe_toon.gdshader")
	_mat.set_shader_parameter("self_light", 0.3)


func _body(foe: Resource) -> Node3D:
	var b: Node3D = (load("res://defense/foe_body.gd") as GDScript).new()
	root.add_child(b)
	b.call(&"setup", foe.get(&"critter"), _mat)
	return b


func _frame_on(at: Vector3, high: float, wide: float) -> void:
	_cam.fov = 28.0
	var s: Vector2 = root.get_visible_rect().size
	var need: float = maxf(high, wide * s.y / s.x)
	var d: float = need * 0.5 / tan(deg_to_rad(14.0)) * 1.12
	_cam.position = at + Vector3(0.0, high * 0.5 + d * 0.16, d)
	_cam.look_at(at + Vector3.UP * high * 0.46)


func _sheet(foe: Resource) -> void:
	var id: String = foe.get(&"id")
	var n: int = int(_arg("frames", "6"))
	var film: bool = OS.get_cmdline_user_args().has("--film")
	var turn: float = float(_arg("turn", "28"))
	var clips: PackedStringArray = _arg("clips", "walk,idle,attack,claw,roar,stun").split(",")
	var bodies: Array[Node3D] = []
	for i: int in 1 if film else n:
		bodies.append(_body(foe))
	var skin: MeshInstance3D = bodies[0].call(&"body_mesh")
	var box: AABB = skin.mesh.get_aabb()
	var gap: float = maxf(box.size.x, box.size.z) * 1.02
	for i: int in bodies.size():
		bodies[i].position.x = (float(i) - (bodies.size() - 1) * 0.5) * gap
		bodies[i].rotation.y = PI + deg_to_rad(turn)
	_frame_on(Vector3.ZERO, box.end.y * 1.25, gap * bodies.size())
	for clip: String in clips:
		if not bodies[0].call(&"has", StringName(clip)):
			continue
		if film:
			await _film(bodies[0], id, clip)
			continue
		for i: int in n:
			bodies[i].call(&"act", StringName(clip), 0.0, true)
			var k: float = float(i) / float(n)
			bodies[i].call(&"tick", 1.0, k)
			bodies[i].call(
				&"mouth", maxf(0.0, sin(k * PI)) if clip in ["roar", "attack", "claw"] else 0.0
			)
		await _shot("%s/%s_%s.png" % [_out, id, clip])
	for b: Node3D in bodies:
		b.queue_free()


func _film(b: Node3D, id: String, clip: String) -> void:
	DirAccess.make_dir_recursive_absolute("%s/%s_%s" % [_out, id, clip])
	b.call(&"act", StringName(clip), 0.0, true)
	var anim: AnimationPlayer = b.get(&"_anim")
	var sec: float = anim.get_animation(clip).length
	var total: int = roundi(sec * 30.0) * (2 if clip in ["walk", "idle", "stun"] else 1)
	for i: int in total:
		b.call(&"tick", 1.0 / 30.0, 1.0 / 30.0 / sec)
		await _shot("%s/%s_%s/%03d.png" % [_out, id, clip, i], 1)


func _family(foes: Array) -> void:
	var x: float = 0.0
	var all: Array[Node3D] = []
	for f: Resource in foes:
		var b: Node3D = _body(f)
		var size: float = f.get(&"scale")
		b.scale = Vector3.ONE * size
		var skin: MeshInstance3D = b.call(&"body_mesh")
		var w: float = skin.mesh.get_aabb().size.x * size
		b.position.x = x + w * 0.5
		x += w + 0.35
		b.rotation.y = PI + deg_to_rad(18.0)
		b.call(&"act", &"idle", 0.0)
		b.call(&"tick", 1.0, 0.2)
		all.append(b)
	for b: Node3D in all:
		b.position.x -= x * 0.5
	_frame_on(Vector3.ZERO, 6.5, x)
	await _shot(_out + "/familia.png")


func _shot(path: String, wait: int = 3) -> void:
	for i: int in wait:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
