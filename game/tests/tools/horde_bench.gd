extends SceneTree
## Lo que cuesta la horda con 120 a la vez. Sirve para comparar dos versiones del juego.
## Guion (sin ventana, con el modo de defensa entero):
##   godot --headless --path game --script res://tests/tools/horde_bench.gd
## Dibujo (sólo la horda, delante de la cámara de la muralla):
##   xvfb-run godot --path game --script res://tests/tools/horde_bench.gd -- --draw
## [--shot=/tmp/a.png]

const MIX: PackedStringArray = [
	"grumo", "grumo", "carcoma", "carcoma", "sapo", "ariete", "calabomba", "murcigordo", "trol"
]
## Con `--late`: la horda de los últimos días, con las especies nuevas y la mitad con escudo.
const LATE: PackedStringArray = [
	"grumo", "lobo", "carcoma", "chaman", "medusa", "erizo", "golem", "caballero", "trol"
]
const COUNT: int = 120
const FRAMES: int = 240

var _cfg: Resource = load("res://data/defense/defense_config.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	if OS.get_cmdline_user_args().has("--draw"):
		await _draw()
	else:
		await _script()
	quit()


func _send(horde: Node, boss: bool) -> void:
	horde.set(&"day_hp", 1.0e6)
	var late: bool = OS.get_cmdline_user_args().has("--late")
	var mix: PackedStringArray = LATE if late else MIX
	for i: int in COUNT:
		var id: StringName = StringName(mix[i % mix.size()])
		var x: float = float(i % 14) * 4.6 - 30.0
		var z: float = 46.0 + float(i) * 0.5
		var f: Node3D = horde.call(&"send", _cfg.call(&"foe", id), x, z)
		if f:
			if late and i % 2 == 0:
				var ward: Node = f.get(&"ward")
				ward.call(&"wrap", f, &"frost", 3)
	if boss:
		horde.call(&"send", _cfg.call(&"foe", &"dragon"), 0.0, 62.0)


func _script() -> void:
	var game: Node = (load("res://defense/defense.tscn") as PackedScene).instantiate()
	game.set(&"fresh", true)
	root.add_child(game)
	current_scene = game
	for i: int in 120:
		await process_frame
	var horde: Node = game.get(&"horde")
	horde.call(&"clear", false)
	horde.set_process(false)
	_send(horde, false)
	var t0: int = Time.get_ticks_usec()
	for i: int in FRAMES:
		horde.call(&"_process", 1.0 / 60.0)
	print("GUION %.2f ms por fotograma" % (float(Time.get_ticks_usec() - t0) / 1000.0 / FRAMES))


func _draw() -> void:
	var horde: Node = (load("res://defense/horde.gd") as GDScript).new()
	horde.set(&"cfg", _cfg)
	root.add_child(horde)
	horde.set_process(false)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 200.0, 0.0)
	sun.shadow_enabled = true
	sun.light_energy = 2.0
	root.add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("#8fa6b8")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("#b9cbe6")
	root.add_child(we)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300.0, 300.0)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#5f7f52")
	ground.material_override = mat
	root.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 75.0
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 6.7, 24.0), Vector3(0.0, 3.0, 60.0))
	cam.current = true
	for i: int in 4:
		await process_frame
	var kinds: Array[RenderingServer.RenderingInfo] = [
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME,
		RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME,
		RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME,
	]
	var base: Array[int] = []
	for k: RenderingServer.RenderingInfo in kinds:
		base.append(RenderingServer.get_rendering_info(k))
	_send(horde, OS.get_cmdline_user_args().has("--boss"))
	for i: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var got: Array[int] = []
	for i: int in kinds.size():
		got.append(RenderingServer.get_rendering_info(kinds[i]) - base[i])
	print("DIBUJO %d llamadas, %d triángulos, %d objetos" % got)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			root.get_texture().get_image().save_png(a.get_slice("=", 1))
