shader_type spatial;
// Haz del Cañón Estelar (cinta de `SpellArt.draw_ribbon`: UV.x a lo largo, UV.y a lo ancho): núcleo
// blanco, funda de plasma, tres hebras en hélice y estrellas que bajan por él. Sin
// profundidad: cae por la cara del cristal que se ve y, tan ancho, sus aristas lo cortarían.
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/hd/hd_noise.gdshaderinc"

// Pasa por detrás de las manos (sprites del valle, sin profundidad).
global uniform sampler2D hands_mask : filter_nearest;
global uniform float hands_mask_on;
global uniform vec2 world_view_shift;

uniform vec4 color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform float energy = 1.0;
uniform float clock = 0.0;

void fragment() {
	float x = (UV.y - 0.5) * 2.0;
	float y = abs(x);
	float flow = hd_fbm(vec3(UV.x * 9.0 - clock * 7.0, x * 2.6, 0.0));
	float fine = hd_fbm(vec3(UV.x * 26.0 - clock * 19.0, x * 7.0, 4.0));
	float shell = 1.0 - smoothstep(0.45 + 0.35 * flow, 0.72 + 0.35 * flow, y);
	shell *= 1.0 - smoothstep(0.8, 0.98, y);
	// El núcleo: blanco sólo en el centro; alrededor, oro con vetas que corren hacia abajo.
	float core = exp(-y * y * mix(34.0, 18.0, flow));
	float sheath = exp(-y * y * mix(7.0, 4.0, flow)) * (0.55 + 0.75 * smoothstep(0.35, 0.7, fine));
	float helix = 0.0;
	for (int i = 0; i < 3; i++) {
		float phase = UV.x * 24.0 - clock * 15.0 + TAU / 3.0 * float(i);
		float near = 0.55 + 0.45 * cos(phase);
		helix += exp(-pow((x - 0.66 * sin(phase)) * 13.0, 2.0)) * near;
	}
	vec2 cell = vec2(UV.x * 38.0 - clock * 21.0, UV.y * 17.0);
	float spark = step(0.9, hd_hash(vec3(floor(cell), 0.0))) * smoothstep(0.4, 0.05, length(fract(cell) - 0.5));
	vec3 plasma = mix(vec3(0.2, 0.16, 0.7), color.rgb * vec3(1.0, 0.72, 0.5), smoothstep(0.3, 0.75, flow));
	vec3 col = plasma * shell * 0.5 + color.rgb * sheath * 0.8 + hot.rgb * core * 1.1;
	col += color.rgb * helix * 0.9 + hot.rgb * spark * shell;
	float a = clamp(shell * 0.72 + sheath * 0.5 + core, 0.0, 1.0);
	// La punta se deshace en el fogonazo del golpe en vez de acabar en un corte recto.
	float vis = 1.0 - smoothstep(0.93, 1.0, UV.x);
	if (hands_mask_on > 0.5) {
		vis *= 1.0 - texture(hands_mask, SCREEN_UV - world_view_shift).a;
	}
	ALBEDO = col * energy * vis;
	ALPHA = a * min(energy, 1.0) * vis;
}
