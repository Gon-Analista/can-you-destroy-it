// DOOM arranca el valle: lo que está dentro del frente sube en remolino hasta el agujero negro.
// Lo usan los shaders del mundo al final de `vertex()`; con DOOM apagado no cuesta nada.
// `doom_hole`: xyz centro del agujero (mundo), w avance del frente (0 = apagado, 1 = no queda nada).
global uniform vec4 doom_hole;

// Metros que recorre el frente y lo ancha que es la rampa.
const float DOOM_REACH = 1150.0;
const float DOOM_RAMP = 120.0;

// Cuánto se ha llevado ya el punto `p` (0 = en su sitio, 1 = dentro).
float doom_taken(vec3 p) {
	vec2 flat_to = p.xz - doom_hole.xz;
	float d = length(flat_to);
	// El borde no es un círculo: entra a lenguas.
	float tongue = sin(p.x * 0.11 + p.z * 0.05) * 9.0 + sin(p.z * 0.17 - p.x * 0.07) * 7.0
		+ sin((p.x + p.z) * 0.43) * 3.0;
	return clamp((doom_hole.w * DOOM_REACH - d - tongue) / (DOOM_RAMP + d * 0.55), 0.0, 1.0);
}

vec3 doom_warp(vec3 p) {
	float k = doom_taken(p);
	if (k <= 0.0) {
		return p;
	}
	vec3 rel = p - doom_hole.xyz;
	// Primero se levanta, luego gira cada vez más deprisa y se estira hacia dentro.
	float lift = k * k;
	float close_in = pow(1.0 - k, 0.75);
	float a = lift * 5.5;
	float c = cos(a);
	float s = sin(a);
	rel.xz = mat2(vec2(c, s), vec2(-s, c)) * rel.xz * close_in;
	rel.y *= 1.0 - pow(k, 1.7);
	return doom_hole.xyz + rel;
}

vec3 doom_pull(vec3 v, mat4 model) {
	if (doom_hole.w <= 0.0) {
		return v;
	}
	vec3 p = doom_warp((model * vec4(v, 1.0)).xyz);
	return (inverse(model) * vec4(p, 1.0)).xyz;
}

// Brasa de lo arrancado: se enciende al levantarse y se abre en grietas de magma. `p`: sitio original
// (mundo, antes de `doom_pull`); `c`: color lineal del material.
vec3 doom_ember(vec3 p, vec3 c) {
	if (doom_hole.w <= 0.0) {
		return vec3(0.0);
	}
	float k = doom_taken(p);
	float a = sin(p.x * 0.33 + sin(p.z * 0.27 + p.y * 0.2) * 2.1);
	float b = sin(p.z * 0.29 + sin(p.x * 0.23 - p.y * 0.17) * 2.3);
	float crack = 1.0 - smoothstep(0.0, 0.16, min(abs(a), abs(b)));
	float tone = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 lit = tone * vec3(1.5, 0.42, 0.16) * smoothstep(0.0, 0.25, k);
	return lit + vec3(2.4, 0.42, 0.04) * crack * smoothstep(0.03, 0.3, k);
}

// Lo que queda del color de siempre: lo arrancado se carboniza.
float doom_char(vec3 p) {
	return doom_hole.w <= 0.0 ? 1.0 : 1.0 - 0.75 * smoothstep(0.0, 0.2, doom_taken(p));
}
