class_name HudLoop
extends Control
## HUD del bucle de juego (GDD 10.2): panel del mago arriba a la izquierda (con la barra del Pilón
## debajo sólo cuando importa, ver `PylonBar`), maná y bolsa abajo a la derecha, avisos encima de
## la barra de hechizos (`SpellBar`, que lleva también la recarga), el aviso de la tecla junto a
## la mira (entero sólo mientras no se sabe, ver `Guidance.prompt_mode`) y la guía de objetivos
## (`ObjectiveGuide`), que dice adónde ir. Los números ruedan y la bolsa llena late en oro.
## Dibujado a píxel entero con las fuentes pixel del HUD.

const BAG_FULL_SFX: AudioStream = preload("res://audio/sfx/sfx_bag_full_01.ogg")
const AVAILABLE_SFX: AudioStream = preload("res://audio/sfx/sfx_guide_new_01.ogg")
const DEF: GuidanceDef = preload("res://data/ui/guidance.tres")
const C_TEXT := Color("#f2f6ff")
const C_SHADOW := Color("#14183a")
const C_CYAN := Color("#a5dae5")
const C_GOLD := Color("#ffd27a")
const C_PINK := Color("#ff7ad9")
const C_DEEP := Color("#654fae")
const SMALL: int = UiFonts.SMALL
const LINE: int = UiFonts.LINE
## Altura de la línea del maná (y de su gota).
const MANA_Y: int = 336
const MANA_ICON: PackedStringArray = [
	"...#....", "..###...", "..###...", ".##+##..", ".#+####.", ".#+####.", "..####..", "........"
]
const SHARD_ICON: PackedStringArray = [
	"...#....", "..#+#...", "..#+#...", ".#+##...", ".#+###..", ".####...", "..##....", "........"
]
const HINT_SEC: float = 2.4
## Segundos que se enseña lo que vale la bolsa tras recoger algo.
const WORTH_SEC: float = 2.5

## Dentro de la casucha, antes de abrir la puerta: el Pilón aún no se conoce.
var intro: bool = false:
	set(v):
		intro = v
		if _pylon_bar:
			_pylon_bar.process_mode = PROCESS_MODE_DISABLED if v else PROCESS_MODE_INHERIT
		if wizard:
			wizard.visible = not v
		if _guide:
			_guide.suppressed = v
		if stations:
			stations.suppressed = v
		queue_redraw()
## Modo de defensa del castillo: ni Pilón, ni bolsa, ni Lágrimas, ni guía; sólo mago, maná y avisos.
var defense: bool = false:
	set(v):
		defense = v
		for c: CanvasItem in [_pylon_bar, _bag, _tears]:
			c.visible = not v
			c.process_mode = PROCESS_MODE_DISABLED if v else PROCESS_MODE_INHERIT
		_guide.suppressed = v
		stations.suppressed = v
## Iconos de las estaciones del valle, de lejos (ver StationIcons).
var stations: StationIcons
## El mago: retrato, rango y Reserva, arriba a la izquierda.
var wizard: WizardPanel
var _camera: Camera3D
var _pylon_bar: PylonBar
var _mana: Label
var _mana_gain: Label
var _bag: Label
var _hint: Label
var _prompt: Label
## La tecla pequeña que queda cuando la acción ya se sabe.
var _key: KeyHint
var _guide: ObjectiveGuide
## Lágrimas del Núcleo, a la izquierda del maná.
var _tears: TearCounter
var _shown_mana: float = 0.0
var _mana_punch: float = 0.0
var _gain: int = 0
var _gain_t: float = 0.0
var _bag_punch: float = 0.0
var _worth_t: float = 0.0
var _bag_full_t: float = 0.0
var _hint_t: float = 0.0
var _hint_queue: Array[Array] = []
var _bag_full_cooldown: float = 0.0
var _had_available: bool = false
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mana = _label("", UiFonts.HEAD, C_TEXT, Rect2(452, MANA_Y, 176, UiFonts.HEAD_LINE), 2, true)
	_mana_gain = _label("", SMALL, C_PINK, Rect2(452, 302, 176, LINE), 2)
	_bag = _label("", SMALL, C_TEXT, Rect2(428, 314, 200, LINE), 2)
	# Avisos discretos abajo (2026-12-05): en el centro, en grande y a cada rato molestaban; el
	# centro queda para los nombres de los hechizos. Justo encima de la barra de hechizos.
	_hint = _label("", UiFonts.SMALL, C_GOLD, Rect2(120, 302, 400, 12), 1, false)
	_hint.pivot_offset = Vector2(200, 6)
	_hint.visible = false
	_prompt = _label("", SMALL, C_GOLD, Rect2(70, 214, 500, LINE), 1)
	_key = KeyHint.new()
	_key.name = "KeyHint"
	_key.position = Vector2(313, 200)
	add_child(_key)
	_guide = ObjectiveGuide.new()
	_guide.name = "Guide"
	_guide.suppressed = intro
	add_child(_guide)
	move_child(_guide, 0)
	stations = StationIcons.new()
	stations.name = "Stations"
	stations.suppressed = intro
	stations.guide = _guide
	add_child(stations)
	move_child(stations, 0)
	wizard = WizardPanel.new()
	wizard.name = "Wizard"
	wizard.position = Vector2(6, 5)
	wizard.visible = not intro
	add_child(wizard)
	_pylon_bar = PylonBar.new()
	_pylon_bar.name = "PylonBar"
	_pylon_bar.position = Vector2(6, 54)
	if intro:
		_pylon_bar.process_mode = PROCESS_MODE_DISABLED
	add_child(_pylon_bar)
	_tears = TearCounter.new()
	_tears.name = "Tears"
	add_child(_tears)
	Events.shard_delivered.connect(_on_delivered)
	Events.bag_changed.connect(_on_bag_changed)
	Events.bag_full.connect(_on_bag_full)
	Events.hint.connect(_push_hint)
	# El bucle lo enseña el Tutorial (ui/tutorial.gd); estos avisos quedan para partidas que lo
	# saltaron (demo) y aún no han entregado nada.
	if (
		GameState.progression.pylon_progress == 0
		and GameState.progression.tutorial_step == Tutorial.Step.DONE
	):
		Events.spell_impacted.connect(_on_first_impact, CONNECT_ONE_SHOT)
		Events.shard_collected.connect(_on_first_collect, CONNECT_ONE_SHOT)
	_shown_mana = GameState.progression.mana
	_had_available = _guide.has_new_upgrade()
	if GameState.direct_send_returned > 0:
		_tell_direct_send_returned()


## Una vez por partida vieja, cuando ya se ve el valle.
func _tell_direct_send_returned() -> void:
	while LoadingCover.current != null:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_push_hint(
		(
			tr("EL ENVÍO DIRECTO ES AHORA LA ÚLTIMA MEJORA: +%d DE MANÁ")
			% GameState.direct_send_returned
		),
		C_GOLD
	)
	GameState.direct_send_returned = 0


func _on_first_impact(_hit: SpellHit) -> void:
	if GameState.progression.times(&"pickup") < DEF.pickup_learn:
		_push_hint(tr("¡RECOGE LOS FRAGMENTOS CON [F]!"), C_CYAN)


func _on_first_collect(_type: ShardType, _count: int, _at: Vector3) -> void:
	_push_hint(tr("¡LLÉVALOS AL PILÓN DE MANÁ!"), C_PINK)


func bind(camera: Camera3D) -> void:
	_camera = camera
	_guide.bind(camera)
	stations.camera = camera
	_tears.bind(camera)


## Dónde está ahora cada cosa que se puede tocar con el ratón suelto (vacío: no se ve).
func wizard_rect() -> Rect2:
	return Rect2(wizard.position, wizard.size) if wizard.visible else Rect2()


## La barra de la Reserva, debajo del rango.
func reserve_rect() -> Rect2:
	if not wizard.visible:
		return Rect2()
	return Rect2(wizard.position + WizardPanel.BAR_POS - Vector2(2, 1), Vector2(112, 12))


func pylon_rect() -> Rect2:
	return Rect2(_pylon_bar.position, _pylon_bar.size) if _pylon_bar.visible else Rect2()


func bag_rect() -> Rect2:
	var w: float = maxf(_text_w(_bag) + 16.0, 104.0)
	return Rect2(632.0 - w, _bag.position.y, w, 19.0)


func mana_rect() -> Rect2:
	var w: float = _mana_text_width() + 28.0
	return Rect2(632.0 - w, MANA_Y - 2.0, w, UiFonts.HEAD_LINE + 4.0)


func _on_delivered(value: int) -> void:
	_mana_punch = 1.0
	_gain = _gain + value if _gain_t > 0.0 else value
	_gain_t = 1.2


func _on_bag_changed(_count: int, _capacity: int) -> void:
	_bag_punch = 1.0
	_worth_t = WORTH_SEC


func _on_bag_full() -> void:
	_bag_full_t = 0.6
	if _bag_full_cooldown <= 0.0:
		_bag_full_cooldown = 1.6
		AudioDirector.play_sfx(BAG_FULL_SFX, -4.0)
		# Las primeras veces se dice con palabras; luego basta el sonido, la bolsa que late y la
		# guía, que ya apunta al Tragón.
		if GameState.progression.learn(&"bag_full") <= DEF.bag_full_hints:
			_push_hint(tr("¡BOLSA LLENA! AL TRAGÓN"), C_PINK)


func _push_hint(text: String, color: Color) -> void:
	# Si ya se está mostrando el mismo aviso, sólo se alarga.
	if _hint.visible and _hint.text == text:
		_hint_t = maxf(_hint_t, HINT_SEC * 0.6)
		return
	# Un aviso nuevo del mismo tema (lo de antes de los dos puntos: "BÁCULO: ...", "EL CIELO AÚN
	# RUGE: ...") sustituye al viejo en vez de hacer cola: al girar la gema varias veces seguidas
	# sólo se lee la última.
	var key: String = _hint_key(text)
	for i: int in range(_hint_queue.size() - 1, -1, -1):
		if _hint_key(str(_hint_queue[i][0])) == key:
			_hint_queue.remove_at(i)
	if _hint.visible and _hint_key(_hint.text) == key:
		_hint.text = text
		_hint.add_theme_color_override(&"font_color", color)
		_hint_t = HINT_SEC
		return
	_hint_queue.append([text, color])
	if not _hint.visible:
		_next_hint()


## Tema de un aviso: lo que va antes de los dos puntos (o el aviso entero).
static func _hint_key(text: String) -> String:
	var at: int = text.find(":")
	return text.substr(0, at) if at > 0 else text


func _next_hint() -> void:
	if _hint_queue.is_empty():
		_hint.visible = false
		return
	var h: Array = _hint_queue.pop_front()
	_hint.text = h[0]
	var color: Color = h[1]
	_hint.add_theme_color_override(&"font_color", color)
	_hint.visible = true
	_hint_t = HINT_SEC


func _process(delta: float) -> void:
	_t += delta
	var prog: Progression = GameState.progression
	# Maná que rueda y da un golpe al subir.
	_shown_mana = lerpf(_shown_mana, float(prog.mana), 1.0 - exp(-delta * 10.0))
	if absf(_shown_mana - prog.mana) < 0.5:
		_shown_mana = prog.mana
	_mana.text = Hud.format_int(roundi(_shown_mana))
	_mana_punch = maxf(0.0, _mana_punch - delta * 5.0)
	_mana.add_theme_color_override(&"font_color", C_TEXT.lerp(C_PINK, _mana_punch))
	_mana.position.y = MANA_Y - roundi(_mana_punch * 2.0)
	_tears.right_x = 452.0 + 176.0 - _mana_text_width() - 22.0 - 10.0
	_tears.y = MANA_Y
	_gain_t = maxf(0.0, _gain_t - delta)
	_mana_gain.visible = _gain_t > 0.0
	_mana_gain.text = "+%s" % Hud.format_int(_gain)
	_mana_gain.position.y = 302 - roundi((1.2 - _gain_t) * 6.0)
	# Bolsa.
	var count: int = prog.bag_count()
	var cap: int = GameState.bag_capacity()
	_bag_punch = maxf(0.0, _bag_punch - delta * 5.0)
	_bag_full_t = maxf(0.0, _bag_full_t - delta)
	_bag_full_cooldown = maxf(0.0, _bag_full_cooldown - delta)
	_worth_t = maxf(0.0, _worth_t - delta)
	var full: bool = count >= cap
	# Lo que vale la bolsa en maná (un fragmento grande ocupa un hueco como una astilla pero vale
	# mucho más): sólo al recoger algo y con la bolsa llena.
	if full:
		_bag.text = tr("BOLSA ¡LLENA!  ·  VALE %s") % Hud.format_int(bag_worth())
	elif count > 0 and _worth_t > 0.0:
		_bag.text = tr("%d / %d  ·  VALE %s") % [count, cap, Hud.format_int(bag_worth())]
	else:
		_bag.text = "%d / %d" % [count, cap]
	var bag_col: Color = C_TEXT.lerp(C_CYAN, _bag_punch)
	if full:
		bag_col = C_GOLD if fmod(_t, 0.6) < 0.35 else C_PINK
	_bag.add_theme_color_override(&"font_color", bag_col)
	_bag.position.x = 428 + roundi(sin(_bag_full_t * 60.0) * 3.0 * (_bag_full_t / 0.6))
	# Avisos.
	if _hint.visible:
		_hint_t -= delta
		var age: float = HINT_SEC - _hint_t
		_hint.scale = Vector2.ONE * (1.0 + 0.08 * maxf(0.0, 1.0 - age / 0.15))
		_hint.modulate.a = clampf(_hint_t / 0.35, 0.0, 1.0)
		if _hint_t <= 0.0:
			_next_hint()
	_update_prompt()
	# Mejora nueva (no vista en el Grimorio): campanita y aviso una vez cuando aparece. Durante
	# el tutorial ya lo dice el panel.
	var available: bool = _guide.has_new_upgrade()
	if (
		available
		and not _had_available
		and not defense
		and prog.tutorial_step == Tutorial.Step.DONE
	):
		AudioDirector.play_sfx(AVAILABLE_SFX, -2.0)
		_push_hint(tr("¡MEJORA DISPONIBLE!  TAB: MIRA AL CIELO"), C_GOLD)
	_had_available = available
	queue_redraw()


## Aviso de la tecla junto a la mira: Tragón, puerta de la casucha, atril del Santuario,
## Espejo del Archimago, Mesa de Runas o Vitrina del Báculo.
## Entero mientras no se sabe; luego sólo la tecla pequeña y, al final, nada.
func _update_prompt() -> void:
	_prompt.visible = false
	_key.shown = false
	if _camera == null:
		return
	var pylon: ManaPylon = get_tree().get_first_node_in_group(&"mana_pylon") as ManaPylon
	var glutton: CrystalGlutton = pylon.glutton() if pylon else null
	if glutton and glutton.player_in_range():
		_show_prompt(glutton.prompt(), glutton.prompt_icon())
	var hut: ApprenticeHut = get_tree().get_first_node_in_group(&"apprentice_hut") as ApprenticeHut
	if hut and hut.player_can_open():
		_show_prompt(hut.prompt(), false)
	var sanctum: Sanctum = get_tree().get_first_node_in_group(&"sanctum") as Sanctum
	if sanctum and sanctum.player_in_range():
		var mode: int = Guidance.prompt_mode(
			GameState.progression.times(&"grimoire"), DEF.grimoire_learn, DEF.grimoire_forget
		)
		var full: bool = mode == Guidance.Prompt.FULL
		_show_prompt(tr("[F] ABRIR EL GRIMORIO") if full else "", mode == Guidance.Prompt.ICON)
	var mirror: ArchmageMirror = (
		get_tree().get_first_node_in_group(&"archmage_mirror") as ArchmageMirror
	)
	if mirror and mirror.player_in_range():
		_show_prompt(mirror.prompt(), mirror.prompt_icon())
	var runes: RuneTable = get_tree().get_first_node_in_group(&"rune_table") as RuneTable
	if runes and runes.player_in_range():
		_show_prompt(runes.prompt(), runes.prompt_icon())
	var vitrine: StaffVitrine = get_tree().get_first_node_in_group(&"staff_vitrine") as StaffVitrine
	if vitrine and vitrine.player_in_range():
		_show_prompt(vitrine.prompt(), vitrine.prompt_icon())
	var doom: DoomScroll = get_tree().get_first_node_in_group(&"doom_scroll") as DoomScroll
	if doom and doom.player_in_range():
		_show_prompt(doom.prompt(), false)


func _show_prompt(text: String, icon: bool) -> void:
	if text != "":
		_prompt.visible = true
		_prompt.text = text
		_key.shown = false
	elif icon and not _prompt.visible:
		_key.shown = true


func _draw() -> void:
	_draw_levitation()
	_draw_icon(MANA_ICON, Vector2(452 + 176 - _mana_text_width() - 22, MANA_Y), 2, C_PINK)
	if not defense:
		_draw_bag()


## Carga de levitación: una barrita bajo la mirilla, sólo mientras se vuela o se recarga.
func _draw_levitation() -> void:
	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.levitation_max <= 0.0:
		return
	var k: float = player.fuel_ratio()
	if not player.levitating and k >= 0.999:
		return
	var r := Rect2(300, 196, 40, 4)
	draw_rect(r.grow(1), C_SHADOW)
	draw_rect(r, Color(C_SHADOW, 0.6))
	var col: Color = C_CYAN.lerp(C_PINK, clampf(1.0 - k * 2.0, 0.0, 1.0))
	@warning_ignore("integer_division")
	if k < 0.25 and player.levitating and int(Time.get_ticks_msec() / 120) % 2 == 0:
		col = Color.WHITE
	draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * k), r.size.y)), col)
	if player.refill_flash > 0.0:
		draw_rect(r.grow(2), Color(C_GOLD, player.refill_flash), false, 1.0)


## Maná que daría ahora todo lo que hay en la bolsa (con la Pureza y el rendimiento del cristal).
static func bag_worth() -> int:
	var total: int = 0
	for type: ShardType in ShardPool.bag_types():
		var n: int = GameState.progression.bag.get(type.bag_key(), 0)
		if n > 0:
			total += n * GameState.shard_value(type)
	return total


func _draw_bag() -> void:
	var count: int = GameState.progression.bag_count()
	var cap: int = GameState.bag_capacity()
	var right: float = 628.0
	var y: float = 328.0
	if cap <= 20:
		# Una casilla por hueco: se ve de un vistazo cuánto cabe.
		var cell: float = 6.0 if cap <= 10 else 4.0
		for i: int in cap:
			var x: float = right - (cap - i) * (cell + 1.0)
			var on: bool = i < count
			draw_rect(Rect2(x, y, cell, 3), C_SHADOW)
			draw_rect(Rect2(x, y, cell - 1, 2), C_CYAN if on else C_DEEP)
	else:
		var w: float = 100.0
		draw_rect(Rect2(right - w - 1, y - 1, w + 2, 5), C_SHADOW)
		draw_rect(Rect2(right - w, y, w * float(count) / float(cap), 3), C_CYAN)
	_draw_icon(SHARD_ICON, Vector2(right - 200 - 2 + 200 - _text_w(_bag) - 12, 317), 1, C_CYAN)


func _draw_icon(rows: PackedStringArray, at: Vector2, px: int, col: Color) -> void:
	var hi: Color = col.lightened(0.5)
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			var ch: String = row[x]
			if ch == ".":
				continue
			draw_rect(Rect2(at + Vector2(x * px + 1, y * px + 1), Vector2(px, px)), C_SHADOW)
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			var ch: String = row[x]
			if ch == ".":
				continue
			draw_rect(
				Rect2(at + Vector2(x * px, y * px), Vector2(px, px)), hi if ch == "+" else col
			)


func _mana_text_width() -> float:
	return _text_w(_mana)


func _text_w(l: Label) -> float:
	var f: Font = l.get_theme_font(&"font")
	return (
		f
		. get_string_size(
			l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size(&"font_size")
		)
		. x
	)


func _label(
	text: String, font_size: int, color: Color, r: Rect2, align: int, bold: bool = false
) -> Label:
	var l := Label.new()
	l.text = tr(text)
	l.horizontal_alignment = align as HorizontalAlignment
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", UiFonts.TITLE if bold else UiFonts.BOLD)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	UiFonts.outline(l, C_SHADOW)
	l.position = r.position
	l.size = r.size
	add_child(l)
	return l
