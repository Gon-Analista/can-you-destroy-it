shader_type spatial;
// Lo que rodea al hechizo de una mano según su nivel (HandAura), dibujado en un quad de cara a la
// cámara: `rings` aros inclinados que lo rodean de verdad (una pasada va detrás del orbe y otra,
// `front`, delante), el dibujo de fondo del elemento (`backdrop`) y ondas que laten (`pulse`).
// Cada elemento tiene su forma (`style`, como en hd_fire.gdshader) y sus tres colores, que no
// cambian con el nivel: fuego que arde, púas de hielo, rayos quebrados, ráfagas, piedras y runas.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform int style = 0;
uniform vec3 deep = vec3(0.6, 0.1, 0.03);
uniform vec3 mid = vec3(1.0, 0.4, 0.08);
uniform vec3 hot = vec3(1.6, 1.3, 0.7);
// Aros encendidos (0..3; con decimales, el último a medias).
uniform float rings = 0.0;
uniform float backdrop = 0.0;
uniform float pulse = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform bool front = false;

const float SQUASH = 0.3;

varying float hd_near;

void vertex() {
	HD_BILLBOARD
	HD_NEAR_FADE(0.55, 1.1)
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// 1 dentro (d < 0), con borde de un píxel.
float fill(float d, float px) {
	return 1.0 - smoothstep(-px, px, d);
}

void over(inout vec4 acc, vec3 col, float a) {
	acc = vec4(mix(acc.rgb, col, a), acc.a + (1.0 - acc.a) * a);
}

// Bandas nítidas de frío a caliente.
vec3 heat(float v) {
	return mix(mix(deep, mid, smoothstep(0.2, 0.26, v)), hot, smoothstep(0.6, 0.68, v));
}

// Un aro de radio `R`. `q`: el punto ya girado a los ejes del aro.
void ring(inout vec4 acc, vec2 q, float R, float t, float id, float px, float on) {
	bool near_half = q.y > 0.0;
	if (style == 0) {
		// Corona de llamas: lenguas sueltas que arden hacia arriba desde el aro. Las de delante son
		// cortas para no tapar el hechizo.
		if (abs(q.x) >= R) {
			return;
		}
		float arc = sqrt(1.0 - q.x * q.x / (R * R)) * R * SQUASH;
		float h = (front ? arc : -arc) - q.y;
		// Por el ángulo y no por x: así las lenguas se aprietan en los lados, como en un aro.
		float along = asin(q.x / R) * (front ? 3.2 : -3.2) - t * 1.1 + id * 5.0;
		float lick = hd_noise(vec3(along * 1.6, h * 4.0 - t * 2.4, id + seed));
		float fine = hd_noise(vec3(along * 4.3, h * 9.0 - t * 4.2, id + seed + 5.0));
		float tongue = smoothstep(0.3, 0.95, lick * 0.75 + fine * 0.35);
		float tall = tongue * (front ? 0.26 : 0.5);
		// La lengua nace un poco por debajo del aro y su pie se redondea.
		float v = tongue * 1.1 - max(h, 0.0) / max(tall, 0.02) * 0.9 - max(-h, 0.0) * 14.0;
		over(acc, heat(v), smoothstep(0.03, 0.09, v) * on);
		return;
	}
	if (near_half != front) {
		return;
	}
	vec2 e = vec2(q.x, q.y / SQUASH);
	float r = length(e);
	// Distancia al aro en pantalla (deshace el aplastado).
	float d = (r - R) * r / max(length(vec2(e.x, e.y / SQUASH)), 0.001);
	if (abs(d) > 0.2) {
		return;
	}
	float turn = atan(e.y, e.x) / TAU + 0.5;
	vec3 around = vec3(e / max(r, 0.001), 0.0);
	if (style == 2) {
		// Púas de hielo talladas: una cara clara y otra oscura.
		float cell = turn * 18.0 - t * 1.1;
		float f = fract(cell) - 0.5;
		float size = 0.45 + 0.55 * hd_hash(vec3(mod(floor(cell), 18.0), id, 3.0));
		float edge = abs(f) * 2.0 / size + abs(d) / (0.11 * size);
		float a = 1.0 - smoothstep(0.85, 1.0, edge);
		over(acc, mix(f < 0.0 ? hot : mid, hot, smoothstep(0.6, 0.85, edge)), a * on);
		over(acc, hot, fill(abs(d) - 0.004, px) * 0.7 * on);
	} else if (style == 3) {
		// Relámpago cerrado que cambia de forma a saltos.
		float jump = floor(t * 9.0) + id * 13.0;
		float off = (hd_noise(around * 4.0 + vec3(0.0, 0.0, jump * 3.7)) - 0.5) * 0.16
			+ (hd_noise(around * 13.0 + vec3(0.0, 0.0, jump * 5.1)) - 0.5) * 0.1;
		float dd = abs(d - off);
		float flick = 0.6 + 0.4 * hd_hash(vec3(jump, id, 1.0));
		over(acc, mid, (1.0 - smoothstep(0.0, 0.07, dd)) * 0.6 * flick * on);
		over(acc, hot, fill(dd - 0.012, px) * on);
	} else if (style == 4) {
		// Cinturón de piedras con el canto de oro.
		float cell = turn * 13.0 - t * 0.5;
		float i = mod(floor(cell), 13.0);
		float f = fract(cell) - 0.5;
		float size = 0.45 + 0.55 * hd_hash(vec3(i, id, 7.0));
		float edge = max(abs(f) * 2.3 + abs(d) * 3.0, abs(d - f * 0.05) / 0.075) / size;
		over(acc, hot, (1.0 - smoothstep(0.95, 1.05, edge)) * on);
		vec3 stone = mix(deep, mid, step(d + f * 0.12, 0.0));
		over(acc, stone, (1.0 - smoothstep(0.7, 0.8, edge)) * on);
	} else if (style == 5) {
		// Ráfagas con cola que persiguen el aro.
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float u = fract(turn * 2.0 - t * (1.1 + fk * 0.25) + fk * 0.37 + id * 0.2);
			float dd = abs(d - (fk - 1.0) * 0.05);
			over(acc, mix(mid, hot, u * u * 0.7), fill(dd - 0.017 * u, px) * u * u * on);
		}
	} else {
		// Aro de runas: dos hilos y rombos que corren entre ellos.
		over(acc, mid, fill(abs(abs(d) - 0.045) - 0.006, px) * on);
		float f = fract(turn * 16.0 + t * 0.9) - 0.5;
		float gem = abs(f) * 2.4 + abs(d) / 0.05;
		over(acc, mix(mid, hot, 0.6), fill(gem - 0.9, px * 14.0) * on);
	}
}

void draw_backdrop(inout vec4 acc, vec2 p, float t, float px) {
	float r = length(p);
	if (style == 0) {
		// Corona: lenguas que salen en todas direcciones y se doblan hacia arriba.
		vec2 dir = p / max(r, 0.001);
		float up = max(0.0, -dir.y);
		float n = hd_fbm(vec3(dir * 2.6 + vec2(0.0, t * 0.5), r * 3.0 - t * 1.7 + seed));
		float v = 1.0 - (r - 0.2) / (0.26 + 0.42 * up) + (n - 0.5) * 1.7;
		v *= 1.0 - smoothstep(0.8, 0.98, r);
		over(acc, mix(deep, mid, smoothstep(0.38, 0.46, v)), smoothstep(0.1, 0.18, v) * backdrop);
	} else if (style == 2) {
		// Copo de nieve grande, dentro de un hexágono.
		vec2 q = rot(p, t * 0.22);
		float sector = TAU / 6.0;
		float a = mod(atan(q.y, q.x) + sector * 0.5, sector) - sector * 0.5;
		vec2 arm = vec2(cos(a), abs(sin(a))) * r;
		float d = max(arm.y - 0.014, arm.x - 0.9);
		d = min(d, max(abs(arm.y - (arm.x - 0.5) * 0.6) - 0.012, max(0.5 - arm.x, arm.x - 0.7)));
		d = min(d, max(abs(arm.y - (arm.x - 0.68) * 0.6) - 0.011, max(0.68 - arm.x, arm.x - 0.83)));
		over(acc, mid, (1.0 - smoothstep(0.0, 0.05, d)) * 0.35 * backdrop);
		over(acc, hot, fill(d, px) * 0.95 * backdrop);
		over(acc, mid, fill(abs(arm.x - 0.6) - 0.009, px) * backdrop);
	} else if (style == 3) {
		// Rayos largos que saltan hacia fuera.
		float jump = floor(t * 8.0);
		for (int k = 0; k < 6; k++) {
			float fk = float(k);
			float base = (fk + hd_hash(vec3(jump, fk, seed))) * TAU / 6.0;
			vec2 q = rot(p, -base);
			float reach = 0.55 + 0.4 * hd_hash(vec3(jump, fk, 4.0));
			float off = (hd_noise(vec3(q.x * 7.0, jump * 3.1, fk * 5.0)) - 0.5) * 0.26 * q.x
				+ (hd_noise(vec3(q.x * 21.0, jump * 1.7, fk * 3.0)) - 0.5) * 0.09;
			float dd = abs(q.y - off);
			float on = step(0.12, q.x) * step(q.x, reach) * backdrop;
			over(acc, mid, (1.0 - smoothstep(0.0, 0.06, dd)) * 0.55 * on);
			over(acc, hot, fill(dd - 0.016 * (1.2 - q.x), px) * on);
		}
	} else if (style == 4) {
		// Losas que giran despacio alrededor, con el canto de oro.
		float cell = atan(p.y, p.x) / TAU * 8.0 + t * 0.12;
		float f = abs(fract(cell) - 0.5);
		float i = mod(floor(cell), 8.0);
		float lift = 0.05 * sin(t * 1.4 + i * 2.3);
		float edge = max((f - 0.36) * r * 0.8, abs(r - 0.8 - lift) - 0.085);
		over(acc, hot, fill(edge - 0.018, px) * backdrop);
		over(acc, mix(deep, mid, step(p.x + p.y, 0.0) * 0.8 + 0.1), fill(edge, px) * backdrop);
		float vein = abs(hd_noise(vec3(p * 9.0, i)) - 0.5) - 0.03;
		over(acc, hot, fill(vein, px * 6.0) * fill(edge, px) * 0.8 * backdrop);
	} else if (style == 5) {
		// Torbellino ancho y translúcido.
		float sa = atan(p.y, p.x) - t * 1.9 + log(max(r, 0.03)) * 2.6;
		float s = 0.5 + 0.5 * cos(sa * 3.0);
		float on = smoothstep(0.2, 0.4, r) * (1.0 - smoothstep(0.7, 0.96, r)) * backdrop;
		over(acc, mid, smoothstep(0.62, 0.95, s) * 0.45 * on);
		over(acc, mix(mid, hot, 0.6), smoothstep(0.96, 0.99, s) * 0.8 * on);
	} else {
		// Sello: dos aros y una estrella de seis puntas.
		vec2 q = rot(p, t * 0.3);
		float d = min(abs(r - 0.9), abs(r - 0.8)) - 0.008;
		for (int k = 0; k < 6; k++) {
			vec2 n = rot(vec2(1.0, 0.0), float(k) * TAU / 6.0);
			d = min(d, max(abs(dot(q, n) - 0.4) - 0.008, r - 0.8));
		}
		float dots = length(vec2(r - 0.85, (fract(atan(q.y, q.x) / TAU * 12.0) - 0.5) * 0.44));
		over(acc, mid, (1.0 - smoothstep(0.0, 0.04, d)) * 0.35 * backdrop);
		over(acc, mid, fill(d, px) * backdrop);
		over(acc, hot, fill(dots - 0.024, px) * backdrop);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float px = max(fwidth(p.x), 0.001);
	float t = TIME + seed * 11.0;
	vec4 acc = vec4(0.0);
	if (!front) {
		if (backdrop > 0.0) {
			draw_backdrop(acc, p, t, px);
		}
		if (pulse > 0.0) {
			float k = fract(t * 0.55);
			float d = abs(r - 0.25 - 0.7 * k) - 0.03 * (1.0 - k);
			over(acc, mix(hot, mid, k), fill(d, px * 2.0) * (1.0 - k) * pulse);
		}
	}
	for (int i = 0; i < 3; i++) {
		float on = clamp(rings - float(i), 0.0, 1.0);
		if (on <= 0.0) {
			break;
		}
		float fi = float(i);
		// Cada aro cabecea a su ritmo; el segundo y el tercero, cruzados con el primero.
		float tilt = (i == 0 ? 0.22 : i == 1 ? -0.75 : 1.05) + 0.12 * sin(t * (0.9 + 0.2 * fi) + fi * 2.0);
		// El fuego sube siempre: sus coronas van una dentro de otra, casi sin inclinar.
		if (style == 0) {
			tilt = 0.12 * sin(t * 0.8 + fi * 2.1);
		}
		vec2 q = rot(p - vec2(0.0, style == 0 ? 0.3 - 0.16 * fi : 0.0), -tilt);
		ring(acc, q, (style == 0 ? 0.6 + 0.12 * fi : 0.62 + 0.1 * fi), t * (i == 1 ? -1.0 : 1.0), fi, px, on);
	}
	float a = acc.a * fade * hd_near * (1.0 - smoothstep(0.94, 1.0, r));
	a *= world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 1.2);
	// `acc.rgb` se mezcla desde negro sólo en la primera capa: se deshace para no oscurecer bordes.
	ALBEDO = acc.rgb / max(acc.a, 0.001) * a;
	ALPHA = a;
}
