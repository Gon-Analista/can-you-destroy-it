shader_type spatial;
// Trozos de roca o de hielo que saltan en partículas. La malla (`bits_*.glb`) lleva cuatro
// distintos y cada partícula enseña uno: los otros se pliegan a un punto. Cada una gira en su
// propio eje. UV.x = qué trozo, UV.y = luz horneada; el color lo pone la rampa de las partículas.
render_mode unshaded, blend_premul_alpha, depth_draw_always, cull_back, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hands_mask/hands_cover.gdshaderinc"

// 1: va por detrás de las manos (lo que está lejos); 0: por delante (lo que sale de la palma).
uniform float behind_hands = 0.0;

const float COUNT = 4.0;

varying vec3 world_n;
varying float light;

vec3 turn(vec3 v, vec3 k, float a) {
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}

void vertex() {
	float id = float(INSTANCE_ID);
	float mine = step(abs(floor(UV.x * COUNT) - mod(id, COUNT)), 0.5);
	vec3 r = fract(sin(vec3(id, id + 7.3, id + 3.1) * 12.9898) * 43758.5453) - 0.5;
	vec3 axis = normalize(r + vec3(0.001));
	VERTEX = turn(VERTEX, axis, INSTANCE_CUSTOM.x) * mine;
	NORMAL = turn(NORMAL, axis, INSTANCE_CUSTOM.x);
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	light = UV.y;
}

void fragment() {
	float lit = smoothstep(-0.5, 1.0, dot(normalize(world_n), normalize(vec3(-0.55, 0.75, 0.35))));
	vec3 col = COLOR.rgb * mix(0.4, 1.2, lit) * mix(0.55, 1.35, light);
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 0.3);
	world_fade *= 1.0 - hands_cover(SCREEN_UV) * behind_hands;
	if (world_fade < 0.01) {
		discard;  // lo que no se ve tampoco debe tapar (escribe profundidad)
	}
	ALBEDO = col * world_fade;
	ALPHA = world_fade;
}
