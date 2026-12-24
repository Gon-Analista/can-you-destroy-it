shader_type canvas_item;
// El tiempo parado de las Artes: una onda sale del centro de la pantalla y todo lo que barre pierde el
// color y se queda en frío; al soltar, el color vuelve por la misma onda. Sólo cubre el valle (la
// magia y las manos van en capas aparte y siguen vivas).
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(0.6, 0.4, 1.0);
// 0..1: radio de la onda (1 = toda la pantalla) y cuánto se apaga el color dentro.
uniform float wave = 0.0;
uniform float strength = 1.0;
uniform float edge = 1.0;
uniform float aspect = 1.7778;

void fragment() {
	vec2 p = (SCREEN_UV - 0.5) * vec2(aspect, 1.0);
	float r = length(p);
	float front = wave * 1.25;
	float inside = smoothstep(front, front - 0.06, r);
	float rim = exp(-pow((r - front) / 0.035, 2.0)) * edge * step(0.001, wave);
	// La onda empuja la imagen al pasar.
	vec2 push = normalize(p + vec2(0.0001)) * rim * 0.03 / vec2(aspect, 1.0);
	vec3 c = textureLod(screen_tex, SCREEN_UV - push, 0.0).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// Gris frío con las sombras hacia el color del Arte y algo más de contraste.
	float k = smoothstep(0.02, 0.95, l);
	vec3 cold = mix(tint * 0.16, vec3(0.78, 0.82, 0.95), k) * (1.0 - 0.25 * smoothstep(0.3, 1.0, r));
	c = mix(c, cold, inside * strength * 0.9);
	c += tint * rim * 0.9;
	COLOR = vec4(c, 1.0);
}
