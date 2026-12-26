class_name HudInfo
extends RefCounted
## Qué dice la ficha (`HoverCard`) de cada cosa del HUD: los hechizos de las manos, la gema, las
## Artes, el rango, la Reserva, el Pilón, el cristal, el maná y la bolsa. Los números son los de
## ahora mismo, con todas las mejoras puestas.

## La tecla de DOOM (la barra le da hueco cuando ya se conoce).
const DOOM_ACTION: StringName = &"cast_doom"
const ELEMENT_IDS: Array[StringName] = [&"spark", &"frost", &"bolt", &"wind", &"earth", &"arcane"]
## Una frase por elemento, en el orden de `ELEMENT_IDS`.
# i18n
const ELEMENT_TEXTS: PackedStringArray = [
	"Tu primer fuego: rápido y siempre a mano.",
	"Lenta y fría: congela el cristal, y ahí los otros golpes hacen el doble.",
	"Casi instantáneo: salta a otro punto del cristal.",
	"Rápido y ligero: cada golpe abre un tajo que cruza el cristal.",
	"Lenta y pesada: arranca fragmentos más grandes.",
	"Puro y extraño: cada disparo deja un eco que vuelve a golpear.",
]


static func hand(c: HoverCard, caster: SpellCaster, side: int) -> void:
	var el: ElementDef = caster.element_of(side)
	c.title = _tr(el.display_name).to_upper()
	c.kicker = _tr("NIVEL %d") % caster.level_of(side)
	c.color = el.color
	c.body = _tr(ELEMENT_TEXTS[ELEMENT_IDS.find(el.id)])
	c.row(_tr("Se lanza con"), _tr("CLIC IZQUIERDO") if side == 0 else _tr("CLIC DERECHO"))
	c.row(_tr("Daño"), Hud.format_int(caster.single_damage(side)))
	_cost(c, caster.single_cost(side))
	_cooldown(c, caster.single_cooldown(side), caster.cooldown_left(side))
	_combo(c, caster)
	if caster.unlocked_count() > 1:
		c.click = (
			_tr("CLIC O %s: CAMBIAR DE ELEMENTO") % SpellBar.key_of(SpellBar.CYCLE_ACTIONS[side])
		)


static func gem(c: HoverCard, caster: SpellCaster) -> void:
	var el: ElementDef = caster.staff.element(SpellCaster.ELEMENTS)
	c.title = _tr("GEMA DEL BÁCULO")
	c.kicker = _tr(el.display_name).to_upper()
	c.color = el.color
	c.body = _tr("Pone un tercer elemento cuando juntas las manos: así salen las triples.")
	_combo(c, caster)
	c.click = _tr("CLIC O LA RUEDA: CAMBIAR DE ELEMENTO")


static func art(c: HoverCard, caster: SpellCaster, i: int) -> void:
	var d: ArtDef = SpellArts.DEFS[i]
	c.title = _tr(d.display_name).to_upper()
	c.kicker = _tr("NIVEL %d") % caster.arts.level_of(d)
	c.color = d.color
	for node: UpgradeNode in GameState.UPGRADES:
		if node.id == d.unlock_upgrade:
			c.body = _tr(node.description)
	c.row(_tr("Se lanza con"), SpellBar.key_of(d.action))
	c.row(_tr("Daño"), Hud.format_int(roundi(caster.arts.full_damage(d, caster.arts.level_of(d)))))
	_cost(c, caster.arts.cost_of(d))
	_cooldown(c, d.cooldown_sec, caster.arts.cooldown_left(i))


## El hechizo final. Su hueco sólo está en la barra cuando ya se conoce.
static func doom(c: HoverCard) -> void:
	c.title = "DOOM"
	c.kicker = _tr("NO USAR")
	c.color = HoverCard.C_RED
	c.body = _tr("El último hechizo. Si lo lanzas, se acaba la partida.")
	c.row(_tr("Mantener pulsada"), SpellBar.key_of(DOOM_ACTION), HoverCard.C_RED)


static func book(c: HoverCard) -> void:
	c.title = _tr("LIBRO DE HECHIZOS")
	c.color = HudLoop.C_PINK
	c.body = _tr("Todos los hechizos, con la receta de los que ya has descubierto.")
	c.click = _tr("CLIC O B: ABRIR EL LIBRO")


static func wizard(c: HoverCard, mirror: MirrorScreen) -> void:
	var prog: Progression = GameState.progression
	var def: RankDef = WizardRanks.def_of(prog.rank)
	c.title = _tr(def.display_name).to_upper()
	c.kicker = _tr("RANGO %d DE %d") % [prog.rank + 1, WizardRanks.last() + 1]
	c.color = def.color_light
	c.body = _tr(def.motto)
	if prog.rank < WizardRanks.last():
		var next: RankDef = WizardRanks.def_of(prog.rank + 1)
		c.body += (
			"\n"
			+ _tr("SIGUIENTE: %s") % _tr(next.display_name).to_upper()
			+ ". "
			+ mirror.requirement_text(next)
		)
	c.click = _tr("CLIC: VER TU ESPEJO DEL ARCHIMAGO")


static func reserve(c: HoverCard) -> void:
	var r: ManaReserve = GameState.reserve
	c.title = _tr("RESERVA")
	c.kicker = "%d / %d" % [floori(r.value), roundi(r.max_value)]
	c.color = WizardPanel.C_FILL
	c.body = _tr(
		"Lo que gastan tus hechizos. Vuelve sola, y más deprisa si dejas de lanzar un momento."
	)


static func pylon(c: HoverCard) -> void:
	var ratio: float = GameState.progression.pylon_ratio()
	c.title = _tr("PILÓN DE MANÁ")
	c.kicker = MirrorScreen.percent_text(ratio)
	c.color = PylonBar.C_VIOLET
	c.body = _tr("Se llena con los cristales que le das al Tragón. En cada marca, el valle cambia.")
	for i: int in ManaPylon.MARKS.size():
		if not ManaPylon.mark_reached(ratio, i):
			c.row(_tr("Siguiente marca"), MirrorScreen.percent_text(ManaPylon.MARKS[i]))
			return


static func crystal(c: HoverCard, layer: CrystalLayerDef) -> void:
	c.title = _tr(layer.display_name).to_upper()
	c.kicker = _tr("CRISTAL MADRE")
	c.color = layer.col_light
	c.body = _tr("La esencia que le queda al cristal. Cada capa es más dura que la anterior.")
	c.row(_tr("Cristal destruido"), MirrorScreen.percent_text(GameState.destroyed_ratio()))
	if layer.min_level > 1:
		c.row(_tr("Nivel de hechizo para romper esta capa"), str(layer.min_level))
	if layer.full_level > layer.min_level:
		c.row(_tr("Nivel para hacerle todo el daño"), str(layer.full_level))


static func mana(c: HoverCard) -> void:
	c.title = _tr("MANÁ")
	c.kicker = Hud.format_int(GameState.progression.mana)
	c.color = HudLoop.C_PINK
	c.body = _tr("Con él compras mejoras y hechizos nuevos. Lo da el Tragón al comer cristales.")
	c.click = _tr("CLIC O TAB: ABRIR EL CIELO DE MEJORAS")


static func bag(c: HoverCard) -> void:
	c.title = _tr("BOLSA")
	c.kicker = "%d / %d" % [GameState.progression.bag_count(), GameState.bag_capacity()]
	c.color = HudLoop.C_CYAN
	c.body = _tr("Los fragmentos que llevas. Acércate al Tragón y pulsa F para dárselos.")
	c.row(_tr("Vale en maná"), Hud.format_int(HudLoop.bag_worth()))


## Lo que sale al juntar las manos; si aún no se ha descubierto, no se destripa.
static func _combo(c: HoverCard, caster: SpellCaster) -> void:
	var recipe: SpellRecipe = caster.recipe_for_hands()
	if recipe == null:
		return
	var known: bool = GameState.progression.discovered_recipes.has(recipe.id)
	c.row(
		_tr("Con las dos manos a la vez"),
		_tr(recipe.display_name) if known else "???",
		HoverCard.C_GOLD if known else HoverCard.C_SOFT
	)


static func _cost(c: HoverCard, cost: float) -> void:
	var enough: bool = GameState.reserve.can_afford(cost)
	c.row(
		_tr("Gasta de la Reserva"),
		str(ceili(cost)),
		HoverCard.C_TEXT if enough else HoverCard.C_RED
	)


static func _cooldown(c: HoverCard, total: float, left: float) -> void:
	c.row(_tr("Recarga"), "%s s" % _secs(total))
	if left > 0.0:
		c.row(_tr("Listo en"), "%d s" % ceili(left), HoverCard.C_RED)
	else:
		c.row(_tr("Estado"), _tr("LISTO"), HoverCard.C_GREEN)


## "34" o "2,5".
static func _secs(t: float) -> String:
	return NumberText.decimal(String.num(t, 1).trim_suffix(".0"))


static func _tr(text: String) -> String:
	return String(TranslationServer.translate(text))
