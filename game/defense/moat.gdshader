shader_type spatial;
// El agua del foso: opaca y pintada (nada de refracción), con vetas que corren alrededor del
// castillo, espuma en las orillas y destellos de luna. UV.x cruza el foso; UV.y lo recorre en m.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec3 deep : source_color = vec3(0.07, 0.22, 0.52);
uniform vec3 shallow : source_color = vec3(0.16, 0.55, 0.78);
uniform vec3 foam : source_color = vec3(0.82, 0.96, 1.0);
global uniform vec4 world_tint;

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

// Distancia a los bordes de unas celdas que se mueven: la red de luz del agua.
float net(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 8.0;
	float b = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.5 + 0.38 * sin(TIME * 0.7 + 6.2831 * hash2(i + g));
			float d = length(g + o - f);
			b = min(max(d, a), b);
			a = min(a, d);
		}
	}
	return b - a;
}

void fragment() {
	vec2 p = vec2(UV.x * 4.2, UV.y - TIME * 0.22);
	float bank = min(UV.x, 1.0 - UV.x) * 4.2;
	float n = net(p * vec2(1.0, 0.72));
	vec3 c = mix(shallow, deep, smoothstep(0.1, 1.5, bank));
	c = mix(c, shallow * 1.25, smoothstep(0.16, 0.03, n) * 0.7);
	float lap = 0.14 + 0.07 * sin(UV.y * 1.9 + TIME * 1.3) + 0.05 * sin(UV.y * 4.7 - TIME);
	c = mix(c, foam, smoothstep(lap + 0.05, lap, bank) * 0.85);
	// Cielo rasante: de lejos el agua clarea.
	float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	c = mix(c, vec3(0.5, 0.72, 0.95), graze * 0.4);
	c += foam * smoothstep(0.05, 0.0, n) * step(0.97, hash2(floor(p * 3.0)).x) * 0.7;
	ALBEDO = c * mix(world_tint.rgb, vec3(1.0), 0.12);
}
