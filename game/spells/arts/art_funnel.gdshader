shader_type spatial;
// Embudo del Ojo del Huracán: una tela de revolución de cientos de metros. UV.x = ángulo (0..1), UV.y =
// altura (0 en el suelo, 1 en las nubes). La forma sale aquí de `radii`; se cimbrea y gira con `turn`
// (rad), que lleva el Arte. Tapa el fondo (es nube y cristal molido): sumada, contra el cristal claro
// no se vería.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hands_mask/hands_cover.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(0.45, 0.95, 0.82, 1.0);
uniform vec4 hot : source_color = vec4(0.92, 1.0, 0.97, 1.0);
uniform vec4 shade : source_color = vec4(0.02, 0.07, 0.13, 1.0);
// Radio abajo y arriba, y altura (m).
uniform vec2 radii = vec2(9.0, 80.0);
uniform float height = 230.0;
// 0..1: hasta dónde ha bajado (nace en las nubes).
uniform float drawn = 1.0;
uniform float fade = 1.0;
uniform float turn = 0.0;
uniform float clock = 0.0;
uniform float seed = 0.0;
// 0..1: lo cargado que va (más vetas de luz).
uniform float power = 0.0;
// De qué está hecho: 0 viento, 1 fuego, 2 hielo, 3 rayo, 4 arena, 5 arcano. Al cambiar, lo nuevo sube
// desde el suelo hasta `spread` (0..1 y algo más) y por encima sigue lo de antes (`was_*`).
uniform int style = 0;
uniform float spread = 2.0;
uniform int was_style = 0;
uniform vec4 was_color : source_color = vec4(0.45, 0.95, 0.82, 1.0);
uniform vec4 was_hot : source_color = vec4(0.92, 1.0, 0.97, 1.0);
uniform vec4 was_shade : source_color = vec4(0.02, 0.07, 0.13, 1.0);

varying float side_light;

void vertex() {
	float h = UV.y;
	float a = UV.x * 6.2831853;
	float r = mix(radii.x, radii.y, pow(h, 1.7)) * (1.0 + 0.05 * sin(h * 22.0 - clock * 2.4 + seed));
	// Cerca del suelo se abre en un faldón de polvo.
	r += radii.x * 0.9 * exp(-h * 60.0);
	float bend = sin(h * 3.1415927) * radii.y * 0.13;
	VERTEX = vec3(cos(a) * r, h * height, sin(a) * r);
	VERTEX.x += sin(clock * 0.9 + h * 4.6) * bend;
	VERTEX.z += cos(clock * 0.75 + h * 3.9) * bend;
	vec3 n = normalize(vec3(cos(a), -0.25, sin(a)));
	side_light = dot(n, normalize(vec3(-0.6, 0.5, 0.5))) * 0.5 + 0.5;
}

vec3 matter(int kind, vec3 base, vec3 bright, vec3 deep, float h, float t, float d, float hair, inout float body) {
	vec2 round = vec2(cos(t), sin(t));
	if (kind == 1) {
		// Lenguas que suben en espiral: rojo de humo, naranja y el corazón amarillo.
		float lick = hd_fbm(vec3(round * 2.3, h * 15.0 - clock * 3.2 + seed));
		float heat = clamp(lick * 1.25 + d * 0.55 - 0.42 - h * 0.25 + power * 0.12, 0.0, 1.0);
		body = max(body, smoothstep(0.12, 0.3, heat));
		vec3 c = mix(deep, base * 0.75, smoothstep(0.08, 0.38, heat));
		c = mix(c, base * 1.5, smoothstep(0.3, 0.55, heat));
		return mix(c, bright * 1.7, smoothstep(0.52, 0.85, heat));
	}
	vec3 c = mix(deep, base * 0.42, clamp(side_light * 0.85 + (d - 0.55) * 0.9, 0.0, 1.0));
	if (kind == 2) {
		// Ventisca: facetas de hielo y copos que pasan volando.
		float facet = floor(d * 7.0) / 7.0;
		c = mix(deep, base * 0.8, clamp(side_light * 0.7 + (facet - 0.5) * 1.2, 0.0, 1.0));
		vec3 cell = vec3(t * 9.0, h * 90.0 - clock * 3.0, seed);
		float flake = step(0.93, hd_hash(floor(cell))) * smoothstep(0.5, 0.2, length(fract(cell.xy) - 0.5));
		body = max(body, flake);
		return c + bright * (flake * 1.2 + smoothstep(0.72, 0.9, d) * 0.7);
	}
	if (kind == 3) {
		// Nube negra con relámpagos que saltan de sitio varias veces por segundo.
		float tick = floor(clock * 11.0);
		vec3 q = vec3(round * 1.6, h * 11.0 + tick * 3.7);
		float ridge = 1.0 - abs(hd_noise(q + hair * 0.35) * 2.0 - 1.0);
		float on = step(0.4, hd_hash(vec3(tick, floor(h * 4.0), seed)));
		float glow = smoothstep(0.7, 1.0, ridge) * on;
		body = max(body, smoothstep(0.93, 0.97, ridge) * on);
		return deep * (0.7 + 2.2 * side_light * d) + base * glow * 0.45 + bright * smoothstep(0.94, 0.985, ridge) * on * 2.4;
	}
	if (kind == 4) {
		// Arena apretada, en capas, con cantos que brillan.
		float grain = hd_hash(floor(vec3(t * 60.0, h * 420.0, seed)));
		float layer = 0.5 + 0.5 * sin(h * 60.0 + d * 9.0 - clock * 2.0);
		body = max(body, smoothstep(0.2, 0.42, d));
		c = mix(deep, base * 0.95, clamp(side_light * 0.75 + (layer - 0.5) * 0.35 + (d - 0.5) * 0.7, 0.0, 1.0));
		return c * (0.75 + 0.5 * grain) + bright * step(0.985, grain) * 0.5;
	}
	if (kind == 5) {
		// Un trozo de otro cielo: violeta hondo con estrellas y vetas magenta.
		vec3 cell = vec3(t * 14.0, h * 130.0 + clock * 1.5, seed);
		float star = step(0.95, hd_hash(floor(cell))) * smoothstep(0.45, 0.1, length(fract(cell.xy) - 0.5));
		float ridge = 1.0 - abs(hd_noise(vec3(round * 1.8, h * 14.0 - clock * 1.1)) * 2.0 - 1.0);
		c = mix(deep, mix(base, vec3(1.0, 0.25, 0.75), hair) * 0.6, smoothstep(0.35, 0.8, d));
		return c + bright * star * 1.6 + base * smoothstep(0.86, 1.0, ridge) * 1.1;
	}
	return mix(c, bright, smoothstep(0.66, 0.92, d) * side_light * (0.55 + 0.45 * power));
}

void fragment() {
	float h = UV.y;
	float a = UV.x * 6.2831853;
	// Hebras en hélice: muy finas a lo largo del giro, y más deprisa cuanto más abajo.
	float t = a + h * 9.0 - turn * mix(1.0, 0.45, h);
	vec3 q = vec3(cos(t) * 1.5, sin(t) * 1.5, h * 26.0 - clock * 0.8 + seed);
	float bands = hd_noise(q * vec3(1.0, 1.0, 1.3));
	float hair = hd_noise(q * vec3(3.0, 3.0, 5.0) + 11.0);
	float d = bands * 0.7 + hair * 0.42;
	float body = smoothstep(0.3, 0.52, d);
	float tip = 1.0 - drawn;
	body *= smoothstep(tip - 0.02, tip + 0.06, h + (hair - 0.5) * 0.08);
	// Arriba se funde con las nubes del ojo.
	body *= 1.0 - smoothstep(0.7, 1.0, h);
	// El frente por el que sube el elemento nuevo, rasgado y encendido.
	float front = spread * 1.15 - h - (hair - 0.5) * 0.14;
	bool fresh = front > 0.0;
	vec3 base = fresh ? color.rgb : was_color.rgb;
	vec3 col = fresh
			? matter(style, color.rgb, hot.rgb, shade.rgb, h, t, d, hair, body)
			: matter(was_style, was_color.rgb, was_hot.rgb, was_shade.rgb, h, t, d, hair, body);
	float seam = exp(-pow(front / 0.035, 2.0)) * (1.0 - smoothstep(1.0, 1.15, spread));
	body = max(body, seam);
	body *= smoothstep(tip - 0.02, tip + 0.06, h) * (1.0 - smoothstep(0.7, 1.0, h));
	col += (hot.rgb * 1.4 + color.rgb) * seam;
	// Vetas de luz que suben con la carga.
	float vein = smoothstep(0.88, 1.0, hd_noise(vec3(cos(t) * 2.4, sin(t) * 2.4, h * 40.0 - clock * 6.0)));
	col += base * vein * power * 1.6;
	float al = clamp(body * 0.96, 0.0, 1.0) * fade;
	al *= world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 4.0);
	// Lo que pasa pegado a la cámara no la tapa.
	al *= smoothstep(3.0, 14.0, -VERTEX.z);
	al *= 1.0 - hands_cover(SCREEN_UV);
	ALBEDO = col * al;
	ALPHA = al;
}
