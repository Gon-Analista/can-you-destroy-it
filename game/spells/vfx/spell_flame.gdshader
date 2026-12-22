shader_type spatial;
// Fuego con volumen: la bola que hierve y la piel de lenguas modeladas en Blender
// (tools/blender/spells.py, el vuelo es hacia -Z). UV.x = 0 en la raíz de la lengua y 1 en la
// punta; UV.y = pliegue entre lenguas. Las lenguas ondean y se estiran en el vértice, y aquí se
// colorean por capas nítidas (rojo oscuro, rojo, naranja, amarillo, blanco) con la rampa del
// hechizo; las puntas se rompen en jirones y por los huecos se ve arder lo de dentro.
render_mode unshaded, blend_premul_alpha, depth_draw_always, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform sampler2D ramp : source_color, filter_linear, repeat_disable;
// El núcleo que hierve (true) o la piel de lenguas (false).
uniform bool core = false;
uniform float intensity = 1.0;
uniform float seed = 0.0;
// 0..1: nivel o carga (más caliente y rabiosa).
uniform float heat = 0.0;
uniform float speed = 1.0;
// 0..3: lo que se alargan las lenguas con la velocidad.
uniform float stretch = 1.0;
// 0..1: llegada (se hincha y se deshace en jirones).
uniform float burst = 0.0;

varying vec3 obj_pos;

void vertex() {
	obj_pos = VERTEX;
	float t = TIME * speed + seed * 7.0;
	float tip = UV.x;
	if (core) {
		float boil = hd_noise(VERTEX * 3.2 + vec3(0.0, 0.0, -t * 1.6));
		VERTEX *= 0.92 + 0.16 * boil;
	} else {
		// La onda corre de la raíz a la punta y crece con ella; la piel entera respira.
		float ph = VERTEX.z * 3.2 - t * 8.0;
		vec2 wave = vec2(
			hd_noise(vec3(VERTEX.xy * 1.6, ph * 0.45)),
			hd_noise(vec3(VERTEX.yx * 1.6 + 9.0, ph * 0.45 + 4.0))
		) - 0.5;
		VERTEX.xy += wave * (0.08 + 0.75 * tip);
		VERTEX.z += tip * (stretch - 1.0) * 0.85;
		VERTEX += NORMAL * (hd_noise(VERTEX * 2.4 + vec3(0.0, 0.0, -t * 2.6)) - 0.5) * 0.16;
	}
	VERTEX *= 1.0 + burst * 0.7;
}

float band(float v, float th) {
	float w = max(fwidth(v), 0.002) * 0.9;
	return smoothstep(th - w, th + w, v);
}

// Tono de la rampa con la energía limitada a 1; `sat` lo aviva (ver hd_fire.gdshader).
vec3 ramp_hue(float x, float sat) {
	vec3 c = texture(ramp, vec2(x, 0.5)).rgb;
	c /= max(1.0, max(c.r, max(c.g, c.b)));
	return pow(c, vec3(sat));
}

void fragment() {
	float t = TIME * speed + seed * 7.0;
	float tip = UV.x;
	float fold = UV.y;
	// El ruido corre hacia atrás por la superficie, más deprisa que la onda.
	float n1 = hd_fbm(vec3(obj_pos.xy * 2.2, obj_pos.z * 1.3 - t * 2.4));
	float n2 = hd_noise(vec3(obj_pos.xy * 6.0, obj_pos.z * 3.0 - t * 5.0));
	float n = n1 * 0.7 + n2 * 0.3;
	float facing = abs(dot(NORMAL, VIEW));
	float h;
	if (core) {
		// Grietas entre los bultos, al blanco; las crestas, naranja.
		h = 0.42 + fold * 0.45 + (n - 0.5) * 0.7 + facing * 0.12;
	} else {
		// Los pliegues dejan ver lo caliente; el lomo y las puntas se enfrían y el contorno, rojo.
		h = 0.2 + fold * 0.5 + facing * 0.24 - tip * 0.26 + (n - 0.5) * 0.85;
		h = FRONT_FACING ? h : 0.6 + (n - 0.5) * 0.5 - tip * 0.3;
		// Jirones: las puntas se comen y la piel se abre a ratos sobre el núcleo.
		float eaten = 0.18 + 0.42 * smoothstep(0.35, 1.0, tip) + burst * 0.75;
		if (n < eaten) {
			discard;
		}
	}
	// Al estallar se enfría, pero con más contraste: vetas amarillas entre costras rojas.
	h += heat * 0.1 + (n - 0.5) * burst * 1.4 + (fold - 0.35) * burst * 0.5 - burst * 0.28;
	vec3 c0 = pow(texture(ramp, vec2(1.0, 0.5)).rgb, vec3(1.4));
	vec3 col = mix(c0, ramp_hue(0.62, 1.8), band(h, 0.1));
	col = mix(col, ramp_hue(0.34, 2.1), band(h, 0.24));
	col = mix(col, ramp_hue(0.13, 2.4), band(h, 0.42));
	col = mix(col, ramp_hue(0.0, 2.6), band(h, 0.6));
	vec3 hot = texture(ramp, vec2(0.0, 0.5)).rgb;
	col = mix(col, hot * (0.55 + heat * 0.35), band(h, 0.8));
	col *= intensity * (0.95 + 0.05 * sin(t * 13.0) * sin(t * 7.3));
	float gone = core ? step(burst, 0.55) : 1.0;
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 0.8) * gone;
	if (world_fade < 0.01) {
		discard;  // lo que no se ve tampoco debe tapar (escribe profundidad)
	}
	ALBEDO = col * world_fade;
	ALPHA = world_fade;
}
