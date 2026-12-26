class_name FreeMouseHint
extends Control
## Mientras se apunta, arriba a la derecha: la tecla Alt y qué hace. Al principio con palabras;
## cuando ya se han visto unas cuantas fichas, sólo la tecla, apagada, para no olvidarla.

const C_SHADOW := Color("#14183a")
const C_KEY := Color("#f2f6ff")
const C_EDGE := Color("#a5dae5")
const KEY := Rect2(609, 20, 25, 12)

var _text: Label
var _hud: Hud


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud = get_parent() as Hud
	_text = Label.new()
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.position = Vector2(KEY.position.x - 305.0, KEY.position.y)
	_text.size = Vector2(300, UiFonts.LINE)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiFonts.outline(_text, C_SHADOW)
	add_child(_text)
	Events.locale_changed.connect(_relocalize)
	_relocalize()


func _relocalize() -> void:
	_text.text = tr("RATÓN: MIRAR TUS HECHIZOS")


func _process(_delta: float) -> void:
	visible = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _hud.in_intro()
	if visible:
		_text.visible = GameState.progression.times(&"hud_card") < FreeMouse.LEARNED
		modulate.a = 1.0 if _text.visible else 0.55


func _draw() -> void:
	draw_rect(KEY.grow(1.0), C_SHADOW)
	draw_rect(KEY, C_EDGE.darkened(0.35))
	draw_rect(Rect2(KEY.position, KEY.size - Vector2(0, 2)), C_KEY)
	var w: float = (
		UiFonts.BOLD.get_string_size("ALT", HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL).x
	)
	var at := Vector2(KEY.get_center().x - w * 0.5, KEY.position.y + 9.0).round()
	draw_string(UiFonts.BOLD, at, "ALT", HORIZONTAL_ALIGNMENT_LEFT, -1, UiFonts.SMALL, C_SHADOW)
