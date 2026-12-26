// El agujero negro de DOOM: la luz se dobla de verdad (geodésicas de Schwarzschild a pasos) y el
// disco de lo que se ha tragado se ve por delante, por encima y por debajo a la vez.
// Unidades: el radio del horizonte es `rs`; el agujero está en el origen.

float bh_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float bh_hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// Ruido de valor que se repite en `x` cada `wrap` celdas (para dar la vuelta al disco sin costura).
float bh_noise_wrap(vec2 p, float wrap) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, wrap);
	float x1 = mod(i.x + 1.0, wrap);
	return mix(
		mix(bh_hash(vec2(x0, i.y)), bh_hash(vec2(x1, i.y)), f.x),
		mix(bh_hash(vec2(x0, i.y + 1.0)), bh_hash(vec2(x1, i.y + 1.0)), f.x),
		f.y
	);
}

float bh_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(
			mix(bh_hash3(i), bh_hash3(i + vec3(1, 0, 0)), f.x),
			mix(bh_hash3(i + vec3(0, 1, 0)), bh_hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(
			mix(bh_hash3(i + vec3(0, 0, 1)), bh_hash3(i + vec3(1, 0, 1)), f.x),
			mix(bh_hash3(i + vec3(0, 1, 1)), bh_hash3(i + vec3(1, 1, 1)), f.x), f.y),
		f.z
	);
}

// Brasa: 0 rojo oscuro, 0.5 naranja, 1 blanco dorado (HDR).
vec3 bh_ember(float t) {
	vec3 c = mix(vec3(0.22, 0.01, 0.03), vec3(1.0, 0.2, 0.03), smoothstep(0.0, 0.45, t));
	c = mix(c, vec3(1.0, 0.62, 0.2), smoothstep(0.4, 0.75, t));
	return mix(c, vec3(1.0, 0.93, 0.8), smoothstep(0.75, 1.0, t));
}

// Color y opacidad del disco donde lo cruza un rayo que va hacia `v`. `x`, `y`: ejes del disco.
vec4 bh_disk(vec3 p, vec3 v, vec3 x, vec3 y, float rs, float size, float clock) {
	float r = length(p) / rs;
	float outer = 2.6 + 5.4 * size;
	if (r < 2.3 || r > outer) {
		return vec4(0.0);
	}
	float a = atan(dot(p, y), dot(p, x));
	// Dentro gira más deprisa que fuera: dos copias desfasadas para que no se enrolle sin fin.
	float turn = 5.0 * pow(r, -1.5);
	float n = 0.0;
	for (int i = 0; i < 2; i++) {
		float t = fract(clock * 0.25 + float(i) * 0.5);
		float u = (a - turn * (t - 0.5) * 4.0) / 6.2831853;
		float w = 1.0 - abs(t * 2.0 - 1.0);
		float s = bh_noise_wrap(vec2(u * 24.0, r * 5.0 + float(i) * 17.0), 24.0) * 0.6
			+ bh_noise_wrap(vec2(u * 60.0, r * 15.0 + float(i) * 9.0), 60.0) * 0.4;
		n += s * w;
	}
	float edge = smoothstep(2.3, 2.9, r) * (1.0 - smoothstep(outer * 0.55, outer, r));
	// Lo que viene hacia ti brilla más que lo que se va.
	vec3 orbit = normalize(cross(cross(x, y), p));
	float beam = pow(1.0 - 0.42 * dot(orbit, v), 3.0);
	float heat = pow(2.9 / r, 0.85);
	float body = smoothstep(0.18, 0.75, n + 0.25 * heat);
	vec3 c = bh_ember(clamp(heat * (0.45 + 0.75 * n), 0.0, 1.0)) * beam * (0.5 + 2.4 * heat * heat);
	return vec4(c, clamp(edge * body * 0.92, 0.0, 1.0));
}
