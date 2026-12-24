shader_type spatial;
// Fondo del cielo del Grimorio: la panorámica de tools/sky_art.py en una esfera, que se mueve muy
// despacio (dos copias deformadas que se funden) para que la nebulosa parezca viva.
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_front, fog_disabled;

uniform sampler2D panorama : filter_linear_mipmap, repeat_enable, source_color;
uniform float brightness = 1.0;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

vec3 sky(vec3 d) {
	float u = -atan(d.x, d.z) / 6.2831853;
	float v = 0.5 - asin(clamp(d.y, -1.0, 1.0)) / 3.14159265;
	// Mipmap fijo: en la costura del ángulo la derivada salta y dejaba una raya.
	return textureLod(panorama, vec2(u, v), 0.0).rgb;
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 w = vec3(sin(d.y * 7.0 + d.z * 5.0), sin(d.z * 6.0 + d.x * 7.0), sin(d.x * 8.0 + d.y * 5.0));
	float t = TIME / 24.0;
	float a = fract(t);
	float b = fract(t + 0.5);
	vec3 c = mix(
		sky(normalize(d + w * (b - 0.5) * 0.05)),
		sky(normalize(d + w * (a - 0.5) * 0.05)),
		1.0 - abs(a * 2.0 - 1.0));
	ALBEDO = c * brightness;
}
