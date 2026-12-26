extends SceneTree
## El ratón: en cada pantalla se queda suelto al hacer clic, el clic derecho vuelve atrás, y Alt lo
## suelta jugando para tocar el HUD sin que la mira lo recupere.
## Necesita ventana (el modo headless no reparte clics a la interfaz):
## xvfb-run godot --path game --script res://tests/smoke/free_mouse_smoke.gd

var _failures: int = 0
var _hud: Control
var _bar: Control
## De coordenadas del juego (640x360) a las de la ventana.
var _scale := Vector2.ONE


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.get_node(^"SaveSystem").set(&"enabled", false)
	# Para probar el ratón no hace falta dibujar nada, y así va mucho más deprisa.
	RenderingServer.render_loop_enabled = false
	var gs: Node = root.get_node(^"GameState")
	gs.set(&"progression", Progression.new(1_000_000))
	var main: Node = (load("res://main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	await _until(func() -> bool: return root.get_node_or_null(^"LoadingLayer") == null, 60000)
	_check(root.get_node_or_null(^"LoadingLayer") == null, "la pantalla de carga se va")
	_hud = main.get_node(^"HUDLayer/Hud")
	_bar = _hud.get_node(^"FreeMouse")
	_hud.call(&"set_intro", false)
	_scale = Vector2(root.size) / root.get_visible_rect().size
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _playing()
	await _screens()
	_check_cursor()
	print("free_mouse_smoke: %s" % ("OK" if _failures == 0 else "%d fallos" % _failures))
	quit(1 if _failures > 0 else 0)


## Un clic dentro no quita el ratón; el derecho cierra y devuelve la mira.
func _screens() -> void:
	# Dónde hacer clic en cada una: dentro de su panel.
	var inside: Dictionary[String, Vector2] = {
		"Grimoire": Vector2(330, 200),
		"SpellBook": Vector2(330, 200),
		"MirrorScreen": Vector2(330, 200),
		"RuneScreen": Vector2(510, 200),
	}
	for id: String in inside:
		var screen: Control = _hud.get_node(NodePath(id))
		if id == "Grimoire":
			screen.call(&"open", true)
		else:
			screen.call(&"open")
		await create_timer(0.5).timeout
		await _click(inside[id])
		_check(_loose() and _is_open(screen), "%s: un clic no quita el ratón" % id)
		_check(not VariantCast.to_bool(screen.get(&"_closing")), "%s: ni la cierra" % id)
		await _click(inside[id], MOUSE_BUTTON_RIGHT)
		await _until(func() -> bool: return not _is_open(screen))
		_check(not _is_open(screen), "%s: el clic derecho la cierra" % id)
		_check(not _loose(), "%s: al cerrarla vuelve la mira" % id)
	# Con la Mesa de Runas abierta, Esc la cierra a ella y no abre la pausa.
	var runes: Control = _hud.get_node(^"RuneScreen")
	runes.call(&"open")
	await create_timer(0.4).timeout
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _until(func() -> bool: return not _is_open(runes))
	_check(not _is_open(runes) and not paused, "Esc en las runas no abre la pausa")


func _playing() -> void:
	_check(not _loose() and not _bar.visible, "jugando, el ratón es la mira")
	# El paso del tutorial que enseña Alt se cumple al volver a la mira.
	var tut: Control = _hud.get_node(^"Tutorial")
	var alt_step: int = (tut.get(&"Step") as Dictionary)["FREE_MOUSE"]
	var before: int = tut.get(&"step")
	tut.call(&"jump_to", alt_step)
	await _tap_alt()
	_check(_loose() and _bar.visible, "un toque de Alt lo suelta")
	_check(tut.visible and tut.get(&"step") == alt_step, "el tutorial espera mientras se mira")
	await _tap_alt()
	await process_frame
	_check(tut.get(&"step") != alt_step, "y al volver sigue con lo suyo")
	tut.call(&"_set_step", before)
	_check(not _loose() and not _bar.visible, "otro toque vuelve a la mira")
	# Mantenida: sólo mientras se aprieta.
	_key(KEY_ALT, true)
	await create_timer(0.4).timeout
	_check(_loose(), "mantener Alt lo suelta")
	_key(KEY_ALT, false)
	await process_frame
	_check(not _loose(), "y al soltarla vuelve la mira")
	# Alt+F1 sigue abriendo el menú de depuración y se queda con el ratón.
	_key(KEY_ALT, true)
	await create_timer(0.4).timeout
	_key(KEY_F1, true, true)
	await process_frame
	_key(KEY_ALT, false)
	await process_frame
	var debug: Control = _hud.get_node(^"DebugMenu")
	_check(VariantCast.to_bool(debug.call(&"is_open")) and _loose(), "Alt+F1 abre depuración")
	await _click(Vector2(100, 150), MOUSE_BUTTON_RIGHT)
	_check(not VariantCast.to_bool(debug.call(&"is_open")), "el clic derecho la cierra")
	_check(not _loose(), "y vuelve la mira")
	# Alt+Tab: al volver a la ventana se recupera la mira sola.
	_key(KEY_ALT, true)
	await process_frame
	_bar.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_bar.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_key(KEY_ALT, false)
	await process_frame
	_check(not _loose(), "volver de Alt+Tab devuelve la mira")
	# Tocar el HUD: el botón abre el libro y el retrato, el Espejo.
	await _tap_alt()
	var button: Control = _bar.get_node(^"open_spellbook")
	await _click(button.get_global_rect().get_center())
	await process_frame
	_check(_is_open(_hud.get_node(^"SpellBook")), "el botón abre el libro")
	await create_timer(0.4).timeout
	await _click(Vector2(20, 200))
	await _until(func() -> bool: return not _is_open(_hud.get_node(^"SpellBook")))
	_check(not _is_open(_hud.get_node(^"SpellBook")), "un clic fuera del libro lo cierra")
	await _tap_alt()
	await _click(Vector2(25, 25))
	await process_frame
	_check(_is_open(_hud.get_node(^"MirrorScreen")), "el retrato abre el Espejo")
	_hud.get_node(^"MirrorScreen").call(&"close")
	await _until(func() -> bool: return not _is_open(_hud.get_node(^"MirrorScreen")))
	await _spell_bar()
	# Un clic en el valle, a la mira; la rueda no.
	await _tap_alt()
	await _click(Vector2(320, 180), MOUSE_BUTTON_WHEEL_UP)
	_check(_loose(), "la rueda no quita el ratón")
	await _click(Vector2(320, 180))
	await process_frame
	_check(not _loose() and not _bar.visible, "un clic en el valle vuelve a la mira")


## Los huecos de las manos cambian de elemento, si hay más de uno.
func _spell_bar() -> void:
	var bar: Control = _hud.get_node(^"Loop/SpellBar")
	var caster: Node = bar.get(&"caster")
	var prog: Progression = root.get_node(^"GameState").get(&"progression")
	prog.upgrade_levels[&"awaken_frost"] = 1
	prog.upgrade_levels[&"art_solar_forge"] = 1
	await _tap_alt()
	await _cards(bar)
	for action: StringName in [&"cycle_element_left", &"cycle_element_right"]:
		var side: int = int(action == &"cycle_element_right")
		var were: Resource = caster.call(&"element_of", side)
		# Sin dibujar, los huecos no se colocan solos: `_slot` lo pide y la zona va detrás.
		var at: Vector2 = _slot(bar, action).get_center()
		await process_frame
		await _click(at)
		await process_frame
		_check(caster.call(&"element_of", side) != were, "tocar %s cambia el elemento" % action)
	_check(_loose(), "y el ratón sigue suelto")
	await _tap_alt()


## Señalar algo del HUD saca su ficha; apartar el ratón la quita.
func _cards(bar: Control) -> void:
	var card: Control = _bar.get_node(^"Card")
	bar.call(&"layout")
	await process_frame
	var spots: Array = _bar.get(&"_spots")
	var seen: Dictionary[String, bool] = {}
	for s: Control in spots:
		if not s.visible:
			continue
		await _move(s.get_global_rect().get_center())
		await process_frame
		var title: String = card.get(&"title")
		_check(
			card.visible and title != "" and not seen.has(title + str(card.get(&"click"))),
			"ficha: %s" % title
		)
		seen[title + str(card.get(&"click"))] = true
		var box := Rect2(Vector2.ZERO, _hud.size)
		_check(box.encloses(card.get_rect()), "la ficha cabe en pantalla: %s" % title)
	_check(
		seen.size() >= 9,
		"manos, Arte, retrato, Reserva, Pilón, cristal, maná y bolsa: %d" % seen.size()
	)
	var art: Rect2 = _slot(bar, &"art_solar")
	await _move(art.get_center())
	await process_frame
	_check(
		card.call(&"value_of", TranslationServer.translate("Daño")) != "", "el Arte dice su daño"
	)
	await _move(Vector2(320, 180))
	await process_frame
	_check(not card.visible, "sin señalar nada no hay ficha")


func _slot(bar: Control, action: StringName) -> Rect2:
	bar.call(&"layout")
	var r: Rect2 = bar.call(&"slot_rect", action)
	return r


func _check_cursor() -> void:
	_check(GameCursor.scale_for(Vector2(1280, 720)) == 2, "cursor x2 a 720p")
	_check(GameCursor.scale_for(Vector2(3840, 2160)) == 6, "cursor x6 a 4K")
	for rows: PackedStringArray in [GameCursor.POINTER, GameCursor.HAND]:
		for row: String in rows:
			_check(row.length() == rows[0].length(), "las filas del cursor miden lo mismo")
	var b := Button.new()
	root.add_child(b)
	_check(b.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "botones con el guante")
	b.queue_free()


func _loose() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_VISIBLE


func _is_open(screen: Node) -> bool:
	return VariantCast.to_bool(screen.get(&"is_open"))


## Espera a `done` como mucho `max_ms`.
func _until(done: Callable, max_ms: int = 12000) -> void:
	var limit: int = Time.get_ticks_msec() + max_ms
	while not VariantCast.to_bool(done.call()) and Time.get_ticks_msec() < limit:
		await process_frame


func _tap_alt() -> void:
	_key(KEY_ALT, true)
	_key(KEY_ALT, false)
	await process_frame
	await process_frame


func _key(code: Key, pressed: bool, alt: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.alt_pressed = alt
	ev.pressed = pressed
	root.push_input(ev)


func _move(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at * _scale
	move.global_position = move.position
	root.push_input(move)
	await process_frame


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await _move(at)
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = at * _scale
		ev.global_position = ev.position
		root.push_input(ev)
	await process_frame


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures += 1
		printerr("FALLO: " + label)
