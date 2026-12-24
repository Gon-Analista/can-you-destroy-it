shader_type spatial;
// Cintas de las Artes (ver `SpellArt.draw_ribbon`): UV.x a lo largo, UV.y a lo ancho.
// mode 0: corte dimensional (una rendija negra con estrellas y bordes de luz). 1: tajo al rojo en el
// cristal (se enfría con `fade`). 2: hilo de luz entre estrellas, con pulsos que lo recorren. 3: tela de
// luz (las alas del dragón): el hueso en UV.y = 0 y varillas que se deshilachan hacia UV.y = 1.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform int mode = 0;
uniform vec4 color : source_color = vec4(0.7, 0.4, 1.0, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.95, 1.0, 1.0);
uniform float energy = 1.0;
uniform float fade = 1.0;
// Reloj propio: con el tiempo parado, TIME casi no avanza y las cintas tienen que seguir vivas.
uniform float clock = 0.0;
uniform float seed = 0.0;
// 0..1: hasta dónde está dibujada (a lo largo).
uniform float drawn = 1.0;
// Modo 0: parte del ancho que es hueco.
uniform float gape = 0.42;

void fragment() {
	float y = abs(UV.y - 0.5) * 2.0;
	float n = hd_noise(vec3(UV.x * 14.0 + seed, clock * 5.0, seed * 3.0));
	float vis = fade * step(UV.x, drawn);
	vec3 col;
	float a;
	if (mode == 0) {
		// El hueco: negro violeta con estrellas. Los bordes queman; fuera, un halo que titila.
		float slit = gape + 0.1 * (n - 0.5);
		float hole = 1.0 - smoothstep(slit - 0.06, slit, y);
		float rim = exp(-pow((y - slit) / 0.11, 2.0));
		float halo = exp(-y * y * 3.2) * (1.0 - smoothstep(0.75, 1.0, y)) * (1.0 - hole);
		vec2 cell = vec2(UV.x * 90.0, UV.y * 9.0 + clock * 0.4);
		float star = step(0.965, hd_hash(vec3(floor(cell), seed)));
		star *= smoothstep(0.5, 0.1, length(fract(cell) - 0.5));
		vec3 deep = color.rgb * 0.06 + color.rgb * 0.22 * hd_fbm(vec3(UV.x * 9.0, UV.y * 2.0, clock * 0.5));
		col = deep * hole + hot.rgb * star * hole * 1.6;
		col += hot.rgb * rim * 1.5 * energy + color.rgb * halo * 0.55 * energy;
		a = clamp(hole * 0.94 + rim * 0.5 + halo * 0.25, 0.0, 1.0);
	} else if (mode == 1) {
		// Tajo: núcleo que pasa de blanco al color y se cierra según se enfría.
		float w = mix(0.12, 0.85, fade);
		float body = 1.0 - smoothstep(w * (0.5 + 0.5 * n), w, y);
		float core = 1.0 - smoothstep(0.0, w * 0.4, y);
		col = mix(color.rgb, hot.rgb * 1.6, core * fade) * body * energy;
		a = body * 0.8;
	} else if (mode == 3) {
		float v = UV.y;
		float ribs = hd_noise(vec3(UV.x * 16.0 + seed, v * 1.6 - clock * 1.4, seed));
		float torn = smoothstep(v * 1.15 - 0.35, v * 1.15 - 0.1, n * 0.5 + ribs * 0.6);
		float bone = exp(-v * 9.0);
		float e = torn * (1.0 - smoothstep(0.75, 1.0, v)) * smoothstep(0.0, 0.05, UV.x);
		col = (mix(hot.rgb, color.rgb, smoothstep(0.0, 0.45, v)) * (0.35 + 0.75 * ribs) + hot.rgb * bone) * e * energy;
		a = clamp(e * (0.35 + 0.4 * ribs + bone), 0.0, 0.92);
	} else {
		float core = exp(-y * y * 26.0);
		float halo = exp(-y * y * 3.5) * (1.0 - smoothstep(0.7, 1.0, y));
		float pulse = pow(max(0.0, sin(UV.x * 18.0 - clock * 9.0)), 8.0);
		col = hot.rgb * core * (1.0 + pulse * 1.6) * energy + color.rgb * halo * (0.55 + pulse * 0.6) * energy;
		a = clamp(core * 0.6 + halo * 0.25, 0.0, 1.0);
	}
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 1.2);
	ALBEDO = col * vis * world_fade;
	ALPHA = a * vis * world_fade;
}
