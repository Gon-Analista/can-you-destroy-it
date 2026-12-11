class_name PixelSnapCamera
extends Camera3D
## Cámara que dibuja el valle a baja resolución sin que "hierva" al mirar alrededor.
##
## El problema: a baja resolución, cada giro de ratón deja caer los píxeles en un sitio un
## poco distinto de la rejilla y los bordes (árboles, tejados, montañas, aristas del cristal)
## parpadean y se arrastran. La solución clásica del pixel art en 3D: la cámara que dibuja sólo
## gira en pasos de un píxel exacto (el ángulo que ocupa un píxel en el centro de la pantalla),
## así el valle siempre cae en la misma rejilla y no titila; lo que sobra del giro (menos de un
## píxel) se compensa desplazando la imagen ya escalada a la resolución de la pantalla
## (`world_view.gdshader`), así que el movimiento se sigue viendo suave.
##
## La cámara del jugador (`CameraRig`) sigue siendo la de juego: apuntar, manos, HUD y la
## capa de magia leen su giro suave, que es justo lo que se ve tras la compensación. Esta sólo
## la copia cada fotograma (después de todo: `process_priority` alto) con el giro redondeado.
## La sacudida (alabeo) no se redondea. El desplazamiento queda en el parámetro global
## `world_view_shift` (en UV) para que la magia lea la profundidad del valle donde toca.

## Resolución del valle (la del SubViewport; cambia con Opciones > Detalle del valle).
var low_res := Vector2(640.0, 360.0)

## Apagada: copia la cámara tal cual (para comparar con `--no-pixel-snap`).
var enabled: bool = true
## Desplazamiento de la imagen en píxeles del valle (+x derecha, +y abajo).
var shift_px := Vector2.ZERO

var _source: Camera3D
var _view: CanvasItem
var _view_material: ShaderMaterial


## `source`: la cámara del jugador. `view`: el contenedor que dibuja el valle en pantalla.
func setup(source: Camera3D, view: CanvasItem) -> void:
	_source = source
	_view = view
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view_material = ShaderMaterial.new()
	_view_material.shader = preload("res://fx/pixel_snap/world_view.gdshader")
	view.material = _view_material
	set_low_res(low_res)


## La resolución a la que se dibuja el valle (un píxel de giro depende de ella).
func set_low_res(res: Vector2) -> void:
	low_res = res
	if _view_material != null:
		_view_material.set_shader_parameter(&"low_res", low_res)


func _ready() -> void:
	make_current()
	_follow()


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	if _source == null or not is_instance_valid(_source):
		return
	fov = _source.fov
	near = _source.near
	far = _source.far
	h_offset = _source.h_offset
	v_offset = _source.v_offset
	cull_mask = _source.cull_mask
	keep_aspect = _source.keep_aspect
	environment = _source.environment
	attributes = _source.attributes
	var t: Transform3D = _source.global_transform
	shift_px = Vector2.ZERO
	if enabled:
		var e: Vector3 = t.basis.get_euler(EULER_ORDER_YXZ)
		var half: float = tan(deg_to_rad(fov) * 0.5)
		# Ángulo de un píxel en el centro y distancia focal en píxeles.
		var step: float = atan(2.0 * half / low_res.y)
		var focal: float = low_res.y * 0.5 / half
		var qx: float = roundf(e.x / step) * step
		var qy: float = roundf(e.y / step) * step
		# Girar a la izquierda (+yaw) lleva el valle a la derecha; mirar arriba (+pitch), abajo.
		shift_px = Vector2(tan(e.y - qy) * focal * cos(e.x), tan(e.x - qx) * focal)
		t.basis = Basis.from_euler(Vector3(qx, qy, e.z), EULER_ORDER_YXZ)
	global_transform = t
	var shift_uv: Vector2 = shift_px / low_res
	if _view_material != null:
		_view_material.set_shader_parameter(&"shift_uv", shift_uv)
	# La distorsión del aire (ScreenDistortion) cambia el material de la vista mientras dura:
	# su shader también aplica el desplazamiento.
	if _view != null and _view.material != _view_material and _view.material is ShaderMaterial:
		(_view.material as ShaderMaterial).set_shader_parameter(&"shift_uv", shift_uv)
		(_view.material as ShaderMaterial).set_shader_parameter(&"low_res", low_res)
	RenderingServer.global_shader_parameter_set(&"world_view_shift", shift_uv)
