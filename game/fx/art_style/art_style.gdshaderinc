// Estilo gráfico del mundo (parámetro global `art_style`, ver Settings.art_style):
//   0 = pixel art (bandas de luz, trama, contorno oscuro)
//   1 = pintado: 3D estilizado con luz suave, materiales con manchas de pintura y suciedad,
//       aristas gastadas y aire con calima (inspirado en el aspecto general de juegos de
//       chatarra en 3D pintado; nada de sus assets).
// Los shaders del mundo lo incluyen y mezclan los dos caminos con `art_style`.
global uniform float art_style;

float art_hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float art_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(art_hash13(i), art_hash13(i + vec3(1, 0, 0)), f.x);
	float b = mix(art_hash13(i + vec3(0, 1, 0)), art_hash13(i + vec3(1, 1, 0)), f.x);
	float c = mix(art_hash13(i + vec3(0, 0, 1)), art_hash13(i + vec3(1, 0, 1)), f.x);
	float d = mix(art_hash13(i + vec3(0, 1, 1)), art_hash13(i + vec3(1, 1, 1)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

// Ruido de manchas en espacio de mundo (3 octavas, 0..1).
float art_fbm(vec3 p) {
	return art_noise3(p) * 0.55 + art_noise3(p * 2.17 + 7.3) * 0.3 + art_noise3(p * 4.7 + 1.9) * 0.15;
}

// Color "pintado": manchas grandes de pintura desigual, polvo claro arriba y suciedad oscura
// abajo y en lo que mira al suelo. `amount` 0..1 (0 = el color tal cual).
vec3 art_paint(vec3 c, vec3 wpos, vec3 wnormal, float amount) {
	float big = art_fbm(wpos * 0.11);
	float mid = art_fbm(wpos * 0.6 + 3.1);
	float fine = art_noise3(wpos * 3.5);
	// Variación de tono: unas manchas más cálidas y claras, otras más frías y oscuras.
	vec3 warm = c * vec3(1.08, 1.03, 0.92);
	vec3 cool = c * vec3(0.86, 0.9, 0.98);
	vec3 p = mix(cool, warm, smoothstep(0.25, 0.75, big));
	p *= 0.9 + 0.2 * mid;
	p *= 0.96 + 0.08 * fine;
	// Suciedad: más en lo que mira abajo y en manchas.
	float grime = smoothstep(0.1, -0.7, wnormal.y) * 0.25 + smoothstep(0.55, 0.85, mid) * 0.12;
	p = mix(p, p * vec3(0.62, 0.56, 0.5), grime);
	// Polvo en lo que mira arriba.
	float dust = smoothstep(0.55, 0.95, wnormal.y) * smoothstep(0.35, 0.8, big) * 0.14;
	p = mix(p, vec3(0.78, 0.7, 0.58), dust);
	return mix(c, p, amount);
}

// Luz difusa suave con el terminador ancho (sin bandas): lo de pintura.
float art_soft_diffuse(float ndl_raw) {
	return smoothstep(-0.15, 0.75, ndl_raw);
}
