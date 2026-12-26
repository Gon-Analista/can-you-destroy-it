shader_type spatial;
// Roca de los hechizos (Meteoro, peñasco del Terremoto, canto de la Tierra), capa de magia HD.
// El relieve viene modelado de Blender (tools/blender/spells.py): UV.x = lo hondo que está en una
// grieta, UV.y = luz horneada (0,5 neutro; menos, tapado; más, arista gastada). Aquí se ilumina
// desde arriba a la izquierda, arde la cara que va por delante y laten las grietas.
// Escribe profundidad: es algo sólido con entrantes y tiene que taparse a sí mismo.
render_mode unshaded, blend_premul_alpha, depth_draw_always, cull_back, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hands_mask/hands_cover.gdshaderinc"

// 1: va por detrás de las manos (lo que está lejos); 0: por delante (lo que sale de la palma).
uniform float behind_hands = 0.0;

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 rock_color : source_color = vec4(0.17, 0.12, 0.11, 1.0);
uniform vec4 rock_light : source_color = vec4(0.5, 0.37, 0.32, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.36, 0.08, 1.0);
uniform vec4 crack_color : source_color = vec4(1.0, 0.62, 0.2, 1.0);
// Energía HDR de las grietas (florecen con el resplandor).
uniform float crack_energy = 1.7;
// 0..1: lo encendida que está (se enciende al caer y sigue ardiendo).
uniform float heat = 1.0;
// Cuánto arden la cara de delante y el borde (0 en la piedra que no cae del cielo).
uniform float burn = 1.0;
// Dirección del vuelo en el mundo: esa cara arde.
uniform vec3 travel_dir = vec3(0.0, -1.0, 0.0);
uniform float seed = 0.0;
// Musgo en lo que mira al cielo (el Titán lleva encima el prado del que sale).
uniform vec4 moss_color : source_color = vec4(0.24, 0.42, 0.13, 1.0);
uniform float moss = 0.0;
// Vetas de lava finas y seguidas por toda la piedra, que laten desde el centro hacia fuera (el Titán).
uniform float veins = 0.0;
// Contraluz del cielo en el borde: recorta lo enorme contra el fondo.
uniform vec4 rim_color : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float rim_light = 0.0;

varying vec3 obj_pos;
varying vec3 world_n;

void vertex() {
	obj_pos = VERTEX;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_n);
	float crack = clamp(UV.x, 0.0, 1.0);
	float baked = clamp(UV.y, 0.0, 1.0);
	// Luz principal arriba a la izquierda y un rebote frío del cielo por abajo.
	float lam = dot(n, normalize(vec3(-0.55, 0.75, 0.35)));
	float lit = smoothstep(-0.35, 0.95, lam);
	float grain = hd_fbm(obj_pos * 4.0 + vec3(seed));
	vec3 col = mix(rock_color.rgb, rock_light.rgb, lit) * (0.75 + 0.5 * grain);
	col *= mix(0.35, 1.0, smoothstep(0.05, 0.5, baked));
	// Aristas gastadas, más claras.
	col = mix(col, rock_light.rgb * 1.5, smoothstep(0.52, 0.85, baked) * (0.25 + 0.5 * lit));
	float green = smoothstep(0.5, 0.75, n.y + (grain - 0.5) * 0.9) * (1.0 - smoothstep(0.1, 0.5, crack));
	col = mix(col, moss_color.rgb * (0.55 + 0.9 * lit) * (0.6 + 0.8 * grain), green * moss);
	// La cara de delante, al rojo vivo; el resto, con brasas sueltas en lo hondo.
	float lead = smoothstep(0.25, 0.95, dot(n, normalize(travel_dir)) + (grain - 0.5) * 0.7);
	float ember = smoothstep(0.42, 0.1, baked) * smoothstep(0.35, 0.6, grain);
	col = mix(col, hot_color.rgb, clamp(lead * 0.75 * burn + ember * 0.5, 0.0, 1.0) * heat);
	// Borde encendido por el fuego que la envuelve.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	col += hot_color.rgb * rim * 0.6 * heat * burn;
	// Grietas: del rojo del borde al amarillo del fondo, con la lava corriendo despacio.
	float flow = hd_noise(obj_pos * 5.0 + vec3(0.0, TIME * 0.7, seed));
	float pulse = 0.8 + 0.2 * sin(TIME * 5.0 + flow * 6.0);
	float deep = smoothstep(0.35, 0.95, crack + (flow - 0.5) * 0.35);
	vec3 lava = mix(hot_color.rgb, crack_color.rgb, deep);
	col = mix(col, lava * crack_energy * pulse, smoothstep(0.08, 0.4, crack) * heat);
	if (veins > 0.0) {
		vec3 q = obj_pos * 1.5 + vec3(seed);
		float ridge = 1.0 - abs(hd_noise(q + vec3(hd_noise(q * 2.3)) * 0.7) * 2.0 - 1.0);
		float where = smoothstep(0.35, 0.6, hd_noise(q * 0.8 + 9.0) + 0.25 * veins);
		float beat = 0.65 + 0.35 * sin(TIME * 4.0 - length(obj_pos) * 5.0);
		float glow = smoothstep(0.84, 1.0, ridge) * where;
		float line = smoothstep(0.962, 0.992, ridge) * where;
		col += hot_color.rgb * glow * 0.4 * veins * beat;
		col = mix(col, mix(hot_color.rgb, crack_color.rgb, line) * crack_energy * (0.7 + 0.5 * beat), line * min(veins * 1.4, 1.0));
	}
	col += rim_color.rgb * rim * rim_light * (0.35 + 0.65 * lit);
	// Tapado por el valle con borde suave (ver world_occlusion.gdshaderinc).
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 0.5);
	world_fade *= 1.0 - hands_cover(SCREEN_UV) * behind_hands;
	if (world_fade < 0.01) {
		discard;  // lo que no se ve tampoco debe tapar (escribe profundidad)
	}
	ALBEDO = col * world_fade;
	ALPHA = world_fade;
}
