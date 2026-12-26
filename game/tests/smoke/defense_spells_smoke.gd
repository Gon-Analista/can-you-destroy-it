extends SceneTree
## Los hechizos en el modo de defensa: cada combinación y cada Arte, lanzadas de verdad desde
## fuera de la muralla, le quitan vida a la horda (salvo Gravedad, que sólo atrae). godot
## --headless --path game --fixed-fps 60 --script res://tests/smoke/defense_spells_smoke.gd


func _initialize() -> void:
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var script: GDScript = load("res://tests/smoke/defense_cases.gd")
	var cases: Node = script.new()
	root.add_child(cases)
	var ok: bool = await cases.call(&"run_spells")
	print("defense_spells_smoke: ", "OK" if ok else "FALLO")
	quit(0 if ok else 1)
