extends SceneTree
## Cada mejora, elemento, Arte, runa, don del Legado, sueño y rango tiene su propio icono (ninguno
## cae en el de reserva), y todos los dibujos miden lo mismo.
## godot --headless --path game --script res://tests/smoke/icons_smoke.gd

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	for n: UpgradeNode in root.get_node(^"GameState").get(&"UPGRADES"):
		_need(GrimoireIcons.of(n.id), "la mejora %s" % n.id)
	for id: StringName in GrimoireIcons.PAGE_ICONS:
		_need(id, "una constelación")
	for id: StringName in GrimoireIcons.ELEMENTS:
		_need(GrimoireIcons.ELEMENTS[id], "el elemento %s" % id)
	for def: RuneDef in RuneBook.RUNES:
		_need(def.id, "la runa %s" % def.id)
		_need(def.id + "_sign", "el signo de la runa %s" % def.id)
	for perk: LegacyPerk in Legacy.PERKS:
		_need(perk.id, "el don %s" % perk.id)
	for id: StringName in RankCrest.ICONS:
		_need(id, "un rango")
	var dreams: String = "res://data/defense/dreams"
	for file: String in ResourceLoader.list_directory(dreams):
		if file.ends_with(".tres"):
			var dream := load(dreams.path_join(file)) as DreamDef
			_need(dream.icon, "el sueño %s" % dream.id)
	for file: String in ResourceLoader.list_directory(GameIcons.DIR):
		if file.ends_with(".png"):
			var side: Vector2i = GameIcons.image(file.get_basename()).get_size()
			_check(side == Vector2i.ONE * int(GameIcons.WORLD_PX), "%s mide %s" % [file, side])
	print("icons_smoke: %s" % ("OK" if _failures == 0 else "%d fallos" % _failures))
	quit(1 if _failures > 0 else 0)


func _need(icon: StringName, who: String) -> void:
	_check(GameIcons.has(icon), "%s tiene su icono (%s)" % [who, icon])


func _check(cond: bool, label: String) -> void:
	if not cond:
		_failures += 1
		printerr("FALLO: " + label)
