extends SceneTree
## Tutorial del principio: se sale de la casucha y se llega al cristal; la chispita de cada mano no
## hace nada ("clink"), juntar las manos hace 1 de daño y suelta un pedacito, se recoge,
## se le da al Tragón, se compran Potencia y la primera mejora de Bola de Fuego, y se recomienda
## ampliar la bolsa. Después, las lecciones sueltas (capa dura, elementos, Artes): una vez cada una.
## Ningún paso repite cómo se pulsa F (lo enseña el aviso de la mira, que se
## retira cuando ya se sabe) y la guía de objetivos apunta adonde toca en cada paso.
## godot --headless --path game --script res://tests/smoke/tutorial_smoke.gd

const BUY_FIREBALL_STEP: int = 11
const ALT_STEP: int = 12

var _ok: bool = true


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	_check_rules()
	var gs: Node = root.get_node(^"GameState")
	var ev: Node = root.get_node(^"Events")
	gs.call(&"reset")
	var prog: RefCounted = gs.get(&"progression")
	prog.set(&"tutorial_step", 0)
	prog.set(&"hut_door_open", false)
	change_scene_to_file("res://main/main.tscn")
	for i: int in 240:
		await process_frame
	var main: Node = current_scene
	var menu: Node = main.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	var hud: Node = main.get_node(^"HUDLayer/Hud")
	var tut: Node = main.get_node(^"HUDLayer/Hud/Tutorial")
	var guide: Node = main.get_node(^"HUDLayer/Hud/Loop/Guide")
	var player: Node3D = main.get_node(^"WorldView/WorldViewport/Player")
	var caster: Node = player.call(&"get_caster")
	_check(VariantCast.to_int(tut.get(&"step")) == 0, "empieza esperando la puerta")
	_check(
		VariantCast.to_int(guide.get(&"wanted")) == Guidance.Kind.NONE,
		"dentro de la casucha no hay guía"
	)
	var hut: Node = root.find_child("ApprenticeHut", true, false)
	hut.call(&"open_door")
	await create_timer(2.2).timeout
	_check(
		VariantCast.to_int(tut.get(&"step")) == 1,
		"al abrir la puerta: acércate (%d)" % VariantCast.to_int(tut.get(&"step"))
	)
	_check(
		VariantCast.to_int(guide.get(&"wanted")) == Guidance.Kind.CRYSTAL,
		"la guía señala el cristal"
	)
	player.global_position = Vector3(0.0, 0.3, 77.5)
	player.rotation.y = 0.0
	(player.get_node(^"Head") as Node3D).rotation.x = deg_to_rad(6.0)
	await physics_frame
	await create_timer(0.3).timeout
	_check(
		VariantCast.to_int(tut.get(&"step")) == 2,
		"junto al cristal: primer clic (%d)" % VariantCast.to_int(tut.get(&"step"))
	)
	# Con la voz escuchando, el paso dice también qué decir.
	var voice: Node = caster.get(&"voice")
	var ready: int = (voice.get_script() as Script).get_script_constant_map()["State"]["READY"]
	var click_only: String = _text(tut, &"_sub")
	voice.set(&"state", ready)
	await process_frame
	await process_frame
	_check(_text(tut, &"_sub") != click_only, "con voz: %s" % _text(tut, &"_sub"))
	voice.set(&"state", 0)
	await process_frame
	await process_frame
	_check(_text(tut, &"_sub") == click_only, "sin voz, sólo los clics")
	var e0: int = VariantCast.to_int(prog.get(&"essence"))
	# Vale empezar por cualquier mano: el segundo paso pide la otra.
	caster.call(&"_cast_single", 1)
	await create_timer(2.5).timeout
	_check(VariantCast.to_int(tut.get(&"step")) == 3, "primer clic hecho (con la derecha)")
	_check(VariantCast.to_int(prog.get(&"essence")) == e0, "la chispita no hace daño")
	_check(
		_text(tut, &"_title") == tut.tr("CLIC IZQUIERDO: TU OTRA MANO"),
		"pide la otra mano (la izquierda)"
	)
	caster.set(&"_cooldown", PackedFloat32Array([0.0, 0.0]))
	caster.call(&"_cast_single", 1)
	await create_timer(0.6).timeout
	_check(VariantCast.to_int(tut.get(&"step")) == 3, "la misma mano otra vez no cuenta")
	caster.set(&"_cooldown", PackedFloat32Array([0.0, 0.0]))
	caster.call(&"_cast_single", 0)
	await create_timer(2.5).timeout
	_check(VariantCast.to_int(tut.get(&"step")) == 4, "la otra mano hecha")
	_check(VariantCast.to_int(prog.get(&"essence")) == e0, "la otra tampoco")
	caster.set(&"_cooldown", PackedFloat32Array([0.0, 0.0]))
	caster.call(&"try_begin_combine")
	await create_timer(0.8).timeout
	caster.call(&"try_release_combine")
	await create_timer(3.0).timeout
	_check(
		VariantCast.to_int(tut.get(&"step")) == 5,
		"juntar las manos (%d)" % VariantCast.to_int(tut.get(&"step"))
	)
	_check(
		VariantCast.to_int(prog.get(&"essence")) == e0 - 1,
		"juntas hacen 1 de daño (%d)" % (e0 - VariantCast.to_int(prog.get(&"essence")))
	)
	_check_no_f(tut, "recoger")
	await create_timer(0.5).timeout
	_check(
		VariantCast.to_int(guide.get(&"wanted")) == Guidance.Kind.SHARD, "la guía lleva al pedacito"
	)
	# El aviso de la mira: entero la primera vez, luego la tecla sola y al final nada.
	var pool: Node = root.find_child("Shards", true, false)
	var idx: int = VariantCast.to_int(pool.call(&"nearest", player.global_position, 80.0))
	_check(idx >= 0, "cayó un pedacito")
	var stype: Resource = pool.call(&"type_of", maxi(idx, 0))
	var label: Label = hud.get(&"_pickup_prompt")
	var key: Control = hud.get(&"_pickup_key")
	ev.emit_signal(&"shard_targeted", stype)
	_check(label.visible and label.text.contains("[F]"), "primera vez: [F] RECOGER entero")
	var learned: Dictionary = prog.get(&"learned")
	learned[&"pickup"] = 5
	ev.emit_signal(&"shard_targeted", stype)
	_check(
		not label.visible and VariantCast.to_bool(key.get(&"shown")),
		"ya sabido: sólo la tecla pequeña"
	)
	learned[&"pickup"] = 40
	ev.emit_signal(&"shard_targeted", stype)
	_check(
		not label.visible and not VariantCast.to_bool(key.get(&"shown")), "costumbre: ningún aviso"
	)
	learned[&"pickup"] = 0
	ev.emit_signal(&"shard_targeted", null)
	# Recoger el pedacito.
	if idx >= 0:
		player.call(&"_collect", idx)
	await process_frame
	_check(VariantCast.to_int(tut.get(&"step")) == 6, "recogido: al Tragón")
	_check_no_f(tut, "Tragón")
	await create_timer(0.5).timeout
	_check(
		VariantCast.to_int(guide.get(&"wanted")) == Guidance.Kind.GLUTTON, "la guía lleva al Tragón"
	)
	# Darle de comer (equivale a entregar).
	while VariantCast.to_int(prog.call(&"bag_count")) > 0:
		gs.call(&"take_for_delivery")
	gs.call(&"deliver", 1)
	await process_frame
	_check(VariantCast.to_int(tut.get(&"step")) == ALT_STEP, "entregado: pulsa Alt")
	_check(_text(tut, &"_title").contains("ALT"), "el panel dice la tecla")
	prog.call(&"load_dict", prog.call(&"to_dict"))
	_check(VariantCast.to_int(tut.call(&"_initial_step")) == ALT_STEP, "se reanuda en Alt")
	# Soltar el ratón de verdad lo prueba `free_mouse_smoke`: aquí basta con lo que apunta.
	prog.call(&"learn", Lessons.FREE_MOUSE)
	await process_frame
	await process_frame
	_check(VariantCast.to_int(tut.get(&"step")) == 7, "sabido el Alt: juntar maná")
	gs.call(&"deliver", 2)
	await process_frame
	_check(VariantCast.to_int(tut.get(&"step")) == 8, "con 3 de maná: a mirar al cielo")
	_check_no_f(tut, "santuario")
	await create_timer(0.5).timeout
	_check(
		VariantCast.to_int(guide.get(&"wanted")) == Guidance.Kind.NONE,
		"se compra con Tab: la guía no lleva a ningún sitio"
	)
	var power: Resource = load("res://data/upgrades/spark_power.tres")
	_check(VariantCast.to_int(power.call(&"cost_for_level", 0)) == 3, "la primera mejora cuesta 3")
	_check(VariantCast.to_bool(gs.call(&"buy_upgrade", power)), "se compra")
	await process_frame
	_check(
		VariantCast.to_int(tut.call(&"guide_phase")) == Guidance.Phase.EARN,
		"tras Potencia, juntar maná para Bola de Fuego"
	)
	var tier: Resource = caster.call(&"tier_for", 0)
	_check(VariantCast.to_int(tier.get(&"damage")) == 2, "ahora la chispa hace 2")
	var recipe: Resource = caster.call(&"recipe_for_hands")
	_check(
		VariantCast.to_int(recipe.call(&"damage_for", 2, 2, 1.0)) > 4,
		"y juntas, mucho más que por separado"
	)
	var fireball: UpgradeNode = load("res://data/upgrades/fireball_power.tres")
	gs.call(&"deliver", fireball.cost_for_level(0))
	await process_frame
	_check(
		VariantCast.to_int(tut.get(&"step")) == BUY_FIREBALL_STEP,
		"con el maná suficiente, comprar Bola de Fuego"
	)
	var saved_before_purchase: Dictionary = prog.call(&"to_dict")
	prog.call(&"load_dict", saved_before_purchase)
	_check(
		VariantCast.to_int(tut.call(&"_initial_step")) == BUY_FIREBALL_STEP,
		"al recargar se reanuda en la compra de Bola de Fuego"
	)
	var hints: Array[String] = []
	ev.connect(&"hint", func(message: String, _color: Color) -> void: hints.append(message))
	# Con 20 de maná hay mejoras más baratas: el cielo se abre por la que pide el tutorial.
	var sky: Node = hud.get_node(^"Grimoire")
	ev.emit_signal(&"grimoire_requested", true)
	await process_frame
	_check(is_same(sky.call(&"selected_node"), fireball), "el cielo señala la Bola de Fuego")
	sky.call(&"close")
	await create_timer(1.5).timeout
	_check(VariantCast.to_bool(gs.call(&"buy_upgrade", fireball)), "se compra Bola de Fuego")
	await process_frame
	_check(not VariantCast.to_bool(tut.call(&"is_active")), "tutorial terminado")
	_check(
		hints.has(tut.tr("SIGUIENTE MEJORA RECOMENDADA: BOLSA DE APRENDIZ")),
		"recomienda la bolsa sin exigir la compra"
	)
	gs.call(&"deliver", 400)
	await create_timer(0.3).timeout
	_check(VariantCast.to_bool(guide.call(&"has_new_upgrade")), "hay una mejora nueva que pagar")
	_check(
		VariantCast.to_int(guide.get(&"wanted")) != Guidance.Kind.SANCTUM,
		"después del tutorial, una mejora nueva no marca el Santuario"
	)
	# Se abre el Grimorio de verdad (el Libro de Hechizos y el Espejo emiten la misma señal y no
	# cuentan como verlo).
	var grimoire: Node = hud.get_node(^"Grimoire")
	ev.emit_signal(&"grimoire_requested", true)
	await process_frame
	grimoire.call(&"close")
	await create_timer(0.6).timeout
	_check(
		not VariantCast.to_bool(guide.call(&"has_new_upgrade")),
		"vista en el Grimorio: ya no es nueva"
	)
	_check(
		VariantCast.to_int(guide.get(&"wanted")) != Guidance.Kind.SANCTUM,
		"y la guía deja de insistir"
	)
	# Lo visto se guarda: tras guardar y cargar no vuelve a insistir.
	var saved: Dictionary = prog.call(&"to_dict")
	prog.call(&"load_dict", saved)
	ev.emit_signal(&"mana_changed", VariantCast.to_int(prog.get(&"mana")))
	_check(
		not VariantCast.to_bool(guide.call(&"has_new_upgrade")), "lo visto en el Grimorio se guarda"
	)
	await _check_lessons(tut, caster, grimoire)
	print("tutorial_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


## Lecciones de después: salen cuando toca, se van al hacerlas (o solas) y no vuelven.
func _check_lessons(tut: Node, caster: Node, grimoire: Node) -> void:
	var gs: Node = root.get_node(^"GameState")
	var ev: Node = root.get_node(^"Events")
	var prog: Progression = gs.get(&"progression")
	while VariantCast.to_bool(grimoire.get(&"is_open")):
		await process_frame
	_check(_lesson(tut) == &"" and not (tut as Control).visible, "sin nada nuevo, sin panel")
	# Capa dura: se lee y se quita sola.
	var mantle: CrystalLayerDef = load("res://data/crystal/layer_geode_mantle.tres")
	ev.emit_signal(&"hit_too_weak", mantle)
	await process_frame
	_check(_lesson(tut) == Lessons.HARD_LAYER, "rebotar enseña a subir la Potencia")
	_check((tut as Control).visible, "y el panel se ve")
	_check(_text(tut, &"_sub").contains(str(mantle.min_level)), "dice el nivel que pide la capa")
	tut.set(&"_lesson_t", Lessons.READ_SEC)
	await process_frame
	await process_frame
	_check(_lesson(tut) == &"" and not (tut as Control).visible, "se retira sola")
	ev.emit_signal(&"hit_too_weak", mantle)
	_check(_lesson(tut) == &"", "y no vuelve")
	# Elementos: cambiar una mano y mezclar.
	prog.upgrade_levels[&"awaken_frost"] = 1
	ev.emit_signal(&"upgrade_bought", &"awaken_frost", 1)
	_check(_lesson(tut) == Lessons.ELEMENT, "el segundo elemento enseña Q y E")
	caster.call(&"cycle_element", 0)
	await process_frame
	await process_frame
	_check(_lesson(tut) == Lessons.MIX, "cambiada la mano, a mezclar")
	ev.emit_signal(&"spell_combine_started", caster.call(&"recipe_for_hands"))
	_check(_lesson(tut) == &"", "mezclar la cumple")
	prog.upgrade_levels[&"awaken_bolt"] = 1
	ev.emit_signal(&"upgrade_bought", &"awaken_bolt", 1)
	_check(_lesson(tut) == &"", "el tercer elemento ya no enseña nada")
	# La voz: al estar lista, hasta decir algo.
	var voice: Node = caster.get(&"voice")
	voice.set(&"state", (voice.get_script() as Script).get_script_constant_map()["State"]["READY"])
	await process_frame
	await process_frame
	_check(_lesson(tut) == Lessons.VOICE, "la voz lista enseña que se puede hablar")
	voice.emit_signal(&"heard", load("res://data/elements/spark.tres"), true)
	await process_frame
	await process_frame
	_check(_lesson(tut) == &"", "decir un hechizo la cumple, y no vuelve")
	# Artes: su tecla, hasta usarla.
	prog.upgrade_levels[&"art_solar_forge"] = 1
	ev.emit_signal(&"upgrade_bought", &"art_solar_forge", 1)
	_check(_lesson(tut) == Lessons.art_key(&"art_solar_forge"), "un Arte nueva enseña su tecla")
	_check(_text(tut, &"_title").contains(" Z"), "la Z (%s)" % _text(tut, &"_title"))
	var way: String = str(TranslationServer.translate(&"PULSA %s O DI: %s"))
	_check(
		_text(tut, &"_title").begins_with(way.get_slice(":", 0) % "Z"), "o su nombre, con la voz"
	)
	var reserve: ManaReserve = gs.get(&"reserve")
	reserve.fill()
	var arts: Node = caster.get(&"arts")
	_check(VariantCast.to_bool(arts.call(&"try_begin", 0)), "se lanza la Forja Solar")
	await process_frame
	await process_frame
	_check(_lesson(tut) == &"", "usarla la cumple")
	arts.call(&"cancel")
	# Lo aprendido se guarda; al renacer no se repite nada.
	var saved := Progression.new(prog.total_essence)
	saved.load_dict(prog.to_dict())
	_check(Lessons.is_done(saved, Lessons.MIX), "las lecciones dadas se guardan")
	var reborn := Progression.new(prog.total_essence)
	Lessons.mark_all(reborn)
	_check(
		Lessons.for_upgrade(reborn, &"art_frost_dragon", 1).is_empty(), "al renacer no se repiten"
	)
	# Quien terminó el tutorial antes de que enseñara Alt lo ve una vez.
	prog.learned.erase(Lessons.FREE_MOUSE)
	tut.call(&"_teach", Lessons.FREE_MOUSE)
	await process_frame
	_check(_text(tut, &"_title").contains("ALT"), "lección de Alt para partidas de antes")
	# Cada Arte del juego tiene su lección.
	var arts_script: Script = arts.get_script()
	var defs: Array = arts_script.get_script_constant_map()["DEFS"]
	for d: ArtDef in defs:
		_check(Lessons.ART_UPGRADES.has(d.unlock_upgrade), "lección para %s" % d.id)


func _lesson(tut: Node) -> StringName:
	return tut.call(&"lesson")


## Reglas puras de la guía (`Guidance`, sin autoloads).
func _check_rules() -> void:
	var s := Guidance.Situation.new()
	s.capacity = 5
	s.phase = Guidance.Phase.DOOR
	_check(Guidance.pick(s) == Guidance.Kind.NONE, "regla: en la casucha, nada")
	s.phase = Guidance.Phase.CAST
	_check(Guidance.pick(s) == Guidance.Kind.CRYSTAL, "regla: lanzar -> cristal")
	s.phase = Guidance.Phase.PICKUP
	s.shard_near = true
	_check(Guidance.pick(s) == Guidance.Kind.SHARD, "regla: recoger -> fragmento")
	s.phase = Guidance.Phase.CRUSH
	s.bag = 1
	_check(Guidance.pick(s) == Guidance.Kind.GLUTTON, "regla: entregar -> Tragón")
	s.phase = Guidance.Phase.BUY
	_check(Guidance.pick(s) == Guidance.Kind.NONE, "regla: comprar -> el cielo, sin marcador")
	_check(Guidance.is_urgent(Guidance.Kind.GLUTTON, s), "regla: en el tutorial todo es urgente")
	s.phase = Guidance.Phase.DONE
	s.bag = 5
	_check(Guidance.pick(s) == Guidance.Kind.GLUTTON, "regla: bolsa llena -> Tragón")
	_check(Guidance.is_urgent(Guidance.Kind.GLUTTON, s), "regla: bolsa llena es urgente")
	s.bag = 2
	s.pickup_learned = true
	_check(Guidance.pick(s) == Guidance.Kind.NONE, "regla: con fragmentos cerca, sigue a lo suyo")
	s.pickup_learned = false
	_check(Guidance.pick(s) == Guidance.Kind.SHARD, "regla: si aún no sabe, a los fragmentos")
	s.shard_near = false
	_check(Guidance.pick(s) == Guidance.Kind.GLUTTON, "regla: sin nada cerca, al Tragón")
	_check(not Guidance.is_urgent(Guidance.Kind.GLUTTON, s), "regla: y sin prisa (discreto)")
	s.bag = 0
	_check(Guidance.pick(s) == Guidance.Kind.NONE, "regla: sin cristales, nada")
	s.direct_send = true
	s.shard_near = true
	s.pickup_learned = true
	_check(Guidance.pick(s) == Guidance.Kind.NONE, "regla: envío directo y recogiendo, nada")
	s.shard_near = false
	_check(Guidance.pick(s) == Guidance.Kind.NONE, "regla: envío directo sin nada cerca, nada")
	s.bag = 9
	s.direct_send = true
	s.shard_near = true
	s.pickup_learned = true
	_check(Guidance.pick(s) == Guidance.Kind.NONE, "regla: con envío directo la bolsa no se llena")
	_check(Guidance.prompt_mode(0, 4, 20) == Guidance.Prompt.FULL, "regla: aviso entero al empezar")
	_check(Guidance.prompt_mode(4, 4, 20) == Guidance.Prompt.ICON, "regla: luego sólo la tecla")
	_check(Guidance.prompt_mode(20, 4, 20) == Guidance.Prompt.NONE, "regla: y al final nada")


## Ningún texto del panel del tutorial explica la tecla F (eso lo hace el aviso de la mira).
func _check_no_f(tut: Node, what: String) -> void:
	var t: String = _text(tut, &"_title") + _text(tut, &"_sub")
	_check(not t.contains("[F]") and not t.contains(" F "), "el paso '%s' no repite la F" % what)


func _text(n: Node, prop: StringName) -> String:
	var label: Label = n.get(prop)
	return label.text


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		push_error("FALLO: " + what)
	else:
		print("  ok: ", what)
