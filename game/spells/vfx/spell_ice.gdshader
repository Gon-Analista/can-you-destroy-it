shader_type spatial;
// Cristal de hielo tallado (Escarcha, lanzas, estalactitas y la corona de púas de los impactos).
// Mallas de tools/blender/spells.py con caras planas: UV.x = 1 en la arista de cada cara, UV.y = a
// lo largo del cristal (1 en la punta); 2 o más es la roca de la que cuelga la estalactita.
// Cada cara toma un tono de la rampa del hechizo según la luz de arriba a la izquierda, con vetas
// a distinta profundidad por dentro, aristas blancas y un destello que lo recorre.
render_mode unshaded, blend_premul_alpha, depth_draw_always, cull_back, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hands_mask/hands_cover.gdshaderinc"

// 1: va por detrás de las manos (lo que está lejos); 0: por delante (lo que sale de la palma).
uniform float behind_hands = 0.0;

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform sampler2D ramp : source_color, filter_linear, repeat_disable;
uniform float intensity = 1.0;
// 0..1: carga (se aviva por dentro).
uniform float charge = 1.0;
// 0..1: se deshace de la punta al pie.
uniform float dissolve = 0.0;
uniform float seed = 0.0;
// Piedra en vez de hielo (corona de losas del golpe de la Tierra).
uniform bool stone = false;

varying vec3 obj_pos;
varying vec3 obj_view;
varying vec3 world_n;

void vertex() {
	obj_pos = VERTEX;
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	obj_view = VERTEX - cam;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Tono de la rampa con la energía limitada a 1 (sólo aristas y destellos florecen).
vec3 ramp_hue(float x) {
	vec3 c = texture(ramp, vec2(clamp(x, 0.0, 1.0), 0.5)).rgb;
	return c / max(1.0, max(c.r, max(c.g, c.b)));
}

void fragment() {
	float edge = clamp(UV.x, 0.0, 1.0);
	float along = UV.y;
	vec3 n = normalize(world_n);
	float lit = dot(n, normalize(vec3(-0.55, 0.7, 0.45))) * 0.5 + 0.5;
	float n_dis = hd_noise(obj_pos * 9.0 + vec3(seed));
	if (dissolve > 0.0 && n_dis * 0.6 + (1.0 - fract(along)) * 0.4 < dissolve * 1.05) {
		discard;
	}
	vec3 hot = texture(ramp, vec2(0.0, 0.5)).rgb;
	vec3 col;
	if (stone || along > 1.5) {
		float baked = stone ? along : along - 2.0;
		vec3 dark = stone ? ramp_hue(0.95) : vec3(0.06, 0.055, 0.1);
		vec3 light = stone ? ramp_hue(0.64) : vec3(0.3, 0.29, 0.42);
		col = mix(dark, light, lit * lit) * mix(0.45, 1.25, clamp(baked, 0.0, 1.0));
		col *= 0.45 + 1.1 * hd_fbm(obj_pos * 7.0);
		col = mix(col, light * 1.3, smoothstep(0.6, 0.95, baked) * lit * 0.5);
		// Brasa dorada al pie de las losas.
		col += stone ? hot * smoothstep(0.55, 0.8, edge) * 0.5 * (1.0 - dissolve) : vec3(0.0);
	} else {
		// Vetas dentro del hielo: dos capas que se desplazan al mirar de lado (profundidad).
		vec3 v = normalize(obj_view);
		float in1 = hd_noise((obj_pos + v * 0.12) * vec3(9.0, 9.0, 3.5) + vec3(seed));
		float in2 = hd_noise((obj_pos + v * 0.3) * vec3(14.0, 14.0, 5.0) + vec3(4.0, seed, 1.0));
		float veins = smoothstep(0.55, 0.8, in1) * 0.6 + smoothstep(0.62, 0.85, in2) * 0.4;
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float tone = mix(1.0, 0.5, smoothstep(0.1, 0.95, lit)) - veins * 0.16 - along * 0.08;
		// De refilón, el borde se aclara (la luz que atraviesa el canto).
		tone -= pow(1.0 - facing, 3.0) * 0.25;
		col = ramp_hue(tone);
		col += ramp_hue(0.45) * (1.0 - smoothstep(0.0, 0.35, abs(along - 0.35))) * 0.12 * charge;
		// Aristas blancas y un destello que recorre el cristal del pie a la punta.
		col = mix(col, hot * 0.5, smoothstep(0.45, 0.95, edge) * (0.25 + 0.55 * lit));
		float glint = 1.0 - smoothstep(0.0, 0.07, abs(along - fract(TIME * 0.6 + seed) * 1.8 + 0.3));
		col += hot * glint * lit * 0.35;
	}
	// El borde de lo que se deshace brilla.
	if (dissolve > 0.0 && !stone) {
		col = mix(col, hot, 0.5 * dissolve);
	}
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 0.4);
	world_fade *= 1.0 - hands_cover(SCREEN_UV) * behind_hands;
	if (world_fade < 0.01) {
		discard;  // lo que no se ve tampoco debe tapar (escribe profundidad)
	}
	ALBEDO = col * intensity * world_fade;
	ALPHA = world_fade;
}
