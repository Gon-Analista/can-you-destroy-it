class_name Tutorial
extends Control
## Tutorial del principio, muy rápido y con humor (pedido del equipo):
## 0. Al salir de la casucha: acércate al cristal por el camino (que se vea lo enorme que es).
## 1. Un clic: tu magia es una chispita que ni araña el cristal ("clink"). Vale cualquier mano.
## 2. El otro clic: la otra mano, igual de lamentable.
## 3. Los dos clics a la vez: juntas los hechizos. Sigue siendo malo, pero hace 1 de daño y
##    cae un pedacito. (Si juntas las manos antes, los pasos 1 y 2 se dan por sabidos.)
## 4. Recógelo y dáselo al Tragón. Con el primer maná, Alt: suelta el ratón y cada cosa se
##    lee al señalarla (los botones no se explican).
## 5. Junta maná para Potencia y la primera mejora de Bola de Fuego, que se compran mirando al
##    cielo (Tab): el cielo se abre por la estrella que toca.
## 6. Recomienda la Bolsa de aprendiz y termina.
## El panel dice QUÉ hacer; el CÓMO de cada tecla lo enseña el aviso junto a la mira cuando toca
## (y deja de hacerlo cuando ya se sabe), y la guía de objetivos (`ObjectiveGuide`) dice ADÓNDE
## ir. Así ninguna instrucción se repite. Cada paso avanza con lo que pasa de verdad en el juego
## (señales de Events). Empieza al abrir la puerta de la casucha y se guarda
## (`Progression.tutorial_step`).
## Lo que llega más tarde (capas duras, elementos, Artes) lo enseña el mismo panel una sola vez,
## cuando pasa de verdad (`Lessons`), y se quita al hacerlo o al cabo de unos segundos.

# DONE conserva su valor en las partidas guardadas.
enum Step {
	DOOR,
	APPROACH,
	CAST_LEFT,
	CAST_RIGHT,
	COMBINE,
	PICKUP,
	CRUSH,
	EARN,
	BUY,
	DONE,
	EARN_FIREBALL,
	BUY_FIREBALL,
	FREE_MOUSE
}

const OK_SFX: AudioStream = preload("res://audio/sfx/sfx_spark_ready_01.ogg")
const C_TEXT := Color("#f2f6ff")
const C_SUB := Color("#a5dae5")
const C_GOLD := Color("#ffd27a")
const C_PINK := Color("#ff7ad9")
const C_BG := Color("#14183a")
const C_PANEL := Color("#2a1d4a")
const C_CYAN := Color("#a5dae5")
## Icono de cada paso (pixel art, '#' color, '+' brillo, 2 px por punto).
const SHARD_ICON: PackedStringArray = [
	"...#....", "..#+#...", "..#+#...", ".#+##...", ".#+###..", ".####...", "..##....", "........"
]
const MANA_ICON: PackedStringArray = [
	"...#....", "..###...", "..###...", ".##+##..", ".#+####.", ".#+####.", "..####..", "........"
]
const BOOK_ICON: PackedStringArray = [
	"........", "##.##...", "#+#+#...", "#+#+#...", "#+#+#...", "#+#+#...", "#####...", "........"
]
## Se da por llegado al cristal a esta distancia de su eje (m), por el camino desde la casucha.
const APPROACH_RADIUS: float = WorldLayout.CRYSTAL_FOOTPRINT + 14.0
## Panel centrado arriba; el ancho se ajusta al texto (`_box`).
const BOX_Y := 46.0
const BOX_H := 38.0
const TEXT_X := 36.0
## Fase de la guía de objetivos para cada paso (en el orden de `Step`).
const GUIDE_PHASES: Array[int] = [
	Guidance.Phase.DOOR,
	Guidance.Phase.CAST,
	Guidance.Phase.CAST,
	Guidance.Phase.CAST,
	Guidance.Phase.CAST,
	Guidance.Phase.PICKUP,
	Guidance.Phase.CRUSH,
	Guidance.Phase.EARN,
	Guidance.Phase.BUY,
	Guidance.Phase.DONE,
	Guidance.Phase.EARN,
	Guidance.Phase.BUY,
	Guidance.Phase.EARN,
]
## Primera mejora (la que hace que tu magia haga daño de verdad).
const FIRST_UPGRADE: UpgradeNode = preload("res://data/upgrades/spark_power.tres")
const FIREBALL: SpellRecipe = preload("res://data/spells/recipe_fireball.tres")
const FIREBALL_UPGRADE: UpgradeNode = preload("res://data/upgrades/fireball_power.tres")

var step: int = Step.DONE

var _title: Label
var _sub: Label
var _t: float = 0.0
var _pop: float = 0.0
var _wait_reaction: bool = false
## Mano con la que se lanzó el primer clic (el segundo paso pide la otra).
var _first_side: int = 0
var _box := Rect2(170, BOX_Y, 300, BOX_H)
## Lecciones en espera; la primera es la que se enseña.
var _lessons: Array[StringName] = []
var _lesson_t: float = 0.0
var _hard_layer: CrystalLayerDef
## Elementos de las manos al empezar la lección, para saber si se ha cambiado alguno.
var _hands_were := Vector2i.ZERO
var _caster: SpellCaster
## La voz escucha: los pasos y las Artes dicen también qué decir.
var _voice_on: bool = false
var _grimoire: Grimoire


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group(&"tutorial")
	_title = _label(UiFonts.TITLE, UiFonts.HEAD, C_GOLD)
	_sub = _label(UiFonts.BODY, UiFonts.SMALL, C_SUB)
	step = _initial_step()
	GameState.progression.tutorial_step = step
	Events.spell_cast.connect(_on_cast)
	Events.spell_fizzled.connect(_on_fizzled)
	Events.spell_impacted.connect(_on_impacted)
	Events.shard_collected.connect(
		func(_t2: ShardType, _c: int, _a: Vector3) -> void: _reach(Step.PICKUP)
	)
	Events.shard_sent_to_pylon.connect(func(_t2: ShardType) -> void: _reach(Step.PICKUP))
	Events.mana_changed.connect(_on_mana)
	Events.upgrade_bought.connect(_on_upgrade_bought)
	Events.locale_changed.connect(_refresh)
	Events.hit_too_weak.connect(_on_too_weak)
	Events.spell_combine_started.connect(_on_combine_started)
	resized.connect(_layout)
	_watch_door.call_deferred()
	_refresh()
	_on_mana(GameState.progression.mana)
	if step == Step.DONE and not _knows_alt():
		_teach(Lessons.FREE_MOUSE)


## La casucha la crea Main después del HUD: se busca un fotograma más tarde.
func _watch_door() -> void:
	if step != Step.DOOR:
		return
	var hut: ApprenticeHut = get_tree().get_first_node_in_group(&"apprentice_hut") as ApprenticeHut
	if hut == null or hut.is_open:
		_set_step(Step.APPROACH)
	else:
		hut.door_opened.connect(func() -> void: _set_step(Step.APPROACH))


func is_active() -> bool:
	return step != Step.DONE


## La fase que le importa a la guía de objetivos (`Guidance.Phase`).
func guide_phase() -> int:
	return GUIDE_PHASES[clampi(step, 0, GUIDE_PHASES.size() - 1)]


## El panel está a la vista, con un paso o con una lección.
func is_showing() -> bool:
	return visible


## La mejora que pide el paso actual (el cielo se abre por su estrella), o null.
func wanted_upgrade() -> UpgradeNode:
	match step:
		Step.EARN, Step.BUY:
			return FIRST_UPGRADE
		Step.EARN_FIREBALL, Step.BUY_FIREBALL:
			return FIREBALL_UPGRADE
	return null


## Modo demo y pruebas: sin tutorial ni lecciones.
func skip() -> void:
	step = Step.DONE
	GameState.progression.tutorial_step = Step.DONE
	_lessons.clear()
	Lessons.mark_all(GameState.progression)
	_refresh()


## Modo demo (capturas): salta al paso `s` (con `--tutorial --tutorial-step=N`).
func jump_to(s: int) -> void:
	_set_step(clampi(s, Step.APPROACH, Step.FREE_MOUSE))


## Reanuda el paso guardado y recupera compras guardadas antes de avanzar el tutorial.
func _initial_step() -> int:
	var prog: Progression = GameState.progression
	var saved_step: int = clampi(prog.tutorial_step, Step.DOOR, Step.FREE_MOUSE)
	if (
		saved_step == Step.DOOR
		and (prog.pylon_progress > 0 or GameState.total_upgrade_levels() > 0)
	):
		return Step.DONE
	if saved_step >= Step.EARN and prog.get_level(FIREBALL_UPGRADE.id) > 0:
		return Step.DONE
	if (
		saved_step in [Step.FREE_MOUSE, Step.EARN, Step.BUY]
		and prog.get_level(FIRST_UPGRADE.id) > 0
	):
		return Step.EARN_FIREBALL
	return saved_step


func _label(font: Font, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size_px)
	l.add_theme_color_override(&"font_color", col)
	l.add_theme_color_override(&"font_shadow_color", C_BG)
	l.add_theme_constant_override(&"shadow_offset_x", 1)
	l.add_theme_constant_override(&"shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _set_step(s: int) -> void:
	step = s
	GameState.progression.tutorial_step = s
	_pop = 1.0
	_t = 0.0
	_refresh()


## Si el paso actual es `s`, se cumple: sonido, "pop" y al siguiente.
func _reach(s: int) -> void:
	if step != s:
		return
	AudioDirector.play_sfx(OK_SFX, -10.0, 1.3)
	match s:
		Step.BUY:
			if GameState.progression.get_level(FIREBALL_UPGRADE.id) > 0:
				_finish()
			else:
				_set_step(Step.EARN_FIREBALL)
				_on_mana(GameState.progression.mana)
		Step.BUY_FIREBALL:
			_finish()
		Step.CRUSH when not _knows_alt():
			_set_step(Step.FREE_MOUSE)
		Step.CRUSH, Step.FREE_MOUSE:
			_set_step(Step.EARN)
			_on_mana(GameState.progression.mana)
		_:
			_set_step(s + 1)


func _on_upgrade_bought(id: StringName, _level: int) -> void:
	if step == Step.DONE and _find_nodes():
		var known: int = 0
		for el: ElementDef in SpellCaster.ELEMENTS:
			known += int(_caster.is_unlocked(el))
		for key: StringName in Lessons.for_upgrade(GameState.progression, id, known):
			_teach(key)
	if id == FIRST_UPGRADE.id and step in [Step.FREE_MOUSE, Step.EARN, Step.BUY]:
		_set_step(Step.BUY)
		_reach(Step.BUY)
	elif id == FIREBALL_UPGRADE.id and step in [Step.EARN_FIREBALL, Step.BUY_FIREBALL]:
		_set_step(Step.BUY_FIREBALL)
		_reach(Step.BUY_FIREBALL)


func _finish() -> void:
	_set_step(Step.DONE)
	if GameState.progression.get_level(&"bag") == 0:
		Events.hint.emit(tr("SIGUIENTE MEJORA RECOMENDADA: BOLSA DE APRENDIZ"), C_GOLD)
	else:
		Events.hint.emit(tr("¡AHORA SÍ ERES UN MAGO! (CASI)"), C_GOLD)
	SaveSystem.save_game()


# --- Lecciones -----------------------------------------------------------------------------------


## Ya se ha soltado alguna vez el ratón con Alt.
func _knows_alt() -> bool:
	return Lessons.is_done(GameState.progression, Lessons.FREE_MOUSE)


func _find_nodes() -> bool:
	if _caster == null:
		var player: Player = get_tree().get_first_node_in_group(&"player") as Player
		_caster = player.get_caster() if player else null
	if _grimoire == null:
		_grimoire = get_tree().get_first_node_in_group(&"grimoire") as Grimoire
	return _caster != null and _grimoire != null


## La voz puede llegar tarde (se baja la primera vez) y encenderse o apagarse en Opciones.
func _watch_voice() -> void:
	var on: bool = _find_nodes() and _caster.voice.state == VoiceSpells.State.READY
	if on != _voice_on:
		_voice_on = on
		if on and not _caster.voice.heard.is_connected(_on_spoken):
			_caster.voice.heard.connect(_on_spoken)
		_refresh()
	if on and step == Step.DONE and not Lessons.is_done(GameState.progression, Lessons.VOICE):
		_teach(Lessons.VOICE)


## Quien ya ha dicho un hechizo no necesita que se lo enseñen.
func _on_spoken(_spell: Resource, _known: bool) -> void:
	if lesson() == Lessons.VOICE:
		_end_lesson(true)
	else:
		_lessons.erase(Lessons.VOICE)
		GameState.progression.learned[Lessons.VOICE] = 1


## Lo de siempre o, si la voz escucha, el nombre que se puede decir.
func _or_say(text: String, spell: Resource) -> String:
	if not _voice_on:
		return text
	return tr("O dilo en voz alta: «%s».") % tr(str(spell.get(&"display_name")))


## La lección que se enseña ahora, o vacío.
func lesson() -> StringName:
	return _lessons[0] if step == Step.DONE and not _lessons.is_empty() else &""


func _teach(key: StringName) -> void:
	if _lessons.has(key):
		return
	_lessons.append(key)
	if _lessons.size() == 1:
		_start_lesson()


func _start_lesson() -> void:
	_lesson_t = 0.0
	_t = 0.0
	_pop = 1.0
	if _find_nodes():
		_hands_were = Vector2i(_caster.hand_element[0], _caster.hand_element[1])
	_refresh()


## Aprendida o retirada: no vuelve.
func _end_lesson(learned: bool) -> void:
	GameState.progression.learned[_lessons.pop_front()] = 1
	if learned:
		AudioDirector.play_sfx(OK_SFX, -10.0, 1.3)
	_start_lesson()


## Con el cielo abierto el panel no se ve: la lección espera. La de Alt, también en los menús.
func _tick_lesson(delta: float) -> void:
	if lesson() == &"" or not _find_nodes() or _grimoire.is_open:
		return
	if lesson() == Lessons.FREE_MOUSE and not FreeMouse.playing():
		return
	_lesson_t += delta
	if _lesson_done(lesson()):
		_end_lesson(true)
	elif _lesson_t >= Lessons.seconds(lesson()):
		_end_lesson(false)


func _lesson_done(key: StringName) -> bool:
	if key == Lessons.FREE_MOUSE:
		return _knows_alt() and not FreeMouse.active
	if key == Lessons.ELEMENT:
		return Vector2i(_caster.hand_element[0], _caster.hand_element[1]) != _hands_were
	var i: int = _art_index(key)
	if i < 0:
		return false
	var active: SpellArt = _caster.arts.active()
	return (
		_caster.arts.cooldown_left(i) > 0.0 or (active != null and active.def == SpellArts.DEFS[i])
	)


func _art_index(key: StringName) -> int:
	for i: int in SpellArts.DEFS.size():
		if Lessons.art_key(SpellArts.DEFS[i].unlock_upgrade) == key:
			return i
	return -1


## Un golpe ha rebotado por falta de nivel.
func _on_too_weak(layer: CrystalLayerDef) -> void:
	if step == Step.DONE and not Lessons.is_done(GameState.progression, Lessons.HARD_LAYER):
		_hard_layer = layer
		_teach(Lessons.HARD_LAYER)


## Mezclar dos elementos distintos da por sabidas las dos lecciones de elementos.
func _on_combine_started(recipe: SpellRecipe) -> void:
	if recipe == null or recipe.elements.size() < 2 or recipe.elements[0] == recipe.elements[1]:
		return
	GameState.progression.learned[Lessons.MIX] = 1
	if lesson() == Lessons.MIX:
		_end_lesson(true)
	else:
		_lessons.erase(Lessons.MIX)


func _lesson_title(key: StringName) -> String:
	var titles: Dictionary[StringName, String] = {
		Lessons.HARD_LAYER: tr("SUBE LA POTENCIA DE TUS HECHIZOS"),
		Lessons.ELEMENT:
		(
			tr("%s Y %s: ELEMENTO DE CADA MANO")
			% [SpellBar.key_of(&"cycle_element_left"), SpellBar.key_of(&"cycle_element_right")]
		),
		Lessons.MIX: tr("JUNTA DOS ELEMENTOS DISTINTOS"),
		Lessons.FREE_MOUSE: tr("PULSA ALT"),
		Lessons.VOICE: tr("LANZA CON LOS CLICS O CON LA VOZ"),
	}
	var i: int = _art_index(key)
	if i < 0:
		return str(titles.get(key, ""))
	var d: ArtDef = SpellArts.DEFS[i]
	var way: String = tr("PULSA %s O DI: %s") if _voice_on else tr("PULSA %s: %s")
	return way % [SpellBar.key_of(d.action), tr(d.display_name).to_upper()]


func _lesson_sub(key: StringName) -> String:
	if key == Lessons.HARD_LAYER:
		return tr("Cada estrella es un nivel, y esta capa pide el %d.") % _hard_layer.min_level
	var subs: Dictionary[StringName, String] = {
		Lessons.ELEMENT: tr("Una mano para cada uno. O los dos iguales."),
		Lessons.MIX: tr("Los dos clics a la vez."),
		Lessons.FREE_MOUSE: tr("Sale el ratón: señala lo que quieras y lo lees."),
		Lessons.VOICE: tr("Di el nombre de un hechizo. Se apaga en Opciones."),
		&"": "",
	}
	return subs.get(key, tr("Gasta mucha Reserva y tarda en volver. Merece la pena."))


# --- Pasos ---------------------------------------------------------------------------------------


## El primer clic vale con cualquier mano; el segundo, con la otra.
func _on_cast(_tier: SpellTier, side: int) -> void:
	if step == Step.APPROACH:
		# Quien lanza antes de llegar ya ha encontrado el cristal: se sigue con los clics.
		_set_step(Step.CAST_LEFT)
	if side == SpellCaster.BOTH_HANDS:
		return
	if step == Step.CAST_LEFT:
		_first_side = side
		_wait_reaction = true
		_reach(Step.CAST_LEFT)
	elif step == Step.CAST_RIGHT and side != _first_side:
		_wait_reaction = true
		_reach(Step.CAST_RIGHT)


func _on_fizzled(_at: Vector3) -> void:
	if not _wait_reaction:
		return
	_wait_reaction = false
	if step == Step.CAST_RIGHT:
		Events.hint.emit(tr("...NI UN RASGUÑO."), C_SUB)
	elif step == Step.COMBINE:
		Events.hint.emit(tr("...TAMPOCO. QUÉ VERGÜENZA."), C_PINK)


func _on_impacted(hit: SpellHit) -> void:
	if hit.recipe == null or step < Step.CAST_LEFT or step > Step.COMBINE:
		return
	Events.hint.emit(tr("¡1 DE DAÑO! ¡CAYÓ UN PEDACITO!"), C_GOLD)
	# Quien junta las manos antes de tiempo ya sabe usar las dos: no se le repite.
	if step != Step.COMBINE:
		_wait_reaction = false
		_set_step(Step.COMBINE)
	_reach(Step.COMBINE)


func _on_mana(mana: int) -> void:
	if step == Step.CRUSH and mana > 0:
		_reach(Step.CRUSH)
	match step:
		Step.EARN, Step.BUY:
			_update_purchase_step(mana, FIRST_UPGRADE, Step.EARN, Step.BUY)
		Step.EARN_FIREBALL, Step.BUY_FIREBALL:
			_update_purchase_step(mana, FIREBALL_UPGRADE, Step.EARN_FIREBALL, Step.BUY_FIREBALL)


func _update_purchase_step(mana: int, upgrade: UpgradeNode, earn: Step, buy: Step) -> void:
	if mana >= upgrade.cost_for_level(0):
		_reach(earn)
	elif step == buy:
		_set_step(earn)
	else:
		_refresh()


func _mana_goal(upgrade: UpgradeNode) -> String:
	var cost: int = upgrade.cost_for_level(0)
	return tr("JUNTA %d DE MANÁ  (%d / %d)") % [cost, mini(GameState.progression.mana, cost), cost]


func _refresh() -> void:
	var titles: Dictionary[int, String] = {
		Step.APPROACH: tr("ACÉRCATE AL CRISTAL"),
		Step.CAST_LEFT: tr("CLIC IZQUIERDO: LANZA TU MAGIA"),
		Step.CAST_RIGHT:
		(
			tr("CLIC DERECHO: TU OTRA MANO")
			if _first_side == 0
			else tr("CLIC IZQUIERDO: TU OTRA MANO")
		),
		Step.COMBINE: tr("LOS DOS CLICS A LA VEZ"),
		Step.PICKUP: tr("RECOGE EL PEDACITO"),
		Step.CRUSH: tr("DÁSELO AL TRAGÓN"),
		Step.FREE_MOUSE: tr("PULSA ALT"),
		Step.EARN: _mana_goal(FIRST_UPGRADE),
		Step.BUY: tr("PULSA TAB Y MIRA AL CIELO"),
		Step.EARN_FIREBALL: _mana_goal(FIREBALL_UPGRADE),
		Step.BUY_FIREBALL: tr("PULSA TAB Y MIRA AL CIELO"),
	}
	var subs: Dictionary[int, String] = {
		Step.APPROACH: tr("Sigue el camino. De cerca es aún más grande."),
		Step.CAST_LEFT:
		_or_say(tr("Tu mano izquierda guarda una chispa. Más o menos."), SpellCaster.ELEMENTS[0]),
		Step.CAST_RIGHT: tr("A lo mejor ésta tiene más ganas."),
		Step.COMBINE: _or_say(tr("Junta tus hechizos: mantén para cargar y suelta."), FIREBALL),
		Step.PICKUP: tr("Todo cristal cuenta. Hasta ése."),
		Step.CRUSH: tr("Es ese hámster enorme. Cristal entra, maná sale."),
		Step.FREE_MOUSE: tr("Sale el ratón: señala lo que quieras y lo lees."),
		Step.EARN: tr("Junta las manos, recoge y dale de comer. Otra vez."),
		Step.BUY: tr("Tus mejoras son estrellas. Compra «Chispa»: 2 de daño."),
		Step.EARN_FIREBALL: tr("Lanzar gasta Reserva. Si se acaba, espera: vuelve sola."),
		Step.BUY_FIREBALL: tr("Compra la estrella «Bola de Fuego»: tus manos juntas."),
	}
	var learning: StringName = lesson()
	_title.text = _lesson_title(learning) if learning != &"" else str(titles.get(step, ""))
	_sub.text = _lesson_sub(learning) if learning != &"" else str(subs.get(step, ""))
	var shown: bool = _has_panel()
	visible = shown
	_title.visible = shown
	_sub.visible = shown
	_layout()
	queue_redraw()


## Hay un paso o una lección que enseñar.
func _has_panel() -> bool:
	return lesson() != &"" if step == Step.DONE else step != Step.DOOR


## El panel crece con el texto (cada idioma mide distinto) y se queda centrado.
func _layout() -> void:
	var w_title: float = (
		UiFonts.TITLE.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.HEAD).x
	)
	var w_sub: float = (
		UiFonts.BODY.get_string_size(_sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
	)
	var w: float = clampf(maxf(w_title, w_sub) + TEXT_X + 12.0, 200.0, 620.0)
	var view_w: float = size.x if size.x > 0.0 else 640.0
	_box = Rect2(roundf((view_w - w) * 0.5), BOX_Y, w, BOX_H)
	_title.position = _box.position + Vector2(TEXT_X, 4)
	_title.size = Vector2(w - TEXT_X - 6.0, UiFonts.HEAD_LINE)
	_sub.position = _box.position + Vector2(TEXT_X, 21)
	_sub.size = Vector2(w - TEXT_X - 6.0, UiFonts.LINE)


func _process(delta: float) -> void:
	_t += delta
	_pop = maxf(0.0, _pop - delta * 3.0)
	_watch_voice()
	_tick_lesson(delta)
	visible = _has_panel()
	if step == Step.APPROACH:
		var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
		if (
			player
			and (
				Vector2(player.global_position.x, player.global_position.z).length()
				< APPROACH_RADIUS
			)
		):
			_reach(Step.APPROACH)
	# Se cumple al volver a la mira: mientras tanto se puede leer todo con calma.
	elif step == Step.FREE_MOUSE and _knows_alt() and not FreeMouse.active:
		_reach(Step.FREE_MOUSE)
	queue_redraw()


func _draw() -> void:
	if not _has_panel():
		return
	var r: Rect2 = _box.grow(_pop * 4.0)
	draw_rect(r.grow(2), C_BG)
	draw_rect(r, Color(C_PANEL, 0.92))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), C_GOLD)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 2), Vector2(r.size.x, 2)), C_GOLD)
	var icon_at: Vector2 = r.position + Vector2(9, 6)
	var blink: bool = int(_t * 3.0) % 2 == 0
	if step == Step.DONE:
		_draw_lesson_icon(lesson(), icon_at, blink)
		return
	# Sólo QUÉ hacer: las teclas las enseña el aviso de la mira cuando hace falta.
	match step:
		Step.CAST_LEFT:
			_mouse(icon_at, blink, false)
		Step.CAST_RIGHT:
			_mouse(icon_at, blink and _first_side == 1, blink and _first_side == 0)
		Step.COMBINE:
			_mouse(icon_at, blink, blink)
		Step.APPROACH, Step.PICKUP, Step.CRUSH:
			_icon(SHARD_ICON, icon_at + Vector2(1, 4 - (1 if blink else 0)), C_CYAN)
		Step.FREE_MOUSE:
			_key_cap(icon_at + Vector2(-2, 4 - (1 if blink else 0)), "ALT", C_GOLD)
		Step.EARN, Step.EARN_FIREBALL:
			_icon(MANA_ICON, icon_at + Vector2(1, 4 - (1 if blink else 0)), C_PINK)
		_:
			_icon(BOOK_ICON, icon_at + Vector2(1, 4 - (1 if blink else 0)), C_GOLD)


func _draw_lesson_icon(key: StringName, at: Vector2, blink: bool) -> void:
	match key:
		Lessons.HARD_LAYER:
			_icon(BOOK_ICON, at + Vector2(1, 4 - (1 if blink else 0)), C_GOLD)
		Lessons.ELEMENT:
			var side: StringName = &"cycle_element_left" if blink else &"cycle_element_right"
			_key_cap(at + Vector2(0, 4 - (1 if blink else 0)), SpellBar.key_of(side), C_GOLD)
		Lessons.MIX:
			_mouse(at, blink, blink)
		Lessons.FREE_MOUSE:
			_key_cap(at + Vector2(-2, 4 - (1 if blink else 0)), "ALT", C_GOLD)
		Lessons.VOICE:
			_mouse(at, blink, blink)
		_:
			var i: int = _art_index(key)
			if i >= 0:
				var d: ArtDef = SpellArts.DEFS[i]
				var up := Vector2(0, 4 - (1 if blink else 0))
				_key_cap(at + up, SpellBar.key_of(d.action), d.color if blink else C_TEXT)


## Tecla pixel art con su letra (o su nombre, más pequeño y en una tecla más ancha).
func _key_cap(at: Vector2, text: String, col: Color) -> void:
	var long: bool = text.length() > 1
	var font: Font = UiFonts.BOLD if long else UiFonts.TITLE
	var px: int = UiFonts.SMALL if long else UiFonts.HEAD
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var wide: float = maxf(18.0, ceilf(w) + 6.0)
	draw_rect(Rect2(at, Vector2(wide, 20)), C_BG)
	draw_rect(Rect2(at + Vector2(1, 1), Vector2(wide - 2.0, 18)), col.darkened(0.35))
	draw_rect(Rect2(at + Vector2(1, 1), Vector2(wide - 2.0, 15)), col)
	var pen: Vector2 = at + Vector2(roundf((wide - w) * 0.5), 12 if long else 13)
	draw_string(font, pen, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, C_BG)


## Ratón pixel art con el botón izquierdo / derecho encendido.
func _mouse(at: Vector2, left: bool, right: bool) -> void:
	draw_rect(Rect2(at, Vector2(18, 26)), C_BG)
	draw_rect(Rect2(at + Vector2(1, 1), Vector2(16, 24)), C_TEXT)
	draw_rect(Rect2(at + Vector2(1, 1), Vector2(7, 10)), C_GOLD if left else C_TEXT.darkened(0.1))
	draw_rect(Rect2(at + Vector2(10, 1), Vector2(7, 10)), C_GOLD if right else C_TEXT.darkened(0.1))
	draw_rect(Rect2(at + Vector2(8, 1), Vector2(2, 10)), C_BG)
	draw_rect(Rect2(at + Vector2(1, 11), Vector2(16, 1)), C_BG)


func _icon(rows: PackedStringArray, at: Vector2, col: Color) -> void:
	var hi: Color = col.lightened(0.5)
	for pass_i: int in 2:
		for y: int in rows.size():
			var row: String = rows[y]
			for x: int in row.length():
				var ch: String = row[x]
				if ch == ".":
					continue
				var r := Rect2(at + Vector2(x * 2, y * 2), Vector2(2, 2))
				if pass_i == 0:
					draw_rect(r.grow(1), C_BG)
				else:
					draw_rect(r, hi if ch == "+" else col)
