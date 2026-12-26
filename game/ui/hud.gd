class_name Hud
extends Control
## HUD del prototipo. Todo reacciona: el contador de Esencia baja con un "golpe" de escala y
## color, la racha salta y cambia de color, los números flotan desde el impacto y los hitos
## de racha y los golpes resonantes se celebran con un aviso grande.

const C_TEXT := Color("#f2f6ff")
const C_SHADOW := Color("#14183a")
const C_CYAN := Color("#a5dae5")
const C_GOLD := Color("#ffd27a")
const C_DULL := Color("#6f78a8")
## Colores de la racha según crece: cian -> violeta -> rosa -> oro.
const STREAK_COLORS: Array[Color] = [
	Color("#c9f6ff"), Color("#c79bff"), Color("#ff7ad9"), Color("#ffd27a")
]
const FLOATERS: int = 24
## El maná que llega al Pilón antes de esto (s) se suma al número que ya está ahí.
const MANA_MERGE_SEC: float = 0.4
## Desde este valor (un fragmento grande, sin Pureza) el número de recoger sale dorado y grande.
const COLLECT_BIG_WORTH: int = 25
const SMALL: int = UiFonts.SMALL
const C_FIRE := Color("#ff9a3a")
const DISCOVERY_SFX: AudioStream = preload("res://audio/sfx/sfx_combo_discovered_01.ogg")
## Duración del aviso de combinación descubierta (s).
const DISCOVERY_SEC: float = 2.8
## Segundos de juego que se enseña "ESC: MENÚ" mientras no se haya abierto nunca el menú.
const MENU_HINT_SEC: float = 40.0
## Cuándo deja de explicarse "[F] RECOGER" (ver `Guidance.prompt_mode`).
const GUIDE: GuidanceDef = preload("res://data/ui/guidance.tres")

## Menú de título y pausa (encima de todo el HUD).
var menu: GameMenu
## Menú de depuración (Alt+F1; en todas las builds).
var debug_menu: DebugMenu
## Tutorial del principio (pasos con el ratón, recoger, dar de comer, primera mejora).
var tutorial: Tutorial
## Ceremonia de subida de rango y estadísticas del Espejo del Archimago.
var rank_ceremony: RankCeremony
var mirror_screen: MirrorScreen
## La pantalla de la Mesa de Runas (F junto a la mesa).
var rune_screen: RuneScreen
## Ratón suelto mientras se juega (Alt) y lo que se puede tocar entonces.
var free_mouse: FreeMouse
## Muestra el HUD de juego aunque el ratón no esté capturado (modo demo).
var force_captured_look: bool = false
## Ayuda "ESC: MENÚ" la primera vez (el modo demo la quita salvo con `--menu-hint`).
var show_menu_hint: bool = true

## Capa del último golpe (la que nombra el título de la esencia).
var _shown_layer: int = 0
var _rune_halo: RuneHalo
var _camera: Camera3D
var _caster: SpellCaster
var _essence_title: Label
var _essence: Label
var _streak: Label
var _banner: Label
var _pickup_prompt: Label
## Lo que queda del aviso de recoger cuando ya se sabe: la tecla pequeña.
var _pickup_key: KeyHint
var _fps: Label
var _shown_fps: int = -1
## Ayuda "ESC: MENÚ" abajo a la izquierda y cuánto lleva enseñándose.
var _menu_hint: Label
var _menu_hint_t: float = 0.0
var _prompt: Label
var _crosshair: Crosshair
var _shown_essence: float = 0.0
var _target_essence: int = 0
var _essence_punch: float = 0.0
var _streak_punch: float = 0.0
var _streak_fade: float = 0.0
var _banner_time: float = 0.0
var _discovery_title: Label
var _discovery_name: Label
var _discovery_time: float = 0.0
var _loop: HudLoop
## Los hechizos y su recarga, abajo en el centro, y lo que se ve al canalizar un Arte.
var _spell_bar: SpellBar
var _art_slots: ArtSlots
var _voice_badge: VoiceBadge
var _grimoire: Grimoire
var _book: SpellBook
var _floaters: Array[Label] = []
var _floater_pos: Array[Vector3] = []
var _floater_age: PackedFloat32Array = []
var _floater_next: int = 0
var _mana_floater: int = -1
var _mana_sum: int = 0
var _mana_text: String = ""
## Recogidas seguidas en el mismo sitio (Gravedad) suman en un solo número.
var _collect_floater: int = -1
var _collect_count: int = 0
## Maná que suman los fragmentos de ese número y su texto (si el hueco se reusó para otra cosa,
## ya no coincide y se empieza otro).
var _collect_worth: int = 0
var _collect_text: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	_essence_title = _label("ESENCIA DEL CRISTAL", SMALL, C_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_essence_title, Control.PRESET_CENTER_TOP, Rect2(-200, 5, 400, UiFonts.LINE))
	_essence = _label("3.000.000", UiFonts.BIG, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_place(_essence, Control.PRESET_CENTER_TOP, Rect2(-100, 15, 200, 28))
	_essence.pivot_offset = Vector2(100, 14)
	_pickup_prompt = _label("", SMALL, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_pickup_prompt, Control.PRESET_CENTER, Rect2(-150, 20, 300, UiFonts.LINE))
	_pickup_prompt.visible = false
	_pickup_key = KeyHint.new()
	_pickup_key.name = "PickupKey"
	add_child(_pickup_key)
	_place(_pickup_key, Control.PRESET_CENTER, Rect2(-7, 20, 13, 14))
	_fps = _label("", SMALL, C_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_fps, Control.PRESET_TOP_RIGHT, Rect2(-70, 5, 62, UiFonts.LINE))
	_fps.visible = false
	_menu_hint = _label(
		"ESC: MENÚ Y OPCIONES", SMALL, Color(C_TEXT, 0.8), HORIZONTAL_ALIGNMENT_LEFT
	)
	_place(_menu_hint, Control.PRESET_BOTTOM_LEFT, Rect2(42, -18, 300, UiFonts.LINE))
	_menu_hint.visible = false
	# Las runas inscritas giran alrededor de las llamas de las manos, por encima de la magia HD.
	_rune_halo = RuneHalo.new()
	_rune_halo.name = "RuneHalo"
	add_child(_rune_halo)
	_crosshair = Crosshair.new()
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_crosshair)
	_streak = _label("", UiFonts.HEAD, STREAK_COLORS[0], HORIZONTAL_ALIGNMENT_LEFT, true)
	_place(_streak, Control.PRESET_CENTER, Rect2(14, 6, 220, UiFonts.HEAD_LINE))
	_streak.pivot_offset = Vector2(0, 7)
	_banner = _label("", UiFonts.HEAD, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	_place(_banner, Control.PRESET_CENTER, Rect2(-200, -62, 400, UiFonts.HEAD_LINE))
	_banner.pivot_offset = Vector2(200, 7)
	_banner.visible = false
	_prompt = _label(_controls_text(), SMALL, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_prompt, Control.PRESET_CENTER, Rect2(-316, 30, 632, UiFonts.PITCH * 2))
	_discovery_title = _label("¡COMBINACIÓN NUEVA!", SMALL, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_discovery_title, Control.PRESET_CENTER_TOP, Rect2(-200, 60, 400, UiFonts.LINE))
	_discovery_name = _label("", UiFonts.BIG, C_FIRE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_place(_discovery_name, Control.PRESET_CENTER_TOP, Rect2(-300, 74, 600, 28))
	_discovery_name.pivot_offset = Vector2(300, 14)
	_discovery_title.visible = false
	_discovery_name.visible = false
	_loop = HudLoop.new()
	_loop.name = "Loop"
	_loop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_loop)
	_spell_bar = SpellBar.new()
	_spell_bar.name = "SpellBar"
	_loop.add_child(_spell_bar)
	_art_slots = ArtSlots.new()
	_art_slots.name = "ArtSlots"
	_loop.add_child(_art_slots)
	_voice_badge = VoiceBadge.new()
	_voice_badge.name = "VoiceBadge"
	_loop.add_child(_voice_badge)
	for i: int in FLOATERS:
		var f: Label = _label("", SMALL, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		f.size = Vector2(200, UiFonts.HEAD_LINE)
		f.visible = false
		_floaters.append(f)
		_floater_pos.append(Vector3.ZERO)
		_floater_age.append(-1.0)
	Events.essence_changed.connect(_on_essence_changed)
	Events.spell_impacted.connect(_on_impact)
	Events.streak_changed.connect(_on_streak_changed)
	Events.streak_milestone.connect(_on_streak_milestone)
	Events.spell_combine_started.connect(_on_combine_started)
	Events.streak_broken.connect(_on_streak_broken)
	Events.shard_collected.connect(_on_shard_collected)
	Events.shard_targeted.connect(_on_shard_targeted)
	Events.recipe_discovered.connect(_on_recipe_discovered)
	# Un elemento nuevo invita a probar combinaciones (el primero lo enseña el tutorial).
	Events.upgrade_bought.connect(
		func(id: StringName, _l: int) -> void:
			var taught: bool = Lessons.is_done(GameState.progression, Lessons.MIX)
			if taught and String(id).begins_with("awaken_"):
				Events.hint.emit(tr("¡ELEMENTO NUEVO! JÚNTALO CON LOS OTROS  ·  B LIBRO"), C_GOLD)
	)
	Events.shard_delivered.connect(_on_shard_delivered)
	Events.crystal_burned.connect(_on_burned)
	_set_layer_title(GameState.LAYERS[0])
	# El final: con el Núcleo a la vista el título lo nombra; roto, el cristal ya no está.
	Events.core_revealed.connect(_show_core_title)
	Events.game_completed.connect(_relocalize)
	Events.crystal_regrown.connect(_show_crust_title)
	if GameState.core_exposed:
		_show_core_title()
	Events.locale_changed.connect(_relocalize)
	free_mouse = FreeMouse.new()
	free_mouse.name = "FreeMouse"
	var mouse_hint := FreeMouseHint.new()
	mouse_hint.name = "FreeMouseHint"
	add_child(mouse_hint)
	add_child(free_mouse)
	# El Grimorio, por encima de todo el HUD, y el menú (título y pausa) encima de todo.
	_grimoire = Grimoire.new()
	_grimoire.name = "Grimoire"
	_grimoire.add_to_group(&"grimoire")
	add_child(_grimoire)
	_book = SpellBook.new()
	_book.name = "SpellBook"
	add_child(_book)
	_spell_bar.book = _book
	mirror_screen = MirrorScreen.new()
	mirror_screen.name = "MirrorScreen"
	add_child(mirror_screen)
	rune_screen = RuneScreen.new()
	rune_screen.name = "RuneScreen"
	add_child(rune_screen)
	rank_ceremony = RankCeremony.new()
	rank_ceremony.name = "RankCeremony"
	add_child(rank_ceremony)
	tutorial = Tutorial.new()
	tutorial.name = "Tutorial"
	add_child(tutorial)
	move_child(tutorial, _grimoire.get_index())
	debug_menu = DebugMenu.new()
	debug_menu.name = "DebugMenu"
	add_child(debug_menu)
	menu = GameMenu.new()
	menu.name = "GameMenu"
	add_child(menu)
	_target_essence = GameState.progression.essence
	_shown_essence = _target_essence
	_essence.text = format_int(_target_essence)


## Antes de abrir la puerta de la casucha no se ve el cristal: ni su esencia ni el Pilón.
func set_intro(on: bool) -> void:
	_loop.intro = on
	_spell_bar.visible = not on


func in_intro() -> bool:
	return _loop.intro


func bind(camera: Camera3D, caster: SpellCaster) -> void:
	_camera = camera
	_caster = caster
	_loop.bind(camera)
	_crosshair.caster = caster
	_spell_bar.caster = caster
	_art_slots.arts = caster.arts if caster else null
	if caster:
		_voice_badge.voice = caster.voice
	free_mouse.bind(caster)
	_rune_halo.hands = caster.hands if caster else null


## Dónde está la esencia del cristal y en qué capa se está golpeando (fichas del ratón suelto).
func essence_rect() -> Rect2:
	return Rect2(220, 4, 200, 38) if _essence.visible else Rect2()


func shown_layer() -> CrystalLayerDef:
	return GameState.LAYERS[_shown_layer]


## Hay una pantalla abierta que se maneja con el ratón: un clic es para ella, no para la mira.
func mouse_screen_open() -> bool:
	var ending: EndingScreen = get_node_or_null(^"EndingScreen") as EndingScreen
	return can_go_back() or (ending != null and ending.visible)


## Lo mismo, menos la pantalla final: ahí Esc no vuelve atrás, abre la pausa.
func can_go_back() -> bool:
	var altar: RebirthAltar = get_tree().get_first_node_in_group(&"rebirth_altar") as RebirthAltar
	return (
		_grimoire.is_open
		or _book.is_open
		or mirror_screen.is_open
		or rune_screen.is_open
		or menu.is_open()
		or debug_menu.is_open()
		or (altar != null and altar.is_open())
	)


## Las estaciones del valle que tienen icono cuando se está lejos (ver StationIcons).
func bind_world(world: Node) -> void:
	_loop.stations.bind_world(world)


## (Opciones enseña las mismas frases, sueltas, en su pestaña de controles.)
func _controls_text() -> String:
	return (
		tr("CLIC PARA EMPEZAR  ·  WASD MOVERSE  ·  SHIFT CORRER  ·  ESPACIO SALTAR")
		+ "\n"
		+ tr(
			"CLIC IZQ / DER: CADA MANO  ·  LOS DOS A LA VEZ: COMBINAR  ·  F RECOGER  ·  TAB GRIMORIO"
		)
	)


## Textos fijos del HUD con el idioma nuevo (los que cambian solos se rehacen al actualizarse).
func _relocalize() -> void:
	_prompt.text = _controls_text()
	_menu_hint.text = tr("ESC: MENÚ Y OPCIONES")
	_discovery_title.text = tr("¡COMBINACIÓN NUEVA!")
	_set_layer_title(GameState.LAYERS[_shown_layer])


func _show_core_title() -> void:
	_shown_layer = GameState.LAYERS.size() - 1
	_set_layer_title(GameState.LAYERS[_shown_layer])


func _show_crust_title() -> void:
	_shown_layer = 0
	_set_layer_title(GameState.LAYERS[_shown_layer])


## "CORTEZA · ESENCIA DEL CRISTAL": la capa en la que se está golpeando.
func _set_layer_title(layer: CrystalLayerDef) -> void:
	if GameState.progression.game_complete:
		_essence_title.text = tr("EL CRISTAL MADRE YA NO EXISTE")
		_essence_title.add_theme_color_override(&"font_color", Color("#ffd27a"))
		return
	_essence_title.text = tr("%s  ·  ESENCIA DEL CRISTAL") % tr(layer.display_name).to_upper()
	_essence_title.add_theme_color_override(&"font_color", layer.col_light.lightened(0.25))


## "-1" naranja de la quemadura, que sube desde el fuego.
func _on_burned(damage: int, at: Vector3) -> void:
	var i: int = _floater_next
	_floater_next = (_floater_next + 1) % FLOATERS
	var f: Label = _floaters[i]
	f.text = "-%d" % damage
	f.add_theme_color_override(&"font_color", Color("#ff9a3a"))
	_floater_style(f, false)
	_floater_pos[i] = at + Vector3(randf_range(-0.6, 0.6), 0.8, 0.0)
	_floater_age[i] = 0.0
	f.visible = Settings.damage_numbers


## "+5 MANÁ" sobre la boca del Pilón. Lo que llega seguido se suma en el mismo número, que espera
## ahí contando y sube cuando se acaba: con una bolsa entera no se amontonan los rótulos.
func _on_shard_delivered(value: int) -> void:
	var pylon: ManaPylon = get_tree().get_first_node_in_group(&"mana_pylon") as ManaPylon
	if pylon == null:
		return
	var i: int = _mana_floater
	var fresh: bool = i >= 0 and _floater_age[i] >= 0.0 and _floater_age[i] < MANA_MERGE_SEC
	if fresh and _floaters[i].text == _mana_text:
		_mana_sum += value
	else:
		i = _floater_next
		_floater_next = (_floater_next + 1) % FLOATERS
		_mana_floater = i
		_floater_pos[i] = pylon.mouth_position() + Vector3(randf_range(-0.4, 0.4), 0.4, 0.0)
		_mana_sum = value
	var f: Label = _floaters[i]
	_mana_text = tr("+%d MANÁ") % _mana_sum
	f.text = _mana_text
	f.add_theme_color_override(&"font_color", Color("#ff7ad9"))
	_floater_style(f, _mana_sum >= 5)
	_floater_age[i] = 0.0
	f.visible = true


## Ancla `c` al punto `preset` y lo coloca con un rectángulo relativo a ese ancla.
static func _place(c: Control, preset: Control.LayoutPreset, r: Rect2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x
	c.offset_bottom = r.position.y + r.size.y


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = UiFonts.BOLD
	t.default_font_size = SMALL
	t.set_constant(&"line_spacing", &"Label", UiFonts.LINE_GAP)
	return t


## Número flotante pequeño (negrita de 10 px) o grande (título de 12 px).
## Color y tamaño del número de recoger según lo que vale: cian lo pequeño, dorado y grande
## desde un fragmento grande.
static func _collect_style(f: Label, worth: int) -> void:
	f.add_theme_color_override(&"font_color", C_GOLD if worth >= COLLECT_BIG_WORTH else C_CYAN)
	_floater_style(f, worth >= COLLECT_BIG_WORTH)


static func _floater_style(f: Label, big: bool) -> void:
	f.add_theme_font_override(&"font", UiFonts.TITLE if big else UiFonts.BOLD)
	f.add_theme_font_size_override(&"font_size", UiFonts.HEAD if big else SMALL)


func _label(
	text: String, font_size: int, color: Color, align: HorizontalAlignment, bold: bool = false
) -> Label:
	var l := Label.new()
	l.text = tr(text)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", font_size)
	if bold:
		l.add_theme_font_override(&"font", UiFonts.TITLE)
	l.add_theme_color_override(&"font_color", color)
	UiFonts.outline(l, C_SHADOW)
	add_child(l)
	return l


## 1234567 -> "1.234.567".
static func format_int(v: int) -> String:
	var s: String = str(absi(v))
	var out: String = ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


func _on_essence_changed(essence: int, _total: int) -> void:
	_target_essence = essence
	_essence_punch = 1.0


## Apuntar a un fragmento: las primeras veces "[F] RECOGER ASTILLA"; después sólo la tecla
## pequeña bajo la mira y, cuando ya es costumbre, nada (el fragmento ya brilla al apuntarlo).
func _on_shard_targeted(type: ShardType) -> void:
	var mode: int = (
		Guidance.prompt_mode(
			GameState.progression.times(&"pickup"), GUIDE.pickup_learn, GUIDE.pickup_forget
		)
		if type
		else Guidance.Prompt.NONE
	)
	if type and type.id == CoreTears.TEAR_TYPE.id and GameState.progression.tears_total < 3:
		# Las primeras Lágrimas del Núcleo se nombran siempre: son raras y no van a la bolsa.
		mode = Guidance.Prompt.FULL
	_pickup_prompt.visible = mode == Guidance.Prompt.FULL
	_pickup_key.shown = mode == Guidance.Prompt.ICON
	if _pickup_prompt.visible:
		_pickup_prompt.text = tr("[F] RECOGER %s") % tr(type.display_name).to_upper()
		if type.value > 0:
			_pickup_prompt.text += "  +" + format_int(GameState.shard_value(type))


func _on_shard_collected(type: ShardType, _count: int, at: Vector3) -> void:
	# El número es lo que vale en maná, no cuántos: un fragmento grande tiene que lucir más que
	# una astilla (antes las dos decían "+1").
	var worth: int = GameState.shard_value(type)
	var j: int = _collect_floater
	if (
		j >= 0
		and _floaters[j].visible
		and _floaters[j].text == _collect_text
		and _floater_age[j] < 0.4
		and _floater_pos[j].distance_to(at + Vector3.UP * 0.3) < 2.0
	):
		# Llega otro al mismo sitio enseguida: el número sube en vez de amontonar textos.
		_collect_count += 1
		_collect_worth += worth
		_floaters[j].text = (
			"%d %s  +%s" % [_collect_count, tr("FRAGMENTOS"), format_int(_collect_worth)]
		)
		_collect_text = _floaters[j].text
		_collect_style(_floaters[j], _collect_worth)
		_floater_age[j] = 0.0
		return
	var i: int = _floater_next
	_floater_next = (_floater_next + 1) % FLOATERS
	_collect_floater = i
	_collect_count = 1
	_collect_worth = worth
	var f: Label = _floaters[i]
	f.text = "%s  +%s" % [tr(type.display_name).to_upper(), format_int(worth)]
	_collect_text = f.text
	_collect_style(f, worth)
	_floater_pos[i] = at + Vector3.UP * 0.3
	_floater_age[i] = 0.0
	f.visible = true


func _on_impact(hit: SpellHit) -> void:
	# El título dice en qué capa del cristal se está golpeando (se llega a ellas excavando). Los
	# golpes que no son del jugador (rayo del Pilón) sólo enseñan su número.
	if hit.by_player and hit.layer != _shown_layer:
		_shown_layer = hit.layer
		_set_layer_title(GameState.LAYERS[hit.layer])
	var i: int = _floater_next
	_floater_next = (_floater_next + 1) % FLOATERS
	var f: Label = _floaters[i]
	f.text = ("-%d  " + tr("¡RESONANTE!")) % hit.damage if hit.resonant else "-%d" % hit.damage
	# Un hechizo que aún no tiene nivel para morder del todo esa capa: el número sale apagado.
	var dull: bool = hit.level < GameState.LAYERS[hit.layer].full_level
	var col: Color = C_GOLD if hit.resonant else C_TEXT
	f.add_theme_color_override(&"font_color", col.lerp(C_DULL, 0.6) if dull else col)
	_floater_style(f, hit.resonant)
	_floater_pos[i] = hit.position + hit.normal * 0.6
	_floater_age[i] = 0.0
	f.visible = Settings.damage_numbers
	if not hit.by_player:
		return
	# Sin carteles en el centro (2026-12-05, molestaban a cada rato): el número flotante ya dice
	# si fue resonante o si la zona estaba debilitada.
	if hit.weakened and not hit.resonant:
		f.text = "-%d  x%s" % [hit.damage, str(roundi(hit.weak_mult))]
		f.add_theme_color_override(&"font_color", Color("#a5f0ff"))
		_floater_style(f, true)


func _on_streak_changed(streak: int) -> void:
	if streak <= 1:
		# 0 llega justo después de romperse la racha: dejamos que el texto se desvanezca.
		if streak == 1:
			_streak.visible = false
		return
	_streak.visible = true
	_streak.text = "x%d" % streak
	# Racha ardiente (Don del Renacer): cuánto daño de más da la racha.
	var fury: float = GameState.legacy.fury_mult(streak, GameState.BALANCE.legacy_fury_full_streak)
	if fury > 1.005:
		_streak.text += "  " + tr("FURIA +%d %%") % roundi((fury - 1.0) * 100.0)
	var idx: int = clampi(int(log(float(streak)) / log(2.6)) - 1, 0, STREAK_COLORS.size() - 1)
	_streak.add_theme_color_override(&"font_color", STREAK_COLORS[idx])
	_streak_punch = 1.0
	_streak_fade = 1.0


## Los hitos de racha ya no ponen cartel: el contador de racha da el golpe.
func _on_streak_milestone(_streak: int) -> void:
	_streak_punch = 1.6


func _on_streak_broken(_final: int) -> void:
	_streak_fade = 0.999


## GDD 10: pausa breve, el nombre del hechizo en grande y fanfarria corta.
func _on_recipe_discovered(recipe: SpellRecipe) -> void:
	_discovery_name.text = tr(recipe.display_name).to_upper()
	var tint: Color = recipe.tier.color_glow if recipe.tier else C_FIRE
	_discovery_name.add_theme_color_override(&"font_color", tint.lerp(C_GOLD, 0.25))
	_discovery_title.visible = true
	_discovery_name.visible = true
	_discovery_time = DISCOVERY_SEC
	var found: int = GameState.progression.discovered_recipes.size()
	var total: int = SpellCaster.RECIPES.size() + StaffCombos.triples().size()
	var triple: bool = recipe.is_triple()
	_discovery_title.text = (
		(tr("¡COMBINACIÓN TRIPLE!") if triple else tr("¡COMBINACIÓN NUEVA!"))
		+ "   "
		+ tr("%d / %d  ·  B LIBRO") % [found, total]
	)
	AudioDirector.play_sfx(DISCOVERY_SFX, -2.0)
	# Las triples se celebran un poco más (el tiempo se para más y suena el acorde del báculo).
	HitStop.trigger(get_tree(), 0.34 if triple else 0.22, 0.15)
	if triple:
		AudioDirector.play_sfx(SpellCaster.TRIPLE_SFX, -4.0, 1.12)


## Lo único que sale en el centro: el nombre del combinado que juntas, pequeño y breve.
func _on_combine_started(recipe: SpellRecipe) -> void:
	if recipe:
		_show_banner(tr(recipe.display_name).to_upper(), recipe.circle_color.lerp(C_GOLD, 0.35))


func _show_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override(&"font_color", color)
	_banner.visible = true
	_banner_time = 1.2


func _process(delta: float) -> void:
	var captured: bool = force_captured_look or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_prompt.visible = not captured and not FreeMouse.active and not mouse_screen_open()
	# Con un libro abierto, el HUD del bucle (Pilón, bolsa, manos) asomaba por los bordes.
	_loop.visible = (
		not _grimoire.is_open
		and not _book.is_open
		and not mirror_screen.is_open
		and not rune_screen.is_open
		and not menu.is_open()
	)
	_crosshair.visible = captured and not menu.is_open()
	var hide_top: bool = (
		_loop.intro or _grimoire.is_open or mirror_screen.is_open or rune_screen.is_open
	)
	_essence.visible = not hide_top
	_essence_title.visible = not hide_top
	_update_menu_hint(captured and not menu.is_open(), delta)
	# Esencia: el número baja rodando y el texto da un golpe de escala y color.
	if absf(_shown_essence - _target_essence) > 0.01:
		_shown_essence = lerpf(_shown_essence, float(_target_essence), 1.0 - exp(-delta * 14.0))
		if absf(_shown_essence - _target_essence) < 0.5:
			_shown_essence = _target_essence
		_essence.text = format_int(roundi(_shown_essence))
	_essence_punch = maxf(0.0, _essence_punch - delta * 6.0)
	_essence.scale = Vector2.ONE * (1.0 + _essence_punch * 0.18)
	_essence.add_theme_color_override(&"font_color", C_TEXT.lerp(C_CYAN, _essence_punch))
	# Racha.
	_streak_punch = maxf(0.0, _streak_punch - delta * 7.0)
	_streak.scale = Vector2.ONE * (1.0 + _streak_punch * 0.45)
	if _streak_fade < 1.0:
		_streak_fade = maxf(0.0, _streak_fade - delta * 2.5)
		_streak.modulate.a = _streak_fade
		if _streak_fade <= 0.0:
			_streak.visible = false
			_streak.modulate.a = 1.0
			_streak_fade = 1.0
	# Aviso grande.
	if _banner_time > 0.0:
		_banner_time -= delta
		var k: float = clampf(_banner_time / 1.2, 0.0, 1.0)
		_banner.scale = Vector2.ONE * (1.0 + pow(k, 6.0) * 0.15)
		_banner.modulate.a = clampf(_banner_time / 0.3, 0.0, 1.0)
		if _banner_time <= 0.0:
			_banner.visible = false
	_update_discovery(delta)
	_update_floaters(delta)
	# FPS (Opciones o menú de depuración): el texto sólo se rehace cuando cambia el número.
	_fps.visible = Settings.show_fps
	if _fps.visible:
		var fps: int = roundi(Engine.get_frames_per_second())
		if fps != _shown_fps:
			_shown_fps = fps
			_fps.text = "%d FPS" % fps


## "ESC: MENÚ Y OPCIONES" mientras se juega, hasta que se abra el menú por primera vez (o
## pasen MENU_HINT_SEC de juego en esta sesión). Entra y sale fundiéndose.
func _update_menu_hint(playing: bool, delta: float) -> void:
	if not show_menu_hint or Settings.menu_hint_seen or _menu_hint_t >= MENU_HINT_SEC:
		_menu_hint.visible = false
		return
	if playing:
		_menu_hint_t += delta
	var a: float = (
		clampf(_menu_hint_t / 0.6, 0.0, 1.0) * clampf(MENU_HINT_SEC - _menu_hint_t, 0.0, 1.0)
	)
	_menu_hint.visible = playing and a > 0.0
	_menu_hint.modulate.a = a


## El nombre entra grande y con rebote, se queda y se desvanece. Tiempo real: el aviso
## llega con un hit-stop y no debe congelarse con él.
func _update_discovery(_delta: float) -> void:
	if _discovery_time <= 0.0:
		return
	_discovery_time -= get_process_delta_time() / maxf(Engine.time_scale, 0.01)
	var age: float = DISCOVERY_SEC - _discovery_time
	var pop: float = clampf(age / 0.25, 0.0, 1.0)
	# Rebote: sale al 160 %, se pasa un poco hacia abajo y se asienta en el 100 %.
	var s: float = 1.0 + 0.6 * (1.0 - pop) * cos(pop * PI * 1.5)
	_discovery_name.scale = Vector2.ONE * snappedf(s, 0.125)
	var a: float = clampf(_discovery_time / 0.5, 0.0, 1.0)
	_discovery_name.modulate.a = a
	_discovery_title.modulate.a = a
	if _discovery_time <= 0.0:
		_discovery_title.visible = false
		_discovery_name.visible = false


func _update_floaters(delta: float) -> void:
	if _camera == null:
		return
	for i: int in FLOATERS:
		if _floater_age[i] < 0.0:
			continue
		_floater_age[i] += delta
		var t: float = _floater_age[i]
		var f: Label = _floaters[i]
		var world: Vector3 = _floater_pos[i] + Vector3.UP * (t * 1.6 - t * t * 0.6)
		if t > 0.9 or _camera.is_position_behind(world):
			_floater_age[i] = -1.0
			f.visible = false
			continue
		var screen: Vector2 = _camera.unproject_position(world)
		f.position = (screen - f.size * 0.5).round()
		f.modulate.a = clampf((0.9 - t) / 0.3, 0.0, 1.0)
