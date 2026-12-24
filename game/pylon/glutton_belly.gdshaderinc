// El maná que lleva el Tragón en la panza: lo comparten el fondo (glutton_belly_inside) y la
// gelatina de delante (glutton_belly_shell). La malla es una esfera de radio 1.
// Altura del líquido: -1 (vacía) a 1 (llena).
uniform float level = -0.6;
// Agitación (sube al tragar y se calma).
uniform float slosh = 0.0;
uniform vec4 c_surface : source_color = vec4(0.79, 0.96, 1.0, 1.0);
uniform vec4 c_top : source_color = vec4(1.0, 0.48, 0.85, 1.0);
uniform vec4 c_mid : source_color = vec4(0.62, 0.36, 0.95, 1.0);
uniform vec4 c_deep : source_color = vec4(0.27, 0.16, 0.55, 1.0);
global uniform vec4 world_tint;

// Cuánto queda por debajo de la superficie (negativo: por encima).
float belly_depth(vec3 p) {
	float w = sin(p.x * 5.0 + TIME * 3.0) * 0.022 + sin(p.z * 7.0 - TIME * 2.2 + p.x * 3.0) * 0.016;
	return level + w * (1.0 + slosh * 5.0) + p.x * sin(TIME * 7.0) * slosh * 0.16 - p.y;
}

// Burbujas que suben (0 o 1).
float belly_bubbles(vec3 p) {
	vec2 q = vec2(atan(p.x, -p.z) * 7.0, p.y * 6.0 - TIME * 1.3);
	vec2 id = floor(q);
	float h = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5453);
	vec2 f = fract(q) - 0.5 - vec2(sin(TIME * 2.0 + h * 40.0) * 0.18, 0.0);
	return step(0.78, h) * step(length(f), 0.1 + 0.16 * fract(h * 17.0));
}
