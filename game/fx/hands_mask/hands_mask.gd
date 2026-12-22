class_name HandsMask
extends SubViewport
## Silueta de las manos (2026-12-11): las manos se dibujan en el valle (640x360) y la magia HD va
## encima, así que un círculo de carga grande (la Apoteosis llega a 6) cruzaba los sprites de las
## manos. Esta SubViewport pequeña (del tamaño del valle, sólo 2D) copia cada fotograma la
## silueta de los dos sprites en blanco y la deja en el parámetro global `hands_mask`; los
## círculos mágicos (`hd_magic_circle.gdshader`) se esconden donde está la mano. Las llamas de las
## palmas no lo usan: siguen por delante de los dedos.

const SHADER_CODE: String = """
shader_type canvas_item;
void fragment() {
	COLOR = vec4(1.0, 1.0, 1.0, step(0.5, texture(TEXTURE, UV).a));
}
"""

var _sources: Array[Sprite2D] = []
var _copies: Array[Sprite2D] = []


## Copia los `sprites` (las manos) de la vista `view` (la del valle).
func bind(sprites: Array[Sprite2D], view: Viewport) -> void:
	transparent_bg = true
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	size = Vector2i(view.get_visible_rect().size)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER_CODE
	mat.shader = sh
	_sources = sprites
	for s: Sprite2D in sprites:
		var c := Sprite2D.new()
		c.texture = s.texture
		c.hframes = s.hframes
		c.vframes = s.vframes
		c.centered = s.centered
		c.material = mat
		add_child(c)
		_copies.append(c)
	RenderingServer.global_shader_parameter_set(&"hands_mask", get_texture())
	RenderingServer.global_shader_parameter_set(&"hands_mask_on", 1.0)


## Silueta que ya viene hecha (las manos 3D); null vuelve a los sprites.
func set_source(silhouette: Texture2D) -> void:
	render_target_update_mode = (
		SubViewport.UPDATE_DISABLED if silhouette else SubViewport.UPDATE_ALWAYS
	)
	RenderingServer.global_shader_parameter_set(
		&"hands_mask", silhouette if silhouette else get_texture()
	)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"hands_mask_on", 0.0)


## Lo llama `WizardHands` tras mover sus sprites.
func sync(view: Viewport) -> void:
	var want := Vector2i(view.get_visible_rect().size)
	if size != want:
		size = want
	for k: int in _copies.size():
		var s: Sprite2D = _sources[k]
		var c: Sprite2D = _copies[k]
		c.visible = s.is_visible_in_tree()
		c.frame = s.frame
		c.flip_h = s.flip_h
		c.flip_v = s.flip_v
		c.global_transform = s.get_global_transform_with_canvas()
