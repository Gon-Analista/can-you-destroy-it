shader_type spatial;
// El trozo de noche en el que se construye la figura del Cañón Estelar: un disco de cielo profundo, con
// nebulosa y estrellas a dos distancias, que tapa lo que tenga detrás para que el oro se lea.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.86, 0.3, 1.0);
uniform float open = 0.0;
uniform float charge = 0.0;
uniform float clock = 0.0;
uniform float flash = 0.0;

float field(vec2 p, float scale, float cut) {
	vec2 q = p * scale;
	float h = hd_hash(vec3(floor(q), scale));
	return step(cut, h) * smoothstep(0.4, 0.0, length(fract(q) - 0.5)) * (0.6 + 0.4 * sin(clock * 4.0 + h * 80.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	// Al cargar, el cielo entero gira hacia el centro.
	float swirl = charge * 3.0 * (1.0 - r) + clock * 0.05;
	vec2 q = mat2(vec2(cos(swirl), sin(swirl)), vec2(-sin(swirl), cos(swirl))) * p;
	float n = hd_fbm(vec3(q * 2.6, 3.0 + clock * 0.06));
	float edge = open * (1.0 + 0.06 * hd_noise(vec3(cos(a) * 3.0, sin(a) * 3.0, clock * 0.8)));
	float body = 1.0 - smoothstep(edge - 0.09, edge, r);
	float rim = exp(-pow((r - edge + 0.05) / 0.035, 2.0)) * step(0.01, open);
	vec3 c = mix(vec3(0.008, 0.01, 0.05), vec3(0.09, 0.05, 0.26), smoothstep(0.35, 0.75, n));
	c += color.rgb * 0.35 * smoothstep(0.58, 0.85, n) + vec3(0.1, 0.25, 0.6) * smoothstep(0.55, 0.8, 1.0 - n) * 0.4;
	c += vec3(0.8, 0.88, 1.0) * (field(q, 26.0, 0.93) + field(q + 3.7, 13.0, 0.95) * 1.4);
	c += color.rgb * (flash + charge * charge * 0.8) * exp(-r * r * 5.0);
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 2.0);
	ALBEDO = (c * body + color.rgb * rim * 0.9) * world_fade;
	ALPHA = clamp(body * 0.93, 0.0, 1.0) * world_fade;
}
