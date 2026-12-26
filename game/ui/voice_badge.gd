class_name VoiceBadge
extends Control
## Los hechizos por voz (`VoiceSpells`) en el HUD: un micrófono pequeño abajo a la izquierda, que se
## enciende al oír algo, y bajo la mira, un momento, el hechizo que se acaba de decir.

const C_BACK := Color("#14183a")
const C_IDLE := Color("#6a78b8")
const C_HEAR := Color("#7fe8ff")
const C_OK := Color("#ffd27a")
const C_FAIL := Color("#ff5a4a")
const SHOW_SEC: float = 1.4
## Volumen a partir del que se enciende.
const HEAR_LEVEL: float = 0.04
## Altura del nombre bajo la mira y sitio del micrófono desde la esquina, sobre "ESC: MENÚ".
const NAME_Y: float = 74.0
const MIC_AT := Vector2(14.0, -24.0)

var voice: VoiceSpells:
	set(value):
		voice = value
		voice.heard.connect(_on_heard)

var _name: String = ""
var _color: Color = C_OK
var _left: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _on_heard(spell: Resource, known: bool) -> void:
	_name = "¡%s!" % tr(str(spell.get(&"display_name"))).to_upper()
	_color = C_OK if known else C_FAIL
	_left = SHOW_SEC


func _process(delta: float) -> void:
	visible = (
		voice != null
		and voice.state != VoiceSpells.State.OFF
		and voice.state != VoiceSpells.State.LOADING
	)
	if visible:
		_left = maxf(0.0, _left - HitStop.real(delta))
		queue_redraw()


func _draw() -> void:
	var color: Color = C_IDLE
	if voice.state == VoiceSpells.State.NO_MIC:
		color = C_FAIL
	elif _left > 0.0:
		color = _color
	elif voice.is_listening() and voice.level > HEAR_LEVEL:
		color = C_HEAR
	_draw_mic(Vector2(0.0, size.y) + MIC_AT, color)
	if _left <= 0.0:
		return
	var at := Vector2(floorf(size.x * 0.5) - 200.0, floorf(size.y * 0.5) + NAME_Y)
	var center := HORIZONTAL_ALIGNMENT_CENTER
	var border: int = UiFonts.OUTLINE * 2
	draw_string_outline(UiFonts.BOLD, at, _name, center, 400.0, UiFonts.SMALL, border, C_BACK)
	draw_string(UiFonts.BOLD, at, _name, center, 400.0, UiFonts.SMALL, _color)


## Cápsula, arco y pie; tachado si no hay micrófono.
func _draw_mic(at: Vector2, color: Color) -> void:
	draw_rect(Rect2(at + Vector2(-4, -13), Vector2(9, 16)), C_BACK)
	draw_rect(Rect2(at + Vector2(-1, -12), Vector2(3, 7)), color)
	draw_rect(Rect2(at + Vector2(-3, -7), Vector2(1, 3)), color)
	draw_rect(Rect2(at + Vector2(3, -7), Vector2(1, 3)), color)
	draw_rect(Rect2(at + Vector2(-2, -4), Vector2(5, 1)), color)
	draw_rect(Rect2(at + Vector2(0, -3), Vector2(1, 3)), color)
	draw_rect(Rect2(at + Vector2(-2, 0), Vector2(5, 1)), color)
	if voice.state == VoiceSpells.State.NO_MIC:
		for i: int in 11:
			draw_rect(Rect2(at + Vector2(i - 5, -11 + i), Vector2.ONE), color)
