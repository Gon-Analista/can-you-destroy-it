shader_type spatial;
// Iluminación por bandas (toon) para todo el mundo low-poly. Colores por vértice opcionales.
render_mode diffuse_lambert, specular_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
uniform float bands = 3.0;
// Cuánto aclara el borde iluminado (rim) para separar siluetas.
uniform float rim = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);
// Luz propia (0 = nada): las criaturas mágicas (familiares) conservan su color en la sombra.
uniform float self_light = 0.0;
// Brillo mate de pintura gastada del estilo pintado (0 = nada: plantas, con la normal al cielo).
uniform float sheen = 1.0;
// Plantas (hierba, flores): de lejos se encogen hasta desaparecer (0 = nunca). A esa distancia
// una mata ocupa uno o dos píxeles y el contorno la convertía en un palito negro.
uniform float shrink_far = 0.0;
// Plantas: se doblan con las ondas de choque de los hechizos (0 = nunca).
uniform float bend = 0.0;

#include "res://fx/world_shock.gdshaderinc"
#include "res://ending/doom/doom_pull.gdshaderinc"
#include "res://fx/art_style/art_style.gdshaderinc"
#include "res://fx/gloss.gdshaderinc"

varying vec3 v_wpos;
varying vec3 v_wnrm;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (bend > 0.0) {
		vec3 anchor = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		VERTEX = world_shock_bend(VERTEX, anchor, MODEL_MATRIX, bend);
	}
	if (shrink_far > 0.0) {
		vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float d = distance(origin, CAMERA_POSITION_WORLD);
		VERTEX *= 1.0 - smoothstep(shrink_far * 0.4, shrink_far, d);
	}
	VERTEX = doom_pull(VERTEX, MODEL_MATRIX);
}

void fragment() {
	vec3 c = albedo.rgb;
	if (use_vertex_color) {
		// Los colores por vértice llegan en sRGB: pasarlos a lineal o todo sale lavado.
		vec3 v = COLOR.rgb;
		c *= mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045)));
	}
	// Pintado: manchas, polvo y suciedad (lo que tiene luz propia, menos).
	c = art_paint(c, v_wpos, normalize(v_wnrm), art_style * (1.0 - 0.6 * step(0.01, self_light)));
	c = gloss_tint(c, NORMAL, VIEW, INV_VIEW_MATRIX, UV.y);
	v_gloss = UV.y * gloss_map;
	ALBEDO = c;
	EMISSION = c * self_light + doom_ember(v_wpos, c);
	ALBEDO *= doom_char(v_wpos);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl_raw = dot(NORMAL, LIGHT);
	float ndl = clamp(ndl_raw, 0.0, 1.0) * ATTENUATION;
	float q = floor(ndl * bands + 0.35) / bands;
	// Pintado: degradado suave con el terminador ancho y un brillo mate de pintura gastada.
	float soft = art_soft_diffuse(ndl_raw) * ATTENUATION;
	q = mix(q, soft, art_style);
	DIFFUSE_LIGHT += q * LIGHT_COLOR / PI;
	if (art_style > 0.0) {
		vec3 hv = normalize(LIGHT + VIEW);
		float sp = pow(clamp(dot(NORMAL, hv), 0.0, 1.0), 18.0) * 0.12 * sheen * ATTENUATION;
		SPECULAR_LIGHT += sp * art_style * LIGHT_COLOR;
	}
	SPECULAR_LIGHT += gloss_light(NORMAL, LIGHT, VIEW, v_gloss) * ATTENUATION * LIGHT_COLOR;
	if (rim > 0.0) {
		float r = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		DIFFUSE_LIGHT += step(0.72, r) * step(0.2, ndl) * rim * rim_color.rgb * LIGHT_COLOR / PI;
	}
}
