shader_type spatial;
// Embudo del Ojo del Huracán: una tela de revolución de cientos de metros. UV.x = ángulo (0..1), UV.y =
// altura (0 en el suelo, 1 en las nubes). La forma sale aquí de `radii`; se cimbrea y gira con `turn`
// (rad), que lleva el Arte. Tapa el fondo (es nube y cristal molido): sumada, contra el cristal claro
// no se vería.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hands_mask/hands_cover.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(0.45, 0.95, 0.82, 1.0);
uniform vec4 hot : source_color = vec4(0.92, 1.0, 0.97, 1.0);
uniform vec4 shade : source_color = vec4(0.02, 0.07, 0.13, 1.0);
// Radio abajo y arriba, y altura (m).
uniform vec2 radii = vec2(9.0, 80.0);
uniform float height = 230.0;
// 0..1: hasta dónde ha bajado (nace en las nubes).
uniform float drawn = 1.0;
uniform float fade = 1.0;
uniform float turn = 0.0;
uniform float clock = 0.0;
uniform float seed = 0.0;
// 0..1: lo cargado que va (más vetas de luz).
uniform float power = 0.0;

varying float side_light;

void vertex() {
	float h = UV.y;
	float a = UV.x * 6.2831853;
	float r = mix(radii.x, radii.y, pow(h, 1.7)) * (1.0 + 0.05 * sin(h * 22.0 - clock * 2.4 + seed));
	// Cerca del suelo se abre en un faldón de polvo.
	r += radii.x * 0.9 * exp(-h * 60.0);
	float bend = sin(h * 3.1415927) * radii.y * 0.13;
	VERTEX = vec3(cos(a) * r, h * height, sin(a) * r);
	VERTEX.x += sin(clock * 0.9 + h * 4.6) * bend;
	VERTEX.z += cos(clock * 0.75 + h * 3.9) * bend;
	vec3 n = normalize(vec3(cos(a), -0.25, sin(a)));
	side_light = dot(n, normalize(vec3(-0.6, 0.5, 0.5))) * 0.5 + 0.5;
}

void fragment() {
	float h = UV.y;
	float a = UV.x * 6.2831853;
	// Hebras en hélice: muy finas a lo largo del giro, y más deprisa cuanto más abajo.
	float t = a + h * 9.0 - turn * mix(1.0, 0.45, h);
	vec3 q = vec3(cos(t) * 1.5, sin(t) * 1.5, h * 26.0 - clock * 0.8 + seed);
	float bands = hd_noise(q * vec3(1.0, 1.0, 1.3));
	float hair = hd_noise(q * vec3(3.0, 3.0, 5.0) + 11.0);
	float d = bands * 0.7 + hair * 0.42;
	float body = smoothstep(0.3, 0.52, d);
	float tip = 1.0 - drawn;
	body *= smoothstep(tip - 0.02, tip + 0.06, h + (hair - 0.5) * 0.08);
	// Arriba se funde con las nubes del ojo.
	body *= 1.0 - smoothstep(0.7, 1.0, h);
	vec3 col = mix(shade.rgb, color.rgb * 0.42, clamp(side_light * 0.85 + (bands - 0.5) * 0.9, 0.0, 1.0));
	col = mix(col, hot.rgb, smoothstep(0.66, 0.92, d) * side_light * (0.55 + 0.45 * power));
	// Vetas de luz que suben con la carga.
	float vein = smoothstep(0.88, 1.0, hd_noise(vec3(cos(t) * 2.4, sin(t) * 2.4, h * 40.0 - clock * 6.0)));
	col += color.rgb * vein * power * 1.6;
	float al = clamp(body * 0.96, 0.0, 1.0) * fade;
	al *= world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 4.0);
	// Lo que pasa pegado a la cámara no la tapa.
	al *= smoothstep(3.0, 14.0, -VERTEX.z);
	al *= 1.0 - hands_cover(SCREEN_UV);
	ALBEDO = col * al;
	ALPHA = al;
}
