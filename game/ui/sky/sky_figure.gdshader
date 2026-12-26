shader_type spatial;
// La figura de la constelación (tools/sky_art.py): un grabado de luz que se enciende con cada
// estrella inscrita. R = trazo, G = cuerpo (y destellos por encima de 0,85), B = polvo de estrellas.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

uniform sampler2D art : filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
// 0..1: parte inscrita (enciende la figura de abajo arriba).
uniform float done = 0.0;
uniform float dim = 1.0;
// 1 -> 0: latido al inscribir.
uniform float beat = 0.0;

void fragment() {
	vec3 t = texture(art, UV).rgb;
	// La luz sube por la figura como el maná por el Pilón.
	float rise = smoothstep(0.10, -0.06, (1.0 - UV.y) - done * 1.08);
	rise = mix(rise, 1.0, step(0.999, done));
	float edge = exp(-abs((1.0 - UV.y) - done * 1.08) * 26.0) * step(0.004, done) * step(done, 0.999);
	float breathe = 0.93 + 0.07 * sin(TIME * 0.8 + UV.y * 5.0);
	float sweep = exp(-pow((UV.y - (1.25 - (1.0 - beat) * 1.5)) * 7.0, 2.0)) * step(0.001, beat);
	float stroke = t.r * mix(0.40, 0.84, rise) + t.r * edge * 0.6 + t.r * sweep * 1.4;
	float body = t.g * mix(0.17, 0.36, rise) + t.g * sweep * 0.6;
	float glint = smoothstep(0.82, 1.0, t.g) * mix(0.55, 1.0, rise);
	float tw = 0.5 + 0.5 * sin(TIME * 2.0 + UV.x * 190.0 + UV.y * 130.0);
	vec3 pale = mix(tint.rgb, vec3(1.0), 0.45);
	vec3 c = pale * stroke + tint.rgb * body + pale * glint + vec3(1.0) * t.b * tw * mix(0.35, 0.95, rise);
	ALBEDO = c * breathe * dim;
	ALPHA = 1.0;
}
