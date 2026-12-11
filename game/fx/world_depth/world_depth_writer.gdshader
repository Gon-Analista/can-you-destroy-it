shader_type spatial;
// Escribe la profundidad del valle en la capa de magia HD (no pinta nada): un quad a pantalla
// completa que se dibuja antes que toda la magia. Así un hechizo detrás de una roca, una casa o
// una colina queda tapado, también las partículas con StandardMaterial3D. La pared se mete
// `WORLD_DEPTH_PUSH` metros hacia dentro para que los estallidos sobre una superficie no se corten.
render_mode unshaded, blend_premul_alpha, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	if (world_depth_on < 0.5) {
		discard;
	}
	float dist = world_scene_distance(SCREEN_UV, INV_PROJECTION_MATRIX) + WORLD_DEPTH_PUSH;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.0, 1.0);
	vec3 dir = v.xyz / v.w;
	vec3 p = dir * (dist / max(-dir.z, 1e-4));
	vec4 c = PROJECTION_MATRIX * vec4(p, 1.0);
	DEPTH = clamp(c.z / c.w, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
