shader_type canvas_item;
// La luz del valle mientras dura un Arte: lo multiplica por un color oscuro, más hacia los bordes. La
// magia va en otra capa y no se oscurece: el hechizo es la única luz de la escena.
render_mode blend_mul;

uniform vec3 tint : source_color = vec3(0.3, 0.2, 0.5);
uniform float amount = 0.0;

void fragment() {
	float r = length((UV - 0.5) * vec2(1.25, 1.0));
	float k = amount * mix(0.72, 1.0, smoothstep(0.15, 0.75, r));
	COLOR = vec4(mix(vec3(1.0), tint, k), 1.0);
}
