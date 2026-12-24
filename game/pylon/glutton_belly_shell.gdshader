shader_type spatial;
// Gelatina de la panza del Tragón: transparente en el centro (se ven los cristales tal cual son),
// más cerrada en los bordes, con el maná que los cubre, burbujas y un brillo húmedo.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

#include "res://pylon/glutton_belly.gdshaderinc"

// Destello al tragar.
uniform float pulse = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 col = mix(vec3(1.0, 0.72, 0.86), vec3(1.0, 0.55, 0.62), rim);
	float a = 0.07 + 0.6 * smoothstep(0.45, 1.0, rim);
	float d = belly_depth(local_pos);
	if (d > 0.0) {
		vec3 fluid = mix(c_top.rgb, c_mid.rgb, smoothstep(0.0, 0.7, d));
		float k = 0.2 + 0.1 * smoothstep(0.0, 1.0, d);
		if (d < 0.045) {
			fluid = c_surface.rgb * 1.25;
			k = 0.75;
		} else if (belly_bubbles(local_pos) > 0.5) {
			fluid = c_surface.rgb;
			k = 0.6;
		}
		col = mix(fluid, col, clamp(a - 0.07, 0.0, 1.0));
		a = max(a, k);
	}
	col += pulse * vec3(0.5, 0.25, 0.45);
	a = min(1.0, a + pulse * 0.12);
	// Brillo de gelatina: una ventanita curva arriba a la izquierda y un reflejo pequeño.
	vec2 n = NORMAL.xy;
	float gleam = smoothstep(0.03, 0.0, abs(length(n - vec2(0.0, -0.05)) - 0.72)) * smoothstep(0.25, 0.45, dot(normalize(n), normalize(vec2(-0.7, 0.75))) - 0.45);
	gleam = max(gleam, smoothstep(0.075, 0.05, length(n - vec2(0.42, 0.5))));
	col = mix(col, vec3(1.15), gleam);
	a = max(a, gleam * 0.75);
	vec3 tint = mix(world_tint.rgb, vec3(1.0), 0.45);
	ALBEDO = col * tint;
	ALPHA = a;
}
