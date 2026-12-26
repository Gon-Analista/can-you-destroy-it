shader_type spatial;
// El escudo del castillo: una cúpula de luz con celdas de panal. Se marca en el borde (de fuera se
// ve entera) y casi desaparece mirando a través, para no tapar el cielo ni la horda. Donde pegan
// se enciende y corre una onda; con poco aguante se pone roja y le faltan celdas. Una sola capa y
// las ondas se calculan por vértice: barata aunque llene la pantalla.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

const int HITS = 6;
uniform vec4 color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform vec4 color_low : source_color = vec4(1.0, 0.3, 0.35, 1.0);
uniform vec3 size = vec3(38.4, 32.0, 38.4);
// Aguante que le queda (0..1).
uniform float health = 1.0;
// 0..1: sube desde el suelo hasta cerrarse.
uniform float raise = 1.0;
// 0..1: se desmorona (celdas que se apagan de una en una).
uniform float gone = 0.0;
// Golpes: sitio (local) y edad en segundos.
uniform vec4 hits[HITS];

varying vec3 v_dir;
varying float v_hit;

void vertex() {
	v_dir = VERTEX / size;
	v_hit = 0.0;
	for (int i = 0; i < HITS; i++) {
		float age = hits[i].w;
		if (age > 1.2) {
			continue;
		}
		float d = distance(VERTEX, hits[i].xyz);
		float k = 1.0 - age / 1.2;
		v_hit += k * (1.5 * exp(-d * 0.42) + 0.8 * smoothstep(2.2, 0.0, abs(d - age * 15.0)));
	}
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec3 d = normalize(v_dir);
	// Se despliega la cúpula sin que las celdas cambien de tamaño (acimutal equivalente).
	vec2 q = d.xz * inversesqrt(1.0 + max(d.y, 0.0)) * 15.0;
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(q, q - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(q - c.xy * s, q - (c.zw + 0.5) * s);
	bool first = dot(h.xy, h.xy) < dot(h.zw, h.zw);
	vec2 cell = first ? h.xy : h.zw;
	vec2 id = first ? c.xy : c.zw + 19.5;
	vec2 a = abs(cell);
	float edge = max(a.x, dot(a, vec2(0.5, 0.8660254)));
	// Nunca más fina que un píxel, o parpadea de lejos.
	float px = max(fwidth(q.x), fwidth(q.y));
	float line = smoothstep(0.472 - px * 1.5, 0.5, edge) * mix(1.0, 0.35, smoothstep(0.1, 0.4, px));
	float r = hash(id);
	float beat = 0.5 + 0.5 * sin(TIME * (0.6 + r * 1.3) + r * 40.0);
	float rim = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	rim *= rim;
	rim *= rim;
	float foot = smoothstep(0.16, 0.0, d.y);
	float out_side = FRONT_FACING ? 1.0 : 0.55;
	float light = 0.035 + line * (0.16 + 0.34 * foot + 0.4 * rim) + step(0.84, r) * beat * 0.09;
	light += rim * 0.34 * out_side + foot * 0.2;
	light += v_hit * (0.3 + 0.7 * line);
	float weak = 1.0 - smoothstep(0.12, 0.6, health);
	light += weak * line * (0.12 + 0.1 * sin(TIME * 9.0));
	light *= 1.0 - 0.9 * step(health * 1.2 + 0.22, r);
	light *= step(gone, r * 0.98 + 0.01) * (1.0 + 2.0 * gone * (1.0 - gone));
	float top = raise * 1.06;
	light *= step(d.y, top);
	light += smoothstep(0.035, 0.0, abs(d.y - top)) * step(raise, 0.995) * 0.9;
	vec3 tone = mix(color.rgb, color_low.rgb, weak);
	ALBEDO = mix(tone, vec3(1.0), clamp(v_hit * 0.45 + line * 0.18, 0.0, 0.8));
	ALPHA = clamp(light, 0.0, 0.85);
}
