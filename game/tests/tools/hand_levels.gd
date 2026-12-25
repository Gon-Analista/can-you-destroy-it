extends SceneTree
## Tabla de cómo se ve cada elemento en la mano según su nivel (una fila por elemento, una columna
## por nivel), sin el valle: para ver que el color no cambia y que cada mejora se nota.
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 12
##   --script res://tests/tools/hand_levels.gd -- --autoplay --out=/tmp/niveles.png
##   [--only=spark,frost] [--levels=1,5,15] [--spells=fireball,ice_lance] (combinados) [--night]

const ELEMENTS: Array[String] = ["spark", "frost", "bolt", "wind", "earth", "arcane"]
const LEVELS: Array[String] = ["1", "3", "5", "7", "9", "11", "13", "15"]
## Trozo de la pantalla de 1280x720 que se guarda: la mano izquierda, o el centro con un combinado.
const HAND := Rect2i(130, 230, 420, 420)
const CENTER := Rect2i(430, 220, 420, 420)
const FRAMES: int = 12


func _initialize() -> void:
	_run()


func _arg(name: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _run() -> void:
	await process_frame
	root.get_node(^"Settings").set(&"hand_style", 1)
	var back := CanvasLayer.new()
	back.layer = -5
	root.add_child(back)
	var sky := TextureRect.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	var hands: Node = (load("res://player/hands.gd") as GDScript).new()
	world.add_child(hands)
	var spark: ElementDef = load("res://data/elements/spark.tres")
	var fireball: SpellRecipe = load("res://data/spells/recipe_fireball.tres")
	# Los hechizos se dibujan en su capa, como en el juego.
	var magic := CanvasLayer.new()
	magic.layer = 1
	root.add_child(magic)
	var layer: Control = (load("res://fx/hd/magic_layer.gd") as GDScript).new()
	magic.add_child(layer)
	layer.call(&"bind", cam)
	hands.call(&"attach_camera", cam, spark.hand_visual, fireball.visual)
	if OS.get_cmdline_user_args().has("--night"):
		sky.modulate = Color(0.25, 0.28, 0.45)
		hands.call(&"set_night", 1.0)
	var spells: PackedStringArray = _arg("spells", "").split(",", false)
	var rows: PackedStringArray = spells
	if spells.is_empty():
		rows = _arg("only", ",".join(ELEMENTS)).split(",")
	var levels: PackedStringArray = _arg("levels", ",".join(LEVELS)).split(",")
	var cut: Rect2i = HAND if spells.is_empty() else CENTER
	var sheet := Image.create(
		cut.size.x * levels.size(), cut.size.y * rows.size(), false, Image.FORMAT_RGB8
	)
	for y: int in rows.size():
		for x: int in levels.size():
			var level: int = int(levels[x])
			if spells.is_empty():
				var el: ElementDef = load("res://data/elements/%s.tres" % rows[y])
				el.ensure_levels()
				hands.call(&"set_flame_visual", el.tiers[level - 1].visual, level)
			else:
				var recipe: SpellRecipe = load("res://data/spells/recipe_%s.tres" % rows[y])
				hands.call(&"begin_combine", recipe.visual, level)
			for i: int in FRAMES:
				hands.set(&"combine_charge", minf(1.0, float(i) / 8.0))
				await process_frame
			var shot: Image = root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, cut, Vector2i(x * cut.size.x, y * cut.size.y))
	sheet.save_png(_arg("out", "/tmp/niveles.png"))
	quit(0)
