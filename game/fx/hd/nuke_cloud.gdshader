shader_type spatial;
// Hongo de una bomba: un quad de cara a la cámara (girando sólo en vertical) con el tallo que sube y la
// copa que se enrosca. Coliflor de ruido por capas de color planas (humo oscuro, color del elemento y
// brasas en los pliegues). `grow` 0..1 lo levanta; `gone` 0..1 lo deshace.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.92, 0.7, 1.0);
uniform vec4 smoke : source_color = vec4(0.16, 0.1, 0.18, 1.0);
uniform float grow = 0.0;
uniform float gone = 0.0;
uniform float heat = 1.0;
uniform float seed = 0.0;

void vertex() {
	vec3 up = vec3(0.0, 1.0, 0.0);
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 to_cam = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(up, to_cam));
	vec3 fwd = normalize(cross(side, up));
	mat4 m = mat4(vec4(side * s, 0.0), vec4(up * s, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

// Distancia (negativa dentro) a la silueta: copa ancha arriba, tallo y falda en el suelo.
float shape(vec2 p) {
	float top = mix(0.05, 0.68, grow);
	vec2 c = p - vec2(0.0, top);
	float w = mix(0.1, 0.4, grow);
	float cap = length(c * vec2(1.0, c.y < 0.0 ? 2.1 : 1.35)) - w;
	float neck = abs(p.x) - mix(0.05, 0.1, grow) * (1.0 + 0.9 * pow(clamp(1.0 - p.y / max(top, 0.01), 0.0, 1.0), 3.0));
	neck = max(neck, p.y - top);
	float skirt = length((p - vec2(0.0, 0.0)) * vec2(1.0, 3.4)) - mix(0.1, 0.42, grow);
	return min(min(cap, neck), skirt);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float t = TIME * 0.35 + seed;
	float top = mix(0.05, 0.68, grow);
	// La copa se enrosca hacia fuera y hacia abajo; el tallo sube. Las dos mitades de la copa son el
	// mismo ruido en espejo, separado por la profundidad (`p.x` en z) para que no haya costura.
	vec2 q0 = vec2(abs(p.x), p.y);
	float in_cap = smoothstep(top - 0.24, top - 0.04, p.y);
	vec2 curl = vec2(-t * 0.5, t * 0.35);
	vec2 rise = vec2(0.0, -t * 2.2);
	float z = seed + p.x * 1.3;
	float n1 = mix(hd_fbm(vec3(p * 4.5 + rise, seed)), hd_fbm(vec3(q0 * 4.5 + curl, z)), in_cap);
	float n2 = mix(
			hd_fbm(vec3(p * 10.0 + rise * 1.6, seed + 4.0)),
			hd_fbm(vec3(q0 * 10.0 + curl * 1.6, z * 1.7 + 4.0)),
			in_cap);
	float d = shape(p) + (n1 - 0.5) * 0.24 + (n2 - 0.5) * 0.08 + gone * 0.55 * (0.4 + n1);
	float body = smoothstep(0.012, -0.012, d);
	// Capas planas: el borde es humo; dentro, el color; en los pliegues, brasa.
	float deep = -d + (n2 - 0.5) * 0.12;
	float lit = smoothstep(0.35, 0.75, n1 + (p.y - top) * 0.5);
	vec3 c = mix(smoke.rgb, smoke.rgb * 2.1 + color.rgb * 0.12, lit);
	float fire = heat * (1.0 - gone);
	c = mix(c, color.rgb * 0.95, smoothstep(0.06, 0.08, deep * (0.35 + fire)) * fire);
	c = mix(c, hot.rgb * 1.15, smoothstep(0.13, 0.15, deep * (0.25 + 0.9 * fire) ) * fire * smoothstep(0.42, 0.6, n2));
	float under = smoothstep(top, top - 0.22, p.y) * smoothstep(0.45, 0.0, abs(p.x));
	c += color.rgb * under * fire * 0.35;
	vec2 q = abs(vec2(p.x, UV.y * 2.0 - 1.0));
	float border = (1.0 - smoothstep(0.85, 0.99, q.x)) * (1.0 - smoothstep(0.9, 0.99, 1.0 - UV.y));
	float a = body * border * (1.0 - smoothstep(0.55, 1.0, gone));
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 6.0);
	ALBEDO = c * a * world_fade;
	ALPHA = a * 0.96 * world_fade;
}
