shader_type spatial;
// Disco de plasma que gira alrededor de algo (los anillos del sol de la Forja): un quad en su plano,
// hueco por el centro, con vetas que orbitan más deprisa cuanto más adentro.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform float inner = 0.55;
uniform float energy = 1.0;
uniform float clock = 0.0;
uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + clock * 2.4 / max(r, 0.2) + seed;
	float k = (r - inner) / (1.0 - inner);
	float body = smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.45, 1.0, k));
	float n = hd_fbm(vec3(cos(a) * 2.2, sin(a) * 2.2, r * 9.0 + seed));
	float streak = smoothstep(0.38, 0.72, n);
	float e = body * (0.15 + streak) * energy;
	vec3 c = mix(color.rgb, hot.rgb * 1.3, smoothstep(0.5, 0.0, k) * streak);
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 2.0);
	ALBEDO = c * e * world_fade;
	ALPHA = clamp(e * 0.8, 0.0, 0.9) * world_fade;
}
