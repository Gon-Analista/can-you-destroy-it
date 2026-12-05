shader_type canvas_item;
// Toma de cine de los hechizos grandes (`SpellCinema`), una sola pasada a pantalla completa
// sobre el valle, la magia y las manos (debajo del HUD):
// - Foco de carga: el mundo se oscurece y apaga hacia los bordes mientras cargas un combinado;
//   lo que brilla (el hechizo) no se apaga.
// - Rayos de luz ("god rays") que salen del orbe que cargas o del punto de impacto.
// - Onda de choque que deforma la imagen al estallar.
// - Fotograma de impacto: uno o dos fotogramas a tinta (papel claro, tinta oscura, contornos y un
//   círculo de runas), como los golpes de anime; el segundo, invertido.
// - Tinte del color del hechizo que se apaga tras el golpe.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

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

// 0 = sin fotograma de tinta; 1 = tinta sobre papel; -1 = invertido.
uniform float ink = 0.0;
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

	// Onda de choque: un anillo que empuja la imagen hacia fuera.
	if (shock_strength > 0.0) {
		vec2 d = (uv - shock_center) * asp;
		float r = length(d);
		float w = 0.035 + shock_radius * 0.08;
		float ringk = exp(-pow((r - shock_radius) / w, 2.0));
		uv -= (r > 0.0001 ? d / r : vec2(0.0)) / asp * ringk * shock_strength * 0.035;
	}
	vec3 col = textureLod(screen_tex, uv, 0.0).rgb;
	float l = luma(col);

	// Foco de la carga: oscurece y apaga el mundo, menos el centro del hechizo y lo que brilla.
	if (focus > 0.0) {
		float rf = length((uv - focus_center) * asp);
		float edge = smoothstep(0.08, 0.95, rf);
		float bright = smoothstep(0.78, 0.98, l);
		float k = focus * (1.0 - bright);
		vec3 cool = vec3(l) * vec3(0.78, 0.8, 1.0);
		col = mix(col, cool, k * 0.5);
		col *= 1.0 - k * (0.22 + 0.48 * edge);
	}

	// Rayos de luz.
	if (rays > 0.0) {
		vec2 d = (uv - rays_center) * asp;
		float f = ray_field(d, rays_spin);
		vec3 light = rays_color.rgb * f * rays;
		// Suma de luz con hombro suave: nunca quema todo a blanco.
		col = 1.0 - (1.0 - col) * exp(-light * 1.4);
	}

	// Tinte del hechizo tras el golpe.
	if (wash > 0.0) {
		col = mix(col, col * wash_color.rgb * 1.3 + wash_color.rgb * 0.18, wash);
	}

	// Fotograma de tinta.
	if (abs(ink) > 0.0) {
		vec2 o = px * 1.5;
		float lx = luma(textureLod(screen_tex, uv + vec2(o.x, 0.0), 0.0).rgb)
			- luma(textureLod(screen_tex, uv - vec2(o.x, 0.0), 0.0).rgb);
		float ly = luma(textureLod(screen_tex, uv + vec2(0.0, o.y), 0.0).rgb)
			- luma(textureLod(screen_tex, uv - vec2(0.0, o.y), 0.0).rgb);
		float edge = smoothstep(0.08, 0.16, length(vec2(lx, ly)));
		float dark = 1.0 - smoothstep(0.07, 0.11, l);
		vec2 dr = (uv - ring_center) * asp;
		float runes = rune_ring(dr);
		// Raya horizontal que corta la pantalla por el centro del círculo.
		float slash = (1.0 - smoothstep(px.y * 0.8, px.y * 2.2, abs(uv.y - ring_center.y)))
			* smoothstep(0.0, ring_radius * 0.15, abs(dr.x));
		float inked = clamp(max(max(edge, dark), max(runes, slash)), 0.0, 1.0);
		vec3 a = ink > 0.0 ? ink_paper.rgb : ink_dark.rgb;
		vec3 b = ink > 0.0 ? ink_dark.rgb : ink_paper.rgb;
		col = mix(col, mix(a, b, inked), abs(ink));
	}
	COLOR = vec4(col, 1.0);
}
