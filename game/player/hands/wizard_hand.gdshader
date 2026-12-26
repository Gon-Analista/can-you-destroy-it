shader_type spatial;
render_mode diffuse_toon, specular_disabled, shadows_disabled;
// Manos del mago en 3D (HandsView3D), pintadas como el mundo: dos bandas de luz con el borde
// blando, sombra cálida en la piel y filo de luz en la silueta. Un material por parte (`kind`).
// En la piel, `skin_tex` trae las rayas (R), el rubor (G) y el sello arcano (B), que se enciende
// desde la muñeca hacia las yemas con la carga del hechizo.

const int SKIN = 0;
const int GOLD = 1;
const int GEM = 2;
const int NAIL = 3;
const int CLOTH = 4;

uniform int kind = 0;
uniform vec3 base_color : source_color = vec3(1.0);
uniform vec3 shade_color : source_color = vec3(0.4);
uniform sampler2D skin_tex : hint_default_black, filter_linear_mipmap;
// Color del hechizo de esa mano y cuánto brilla el sello (0..1, más al soltarlo).
uniform vec3 sigil_color : source_color = vec3(1.0, 0.6, 0.2);
uniform float sigil_power = 0.0;
// Hasta dónde ha subido el brillo (0 muñeca, 1 yemas).
uniform float sigil_reach = 1.0;
uniform float glow = 0.0;
// Rango del mago (RankDef).
uniform vec4 rune_color : source_color = vec4(0.0);
uniform float prismatic = 0.0;
uniform float flash = 0.0;
#include "res://player/hands/hand_burn.gdshaderinc"

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0, 1.0) / 3.0) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

// Tope de la luz de un hechizo sobre la mano: pegada a la palma, sin él, la quemaba en blanco.
const float LAMP_MAX = 0.55;

varying vec3 v_shade;

void fragment() {
	vec3 col = base_color;
	vec3 shade = shade_color;
	vec3 add = vec3(0.0);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	if (kind == SKIN) {
		vec3 m = texture(skin_tex, UV).rgb;
		col = mix(col, vec3(0.86, 0.29, 0.2), m.g * 0.3);
		col = mix(col, shade * 0.75, m.r * 0.8);
		float reach = 1.0 - smoothstep(sigil_reach - 0.06, sigil_reach + 0.02, 1.0 - UV.y);
		float pulse = 0.85 + 0.15 * sin(TIME * 5.0 - (1.0 - UV.y) * 16.0);
		float power = clamp(sigil_power, 0.0, 1.0) * reach * pulse;
		// Apagado queda como un tatuaje tenue; encendido, un núcleo claro del color del hechizo.
		col = mix(col, shade * 0.85, m.b * 0.35 * (1.0 - power));
		vec3 hot = mix(sigil_color, vec3(1.0), 0.35 * m.b);
		// Un halo tostado alrededor de las líneas las separa de la piel iluminada.
		float halo = clamp(textureLod(skin_tex, UV, 3.6).b * 2.2, 0.0, 1.0);
		col = mix(col, shade * 0.9, halo * power * 0.75);
		col = mix(col, hot, m.b * power * 0.9);
		add += mix(sigil_color, vec3(1.0), 0.25) * m.b * power * (0.9 + max(sigil_power - 1.0, 0.0));
	} else if (kind == GEM) {
		if (prismatic > 0.5) {
			col = mix(hue(TIME * 0.25 + UV.y * 0.3), vec3(1.0), 0.3);
			shade = col * 0.5;
		}
		add += col * (0.25 + 0.6 * clamp(sigil_power, 0.0, 1.0));
		add += vec3(1.0) * smoothstep(0.9, 0.98, dot(NORMAL, normalize(vec3(-0.45, 0.6, 0.66))));
	} else if (kind == GOLD) {
		// Reflejo pintado: un cielo claro arriba y un suelo oscuro abajo.
		float r = reflect(-VIEW, NORMAL).y;
		col = mix(col * 0.62, col, smoothstep(-0.35, 0.05, r));
		col = mix(col, vec3(1.0, 0.93, 0.66), smoothstep(0.45, 0.6, r) * 0.75);
	} else if (kind == NAIL) {
		col = mix(col, vec3(1.0, 0.95, 0.9), smoothstep(0.8, 0.95, dot(NORMAL, normalize(vec3(-0.4, 0.6, 0.7)))) * 0.7);
	} else if (kind == CLOTH) {
		// Runas del puño (a partir de Archimago) en una banda bajo la boca de la manga.
		vec2 g = vec2(UV.x * 90.0, UV.y * 74.0);
		vec2 cell = floor(g / vec2(5.0, 6.0));
		vec2 q = floor(g - cell * vec2(5.0, 6.0));
		if (rune_color.a > 0.0 && UV.y > 0.72 && UV.y < 0.88 && q.x >= 1.0 && q.x <= 3.0
				&& q.y >= 1.0 && q.y <= 4.0) {
			float bit = (q.y - 1.0) * 3.0 + q.x - 1.0;
			float on = step(0.5, fract(hash(cell) * exp2(bit + 1.0))) * step(0.35, hash(cell + 7.0));
			float pulse = 0.65 + 0.35 * sin(TIME * 2.5 + cell.x * 1.7);
			add += rune_color.rgb * on * pulse;
		}
	}
	// Subida de rango: una línea de luz recorre la manga y el oro destella.
	if (flash > 0.0 && kind != SKIN) {
		float line = 1.0 - smoothstep(0.0, 0.07, abs(UV.y - (1.0 - flash)));
		add += vec3(1.0, 0.95, 0.8) * (kind == CLOTH ? line : flash * 0.5);
	}
	float rim = smoothstep(0.35, 0.95, 1.0 - facing);
	add += col * rim * 0.16;
	ALBEDO = col;
	v_shade = shade / max(col, vec3(0.02));
	EMISSION = add + col * glow;
	float burn = hand_burn(SCREEN_UV, UV);
	if (burn < 0.0) {
		discard;
	}
	EMISSION += vec3(1.0, 0.3, 0.06) * (1.0 - smoothstep(0.0, 0.05, burn)) * 2.2 * step(0.0001, burned);
	ROUGHNESS = 1.0;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	// Dos bandas: media luz y luz plena, con el borde apenas difuminado.
	float k = smoothstep(-0.12, 0.10, d) * 0.62 + smoothstep(0.38, 0.62, d) * 0.38;
	vec3 lit = mix(LIGHT_IS_DIRECTIONAL ? v_shade * 0.45 : vec3(0.0), vec3(1.0), k);
	vec3 power = LIGHT_COLOR * ATTENUATION / PI;
	if (!LIGHT_IS_DIRECTIONAL) {
		power *= LAMP_MAX / (LAMP_MAX + max(power.r, max(power.g, power.b)));
	}
	DIFFUSE_LIGHT += lit * power;
}
