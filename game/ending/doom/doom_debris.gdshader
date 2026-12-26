shader_type spatial;
// Pedazos de tierra que el remolino de DOOM arranca del suelo. Cada copia lleva su sitio en
// INSTANCE_CUSTOM: xz (m), giro propio y tamaño; el camino es el del valle (`doom_warp`), adelantado.
render_mode diffuse_lambert, specular_disabled, shadows_disabled;

#include "res://ending/doom/doom_pull.gdshaderinc"

uniform float clock = 0.0;

varying float v_hot;

vec3 turn(vec3 p, vec3 axis, float a) {
	return mix(axis * dot(axis, p), p, cos(a)) + cross(axis, p) * sin(a);
}

void vertex() {
	vec3 home = vec3(INSTANCE_CUSTOM.x, MODEL_MATRIX[3].y, INSTANCE_CUSTOM.y);
	float k = doom_taken(home);
	float seed = INSTANCE_CUSTOM.z;
	// Salta del suelo en cuanto le llega el frente y se deshace al entrar.
	float size = INSTANCE_CUSTOM.w * smoothstep(0.0, 0.05, k) * (1.0 - smoothstep(0.75, 0.98, k));
	vec3 axis = normalize(vec3(sin(seed * 17.0), cos(seed * 31.0), sin(seed * 53.0)) + 0.01);
	float a = clock * (0.6 + 1.6 * fract(seed * 7.3)) + seed * 40.0;
	vec3 hop = vec3(sin(seed * 91.0) * 16.0, (0.25 + fract(seed * 3.7)) * 34.0, cos(seed * 77.0) * 16.0);
	vec3 at = doom_warp(home) + hop * sin(min(k * 1.6, 1.0) * PI) ;
	vec3 world = at + turn(VERTEX, axis, a) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = turn(NORMAL, axis, a);
	v_hot = k;
}

void fragment() {
	vec3 v = COLOR.rgb;
	ALBEDO = mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045)));
	EMISSION = vec3(1.0, 0.22, 0.05) * smoothstep(0.45, 0.95, v_hot) * 1.4;
	ROUGHNESS = 1.0;
}

void light() {
	float q = floor(clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * 3.0 + 0.35) / 3.0;
	DIFFUSE_LIGHT += q * ATTENUATION * LIGHT_COLOR / PI;
}
