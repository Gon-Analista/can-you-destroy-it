class_name PylonBar
extends Control
## Barra del Pilón de Maná, bajo el panel del mago. Sólo sale cuando dice algo: al entregar
## cristales (y un rato después), junto al Pilón o su Tragón y con el ratón suelto. El resto del
## tiempo no está.

const C_TEXT := Color("#f2f6ff")
const C_SHADOW := Color("#14183a")
const C_CYAN := Color("#a5dae5")
const C_GOLD := Color("#ffd27a")
const C_GOLD_DARK := Color("#d8a23a")
const C_PINK := Color("#ff7ad9")
const C_VIOLET := Color("#c79bff")
const C_DEEP := Color("#654fae")
const BAR := Rect2(2, 16, 140, 6)
## Segundos que se queda tras una entrega y distancia (m) al Pilón a la que ya está puesta.
const HOLD_SEC: float = 5.0
const NEAR_M: float = 13.0

var _title: Label
var _pct: Label
var _fill: float = 0.0
var _flash: float = 0.0
var _hold: float = 0.0
var _t: float = 0.0
var _pylon: ManaPylon
var _player: Node3D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(146, 26)
	modulate.a = 0.0
	_title = _label(C_CYAN, HORIZONTAL_ALIGNMENT_LEFT)
	_pct = _label(C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_fill = ManaPylon.display_fill(GameState.progression.pylon_ratio())
	Events.shard_delivered.connect(_on_delivered)
	Events.locale_changed.connect(_relocalize)
	_relocalize()


func _relocalize() -> void:
	_title.text = tr("PILÓN DE MANÁ")


func _on_delivered(_value: int) -> void:
	_flash = 1.0
	_hold = HOLD_SEC


func _process(delta: float) -> void:
	_t += delta
	_hold = maxf(0.0, _hold - delta)
	_flash = maxf(0.0, _flash - delta * 3.0)
	# La barra sube con la misma curva que el líquido del Pilón.
	var ratio: float = GameState.progression.pylon_ratio()
	_fill = lerpf(_fill, ManaPylon.display_fill(ratio), 1.0 - exp(-delta * 4.0))
	var goal: float = 1.0 if _hold > 0.0 or FreeMouse.active or _is_near() else 0.0
	modulate.a = move_toward(modulate.a, goal, delta * 4.0)
	visible = modulate.a > 0.0
	if visible:
		_pct.text = _percent(ratio)
		queue_redraw()


func _is_near() -> bool:
	if _pylon == null:
		_pylon = get_tree().get_first_node_in_group(&"mana_pylon") as ManaPylon
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if _pylon == null or _player == null:
		return false
	var at: Vector3 = _player.global_position
	if at.distance_to(_pylon.global_position) < NEAR_M:
		return true
	var glutton: CrystalGlutton = _pylon.glutton()
	return glutton != null and at.distance_to(glutton.global_position) < NEAR_M


func _draw() -> void:
	draw_rect(BAR.grow(2), C_SHADOW)
	draw_rect(BAR.grow(1), C_GOLD_DARK)
	draw_rect(BAR, C_DEEP.darkened(0.5))
	var w: float = floorf(BAR.size.x * _fill)
	if w >= 1.0:
		var at: Vector2 = BAR.position
		var h: float = BAR.size.y
		draw_rect(Rect2(at, Vector2(w, h)), C_DEEP)
		draw_rect(Rect2(at, Vector2(w, h - 2)), C_VIOLET.lerp(Color.WHITE, _flash * 0.7))
		draw_rect(Rect2(at + Vector2(0, 1), Vector2(w, 1)), C_PINK)
		# Brillo que recorre el líquido a saltos.
		var sx: float = fmod(floorf(_t * 12.0) * 6.0, w)
		draw_rect(Rect2(at + Vector2(sx, 2), Vector2(minf(3.0, w - sx), 2)), Color(1, 1, 1, 0.8))
		draw_rect(Rect2(at + Vector2(w - 1, 0), Vector2(1, h)), Color("#c9f6ff"))
	for i: int in ManaPylon.MARKS.size():
		var x: float = (
			BAR.position.x + floorf(BAR.size.x * ManaPylon.display_fill(ManaPylon.MARKS[i]))
		)
		var lit: bool = ManaPylon.mark_reached(GameState.progression.pylon_ratio(), i)
		var col: Color = C_GOLD if lit else C_GOLD_DARK
		draw_rect(Rect2(x, BAR.position.y - 1, 1, BAR.size.y + 2), col)


## "0,0042 %" al principio, "12,5 %" más adelante: siempre se ve moverse.
static func _percent(ratio: float) -> String:
	var pct: float = ratio * 100.0
	var txt: String
	if pct <= 0.0:
		txt = "0"
	elif pct < 0.01:
		txt = "%.4f" % pct
	elif pct < 1.0:
		txt = "%.3f" % pct
	elif pct < 10.0:
		txt = "%.2f" % pct
	else:
		txt = "%.1f" % pct
	return NumberText.decimal(txt) + " %"


func _label(color: Color, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", UiFonts.BOLD)
	l.add_theme_font_size_override(&"font_size", UiFonts.SMALL)
	l.add_theme_color_override(&"font_color", color)
	UiFonts.outline(l, C_SHADOW)
	l.position = Vector2(BAR.position.x, 0)
	l.size = Vector2(BAR.size.x, UiFonts.LINE)
	add_child(l)
	return l
