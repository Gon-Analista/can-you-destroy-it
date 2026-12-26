shader_type spatial;
// Donde pega el disparo grande del Cañón Estelar: el fogonazo que tapa la punta de la columna, los
// chorros de luz que salen de él, casi todos hacia arriba y a los lados, y la onda que se abre.
// Sin profundidad, como la columna (`star_beam`), y también por detrás de las manos.
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/hd/hd_noise.gdshaderinc"

global uniform sampler2D hands_mask : filter_nearest;
global uniform float hands_mask_on;
global uniform vec2 world_view_shift;

uniform vec4 color : source_color = vec4(0.42, 0.6, 1.0, 1.0);
uniform vec4 hot : source_color = vec4(0.93, 0.96, 1.0, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform float energy = 1.0;
uniform float clock = 0.0;
// Lo abierta que va la onda (0..1) y el instante blanco del golpe.
uniform float wave = 0.0;
uniform float burst = 0.0;

void vertex() {
	HD_BILLBOARD
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.x, -p.y);
	// Chorros: vetas de ángulo que corren hacia fuera, cada una con su largo.
	float vein = hd_fbm(vec3(a * 5.0, r * 2.2 - clock * 4.0, 3.0));
	float reach = mix(0.32, 0.95, pow(0.5 + 0.5 * cos(a), 1.5)) * mix(0.55, 1.0, vein);
	float jet = smoothstep(0.42, 0.75, vein) * smoothstep(reach, reach * 0.25, r);
	float body = pow(clamp(1.0 - r / 0.62, 0.0, 1.0), 1.7);
	float core = smoothstep(0.24 + 0.2 * burst, 0.05, r);
	// La onda, achatada como si corriera por la pared.
	float rr = length(p * vec2(1.0, 1.7));
	float ring = exp(-pow((rr - wave) / (0.02 + 0.05 * wave), 2.0)) * (1.0 - wave) * step(0.001, wave);
	vec3 col = color.rgb * (body * 1.5 + jet * 0.9) + hot.rgb * (core * 1.7 + jet * jet * 0.9 + ring * 1.3);
	col += gold.rgb * jet * smoothstep(0.35, 0.7, r / max(reach, 0.01)) * 0.8;
	float alpha = clamp(body * 0.75 + core + jet * 0.5 + ring * 0.4, 0.0, 1.0);
	float vis = 1.0 - smoothstep(0.9, 1.0, r);
	if (hands_mask_on > 0.5) {
		vis *= 1.0 - texture(hands_mask, SCREEN_UV - world_view_shift).a;
	}
	ALBEDO = col * energy * vis;
	ALPHA = alpha * vis * clamp(energy, 0.0, 1.0);
}
