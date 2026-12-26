class_name VoiceBadge
extends Control
## Mientras se mantiene la tecla de hablar (`VoiceSpells`): el micrófono, su volumen y lo que se va
## entendiendo, bajo la mira. Al soltar se queda un momento con lo que entendió.

const C_BACK := Color("#14183a")
const C_LISTEN := Color("#7fe8ff")
const C_OK := Color("#ffd27a")
const C_FAIL := Color("#ff5a4a")
const LINGER_SEC: float = 1.6
const TOP: float = 58.0
const BAR_W: float = 60.0

var voice: VoiceSpells:
	set(value):
		voice = value
		voice.changed.connect(_on_changed)

var _left: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)


func _on_changed() -> void:
	if voice.state == VoiceSpells.State.LISTENING:
		_left = LINGER_SEC
		visible = true
		set_process(true)


func _process(delta: float) -> void:
	if voice.state != VoiceSpells.State.LISTENING:
		_left -= HitStop.real(delta)
		if _left <= 0.0:
			visible = false
			set_process(false)
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = (size * 0.5).floor() + Vector2(0.0, TOP)
	var listening: bool = voice.state == VoiceSpells.State.LISTENING
	var color: Color = C_OK if voice.matched else C_LISTEN
	var text: String = voice.heard.to_upper()
	if text == "" and listening:
		text = tr("TE ESCUCHO...")
	elif not listening and voice.state == VoiceSpells.State.READY and not voice.matched:
		color = C_FAIL
		text = tr("NO TE ENTENDÍ") if text == "" else text + " ?"
	# Micrófono: cápsula, arco y pie.
	draw_rect(Rect2(c + Vector2(-4, -13), Vector2(9, 16)), C_BACK)
	draw_rect(Rect2(c + Vector2(-1, -12), Vector2(3, 7)), color)
	draw_rect(Rect2(c + Vector2(-3, -7), Vector2(1, 3)), color)
	draw_rect(Rect2(c + Vector2(3, -7), Vector2(1, 3)), color)
	draw_rect(Rect2(c + Vector2(-2, -4), Vector2(5, 1)), color)
	draw_rect(Rect2(c + Vector2(0, -3), Vector2(1, 3)), color)
	draw_rect(Rect2(c + Vector2(-2, 0), Vector2(5, 1)), color)
	if listening:
		var w: float = roundf(BAR_W * clampf(voice.level * 2.0, 0.0, 1.0))
		draw_rect(Rect2(c + Vector2(-BAR_W * 0.5 - 1.0, 5.0), Vector2(BAR_W + 2.0, 4.0)), C_BACK)
		draw_rect(Rect2(c + Vector2(-roundf(w * 0.5), 6.0), Vector2(w, 2.0)), color)
	var at := Vector2(c.x - 200.0, c.y + 21.0)
	var font: Font = UiFonts.BOLD
	draw_string_outline(
		font,
		at,
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		400.0,
		UiFonts.SMALL,
		UiFonts.OUTLINE * 2,
		C_BACK
	)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 400.0, UiFonts.SMALL, color)
