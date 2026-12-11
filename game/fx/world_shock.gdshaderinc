// Ondas de choque de los hechizos sobre las plantas (`WorldReactions`): hasta cuatro a la vez.
// `world_shock_N`: xyz centro (mundo), w radio del frente (m). `world_shock_k`: fuerza de cada una.
global uniform vec4 world_shock_0;
global uniform vec4 world_shock_1;
global uniform vec4 world_shock_2;
global uniform vec4 world_shock_3;
global uniform vec4 world_shock_k;

vec2 shock_one(vec3 p, vec4 s, float k) {
	if (k <= 0.0) {
		return vec2(0.0);
	}
	vec2 d = p.xz - s.xz;
	float r = length(d);
	if (r < 0.001) {
		return vec2(0.0);
	}
	// El frente aplasta hacia fuera al pasar; detrás, las plantas vuelven con un vaivén.
	float w = 2.0 + s.w * 0.08;
	float front = exp(-pow((r - s.w) / w, 2.0));
	float behind = (1.0 - smoothstep(s.w - w, s.w, r)) * exp(-(s.w - r) * 0.06);
	float sway = behind * sin((s.w - r) * 0.35) * 0.45;
	return d / r * k * (front + sway);
}

// Empuje horizontal (mundo, en unidades de "doblez") en el punto `p`.
vec2 world_shock_push(vec3 p) {
	return shock_one(p, world_shock_0, world_shock_k.x)
		+ shock_one(p, world_shock_1, world_shock_k.y)
		+ shock_one(p, world_shock_2, world_shock_k.z)
		+ shock_one(p, world_shock_3, world_shock_k.w);
}

// Dobla el vértice `v` (espacio del modelo, la base en y = 0) con el empuje del punto de anclaje
// `origin` (mundo). `stiffness`: cuánto se dobla por unidad de altura al cuadrado.
vec3 world_shock_bend(vec3 v, vec3 origin, mat4 model, float stiffness) {
	vec2 push = world_shock_push(origin);
	if (dot(push, push) < 0.000001) {
		return v;
	}
	vec3 lp = (inverse(model) * vec4(push.x, 0.0, push.y, 0.0)).xyz;
	float h = max(v.y, 0.0);
	float amt = h * h * stiffness;
	v.xz += lp.xz * amt;
	v.y -= length(lp.xz) * amt * 0.35;
	return v;
}
