shader_type spatial;
// Escudo elemental de uno de la horda: una burbuja de celdas de panal del color del elemento que la
// rompe, con el canto encendido, una onda donde le pegan y grietas según lo que le queda.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

instance uniform vec4 tint : source_color = vec4(1.0);
// Lo que le queda (0..1), fogonazo del último golpe (1 -> 0) y lo levantado que está (0..1).
instance uniform float left = 1.0;
instance uniform float flash = 0.0;
instance uniform float raise = 1.0;
// Hacia dónde le dieron (dirección en su espacio) y si ese golpe rebotó (1) o lo agrietó (0).
instance uniform vec3 hit_from = vec3(0.0, 0.0, 1.0);
instance uniform float bounced = 0.0;

varying vec3 v_dir;

vec2 hex_cell(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	return dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	v_dir = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(v_dir);
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - face, 2.2);
	// Panal: el lado de la cara que más mira hacia fuera, así no se junta en los polos.
	vec3 a = abs(d);
	vec2 p = a.y > max(a.x, a.z) ? d.xz / a.y : (a.x > a.z ? d.zy / a.x : d.xy / a.z);
	vec2 q = p * 3.4;
	vec2 h = hex_cell(q);
	vec2 id = floor((q - h) * 2.0 + 0.5);
	vec2 e = abs(h);
	float edge = max(e.x, dot(e, vec2(0.5, 0.8660254)));
	float line = smoothstep(0.38, 0.48, edge);
	float r = hash(id + floor(a * 1.5).xy);
	float beat = 0.5 + 0.5 * sin(TIME * (1.4 + r * 2.2) + r * 40.0);
	float cell = step(0.62, r) * beat;
	// Cuanto menos le queda, más celdas rotas y más parpadeo.
	float worn = 1.0 - left;
	float broken = step(r, worn * 0.6);
	float wobble = 1.0 - worn * 0.35 * step(0.6, fract(TIME * 7.0 + r));
	float wave = distance(d, normalize(hit_from));
	float ring = smoothstep(0.22, 0.0, abs(wave - (1.0 - flash) * 1.9)) * flash;
	float spot = exp(-wave * 3.2) * flash;
	float glow = rim * 0.95 + line * (0.22 + 0.35 * rim) + cell * 0.16;
	glow *= (1.0 - broken * 0.7) * wobble;
	glow += ring * 1.1 + spot * 1.4;
	vec3 c = tint.rgb * (0.8 + 0.9 * glow);
	c = mix(c, vec3(1.0), clamp(rim * 0.25 + ring * 0.6 + spot * 0.8, 0.0, 0.85));
	// Un rebote se ve gris: ese elemento no le hace nada.
	c = mix(c, vec3(0.78, 0.8, 0.88), bounced * clamp(ring + spot, 0.0, 1.0) * 0.75);
	float top = raise * 2.2 - 1.1;
	float up = smoothstep(top, top - 0.12, d.y);
	float sweep = smoothstep(0.14, 0.0, abs(d.y - top)) * (1.0 - step(0.999, raise));
	ALBEDO = pow(c, vec3(1.8)) * 1.5;
	ALPHA = clamp(0.1 + glow * 0.8, 0.0, 0.92) * up + sweep * 0.8;
}
