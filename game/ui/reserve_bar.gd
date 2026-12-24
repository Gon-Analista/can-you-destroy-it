class_name ReserveBar
extends Control
## La Reserva en el HUD: una barra abajo en el centro con lo que queda para lanzar. Se ve lo que
## costará el combinado que se está cargando (el trozo que late), brilla cuando se rellena deprisa
## y se sacude en rojo si se quiere lanzar sin que llegue. Llena un rato, se atenúa.
## Dibujada a píxel entero, como el resto del HUD.

## Veces por sesión que se explica con palabras; luego basta la barra.
const EMPTY_HINTS: int = 3
const C_SHADOW := Color("#14183a")
const C_FRAME := Color("#654fae")
const C_FILL := Color("#3fb6e8")
const C_FILL_DARK := Color("#2a6fc0")
const C_LIGHT := Color("#c9f6ff")
const C_COST := Color("#ffd27a")
const C_EMPTY := Color("#ff5a6a")
const C_TEXT := Color("#a5dae5")
const HEIGHT: int = 6
## Ancho (px) con la Reserva sin mejoras y cuánto crece por cada punto de más.
const BASE_WIDTH: float = 96.0
const WIDTH_PER_POINT: float = 0.32
## Segundos llena hasta que se atenúa.
const DIM_AFTER_SEC: float = 2.5

var _shown: float = 1.0
var _trail: float = 1.0
var _shake: float = 0.0
var _full_t: float = 0.0
var _need: float = 0.0
var _hints: int = 0
var _t: float = 0.0
var _title: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title = Label.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override(&"font", UiFonts.BOLD)
	_title.add_theme_font_size_override(&"font_size", UiFonts.SMALL)
	_title.add_theme_color_override(&"font_color", C_TEXT)
	UiFonts.outline(_title, C_SHADOW)
	_title.position = Vector2(220, 337)
	_title.size = Vector2(200, UiFonts.LINE)
	add_child(_title)
	Events.reserve_empty.connect(_on_empty)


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
	_shown = lerpf(_shown, r.ratio(), 1.0 - exp(-delta * 18.0))
	_trail = maxf(_shown, _trail - delta * 0.6)
	_shake = maxf(0.0, _shake - delta * 2.5)
	_full_t = _full_t + delta if r.ratio() >= 0.999 else 0.0
	modulate.a = lerpf(
		modulate.a, 0.35 if _full_t > DIM_AFTER_SEC else 1.0, 1.0 - exp(-delta * 8.0)
	)
	_title.text = "%s  %d / %d" % [tr("RESERVA"), floori(r.value + 0.001), roundi(r.max_value)]
	_title.add_theme_color_override(&"font_color", C_TEXT.lerp(C_EMPTY, _shake))
	queue_redraw()


## Lo que costará soltar el combinado que se está cargando (0 si no se carga nada).
func _pending_cost() -> float:
	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return 0.0
	var caster: SpellCaster = player.get_caster()
	return caster.recipe_cost(caster.current_recipe()) if caster.is_combining() else 0.0


func _draw() -> void:
	var r: ManaReserve = GameState.reserve
	var w: float = roundf(
		BASE_WIDTH + (r.max_value - GameState.BALANCE.reserve_max) * WIDTH_PER_POINT
	)
	var x: float = roundf(320.0 - w * 0.5 + sin(_t * 60.0) * 3.0 * _shake)
	var box := Rect2(x, 350, w, HEIGHT)
	draw_rect(box.grow(2), C_SHADOW)
	draw_rect(box.grow(1), C_FRAME.lerp(C_EMPTY, _shake))
	draw_rect(box, C_SHADOW.lerp(C_FILL_DARK, 0.25))
	# Lo recién gastado se queda un momento en claro.
	draw_rect(Rect2(x, 350, roundf(w * _trail), HEIGHT), Color(C_LIGHT, 0.55))
	var fw: float = roundf(w * _shown)
	draw_rect(Rect2(x, 350, fw, HEIGHT), C_FILL_DARK)
	var resting: bool = r.is_resting() and r.ratio() < 0.999
	draw_rect(Rect2(x, 350, fw, HEIGHT - 2), C_FILL.lerp(C_LIGHT, 0.35 if resting else 0.0))
	draw_rect(Rect2(x, 351, fw, 1), C_LIGHT)
	if resting and fw > 4.0:
		# Rellenándose deprisa: un brillo que corre hacia la punta.
		var sx: float = fmod(floorf(_t * 14.0) * 5.0, fw - 3.0)
		draw_rect(Rect2(x + sx, 350, 3, HEIGHT), Color.WHITE)
	var cost: float = _pending_cost()
	if cost > 0.0:
		var cw: float = minf(roundf(w * cost / r.max_value), fw)
		draw_rect(Rect2(x + fw - cw, 350, cw, HEIGHT), Color(C_COST, 0.55 + 0.35 * sin(_t * 12.0)))
	if _shake > 0.0:
		# Hasta dónde tendría que llegar.
		var nx: float = x + minf(roundf(w * _need / r.max_value), w - 1.0)
		draw_rect(Rect2(nx, 347, 1, HEIGHT + 5), C_EMPTY)
