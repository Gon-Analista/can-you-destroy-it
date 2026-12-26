shader_type spatial;
// Barra de vida de un bicho de la horda: siempre de cara, con la armadura encima.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

instance uniform float hp = 1.0;
instance uniform float armor = 0.0;
instance uniform float lag = 1.0;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 s = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	// De lejos crece un poco: que se lea.
	float far = length((VIEW_MATRIX * vec4(at, 1.0)).xyz);
	s *= clamp(far / 22.0, 0.8, 2.0);
	vec4 v = VIEW_MATRIX * vec4(at, 1.0);
	v.xy += VERTEX.xy * s;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = UV;
	vec3 c = vec3(0.05, 0.03, 0.09);
	vec2 q = (p - vec2(0.03, 0.18)) / vec2(0.94, 0.64);
	if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
		vec3 good = mix(vec3(0.95, 0.12, 0.13), vec3(0.42, 0.85, 0.2), smoothstep(0.2, 0.7, hp));
		c = q.x < hp ? good * (q.y < 0.4 ? 1.25 : 0.85) : (q.x < lag ? vec3(1.0, 0.85, 0.6) : vec3(0.16, 0.1, 0.2));
		if (q.x < armor) {
			c = q.y < 0.5 ? vec3(0.82, 0.86, 0.95) : vec3(0.45, 0.5, 0.62);
		}
	}
	ALBEDO = pow(c, vec3(2.2));
}
