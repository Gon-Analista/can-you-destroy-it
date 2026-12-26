shader_type spatial;
// Cintas de las Artes (ver `SpellArt.draw_ribbon`): UV.x a lo largo, UV.y a lo ancho.
// mode 0: corte dimensional (una rendija negra con estrellas y bordes de luz). 1: tajo al rojo en el
// cristal (se enfría con `fade`). 2: hilo de luz entre estrellas, con pulsos que lo recorren. 3: tela de
// luz (las alas del dragón): el hueso en UV.y = 0 y el borde de la membrana en UV.y = 1. 4: haz del
// Cañón Estelar: núcleo, dos hebras en hélice y estrellas que bajan por él.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

// El haz pasa por detrás de las manos (sprites del valle, sin profundidad).
global uniform sampler2D hands_mask : filter_nearest;
global uniform float hands_mask_on;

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
		// Membrana de murciélago: seis varillas de hielo y, entre ellas, el borde comido en arcos.
		// Tapa el fondo casi del todo: sumada, sobre el cristal claro sería una mancha blanca.
		float v = UV.y;
		float cell = fract(UV.x * 6.0);
		float arch = 1.0 - 0.34 * sin(cell * PI) - 0.1 * n;
		float body = 1.0 - smoothstep(arch - 0.05, arch, v);
		float finger = exp(-pow(min(cell, 1.0 - cell) / 0.045, 2.0));
		float bone = exp(-v * 16.0);
		float edge = smoothstep(arch - 0.16, arch - 0.03, v);
		float flow = hd_fbm(vec3(UV.x * 5.0, v * 2.0 - clock * 0.8, seed));
		vec3 skin = mix(color.rgb * vec3(0.1, 0.4, 0.6), vec3(0.3, 0.16, 0.75), smoothstep(0.1, 1.0, v));
		skin += vec3(0.1, 0.75, 0.5) * smoothstep(0.45, 0.8, flow) * 0.6;
		float light = clamp(finger * 0.8 + bone + edge * 0.55, 0.0, 1.0);
		col = mix(skin, mix(color.rgb, hot.rgb, finger), light) * energy * body;
		a = body * mix(0.72, 0.95, light);
	} else if (mode == 4) {
		float x = (UV.y - 0.5) * 2.0;
		float run = UV.x * 9.0 - clock * 7.0;
		float flow = hd_fbm(vec3(run, x * 2.6, seed));
		float shell = 1.0 - smoothstep(0.5 + 0.35 * flow, 0.72 + 0.35 * flow, y);
		shell *= 1.0 - smoothstep(0.8, 0.98, y);
		float core = exp(-y * y * mix(24.0, 12.0, flow));
		float turn = UV.x * 24.0 - clock * 15.0;
		float helix = 0.0;
		for (int i = 0; i < 2; i++) {
			float phase = turn + PI * float(i);
			float near = 0.6 + 0.4 * cos(phase);
			helix += exp(-pow((x - 0.62 * sin(phase)) * 9.0, 2.0)) * near;
		}
		vec2 cell = vec2(UV.x * 38.0 - clock * 21.0, UV.y * 15.0);
		float spark = step(0.86, hd_hash(vec3(floor(cell), seed))) * smoothstep(0.5, 0.05, length(fract(cell) - 0.5));
		vec3 body = mix(vec3(0.16, 0.2, 0.75), color.rgb, smoothstep(0.25, 0.75, flow + 0.25 * (1.0 - y)));
		col = body * shell * 0.85 + hot.rgb * core * 1.25 + color.rgb * helix * 1.3 + hot.rgb * spark * shell * 1.8;
		// La punta se deshace en el fogonazo del golpe en vez de acabar en un corte recto.
		vis *= 1.0 - smoothstep(0.93, 1.0, UV.x);
		col *= energy;
		a = clamp(shell * 0.75 + core, 0.0, 1.0) * min(energy, 1.0);
		if (hands_mask_on > 0.5) {
			vis *= 1.0 - texture(hands_mask, SCREEN_UV - world_view_shift).a;
		}
	} else {
		float core = exp(-y * y * 26.0);
		float halo = exp(-y * y * 3.5) * (1.0 - smoothstep(0.7, 1.0, y));
		float pulse = pow(max(0.0, sin(UV.x * 18.0 - clock * 9.0)), 8.0);
		col = hot.rgb * core * (1.0 + pulse * 1.6) * energy + color.rgb * halo * (0.55 + pulse * 0.6) * energy;
		a = clamp(core * 0.6 + halo * 0.25, 0.0, 1.0);
	}
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 1.2);
	if (mode == 4) {
		world_fade = 1.0; // cae por la cara que se ve: tan ancho, las aristas del cristal lo cortarían
	}
	ALBEDO = col * vis * world_fade;
	ALPHA = a * vis * world_fade;
}
