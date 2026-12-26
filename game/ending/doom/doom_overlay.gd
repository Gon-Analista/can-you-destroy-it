class_name DoomOverlay
extends Control
## Lo que DOOM escribe en la pantalla, que es lo justo: el cartel al aprenderlo, NO USAR mientras se
## mantiene la tecla, y al final, en negro, renacer o cerrar el juego. Va dentro del HUD, por debajo
## del Altar del Renacer.

signal reborn

const C_BLOOD := Color("#ff2a22")
const C_DARK := Color("#1c0610")
const C_PAPER := Color("#e8cfa6")
const SHUTTER_SEC: float = 4.2
const OK_SFX: AudioStream = preload("res://audio/sfx/sfx_book_open_01.ogg")

var _edge: TextureRect
var _black: ColorRect
var _big: Label
var _small: Label
var _line: Label
var _hold: float = 0.0
var _learned: float = -1.0
var _choice: HBoxContainer
var _offer: float = -1.0
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge = TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.35, 0.75, 1.0])
	g.colors = PackedColorArray(
		[Color(0.2, 0, 0.02, 0), Color(0.2, 0, 0.02, 0.6), Color(0.03, 0, 0.01, 1)]
	)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	tex.width = 160
	tex.height = 90
	_edge.texture = tex
	_edge.stretch_mode = TextureRect.STRETCH_SCALE
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_edge)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_big = _label(UiFonts.TITLE, UiFonts.BIG, C_BLOOD, 118.0, 30.0)
	_small = _label(UiFonts.BOLD, UiFonts.SMALL, C_PAPER, 152.0, UiFonts.LINE)
	_line = _label(UiFonts.TITLE, UiFonts.HEAD, C_PAPER, 146.0, UiFonts.HEAD_LINE)
	_line.visible = false
	_choice = HBoxContainer.new()
	_choice.theme = GameMenu.make_theme()
	_choice.position = Vector2(160.0, 186.0)
	_choice.size = Vector2(320.0, 20.0)
	_choice.add_theme_constant_override(&"separation", 12)
	_choice.visible = false
	add_child(_choice)
	_button("RENACER", _reborn)
	_button("CERRAR EL JUEGO", _quit)
	set_black(0.0)
	warn(0.0)


func _label(font: Font, px: int, color: Color, y: float, h: float) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", color)
	UiFonts.outline(l, C_DARK)
	l.position = Vector2(0.0, y)
	l.size = Vector2(640.0, h)
	add_child(l)
	return l


func _button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = tr(text)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	_choice.add_child(b)


## 0..1: cuánto se lleva mantenida la tecla.
func warn(k: float) -> void:
	_hold = k
	if k > 0.0:
		_learned = -1.0


## Cartel al coger el pergamino.
func show_learned(key: String) -> void:
	_learned = 0.0
	_big.text = "DOOM"
	_small.text = tr("NO USAR") + "  ·  " + tr("MANTÉN %s PARA USAR") % key


## 0..1: cuánto tapa el negro.
func set_black(k: float) -> void:
	_black.color.a = clampf(k, 0.0, 1.0)
	_black.visible = k > 0.0


## Ya no queda nada más que elegir.
func offer() -> void:
	_offer = 0.0
	_line.text = tr("SIENTES LA ENERGÍA PARA RENACER")
	_line.visible = true
	_choice.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(_choice.get_child(0) as Button).grab_focus.call_deferred()


func _reborn() -> void:
	if _offer < 0.0:
		return
	_offer = -1.0
	_line.visible = false
	_choice.visible = false
	AudioDirector.play_sfx(OK_SFX, -10.0)
	reborn.emit()


## Se guarda con el valle sin cristal y DOOM aprendido: al volver se puede lanzar otra vez.
func _quit() -> void:
	SaveSystem.save_game()
	get_tree().quit()


func _process(delta: float) -> void:
	_t += delta
	if _learned >= 0.0:
		_learned += delta
		if _learned > SHUTTER_SEC:
			_learned = -1.0
	var banner: float = 0.0
	if _learned >= 0.0:
		banner = minf(_learned * 5.0, (SHUTTER_SEC - _learned) * 2.0)
	var on: bool = _hold > 0.0
	_big.visible = on or _learned >= 0.0
	_small.visible = _learned >= 0.0
	_big.modulate.a = 1.0 if on else clampf(banner, 0.0, 1.0)
	_small.modulate.a = _big.modulate.a
	_big.position = Vector2(0.0, 118.0)
	if on:
		_big.text = tr("NO USAR")
		# Tiembla a píxel entero, cada vez más.
		var amp: float = 1.0 + 4.0 * _hold * _hold
		_big.position += Vector2(randf_range(-amp, amp), randf_range(-amp, amp)).round()
		_big.modulate.a = 1.0 if fmod(_t * (5.0 + 9.0 * _hold), 1.0) < 0.72 else 0.45
	_edge.modulate.a = maxf(smoothstep(0.0, 0.9, _hold), 0.35 * clampf(banner, 0.0, 1.0))
	_edge.visible = _edge.modulate.a > 0.0
	if _offer >= 0.0:
		_offer += delta
		_line.modulate.a = smoothstep(0.0, 1.6, _offer)
		_choice.modulate.a = smoothstep(1.0, 2.0, _offer)
