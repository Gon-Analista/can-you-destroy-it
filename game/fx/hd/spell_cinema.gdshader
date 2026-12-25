shader_type canvas_item;
// Toma de cine de los hechizos grandes (`SpellCinema`), una sola pasada a pantalla completa
// sobre el valle, la magia y las manos (debajo del HUD):
// - Foco de carga: el mundo se oscurece y apaga hacia los bordes mientras cargas un combinado;
//   lo que brilla (el hechizo) no se apaga.
// - Rayos de luz ("god rays") que salen del orbe que cargas o del punto de impacto.
// - Onda de choque que deforma la imagen al estallar.
// - Fotograma de impacto: una ráfaga de fotogramas a tinta como los golpes de anime: destello al
//   rojo blanco, tinta sobre papel con manchas negras, líneas de velocidad y círculo de runas, y el
//   invertido; la imagen da un zoom de golpe y tiembla. En la Apoteosis (nivel 12), más
//   fotogramas (uno del color del hechizo) y rayos prismáticos.
// - Tinte del color del hechizo que se apaga tras el golpe.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

// Silueta de las manos (HandsMask): los rayos y el oscurecido les pasan por detrás.
global uniform sampler2D hands_mask : filter_nearest;
global uniform vec2 world_view_shift;
// 1 con las manos a la vista; 0 si no se dibujan (la silueta se queda en su último fotograma).
uniform float hands_shown = 0.0;
// Lo que les queda a las manos de la luz de los rayos y del oscurecido de la carga.
const float HAND_RAYS = 0.12;
const float HAND_FOCUS = 0.1;
// Rayos prismáticos: cuánto color de arco iris llevan y su fuerza respecto a los normales.
const float PRISM_TINT = 0.5;
const float PRISM_LIGHT = 0.4;

uniform float focus = 0.0;
uniform vec2 focus_center = vec2(0.5, 0.75);

uniform float rays = 0.0;
uniform vec2 rays_center = vec2(0.5, 0.5);
uniform vec4 rays_color : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float rays_spin = 0.0;
// Largo de los rayos (en alturas de pantalla).
uniform float rays_length = 0.6;

uniform vec2 shock_center = vec2(0.5, 0.5);
uniform float shock_radius = 0.0;
uniform float shock_strength = 0.0;

// 0 = sin fotograma de tinta; 1 = tinta sobre papel; -1 = invertido; 2 = destello (papel al rojo
// blanco del color del hechizo); 3 = papel del color del hechizo (Apoteosis).
uniform float ink = 0.0;
uniform vec4 ink_hot : source_color = vec4(1.0, 0.8, 0.5, 1.0);
// Líneas de velocidad (0..1) hacia el centro del golpe en los fotogramas de tinta.
uniform float speed_lines = 0.0;
// Zoom de golpe hacia el centro del golpe (0 = nada; 0.06 = 6 %) y temblor de la imagen (uv).
uniform float punch = 0.0;
uniform vec2 jitter = vec2(0.0);
// Aberración cromática del golpe (separación de canales, en fracción de pantalla).
uniform float chroma = 0.0;
// Rayos prismáticos (Apoteosis): el color de cada rayo gira por el arco iris.
uniform float prism = 0.0;
uniform vec4 ink_paper : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform vec4 ink_dark : source_color = vec4(0.08, 0.05, 0.12, 1.0);
uniform vec2 ring_center = vec2(0.5, 0.5);
uniform float ring_radius = 0.3;
uniform float ring_seed = 0.0;

uniform vec4 wash_color : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform float wash = 0.0;

float hash11(float n) {
	return fract(sin(n * 127.1 + ring_seed * 3.7) * 43758.5453);
}

vec3 hue_rgb(float h) {
	vec3 k = clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return k * k * (3.0 - 2.0 * k);
}

// Líneas de velocidad de manga: cuñas finas que apuntan al centro, desde fuera del círculo.
float speed_field(vec2 d) {
	float r = length(d);
	float a = atan(d.y, d.x) / 6.2831853 + 0.5;
	float cells = 150.0;
	float cell = floor(a * cells);
	float h = hash11(cell + 7.0);
	float h2 = hash11(cell + 91.0);
	float start = ring_radius * (1.05 + 0.9 * h2);
	float u = abs(fract(a * cells) - 0.5) * 2.0;
	// La cuña se ensancha hacia fuera (punta hacia el golpe).
	float w = clamp((r - start) / 0.5, 0.0, 1.0) * (0.35 + 0.6 * h);
	float line = step(u, w) * step(start, r) * step(0.42, h);
	return line;
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// Rayos: ruido sobre el ángulo (dos capas que giran al revés), largos y finos.
float ray_field(vec2 d, float spin) {
	float r = length(d);
	float a = atan(d.y, d.x) / 6.2831853 + 0.5;
	float n1 = sin(a * 6.2831853 * 13.0 + spin) * 0.5 + 0.5;
	float n2 = sin(a * 6.2831853 * 29.0 - spin * 1.7 + 1.3) * 0.5 + 0.5;
	float n3 = sin(a * 6.2831853 * 7.0 + spin * 0.6 + 4.1) * 0.5 + 0.5;
	float beam = pow(n1, 6.0) * 0.7 + pow(n2, 10.0) * 0.6 + pow(n3, 4.0) * 0.35;
	float len = rays_length * (0.75 + 0.5 * n3);
	float fall = exp(-r / max(len, 0.01) * 2.2);
	float hole = smoothstep(0.0, 0.035, r);
	float core = exp(-r * r / 0.004) * 0.9;
	return beam * fall * hole + core;
}

// Círculo de runas a tinta: dos aros, marcas y glifos de trazos por celdas.
float rune_ring(vec2 d) {
	float r = length(d);
	float R = ring_radius;
	float px = 0.0025;
	float ring_out = 1.0 - smoothstep(px, px * 2.2, abs(r - R));
	float ring_in = 1.0 - smoothstep(px * 0.6, px * 1.6, abs(r - R * 0.8));
	float ring_core = 1.0 - smoothstep(px * 0.5, px * 1.4, abs(r - R * 0.42));
	float a = atan(d.y, d.x) / 6.2831853 + 0.5;
	float cells = 28.0;
	float cell = floor(a * cells);
	float u = fract(a * cells);
	float v = (r - R * 0.83) / (R * 0.14);
	float glyph = 0.0;
	if (v > 0.0 && v < 1.0 && u > 0.18 && u < 0.82) {
		float h = hash11(cell);
		float uu = (u - 0.18) / 0.64;
		float w = 0.11;
		// Asta vertical siempre; ramas en diagonal según el azar de la celda.
		glyph = 1.0 - smoothstep(w * 0.6, w, abs(uu - 0.5));
		if (h > 0.25) {
			glyph = max(glyph, 1.0 - smoothstep(w * 0.6, w, abs(uu - 0.5 - (v - 0.5) * 0.9)));
		}
		if (h > 0.6) {
			glyph = max(glyph, 1.0 - smoothstep(w * 0.6, w, abs(uu - 0.5 + (v - 0.3) * 0.9)) * step(v, 0.6));
		}
		if (fract(h * 7.0) > 0.5) {
			glyph = max(glyph, (1.0 - smoothstep(0.05, 0.09, abs(v - 0.15))) * step(abs(uu - 0.5), 0.35));
		}
	}
	// Rayitas hacia el centro entre el aro interior y el núcleo.
	float spokes_a = fract(a * 56.0);
	float spokes = (1.0 - smoothstep(0.02, 0.06, abs(spokes_a - 0.5))) * step(R * 0.45, r) * step(r, R * 0.78);
	spokes *= step(0.55, hash11(floor(a * 56.0) + 31.0));
	return max(max(ring_out, ring_in), max(max(glyph, ring_core), spokes * 0.9));
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	float aspect = px.y / px.x;
	vec2 asp = vec2(aspect, 1.0);
	vec2 uv = SCREEN_UV;
	if (punch > 0.0) {
		uv = ring_center + (uv - ring_center) / (1.0 + punch);
	}
	uv += jitter;

	// Onda de choque: un anillo que empuja la imagen hacia fuera.
	if (shock_strength > 0.0) {
		vec2 d = (uv - shock_center) * asp;
		float r = length(d);
		float w = 0.035 + shock_radius * 0.08;
		float ringk = exp(-pow((r - shock_radius) / w, 2.0));
		uv -= (r > 0.0001 ? d / r : vec2(0.0)) / asp * ringk * shock_strength * 0.055;
	}
	vec3 col = textureLod(screen_tex, uv, 0.0).rgb;
	// Aberración cromática desde el golpe: el rojo hacia fuera y el azul hacia dentro.
	if (chroma > 0.0) {
		vec2 dir = uv - shock_center;
		float far = clamp(length(dir * asp) * 1.6, 0.0, 1.0);
		vec2 o = normalize(dir + vec2(1e-5)) * chroma * far;
		col.r = textureLod(screen_tex, uv + o, 0.0).r;
		col.b = textureLod(screen_tex, uv - o, 0.0).b;
	}
	float l = luma(col);
	// El umbral deja fuera los aros y chispas de carga, que van en el mismo visor a medio alfa.
	float hand = hands_shown > 0.5
		? smoothstep(0.78, 0.95, texture(hands_mask, uv - world_view_shift).a) : 0.0;

	// Foco de la carga: oscurece y apaga el mundo, menos el centro del hechizo y lo que brilla.
	if (focus > 0.0) {
		float rf = length((uv - focus_center) * asp);
		float edge = smoothstep(0.08, 0.95, rf);
		float bright = smoothstep(0.78, 0.98, l);
		float k = focus * (1.0 - bright) * mix(1.0, HAND_FOCUS, hand);
		vec3 cool = vec3(l) * vec3(0.78, 0.8, 1.0);
		col = mix(col, cool, k * 0.5);
		col *= 1.0 - k * (0.22 + 0.48 * edge);
	}

	// Rayos de luz.
	if (rays > 0.0) {
		vec2 d = (uv - rays_center) * asp;
		float f = ray_field(d, rays_spin);
		vec3 rc = rays_color.rgb;
		if (prism > 0.0) {
			float ang = atan(d.y, d.x) / 6.2831853;
			rc = mix(rc, hue_rgb(ang * 3.0 + rays_spin * 0.12) * 1.2 + 0.15, prism * PRISM_TINT);
		}
		vec3 light = rc * f * rays * mix(1.0, PRISM_LIGHT, prism) * mix(1.0, HAND_RAYS, hand);
		// Suma de luz con hombro suave: nunca quema todo a blanco.
		col = 1.0 - (1.0 - col) * exp(-light * 1.4);
	}

	// Tinte del hechizo tras el golpe.
	if (wash > 0.0) {
		col = mix(col, col * wash_color.rgb * 1.3 + wash_color.rgb * 0.18, wash);
	}

	// Fotograma de tinta: contornos gruesos, sombras macizas, círculo de runas, raya y líneas de
	// velocidad. Cada fase pinta papel y tinta de una forma.
	if (abs(ink) > 0.0) {
		vec2 o = px * 2.0;
		float lx = luma(textureLod(screen_tex, uv + vec2(o.x, 0.0), 0.0).rgb)
			- luma(textureLod(screen_tex, uv - vec2(o.x, 0.0), 0.0).rgb);
		float ly = luma(textureLod(screen_tex, uv + vec2(0.0, o.y), 0.0).rgb)
			- luma(textureLod(screen_tex, uv - vec2(0.0, o.y), 0.0).rgb);
		float edge = smoothstep(0.05, 0.11, length(vec2(lx, ly)));
		// Sombras macizas: lo oscuro se llena de tinta (los impact frames de anime son manchas).
		float dark = 1.0 - smoothstep(0.2, 0.26, l);
		vec2 dr = (uv - ring_center) * asp;
		float runes = rune_ring(dr);
		// Raya horizontal que corta la pantalla por el centro del círculo.
		float slash = (1.0 - smoothstep(px.y * 1.2, px.y * 3.0, abs(uv.y - ring_center.y)))
			* smoothstep(0.0, ring_radius * 0.15, abs(dr.x));
		float lines = speed_field(dr) * speed_lines;
		float inked = clamp(max(max(edge, dark), max(max(runes, slash), lines)), 0.0, 1.0);
		vec3 paper = ink_paper.rgb;
		vec3 dark_c = ink_dark.rgb;
		vec3 a = paper;
		vec3 b = dark_c;
		if (ink > 2.5) {
			// Papel del color del hechizo, tinta negra.
			a = ink_hot.rgb * 1.1;
			b = vec3(0.02, 0.01, 0.03);
		} else if (ink > 1.5) {
			// Destello: casi blanco con un velo del color del hechizo; la tinta, del color.
			float rr = length(dr);
			a = mix(vec3(1.0), ink_hot.rgb * 1.4, smoothstep(0.0, 0.9, rr) * 0.55);
			b = mix(ink_hot.rgb, dark_c, 0.55);
			inked *= 0.8;
		} else if (ink < 0.0) {
			a = dark_c;
			b = paper;
		}
		col = mix(a, b, inked);
	}
	COLOR = vec4(col, 1.0);
}
