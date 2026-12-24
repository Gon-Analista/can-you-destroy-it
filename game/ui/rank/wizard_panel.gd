class_name WizardPanel
extends Control
## El mago en el HUD, arriba a la izquierda: su retrato con el nivel de mago, el rango con lo que
## falta para el siguiente y la Reserva, un tubo de maná líquido. Se ve lo que costará el
## combinado que se está cargando (el trozo que late); al lanzar, el maná sale volando de la barra
## hacia las manos y, al descansar, vuelve en chispas. Si no llega, el panel se sacude en rojo.
## Dibujado a píxel entero, como el resto del HUD.

## Veces por sesión que se explica con palabras; luego basta la barra.
const EMPTY_HINTS: int = 3
const C_SHADOW := Color("#14183a")
const C_PLATE := Color("#1f2452")
const C_FILL := Color("#3fb6e8")
const C_FILL_DARK := Color("#2a6fc0")
const C_DEEP := Color("#1c2a6b")
const C_LIGHT := Color("#c9f6ff")
const C_COST := Color("#ffd27a")
const C_EMPTY := Color("#ff5a6a")
const PORTRAIT := Rect2(3, 3, 40, 40)
## Placa a la derecha del retrato.
const PLATE := Rect2(44, 3, 114, 43)
const BAR_POS := Vector2(50, 25)
const BAR_H: int = 8
## Ancho (px) de la barra con la Reserva sin mejoras y cuánto crece por cada punto de más.
const BASE_WIDTH: float = 70.0
const WIDTH_PER_POINT: float = 0.16
const XP := Rect2(71, 19, 81, 2)
## Por debajo de esta parte de la Reserva, la barra late.
const LOW: float = 0.2
const MOTES: int = 28
const MOTE_SEC: float = 0.55
## Adónde vuela el maná gastado (px desde el panel): hacia las manos.
const CAST_AIM := Vector2(150, 110)

var _portrait: WizardPortrait
var _badge: RankBadge
var _level: Label
var _title: Label
var _value: Label
var _shown: float = 1.0
var _trail: float = 1.0
var _last: float = 0.0
var _shake: float = 0.0
var _splash: float = 0.0
var _need: float = 0.0
var _hints: int = 0
var _xp: float = 0.0
var _mote_in: float = 0.0
var _t: float = 0.0
var _shown_level: int = -1
## Motas de maná: de dónde a dónde, edad (< 0 = libre) y si entran en la barra.
var _from: PackedVector2Array = []
var _to: PackedVector2Array = []
var _age: PackedFloat32Array = []
var _next: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(160, 48)
	_portrait = WizardPortrait.new()
	_portrait.name = "Portrait"
	_portrait.position = PORTRAIT.position
	_portrait.show_behind_parent = true
	add_child(_portrait)
	_badge = RankBadge.new()
	_badge.name = "RankBadge"
	_badge.position = Vector2(50, 3)
	add_child(_badge)
	_level = _label(UiFonts.TITLE, UiFonts.HEAD, Rect2(0, 33, 16, UiFonts.HEAD_LINE), 1)
	_title = _label(UiFonts.BOLD, UiFonts.SMALL, Rect2(50, 34, 60, UiFonts.LINE), 0)
	_value = _label(UiFonts.BOLD, UiFonts.SMALL, Rect2(90, 34, 64, UiFonts.LINE), 2)
	_from.resize(MOTES)
	_to.resize(MOTES)
	_age.resize(MOTES)
	_age.fill(-1.0)
	_last = GameState.reserve.value
	_xp = _xp_target()
	Events.reserve_empty.connect(_on_empty)
	Events.locale_changed.connect(_relocalize)
	_relocalize()


func _relocalize() -> void:
	_title.text = tr("RESERVA")


func _on_empty(cost: float) -> void:
	_shake = 1.0
	_need = cost
	if cost > GameState.reserve.max_value:
		Events.hint.emit(
			tr("RESERVA PEQUEÑA: ESTE HECHIZO PIDE %d. AMPLÍALA EN EL GRIMORIO") % ceili(cost),
			C_LIGHT
		)
	elif _hints < EMPTY_HINTS:
		_hints += 1
		Events.hint.emit(tr("SIN RESERVA: DEJA DE LANZAR UN MOMENTO Y VUELVE SOLA"), C_LIGHT)


func _process(delta: float) -> void:
	_t += delta
	var r: ManaReserve = GameState.reserve
	if r.value < _last - 0.5:
		_spill(_last - r.value)
	_last = r.value
	_shown = lerpf(_shown, r.ratio(), 1.0 - exp(-delta * 18.0))
	_trail = maxf(_shown, _trail - delta * 0.6)
	_shake = maxf(0.0, _shake - delta * 2.5)
	_splash = maxf(0.0, _splash - delta * 2.0)
	_tick_motes(delta, r)
	# El número rueda con la barra.
	var near: bool = absf(_shown - r.ratio()) < 0.004
	var value: float = r.value if near else _shown * r.max_value
	_value.text = "%d / %d" % [floori(value + 0.001), roundi(r.max_value)]
	var low: float = _low()
	_value.add_theme_color_override(&"font_color", C_LIGHT.lerp(C_EMPTY, maxf(_shake, low)))
	_title.add_theme_color_override(&"font_color", C_FILL.lightened(0.35).lerp(C_EMPTY, _shake))
	_xp = lerpf(_xp, _xp_target(), 1.0 - exp(-delta * 4.0))
	_update_wizard()
	var jolt: float = roundf(sin(_t * 60.0) * 2.0 * _shake)
	_portrait.position.x = PORTRAIT.position.x + jolt
	queue_redraw()


## Rango, nivel y cara del mago.
func _update_wizard() -> void:
	# El escudo cambia al cerrarse la ceremonia; el retrato, a la vez que él.
	var rank: int = _badge.shown_rank()
	_portrait.rank = rank
	_portrait.flash = _badge.flash_amount()
	_portrait.tired = maxf(_shake, _low())
	if rank != _shown_level:
		_shown_level = rank
		_level.text = str(rank + 1)
		_level.add_theme_color_override(&"font_color", WizardRanks.def_of(rank).color_light)
	var caster: SpellCaster = _caster()
	var charging: float = 0.0
	if caster and caster.is_combining():
		charging = 1.0
		var recipe: SpellRecipe = caster.current_recipe()
		if recipe:
			_portrait.charge_color = recipe.circle_color
	_portrait.charge = move_toward(_portrait.charge, charging, get_process_delta_time() * 5.0)


## Cuánto late en rojo por estar casi vacía (0..1).
func _low() -> float:
	if GameState.reserve.ratio() >= LOW:
		return 0.0
	return 0.5 + 0.5 * sin(_t * 8.0)


func _xp_target() -> float:
	return WizardRanks.progress_to(GameState.progression.rank, GameState.progression)


func _caster() -> SpellCaster:
	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	return player.get_caster() if player else null


## Lo que costará soltar el combinado que se está cargando (0 si no se carga nada).
func _pending_cost() -> float:
	var caster: SpellCaster = _caster()
	if caster == null or not caster.is_combining():
		return 0.0
	return caster.recipe_cost(caster.current_recipe())


func _bar() -> Rect2:
	var extra: float = GameState.reserve.max_value - GameState.BALANCE.reserve_max
	return Rect2(BAR_POS, Vector2(roundf(BASE_WIDTH + extra * WIDTH_PER_POINT), BAR_H))


## El maná gastado salta de la punta de la barra hacia las manos.
func _spill(amount: float) -> void:
	_splash = 1.0
	var bar: Rect2 = _bar()
	var tip := Vector2(bar.position.x + bar.size.x * _shown, bar.get_center().y)
	for i: int in clampi(ceili(amount / 4.0), 2, 14):
		var spread := Vector2(_rng.randf_range(-30, 30), _rng.randf_range(-18, 18))
		_add_mote(tip - Vector2(_rng.randf() * amount * 0.4, 0), CAST_AIM + spread, i * 0.02)


func _add_mote(from: Vector2, to: Vector2, delay: float) -> void:
	_from[_next] = from
	_to[_next] = to
	_age[_next] = MOTE_SEC + delay
	_next = (_next + 1) % MOTES


func _tick_motes(delta: float, r: ManaReserve) -> void:
	for i: int in MOTES:
		if _age[i] > 0.0:
			_age[i] -= delta
	# Descansando: el maná vuelve en chispas a la punta del líquido.
	if not r.is_resting() or r.ratio() >= 0.999:
		return
	_mote_in -= delta
	if _mote_in <= 0.0:
		_mote_in = 0.07
		var bar: Rect2 = _bar()
		var tip := Vector2(bar.position.x + bar.size.x * _shown, bar.get_center().y)
		var out := Vector2(_rng.randf_range(10, 34), _rng.randf_range(-16, 22))
		_add_mote(tip + out, tip, 0.0)


func _draw() -> void:
	var def: RankDef = WizardRanks.def_of(_badge.shown_rank())
	var jolt: float = roundf(sin(_t * 60.0) * 2.0 * _shake)
	draw_set_transform(Vector2(jolt, 0))
	_draw_frame(def)
	_draw_xp(def)
	_draw_bar()
	draw_set_transform(Vector2.ZERO)
	_draw_motes()


func _draw_frame(def: RankDef) -> void:
	var rim: Color = def.rim.lerp(C_EMPTY, _shake * 0.8)
	# Placa: se deja ver el mundo y su borde se apaga hacia la derecha.
	draw_rect(PLATE, Color(C_PLATE, 0.72))
	draw_rect(Rect2(PLATE.position, Vector2(PLATE.size.x, 1)), rim.darkened(0.25))
	draw_rect(Rect2(PLATE.position.x, PLATE.end.y - 1, PLATE.size.x, 1), rim.darkened(0.5))
	draw_rect(Rect2(PLATE.end.x, PLATE.position.y + 1, 1, PLATE.size.y - 2), rim.darkened(0.4))
	# Marco del retrato: sombra, metal con luz arriba y una muesca en cada esquina.
	draw_rect(PORTRAIT.grow(2.5), C_SHADOW, false, 1.0)
	draw_rect(PORTRAIT.grow(1.5), rim, false, 1.0)
	draw_rect(PORTRAIT.grow(0.5), rim.darkened(0.45), false, 1.0)
	draw_rect(Rect2(PORTRAIT.position - Vector2(2, 2), Vector2(44, 1)), rim.lightened(0.45))
	for corner: Vector2 in [Vector2(0, 0), Vector2(43, 0), Vector2(43, 43)]:
		var at: Vector2 = PORTRAIT.position - Vector2(3, 3) + corner
		draw_rect(Rect2(at, Vector2(3, 3)), C_SHADOW)
		draw_rect(Rect2(at + Vector2(1, 1), Vector2(1, 1)), def.color_light)
	# Nivel de mago, en un sello sobre la esquina.
	var seal := Vector2(8, 41)
	for i: int in 3:
		var c: Color = [C_SHADOW, rim, def.color_dark][i]
		var w: float = 9.0 - i
		for y: int in range(-8 + i, 9 - i):
			var half: float = floorf(minf(w, w * 1.6 - absf(y)))
			draw_rect(Rect2(seal.x - half, seal.y + y, half * 2.0, 1), c)


func _draw_xp(def: RankDef) -> void:
	draw_rect(XP.grow(1), C_SHADOW)
	draw_rect(XP, def.color_dark.darkened(0.3))
	var w: float = roundf(XP.size.x * _xp)
	draw_rect(Rect2(XP.position, Vector2(w, XP.size.y)), def.color)
	draw_rect(Rect2(XP.position, Vector2(w, 1)), def.color_light)


func _draw_bar() -> void:
	var r: ManaReserve = GameState.reserve
	var bar: Rect2 = _bar()
	var x: float = bar.position.x
	var y: float = bar.position.y
	var w: float = bar.size.x
	draw_rect(bar.grow(2), C_SHADOW)
	draw_rect(bar.grow(1), C_FILL_DARK.lightened(0.2).lerp(C_EMPTY, maxf(_shake, _low() * 0.7)))
	draw_rect(bar, C_DEEP.darkened(0.45))
	# Lo recién gastado se queda un momento en claro.
	draw_rect(Rect2(x, y, roundf(w * _trail), BAR_H), Color(C_LIGHT, 0.6))
	var fw: float = roundf(w * _shown)
	var resting: bool = r.is_resting() and r.ratio() < 0.999
	# Líquido: columna a columna, con la superficie ondulando (más al gastar o rellenar).
	var swell: float = 0.7 + _splash * 1.6 + (0.5 if resting else 0.0)
	var top_col: Color = C_FILL.lerp(C_LIGHT, 0.25 if resting else 0.0)
	for i: int in int(fw):
		var wave: float = sin(i * 0.33 + _t * 5.0) * 0.6 + sin(i * 0.17 - _t * 3.1) * 0.6
		var top: float = clampf(roundf(0.7 + wave * swell), 0.0, 3.0)
		draw_rect(Rect2(x + i, y + top, 1, BAR_H - top), C_FILL_DARK)
		draw_rect(Rect2(x + i, y + top, 1, 4), top_col)
		draw_rect(Rect2(x + i, y + top, 1, 1), C_LIGHT)
	# Burbujas que suben.
	for i: int in 5:
		var life: float = fmod(_t * (0.5 + 0.1 * i) + i * 0.29, 1.0)
		var bx: float = roundf(
			fmod(i * 23.0 + 9.0 + floorf(_t * (0.5 + 0.1 * i) + i * 0.29) * 31.0, w)
		)
		if bx < fw - 1.0:
			draw_rect(Rect2(x + bx, y + roundf(6.0 - life * 4.0), 1, 1), Color(C_LIGHT, 0.75))
	if fw > 1.0:
		draw_rect(Rect2(x + fw - 1.0, y, 1, BAR_H), Color.WHITE)
	var cost: float = _pending_cost()
	if cost > 0.0:
		var cw: float = minf(roundf(w * cost / r.max_value), fw)
		var beat: float = 0.55 + 0.35 * sin(_t * 12.0)
		draw_rect(Rect2(x + fw - cw, y, cw, BAR_H), Color(C_COST, beat))
	if _shake > 0.0:
		# Hasta dónde tendría que llegar.
		var nx: float = x + minf(roundf(w * _need / r.max_value), w - 1.0)
		draw_rect(Rect2(nx, y - 3, 1, BAR_H + 6), C_EMPTY)
	# Brillo del cristal del tubo.
	draw_rect(Rect2(x + 2, y + 1, w - 4, 1), Color(1, 1, 1, 0.22))


func _draw_motes() -> void:
	for i: int in MOTES:
		if _age[i] <= 0.0 or _age[i] > MOTE_SEC:
			continue
		var k: float = 1.0 - _age[i] / MOTE_SEC
		var at: Vector2 = _from[i].lerp(_to[i], k * k)
		at.y -= sin(k * PI) * 7.0
		at = at.round()
		draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), Color(C_FILL, 0.35 * (1.0 - k)))
		draw_rect(Rect2(at, Vector2.ONE), Color(C_LIGHT, 1.0 - k * k))


func _label(font: Font, font_size: int, r: Rect2, align: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align as HorizontalAlignment
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", font_size)
	UiFonts.outline(l, C_SHADOW)
	l.position = r.position
	l.size = r.size
	add_child(l)
	return l
