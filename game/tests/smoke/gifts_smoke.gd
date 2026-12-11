extends SceneTree
## Dones del Renacer en partida (CrystalGifts y GameState): el Ojo del Cristal multiplica el golpe
## que le da (y sólo ese), resuena y se cierra; la Estrella fugaz cae y deja fragmentos; la Hucha
## encantada paga su parte del maná guardado. No toca la partida guardada.
## godot --headless --path game --script res://tests/smoke/gifts_smoke.gd

const CRYSTAL_PATH: NodePath = ^"WorldView/WorldViewport/MotherCrystal"
const SPARK: ElementDef = preload("res://data/elements/spark.tres")

var _ok: bool = true
var _landed: bool = false


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"reset")
	var legacy := Legacy.new()
	legacy.rebirths = 1
	legacy.levels[&"legacy_eye"] = 3
	legacy.levels[&"legacy_star"] = 1
	legacy.levels[&"legacy_interest"] = 1
	gs.set(&"legacy", legacy)
	var prog: Progression = gs.get(&"progression")
	var balance: BalanceConfig = gs.get(&"BALANCE")
	prog.hut_door_open = true
	change_scene_to_file("res://main/main.tscn")
	await process_frame
	await process_frame
	await _wait(4.0)
	var main: Node = current_scene
	var menu: Node = main.get_node(^"HUDLayer/Hud/GameMenu")
	if VariantCast.to_bool(menu.call(&"is_open")):
		menu.call(&"_close")
	var crystal: Node3D = main.get_node(CRYSTAL_PATH)
	var gifts: Node3D = crystal.get_node(^"Gifts")
	root.get_node(^"Events").connect(
		&"shooting_star_landed", func(_at: Vector3) -> void: _landed = true
	)
	# Ojo del Cristal.
	_check(VariantCast.to_bool(gifts.call(&"open_eye_now")), "el Ojo se abre en el cristal")
	var eye: Vector3 = gifts.call(&"eye_position")
	var mult: float = legacy.value(&"legacy_eye", 0.0)
	var far: SpellHit = _hit(eye + Vector3(12.0, 0.0, 0.0))
	gifts.call(&"apply", far)
	_check(far.damage == 100 and not far.resonant, "lejos del Ojo, golpe normal")
	var on: SpellHit = _hit(eye)
	gifts.call(&"apply", on)
	_check(
		on.damage == roundi(100.0 * mult) and on.resonant,
		"en el Ojo: x%d y resonante (%d)" % [roundi(mult), on.damage]
	)
	_check(not VariantCast.to_bool(gifts.call(&"eye_open")), "el Ojo se cierra tras el golpe")
	var again: SpellHit = _hit(eye)
	gifts.call(&"apply", again)
	_check(again.damage == 100, "cerrado no multiplica")
	await _wait(balance.legacy_eye_respawn_sec + 2.5)
	_check(VariantCast.to_bool(gifts.call(&"eye_open")), "se vuelve a abrir en otro sitio")
	# Estrella fugaz.
	_check(VariantCast.to_bool(gifts.call(&"drop_star_now")), "cae una Estrella fugaz")
	await _wait(2.5)
	_check(_landed, "la estrella aterriza")
	# Hucha encantada.
	prog.mana = 1000
	gs.call(&"_tick_interest", balance.legacy_interest_sec + 0.1)
	_check(
		prog.mana == 1000 + floori(1000 * legacy.value(&"legacy_interest", 0.0)),
		"la Hucha paga (%d)" % prog.mana
	)
	gs.set(&"legacy", Legacy.new())
	gs.call(&"reset")
	print("gifts_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _hit(at: Vector3) -> SpellHit:
	var h := SpellHit.new()
	h.position = at
	h.normal = Vector3.BACK
	h.damage = 100
	h.tier = SPARK.tiers[0]
	h.element = &"spark"
	h.element_def = SPARK
	h.by_player = true
	return h


func _wait(sec: float) -> void:
	var t: float = 0.0
	while t < sec:
		await process_frame
		t += current_scene.get_process_delta_time() if current_scene else 0.016


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		print("  FALLO: ", what)
