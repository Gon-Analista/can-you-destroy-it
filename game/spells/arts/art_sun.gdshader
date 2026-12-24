shader_type spatial;
// El sol de la Forja Solar: esfera que hierve (células de plasma que suben y se hunden, manchas y
// filamentos), con el limbo encendido. `density` 0..1: comprimido, pasa de naranja a blanco azulado.
// Tapa con su color (no se lava sobre el cristal claro) y sólo las vetas calientes florecen.
render_mode unshaded, blend_premul_alpha, depth_draw_always, cull_back, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform float density = 0.0;
uniform float energy = 1.0;
uniform float clock = 0.0;
// 0..1: late al recibir plasma o al comprimirse.
uniform float pulse = 0.0;

varying vec3 dir;

void vertex() {
	dir = normalize(VERTEX);
	float bump = hd_noise(dir * 5.0 + vec3(0.0, clock * 0.9, 0.0)) - 0.5;
	VERTEX *= 1.0 + bump * mix(0.09, 0.03, density) + pulse * 0.05 * sin(clock * 30.0);
}

void fragment() {
	float t = clock * mix(0.5, 1.3, density);
	vec3 warp = vec3(hd_noise(dir * 1.8 + t), hd_noise(dir * 1.8 + 7.0 - t), hd_noise(dir * 1.8 + 13.0)) - 0.5;
	float cells = hd_fbm(dir * mix(2.3, 3.4, density) + warp * 1.6 + vec3(0.0, -t * 0.7, 0.0));
	float veins = 1.0 - abs(hd_noise(dir * 3.6 + warp * 2.5 - vec3(t * 0.4)) * 2.0 - 1.0);
	veins = pow(clamp(veins, 0.0, 1.0), 6.0);
	float heat = smoothstep(0.25, 0.75, cells);
	vec3 dark = color.rgb * vec3(0.55, 0.22, 0.12);
	vec3 white = mix(hot.rgb, vec3(0.75, 0.9, 1.0), density);
	vec3 base = mix(color.rgb, mix(hot.rgb, vec3(0.45, 0.68, 1.0), density), 0.25 + 0.75 * density);
	vec3 c = mix(mix(dark, base, density * 0.7), base, heat);
	c = mix(c, white, smoothstep(0.62, 0.82, cells));
	c += white * veins * (0.35 + 0.25 * density) * energy;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	c += mix(color.rgb, white, density) * rim * (0.8 + 0.6 * pulse) * energy;
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 2.5);
	ALBEDO = c * world_fade;
	ALPHA = world_fade;
}
