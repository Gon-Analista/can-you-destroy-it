shader_type spatial;
// Barrera de luz de las puertas del castillo: celdas de panal con runas que laten, más fina y roja
// cuanto menos aguanta, con un fogonazo donde pega la horda y un barrido al levantarse.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform vec4 color_low : source_color = vec4(1.0, 0.3, 0.35, 1.0);
// Aguante que le queda (0..1) y fogonazo del último golpe (1 -> 0), en `hit_at` (local).
uniform float health = 1.0;
uniform float flash = 0.0;
uniform vec2 hit_at = vec2(0.0);
// 0..1: se levanta de abajo arriba.
uniform float raise = 1.0;
uniform float strength = 1.0;

varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

vec2 hex_cell(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	return dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = v_pos.xy;
	vec2 q = p * 1.25;
	vec2 h = hex_cell(q);
	vec2 id = floor((q - h) * 2.0 + 0.5);
	vec2 a = abs(h);
	float edge = max(a.x, dot(a, vec2(0.5, 0.8660254)));
	float line = smoothstep(0.4, 0.485, edge);
	float r = hash(id);
	float beat = 0.5 + 0.5 * sin(TIME * (1.2 + r * 2.0) + r * 40.0);
	// Con poco aguante faltan celdas.
	float hole = step(health * 1.15 + 0.12, r);
	float glyph = smoothstep(0.16, 0.12, abs(length(h) - 0.2)) * step(0.55, r);
	float light = line * 0.75 + 0.07 + glyph * (0.25 + 0.5 * beat);
	light *= 1.0 - hole * 0.85;
	// Más densa junto al marco.
	float rim = smoothstep(1.7, 3.0, abs(p.x)) * 0.5 + smoothstep(1.0, 0.0, p.y) * 0.35;
	light += rim * 0.5;
	float wave = distance(p, hit_at);
	light += flash * (exp(-wave * 1.1) * 2.2 + smoothstep(0.5, 0.0, abs(wave - (1.0 - flash) * 5.0)) * 0.7);
	vec3 c = mix(color_low.rgb, color.rgb, smoothstep(0.15, 0.6, health));
	float top = raise * 4.2;
	light *= smoothstep(top, top - 0.25, p.y);
	light += smoothstep(0.22, 0.0, abs(p.y - top)) * (1.0 - step(0.999, raise)) * 2.0;
	ALBEDO = c * light * strength;
	ALPHA = clamp(light, 0.0, 1.0);
}
