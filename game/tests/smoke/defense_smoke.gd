extends SceneTree
## Modo de defensa del castillo (defense/): las reglas (oleadas, obras, sueños, derrota), que su
## partida no toca la del cristal, que cada enemigo trae su modelo de Blender y ataca a su manera, y
## que los tres jefes hacen lo suyo. Los casos, en `defense_cases.gd`: usan los tipos del juego, que
## no existen todavía al compilar un `--script`.
## godot --headless --path game --fixed-fps 60 --script res://tests/smoke/defense_smoke.gd


func _initialize() -> void:
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var script: GDScript = load("res://tests/smoke/defense_cases.gd")
	var cases: Node = script.new()
	root.add_child(cases)
	var ok: bool = await cases.call(&"run")
	print("defense_smoke: ", "OK" if ok else "FALLO")
	quit(0 if ok else 1)
