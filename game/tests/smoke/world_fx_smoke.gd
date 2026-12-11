extends SceneTree
## El valle reacciona a los golpes grandes: el sonido tiene espacio (bus "Valley", cola subgrave,
## la música bombea y se calla antes de lo que cae del cielo), el aire se deforma
## (`ScreenDistortion`) y la hierba se dobla y el suelo queda marcado (`WorldReactions`). Lo
## pequeño no hace nada de esto, y con "sacudida de cámara" a 0 no hay distorsión.
## godot --headless --path game --script res://tests/smoke/world_fx_smoke.gd

var _ok: bool = true


func _initialize() -> void:
	await process_frame
	var audio: Node = root.get_node(^"AudioDirector")
	var events: Node = root.get_node(^"Events")
	var settings: Node = root.get_node(^"Settings")
	_check(AudioServer.get_bus_index(&"Valley") >= 0, "existe el bus del valle")
	var meteor: Resource = load("res://data/spells/recipe_meteor.tres")
	var big: SpellHit = _hit(meteor, 1.8)
	var small: SpellHit = _hit(null, 1.0)
	small.tier = SpellTier.new()
	small.tier.crack_radius = 0.3
	_check(VariantCast.to_float(audio.call(&"heaviness", big)) >= 0.9, "un Meteoro cargado pesa")
	_check(is_zero_approx(VariantCast.to_float(audio.call(&"heaviness", small))), "un toque, no")

	var cam := Camera3D.new()
	root.add_child(cam)
	await process_frame
	cam.look_at_from_position(Vector3(0, 3, 82), Vector3(0, 1, 66))
	cam.current = true
	var view := Control.new()
	root.add_child(view)
	var distortion: Node = (load("res://fx/screen_distortion.gd") as GDScript).new()
	distortion.call(&"setup", view, cam)
	root.add_child(distortion)
	var reactions: Node3D = (load("res://fx/world_reactions.gd") as GDScript).new()
	root.add_child(reactions)
	await process_frame

	events.emit_signal(&"spell_impacted", small)
	await process_frame
	await process_frame
	_check(view.material == null, "un toque no deforma el aire")
	_check(_visible_marks(reactions) == 0, "ni deja marca")

	events.emit_signal(&"spell_impacted", big)
	await create_timer(0.15).timeout
	_check(view.material != null, "el golpe grande deforma el aire")
	_check(VariantCast.to_float(audio.call(&"get_duck_db")) < -3.0, "y la música bombea")
	# (Sin GPU, el servidor no guarda los parámetros globales: se mira la onda en el nodo.)
	_check(
		VariantCast.to_float(reactions.call(&"wave_strength")) > 0.05, "la onda corre por la hierba"
	)
	_check(_visible_marks(reactions) == 1, "y deja una marca en el suelo")
	events.emit_signal(&"spell_impacted", _hit(meteor, 1.8))
	await process_frame
	_check(_visible_marks(reactions) == 1, "otro golpe en el mismo sitio refresca la marca")
	await create_timer(3.6).timeout
	_check(view.material == null, "el aire vuelve a estar quieto")
	_check(
		absf(VariantCast.to_float(audio.call(&"get_duck_db"))) < 0.5,
		"la música vuelve a su volumen"
	)
	_check(VariantCast.to_float(reactions.call(&"wave_strength")) < 0.001, "la hierba se calma")

	# Silencio antes de lo que cae del cielo, que el golpe rompe.
	audio.call(&"hush_before", 1.0, 1.0)
	await create_timer(0.85).timeout
	_check(VariantCast.to_float(audio.call(&"get_duck_db")) < -10.0, "el valle se calla antes")
	events.emit_signal(&"spell_impacted", _hit(meteor, 1.8))
	await create_timer(3.0).timeout
	_check(absf(VariantCast.to_float(audio.call(&"get_duck_db"))) < 0.5, "y vuelve tras el golpe")

	# Accesibilidad: sin sacudida, sin distorsión.
	var shake: float = VariantCast.to_float(settings.get(&"screen_shake"))
	settings.set(&"screen_shake", 0.0)
	events.emit_signal(&"spell_impacted", _hit(meteor, 1.8))
	await process_frame
	await process_frame
	_check(view.material == null, "con la sacudida a 0 no se deforma nada")
	settings.set(&"screen_shake", shake)
	# (La burbuja de ese golpe sigue creciendo un momento: que acabe.)
	await create_timer(1.3).timeout

	# Lo que arde y lo que tira, pedido fotograma a fotograma.
	distortion.get_script().call(&"heat", Vector3(0, 1, 66), 2.0, 0.8)
	await process_frame
	await process_frame
	_check(view.material != null, "el fuego calienta el aire")
	await process_frame
	await process_frame
	await process_frame
	_check(view.material == null, "y se apaga si nadie lo pide")
	print("world_fx_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _hit(recipe: Resource, fx: float) -> SpellHit:
	var h := SpellHit.new()
	h.position = Vector3(0, 0.8, 66)
	h.normal = Vector3.BACK
	h.recipe = recipe
	h.fx_scale = fx
	h.damage = 10
	if recipe:
		h.tier = recipe.get(&"tier")
	return h


func _visible_marks(reactions: Node) -> int:
	var n: int = 0
	for c: Node in reactions.get_children():
		if c is Decal and (c as Decal).visible:
			n += 1
	return n


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)
