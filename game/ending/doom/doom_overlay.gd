class_name DoomOverlay
extends Control
## Lo que DOOM escribe en la pantalla: el cartel al aprenderlo, los avisos cada vez menos educados
## mientras se mantiene la tecla, el negro del final y sus dos frases. Va dentro del HUD, por debajo
## del Altar del Renacer.

const C_BLOOD := Color("#ff2a22")
const C_DARK := Color("#1c0610")
const C_PAPER := Color("#e8cfa6")
const SHUTTER_SEC: float = 4.2
const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
const TYPE_SEC: float = 0.075
## Lo que dice mientras se mantiene la tecla, de menos a más.
# i18n
const WARNINGS: PackedStringArray = ["NO USAR", "HE DICHO QUE NO", "¡SUELTA LA R!"]
## Lo que queda después.
# i18n
const LAST_WORDS: PackedStringArray = ["NO QUEDA NADA.", "SALVO UN ECO."]

var _edge: TextureRect
var _black: ColorRect
var _big: Label
var _small: Label
var _line: Label
var _hold: float = 0.0
var _learned: float = -1.0
var _typed: String = ""
var _type_t: float = -1.0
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
	_line = _label(UiFonts.TITLE, UiFonts.HEAD, C_PAPER, 173.0, UiFonts.HEAD_LINE)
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


## 0..1: cuánto se lleva mantenida la tecla.
func warn(k: float) -> void:
	_hold = k
	if k > 0.0:
		_learned = -1.0


## Cartel al coger el pergamino.
func show_learned(key: String) -> void:
	_learned = 0.0
	_big.text = "DOOM"
	_small.text = tr("NO USAR") + "  ·  " + tr("MANTÉN %s SI QUIERES QUE SE ACABE TODO") % key


## 0..1: cuánto tapa el negro.
func set_black(k: float) -> void:
	_black.color.a = clampf(k, 0.0, 1.0)
	_black.visible = k > 0.0


## Una frase, letra a letra, en mitad del negro ("" la quita).
func say(text: String) -> void:
	_typed = text
	_type_t = 0.0 if text != "" else -1.0
	_line.text = ""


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
		_big.text = tr(WARNINGS[mini(floori(_hold * 3.0), 2)])
		# Tiembla a píxel entero, cada vez más.
		var amp: float = 1.0 + 4.0 * _hold * _hold
		_big.position += Vector2(randf_range(-amp, amp), randf_range(-amp, amp)).round()
		_big.modulate.a = 1.0 if fmod(_t * (5.0 + 9.0 * _hold), 1.0) < 0.72 else 0.45
	_edge.modulate.a = maxf(smoothstep(0.0, 0.9, _hold), 0.35 * clampf(banner, 0.0, 1.0))
	_edge.visible = _edge.modulate.a > 0.0
	_line.visible = _type_t >= 0.0
	if _type_t >= 0.0:
		_type_t += delta
		var n: int = clampi(floori(_type_t / TYPE_SEC), 0, _typed.length())
		if n != _line.text.length():
			_line.text = _typed.substr(0, n)
			AudioDirector.play_sfx(TICK_SFX, -20.0, 0.6)
