shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Haz de luz que señala adónde ir (FirstNight): se deshace por los bordes y hacia arriba.

uniform vec3 tint : source_color = vec3(1.0, 0.82, 0.48);
uniform float power = 1.0;
uniform float tall = 20.0;

varying float v_up;

void vertex() {
	v_up = VERTEX.y / tall + 0.5;
}

void fragment() {
	float edge = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	float rise = 1.0 - smoothstep(0.0, 1.0, v_up);
	float bands = 0.85 + 0.15 * sin(v_up * 38.0 - TIME * 5.0);
	ALBEDO = tint * power;
	ALPHA = edge * rise * bands;
}
