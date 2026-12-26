class_name RebirthAltar
extends Control
## Altar del Renacer (modo de mejoras permanentes). Se abre desde la pantalla final (RENACER) o
## desde la pausa. Enseña los Ecos del Cristal que gana esta partida (por lo destruido, por
## terminarla y por rapidez) y deja gastarlos en las mejoras permanentes (`LegacyPerk`) antes de
## empezar otra partida. Nada es definitivo hasta pulsar RENACER: VOLVER deja todo como estaba. Tras
## DOOM ya no hay valle al que volver: sólo queda RENACER.
## Las reglas viven en `Legacy`; aquí sólo se dibuja y se pulsa.

const BUY_SFX: AudioStream = preload("res://audio/sfx/sfx_upgrade_buy_01.ogg")
const DENY_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_deny_01.ogg")
const REBIRTH_SFX: AudioStream = preload("res://audio/sfx/sfx_ending_fanfare_01.ogg")
const LEFT := Rect2(20, 58, 196, 236)
const RIGHT := Rect2(228, 58, 392, 236)
const ROW_Y: int = 66
const ROW_H: int = 20
## Alto del rótulo de cada grupo (Dones / Herencia).
const HEAD_H: int = 15
const C_ECHO := Color("#c79bff")
const C_DIM := Color("#8a95c9")
## Filas de "esta partida" (Ecos por lo destruido, por terminarla, por rapidez y el total).
# i18n
const GAIN_KEYS: PackedStringArray = [
	"Cristal destruido", "Partida terminada", "Rapidez", "ECOS GANADOS"
]

var _draft: Legacy
var _gained: Dictionary[String, int] = {}
var _t: float = -1.0
var _leaving: float = -1.0
var _flash: PackedFloat32Array = []
var _echo_pop: float = 0.0
var _hover: int = -1
var _title: Label
var _subtitle: Label
var _head: Label
var _group_heads: Array[Label] = []
var _gain_rows: Array[Label] = []
var _gain_vals: Array[Label] = []
var _echo_label: Label
var _echo_value: Label
var _desc: Label
var _names: Array[Label] = []
var _values: Array[Label] = []
var _buy: Array[Button] = []
var _back: Button
var _go: Button
## Abierto por DOOM: sin VOLVER.
var _final: bool = false


func _ready() -> void:
	add_to_group(&"rebirth_altar")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = GameMenu.make_theme()
	_title = _label(UiFonts.TITLE, UiFonts.HEAD, GameMenu.C_GOLD_LIGHT, Rect2(0, 16, 640, 16))
	_subtitle = _label(UiFonts.BODY, UiFonts.SMALL, GameMenu.C_CYAN, Rect2(0, 36, 640, 12))
	_head = _label(
		UiFonts.BOLD,
		UiFonts.SMALL,
		GameMenu.C_GOLD_LIGHT,
		Rect2(LEFT.position + Vector2(10, 10), Vector2(176, 12))
	)
	for i: int in 4:
		var y: float = LEFT.position.y + 28 + i * 15 + (4 if i == 3 else 0)
		var row: Label = _label(
			UiFonts.BODY,
			UiFonts.SMALL,
			GameMenu.C_TEXT if i == 3 else C_DIM,
			Rect2(LEFT.position.x + 12, y, 130, 12)
		)
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_gain_rows.append(row)
		var val: Label = _label(
			UiFonts.BOLD, UiFonts.SMALL, C_ECHO, Rect2(LEFT.position.x + 130, y, 54, 12)
		)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_gain_vals.append(val)
	_echo_label = _label(
		UiFonts.BOLD,
		UiFonts.SMALL,
		GameMenu.C_CYAN,
		Rect2(LEFT.position + Vector2(0, 104), Vector2(LEFT.size.x, 12))
	)
	_echo_value = _label(
		UiFonts.LOGO, 24, C_ECHO, Rect2(LEFT.position + Vector2(0, 118), Vector2(LEFT.size.x, 30))
	)
	_desc = _label(
		UiFonts.BODY,
		UiFonts.SMALL,
		GameMenu.C_TEXT,
		Rect2(LEFT.position + Vector2(12, 158), Vector2(172, 70))
	)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	for g: int in 2:
		var gh: Label = _label(
			UiFonts.BOLD,
			UiFonts.SMALL,
			GameMenu.C_GOLD_LIGHT if g == 0 else GameMenu.C_CYAN,
			Rect2(RIGHT.position.x + 12, _group_y(g) + 2, RIGHT.size.x - 24, 12)
		)
		gh.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_group_heads.append(gh)
	for i: int in GameState.LEGACY_PERKS.size():
		var y: float = _row_y(i)
		var n: Label = _label(
			UiFonts.BOLD,
			UiFonts.SMALL,
			GameMenu.C_TEXT,
			Rect2(RIGHT.position.x + 32, y + 4, 122, 12)
		)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		n.clip_text = true
		_names.append(n)
		var v: Label = _label(
			UiFonts.BODY,
			UiFonts.SMALL,
			GameMenu.C_CYAN,
			Rect2(RIGHT.position.x + 190, y + 4, 134, 12)
		)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.clip_text = true
		_values.append(v)
		var b := Button.new()
		b.position = Vector2(RIGHT.end.x - 68, y + 1)
		b.size = Vector2(60, 18)
		b.custom_minimum_size = Vector2(60, 18)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_buy_perk.bind(i))
		b.mouse_entered.connect(_set_hover.bind(i))
		b.focus_entered.connect(_set_hover.bind(i))
		add_child(b)
		_buy.append(b)
		_flash.append(0.0)
	_back = _bottom_button(Vector2(196, 306), cancel)
	_go = _bottom_button(Vector2(332, 306), confirm)
	_go.add_theme_color_override(&"font_color", GameMenu.C_GOLD_LIGHT)
	visible = false
	Events.locale_changed.connect(_refresh)


## Fila de la mejora `i`: los Dones primero, luego la Herencia, cada grupo bajo su rótulo.
static func _row_y(i: int) -> float:
	var perk: LegacyPerk = Legacy.PERKS[i]
	var y: float = _group_y(perk.group) + HEAD_H
	for k: int in i:
		if Legacy.PERKS[k].group == perk.group:
			y += ROW_H
	return y


## Rótulo del grupo `g` (0 Dones, 1 Herencia).
static func _group_y(g: int) -> float:
	if g == 0:
		return ROW_Y
	var gifts: int = 0
	for p: LegacyPerk in Legacy.PERKS:
		if p.group == LegacyPerk.Group.GIFT:
			gifts += 1
	return ROW_Y + HEAD_H + gifts * ROW_H + 4


func is_open() -> bool:
	return visible


## Ecos que se gastan ahora (los de antes más los de esta partida).
func echoes() -> int:
	return _draft.echoes if _draft else GameState.legacy.echoes


## Abre el Altar con la partida actual cobrada en un borrador (nada cambia hasta RENACER). `final`:
## no se puede volver.
func open(final: bool = false) -> void:
	_final = final
	_back.visible = not final
	_go.position.x = 264.0 if final else 332.0
	_draft = GameState.legacy.duplicate_legacy()
	_gained = Legacy.echoes_for_run(GameState.progression, GameState.BALANCE)
	_draft.bank_run(GameState.progression, GameState.BALANCE)
	_t = 0.0
	_leaving = -1.0
	_echo_pop = 1.0
	_hover = -1
	visible = true
	modulate.a = 0.0
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Events.menu_opened.emit()
	AudioDirector.play_sfx(GameMenu.OK_SFX, -6.0)
	_refresh()
	_go.grab_focus.call_deferred()


## VOLVER: no se renace y no se gasta nada.
func cancel() -> void:
	if _leaving >= 0.0 or _final:
		return
	_draft = null
	visible = false
	_t = -1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.menu_closed.emit()


## RENACER: lo comprado se queda, se guarda y empieza otra partida con lo heredado.
func confirm() -> void:
	if _leaving >= 0.0 or _draft == null:
		return
	GameState.legacy = _draft
	GameState.reset(true)
	SaveSystem.save_game()
	_leaving = 0.0
	AudioDirector.play_sfx(REBIRTH_SFX, -2.0)
	AudioDirector.fade_theme(-60.0, 1.0)


## Compra un nivel (en el borrador) de la mejora `i`.
func _buy_perk(i: int) -> void:
	var perk: LegacyPerk = GameState.LEGACY_PERKS[i]
	if _draft == null or not _draft.buy(perk):
		AudioDirector.play_sfx(DENY_SFX, -8.0)
		return
	AudioDirector.play_sfx(BUY_SFX, -4.0, randf_range(0.95, 1.08))
	_flash[i] = 1.0
	_echo_pop = 1.0
	_refresh()


func _set_hover(i: int) -> void:
	if _hover != i:
		_hover = i
		AudioDirector.play_sfx(GameMenu.TICK_SFX, -14.0)
		_refresh_desc()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_echo_pop = maxf(0.0, _echo_pop - delta * 3.0)
	for i: int in _flash.size():
		_flash[i] = maxf(0.0, _flash[i] - delta * 2.5)
	_echo_value.scale = Vector2.ONE * (1.0 + 0.25 * _echo_pop * _echo_pop)
	_echo_value.pivot_offset = _echo_value.size * 0.5
	if _leaving >= 0.0:
		_leaving += delta
		if _leaving > 1.4:
			_leaving = -100.0
			get_tree().paused = false
			Events.menu_closed.emit()
			SceneFlow.to_game(get_tree())
	else:
		modulate.a = minf(1.0, _t / 0.35)
	queue_redraw()


## Esc vuelve (como VOLVER).
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		cancel()
	get_viewport().set_input_as_handled()


func _refresh() -> void:
	if not visible or _draft == null:
		return
	_title.text = tr("ALTAR DEL RENACER")
	_subtitle.text = (
		tr("Renacimiento %d · lo que compres aquí se queda para siempre") % _draft.rebirths
	)
	if GameState.legacy.refunded > 0:
		_subtitle.text = (
			tr("Las mejoras de antes cambiaron: te devolvemos %d Ecos para elegir de nuevo")
			% GameState.legacy.refunded
		)
	_group_heads[0].text = tr("DONES · CAMBIAN CÓMO JUEGAS")
	_group_heads[1].text = tr("HERENCIA · LO QUE TE LLEVAS")
	_head.text = tr("ESTA PARTIDA")
	var vals: Array[int] = [
		_gained.get("progress", 0),
		_gained.get("complete", 0),
		_gained.get("speed", 0),
		_gained.get("total", 0)
	]
	for i: int in GAIN_KEYS.size():
		_gain_rows[i].text = tr(GAIN_KEYS[i])
		_gain_vals[i].text = "+%d" % vals[i]
	_echo_label.text = tr("ECOS DEL CRISTAL")
	_echo_value.text = str(_draft.echoes)
	for i: int in GameState.LEGACY_PERKS.size():
		var perk: LegacyPerk = GameState.LEGACY_PERKS[i]
		var lvl: int = _draft.get_level(perk.id)
		_names[i].text = tr(perk.display_name)
		var block: StringName = _draft.purchase_block(perk)
		if lvl >= perk.get_max_level():
			_values[i].text = perk.describe_level(lvl)
			_buy[i].text = tr("MÁX")
			_buy[i].disabled = true
		else:
			_values[i].text = "> " + perk.describe_level(lvl + 1)
			_buy[i].text = tr("%d ECOS") % perk.cost_for_level(lvl)
			_buy[i].disabled = false
		_buy[i].modulate = Color.WHITE if block == &"" else Color(1, 1, 1, 0.55)
		_names[i].modulate = Color.WHITE if lvl > 0 else Color(0.75, 0.78, 0.95)
	_back.text = tr("VOLVER")
	_go.text = tr("RENACER")
	_refresh_desc()


func _refresh_desc() -> void:
	if _hover < 0 or _hover >= GameState.LEGACY_PERKS.size():
		_desc.text = tr(
			"Gasta Ecos en mejoras eternas y renace: el cristal brota entero y tú, más fuerte."
		)
		_desc.add_theme_color_override(&"font_color", C_DIM)
		return
	var perk: LegacyPerk = GameState.LEGACY_PERKS[_hover]
	var lvl: int = _draft.get_level(perk.id) if _draft else 0
	_desc.text = "%s\n\n%s" % [tr(perk.description), tr("AHORA: %s") % perk.describe_level(lvl)]
	_desc.add_theme_color_override(&"font_color", GameMenu.C_TEXT)


func _draw() -> void:
	if not visible:
		return
	for y: int in range(0, 360, 2):
		var a: float = 0.55 + 0.3 * pow(absf(y - 180.0) / 180.0, 1.4)
		draw_rect(Rect2(0, y, 640, 2), Color(GameMenu.C_BG, a))
	GameMenu.draw_panel(self, LEFT)
	GameMenu.draw_panel(self, RIGHT)
	# Filete del total.
	draw_rect(
		Rect2(LEFT.position.x + 12, LEFT.position.y + 72, 172, 1), Color(GameMenu.C_GOLD, 0.6)
	)
	if _draft == null:
		return
	for g: int in 2:
		var gy: float = _group_y(g) + 13
		var col: Color = GameMenu.C_GOLD if g == 0 else GameMenu.C_CYAN
		draw_rect(Rect2(RIGHT.position.x + 12, gy, RIGHT.size.x - 24, 1), Color(col, 0.45))
	for i: int in GameState.LEGACY_PERKS.size():
		var perk: LegacyPerk = GameState.LEGACY_PERKS[i]
		var lvl: int = _draft.get_level(perk.id)
		var y: float = _row_y(i)
		var row := Rect2(RIGHT.position.x + 6, y, RIGHT.size.x - 12, ROW_H - 1)
		if i == _hover:
			draw_rect(row, Color(GameMenu.C_PANEL_LIGHT, 0.8))
		if _flash[i] > 0.0:
			draw_rect(row, Color(perk.color, 0.45 * _flash[i]))
		_draw_icon(Vector2(RIGHT.position.x + 12, y + 2), perk, lvl > 0, _flash[i])
		# Pips de nivel.
		for k: int in perk.get_max_level():
			var p := Vector2(RIGHT.position.x + 156 + k * 7, y + 7)
			draw_rect(Rect2(p, Vector2(6, 6)), GameMenu.C_BG)
			var c: Color = perk.color if k < lvl else Color(GameMenu.C_PANEL_LIGHT, 1.0)
			draw_rect(Rect2(p + Vector2(1, 1), Vector2(4, 4)), c)
	# Destello al renacer: el violeta lo llena todo antes de volver al valle.
	if _leaving >= 0.0:
		var k: float = clampf(_leaving / 1.2, 0.0, 1.0)
		draw_rect(Rect2(0, 0, 640, 360), Color(0.95, 0.85, 1.0, k * k))


## Icono de la mejora (glifo 8x8 a x2) sobre su piedrecita; apagado si aún no tiene nivel.
func _draw_icon(at: Vector2, perk: LegacyPerk, lit: bool, flash: float) -> void:
	if perk.glyph.is_empty():
		_draw_gem(at + Vector2(8, 8), perk.color, lit, flash)
		return
	var box := Rect2(at - Vector2(1, 1), Vector2(18, 18))
	draw_rect(box.grow(1), GameMenu.C_BG)
	draw_rect(box, perk.color.darkened(0.65) if lit else Color(GameMenu.C_PANEL_LIGHT, 1.0))
	var col: Color = perk.color if lit else perk.color.darkened(0.35).lerp(C_DIM, 0.5)
	RuneGlyphs.draw(self, perk.glyph, at, 2, col.lerp(Color.WHITE, flash))


## Gema en rombo, encendida si ya tiene algún nivel.
func _draw_gem(c: Vector2, col: Color, lit: bool, flash: float) -> void:
	var r: float = 6.0 + 2.0 * flash
	var pts := PackedVector2Array(
		[c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]
	)
	draw_colored_polygon(pts, GameMenu.C_BG)
	var inner: float = r - 1.5
	var body: Color = col if lit else col.darkened(0.6)
	draw_colored_polygon(
		PackedVector2Array(
			[
				c + Vector2(0, -inner),
				c + Vector2(inner, 0),
				c + Vector2(0, inner),
				c + Vector2(-inner, 0)
			]
		),
		body
	)
	if lit:
		draw_rect(Rect2(c + Vector2(-2, -3), Vector2(2, 2)), Color(1, 1, 1, 0.85))


func _bottom_button(at: Vector2, action: Callable) -> Button:
	var b := Button.new()
	b.position = at
	b.size = Vector2(112, 20)
	b.custom_minimum_size = Vector2(112, 20)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(
		func() -> void:
			AudioDirector.play_sfx(GameMenu.OK_SFX, -10.0)
			action.call()
	)
	b.mouse_entered.connect(func() -> void: AudioDirector.play_sfx(GameMenu.TICK_SFX, -10.0))
	add_child(b)
	return b


func _label(font: Font, font_size: int, color: Color, r: Rect2) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_shadow_color", GameMenu.C_BG)
	l.add_theme_constant_override(&"shadow_offset_x", 1)
	l.add_theme_constant_override(&"shadow_offset_y", 1)
	l.position = r.position
	l.size = r.size
	add_child(l)
	return l
