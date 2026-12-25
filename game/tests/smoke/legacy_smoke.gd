extends SceneTree
## Modo Renacer (Legacy): Ecos por partida, compra de mejoras permanentes, lo heredado al empezar,
## guardado de ida y vuelta, que `reset()` no lo borra y que el daño y el maná lo notan.
## godot --headless --path game --script res://tests/smoke/legacy_smoke.gd

var _ok: bool = true


func _initialize() -> void:
	root.get_node(^"SaveSystem").set(&"enabled", false)
	var gs: Node = root.get_node(^"GameState")
	gs.call(&"reset")
	gs.set(&"legacy", Legacy.new())
	var balance: BalanceConfig = gs.get(&"BALANCE")
	var prog: Progression = gs.get(&"progression")
	# Ecos: nada sin destruir, proporcional a lo destruido, y más por terminar y por rapidez.
	_check(Legacy.echoes_for_run(prog, balance)["total"] == 0, "partida nueva: 0 Ecos")
	prog.essence = prog.total_essence / 2
	var half: Dictionary = Legacy.echoes_for_run(prog, balance)
	_check(
		half["progress"] == balance.legacy_echoes_progress / 2 and half["complete"] == 0,
		"mitad del cristal: la mitad de los Ecos"
	)
	prog.essence = 0
	prog.game_complete = true
	prog.time_played = 60.0 * 200.0
	var slow: Dictionary = Legacy.echoes_for_run(prog, balance)
	_check(
		slow["speed"] == 0 and slow["complete"] == balance.legacy_echoes_complete,
		"terminada sin prisa"
	)
	prog.time_played = 60.0 * 60.0
	var fast: Dictionary = Legacy.echoes_for_run(prog, balance)
	_check(
		fast["speed"] == balance.legacy_speed_max,
		"terminada deprisa: bonus máximo (%d)" % fast["speed"]
	)
	# Cobrar y comprar.
	prog.discovered_recipes.append(&"fireball")
	var legacy: Legacy = gs.get(&"legacy")
	var gained: int = legacy.bank_run(prog, balance)
	_check(
		gained == fast["total"] and legacy.echoes == gained and legacy.rebirths == 1,
		"se cobran los Ecos (%d)" % gained
	)
	var mana_perk: LegacyPerk = load("res://data/legacy/mana.tres")
	var owl_perk: LegacyPerk = load("res://data/legacy/owl.tres")
	var fury_perk: LegacyPerk = load("res://data/legacy/fury.tres")
	var memory_perk: LegacyPerk = load("res://data/legacy/memory.tres")
	var cost: int = 0
	for p: LegacyPerk in [mana_perk, owl_perk, fury_perk, memory_perk]:
		cost += p.cost_for_level(0)
		_check(legacy.buy(p), "se compra %s" % p.id)
	_check(legacy.echoes == gained - cost, "se descuentan los Ecos (%d)" % legacy.echoes)
	legacy.echoes = 0
	_check(
		not legacy.buy(mana_perk) and legacy.purchase_block(mana_perk) == &"echoes",
		"sin Ecos no se compra"
	)
	var tele: LegacyPerk = load("res://data/legacy/telekinesis.tres")
	legacy.echoes = 100
	legacy.buy(tele)
	_check(legacy.purchase_block(tele) == &"max", "nivel máximo")
	# Renacer: lo heredado al empezar.
	gs.call(&"reset", true)
	var p2: Progression = gs.get(&"progression")
	_check(
		p2 != prog and p2.essence == p2.total_essence and not p2.game_complete,
		"cristal entero otra vez"
	)
	_check(p2.mana == roundi(mana_perk.value_at(1)), "empieza con maná (%d)" % p2.mana)
	_check(
		p2.get_level(&"familiar") == 1 and p2.get_level(&"telekinesis") == 1, "niveles regalados"
	)
	_check(p2.discovered_recipes.has(&"fireball"), "la Memoria recuerda las combinaciones")
	var tutorial: GDScript = load("res://ui/tutorial.gd")
	_check(
		(
			p2.tutorial_step == tutorial.get(&"Step")["DONE"]
			and Legacy.TUTORIAL_DONE == p2.tutorial_step
		),
		"sin tutorial al renacer"
	)
	# Dones: la Racha ardiente crece con la racha y la Hucha, con el maná guardado.
	var full: int = balance.legacy_fury_full_streak
	_check(is_equal_approx(legacy.fury_mult(1, full), 1.0), "racha de 1: sin furia")
	_check(
		(
			is_equal_approx(legacy.fury_mult(full, full), 1.0 + fury_perk.value_at(1))
			and legacy.fury_mult(full / 2, full) < legacy.fury_mult(full, full)
			and is_equal_approx(legacy.fury_mult(full * 3, full), legacy.fury_mult(full, full))
		),
		"la furia sube con la racha hasta su tope"
	)
	_check(legacy.interest_for(1000, 99999) == 0, "sin Hucha no hay interés")
	var piggy: LegacyPerk = load("res://data/legacy/interest.tres")
	legacy.echoes += piggy.cost_for_level(0)
	legacy.buy(piggy)
	_check(
		(
			legacy.interest_for(1000, 99999) == floori(1000 * piggy.value_at(1))
			and legacy.interest_for(10000000, 500) == 500
		),
		"la Hucha paga su parte, con tope"
	)
	_check(legacy.level_of_stat(&"legacy_interest") == 1, "nivel por estadística")
	# Las mejoras retiradas (sólo números) devuelven sus Ecos al cargar.
	var old := Legacy.new()
	old.load_dict(
		{"echoes": 3, "levels": {"legacy_damage": 2, "legacy_speed": 1, "legacy_mana": 1}}
	)
	_check(
		old.echoes == 3 + 2 + 4 + 2 and old.refunded == 8 and old.get_level(&"legacy_damage") == 0,
		"Ecos devueltos por las mejoras retiradas (%d)" % old.echoes
	)
	_check(old.get_level(&"legacy_mana") == 1, "las que siguen se quedan")
	# El Ojo del Cristal también se retiró: quien lo tenía recupera lo que pagó (4 + 8 + 14).
	var eyed := Legacy.new()
	eyed.load_dict({"echoes": 1, "levels": {"legacy_eye": 3}})
	_check(
		eyed.echoes == 27 and eyed.refunded == 26 and eyed.get_level(&"legacy_eye") == 0,
		"Ecos devueltos por el Ojo del Cristal (%d)" % eyed.echoes
	)
	# Guardado de ida y vuelta, y reset() no lo toca.
	var back := Legacy.new()
	back.load_dict(JSON.parse_string(JSON.stringify(legacy.to_dict())))
	_check(
		(
			back.rebirths == 1
			and back.get_level(&"legacy_fury") == 1
			and back.remembered_recipes.has(&"fireball")
		),
		"el Renacer se guarda"
	)
	gs.call(&"reset")
	_check(gs.get(&"legacy") == legacy, "reset() no borra el Renacer")
	# Partida terminada y nueva partida desde el título: se cobra igual.
	var p3: Progression = gs.get(&"progression")
	p3.essence = 0
	p3.game_complete = true
	var before: int = legacy.echoes
	legacy.close_run(p3, balance)
	gs.call(&"reset", true)
	_check(legacy.echoes > before and legacy.rebirths == 2, "terminarla siempre da Ecos")
	gs.set(&"legacy", Legacy.new())
	gs.call(&"reset")
	print("legacy_smoke: ", "OK" if _ok else "FALLO")
	quit(0 if _ok else 1)


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		print("  FALLO: ", what)
