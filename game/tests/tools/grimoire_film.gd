extends SceneTree
## Graba el cielo del Grimorio dentro del juego: Tab, la noche cae, se compra, se gira y se vuelve.
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/f/f.png
## --script res://tests/tools/grimoire_film.gd -- --autoplay --no-cast --lang es

## [fotograma desde que se quita la pantalla de carga, método de Grimoire, argumento].
const CUES: Array[Array] = [
	[14, &"open", false],
	[66, &"try_buy", null],
	[80, &"try_buy", null],
	[94, &"try_buy", null],
	[108, &"try_buy", null],
	[130, &"select", &"channeling"],
	[142, &"try_buy", null],
	[172, &"open_page", 8],
	[214, &"select", &"bag"],
	[222, &"try_buy", null],
	[252, &"open_page", 2],
	[296, &"close", null],
]
const LAST: int = 325
## Maná con el que se empieza (puesto a mano: entregarlo dispararía ceremonias de rango).
const MANA: int = 700


func _initialize() -> void:
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var cover: GDScript = load("res://ui/loading_cover.gd")
	await process_frame
	while is_instance_valid(cover.get(&"current")):
		await process_frame
	print("inicio: fotograma ", Engine.get_process_frames())
	var book: Control = main.get_node(^"HUDLayer/Hud/Grimoire")
	var ups: Array[UpgradeNode] = root.get_node(^"GameState").get(&"UPGRADES")
	var prog: Progression = root.get_node(^"GameState").get(&"progression")
	prog.mana = MANA
	var cue: int = 0
	for f: int in LAST:
		while cue < CUES.size() and CUES[cue][0] == f:
			var method: StringName = CUES[cue][1]
			var arg: Variant = CUES[cue][2]
			if method == &"select":
				for i: int in ups.size():
					if ups[i].id == arg:
						book.call(&"select", i)
			elif arg == null:
				book.call(method)
			else:
				book.call(method, arg)
			cue += 1
		await process_frame
	quit()
