class_name TimeVeil
extends CanvasLayer
## Lo que se ve al parar el tiempo (Artes): una onda barre el valle y le quita el color
## (`time_veil.gdshader`). Va dentro del SubViewport del valle, así que la magia HD, las manos y el
## HUD siguen en color. Sus tiempos son reales. Apagado no cuesta nada (se esconde).

const SHADER: Shader = preload("res://spells/arts/time_veil.gdshader")
const IN_SEC: float = 0.38
const OUT_SEC: float = 0.45

var _rect: ColorRect
var _mat: ShaderMaterial
var _wave: float = 0.0
var _target: float = 0.0


func _ready() -> void:
	layer = 5
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect.material = _mat
	add_child(_rect)
	visible = false
	set_process(false)


func stop_time(tint: Color, strength: float) -> void:
	_mat.set_shader_parameter(&"tint", tint)
	_mat.set_shader_parameter(&"strength", strength)
	_mat.set_shader_parameter(&"edge", HdFx.flash_scale)
	_target = 1.0
	visible = true
	set_process(true)


func resume_time() -> void:
	_target = 0.0


func _process(delta: float) -> void:
	var dt: float = HitStop.real(delta)
	_wave = move_toward(_wave, _target, dt / (IN_SEC if _target > 0.5 else OUT_SEC))
	var eased: float = 1.0 - pow(1.0 - _wave, 2.0)
	_mat.set_shader_parameter(&"wave", eased)
	if _wave <= 0.0 and _target <= 0.0:
		visible = false
		set_process(false)
