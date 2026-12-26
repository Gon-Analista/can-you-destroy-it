shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled, ambient_light_disabled;
// Una hoja del Libro de Hechizos (TomeShape.sheet). Por delante lleva una página y por detrás otra,
// escritas en texturas 2D (BookPage). La luz sólo la tiñe: siempre se tiene que poder leer.

uniform sampler2D front_tex : source_color, filter_linear, hint_default_white;
uniform sampler2D back_tex : source_color, filter_linear, hint_default_white;
// Luz del momento del día y cuánto alumbra la propia magia del libro.
uniform vec3 tint : source_color = vec3(1.0);

varying float v_fold;

void vertex() {
	v_fold = UV2.x;
}

// Cuatro muestras por píxel: la letra pixel art se reduce sin dientes.
vec3 page(sampler2D tex, vec2 uv) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec3 sum = textureLod(tex, uv + dx * 0.125 + dy * 0.375, 0.0).rgb;
	sum += textureLod(tex, uv - dx * 0.125 - dy * 0.375, 0.0).rgb;
	sum += textureLod(tex, uv + dx * 0.375 - dy * 0.125, 0.0).rgb;
	sum += textureLod(tex, uv - dx * 0.375 + dy * 0.125, 0.0).rgb;
	return sum * 0.25;
}

void fragment() {
	vec3 col;
	if (FRONT_FACING) {
		col = page(front_tex, UV);
	} else {
		col = page(back_tex, vec2(1.0 - UV.x, UV.y));
	}
	// El pliegue del lomo queda en sombra.
	col *= mix(0.45, 1.0, smoothstep(0.0, 0.1, v_fold));
	ALBEDO = col * tint;
	EMISSION = ALBEDO * 0.62;
}

void light() {
	float lit = smoothstep(-0.1, 0.75, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR * 0.13;
}
