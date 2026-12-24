shader_type canvas_item;
// La noche cae sobre el valle: el cielo del Grimorio entra de arriba abajo, con el borde hecho de
// jirones y polvo de luz.
uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear;

void fragment() {
	vec3 sky = texture(TEXTURE, UV).rgb;
	float n = texture(noise, UV * vec2(1.3, 0.7)).r - 0.5;
	float front = open * 1.9 - 0.45;
	float k = front - UV.y + n * 0.7;
	// Abierto del todo tapa siempre (abajo, el ruido dejaba ver las manos).
	float a = max(smoothstep(0.0, 0.42, k), smoothstep(0.8, 1.0, open));
	float rim = exp(-abs(k - 0.06) * 16.0) * (1.0 - smoothstep(0.75, 1.0, open));
	COLOR = vec4(sky + vec3(0.45, 0.55, 1.0) * rim * 0.45, clamp(a + rim * 0.35, 0.0, 1.0));
}
