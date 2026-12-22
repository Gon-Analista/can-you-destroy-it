extends SceneTree
## Las manos solas sobre un fondo liso, sin el valle: graba deprisa sin GPU. Hace una coreografía
## (los tres lanzamientos, cargar, soltar, chasquido, recoger, subir de nivel) o un clip suelto.
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 30
##   --script res://tests/tools/hands_lab.gd -- --autoplay --out=/tmp/lab [--clip=idle_circle]
##   [--spell=blizzard] [--rank=0..5] [--night]
##   [--back=fondo.png] [--from=0 --to=330] (sólo guarda esos cuadros)

const COOLDOWN: float = 0.75
const LAST: int = 330

var _hands: Node
var _charge: Array[float] = [1.0, 1.0]


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	await process_frame
	var out: String = _arg("out", "/tmp/lab")
	DirAccess.make_dir_recursive_absolute(out)
	root.get_node(^"Settings").set(&"hand_style", 1)
	var progression: Progression = root.get_node(^"GameState").get(&"progression")
	progression.rank = int(_arg("rank", "0"))
	var back := CanvasLayer.new()
	back.layer = -5
	root.add_child(back)
	var sky := TextureRect.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if _arg("back", "") != "":
		sky.texture = ImageTexture.create_from_image(Image.load_from_file(_arg("back", "")))
	else:
		var flat := GradientTexture2D.new()
		flat.gradient = Gradient.new()
		flat.gradient.colors = PackedColorArray([Color("6f93b8"), Color("3c5a4c")])
		flat.fill_to = Vector2(0, 1)
		sky.texture = flat
	back.add_child(sky)
	var world := Node3D.new()
	root.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 70.0
	world.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	cam.environment = env
	# `load` y no el nombre de la clase: los autoloads no existen al compilar un --script.
	_hands = (load("res://player/hands.gd") as GDScript).new()
	world.add_child(_hands)
	var recipe: SpellRecipe = load("res://data/spells/recipe_%s.tres" % _arg("spell", "fireball"))
	var spark: ElementDef = load("res://data/elements/spark.tres")
	_hands.call(&"attach_camera", cam, spark.hand_visual, recipe.visual)
	if OS.get_cmdline_user_args().has("--night"):
		_hands.call(&"set_night", 1.0)
	for i: int in 6:
		await process_frame
	var clip: String = _arg("clip", "")
	var from: int = int(_arg("from", "0"))
	var to: int = int(_arg("to", str(LAST)))
	for k: int in to:
		if clip.is_empty():
			_step(k, recipe)
		elif k == 4:
			for a: Object in _animators():
				a.call(&"_play", StringName(clip), 0.1)
		for side: int in 2:
			_charge[side] = minf(1.0, _charge[side] + 1.0 / 30.0 / COOLDOWN)
		_hands.set(&"charges", PackedFloat32Array(_charge))
		if _hands.call(&"is_combining"):
			var c: float = _hands.get(&"combine_charge")
			var next: float = minf(1.0, c + 1.0 / 60.0)
			_hands.set(&"combine_charge", next)
			if floori(next * 4.0) > floori(c * 4.0):
				_hands.call(&"play_charge_stage", floori(next * 4.0), 4)
		await process_frame
		if k >= from:
			root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [out, k], 0.93)
	quit(0)


func _step(k: int, recipe: SpellRecipe) -> void:
	match k:
		20, 60, 100:
			_cast(0)
		40, 80:
			_cast(1)
		130:
			_hands.call(&"begin_combine", recipe.visual)
		215:
			_hands.call(&"release_combine", 1.0)
			_charge = [0.0, 0.0]
		245:
			_hands.call(&"play_switch", 0)
		258:
			_hands.call(&"play_switch", 1)
		275:
			_hands.call(&"play_grab")
		290:
			for a: Object in _animators():
				a.call(&"gesture", &"power")


func _cast(side: int) -> void:
	_hands.call(&"play_cast", side)
	_charge[side] = 0.0


func _animators() -> Array:
	var view: Node = _hands.get(&"_view")
	return view.get(&"animators")
