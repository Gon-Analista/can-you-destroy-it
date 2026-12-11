// Profundidad del valle vista desde la capa de magia HD (ver WorldDepthCopy).
// `world_depth`: profundidad cruda (Z invertida) del valle a 640x360.
// `world_view_shift`: desplazamiento de la imagen del valle en UV (PixelSnapCamera).
global uniform sampler2D world_depth : filter_nearest;
global uniform float world_depth_on;
global uniform vec2 world_view_shift;

// Cuánto se mete la "pared" hacia dentro (m): lo que estalla sobre una superficie no se
// corta por la mitad (igual que los oclusores del cristal).
const float WORLD_DEPTH_PUSH = 0.8;

// Distancia (m, positiva hacia delante) a la superficie del valle bajo este píxel.
float world_scene_distance(vec2 screen_uv, mat4 inv_proj) {
	float d = texture(world_depth, screen_uv - world_view_shift).r;
	vec4 v = inv_proj * vec4(screen_uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

// 0..1: cuánto se ve un fragmento de magia en `vertex_view` (espacio de vista) antes de
// hundirse en el valle; se funde en `softness` metros (bordes suaves, como partículas suaves).
float world_soft_fade(vec2 screen_uv, vec3 vertex_view, mat4 inv_proj, float softness) {
	if (world_depth_on < 0.5) {
		return 1.0;
	}
	float scene = world_scene_distance(screen_uv, inv_proj) + WORLD_DEPTH_PUSH;
	return clamp((scene + vertex_view.z) / softness, 0.0, 1.0);
}
