shader_type spatial;
// Lo que rompe el escudo: el icono del elemento, siempre de cara, con un aro de tramos que se apagan
// con cada golpe acertado.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform sampler2DArray icons : source_color, filter_linear_mipmap, repeat_disable;

instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float layer = 0.0;
instance uniform float hits = 3.0;
instance uniform float hits_left = 3.0;
// Salta cuando rebota un golpe de otro elemento (1 -> 0).
instance uniform float shout = 0.0;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz) * (1.0 + 0.55 * shout);
	float far = length((VIEW_MATRIX * vec4(at, 1.0)).xyz);
	s *= clamp(far / 20.0, 0.75, 2.4);
	vec4 v = VIEW_MATRIX * vec4(at, 1.0);
	v.xy += VERTEX.xy * s + vec2(sin(TIME * 60.0) * 0.08 * shout * s, 0.0);
	// Un poco hacia la cámara: que no lo tape su propio escudo.
	v.xyz *= 0.97;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.x, -p.y) / TAU + 0.5;
	vec4 col = vec4(0.05, 0.03, 0.09, smoothstep(0.98, 0.94, r) * 0.9);
	// Aro por tramos: uno por golpe.
	float n = max(hits, 1.0);
	float k = a * n;
	float gap = smoothstep(0.0, 0.09, min(fract(k), 1.0 - fract(k)) / max(1.0, n * 0.25));
	float lit = step(floor(k) + 0.01, hits_left);
	float band = smoothstep(0.7, 0.74, r) * smoothstep(0.93, 0.89, r) * gap;
	vec3 on = mix(tint.rgb, vec3(1.0), 0.25 + 0.4 * shout);
	col.rgb = mix(col.rgb, lit > 0.5 ? on : vec3(0.2, 0.15, 0.28), band);
	vec2 uv = p / 1.3 * 0.5 + 0.5;
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		vec4 icon = texture(icons, vec3(uv, layer));
		col.rgb = mix(col.rgb, icon.rgb, icon.a);
	}
	ALBEDO = col.rgb;
	ALPHA = col.a;
}
