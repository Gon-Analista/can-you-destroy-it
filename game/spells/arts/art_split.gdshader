shader_type canvas_item;
// La pantalla partida del Corte Dimensional: cada corte es una recta que separa la imagen en dos
// mitades desplazadas en sentidos contrarios; entre ellas, una línea finísima de luz.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;

const int MAX_LINES = 10;
// Un punto (xy) y la dirección (zw) de cada corte, con la x ya multiplicada por `aspect`.
uniform vec4 lines[MAX_LINES];
uniform int count = 0;
uniform float aspect = 1.7778;
// Lo que se separan las mitades y lo ancha que es la rendija (en altos de pantalla).
uniform float slide = 0.0;
uniform float gap = 0.0;
uniform float ink = 0.0;
uniform vec3 color : source_color = vec3(0.7, 0.4, 1.0);

void fragment() {
	vec2 p = SCREEN_UV * vec2(aspect, 1.0);
	vec2 push = vec2(0.0);
	float near = 10.0;
	for (int i = 0; i < count; i++) {
		vec2 d = lines[i].zw;
		float s = (p.x - lines[i].x) * d.y - (p.y - lines[i].y) * d.x;
		push += d * sign(s) * slide * (i % 2 == 0 ? 1.0 : -0.7);
		near = min(near, abs(s));
	}
	vec2 uv = clamp((p + push) / vec2(aspect, 1.0), vec2(0.0), vec2(1.0));
	vec3 c = textureLod(screen_tex, uv, 0.0).rgb;
	// Un instante sin color: tinta violeta y luz.
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, mix(color * 0.1, vec3(1.0, 0.97, 1.0), smoothstep(0.25, 0.7, l)), ink);
	float hole = 1.0 - smoothstep(gap * 0.75, gap, near);
	float edge = exp(-pow((near - gap) / 0.0016, 2.0)) * step(0.0001, gap);
	c = mix(c, color * 0.05, hole);
	c += (vec3(1.0, 0.92, 1.0) * edge + color * exp(-near / 0.007) * 0.45 * step(0.0001, gap));
	COLOR = vec4(c, 1.0);
}
