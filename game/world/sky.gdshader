shader_type sky;
// Cielo del valle: degradado con el resplandor del sol bajo, cúmulos esculpidos en dos capas que
// se mueven a distinta velocidad, cirros altos, y de noche la nebulosa del Grimorio con la Vía
// Láctea, miles de estrellas, luna con cráteres y alguna estrella fugaz. Los colores los mueve
// DayNight. En pixel art (art_style = 0), lo mismo con bandas y trama.

#include "res://fx/art_style/art_style.gdshaderinc"
#include "res://world/sky/clouds.gdshaderinc"

uniform vec4 top_color : source_color = vec4(0.16, 0.33, 0.78, 1.0);
uniform vec4 mid_color : source_color = vec4(0.224, 0.471, 0.855, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.655, 0.796, 0.827, 1.0);
// Resplandor alrededor del sol cuando está bajo (amanecer y atardecer) y cuánto (0..1).
uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.25, 1.0);
uniform float glow = 0.0;

uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
// Vueltas por segundo de los cúmulos medios (el banco lejano va a un tercio).
uniform float cloud_speed = 0.0004;
// 0..1: cirros altos.
uniform float cirrus = 0.7;
// Segundos que se suman al reloj (para grabar capturas a cámara rápida).
uniform float time_shift = 0.0;
// Hacia dónde están el sol y la luna (dirección desde la cámara).
uniform vec3 sun_dir = vec3(0.3, 0.6, -0.7);
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform vec3 moon_dir = vec3(-0.3, -0.6, 0.7);
uniform vec4 moon_color : source_color = vec4(0.85, 0.9, 1.0, 1.0);
// 0..1: estrellas visibles (noche).
uniform float stars = 0.0;
// Nebulosa y Vía Láctea (equirrectangular; alfa = Vía Láctea: ahí hay más estrellas).
uniform sampler2D night_sky : source_color, filter_linear, repeat_enable;
uniform float nebula = 1.0;
// 0..1: auroras de maná (de noche, crecen con el Pilón; ver ValleyMilestones y DayNight).
uniform float aurora = 0.0;
uniform vec4 aurora_low : source_color = vec4(0.36, 1.0, 0.82, 1.0);
uniform vec4 aurora_mid : source_color = vec4(0.78, 0.55, 1.0, 1.0);
uniform vec4 aurora_high : source_color = vec4(1.0, 0.48, 0.85, 1.0);
// 0..1: el final llena el cielo entero de auroras (más cortinas, más altas y por todo el cielo).
uniform float aurora_fill = 0.0;
// La columna de maná del final abre un agujero en las nubes (dirección desde el valle y tamaño:
// coseno del ángulo; 0 = sin agujero) con un anillo de luz alrededor.
uniform vec3 hole_dir = vec3(0.0, 1.0, 0.0);
uniform float hole_size = 0.0;
uniform vec4 hole_color : source_color = vec4(0.85, 0.66, 1.0, 1.0);

const float MOON_RADIUS = 0.055;
const float SUN_RADIUS = 0.04;
// Cada cuánto cae una estrella fugaz y cuánto dura (s).
const float METEOR_EVERY = 11.0;
const float METEOR_SEC = 0.9;

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[idx]) + 0.5) / 16.0;
}

// Colores de las estrellas del Grimorio (SkyDome): blanco azulado, blanco, dorado y rojizo.
vec3 star_color(float h) {
	if (h < 0.5) {
		return vec3(0.78, 0.86, 1.0);
	}
	if (h < 0.78) {
		return vec3(1.0, 0.97, 0.92);
	}
	return h < 0.93 ? vec3(1.0, 0.82, 0.58) : vec3(1.0, 0.62, 0.5);
}

// Una capa de estrellas: el cielo se reparte en casillas sobre las caras de un cubo y en cada una
// puede haber una estrella redonda. `grid` casillas por cara, `px` tamaño de un píxel (radianes).
vec3 star_layer(vec3 d, float grid, float density, float radius, float px, float time, float spikes) {
	vec3 a = abs(d);
	float m = max(a.x, max(a.y, a.z));
	vec2 p;
	float face;
	if (a.y == m) {
		p = d.xz / d.y;
		face = d.y > 0.0 ? 1.0 : 2.0;
	} else if (a.x == m) {
		p = d.yz / d.x;
		face = d.x > 0.0 ? 3.0 : 4.0;
	} else {
		p = d.xy / d.z;
		face = d.z > 0.0 ? 5.0 : 6.0;
	}
	vec2 g = (p * 0.5 + 0.5) * grid;
	vec2 cell = floor(g);
	vec3 h = hash33(vec3(cell, face * 57.0 + grid));
	if (h.z > density) {
		return vec3(0.0);
	}
	vec3 h2 = hash33(vec3(cell + 71.3, face * 13.0 + grid));
	// La estrella no toca el borde de su casilla: así basta con mirar una.
	vec2 center = cell + 0.25 + 0.5 * h.xy;
	vec2 off = (g - center) * 2.0 / grid * m;
	float mag = h2.x * h2.x;
	float r = max(radius * (0.5 + 0.8 * mag), px * 0.75);
	// Las que serían más pequeñas que un píxel se apagan en vez de crecer.
	float power = min(1.0, radius * (0.5 + 0.8 * mag) / r) * (0.35 + 1.5 * mag);
	float dist = length(off);
	float light = exp(-dist * dist / (r * r)) + spikes * mag * 0.22 * exp(-dist / (r * 2.6));
	vec2 ab = abs(off);
	light += spikes * mag * 0.7 * (exp(-ab.x / (r * 0.35)) * exp(-ab.y / (r * 2.6))
		+ exp(-ab.y / (r * 0.35)) * exp(-ab.x / (r * 2.6)));
	float edge = 0.5 / grid * m;
	light *= smoothstep(edge, edge * 0.5, max(ab.x, ab.y));
	float twinkle = 0.72 + 0.28 * sin(time * (0.8 + h2.y * 2.6) + h2.y * 60.0);
	return star_color(h2.z) * light * power * twinkle;
}

vec3 meteor(vec3 d, float time) {
	float n = floor(time / METEOR_EVERY);
	float t = (time - n * METEOR_EVERY) / METEOR_SEC;
	if (t > 1.0) {
		return vec3(0.0);
	}
	vec3 h = hash33(vec3(n, n * 1.7, 5.0));
	float az = h.x * TAU;
	float el = 0.55 + 0.5 * h.y;
	vec3 from = vec3(cos(el) * sin(az), sin(el), cos(el) * cos(az));
	vec3 side = normalize(cross(from, vec3(0.0, 1.0, 0.0))) * (h.z > 0.5 ? 1.0 : -1.0);
	vec3 along = normalize(side - vec3(0.0, 0.45, 0.0));
	along = normalize(along - from * dot(along, from));
	if (dot(d, from) < 0.7) {
		return vec3(0.0);
	}
	vec3 rel = d - from;
	float x = dot(rel, along);
	float y = dot(rel, cross(from, along));
	float head = t * 0.42;
	float tail = clamp((x - head + 0.16) / 0.16, 0.0, 1.0) * step(x, head);
	float w = 0.0007 + 0.0013 * tail;
	return vec3(0.85, 0.92, 1.0) * tail * tail * exp(-y * y / (w * w)) * sin(t * PI) * 2.2;
}

// La luna: esfera con mares y cráteres, apenas menguante. Devuelve color y cobertura.
vec4 moon(vec3 d) {
	vec3 md = normalize(moon_dir);
	vec3 right = normalize(cross(md, vec3(0.0, 1.0, 0.0)) + vec3(1e-5));
	vec3 up = cross(right, md);
	vec2 p = vec2(dot(d, right), dot(d, up)) / MOON_RADIUS;
	float r2 = dot(p, p);
	if (r2 > 1.1 || dot(d, md) < 0.0) {
		return vec4(0.0);
	}
	vec3 n = vec3(p, sqrt(max(1.0 - r2, 0.0)));
	float seas = smoothstep(0.42, 0.62, art_fbm(n * 1.9 + 4.2));
	float bump = 0.0;
	for (int i = 0; i < 9; i++) {
		vec3 h = hash33(vec3(float(i) * 7.1, 3.0, 11.0));
		vec2 c = (h.xy * 2.0 - 1.0) * 0.72;
		float r = 0.07 + 0.16 * h.z * h.z;
		float q = length(p - c) / r;
		// Fondo oscuro y borde claro, más claro del lado de la luz.
		bump += (smoothstep(1.25, 1.0, q) * smoothstep(0.7, 1.0, q) * (0.5 + 0.5 * dot(p - c, vec2(0.8, -0.6)) / r)
			- 0.45 * smoothstep(1.0, 0.6, q)) * 0.3;
	}
	vec3 base = moon_color.rgb * (1.0 - 0.3 * seas) * (1.0 + bump);
	base = mix(base, base * vec3(0.72, 0.8, 1.05), seas);
	// Sombra suave por un lado: se lee como bola y no como moneda.
	float shade = smoothstep(-0.25, 0.65, dot(n, normalize(vec3(-0.75, 0.35, 0.55))));
	return vec4(base * mix(0.2, 1.25, shade), smoothstep(1.0, 0.94, sqrt(r2)));
}

// Una capa de cúmulos: `v0` y `vh` son su franja de la textura; llega hasta `top` (radianes).
vec4 cloud_layer(float az, float el, float spin, float v0, float vh, float low, float top, vec3 d,
		float quant, float dither) {
	float k = (el - low) / (top - low);
	if (k <= 0.0 || k >= 1.0) {
		return vec4(0.0);
	}
	// Medio cielo por vuelta de textura: el doble de detalle, y la repetición queda a la espalda.
	vec2 uv = vec2(az / PI + spin, v0 + (1.0 - k) * vh);
	vec4 a = textureLod(clouds_a, uv, 0.0);
	if (a.a < 0.004) {
		return vec4(0.0);
	}
	vec3 c = cloud_color(a.rgb, textureLod(clouds_b, uv, 0.0).rgb, d, quant, dither);
	return vec4(c, mix(a.a, step(0.5, a.a), quant));
}

void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, 0.0, 1.0);
	float quant = 1.0 - art_style;
	float dither = AT_CUBEMAP_PASS ? 0.5 : bayer4(FRAGCOORD.xy);
	float time = TIME + time_shift;

	// Aire: degradado, y con el sol bajo un resplandor cálido hacia él.
	float g = pow(h, 0.55);
	g = mix(g, floor(g * 9.0 + dither) / 9.0, quant);
	vec3 col = mix(horizon_color.rgb, mid_color.rgb, smoothstep(0.0, 0.45, g));
	col = mix(col, top_color.rgb, smoothstep(0.45, 1.0, g));
	vec3 sun = normalize(sun_dir);
	float sd = dot(d, sun);
	float toward = 0.5 + 0.5 * dot(normalize(d.xz + vec2(1e-5)), normalize(sun.xz));
	float warm = glow * (0.25 + 0.75 * pow(toward, 2.0)) * exp(-h * 3.6);
	col = mix(col, glow_color.rgb * 1.5, clamp(warm, 0.0, 1.0) * 0.85);
	if (AT_CUBEMAP_PASS) {
		// El reflejo sólo necesita el color del aire.
		COLOR = col;
	} else {
		float px = length(dFdx(d));
		float el = asin(clamp(d.y, -1.0, 1.0));
		float az = atan(d.x, d.z);

		if (stars > 0.01 && d.y > -0.02) {
			float low = smoothstep(0.0, 0.22, d.y);
			vec4 ns = textureLod(night_sky, vec2(-az / TAU, 0.5 - el / PI), 0.0);
			col += ns.rgb * nebula * stars * mix(0.35, 1.0, low);
			// La luna se come las estrellas pequeñas de su alrededor.
			float md = dot(d, normalize(moon_dir));
			float hush = 1.0 - 0.8 * smoothstep(0.9, 0.995, md);
			vec3 st = star_layer(d, 210.0, 0.07 + 0.85 * ns.a, 0.0011, px, time, 0.0) * 0.6;
			st += star_layer(d, 90.0, 0.16 + 0.3 * ns.a, 0.0017, px, time, 0.0);
			st += star_layer(d, 20.0, 0.16, 0.0034, px, time, 1.0) * 1.7;
			col += (st * hush * low + meteor(d, time)) * stars;
			float up = smoothstep(-0.05, 0.05, moon_dir.y);
			float halo = exp((md - 1.0) * 26.0) * 0.16 + exp((md - 1.0) * 220.0) * 0.32;
			col += moon_color.rgb * vec3(0.55, 0.7, 1.0) * halo * up * stars;
			vec4 mo = moon(d);
			col = mix(col, mo.rgb * 1.25, mo.a * up * smoothstep(0.0, 0.3, stars));
		}
		// Auroras de maná: cortinas onduladas, verde y cian abajo, violeta y rosa arriba, con rayos
		// verticales que se mueven despacio.
		if (aurora > 0.01 && d.y > 0.02) {
			float tt = mix(time, floor(time * 6.0) / 6.0, quant);
			float center = 0.3 + 0.07 * sin(az * 3.0 + tt * 0.12) + 0.035 * sin(az * 7.0 - tt * 0.21);
			float dist = d.y - center;
			float curtain = smoothstep(-0.035, 0.0, dist) * (1.0 - smoothstep(0.0, 0.24, dist));
			float rays = 0.5 + 0.5 * sin(az * 55.0 + sin(az * 9.0 + tt * 0.35) * 3.0);
			rays *= 0.65 + 0.35 * sin(az * 21.0 - tt * 0.5);
			vec2 flat_dir = normalize(d.xz + vec2(1e-4));
			// Más intensas hacia el norte (detrás del cristal), tenues alrededor.
			float side = 0.35 + 0.65 * smoothstep(-0.3, 0.8, -flat_dir.y);
			float a = curtain * (0.35 + 0.65 * rays) * side * aurora;
			float k = clamp(dist / 0.24, 0.0, 1.0);
			vec3 ac = mix(aurora_low.rgb, aurora_mid.rgb, smoothstep(0.05, 0.5, k));
			ac = mix(ac, aurora_high.rgb, smoothstep(0.5, 1.0, k));
			float q = mix(a, floor(a * 4.0 + dither) / 4.0, quant);
			col = mix(col, ac * 1.15, clamp(q, 0.0, 0.8));
			if (aurora_fill > 0.01) {
				// Dos cortinas más, altas y por todo el cielo (no sólo hacia el norte).
				for (int c = 0; c < 2; c++) {
					float fc = float(c);
					float cen = 0.5 + fc * 0.22 + 0.06 * sin(az * (2.0 + fc) - tt * (0.1 + 0.05 * fc));
					float dd = d.y - cen;
					float cu = smoothstep(-0.04, 0.0, dd) * (1.0 - smoothstep(0.0, 0.2, dd));
					float ry = 0.5 + 0.5 * sin(az * (40.0 + 13.0 * fc) + sin(az * 6.0 + tt * 0.3) * 3.0);
					float a2 = cu * (0.3 + 0.7 * ry) * aurora_fill;
					float k2 = clamp(dd / 0.2, 0.0, 1.0);
					vec3 c2 = mix(aurora_mid.rgb, fc < 0.5 ? aurora_low.rgb : aurora_high.rgb, k2);
					float q2 = mix(a2, floor(a2 * 4.0 + dither) / 4.0, quant);
					col = mix(col, c2 * 1.15, clamp(q2, 0.0, 0.75));
				}
			}
		}
		// Sol: disco blando con corona y un halo ancho que tiñe la calima.
		float ang = acos(clamp(sd, -1.0, 1.0));
		float sun_up = smoothstep(-0.12, 0.02, sun.y);
		float halo = exp(-ang * 5.0) * 0.32 + exp(-ang * 16.0) * 0.45;
		halo = mix(halo, floor(halo * 6.0 + dither) / 6.0, quant);
		col = mix(col, sun_color.rgb * 1.2, clamp(halo, 0.0, 1.0) * sun_up);
		col = mix(col, sun_color.rgb * 2.4, smoothstep(SUN_RADIUS, SUN_RADIUS * 0.8, ang) * sun_up);

		// Nubes, de la más alta a la más cercana. El agujero de la columna las abre todas.
		float hd = dot(d, normalize(hole_dir));
		float hole = hole_size > 0.0 ? smoothstep(hole_size - 0.02, hole_size, hd) : 0.0;
		float ring = hole_size > 0.0 ? smoothstep(hole_size - 0.05, hole_size, hd) * (1.0 - hole) : 0.0;
		float open = 1.0 - hole;
		if (d.y > 0.02) {
			// Cirros: hebras peinadas por el viento, muy altas.
			vec2 q = d.xz / (d.y + 0.22);
			vec2 flow = vec2(time * 0.0006, 0.0);
			float bend = texture(cloud_noise, q * 0.05 + flow).r - 0.5;
			vec2 s = vec2(q.x * 0.06 + q.y * 0.03, q.y * 0.34 - q.x * 0.1) + bend * vec2(0.08, 0.28);
			float n = texture(cloud_noise, s + flow * 2.0).r * 0.65 + texture(cloud_noise, s * vec2(2.0, 3.3) + 0.4).r * 0.35;
			float patches = smoothstep(0.48, 0.72, texture(cloud_noise, q * 0.05 + 0.17 + flow).r);
			float a = smoothstep(0.44, 0.8, n) * patches * cirrus * smoothstep(0.05, 0.3, d.y) * open;
			a = mix(a, floor(a * 3.0 + dither) / 3.0, quant);
			vec3 cc = mix(cloud_shade.rgb, cloud_lit.rgb, 0.75) + cloud_rim.rgb * pow(max(dot(d, light_dir), 0.0), 8.0) * 0.4;
			col = mix(col, cc, a * 0.5);
		}
		vec4 far = cloud_layer(az, el, time * cloud_speed * 0.33, 0.0, 0.25, -0.035, 0.36, d, quant, dither);
		// Lejos, el aire se come el contraste (más cuanto más abajo).
		vec3 haze = mix(col, mix(horizon_color.rgb, glow_color.rgb, clamp(warm, 0.0, 1.0) * 0.6), 0.6);
		far.rgb = mix(far.rgb, haze, mix(0.62, 0.28, smoothstep(0.0, 0.3, el)));
		col = mix(col, far.rgb, far.a * open);
		vec4 mid = cloud_layer(az, el, 0.37 + time * cloud_speed, 0.25, 0.5, 0.06, 0.95, d, quant, dither);
		mid.rgb = mix(mid.rgb, haze, 0.12);
		col = mix(col, mid.rgb, mid.a * open);
		col = mix(col, hole_color.rgb * 1.3, ring * max(max(far.a, mid.a), 0.35) * 0.5);
		if (d.y < 0.0) {
			col = mix(col, horizon_color.rgb, smoothstep(0.0, -0.03, d.y));
		}
		COLOR = col;
	}
}
