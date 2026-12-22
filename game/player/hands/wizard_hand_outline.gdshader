shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// Contorno de las manos 3D: la malla un poco engordada, vista por dentro, con grosor constante en
// pantalla.

uniform vec4 line_color : source_color = vec4(0.17, 0.05, 0.09, 1.0);
// Grosor en fracción del alto de la imagen.
uniform float width = 0.0026;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float grow = width * clip.w * 2.0 / abs(PROJECTION_MATRIX[1][1]);
	VERTEX += NORMAL * grow;
}

void fragment() {
	ALBEDO = line_color.rgb;
}
