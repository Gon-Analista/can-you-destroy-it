// El sello de DOOM grabado a fuego en el suelo del valle, pegado al relieve.
// `doom_seal`: xy centro (xz del mundo), z radio (m), w fuerza (0 = apagado).
#include "res://ending/doom/doom_seal.gdshaderinc"
global uniform vec4 doom_seal;

vec3 doom_ground(vec2 at, float dist) {
	if (doom_seal.w <= 0.0) {
		return vec3(0.0);
	}
	vec2 p = (at - doom_seal.xy) / doom_seal.z;
	float r = length(p);
	if (r > 1.0) {
		return vec3(0.0);
	}
	vec3 c = doom_seal_light(p, 0, TIME * 0.12, dist * 0.004 / doom_seal.z, 1.0, 0.4) * 1.6;
	return (c + vec3(0.35, 0.02, 0.01) * (1.0 - r)) * doom_seal.w;
}
