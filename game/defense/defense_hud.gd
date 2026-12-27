class_name DefenseHud
extends Control
## El marcador del modo de defensa: arriba en el centro el día, la oleada y el aguante del escudo y
## del cristal; arriba a la derecha el plano del desfiladero (los portales arriba, el castillo
## abajo, y la horda y el mago en medio); abajo a la derecha la piedra, encima del maná. De noche,
## el parte de mañana: qué viene. También los avisos grandes, las etiquetas de precio sobre los
## solares y el fundido a negro al dormir.

## Lado de la cara de un bicho en el censo y del retrato del que se estrena.
const FACE: float = 28.0
const PORTRAIT: float = 88.0
const C_BG := Color("#14183a")
const C_TEXT := Color("#f2f6ff")
const C_CYAN := Color("#a5dae5")
const C_GOLD := Color("#ffd27a")
const C_STONE := Color("#c9b79a")
const C_RED := Color("#ff5a5a")
const C_GREEN := Color("#7ee05a")
const C_NIGHT := Color("#c7b6ff")
const MAP := Rect2(570, 9, 60, 88)
## El parte de la noche: bichos por fila, ancho de cada uno y alto de la fila.
const CENSUS_ROW: int = 7
const CENSUS_W: float = 52.0
const CENSUS_H: float = 25.0
## Lado de los iconos de los escudos.
const WARD_ICON: float = 18.0
## Altura del cartel de la lección.
const LESSON_Y: float = 66.0
## Metros por píxel del plano, a lo ancho y a lo largo.
const MAP_M := Vector2(1.36, 1.6)
const C_ROCK := Color("#6d6796")
const C_GRASS := Color("#2f7d49")
const C_GRASS_L := Color("#3d9455")
const C_WATER := Color("#3f8fd8")
const C_PAVE := Color("#cdbfae")
## Las dos barras del castillo: escudo y cristal.
const BAR_SHIELD := Rect2(158, 19, 156, 9)
const BAR_HEART := Rect2(326, 19, 156, 9)

var run: DefenseRun
var cfg: DefenseConfig
var fort: Fortress
var horde: Horde
var director: DayDirector
var sites: FortSites
var plan: WavePlan
var camera: Camera3D
var player: Node3D
## 0..1: negro delante (dormir, caer).
var black: float = 0.0
## Lo que toca hacer la primera noche.
var lesson: FirstNight
## El resumen del día: mientras está abierto, este marcador calla.
var sheet: DaySheet

## El que se presenta con el aviso grande (null = nadie).
var portrait: Texture2D

var _day: Label
var _sub: Label
var _keep: Label
var _shield: Label
var _stone: Label
var _stone_gain: Label
var _big: Label
var _big_sub: Label
var _prompt: Label
var _detail: Label
var _lesson: Label
var _boss: Label
var _census: Array[Label] = []
var _dome_hit: float = 0.0
var _dome_at := Vector3.ZERO
var _dome_lag: float = 1.0
## «ESCUDOS DE MAÑANA:», delante de sus iconos.
var _wards: Label
## Los elementos de los escudos que vienen (de noche, los de mañana).
var _ward_ids: Array[StringName] = []
## Lo que bajan los escudos cuando el parte ocupa dos filas.
var _wards_drop: float = 0.0
var _keep_flash: float = 0.0
var _keep_lag: float = 1.0
var _shown_stone: float = 0.0
var _gain_t: float = 0.0
var _big_t: float = 0.0
var _big_len: float = 1.0
var _t: float = 0.0
var _vignette: float = 0.0
## Oleadas llamadas que esperan para salir juntas, y el brinco de su cartel.
var _stack: int = 0
var _stack_pop: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_day = _label(UiFonts.TITLE, UiFonts.HEAD, C_GOLD, Rect2(170, 4, 300, 14), 1)
	_sub = _label(UiFonts.BOLD, UiFonts.SMALL, C_TEXT, Rect2(120, 32, 400, 12), 1)
	_keep = _label(UiFonts.BOLD, UiFonts.SMALL, C_TEXT, Rect2(BAR_HEART.position.x, 18, 156, 12), 1)
	_shield = _label(
		UiFonts.BOLD, UiFonts.SMALL, C_TEXT, Rect2(BAR_SHIELD.position.x, 18, 156, 12), 1
	)
	_stone = _label(UiFonts.TITLE, UiFonts.HEAD, C_TEXT, Rect2(452, 318, 176, 14), 2)
	_stone_gain = _label(UiFonts.BOLD, UiFonts.SMALL, C_GOLD, Rect2(420, 288, 208, 12), 2)
	_big = _label(UiFonts.TITLE, UiFonts.BIG, C_GOLD, Rect2(0, 92, 640, 28), 1)
	_big.pivot_offset = Vector2(320, 14)
	_big_sub = _label(UiFonts.BOLD, UiFonts.SMALL, C_TEXT, Rect2(60, 122, 520, 26), 1)
	_big_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt = _label(UiFonts.BOLD, UiFonts.SMALL, C_GOLD, Rect2(40, 214, 560, 12), 1)
	_detail = _label(UiFonts.BOLD, UiFonts.SMALL, C_CYAN, Rect2(40, 228, 560, 12), 1)
	_lesson = _label(UiFonts.BOLD, UiFonts.SMALL, C_TEXT, Rect2(60, LESSON_Y, 520, 12), 1)
	_boss = _label(UiFonts.BOLD, UiFonts.SMALL, C_GOLD, Rect2(170, 46, 300, 12), 1)
	_wards = _label(UiFonts.BOLD, UiFonts.SMALL, C_TEXT, Rect2(120, 60, 400, 12), 0)
	for i: int in 16:
		_census.append(_label(UiFonts.BOLD, UiFonts.SMALL, C_TEXT, Rect2(0, 0, 60, 12), 0))


func bind(p_fort: Fortress) -> void:
	fort = p_fort
	fort.shield_hit.connect(_on_shield_hit)
	fort.keep_changed.connect(func() -> void: _keep_flash = 1.0)
	_shown_stone = float(run.stone)


func _label(font: Font, font_size: int, col: Color, r: Rect2, align: int) -> Label:
	var l := Label.new()
	l.position = r.position
	l.size = r.size
	l.horizontal_alignment = align as HorizontalAlignment
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", col)
	l.add_theme_constant_override(&"line_spacing", UiFonts.LINE_GAP)
	UiFonts.outline(l, C_BG)
	add_child(l)
	return l


func _on_shield_hit(at: Vector3) -> void:
	_dome_hit = 1.0
	_dome_at = at


# --- Avisos ---------------------------------------------------------------------------------


## El rótulo grande del centro.
func announce(
	title: String, sub: String = "", col: Color = C_GOLD, sec: float = 3.4, face: Texture2D = null
) -> void:
	portrait = face
	_big.text = title
	_big.add_theme_color_override(&"font_color", col)
	_big_sub.text = sub
	# Con retrato, la explicación va a su lado.
	var left: float = 100.0 if face else 60.0
	_big_sub.position.x = left
	_big_sub.size = Vector2(520.0 if face == null else 512.0, 26.0)
	_big_t = sec
	_big_len = sec


func gained_stone(n: int) -> void:
	if n > 0:
		_stone_gain.text = tr("+%d DE PIEDRA") % n
		_gain_t = 2.6


## Una campanada: `stack` oleadas esperan ya (0 = acaban de salir).
func toll(stack: int) -> void:
	_stack = stack
	_stack_pop = 1.0


func hurt_flash() -> void:
	_vignette = 1.0


# --- Cada fotograma -------------------------------------------------------------------------


func _process(delta: float) -> void:
	if fort == null:
		return
	_t += delta
	_dome_hit = maxf(0.0, _dome_hit - delta * 0.8)
	_dome_lag = maxf(fort.shield.ratio(), _dome_lag - delta * 0.25)
	_keep_flash = maxf(0.0, _keep_flash - delta * 3.0)
	_vignette = maxf(0.0, _vignette - delta * 1.5)
	_stack_pop = maxf(0.0, _stack_pop - delta * 3.0)
	if not director.running:
		_stack = 0
	_keep_lag = maxf(fort.keep_ratio(), _keep_lag - delta * 0.25)
	_shown_stone = lerpf(_shown_stone, float(run.stone), 1.0 - exp(-delta * 10.0))
	_stone.text = str(roundi(_shown_stone))
	_gain_t -= delta
	_stone_gain.visible = _gain_t > 0.0
	_tick_titles()
	_tick_big(delta)
	var free: bool = not sheet.is_open
	_prompt.text = sites.prompt() if free else ""
	_detail.text = sites.detail() if free else ""
	if sites.current:
		_prompt.add_theme_color_override(
			&"font_color", C_GOLD if sites.affordable(sites.current) else Color("#b49a9a")
		)
	_lesson.text = _lesson_line() if free and _big_t <= 0.0 else ""
	_tick_census()
	_tick_wards()
	queue_redraw()


func _lesson_line() -> String:
	if lesson == null or lesson.text == "":
		return ""
	return lesson.text if lesson.count == "" else "%s   %s" % [lesson.count, lesson.text]


func _tick_titles() -> void:
	_keep.text = tr("CRISTAL  %d") % ceili(fort.keep_hp)
	var up: bool = fort.shield_up()
	_shield.text = tr("ESCUDO  %d") % ceili(fort.shield.hp) if up else tr("ESCUDO CAÍDO")
	_boss.visible = false
	if run.night:
		_day.text = tr("NOCHE  ·  MAÑANA, DÍA %d") % run.day
		_day.add_theme_color_override(&"font_color", C_NIGHT)
		_sub.text = ""
		return
	_day.text = tr("DÍA %d") % run.day
	_day.add_theme_color_override(&"font_color", C_GOLD)
	var n: int = director.plan.waves.size() if director.plan else 0
	var left: float = director.countdown()
	if _stack > 0:
		_sub.text = (
			tr("OLEADAS LLAMADAS: %d  ·  OTRA CAMPANADA SUMA MÁS") % _stack
			if director.left() > 0
			else tr("OLEADAS LLAMADAS: %d  ·  NO QUEDAN MÁS") % _stack
		)
	elif director.wave < 0:
		_sub.text = tr("LA HORDA LLEGA EN %d") % ceili(maxf(left, 0.0))
	elif left > 0.0 and left <= 9.0:
		_sub.text = (
			tr("OLEADA %d DE %d  ·  LA SIGUIENTE EN %d") % [director.wave + 1, n, ceili(left)]
		)
	else:
		_sub.text = (
			tr("OLEADA %d DE %d  ·  QUEDAN %d") % [director.wave + 1, n, horde.count_alive()]
		)
	var boss: Foe = _boss_foe()
	if boss:
		_boss.visible = true
		_boss.text = tr(boss.foe.display_name).to_upper()


func _boss_foe() -> Foe:
	for f: Foe in horde.standing():
		if f.foe.is_boss:
			return f
	return null


func _tick_big(delta: float) -> void:
	_big_t -= delta
	var on: bool = _big_t > 0.0
	_big.visible = on
	_big_sub.visible = on and _big_sub.text != ""
	if not on:
		return
	var age: float = _big_len - _big_t
	var pop: float = clampf(age / 0.22, 0.0, 1.0)
	_big.scale = Vector2.ONE * snappedf(1.0 + 0.5 * (1.0 - pop) * cos(pop * PI * 1.5), 0.125)
	_big.modulate.a = clampf(_big_t / 0.4, 0.0, 1.0)
	_big_sub.modulate.a = _big.modulate.a * clampf((age - 0.2) / 0.3, 0.0, 1.0)


## El parte: un icono por clase de bicho con cuántos vienen.
func _tick_census() -> void:
	var on: bool = run.night and plan != null and not sheet.is_open
	var i: int = 0
	if on:
		var c: Dictionary[FoeDef, int] = plan.census(cfg)
		for f: FoeDef in c:
			if i >= _census.size():
				break
			_census[i].text = "x%d" % c[f]
			@warning_ignore("integer_division")
			var row: int = i / CENSUS_ROW
			var many: int = mini(c.size() - row * CENSUS_ROW, CENSUS_ROW)
			var x: float = 320.0 + (float(i % CENSUS_ROW) - float(many) * 0.5) * CENSUS_W
			_census[i].position = Vector2(roundf(x) + 28.0, 38.0 + float(row) * CENSUS_H)
			_census[i].visible = true
			i += 1
	_wards_drop = CENSUS_H if i > CENSUS_ROW else 0.0
	for k: int in range(i, _census.size()):
		_census[k].visible = false


## Los elementos de los escudos: de noche, los de mañana con lo que ya se ha despertado (cambian al
## comprar otro); de día, los de hoy.
func _tick_wards() -> void:
	_ward_ids.clear()
	if plan != null and not sheet.is_open and plan.has_wards(cfg):
		if run.night:
			_ward_ids.append_array(FoeWard.elements_for(cfg, run.day, FoeWard.owned_elements()))
		else:
			_ward_ids.append_array(horde.ward_elements())
	_wards.visible = run.night and not _ward_ids.is_empty()
	if _wards.visible:
		_wards.text = tr("ESCUDOS DE MAÑANA:")
		_wards.position = Vector2(_wards_x() - _wards_text() - 6.0, 60.0 + _wards_drop)


func _wards_text() -> float:
	return UiFonts.BOLD.get_string_size(_wards.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x


## Donde empiezan sus iconos.
func _wards_x() -> float:
	var icons: float = float(_ward_ids.size()) * WARD_ICON
	if run.night:
		return roundf(320.0 + (_wards_text() + 6.0 - icons) * 0.5)
	return roundf(320.0 - icons * 0.5)


# --- Dibujo ---------------------------------------------------------------------------------


func _draw() -> void:
	if fort == null:
		return
	if black < 1.0:
		_draw_lesson()
		_draw_tags()
		if run.night:
			_draw_census()
		else:
			_draw_keep_bar()
			_draw_boss_bar()
		_draw_wards()
		_draw_map()
		GameIcons.draw(self, &"stone", Vector2(628.0 - _stone_width() - 23.0, 315.0), 19.0)
		if not fort.cannon.busy():
			_draw_arrows()
		_draw_stack()
		_draw_cannon()
	if _big_t > 0.0 and black < 1.0:
		var a: float = _big.modulate.a * 0.45
		draw_rect(Rect2(0, 88, 640, 36 if _big_sub.text == "" else 58), Color(C_BG, a))
		_draw_portrait()
	if _vignette > 0.0:
		for k: int in 5:
			draw_rect(
				Rect2(k * 4, k * 4, 640 - k * 8, 360 - k * 8),
				Color(C_RED, _vignette * 0.22 * (1.0 - float(k) / 5.0)),
				false,
				4.0
			)
	if black > 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.043, 0.04, 0.14, black))


func _stone_width() -> float:
	return UiFonts.TITLE.get_string_size(_stone.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.HEAD).x


func _bar(r: Rect2, k: float, lag: float, col: Color) -> void:
	draw_rect(r.grow(1), C_BG)
	draw_rect(r, Color("#2a2154"))
	draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * lag), r.size.y)), Color("#ffe2b0"))
	draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * k), r.size.y)), col)
	draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * k), 1)), col.lightened(0.45))


static func health_color(k: float) -> Color:
	return C_RED.lerp(C_GOLD, clampf(k * 2.0, 0.0, 1.0)).lerp(
		C_GREEN, clampf(k * 2.0 - 1.0, 0.0, 1.0)
	)


func _draw_keep_bar() -> void:
	var w: float = fort.shield.ratio()
	var blue: Color = C_RED.lerp(fort.shield.color(), smoothstep(0.12, 0.5, w))
	_bar(BAR_SHIELD, w, _dome_lag, blue.lerp(Color.WHITE, _dome_hit * _dome_hit * 0.5))
	if w <= 0.0 and fmod(_t, 0.6) < 0.3:
		draw_rect(BAR_SHIELD.grow(1), C_RED, false, 1.0)
	var k: float = fort.keep_ratio()
	var col: Color = health_color(k).lerp(Color.WHITE, _keep_flash * 0.7)
	var shake: float = roundf(sin(_t * 70.0) * 2.0 * _keep_flash) if k < 1.0 else 0.0
	_bar(Rect2(BAR_HEART.position + Vector2(shake, 0), BAR_HEART.size), k, _keep_lag, col)
	# Muescas de las oleadas, debajo: por dónde va el día.
	if director.plan == null or _boss.visible:
		return
	var n: int = director.plan.waves.size()
	for i: int in n:
		var at := Vector2(320.0 + (float(i) - float(n - 1) * 0.5) * 12.0, 48.0)
		var on: bool = i <= director.wave
		var c: Color = C_GOLD if on else Color("#5a4a9a")
		if i == director.wave and fmod(_t, 0.8) < 0.4:
			c = Color.WHITE
		elif i > director.wave and i <= director.wave + _stack:
			c = HordeBell.C_ANGRY.lerp(Color.WHITE, _stack_pop)
		draw_rect(Rect2(at - Vector2(3, 2), Vector2(6, 4)).grow(1), C_BG)
		draw_rect(Rect2(at - Vector2(3, 2), Vector2(6, 4)), c)


func _draw_boss_bar() -> void:
	var b: Foe = _boss_foe()
	if b == null:
		return
	var box := Rect2(220, 60, 200, 6)
	_bar(box, clampf(b.hp / b.max_hp, 0.0, 1.0), b._lag, Color("#ff7a3a"))
	if not b.ward.is_up():
		return
	# Con su escudo delante, la vida no se toca: la barra es la del escudo, por golpes.
	var col: Color = FoeWard.element_def(b.ward.element).color
	var k: float = b.ward.left / b.ward.full
	_bar(box, k, k, col)
	for i: int in range(1, roundi(b.ward.full)):
		var x: float = roundf(box.position.x + box.size.x * float(i) / b.ward.full)
		draw_rect(Rect2(x, box.position.y, 1, box.size.y), C_BG)
	var icon: StringName = GrimoireIcons.ELEMENTS[b.ward.element]
	GameIcons.draw(self, icon, Vector2(box.position.x - 22.0, 53.0), 20.0)


## Los elementos que rompen los escudos de hoy (o de mañana).
func _draw_wards() -> void:
	var at := Vector2(_wards_x(), 57.0 + _wards_drop if run.night else 54.0)
	if _boss.visible:
		at.y = 70.0
	for id: StringName in _ward_ids:
		GameIcons.draw(self, GrimoireIcons.ELEMENTS[id], at, WARD_ICON - 2.0)
		at.x += WARD_ICON


func _draw_census() -> void:
	if plan == null or sheet.is_open:
		return
	var i: int = 0
	for f: FoeDef in plan.census(cfg):
		if i >= _census.size():
			break
		var at: Vector2 = _census[i].position + Vector2(-15.0, 4.0)
		_draw_foe_icon(f, at)
		i += 1


## Carita del papel, sacada de su modelo.
func _draw_foe_icon(f: FoeDef, at: Vector2) -> void:
	if f.icon:
		GameIcons.draw_fitted(self, f.icon, at, FACE)


## El retrato del que se estrena, junto a su aviso.
func _draw_portrait() -> void:
	if portrait == null or _big_t <= 0.0:
		return
	var age: float = _big_len - _big_t
	var slide: float = 1.0 - pow(1.0 - clampf(age / 0.35, 0.0, 1.0), 3.0)
	var at := Vector2(lerpf(-PORTRAIT * 0.5, 16.0 + PORTRAIT * 0.5, slide), 118.0)
	GameIcons.draw_fitted(self, portrait, at, PORTRAIT, Color(1, 1, 1, _big.modulate.a))


## Del mundo al plano: el campo arriba y el castillo abajo, como se ve desde la muralla.
static func _on_map(p: Vector3) -> Vector2:
	var at := Vector2(
		MAP.get_center().x - p.x / MAP_M.x,
		MAP.end.y - (p.z - FortLayout.CLIFF_BACK - 1.0) / MAP_M.y
	)
	return at.clamp(MAP.position + Vector2.ONE * 2.0, MAP.end - Vector2.ONE * 2.0)


## El plano: pradera entre dos paredes de roca, con los portales al fondo, el foso y el castillo.
func _draw_map() -> void:
	draw_rect(MAP.grow(5), C_BG)
	draw_rect(MAP.grow(4), C_GOLD.darkened(0.12))
	draw_rect(MAP.grow(3), Color("#7a5a34"))
	draw_rect(MAP.grow(2), C_ROCK)
	draw_rect(MAP, C_GRASS)
	for k: int in 11:
		var at := Vector2(fmod(float(k) * 23.7, 50.0) + 5.0, fmod(float(k) * 17.3, 46.0) + 8.0)
		draw_circle((MAP.position + at).round(), 2.5, C_GRASS_L)
	# La roca, a dientes.
	for k: int in 11:
		var y: float = MAP.position.y + 8.0 * float(k)
		var w: float = 2.0 + 1.5 * float(k % 3)
		draw_rect(Rect2(MAP.position.x, y, w, 8), C_ROCK)
		draw_rect(Rect2(MAP.end.x - 5.0 + w, y, 5.0 - w, 8), C_ROCK)
	for s: int in FortLayout.SECTORS:
		var x: float = FortLayout.SECTOR_X[s]
		var from: Vector2 = _on_map(Vector3(x, 0.0, FortLayout.SPAWN_Z))
		var mid: Vector2 = _on_map(Vector3(x * 0.72, 0.0, 74.0))
		draw_line(from, mid, C_PAVE.darkened(0.3), 2.0)
		draw_line(mid, _on_map(Vector3(x * 0.3, 0.0, 40.0)), C_PAVE.darkened(0.3), 2.0)
		draw_circle(from, 4.0, C_BG)
		draw_circle(from, 3.0, Color("#c04bff"))
	_draw_map_castle()
	for s: int in FortLayout.SECTORS:
		if run.trap_levels[s] > 0:
			draw_circle(_on_map(FortLayout.trap_at(s)), 2.0, FortTrap.COLORS[0])
	var bell: Vector2 = _on_map(FortLayout.BELL)
	draw_circle(bell, 2.5, C_BG)
	draw_circle(bell, 1.5, HordeBell.C_ANGRY if _stack > 0 else C_GOLD)
	for f: Foe in horde.standing():
		var at: Vector2 = _on_map(f.global_position).round()
		if f.foe.is_boss:
			draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), C_BG)
			draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), f.foe.icon_color)
		else:
			var s: float = 2.0 if f.foe.weight >= 2.0 else 1.0
			draw_rect(Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0), C_BG)
			draw_rect(
				Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s)), f.foe.icon_color.lightened(0.2)
			)
	if player == null:
		return
	var here: Vector2 = _on_map(player.global_position)
	var fwd := Vector2(sin(player.rotation.y), cos(player.rotation.y))
	var side := Vector2(-fwd.y, fwd.x)
	for grow: float in [1.5, 0.0]:
		var tip: Vector2 = here + fwd * (5.0 + grow)
		var tail: Vector2 = here - fwd * (3.0 + grow)
		draw_colored_polygon(
			PackedVector2Array([tip, tail + side * (3.0 + grow), tail - side * (3.0 + grow)]),
			C_BG if grow > 0.0 else Color.WHITE
		)


func _draw_map_castle() -> void:
	var x0: float = MAP.position.x
	var w: float = MAP.size.x
	var moat: float = _on_map(Vector3(0, 0, FortLayout.MOAT_OUT)).y
	draw_rect(Rect2(x0, roundf(moat), w, 3), C_WATER)
	var wall: float = roundf(_on_map(Vector3(0, 0, FortLayout.WALL_Z + 2.0)).y)
	draw_rect(Rect2(x0, wall, w, MAP.end.y - wall), Color("#5f9a57"))
	draw_rect(Rect2(x0, wall - 1.0, w, 5), C_BG)
	draw_rect(Rect2(x0, wall, w, 3), Color("#e6dddb"))
	for i: int in DefenseRun.TURRETS:
		var at: Vector2 = _on_map(FortLayout.tower_top(i)).round()
		var on: bool = run.turret_types[i] >= 0
		draw_circle(at, 3.0, C_BG)
		draw_circle(at, 2.0, cfg.turrets[run.turret_types[i]].color if on else Color("#e6dddb"))
	var gun: Vector2 = _on_map(FortLayout.CANNON).round()
	var ready_now: bool = fort.cannon.ready_to_fire()
	draw_rect(Rect2(gun - Vector2(2, 5), Vector2(4, 8)), C_BG)
	draw_rect(Rect2(gun - Vector2(1, 4), Vector2(2, 6)), FortCannon.C_CORE if ready_now else C_ROCK)
	# El cristal, en la torre.
	var heart: Vector2 = _on_map(Vector3.ZERO).round()
	draw_rect(Rect2(heart - Vector2(6, 6), Vector2(12, 12)), C_BG)
	draw_rect(Rect2(heart - Vector2(5, 5), Vector2(10, 10)), Color("#a99bb4"))
	var tone: Color = health_color(fort.keep_ratio()).lerp(Color.WHITE, _keep_flash * 0.8)
	for grow: float in [1.0, 0.0]:
		draw_colored_polygon(
			PackedVector2Array(
				[
					heart + Vector2(0, -5 - grow),
					heart + Vector2(3.0 + grow, 0),
					heart + Vector2(0, 5 + grow),
					heart + Vector2(-3.0 - grow, 0)
				]
			),
			C_BG if grow > 0.0 else tone
		)
	if not fort.shield_up():
		return
	var y: float = roundf(_on_map(Vector3(0, 0, FortLayout.DOME_D)).y)
	var col: Color = C_RED.lerp(fort.shield.color(), smoothstep(0.12, 0.5, fort.shield.ratio()))
	draw_rect(Rect2(x0, y, w, MAP.end.y - y), Color(col, 0.13))
	draw_rect(Rect2(x0, y - 1.0, w, 2), col)
	if _dome_hit > 0.0:
		var hit: float = roundf(_on_map(_dome_at).x)
		draw_rect(Rect2(hit - 5.0, y - 2.0, 10, 4), Color(1, 1, 1, _dome_hit))


## El cartel de lo que toca y la marca de adónde ir (o la flecha del borde, si no se ve).
func _draw_lesson() -> void:
	if _lesson.text == "":
		return
	var font: Font = UiFonts.BOLD
	var w: float = (
		font.get_string_size(_lesson.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x + 20.0
	)
	var box := Rect2(roundf(320.0 - w * 0.5), LESSON_Y - 4.0, roundf(w), 19.0)
	draw_rect(box, Color(C_BG, 0.86))
	draw_rect(box, C_GOLD if fmod(_t, 1.0) < 0.6 else C_GOLD.darkened(0.35), false, 1.0)
	if camera == null or lesson.spot == Vector3.INF:
		return
	var at: Vector3 = lesson.spot + Vector3.UP * 1.6
	var p: Vector2 = camera.unproject_position(at)
	if camera.is_position_behind(at) or not Rect2(40, 0, 560, 280).has_point(p):
		_draw_arrow(at, C_GOLD, "")
		return
	# Nunca encima del cartel.
	p.y = maxf(p.y, LESSON_Y + 48.0)
	p = (p + Vector2(0, -10.0 + 3.0 * sin(_t * 5.0))).round()
	for grow: float in [2.0, 0.0]:
		draw_colored_polygon(
			PackedVector2Array(
				[
					p + Vector2(0, 7 + grow * 1.5),
					p + Vector2(-7 - grow, -4 - grow),
					p + Vector2(7 + grow, -4 - grow)
				]
			),
			C_BG if grow > 0.0 else C_GOLD
		)
	var far: String = tr("%d M") % roundi(camera.global_position.distance_to(at))
	var fw: float = font.get_string_size(far, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
	var tp := Vector2(roundf(p.x - fw * 0.5), p.y - 9.0)
	draw_string_outline(font, tp, far, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, 4, C_BG)
	draw_string(font, tp, far, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, C_GOLD)


func _draw_arrows() -> void:
	if camera == null or run.night:
		return
	if not fort.shield_up():
		_draw_arrow(FortLayout.SHIELD_POST + Vector3.UP * 3.0, C_RED, tr("LEVANTA EL ESCUDO"))
	if _vignette > 0.0:
		_draw_arrow(FortLayout.CRYSTAL, C_GOLD, tr("EL CRISTAL"))
	elif _dome_hit > 0.0 and fort.shield_up():
		_draw_arrow(_dome_at, C_GOLD, tr("EL ESCUDO"))


func _draw_arrow(at: Vector3, col: Color, text: String) -> void:
	var c := Vector2(320, 180)
	var p: Vector2
	var behind: bool = camera.is_position_behind(at)
	p = camera.unproject_position(at)
	if not behind and Rect2(40, 60, 560, 220).has_point(p) and text != "":
		return
	var dir: Vector2 = (p - c).normalized() * (-1.0 if behind else 1.0)
	if absf(dir.x) < 0.2:
		dir = Vector2(signf(dir.x + 0.01), dir.y).normalized()
	var edge: Vector2 = (
		c + dir * minf(282.0 / maxf(absf(dir.x), 0.01), 96.0 / maxf(absf(dir.y), 0.01))
	)
	var side := Vector2(-dir.y, dir.x)
	var beat: float = 2.0 * sin(_t * 9.0)
	edge += dir * beat
	for grow: float in [2.0, 0.0]:
		draw_colored_polygon(
			PackedVector2Array(
				[
					edge + dir * (9.0 + grow),
					edge - dir * (3.0 + grow) + side * (7.0 + grow),
					edge - dir * (3.0 + grow) - side * (7.0 + grow)
				]
			),
			C_BG if grow > 0.0 else col
		)
	if text == "":
		return
	var words: String = tr(text)
	var w: float = (
		UiFonts.BOLD.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
	)
	var tp := Vector2(
		clampf(edge.x - dir.x * 14.0 - (w if dir.x > 0.0 else 0.0), 6.0, 634.0 - w), edge.y + 18.0
	)
	draw_string_outline(
		UiFonts.BOLD, tp, words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, 4, C_BG
	)
	draw_string(UiFonts.BOLD, tp, words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, col)


## La campana acumulando: una luna por oleada llamada y lo que falta para que salgan.
func _draw_stack() -> void:
	if _stack <= 0:
		return
	var w: float = 26.0
	var x0: float = 320.0 - w * float(_stack) * 0.5
	for i: int in _stack:
		var grow: float = 6.0 * _stack_pop if i == _stack - 1 else 0.0
		var at := Vector2(x0 + w * (float(i) + 0.5), 76.0)
		GameIcons.draw(self, &"moon", at - Vector2.ONE * (11.0 + grow * 0.5), 22.0 + grow)
	var bar := Rect2(270, 92, 100, 4)
	draw_rect(bar.grow(1), C_BG)
	bar.size.x = roundf(bar.size.x * director.call_left())
	draw_rect(bar, HordeBell.C_ANGRY)


## Lo que lleva cargado el cañón.
func _draw_cannon() -> void:
	var gun: FortCannon = fort.cannon
	if gun.state != FortCannon.State.CHARGE:
		return
	var k: float = gun.charge()
	var bar := Rect2(220, 240, 200, 8)
	draw_rect(bar.grow(2), C_BG)
	draw_rect(bar, Color("#2a2154"))
	bar.size.x = roundf(bar.size.x * k)
	draw_rect(bar, FortCannon.C_CORE.lerp(Color.WHITE, k * k))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x, 2)), Color(1, 1, 1, 0.55))
	for i: int in range(1, 5):
		draw_rect(Rect2(220.0 + 40.0 * float(i), 240, 1, 8), C_BG)


## Etiquetas de precio (de noche) sobre lo que se puede levantar o mejorar.
func _draw_tags() -> void:
	if camera == null or not run.night or sheet.is_open or black > 0.3:
		return
	for s: FortSites.Site in sites.sites:
		if s == sites.current or not sites.usable(s) or camera.is_position_behind(s.at):
			continue
		var d: float = camera.global_position.distance_to(s.at)
		if d > 48.0:
			continue
		var p: Vector2 = camera.unproject_position(s.at).round()
		if not Rect2(10, 60, 620, 240).has_point(p):
			continue
		var a: float = clampf((48.0 - d) / 12.0, 0.0, 1.0)
		if s.kind == FortSites.Kind.BED:
			GameIcons.draw(self, &"moon", p - Vector2(9, 9), 18.0, Color(1, 1, 1, a))
			continue
		var ok: bool = sites.affordable(s)
		var col: Color = C_GOLD if ok else Color("#8d86a8")
		var text: String = str(sites.cost(s))
		var w: float = (
			15.0
			+ UiFonts.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
		)
		var r := Rect2(p - Vector2(roundf(w * 0.5) + 2.0, 7), Vector2(w + 4.0, 14))
		draw_rect(r, Color(C_BG, 0.8 * a))
		GameIcons.draw(self, &"stone", r.position + Vector2(0, -1), 15.0, Color(1, 1, 1, a))
		draw_string(
			UiFonts.BOLD,
			r.position + Vector2(16, 11),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			UiFonts.SMALL,
			Color(col, a)
		)
