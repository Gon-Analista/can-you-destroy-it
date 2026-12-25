shader_type spatial;
// Las estrellas del Cañón Estelar (StarCannon): cada instancia es una estrella de verdad que viene de
// algún sitio del cielo y se coloca en su hueco de la figura cuando `gather` pasa por su turno.
// INSTANCE_CUSTOM: turno (0..1), tamaño, color (0 azul, 1 oro) y semilla.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.86, 0.3, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.98, 0.85, 1.0);
uniform float gather = 0.0;
// 0..1: al acabar, la figura estalla y las estrellas vuelven al cielo.
uniform float scatter = 0.0;
// 0..1: caen girando hacia el centro para cargar el disparo.
uniform float suck = 0.0;
uniform float clock = 0.0;
uniform float energy = 1.0;
// Centro de la figura (global) y de cuántos metros a la redonda vienen.
uniform vec3 center = vec3(0.0);
uniform float reach = 100.0;

varying vec4 star;
varying float shown;

void vertex() {
	star = INSTANCE_CUSTOM;
	vec3 home = MODEL_MATRIX[3].xyz;
	vec3 rnd = vec3(hd_hash(vec3(star.w, 1.0, 2.0)), hd_hash(vec3(star.w, 5.0, 3.0)), hd_hash(vec3(star.w, 9.0, 7.0)));
	vec3 way = normalize(rnd * 2.0 - 1.0 + vec3(0.0, 0.35, 0.001));
	float t = clamp((gather - star.x * 0.78) / 0.22, 0.0, 1.0);
	float ease = 1.0 - pow(1.0 - t, 3.0);
	vec3 from = center + way * reach * (0.7 + 0.6 * rnd.x);
	vec3 at = mix(from, home, ease);
	// Llegan en remolino, no en línea recta.
	vec3 bend = normalize(cross(way, vec3(0.3, 1.0, 0.2)));
	at += bend * sin(ease * PI) * reach * 0.16 * (rnd.y - 0.3);
	at += (home - center) * 0.03 * sin(clock * 2.0 + star.w * 6.0) * t;
	float pull = clamp(suck * 1.6 - rnd.z * 0.6, 0.0, 1.0) * step(0.72, rnd.y);
	at = mix(at, center, pull * pull);
	at += (normalize(home - center + way * 0.01) + way * 0.5) * reach * scatter * scatter;
	shown = (0.35 + 0.65 * t) * (1.0 - smoothstep(0.5, 1.0, scatter)) * (1.0 - smoothstep(0.9, 1.0, pull));
	shown *= smoothstep(0.0, 0.06, gather + 0.02);
	float far = distance(at, CAMERA_POSITION_WORLD);
	float pop = 1.0 + 1.6 * exp(-pow((t - 1.0) * 6.0, 2.0)) * (1.0 - step(1.0, t));
	float s = star.y * far * 0.032 * pop;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, vec4(at, 1.0));
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float r = length(p);
	float twinkle = 0.7 + 0.3 * sin(clock * (5.0 + 4.0 * star.w) + star.w * 40.0);
	float rays = exp(-p.x * 30.0) * exp(-p.y * 3.4) + exp(-p.y * 30.0) * exp(-p.x * 3.4);
	float core = exp(-r * r * 60.0);
	float halo = exp(-r * r * 9.0) * 0.3;
	float e = (core * 2.0 + rays * 0.9 * twinkle + halo) * (1.0 - smoothstep(0.8, 1.0, r)) * shown * energy;
	vec3 tint = mix(vec3(0.55, 0.72, 1.0), color.rgb, star.z);
	ALBEDO = mix(tint, hot.rgb, clamp(core * 1.2, 0.0, 1.0)) * e;
	ALPHA = clamp((core + halo) * shown * 0.35, 0.0, 1.0);
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 1.5);
	ALBEDO *= world_fade;
	ALPHA *= world_fade;
}
