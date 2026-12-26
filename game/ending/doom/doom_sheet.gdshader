shader_type spatial;
// La hoja del pergamino de DOOM: se desenrolla de arriba abajo, ondea y su tinta roja late.
render_mode unshaded, cull_disabled;

#include "res://ending/doom/doom_pull.gdshaderinc"

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
// 0 enrollado .. 1 abierto. `height`: alto de la hoja (m); la malla cuelga de y = 0.
uniform float unroll = 1.0;
uniform float height = 1.9;
uniform float clock = 0.0;

void vertex() {
	float v = min(UV.y, unroll);
	VERTEX.y = -v * height;
	VERTEX.z += sin(v * 5.0 + clock * 1.7) * 0.035 * v;
	VERTEX = doom_pull(VERTEX, MODEL_MATRIX);
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.5 || UV.y > unroll) {
		discard;
	}
	float red = smoothstep(0.25, 0.5, c.r - max(c.g, c.b) * 1.6);
	// Sin sombreado: de noche y con la luz roja encima no se leería.
	float rim = smoothstep(0.34, 0.5, abs(UV.x - 0.5));
	// El doble de claro: el color de la noche lo apaga.
	vec3 paper = c.rgb * 2.1 * mix(1.0, 0.62, rim) * (0.92 + 0.08 * sin(UV.y * 9.0 + clock * 1.7));
	ALBEDO = paper + vec3(1.0, 0.03, 0.03) * red * (0.9 + 0.8 * sin(clock * 3.2));
}
