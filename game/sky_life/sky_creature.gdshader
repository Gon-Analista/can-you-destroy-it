shader_type spatial;
// Criaturas que cruzan el cielo (SkyVisitor), sin huesos: la onda del cuerpo, el aleteo y el vaivén
// salen de aquí. UV.x = cuánto aletea o se mece el vértice, UV.y = cuánta luz propia tiene.
// Aparecen y desaparecen con `fade`. Escriben profundidad y se dibujan antes que las nubes sueltas
// (render_priority), que así las tapan o quedan detrás según toque.
render_mode blend_mix, depth_draw_always, cull_back, fog_disabled, shadows_disabled, diffuse_lambert;

#include "res://fx/art_style/art_style.gdshaderinc"

uniform vec2 wave = vec2(0.0);
uniform float wave_length = 3.0;
uniform float wave_from = -1.0;
uniform float wave_to = 1.0;
uniform float flap = 0.0;
uniform float flap_hz = 0.3;
uniform float flap_lag = 1.2;
uniform float wing_root = 0.1;
uniform float glide = 0.0;
uniform float sway = 0.0;
uniform float pulse = 0.0;
uniform float glow = 1.0;
uniform float opacity = 1.0;
uniform float bands = 3.0;
uniform float self_light = 0.3;
// Aire entre el mago y la criatura: el color de la niebla de esa hora.
uniform vec3 haze_color = vec3(0.6, 0.75, 0.9);
uniform float haze_range = 620.0;

// Segundos de vuelo, lo que ha avanzado la onda (unidades del modelo) y cuánto se ve (0..1).
instance uniform float clock = 0.0;
instance uniform float travel = 0.0;
instance uniform float fade = 0.0;

varying vec3 v_pos;
varying vec3 v_nrm;
varying float v_dist;

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
	// Aleteo: el ala gira alrededor de su raíz y la punta llega tarde.
	if (flap > 0.0) {
		float beat = TAU * flap_hz * clock;
		float rest = mix(1.0, smoothstep(-0.5, 0.5, sin(clock * 0.55)), glide * 0.8);
		float a = flap * rest * sin(beat - UV.x * flap_lag) * smoothstep(0.0, 0.35, UV.x);
		float r = max(abs(VERTEX.x) - wing_root, 0.0);
		float s = sign(VERTEX.x);
		VERTEX.x -= s * r * (1.0 - cos(a));
		VERTEX.y += r * sin(a);
		NORMAL = normalize(vec3(NORMAL.x * cos(a) - s * NORMAL.y * sin(a), NORMAL.y * cos(a) + s * NORMAL.x * sin(a), NORMAL.z));
	}
	if (pulse > 0.0) {
		// La campana se cierra de golpe y se abre despacio; lo que cuelga la sigue más tarde.
		float beat = sin(TAU * flap_hz * clock - UV.x * 1.5);
		float squeeze = pulse * (beat + 0.35 * sin(2.0 * TAU * flap_hz * clock));
		VERTEX.xz *= 1.0 + squeeze * (1.0 - 0.7 * UV.x);
		VERTEX.y *= 1.0 - squeeze * 0.5;
	}
	if (sway > 0.0) {
		float p = clock * 1.4 + VERTEX.y * 3.0 - VERTEX.z * 2.0;
		VERTEX += UV.x * sway * vec3(sin(p), 0.35 * cos(p * 1.3), cos(p * 0.8 + VERTEX.x * 3.0));
	}
	// Onda del cuerpo: fija en el aire, y la criatura se desliza por ella.
	float k = TAU / wave_length;
	float ph = k * (travel - VERTEX.z);
	float grow = smoothstep(wave_from, wave_to, VERTEX.z);
	VERTEX.xy += wave * grow * vec2(sin(ph), sin(ph * 0.8 + 1.3));
	vec2 slope = -k * wave * grow * vec2(cos(ph), 0.8 * cos(ph * 0.8 + 1.3));
	NORMAL = normalize(NORMAL - vec3(0.0, 0.0, dot(slope, NORMAL.xy)));
	v_dist = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec3 v = COLOR.rgb;
	// Los colores por vértice llegan en sRGB.
	vec3 c = mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045)));
	float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(c, max(mix(vec3(grey), c, 1.25), 0.0), art_style);
	vec3 paint = art_paint(c, v_pos * 9.0, normalize(v_nrm), art_style);
	c = mix(paint, c, UV.y);
	float haze = (1.0 - exp(-v_dist / haze_range)) * (1.0 - 0.6 * UV.y);
	ALBEDO = c * (1.0 - haze);
	EMISSION = c * (self_light + UV.y * glow) * (1.0 - haze) + haze_color * haze;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = fade * opacity;
}

void light() {
	float raw = dot(NORMAL, LIGHT);
	float hard = floor(clamp(raw, 0.0, 1.0) * bands + 0.35) / bands;
	DIFFUSE_LIGHT += mix(hard, art_soft_diffuse(raw), art_style) * ATTENUATION * LIGHT_COLOR / PI;
	// Contraluz: el borde se enciende con el sol o la luna.
	float edge = smoothstep(0.55, 1.0, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	DIFFUSE_LIGHT += edge * smoothstep(-0.3, 0.3, raw) * 0.5 * ATTENUATION * LIGHT_COLOR / PI;
}
