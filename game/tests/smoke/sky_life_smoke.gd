extends SceneTree
## Lo que cruza el cielo (SkyLife): a cualquier hora hay quien pase, nunca dos veces seguidas lo
## mismo, ningún paso atraviesa el Cristal Madre desde ningún sitio del valle, casi todos se ven
## desde donde mira el mago, y al acabar se esconden. No toca la partida guardada.
## godot --headless --path game --script res://tests/smoke/sky_life_smoke.gd -- --autoplay --no-cast

const PATHS: int = 400

var _ok: bool = true


func _initialize() -> void:
	await process_frame
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(3.0).timeout
	var sky: Node = get_first_node_in_group(&"sky_life")
	var day: Node = get_first_node_in_group(&"day_night")
	var player: Node3D = get_first_node_in_group(&"player")
	_check(sky != null, "existe SkyLife")
	var rules := sky.get_script() as GDScript
	sky.set_process(false)
	player.set_physics_process(false)
	var config: Resource = load("res://data/sky_life/sky_life_config.tres")
	var defs: Array = config.get(&"visitors")
	_check(defs.size() == sky.get_child_count(), "un visitante por ficha")
	for d: Resource in defs:
		_check(
			d.get(&"model") != null and d.get(&"voice") != null,
			"%s tiene modelo y voz" % d.get(&"id")
		)

	# A cualquier hora, al menos dos candidatos (nunca repite el último).
	for i: int in 48:
		var t: float = float(i) / 48.0
		var able: int = 0
		for d: Resource in defs:
			if VariantCast.to_float(rules.call(&"weight_at", d, t)) > 0.0:
				able += 1
		_check(able >= 2, "a las %.2f hay quien pase" % t)
	var last: StringName = &""
	for i: int in 60:
		day.set(&"time_of_day", float(i) / 60.0)
		var id: StringName = sky.call(&"summon")
		_check(id != &"" and id != last, "no se repite el último")
		last = id

	# Los rumbos: lejos del cristal en todo el recorrido y dentro de la vista.
	var seen: int = 0
	var total: int = 0
	for v: Node3D in sky.get_children():
		var def: Resource = v.get(&"def")
		var reach: float = VariantCast.to_float(def.get(&"reach"))
		var scale: float = VariantCast.to_float(def.get(&"scale"))
		var clash: int = 0
		@warning_ignore("integer_division")
		for i: int in PATHS / 6:
			var a: float = randf() * TAU
			var r: float = randf_range(85.0, 220.0)
			player.global_position = Vector3(cos(a) * r, 0.2, sin(a) * r)
			player.rotation.y = randf() * TAU
			var path: Array = sky.call(&"_choose_path", v)
			var center: Vector3 = path[0]
			var dir: Vector3 = path[1]
			for k: int in 81:
				var p: Vector3 = center + dir * lerpf(-reach, reach, float(k) / 80.0)
				var solid: float = VariantCast.to_float(
					rules.call(&"crystal_radius", p.y - scale * 0.5)
				)
				if Vector2(p.x, p.z).length() < solid + scale:
					clash += 1
					break
			var to: Vector3 = (center - player.global_position) * Vector3(1.0, 0.0, 1.0)
			total += 1
			if rad_to_deg((-player.global_basis.z).angle_to(to)) < 60.0:
				seen += 1
		_check(clash == 0, "%s no atraviesa el cristal (%d)" % [def.get(&"id"), clash])
	print("pasos delante del mago: %d de %d" % [seen, total])
	_check(float(seen) / float(total) > 0.6, "la mayoría pasa por delante del mago")

	# Un paso entero: se ve, y al acabar no queda nada.
	for v: Node3D in sky.get_children():
		var def: Resource = v.get(&"def")
		sky.call(&"summon", def.get(&"id"))
		v.set_process(false)
		_check(v.visible, "%s aparece" % def.get(&"id"))
		var sec: float = (
			2.0 * VariantCast.to_float(def.get(&"reach")) / VariantCast.to_float(def.get(&"speed"))
		)
		_check(sec > 30.0 and sec < 100.0, "%s tarda %.0f s" % [def.get(&"id"), sec])
		var t: float = 0.0
		while t < sec + 1.0 and v.visible:
			v.call(&"_process", 0.25)
			t += 0.25
		_check(not v.visible, "%s se va" % def.get(&"id"))
		_check(not v.is_processing(), "y deja de gastar")

	# Con el Núcleo expuesto, el cielo se vacía.
	sky.call(&"summon", &"whale")
	day.set(&"tension", 1.0)
	sky.call(&"_process", 0.1)
	var whale: Node = sky.get_node(^"Whale")
	_check(
		VariantCast.to_bool(whale.call(&"is_leaving")),
		"se va con el Núcleo"
	)
	print("sky_life_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)
