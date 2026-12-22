// Brillo de los modelos de Blender: UV.y dice cuánto reluce cada pieza (oro, hierro, vidrio...).
// Con `gloss_map` = 0 (de serie) no hace nada: las mallas que no son de Blender usan UV para otra cosa.
uniform float gloss_map = 0.0;

varying float v_gloss;

// Reflejo pintado: franja clara donde la pieza refleja el cielo y oscura donde refleja el suelo.
vec3 gloss_tint(vec3 c, vec3 n, vec3 view, mat4 inv_view, float amount) {
	float g = amount * gloss_map;
	if (g < 0.02) {
		return c;
	}
	float up = (inv_view * vec4(reflect(-view, n), 0.0)).y;
	float band = smoothstep(-0.15, 0.25, up) - 0.55 * smoothstep(0.35, 0.8, up);
	return c * mix(1.0, 0.72 + 0.75 * band, g) + vec3(0.05) * band * g;
}

float gloss_light(vec3 n, vec3 l, vec3 v, float g) {
	if (g < 0.02) {
		return 0.0;
	}
	float ndh = clamp(dot(n, normalize(l + v)), 0.0, 1.0);
	return pow(ndh, mix(16.0, 70.0, g)) * g * 0.55 * step(0.0, dot(n, l));
}
