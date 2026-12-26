// El sello de DOOM: círculos de runas, estrella de siete puntas con un sello menor en cada una,
// espinas y un sol negro en el centro. Procedural, para dibujarlo igual en el suelo del valle, en
// el cielo, en las palmas y alrededor del agujero negro.
// `p`: -1..1. `px`: ancho de un píxel en esas unidades (los trazos nunca son más finos).

const float SEAL_TAU = 6.2831853;

float seal_hash(float n) {
	return fract(sin(n * 127.1 + 31.7) * 43758.5453);
}

vec2 seal_turn(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float seal_line(float d, float w) {
	return 1.0 - smoothstep(w * 0.45, w, abs(d));
}

float seal_seg(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return seal_line(length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)), w);
}

// Una runa angulosa dentro de 0..1: un asta y dos o tres trazos según `id`.
float seal_rune(vec2 q, float id, float w) {
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) {
		return 0.0;
	}
	float h = seal_hash(id * 3.7);
	float stem = h < 0.5 ? 0.3 : 0.5;
	float m = seal_seg(q, vec2(stem, 0.05), vec2(stem, 0.95), w);
	for (int k = 0; k < 3; k++) {
		float a = seal_hash(id * 11.0 + float(k) * 2.3);
		float b = seal_hash(id * 5.0 + float(k) * 7.9);
		float y = 0.15 + 0.7 * floor(a * 4.0) / 3.0;
		float side = b < 0.5 ? 0.92 : (stem > 0.4 ? 0.08 : 0.92);
		float drop = (floor(fract(b * 7.0) * 3.0) - 1.0) * 0.3;
		m = max(m, seal_seg(q, vec2(stem, y), vec2(side, clamp(y + drop, 0.05, 0.95)), w));
	}
	return m;
}

// Banda de `count` runas entre los radios `a` y `b`.
float seal_runes(vec2 p, float r, float a, float b, float count, float seed, float w) {
	if (r < a || r > b) {
		return 0.0;
	}
	float cell = fract(atan(p.y, p.x) / SEAL_TAU + 0.5) * count;
	float tall = b - a;
	float wide = SEAL_TAU * (a + b) * 0.5 / count;
	vec2 q = vec2((fract(cell) - 0.5) * wide / (tall * 0.62) + 0.5, (r - a) / tall);
	return seal_rune((q - 0.5) * 1.25 + 0.5, floor(cell) + seed, w / tall * 1.25);
}

// `kind` 0: el sello entero. 1: banda ancha de runas. 2: corona de espinas.
float doom_seal_lines(vec2 p, int kind, float spin, float px) {
	float r = length(p);
	if (r > 1.0) {
		return 0.0;
	}
	float w = max(0.0075, px * 1.4);
	vec2 a = seal_turn(p, spin);
	vec2 b = seal_turn(p, -spin * 1.7);
	float ang = fract(atan(a.y, a.x) / SEAL_TAU + 0.5);
	if (kind == 1) {
		float m1 = max(seal_line(r - 0.985, w), seal_line(r - 0.8, w));
		m1 = max(m1, seal_runes(a, r, 0.825, 0.955, 26.0, 40.0, w * 1.3));
		float gap = step(0.18, fract(ang * 9.0));
		m1 = max(m1, seal_line(r - 0.765, w * 1.8) * gap);
		return max(m1, seal_line(r - 0.73, w * 0.8));
	}
	if (kind == 2) {
		float m2 = max(seal_line(r - 0.82, w), seal_line(r - 0.7, w));
		float saw = abs(fract(ang * 28.0) - 0.5) * 2.0;
		m2 = max(m2, seal_line((r - 0.82 - 0.17 * saw * saw) * 0.5, w));
		m2 = max(m2, seal_line((r - 0.7 + 0.1 * (1.0 - saw)) * 0.7, w * 0.8));
		return max(m2, seal_runes(b, r, 0.72, 0.8, 40.0, 90.0, w));
	}
	// Borde: dientes, doble aro y la banda de runas.
	float m = max(seal_line(r - 0.955, w * 1.3), seal_line(r - 0.93, w * 0.8));
	m = max(m, step(fract(ang * 84.0), 0.3) * step(0.965, r) * 0.9);
	m = max(m, seal_line(r - 0.83, w));
	m = max(m, seal_runes(a, r, 0.843, 0.918, 34.0, 1.0, w));
	// Siete sellos menores, unidos por la estrella {7/3}.
	float star = 0.0;
	float small = 0.0;
	float inside = 0.0;
	for (int k = 0; k < 7; k++) {
		float t0 = float(k) / 7.0 * SEAL_TAU;
		float t1 = float(k + 3) / 7.0 * SEAL_TAU;
		vec2 c0 = vec2(cos(t0), sin(t0)) * 0.69;
		star = max(star, seal_seg(b, c0, vec2(cos(t1), sin(t1)) * 0.69, w * 1.1));
		vec2 q = b - c0;
		float d = length(q);
		inside = max(inside, step(d, 0.118));
		small = max(small, max(seal_line(d - 0.118, w * 1.1), seal_line(d - 0.092, w * 0.7)));
		if (d < 0.08) {
			small = max(small, seal_rune(q / 0.115 + 0.5, float(k) + 70.0, w * 9.0));
		}
	}
	m = max(m, max(small, star * (1.0 - inside) * step(0.44, r)));
	// Dentro: runas que giran al revés, espinas y el sol negro.
	m = max(m, max(seal_line(r - 0.44, w), seal_line(r - 0.335, w)));
	m = max(m, seal_runes(a, r, 0.35, 0.425, 20.0, 20.0, w));
	float ray = abs(fract(atan(b.y, b.x) / SEAL_TAU * 16.0) - 0.5) * 2.0;
	float tip = 0.17 + 0.15 * pow(ray, 1.6);
	m = max(m, seal_line((r - tip) * 0.45, w));
	return max(m, seal_line(r - 0.15, w * 1.6));
}

// Se dibuja barriendo el ángulo: `appear` 0..1.
float doom_seal_sweep(vec2 p, float appear) {
	float a = fract(atan(p.x, -p.y) / SEAL_TAU + 1.0);
	return smoothstep(appear * 1.04, appear * 1.04 - 0.04, a);
}

// Luz (HDR) del sello. `heat`: 0 sangre .. 1 al rojo blanco.
vec3 doom_seal_light(vec2 p, int kind, float spin, float px, float appear, float heat) {
	if (dot(p, p) > 1.0 || appear <= 0.0) {
		return vec3(0.0);
	}
	float on = doom_seal_sweep(p, appear);
	float core = doom_seal_lines(p, kind, spin, px) * on;
	float soft = doom_seal_lines(p, kind, spin, max(px, 0.006) * 3.2) * on;
	vec3 blood = mix(vec3(1.0, 0.0, 0.04), vec3(1.0, 0.16, 0.02), heat);
	vec3 gold = mix(vec3(1.0, 0.13, 0.07), vec3(1.0, 0.72, 0.36), heat * heat);
	return blood * soft * 0.55 + gold * core * (1.1 + heat);
}
