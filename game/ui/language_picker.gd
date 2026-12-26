class_name LanguagePicker
extends HBoxContainer
## Los idiomas del juego uno al lado del otro, cada uno con su propio nombre (se entiende aunque no
## se lea el idioma puesto) y el elegido en dorado. Está en el título y en la pausa; en Opciones hay
## además un botón que los recorre. Pulsar uno lo pone al momento y lo guarda.

signal picked

const OK_SFX: AudioStream = preload("res://audio/sfx/sfx_book_open_01.ogg")
const TICK_SFX: AudioStream = preload("res://audio/sfx/sfx_ui_tick_01.ogg")
const GAP: int = 4


func _init(width: float = 160.0) -> void:
	name = "LanguagePicker"
	custom_minimum_size = Vector2(width, 20)
	add_theme_constant_override(&"separation", GAP)


func _ready() -> void:
	var codes: PackedStringArray = Settings.locales()
	visible = codes.size() > 1
	for code: String in codes:
		_add(code)


func _add(code: String) -> void:
	var on: bool = code == Settings.current_locale()
	var b := Button.new()
	b.text = Settings.language_name(code)
	# Es el nombre propio del idioma: no se traduce.
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size = Vector2(0, 20)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_color_override(&"font_color", GameMenu.C_GOLD_LIGHT if on else GameMenu.C_CYAN)
	b.pressed.connect(_pick.bind(code))
	b.mouse_entered.connect(func() -> void: AudioDirector.play_sfx(TICK_SFX, -10.0))
	b.focus_entered.connect(func() -> void: AudioDirector.play_sfx(TICK_SFX, -14.0))
	add_child(b)


func _pick(code: String) -> void:
	AudioDirector.play_sfx(OK_SFX, -10.0)
	if code == Settings.current_locale():
		return
	Settings.set_locale(code)
	picked.emit()
