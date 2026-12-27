shader_type spatial;
// El surco que deja el cañón en el campo: tierra al rojo que se enfría. Cada tramo guarda en UV2.x el
// momento (s) en que se quemó.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform float now = 0.0;
uniform vec4 hot : source_color = vec4(1.0, 0.72, 1.0, 1.0);
uniform vec4 warm : source_color = vec4(0.62, 0.2, 1.0, 1.0);

void fragment() {
	float age = max(now - UV2.x, 0.0);
	float across = abs(UV.x - 0.5) * 2.0;
	float n = hd_noise(vec3(UV.x * 5.0, UV.y * 0.9, 3.0));
	float crack = smoothstep(0.35, 0.7, hd_noise(vec3(UV.x * 9.0, UV.y * 1.7, 9.0)));
	float body = smoothstep(1.0, 0.55, across + (n - 0.5) * 0.7);
	float glow = exp(-age * 0.55) * (1.0 - across * 0.6);
	vec3 ember = mix(warm.rgb, hot.rgb, clamp(exp(-age * 1.6), 0.0, 1.0));
	ALBEDO = mix(vec3(0.06, 0.03, 0.09), ember * 1.7, clamp(glow * mix(1.0, crack, smoothstep(0.3, 2.0, age)), 0.0, 1.0));
	ALPHA = body * 0.92 * smoothstep(9.0, 5.0, age);
}
