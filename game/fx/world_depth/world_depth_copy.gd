@tool
class_name WorldDepthCopy
extends CompositorEffect
## Pasa la profundidad del valle a la capa de magia HD (decisión 2026-12-11).
##
## La magia se dibuja en otra SubViewport (a la resolución de la pantalla) que no ve el valle:
## antes atravesaba rocas, casas y el suelo. Tras el pase opaco del valle (640x360), un compute
## copia su profundidad a una textura propia (R32F, 0,9 MB) que queda como parámetro global
## `world_depth`. En la capa de magia, `world_depth_writer.gdshader` la escribe en su búfer de
## profundidad (así todo lo mágico queda tapado, también las partículas con StandardMaterial3D)
## y los shaders HD la leen para fundirse con suavidad donde tocan una superficie
## (`world_occlusion.gdshaderinc`). Coste: un dispatch de 80x45 grupos, despreciable.

## Tamaño inicial del valle (WorldViewport); si cambia (Opciones > Detalle del valle) la
## textura se rehace a la medida nueva.
const SIZE := Vector2i(640, 360)
const SHADER_PATH: String = "res://fx/world_depth/world_depth_copy.glsl"

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _sampler: RID
var _out: RID
## La misma textura vista desde el servidor de render (para el parámetro global).
var _rs_texture: RID
var _out_size := Vector2i.ZERO


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_OPAQUE
	RenderingServer.call_on_render_thread(_init_rd)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		RenderingServer.global_shader_parameter_set(&"world_depth_on", 0.0)
		if _rs_texture.is_valid():
			RenderingServer.free_rid(_rs_texture)
		for rid: RID in [_out, _pipeline, _shader, _sampler]:
			if rid.is_valid():
				_rd.free_rid(rid)


func _init_rd() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var file: RDShaderFile = load(SHADER_PATH)
	_shader = _rd.shader_create_from_spirv(file.get_spirv())
	if not _shader.is_valid():
		return
	_pipeline = _rd.compute_pipeline_create(_shader)
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	_sampler = _rd.sampler_create(ss)
	_create_output(SIZE)
	_rs_texture = RenderingServer.texture_rd_create(_out)
	_publish.call_deferred()


## En el hilo principal: la textura queda como parámetro global para la capa de magia.
func _publish() -> void:
	if not _rs_texture.is_valid():
		return
	RenderingServer.global_shader_parameter_set(&"world_depth", _rs_texture)
	RenderingServer.global_shader_parameter_set(&"world_depth_on", 1.0)


func _create_output(size: Vector2i) -> void:
	var fmt := RDTextureFormat.new()
	fmt.format = RenderingDevice.DATA_FORMAT_R32_SFLOAT
	fmt.width = size.x
	fmt.height = size.y
	fmt.usage_bits = (
		RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		| RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	)
	_out = _rd.texture_create(fmt, RDTextureView.new())
	_out_size = size


func _render_callback(_type: int, render_data: RenderData) -> void:
	if _rd == null or not _pipeline.is_valid():
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size: Vector2i = buffers.get_internal_size()
	if size.x <= 0 or size.y <= 0:
		return
	if not _out.is_valid():
		return
	if size != _out_size:
		_resize_output(size)
	var depth: RID = buffers.get_depth_texture()
	var u_depth := RDUniform.new()
	u_depth.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u_depth.binding = 0
	u_depth.add_id(_sampler)
	u_depth.add_id(depth)
	var u_out := RDUniform.new()
	u_out.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u_out.binding = 1
	u_out.add_id(_out)
	var uset: RID = UniformSetCacheRD.get_cache(_shader, 0, [u_depth, u_out])
	var push := PackedFloat32Array([float(size.x), float(size.y), 0.0, 0.0])
	var list: int = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipeline)
	_rd.compute_list_bind_uniform_set(list, uset, 0)
	_rd.compute_list_set_push_constant(list, push.to_byte_array(), push.size() * 4)
	_rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	_rd.compute_list_end()


## En el hilo de render: el valle cambió de resolución. Textura nueva y se vuelve a publicar.
func _resize_output(size: Vector2i) -> void:
	var old_out: RID = _out
	var old_rs: RID = _rs_texture
	_create_output(size)
	_rs_texture = RenderingServer.texture_rd_create(_out)
	_publish.call_deferred()
	_free_later.call_deferred(old_rs, old_out)


## Las texturas viejas se sueltan cuando el parámetro global ya apunta a las nuevas.
func _free_later(rs: RID, out: RID) -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	if rs.is_valid():
		RenderingServer.free_rid(rs)
	RenderingServer.call_on_render_thread(
		func() -> void:
			if out.is_valid() and _rd != null:
				_rd.free_rid(out)
	)
