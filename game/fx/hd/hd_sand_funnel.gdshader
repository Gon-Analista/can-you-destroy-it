shader_type spatial;
// Remolino de arena (SandTwister): embudo abierto que gira. UV.x = ángulo (0..1), UV.y = altura (0 en
// el suelo, 1 arriba). Bandas de arena en hélice, más densas abajo, con huecos por los que se ve
// el otro lado. Tapa el fondo (es polvo, no luz): sumada, sobre el cristal claro no se vería.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 sand : source_color = vec4(0.86, 0.66, 0.38, 1.0);
uniform vec4 shade : source_color = vec4(0.4, 0.26, 0.15, 1.0);
uniform vec4 light : source_color = vec4(1.0, 0.92, 0.7, 1.0);
uniform float density = 1.0;
uniform float fade = 1.0;
uniform float clock = 0.0;
uniform float seed = 0.0;

varying float side_light;

void vertex() {
	float h = UV.y;
	// Se cimbrea: la punta de abajo queda fija en el suelo y lo de arriba serpentea.
	float bend = h * h * 0.16 + h * 0.05;
	VERTEX.x += sin(clock * 3.1 + h * 5.0 + seed) * bend;
	VERTEX.z += cos(clock * 2.6 + h * 4.2 + seed * 1.7) * bend;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	side_light = dot(n, normalize(vec3(-0.6, 0.5, 0.5))) * 0.5 + 0.5;
}

void fragment() {
	float h = UV.y;
	float a = UV.x * 6.2831853;
	// La arena sube en hélice: el ángulo se tuerce con la altura y el tiempo.
	float t = a + h * 7.0 - clock * mix(11.0, 6.0, h);
	vec3 q = vec3(cos(t) * 1.6, sin(t) * 1.6, h * 9.0 - clock * 1.4 + seed);
	float bands = hd_noise(q * vec3(1.0, 1.0, 1.6));
	float grain = hd_noise(q * vec3(5.0, 5.0, 4.0) + 7.0);
	float d = bands * 0.72 + grain * 0.4;
	float body = smoothstep(0.38, 0.72, d) * density;
	// Se deshace por arriba en jirones y nace del suelo de golpe.
	body *= 1.0 - smoothstep(0.62, 1.0, h + (grain - 0.5) * 0.35);
	body *= smoothstep(0.0, 0.03, h);
	vec3 col = mix(shade.rgb, sand.rgb, clamp(side_light * 0.9 + (bands - 0.5) * 0.9, 0.0, 1.0));
	col = mix(col, light.rgb, smoothstep(0.62, 0.95, d) * side_light * 0.8);
	float al = clamp(body * 0.92, 0.0, 1.0) * fade;
	al *= world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 1.5);
	ALBEDO = col * al;
	ALPHA = al;
}
