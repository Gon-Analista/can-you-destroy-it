extends SceneTree
## Lo que hace el castillo de la defensa: un solo frente (nadie atraviesa el escudo ni la roca,
## y sin escudo saltan la muralla), la campana que llama y acumula oleadas, construir de día sin
## que se cure nada y el cañón, una vez al día. Los casos, en `defense_castle_cases.gd`.
## godot --headless --path game --fixed-fps 60 --script res://tests/smoke/defense_castle_smoke.gd


func _initialize() -> void:
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var script: GDScript = load("res://tests/smoke/defense_castle_cases.gd")
	var cases: Node = script.new()
	root.add_child(cases)
	var ok: bool = await cases.call(&"run")
	print("defense_castle_smoke: ", "OK" if ok else "FALLO")
	quit(0 if ok else 1)
