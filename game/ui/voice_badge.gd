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
## Lo entendido se queda este tiempo; de una charla, sólo el final.
const HEARD_SEC: float = 2.5
const HEARD_CHARS: int = 32
## Si no funciona se dice un momento y se quita: hay quien no tiene micrófono.
const BROKEN_SEC: float = 6.0
## Volumen a partir del que se enciende.
const HEAR_LEVEL: float = 0.04
## Altura del nombre bajo la mira y sitio del micrófono desde la esquina, sobre "ESC: MENÚ".
const NAME_Y: float = 74.0
const MIC_AT := Vector2(14.0, -24.0)

var voice: VoiceSpells:
	set(value):
		voice = value
		voice.heard.connect(_on_heard)
		voice.understood.connect(_on_understood)

var _name: String = ""
var _color: Color = C_OK
var _left: float = 0.0
## Lo último que se ha entendido, junto al micrófono.
var _text_heard: String = ""
var _heard_left: float = 0.0
var _broken_for: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _on_heard(spell: Resource, known: bool) -> void:
	_name = "¡%s!" % tr(str(spell.get(&"display_name"))).to_upper()
	_color = C_OK if known else C_FAIL
	_left = SHOW_SEC
	_text_heard = _name
	_heard_left = HEARD_SEC


func _on_understood(text: String) -> void:
	_text_heard = text.to_upper()
	if _text_heard.length() > HEARD_CHARS:
		var end: String = _text_heard.right(HEARD_CHARS)
		_text_heard = "..." + end.substr(end.find(" ") + 1)
	_heard_left = HEARD_SEC


func _process(delta: float) -> void:
	_broken_for = _broken_for + delta if voice != null and _broken() else 0.0
	visible = (voice != null and voice.state != VoiceSpells.State.OFF and _broken_for < BROKEN_SEC)
	if visible:
		_left = maxf(0.0, _left - HitStop.real(delta))
		_heard_left = maxf(0.0, _heard_left - HitStop.real(delta))
		queue_redraw()


func _draw() -> void:
	var color: Color = C_IDLE
	if _broken():
		color = C_FAIL
	elif _left > 0.0:
		color = _color
	elif voice.is_listening() and voice.level > HEAR_LEVEL:
		color = C_HEAR
	_draw_mic(Vector2(0.0, size.y) + MIC_AT, color)
	var note: String = ""
	match voice.state:
		VoiceSpells.State.DOWNLOADING:
			note = tr("BAJANDO LA VOZ: %d %%") % roundi(voice.download * 100.0)
		VoiceSpells.State.FAILED:
			note = tr("NO SE PUDO BAJAR LA VOZ")
		VoiceSpells.State.NO_MIC:
			note = tr("NO HAY MICRÓFONO")
	var note_color: Color = C_IDLE.lightened(0.4)
	if note == "" and _heard_left > 0.0:
		note = _text_heard
		if _left > 0.0 and note == _name:
			note_color = _color
	if note != "":
		var by: Vector2 = Vector2(0.0, size.y) + MIC_AT + Vector2(10.0, 0.0)
		_text(note, by, HORIZONTAL_ALIGNMENT_LEFT, note_color)
	if _left <= 0.0:
		return
	var at := Vector2(floorf(size.x * 0.5) - 200.0, floorf(size.y * 0.5) + NAME_Y)
	_text(_name, at, HORIZONTAL_ALIGNMENT_CENTER, _color)


func _broken() -> bool:
	return voice.state == VoiceSpells.State.NO_MIC or voice.state == VoiceSpells.State.FAILED


func _text(text: String, at: Vector2, align: HorizontalAlignment, color: Color) -> void:
	var border: int = UiFonts.OUTLINE * 2
	draw_string_outline(UiFonts.BOLD, at, text, align, 400.0, UiFonts.SMALL, border, C_BACK)
	draw_string(UiFonts.BOLD, at, text, align, 400.0, UiFonts.SMALL, color)


## Cápsula, arco y pie; tachado si no funciona.
func _draw_mic(at: Vector2, color: Color) -> void:
	draw_rect(Rect2(at + Vector2(-4, -13), Vector2(9, 16)), C_BACK)
	draw_rect(Rect2(at + Vector2(-1, -12), Vector2(3, 7)), color)
	draw_rect(Rect2(at + Vector2(-3, -7), Vector2(1, 3)), color)
	draw_rect(Rect2(at + Vector2(3, -7), Vector2(1, 3)), color)
	draw_rect(Rect2(at + Vector2(-2, -4), Vector2(5, 1)), color)
	draw_rect(Rect2(at + Vector2(0, -3), Vector2(1, 3)), color)
	draw_rect(Rect2(at + Vector2(-2, 0), Vector2(5, 1)), color)
	if _broken():
		for i: int in 11:
			draw_rect(Rect2(at + Vector2(i - 5, -11 + i), Vector2.ONE), color)
