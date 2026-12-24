shader_type spatial;
// Las miles de estrellas del fondo (MultiMesh de SkyDome): cada una mira a la cámara y titila.
// COLOR.a = tamaño relativo; INSTANCE_CUSTOM.x = fase, .y = 1 si lleva rayos.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

varying flat vec2 data;

void vertex() {
	data = INSTANCE_CUSTOM.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float tw = 0.7 + 0.3 * sin(TIME * (0.8 + data.x * 2.6) + data.x * 60.0);
	float c = exp(-r * r * 26.0) * 1.5 + exp(-r * 6.0) * 0.25;
	vec2 a = abs(p);
	c += data.y * (exp(-a.x * 40.0) * exp(-a.y * 5.0) + exp(-a.y * 40.0) * exp(-a.x * 5.0)) * 0.8;
	ALBEDO = COLOR.rgb * c * tw * smoothstep(1.0, 0.6, r);
	ALPHA = 1.0;
}
