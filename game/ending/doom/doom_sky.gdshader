shader_type spatial;
// El cielo del valle se rasga desde el agujero negro hacia fuera y detrás no hay nada: un vacío
// rojo que cae en espiral. Esfera opaca alrededor de la cámara (así la lente del agujero la curva).
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

#include "res://ending/doom/black_hole.gdshaderinc"

// Hacia el agujero, desde la cámara.
uniform vec3 toward = vec3(0.0, 1.0, 0.0);
// 0 entero .. 1 no queda cielo.
uniform float torn = 0.0;
uniform float clock = 0.0;
uniform float flash = 0.0;

varying vec3 v_dir;

void vertex() {
	v_dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(v_dir);
	vec3 t = normalize(toward);
	float ang = acos(clamp(dot(d, t), -1.0, 1.0));
	vec3 side = normalize(cross(t, vec3(0.31, 0.2, 0.93)));
	vec3 up = cross(side, t);
	float a = atan(dot(d, up), dot(d, side)) / 6.2831853;
	float ragged = bh_noise_wrap(vec2(a * 14.0, 3.0), 14.0) * 0.5
		+ bh_noise_wrap(vec2(a * 46.0, ang * 7.0), 46.0) * 0.28
		+ bh_noise3(d * 26.0) * 0.12;
	float edge = torn * 4.4 - ang - ragged;
	if (edge < 0.0) {
		discard;
	}
	// Vetas que giran y caen hacia el agujero, más apretadas cuanto más cerca.
	float fall = log(max(ang, 0.02));
	float spin = a + fall * 0.22 - clock * 0.02;
	float n = bh_noise_wrap(vec2(spin * 16.0, fall * 3.0 + clock * 0.55), 16.0) * 0.6
		+ bh_noise_wrap(vec2(spin * 52.0, fall * 7.0 + clock * 1.1), 52.0) * 0.4;
	float near = exp(-ang * 1.5);
	vec3 c = mix(vec3(0.012, 0.002, 0.012), vec3(0.2, 0.015, 0.03), smoothstep(0.35, 0.95, n) * (0.3 + near));
	c += bh_ember(near * n) * pow(n, 3.0) * near * 1.1;
	// Estrellas que se alargan al caer.
	vec2 g = vec2(spin * 90.0, fall * 9.0 + clock * 0.8);
	vec2 cell = floor(g);
	cell.x = mod(cell.x, 90.0);
	float star = step(0.93, bh_hash(cell + 4.0));
	vec2 f = fract(g) - 0.5;
	c += vec3(1.0, 0.72, 0.6) * star * exp(-f.x * f.x * 90.0 - f.y * f.y * 9.0) * 0.8;
	// El borde del rasgón arde.
	float burn = exp(-edge * 9.0) * step(torn, 0.995);
	c += bh_ember(0.35 + 0.65 * exp(-edge * 26.0)) * burn * 2.6;
	ALBEDO = c + vec3(1.0, 0.5, 0.3) * flash;
}
