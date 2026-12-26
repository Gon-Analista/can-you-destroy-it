shader_type spatial;
// Un sello de DOOM suelto en la capa de magia HD: los del cielo y los de las palmas.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://ending/doom/doom_seal.gdshaderinc"
// Silueta de las manos (HandsMask).
global uniform sampler2D hands_mask : filter_nearest;
global uniform float hands_mask_on;

uniform int kind = 0;
uniform float spin = 0.0;
uniform float appear = 0.0;
uniform float heat = 0.0;
uniform float power = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float px = fwidth(length(p));
	vec3 c = doom_seal_light(p, kind, spin, px, appear, heat) * power;
	float dark = doom_seal_lines(p, kind, spin, max(px, 0.006) * 3.6) * doom_seal_sweep(p, appear);
	float hand = hands_mask_on > 0.5 ? texture(hands_mask, SCREEN_UV).a : 0.0;
	ALBEDO = c * (1.0 - hand);
	// Un poco de tinta alrededor del trazo: se lee también sobre el cielo claro.
	ALPHA = clamp(dark * 0.5 * power, 0.0, 0.7) * (1.0 - hand);
}
