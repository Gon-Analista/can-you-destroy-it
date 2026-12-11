shader_type spatial;
// Columna de luz entre los círculos del cielo (Meteoro, Trueno, lluvias): un haz vertical que
// mira a la cámara girando sólo en vertical, con vetas que suben y un borde que titila. Luz pura
// (alfa premultiplicado 0): suma luz y florece con el resplandor. El quad va de -0,5 a 0,5 en
// X (ancho) e Y (alto); el nodo lo escala.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform vec4 color_hot : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform float intensity = 0.0;
// 0..1: destello al lanzar (el haz se estrecha y quema).
uniform float flash = 0.0;
uniform float seed = 0.0;
// Fracción del alto en la que se funde abajo y arriba.
uniform float fade_bottom = 0.08;
uniform float fade_top = 0.18;

void vertex() {
	// Mira a la cámara girando sólo alrededor del eje vertical del mundo.
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	float h = length(MODEL_MATRIX[1].xyz);
	float w = length(MODEL_MATRIX[0].xyz);
	vec3 to_cam = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(up, to_cam));
	vec3 fwd = normalize(cross(side, up));
	mat4 m = mat4(vec4(side * w, 0.0), vec4(up * h, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float y = 1.0 - UV.y;
	float narrow = mix(1.0, 0.45, flash);
	float ax = abs(x) / narrow;
	// Núcleo fino y halo ancho.
	float core = exp(-ax * ax * 40.0);
	float halo = exp(-ax * ax * 4.0) * 0.45;
	// Vetas que suben.
	float t = TIME * 1.6 + seed;
	float streak = hd_noise(vec3(x * 6.0, y * 3.0 - t * 2.5, seed));
	streak = smoothstep(0.45, 0.95, streak) * exp(-ax * ax * 6.0);
	// Se apaga arriba y abajo (nunca un corte recto).
	float ends = smoothstep(0.0, fade_bottom, y) * (1.0 - smoothstep(1.0 - fade_top, 1.0, y));
	float flick = 0.85 + 0.15 * sin(TIME * 23.0 + seed * 7.0);
	float e = (core * (1.2 + flash * 2.0) + halo + streak * 0.9) * ends * flick * intensity;
	vec3 c = mix(min(color.rgb, vec3(1.0)), min(color_hot.rgb, vec3(1.0)), clamp(core + flash, 0.0, 1.0));
	ALBEDO = c * e;
	ALPHA = 0.0;
	// Tapado por el valle con borde suave (ver world_occlusion.gdshaderinc).
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 1.2);
	ALBEDO *= world_fade;
	ALPHA *= world_fade;
}
