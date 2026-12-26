shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled, ambient_light_disabled;
// Lo macizo del Libro de Hechizos: las tapas (con su dibujo, BookCover) y el canto de las hojas.

uniform sampler2D art : source_color, filter_linear, hint_default_white;
uniform vec3 color : source_color = vec3(1.0);
// Rayas de las hojas apiladas en el canto (UV.y va de la tapa a la primera hoja).
uniform float sheets = 0.0;
uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	vec3 col = texture(art, UV).rgb * color;
	if (sheets > 0.0) {
		float line = fract(UV.y * sheets);
		col *= mix(0.72, 1.0, step(0.35, line)) * mix(0.7, 1.0, UV.y);
	}
	ALBEDO = col * tint;
	EMISSION = ALBEDO * 0.45;
}

void light() {
	float lit = smoothstep(0.0, 0.5, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += lit * LIGHT_COLOR * 0.2;
}
