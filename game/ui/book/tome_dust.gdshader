shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled;
// Mota dorada cuadrada que sale de las páginas del Libro de Hechizos y se apaga.

uniform vec3 color : source_color = vec3(1.0, 0.82, 0.4);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float age = INSTANCE_CUSTOM.y;
	VERTEX *= smoothstep(0.0, 0.2, age) * (1.0 - age);
}

void fragment() {
	ALBEDO = color * 1.6;
}
