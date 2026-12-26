class_name RuneScreen
extends Control
## La Mesa de Runas (GDD 4.3 y 5.3): se abre con F junto a la mesa del Santuario. Es una losa
## pequeña que entra por la derecha y deja ver el valle y la mesa de piedra (donde las runas bajan
## a sus ranuras de verdad). Arriba, las ranuras; en medio, las cinco runas como piedrecitas con
## su glifo y sus niveles; abajo, la ficha de la runa elegida (qué hace ahora y al subirla) con
## MEJORAR e INSCRIBIR / BORRAR. Inscribirlas es elegir: sólo cuentan tantas como ranuras (una al
## 10 % del Pilón; más se compran desde el 25 %). Al aprender una runa con una ranura libre se
## inscribe sola: el glifo vuela a su ranura, destella y suena; borrar la vacía.
## Ratón: clic en una runa la elige, MEJORAR / INSCRIBIR, clic en una ranura (borra o compra).
## Teclado: izquierda / derecha eligen, Enter inscribe o borra, Espacio mejora; F, Esc, Tab cierran.

const OPEN_SFX: AudioStream = preload("res://audio/sfx/sfx_rune_table_open_01.ogg")
const CLOSE_SFX: AudioStream = preload("res://audio/sfx/sfx_rune_table_close_01.ogg")
const BUY_SFX: AudioStream = preload("res://audio/sfx/sfx_rune_buy_01.ogg")
const INSCRIBE_SFX: AudioStream = preload("res://audio/sfx/sfx_rune_inscribe_01.ogg")
const ERASE_SFX: AudioStream = preload("res://audio/sfx/sfx_rune_erase_01.ogg")
const DENY_SFX: AudioStream = preload("res://audio/sfx/sfx_spark_fizzle_01.ogg")
const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
const C_SHADOW := Color("#14102a")
const C_STONE := Color("#241d3d")
const C_STONE_LIGHT := Color("#3b3160")
const C_EDGE := Color("#5a4f8a")
const C_GOLD := Color("#d8a23a")
const C_GOLD_LIGHT := Color("#ffd27a")
const C_TEXT := Color("#f2f6ff")
const C_SOFT := Color("#a5b4e6")
const C_DIM := Color("#6f6890")
const C_RED := Color("#ff7a7a")
const C_PINK := Color("#ff7ad9")
## La losa: a la derecha, a media altura, sin tapar el centro de la pantalla.
const PANEL := Rect2(402, 52, 224, 256)
const SLOT_Y: float = 92.0
const SLOT_GAP: float = 46.0
const SLOT_R: float = 12.0
const TILE_Y: float = 126.0
const TILE: float = 32.0
const TILE_GAP: float = 41.0
const CARD_Y: float = 178.0
const BTN_Y: float = 262.0
const BTN := Vector2(98, 15)
## Lo que tarda el glifo en volar a su ranura (s) y lo que entra la losa desde la derecha (px).
const FLY_SEC: float = 0.3
const SLIDE_PX: float = 40.0
const SPARKS: int = 32

var is_open: bool = false
var selected: int = 0

var _t: float = 0.0
var _open_t: float = 0.0
var _closing: bool = false
var _hover: int = -1
var _hover_btn: int = -1
var _hover_slot: int = -1
var _title: Label
var _mana: Label
var _slot_cap: Label
var _name: Label
var _tag: Label
var _desc: Label
var _effect: Label
var _next: Label
var _buy_label: Label
var _ink_label: Label
var _message: Label
var _footer: Label
var _pulse: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0, 0])
var _slot_flash: PackedFloat32Array = PackedFloat32Array([0, 0, 0])
var _sel_t: float = 1.0
var _fly_def: RuneDef
var _fly_from := Vector2.ZERO
var _fly_to := Vector2.ZERO
var _fly_t: float = 1.0
var _spark_pos: PackedVector2Array = PackedVector2Array()
var _spark_vel: PackedVector2Array = PackedVector2Array()
var _spark_life: PackedFloat32Array = PackedFloat32Array()
var _spark_col: PackedColorArray = PackedColorArray()
var _next_spark: int = 0
var _message_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Sólo la losa recoge el ratón: el resto de la pantalla sigue viéndose (y no hace nada).
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var px: float = PANEL.position.x
	var w: float = PANEL.size.x
	var inner := Rect2(px + 12, 0, w - 24, 12)
	_title = _label(UiFonts.BOLD, UiFonts.SMALL, C_GOLD_LIGHT, Rect2(px + 12, 60, 140, 12), 0)
	_mana = _label(UiFonts.BOLD, UiFonts.SMALL, C_PINK, Rect2(px + w - 112, 60, 86, 12), 2)
	_slot_cap = _label(UiFonts.BODY, UiFonts.SMALL, C_SOFT, Rect2(0, SLOT_Y + 14, 80, 12), 1)
	_name = _label(UiFonts.BOLD, UiFonts.SMALL, C_TEXT, Rect2(px + 12, CARD_Y, 140, 12), 0)
	_tag = _label(UiFonts.BOLD, UiFonts.SMALL, C_GOLD_LIGHT, Rect2(px + w - 92, CARD_Y, 80, 12), 2)
	_desc = _label(UiFonts.BODY, UiFonts.SMALL, C_SOFT, Rect2(px + 12, CARD_Y + 14, w - 24, 36), 0)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_desc.max_lines_visible = 3
	_effect = _label(
		UiFonts.BOLD, UiFonts.SMALL, C_TEXT, Rect2(px + 12, CARD_Y + 52, w - 24, 12), 0
	)
	_next = _label(UiFonts.BODY, UiFonts.SMALL, C_SOFT, Rect2(px + 12, CARD_Y + 65, w - 24, 12), 0)
	for l: Label in [_effect, _next]:
		l.clip_text = true
	_buy_label = _label(UiFonts.BOLD, UiFonts.SMALL, C_TEXT, _btn_rect(0), 1)
	_ink_label = _label(UiFonts.BOLD, UiFonts.SMALL, C_TEXT, _btn_rect(1), 1)
	_message = _label(UiFonts.BOLD, UiFonts.SMALL, C_GOLD_LIGHT, inner, 1)
	_message.position.y = PANEL.end.y + 6
	_message.size.x = w + 40
	_message.position.x = px - 20
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.size.y = 26
	_footer = _label(UiFonts.BODY, UiFonts.SMALL, C_DIM, inner, 1)
	_footer.position.y = PANEL.end.y - 16
	_footer.clip_text = true
	for i: int in SPARKS:
		_spark_pos.append(Vector2.ZERO)
		_spark_vel.append(Vector2.ZERO)
		_spark_life.append(0.0)
		_spark_col.append(Color.WHITE)
	Events.rune_table_requested.connect(open)
	Events.locale_changed.connect(
		func() -> void:
			if is_open:
				_refresh()
	)
	Events.mana_changed.connect(
		func(_m: int) -> void:
			if is_open:
				_refresh()
	)
	set_process(false)


func _label(font: Font, size_px: int, col: Color, r: Rect2, align: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size_px)
	l.add_theme_color_override(&"font_color", col)
	l.horizontal_alignment = align as HorizontalAlignment
	l.position = r.position
	l.size = r.size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiFonts.outline(l, C_SHADOW)
	add_child(l)
	return l


func open() -> void:
	if is_open:
		return
	is_open = true
	_closing = false
	visible = true
	_open_t = 0.0
	_t = 0.0
	_message.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioDirector.play_sfx(OPEN_SFX, -3.0)
	# Como el Grimorio: bloquea las manos y el movimiento.
	Events.grimoire_opened.emit()
	_refresh()
	set_process(true)


func close() -> void:
	if not is_open or _closing:
		return
	_closing = true
	AudioDirector.play_sfx(CLOSE_SFX, -5.0)


## Elige la runa `index` (0..4).
func select(index: int) -> void:
	var n: int = RuneBook.RUNES.size()
	var idx: int = posmod(index, n)
	if idx != selected:
		AudioDirector.play_sfx(TICK_SFX, -14.0, 1.0 + 0.05 * idx)
		_sel_t = 0.0
	selected = idx
	_refresh()


## Aprende o sube de nivel la runa `index` con maná. Al aprenderla, si hay ranura libre, se
## inscribe sola. Devuelve si se compró.
func buy(index: int) -> bool:
	var def: RuneDef = RuneBook.RUNES[index]
	var prog: Progression = GameState.progression
	var block: StringName = prog.purchase_block(def)
	if block != &"":
		_deny(_block_text(block, def.cost_for_level(prog.get_level(def.id))))
		return false
	var first: bool = prog.get_level(def.id) == 0
	if not GameState.buy_upgrade(def):
		return false
	_pulse[index] = 1.0
	_sparkle(_tile_center(index), def.color, 12)
	AudioDirector.play_sfx(BUY_SFX, -3.0, 1.0 + 0.06 * prog.get_level(def.id))
	if first and RuneBook.inscribe_block(prog, def.id) == &"":
		_inscribe(index)
	else:
		var lv: int = prog.get_level(def.id)
		_say(tr("¡%s, NIVEL %d!") % [tr(def.display_name).to_upper(), lv], def.color)
		Events.runes_changed.emit()
	_refresh()
	return true


## Inscribe la runa `index` si no lo está, o la borra si lo está. Devuelve si cambió algo.
func toggle(index: int) -> bool:
	var def: RuneDef = RuneBook.RUNES[index]
	var prog: Progression = GameState.progression
	if RuneBook.is_inscribed(prog, def.id):
		var slot: int = RuneBook.slot_index(prog, def.id)
		RuneBook.erase(prog, def.id)
		_slot_flash[clampi(slot, 0, RuneBook.MAX_SLOTS - 1)] = 0.6
		AudioDirector.play_sfx(ERASE_SFX, -4.0)
		_say(tr("%s BORRADA DE SU RANURA") % tr(def.display_name).to_upper(), C_SOFT)
		Events.runes_changed.emit()
		_refresh()
		return true
	var block: StringName = RuneBook.inscribe_block(prog, def.id)
	if block != &"":
		_deny(_inscribe_text(block))
		return false
	_inscribe(index)
	_refresh()
	return true


## Compra la siguiente ranura (si se puede). Devuelve si se compró.
func buy_slot() -> bool:
	var prog: Progression = GameState.progression
	var node: UpgradeNode = RuneBook.SLOTS
	var block: StringName = prog.purchase_block(node)
	if block != &"":
		_deny(_block_text(block, node.cost_for_level(prog.get_level(node.id))))
		return false
	if not GameState.buy_upgrade(node):
		return false
	var idx: int = RuneBook.slot_count(prog) - 1
	_slot_flash[clampi(idx, 0, RuneBook.MAX_SLOTS - 1)] = 1.0
	_sparkle(_slot_center(idx), C_GOLD_LIGHT, 16)
	AudioDirector.play_sfx(BUY_SFX, -2.0, 0.9)
	_say(
		tr("¡RANURA NUEVA! YA PUEDES INSCRIBIR %d RUNAS") % RuneBook.slot_count(prog), C_GOLD_LIGHT
	)
	Events.runes_changed.emit()
	_refresh()
	return true


func _inscribe(index: int) -> void:
	var def: RuneDef = RuneBook.RUNES[index]
	var prog: Progression = GameState.progression
	if not RuneBook.inscribe(prog, def.id):
		return
	var slot: int = clampi(RuneBook.slot_index(prog, def.id), 0, RuneBook.MAX_SLOTS - 1)
	_fly_def = def
	_fly_from = _tile_center(index)
	_fly_to = _slot_center(slot)
	_fly_t = 0.0
	AudioDirector.play_sfx(INSCRIBE_SFX, -2.0)
	_say(tr("¡%s INSCRITA!") % tr(def.display_name).to_upper(), def.color)
	Events.runes_changed.emit()


func _deny(text: String) -> void:
	AudioDirector.play_sfx(DENY_SFX, -6.0, 0.8)
	_say(text, C_RED)


func _say(text: String, col: Color) -> void:
	_message.text = text
	_message.add_theme_color_override(&"font_color", col)
	_message_t = 0.0


func _block_text(block: StringName, cost: int) -> String:
	match block:
		&"max":
			return tr("YA ESTÁ AL MÁXIMO")
		&"locked":
			return tr("AÚN NO: LA MESA PIDE MÁS PILÓN")
		&"mana":
			return tr("TE FALTA MANÁ (%s)") % Hud.format_int(cost)
	return tr("AHORA NO SE PUEDE")


func _inscribe_text(block: StringName) -> String:
	match block:
		&"unbought":
			return tr("PRIMERO APRENDE LA RUNA")
		&"full":
			return tr("NO HAY RANURA LIBRE: BORRA UNA RUNA ANTES")
		&"sealed":
			return tr("LA MESA SIGUE SELLADA")
	return tr("AHORA NO SE PUEDE")


## Qué hace la runa a nivel `level` (vacío a nivel 0); `short`, sin el daño.
static func effect_text(def: RuneDef, level: int, short: bool = false) -> String:
	if level <= 0:
		return ""
	var v: float = def.value_at(level)
	var n: int = roundi(v)
	var txt: String
	match def.kind:
		RuneDef.Kind.MULTISHOT:
			txt = _tr("+1 chispa") if n == 1 else _tr("+%d chispas") % n
		RuneDef.Kind.BOUNCE:
			txt = _tr("1 rebote") if n == 1 else _tr("%d rebotes") % n
		RuneDef.Kind.PIERCE:
			txt = _tr("túnel de %s m") % NumberText.decimal(String.num(v, 1))
		RuneDef.Kind.ECHO:
			txt = _tr("%d %% de eco") % n
		_:
			txt = _tr("maná x%s") % NumberText.decimal(String.num(v, 2))
			if not short:
				txt += (
					", " + _tr("daño x%s") % NumberText.decimal(String.num(def.damage_at(level), 2))
				)
			return txt
	if not short:
		txt += " " + _tr("al %d %% de daño") % roundi(def.damage_at(level) * 100.0)
	return txt


## Lo que hace a nivel `level`, en corto para la ficha ("+2 chispas · 50 % daño").
static func card_effect(def: RuneDef, level: int) -> String:
	if def.kind == RuneDef.Kind.HARVEST:
		return effect_text(def, level)
	return (
		"%s · %s"
		% [effect_text(def, level, true), _tr("%d %% daño") % roundi(def.damage_at(level) * 100.0)]
	)


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)


## Rellena los textos (al abrir, comprar, inscribir o cambiar de idioma).
func _refresh() -> void:
	var prog: Progression = GameState.progression
	_title.text = tr("MESA DE RUNAS")
	_mana.text = Hud.format_int(prog.mana)
	# Bajo la siguiente ranura cerrada, lo que pide (maná o Pilón).
	var slots: int = RuneBook.slot_count(prog)
	_slot_cap.visible = slots < RuneBook.MAX_SLOTS
	if _slot_cap.visible:
		var need: StringName = prog.purchase_block(RuneBook.SLOTS)
		if need == &"locked":
			_slot_cap.text = tr("PILÓN %d %%") % roundi(_slot_pylon() * 100.0)
		else:
			_slot_cap.text = Hud.format_int(
				RuneBook.SLOTS.cost_for_level(prog.get_level(RuneBook.SLOTS.id))
			)
		_slot_cap.add_theme_color_override(&"font_color", C_GOLD_LIGHT if need == &"" else C_DIM)
		_slot_cap.position.x = _slot_center(slots).x - 40.0
	var def: RuneDef = RuneBook.RUNES[selected]
	var lv: int = prog.get_level(def.id)
	var max_lv: int = def.get_max_level()
	var ink: bool = RuneBook.is_inscribed(prog, def.id)
	_name.text = tr(def.display_name).to_upper()
	_name.add_theme_color_override(&"font_color", def.color if lv > 0 else C_TEXT)
	_tag.text = tr("INSCRITA") if ink else (tr("SIN APRENDER") if lv == 0 else "")
	_tag.add_theme_color_override(&"font_color", def.color if ink else C_DIM)
	_desc.text = tr(def.description)
	var shown: int = maxi(lv, 1)
	_effect.text = tr("NIVEL %d: %s") % [shown, card_effect(def, shown)]
	if lv > 0 and lv < max_lv:
		_next.text = tr("LUEGO: %s") % card_effect(def, lv + 1)
	else:
		_next.text = tr(def.combo_note)
	_effect.add_theme_color_override(&"font_color", C_TEXT if lv > 0 else C_SOFT)
	var block: StringName = prog.purchase_block(def)
	if lv >= max_lv:
		_buy_label.text = tr("MÁXIMO")
	else:
		var word: String = tr("APRENDER") if lv == 0 else tr("MEJORAR")
		_buy_label.text = "%s %s" % [word, Hud.format_int(def.cost_for_level(lv))]
	_buy_label.add_theme_color_override(&"font_color", C_GOLD_LIGHT if block == &"" else C_DIM)
	_ink_label.text = tr("BORRAR") if ink else tr("INSCRIBIR")
	var can_ink: bool = ink or RuneBook.inscribe_block(prog, def.id) == &""
	_ink_label.add_theme_color_override(&"font_color", C_TEXT if can_ink else C_DIM)
	_footer.text = tr("ESPACIO MEJORAR · ENTER INSCRIBIR")
	queue_redraw()


## Pilón al que se puede comprar la siguiente ranura (su requisito "pylon:").
static func _slot_pylon() -> float:
	for req: StringName in RuneBook.SLOTS.prerequisites:
		if String(req).begins_with("pylon:"):
			return float(String(req).get_slice(":", 1))
	return 0.0


static func _slot_center(i: int) -> Vector2:
	var n: float = float(RuneBook.MAX_SLOTS - 1)
	return Vector2(PANEL.get_center().x + (float(i) - n * 0.5) * SLOT_GAP, SLOT_Y)


static func _tile_rect(i: int) -> Rect2:
	var n: float = float(RuneBook.RUNES.size() - 1)
	var cx: float = PANEL.get_center().x + (float(i) - n * 0.5) * TILE_GAP
	return Rect2(roundf(cx - TILE * 0.5), TILE_Y, TILE, TILE)


static func _tile_center(i: int) -> Vector2:
	return _tile_rect(i).get_center()


static func _btn_rect(which: int) -> Rect2:
	var x: float = PANEL.position.x + 12.0 + which * (BTN.x + 4.0)
	return Rect2(Vector2(x, BTN_Y), BTN)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if (
		event.is_action_pressed(&"interact")
		or event.is_action_pressed(&"ui_cancel")
		or event.is_action_pressed(&"open_grimoire")
	):
		close()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
		select(selected - 1)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down"):
		select(selected + 1)
	elif (
		event is InputEventKey
		and (event as InputEventKey).pressed
		and (event as InputEventKey).physical_keycode == KEY_SPACE
	):
		# Espacio mejora (va antes que ui_accept, que también lo incluye).
		buy(selected)
	elif event.is_action_pressed(&"ui_accept"):
		toggle(selected)
	elif not event.is_action_pressed(&"open_spellbook"):
		return
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover_at((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_click(mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			select(selected - 1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select(selected + 1)
		accept_event()


func _get_cursor_shape(_at: Vector2) -> int:
	var over: bool = _hover >= 0 or _hover_btn >= 0 or _hover_slot >= 0
	return CURSOR_POINTING_HAND if over else CURSOR_ARROW


func _hover_at(p: Vector2) -> void:
	p.x -= position.x
	var tile: int = -1
	var btn: int = -1
	var slot: int = -1
	for i: int in RuneBook.RUNES.size():
		if _tile_rect(i).grow(3).has_point(p):
			tile = i
	for b: int in 2:
		if _btn_rect(b).grow(1).has_point(p):
			btn = b
	for i: int in RuneBook.MAX_SLOTS:
		if p.distance_to(_slot_center(i)) <= SLOT_R + 2.0:
			slot = i
	if tile != _hover or btn != _hover_btn or slot != _hover_slot:
		if tile >= 0 and tile != _hover:
			AudioDirector.play_sfx(TICK_SFX, -18.0, 1.1 + 0.05 * tile)
		_hover = tile
		_hover_btn = btn
		_hover_slot = slot
		queue_redraw()


func _click(p: Vector2) -> void:
	p.x -= position.x
	for i: int in RuneBook.MAX_SLOTS:
		if p.distance_to(_slot_center(i)) <= SLOT_R + 2.0:
			_click_slot(i)
			return
	for i: int in RuneBook.RUNES.size():
		if _tile_rect(i).grow(3).has_point(p):
			select(i)
			return
	if _btn_rect(0).grow(1).has_point(p):
		buy(selected)
	elif _btn_rect(1).grow(1).has_point(p):
		toggle(selected)
	elif not PANEL.grow(4).has_point(p):
		# Fuera de la losa: se cierra (como en un menú contextual).
		close()


## Una ranura: con runa, la borra; la siguiente cerrada, la compra.
func _click_slot(i: int) -> void:
	var prog: Progression = GameState.progression
	var runes: Array[RuneDef] = RuneBook.inscribed(prog)
	if i < runes.size():
		select(RuneBook.RUNES.find(runes[i]))
		toggle(selected)
	elif i == RuneBook.slot_count(prog):
		buy_slot()


func _process(delta: float) -> void:
	_t += delta
	_message_t += delta
	_sel_t = minf(1.0, _sel_t + delta * 6.0)
	if _closing:
		_open_t -= delta
		if _open_t <= 0.0:
			is_open = false
			_closing = false
			visible = false
			set_process(false)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			Events.grimoire_closed.emit()
			return
	else:
		_open_t = minf(0.3, _open_t + delta)
	for i: int in _pulse.size():
		_pulse[i] = maxf(0.0, _pulse[i] - delta * 2.0)
	for i: int in _slot_flash.size():
		_slot_flash[i] = maxf(0.0, _slot_flash[i] - delta * 2.0)
	if _fly_t < 1.0:
		_fly_t = minf(1.0, _fly_t + delta / FLY_SEC)
		if _fly_t >= 1.0 and _fly_def:
			var slot: int = RuneBook.slot_index(GameState.progression, _fly_def.id)
			_slot_flash[clampi(slot, 0, RuneBook.MAX_SLOTS - 1)] = 1.0
			_sparkle(_fly_to, _fly_def.color, 16)
	for i: int in SPARKS:
		if _spark_life[i] > 0.0:
			_spark_life[i] -= delta
			_spark_vel[i].y += 160.0 * delta
			_spark_pos[i] += _spark_vel[i] * delta
	if _message_t > 3.5 and _message.text != "":
		_message.text = ""
	# Entra desde la derecha (a escalones de píxel) y se funde.
	var a: float = clampf(_open_t / 0.25, 0.0, 1.0)
	modulate.a = a
	position.x = roundf((1.0 - a) * (1.0 - a) * SLIDE_PX)
	position.y = 0.0
	queue_redraw()


func _sparkle(at: Vector2, col: Color, n: int) -> void:
	for k: int in n:
		var i: int = _next_spark
		_next_spark = (_next_spark + 1) % SPARKS
		var ang: float = randf() * TAU
		_spark_pos[i] = at
		_spark_vel[i] = Vector2(cos(ang), sin(ang) - 0.6) * randf_range(40.0, 110.0)
		_spark_life[i] = randf_range(0.3, 0.6)
		_spark_col[i] = col.lightened(randf() * 0.5)


func _draw() -> void:
	_draw_panel()
	_draw_slots()
	for i: int in RuneBook.RUNES.size():
		_draw_tile(i)
	_draw_card()
	GameIcons.draw(self, &"mana", Vector2(PANEL.end.x - 25, 57), 14.0)
	if _fly_t < 1.0 and _fly_def:
		var k: float = smoothstep(0.0, 1.0, _fly_t)
		var p: Vector2 = _fly_from.lerp(_fly_to, k) + Vector2(0, -sin(k * PI) * 16.0)
		GameIcons.draw(self, _fly_def.id, p - Vector2(12, 12), 24.0)
	for i: int in SPARKS:
		if _spark_life[i] > 0.0:
			draw_rect(Rect2(_spark_pos[i].round(), Vector2.ONE * 2.0), _spark_col[i])


## Losa de piedra con sombra suave detrás, borde tallado, esquinas de oro y dos filetes.
func _draw_panel() -> void:
	var r: Rect2 = PANEL
	# Sombra tramada alrededor (deja ver el mundo).
	for k: int in 4:
		draw_rect(r.grow(10 - k * 2), Color(C_SHADOW, 0.12))
	draw_rect(r.grow(2), C_SHADOW)
	draw_rect(r, C_EDGE)
	draw_rect(r.grow(-2), C_STONE_LIGHT)
	draw_rect(r.grow(-3), C_STONE)
	# Estrías de la piedra.
	for k: int in 7:
		var y: float = r.position.y + 30 + k * 34
		draw_rect(Rect2(r.position.x + 5, y, r.size.x - 10, 1), Color(C_STONE_LIGHT, 0.3))
	for c: Vector2 in [
		r.position + Vector2(-2, -2),
		Vector2(r.end.x - 6, r.position.y - 2),
		r.end - Vector2(6, 6),
		Vector2(r.position.x - 2, r.end.y - 6)
	]:
		draw_rect(Rect2(c, Vector2(8, 8)), C_GOLD)
		draw_rect(Rect2(c + Vector2(2, 2), Vector2(4, 4)), C_GOLD_LIGHT)
	# Filete del título y bajo las runas.
	draw_rect(Rect2(r.position.x + 10, r.position.y + 22, r.size.x - 20, 1), C_EDGE)
	draw_rect(Rect2(r.position.x + 10, CARD_Y - 6, r.size.x - 20, 1), C_EDGE)
	draw_rect(Rect2(r.get_center().x - 2, CARD_Y - 8, 5, 5), C_GOLD)


## Las ranuras: inscritas con su glifo y anillo de color; libres, un hueco con puntos que giran;
## cerradas, con candado (la siguiente, con lo que pide debajo).
func _draw_slots() -> void:
	var prog: Progression = GameState.progression
	var slots: int = RuneBook.slot_count(prog)
	var runes: Array[RuneDef] = RuneBook.inscribed(prog)
	# Hilo de oro que une las ranuras.
	var a: Vector2 = _slot_center(0)
	var b: Vector2 = _slot_center(RuneBook.MAX_SLOTS - 1)
	draw_rect(Rect2(a.x, a.y, b.x - a.x, 1), Color(C_GOLD, 0.5))
	for i: int in RuneBook.MAX_SLOTS:
		var c: Vector2 = _slot_center(i)
		var flash: float = _slot_flash[i]
		var ring: Color = C_GOLD if i < slots else C_DIM
		var flying: bool = _fly_t < 1.0 and i < runes.size() and runes[i] == _fly_def
		var hover: bool = i == _hover_slot
		if i < runes.size() and not flying:
			ring = runes[i].color
		draw_circle(c, SLOT_R + 2.0, C_SHADOW, true, -1.0, false)
		draw_circle(
			c,
			SLOT_R + 1.0,
			ring.lerp(Color.WHITE, maxf(flash, 0.25 if hover else 0.0)),
			true,
			-1.0,
			false
		)
		draw_circle(c, SLOT_R - 1.0, C_SHADOW, true, -1.0, false)
		if i < runes.size() and not flying:
			var def: RuneDef = runes[i]
			var glow: float = 0.5 + 0.5 * sin(_t * 3.0 + i)
			draw_circle(c, SLOT_R - 2.0, Color(def.color.darkened(0.6), 0.6 + 0.3 * glow), true)
			var bob: float = roundf(sin(_t * 2.5 + i) * 1.0)
			GameIcons.draw(self, def.id, c - Vector2(11, 11 + bob), 22.0, _lit(flash))
		elif i >= slots:
			GameIcons.draw(self, &"lock", c - Vector2(7, 7), 14.0, Color.WHITE, true)
		else:
			for k: int in 6:
				var ang: float = _t * 1.5 + TAU * k / 6.0
				draw_rect(
					Rect2((c + Vector2(cos(ang), sin(ang)) * 7.0).round(), Vector2.ONE), C_EDGE
				)


## Una runa: piedrecita con su glifo; elegida, con marco de oro y un saltito; inscrita, con una
## gema de su color en la esquina; los niveles, rombos debajo.
func _draw_tile(i: int) -> void:
	var prog: Progression = GameState.progression
	var def: RuneDef = RuneBook.RUNES[i]
	var lv: int = prog.get_level(def.id)
	var ink: bool = RuneBook.is_inscribed(prog, def.id)
	var sel: bool = i == selected
	var lift: float = 0.0
	if sel:
		lift = roundf(2.0 * sin(clampf(_sel_t, 0.0, 1.0) * PI * 0.5))
	var r: Rect2 = _tile_rect(i)
	r.position.y -= lift
	var pulse: float = _pulse[i]
	draw_rect(r.grow(2), C_SHADOW)
	var edge: Color = C_GOLD if sel else (C_EDGE.lerp(C_TEXT, 0.25) if i == _hover else C_EDGE)
	draw_rect(r.grow(1), edge)
	var face: Color = def.color.darkened(0.62) if lv > 0 else C_STONE_LIGHT.darkened(0.15)
	draw_rect(r, face.lerp(Color.WHITE, pulse * 0.4))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), face.lightened(0.25))
	if sel:
		draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), C_GOLD)
	var g: Vector2 = r.position + Vector2(1, 1) - Vector2(0, roundf(pulse * 3.0))
	GameIcons.draw(self, def.id, g, r.size.x - 2.0, _lit(pulse), lv <= 0)
	if ink:
		var gem := Vector2(r.end.x - 3, r.position.y + 2)
		draw_rect(Rect2(gem - Vector2(2, 2), Vector2(6, 6)), C_SHADOW)
		draw_rect(Rect2(gem - Vector2(1, 1), Vector2(4, 4)), def.color.lightened(0.3))
	# Niveles.
	var max_lv: int = def.get_max_level()
	var x0: float = r.get_center().x - (max_lv * 6 - 2) * 0.5
	for k: int in max_lv:
		var p := Vector2(roundf(x0 + k * 6), _tile_rect(i).end.y + 5)
		draw_rect(Rect2(p + Vector2(1, 0), Vector2(2, 4)), C_SHADOW)
		draw_rect(Rect2(p + Vector2(0, 1), Vector2(4, 2)), C_SHADOW)
		draw_rect(Rect2(p + Vector2(1, 1), Vector2(2, 2)), def.color if k < lv else C_EDGE)


## La ficha de la runa elegida: glifo grande de fondo y los dos botones.
func _draw_card() -> void:
	var def: RuneDef = RuneBook.RUNES[selected]
	var prog: Progression = GameState.progression
	var lv: int = prog.get_level(def.id)
	var block: StringName = prog.purchase_block(def)
	var ink: bool = RuneBook.is_inscribed(prog, def.id)
	var can_ink: bool = ink or RuneBook.inscribe_block(prog, def.id) == &""
	_draw_button(_btn_rect(0), _hover_btn == 0, block == &"", _pulse[selected] > 0.0)
	_draw_button(_btn_rect(1), _hover_btn == 1, can_ink, false)
	if lv > 0:
		# Una barrita de su color a la izquierda de la ficha.
		draw_rect(Rect2(PANEL.position.x + 6, CARD_Y + 2, 2, 74), def.color)


## Destello sobre un icono: 0, tal cual; 1, el doble de luz.
static func _lit(k: float) -> Color:
	return Color.WHITE.lerp(Color(2, 2, 2), k)


func _draw_button(r: Rect2, hover: bool, active: bool, lit: bool) -> void:
	draw_rect(r.grow(1), C_SHADOW)
	var fill: Color = C_STONE_LIGHT if active else C_STONE
	if hover and active:
		fill = C_EDGE
	draw_rect(r, fill)
	var top: Color = C_GOLD if (hover and active) or lit else (C_EDGE if active else C_STONE_LIGHT)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), top)
