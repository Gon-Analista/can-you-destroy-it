shader_type canvas_item;
// El golpe de la horda en la vista del mago: bordes rojos (más por el lado del que vino) y, aturdido,
// la imagen que se desdobla y unas estrellas dando vueltas. En cuadritos, como el resto del juego.

uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float red = 0.0;
uniform float dizzy = 0.0;
uniform float side = 0.0;

const vec3 BLOOD = vec3(0.86, 0.09, 0.13);
const vec3 STAR = vec3(1.0, 0.84, 0.42);

float star(vec2 p, float r) {
	float a = atan(p.x, p.y);
	float k = abs(fract(a / TAU * 5.0) - 0.5) * 2.0;
	return step(length(p), r * mix(0.42, 1.0, k));
}

void fragment() {
	vec2 px = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 grid = vec2(640.0, 640.0 * px.y / px.x);
	vec2 uv = (floor(SCREEN_UV * grid) + 0.5) / grid;
	vec2 c = uv * 2.0 - 1.0;
	vec3 col = texture(screen, SCREEN_UV).rgb;
	if (dizzy > 0.0) {
		vec2 off = vec2(sin(TIME * 3.1), cos(TIME * 2.3)) * 0.012 * dizzy;
		col = mix(col, texture(screen, SCREEN_UV + off).rgb, 0.5 * dizzy);
		col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))), 0.45 * dizzy);
		col *= 1.0 - 0.45 * dizzy * smoothstep(0.55, 1.3, length(c));
		// Cinco estrellas en corro, por arriba.
		for (int i = 0; i < 5; i++) {
			float a = TIME * 3.4 + TAU * float(i) / 5.0;
			vec2 at = vec2(cos(a) * 0.34, -0.56 + sin(a) * 0.09);
			vec2 p = (c - at) * vec2(grid.x / grid.y, 1.0);
			float s = star(p, (0.05 + 0.016 * sin(a)) * dizzy);
			col = mix(col, STAR, s);
		}
	}
	float edge = smoothstep(0.45, 1.25, length(c * vec2(0.92, 1.0)));
	float from = 0.7 + 0.6 * clamp(side * c.x, -1.0, 1.0);
	float k = floor(clamp(edge * from * red, 0.0, 1.0) * 8.0) / 8.0;
	COLOR = vec4(mix(col, BLOOD, k * 0.8), 1.0);
}
