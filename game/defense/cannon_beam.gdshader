shader_type spatial;
// El rayo del cañón desintegrador (`FortCannon`): un tubo de luz con vetas que corren hacia la punta y
// un filo que chisporrotea. Va en capas: núcleo (`cover` 1, tapa) y funda (suma luz). UV.y va de la boca a
// la punta y `tall` son sus metros. Mirándolo casi de punta, desde el puesto del mago, se sigue viendo.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"
#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(0.62, 0.36, 1.0, 1.0);
uniform vec4 color_hot : source_color = vec4(0.88, 0.78, 1.0, 1.0);
uniform float intensity = 1.0;
uniform float cover = 0.0;
uniform float tall = 100.0;
uniform float speed = 60.0;
uniform float seed = 0.0;

varying float v_along;
varying float v_turn;
varying vec3 v_axis;

void vertex() {
	v_along = UV.y * tall;
	v_turn = UV.x;
	v_axis = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	// El filo tiembla.
	float n = hd_noise(vec3(UV.x * 9.0, UV.y * tall * 0.5 - TIME * speed * 0.5, seed));
	// Sale del ancho de la boca y se abre enseguida.
	float open = mix(0.34, 1.0, sqrt(clamp(v_along / 9.0, 0.0, 1.0)));
	VERTEX.xz *= open * (1.0 + (n - 0.5) * mix(0.35, 0.12, cover));
}

void fragment() {
	// De frente o de canto, visto a lo ancho del tubo: de punta tampoco se apaga.
	vec3 axis = normalize(v_axis);
	vec3 n = normalize(NORMAL - axis * dot(NORMAL, axis));
	float face = abs(dot(n, normalize(VIEW - axis * dot(VIEW, axis))));
	float edge = smoothstep(0.0, 0.28, face);
	float a = v_turn * 6.2831853;
	vec3 q = vec3(cos(a) * 1.7, sin(a) * 1.7, v_along * 0.09 - TIME * speed * 0.09);
	float streak = smoothstep(0.42, 0.85, hd_noise(q * vec3(2.0, 2.0, 1.0) + seed));
	float coil = smoothstep(0.86, 1.0, sin(a * 2.0 + v_along * 0.55 - TIME * speed * 0.22 + seed));
	float mouth = smoothstep(0.0, 2.5, v_along);
	vec3 c = mix(color.rgb, color_hot.rgb, clamp(streak * 0.6 + coil + cover * 0.5, 0.0, 1.0));
	float e = intensity * edge * mix(0.4, 1.0, mouth);
	e *= mix(0.22 + streak * 0.5 + coil * 0.9, 1.0 + streak * 0.35, cover);
	float solid = cover * edge * clamp(intensity, 0.0, 1.0);
	float seen = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 1.0);
	ALBEDO = c * e * seen;
	ALPHA = solid * seen;
}
