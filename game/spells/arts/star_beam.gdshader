shader_type spatial;
// El disparo grande del Cañón Estelar (cinta de `SpellArt.draw_ribbon`: UV.x a lo largo, UV.y a lo
// ancho): una columna de cielo profundo, con nebulosa y estrellas que caen por dentro, entre dos filos
// de luz blanca y un fleco de oro. Oscura por dentro a propósito: sumando luz, sobre el cristal claro
// sería una mancha. Sin profundidad: cae por la cara que se ve y las aristas la cortarían.
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/hd/hd_noise.gdshaderinc"

// Pasa por detrás de las manos (sprites del valle, sin profundidad).
global uniform sampler2D hands_mask : filter_nearest;
global uniform float hands_mask_on;
global uniform vec2 world_view_shift;

uniform vec4 color : source_color = vec4(0.42, 0.6, 1.0, 1.0);
uniform vec4 hot : source_color = vec4(0.93, 0.96, 1.0, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform float energy = 1.0;
uniform float clock = 0.0;
// Lo larga que es (1: 200 m), para que lo que cae por dentro no se estire ni se apriete.
uniform float tall = 1.0;
// 1 al salir y cae deprisa a 0: el instante en que todo es blanco.
uniform float burst = 0.0;

void fragment() {
	float along = UV.x * tall;
	float x = (UV.y - 0.5) * 2.0;
	float y = abs(x);
	float fall = along * 7.0 - clock * 9.0;
	float cloud = hd_fbm(vec3(fall, x * 2.2, clock * 0.3));
	float torn = hd_fbm(vec3(along * 16.0 - clock * 16.0, x * 3.0, 7.0));
	// Los filos laten y se deshilachan; el fleco se va hacia fuera.
	float edge = 0.6 + 0.12 * (torn - 0.5) + 0.04 * sin(clock * 41.0);
	float inside = 1.0 - smoothstep(edge - 0.03, edge, y);
	float rim = exp(-pow((y - edge) / 0.045, 2.0));
	float wisp = exp(-max(y - edge, 0.0) * 9.0) * step(edge, y) * smoothstep(0.35, 0.75, torn);
	wisp *= 1.0 - smoothstep(0.85, 1.0, y);
	// Cielo profundo: nebulosa violeta y azul con vetas, más clara junto a los filos.
	vec3 deep = mix(vec3(0.012, 0.01, 0.05), vec3(0.2, 0.09, 0.5), smoothstep(0.35, 0.8, cloud));
	deep += color.rgb * vec3(0.35, 0.6, 1.0) * pow(cloud, 3.0) * 1.1;
	deep += color.rgb * smoothstep(0.25, 0.6, y) * 0.28;
	// Estrellas estiradas por la caída, a dos distancias.
	float star = 0.0;
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		vec2 cell = vec2(along * (20.0 + 16.0 * fi) - clock * (20.0 + 10.0 * fi), UV.y * (30.0 + 22.0 * fi));
		float h = hd_hash(vec3(floor(cell), fi + 2.0));
		vec2 q = fract(cell) - 0.5;
		star += step(0.86, h) * smoothstep(0.5, 0.0, abs(q.y)) * smoothstep(0.5, 0.0, abs(q.x)) * (0.5 + h);
	}
	float spine = exp(-y * y * mix(260.0, 14.0, burst)) * (0.35 + 1.6 * burst);
	vec3 col = (deep + hot.rgb * star * 1.3) * inside;
	col += hot.rgb * (rim * 1.5 + spine) + gold.rgb * wisp * 1.2;
	col = mix(col, hot.rgb * 1.6 * max(inside, wisp), burst * 0.75);
	float a = clamp(inside * 0.95 + rim + wisp * 0.45, 0.0, 1.0);
	// La punta se deshace en el fogonazo del golpe en vez de acabar en un corte recto.
	float vis = 1.0 - smoothstep(0.93, 0.98, UV.x + y * y * 0.05);
	if (hands_mask_on > 0.5) {
		vis *= 1.0 - texture(hands_mask, SCREEN_UV - world_view_shift).a;
	}
	ALBEDO = col * energy * vis;
	ALPHA = a * vis;
}
