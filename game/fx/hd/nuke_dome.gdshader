shader_type spatial;
// Cúpula de una bomba (niveles 13 a 15): esfera de energía que se abre desde el impacto. Borde al
// rojo blanco, piel de plasma que se rasga con `gone` y casi transparente de frente (se ve lo que
// arrasa). Se ve por dentro y por fuera.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform float energy = 1.0;
// 0..1: recién abierta .. rasgada del todo.
uniform float gone = 0.0;
uniform float seed = 0.0;

varying vec3 dir;

void vertex() {
	dir = normalize(VERTEX);
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), VIEW));
	float rim = pow(1.0 - face, 2.6);
	float n = hd_fbm(dir * 5.0 + vec3(seed, -TIME * 0.8, seed * 2.0));
	float web = pow(clamp(1.0 - abs(n * 2.0 - 1.0), 0.0, 1.0), 6.0);
	float holes = smoothstep(gone * 1.15 - 0.15, gone * 1.15 + 0.05, n + 0.1);
	vec3 c = color.rgb * (0.16 + rim * 1.3) + hot.rgb * (web * 0.6 + pow(rim, 3.0) * 1.2);
	float vis = holes * energy;
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 4.0);
	ALBEDO = c * vis * world_fade;
	ALPHA = clamp((0.12 + rim * 0.75 + web * 0.2) * vis, 0.0, 0.92) * world_fade;
}
