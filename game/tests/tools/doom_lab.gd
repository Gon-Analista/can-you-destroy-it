extends SceneTree
## DOOM en el espacio sin cargar el valle: manos, sellos, agujero y Tierra. Mucho más rápido que
## `doom_shots.gd` para afinar poses, tiempos y cámara.
## xvfb-run godot --path game --resolution 1280x720 --fixed-fps 30 --script
##   res://tests/tools/doom_lab.gd -- --autoplay --out=/tmp/lab [--from=8.5] [--to=33] [--step=0.5]
## Antes del salto (`--from=0`) enseña sólo las manos sobre un fondo liso.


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
	var box := SubViewportContainer.new()
	box.size = Vector2(640, 360)
	box.stretch = true
	root.add_child(box)
	var world := SubViewport.new()
	world.size_2d_override = Vector2i(640, 360)
	world.size_2d_override_stretch = true
	box.add_child(world)
	var flat := ColorRect.new()
	flat.size = Vector2(640, 360)
	flat.color = Color("#3a1420")
	world.add_child(flat)
	# `load` y no el nombre de la clase: los autoloads no existen al compilar un --script.
	var space: Node = (load("res://ending/doom/doom_space.gd") as GDScript).new()
	root.add_child(space)
	space.call(&"build", world)
	var layer := CanvasLayer.new()
	world.add_child(layer)
	var view: Node = (load("res://player/hands/hands_view_3d.gd") as GDScript).new()
	layer.add_child(view)
	var hands: RefCounted = (load("res://ending/doom/doom_hands.gd") as GDScript).new(view)
	var step: float = float(_arg("step", "0.5"))
	var t: float = float(_arg("from", "8.5"))
	while t < float(_arg("to", "33")):
		space.call(&"set_on", t >= 8.5)
		flat.visible = t < 8.5
		if t >= 8.5:
			space.call(&"play", t)
		hands.call(&"play", t, minf(step, 0.034))
		await process_frame
		await process_frame
		root.get_texture().get_image().save_jpg("%s/%05.2f.jpg" % [out, t], 0.92)
		t += step
	quit(0)
