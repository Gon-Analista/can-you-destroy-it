shader_type canvas_item;
// Desde el espacio: tus sellos abren el agujero negro, que se come el planeta y luego a ti. Todo
// sale de seguir cada
// rayo a pasos: se dobla cerca del agujero, choca con el planeta (que se vacía por el lado que
// mira al agujero, con el manto al aire) y cruza el río de roca y el disco. Se dibuja en una
// ventana pequeña fija (`Doom.SPACE_SIZE`), así cuesta lo mismo en cualquier pantalla.

#include "res://ending/doom/black_hole.gdshaderinc"
#include "res://ending/doom/doom_seal.gdshaderinc"

// Segundos desde que empieza la toma y lo que dura cada parte.
uniform float clock = 0.0;
// 0 entero .. 1 no queda planeta.
uniform float eaten = 0.0;
// Radio del horizonte.
uniform float rs = 0.25;
uniform vec3 cam_pos = vec3(0.0, 1.0, 7.0);
uniform vec3 cam_x = vec3(1.0, 0.0, 0.0);
uniform vec3 cam_y = vec3(0.0, 1.0, 0.0);
uniform vec3 cam_z = vec3(0.0, 0.0, 1.0);
uniform float zoom = 1.3;
uniform vec3 planet = vec3(-3.0, 0.0, 0.0);
uniform float exposure = 1.0;
// Los sellos del conjuro: ejes, centro, giro y aspecto (radio, dibujado, calor, fuerza). También
// los dobla el agujero.
uniform vec3 seal_x[4];
uniform vec3 seal_y[4];
uniform vec3 seal_at[4];
uniform float seal_spin[4];
uniform vec4 seal_look[4];
// La semilla que se junta en el centro y la onda del nacimiento (radio; 0, no hay).
uniform float seed = 0.0;
uniform float wave = 0.0;

const int STEPS = 120;
const vec3 AX = vec3(1.0, 0.0, 0.0);
const vec3 AY = vec3(0.0, 0.0, 1.0);
const vec3 SUN = vec3(-0.45, 0.62, 0.64);
const float RIVER_TURNS = 5.2;
const int SEAL_KIND[4] = {0, 1, 2, 0};
// Píxel de pantalla a un metro (medio alto de la imagen = 1).
const float PIXEL = 0.0042;

float fbm(vec3 p) {
	return bh_noise3(p) * 0.55 + bh_noise3(p * 2.1 + 7.0) * 0.28 + bh_noise3(p * 4.3 + 3.0) * 0.17;
}

// Distancia a lo que queda del planeta. `q`: desde su centro; `e`: hacia el agujero.
float planet_sdf(vec3 q, vec3 e, out float crust) {
	float a = dot(q, e);
	// La marea lo estira hacia el agujero.
	float tide = 0.25 + eaten * 0.9;
	vec3 s = q - e * max(a, 0.0) * tide * 0.42;
	float r = length(s);
	crust = r;
	float ball = r - 1.0;
	if (ball > 0.6) {
		return ball * 0.8;
	}
	float front = mix(1.55, -1.25, eaten);
	float jag = (bh_noise3(q * 3.1) - 0.5) * 0.7 + (bh_noise3(q * 8.0) - 0.5) * 0.24;
	float bite = a - front + jag * smoothstep(0.0, 0.12, eaten);
	return max(ball, bite * 0.7) * 0.75;
}

vec3 stars(vec3 d) {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float grid = 70.0 + 60.0 * float(i);
		vec3 g = d * grid;
		vec3 cell = floor(g);
		float h = bh_hash3(cell + float(i) * 91.0);
		if (h > 0.985) {
			vec3 f = fract(g) - 0.5;
			float tone = fract(h * 731.0);
			vec3 tint = mix(vec3(1.0, 0.7, 0.55), vec3(0.75, 0.85, 1.0), tone);
			c += tint * exp(-dot(f, f) * 22.0) * (0.5 + 1.4 * fract(h * 97.0));
		}
	}
	float n = fbm(d * 2.3 + 4.0);
	c += mix(vec3(0.02, 0.004, 0.03), vec3(0.09, 0.015, 0.07), smoothstep(0.42, 0.8, n)) * smoothstep(0.35, 0.8, n);
	return c;
}

vec3 planet_color(vec3 q, vec3 n, vec3 e, float r, vec3 v) {
	float front = mix(1.55, -1.25, eaten);
	float a = dot(q, e);
	float day = clamp(dot(n, normalize(SUN)), 0.0, 1.0);
	day = floor(day * 4.0 + 0.5) / 4.0;
	float ember_side = clamp(dot(n, e), 0.0, 1.0);
	if (r > 0.975) {
		// Corteza: mares, tierra verde como el valle, nieve en los polos y nubes que ya se escapan.
		float land = fbm(q * 2.4 + 11.0);
		vec3 c = mix(vec3(0.03, 0.12, 0.38), vec3(0.05, 0.27, 0.55), smoothstep(0.38, 0.5, land));
		if (land > 0.5) {
			c = mix(vec3(0.09, 0.33, 0.09), vec3(0.36, 0.33, 0.2), smoothstep(0.56, 0.7, land));
		}
		c = mix(c, vec3(0.85, 0.9, 1.0), smoothstep(0.74, 0.82, abs(q.y) + land * 0.18));
		float cloud = fbm(q * vec3(3.0, 6.5, 3.0) + e * clock * 0.25 + 30.0);
		c = mix(c, vec3(0.95), smoothstep(0.55, 0.64, cloud) * 0.85);
		c *= 0.05 + 1.15 * day;
		c += vec3(1.0, 0.3, 0.08) * ember_side * (0.12 + 0.35 * eaten) * (0.4 + land);
		// Grietas de magma, cada vez más lejos del bocado.
		vec3 cell = q * 4.2;
		float crack = abs(bh_noise3(cell) - bh_noise3(cell + 19.0));
		float reach = smoothstep(1.35, 0.0, front - a) * smoothstep(0.02, 0.2, eaten);
		float line = 1.0 - smoothstep(0.0, 0.025 + 0.05 * reach, crack);
		c += bh_ember(0.55 + 0.3 * reach) * line * reach * 2.6;
		// Aire.
		float rim = pow(1.0 - clamp(-dot(n, v), 0.0, 1.0), 3.0);
		return c + vec3(0.25, 0.5, 1.0) * rim * (0.15 + day);
	}
	// Por dentro: corteza oscura, manto naranja y el corazón blanco.
	float deep = 1.0 - r;
	float veins = fbm(q * 7.0 + vec3(0.0, clock * 0.15, 0.0));
	float t = clamp(0.12 + deep * 1.15 + (veins - 0.5) * 0.75, 0.0, 1.0);
	vec3 c = bh_ember(t) * (0.5 + 3.0 * t * t);
	return mix(vec3(0.07, 0.04, 0.035) * (0.4 + day), c, smoothstep(0.03, 0.13, deep));
}

// Río de roca del planeta al agujero: una espiral en el plano del disco. Devuelve lo cerca que
// está `p` de su centro (1 = dentro) y `flow`, la coordenada que corre con él.
float river(vec3 p, out vec2 flow) {
	float r0 = length(planet);
	float r = length(p.xz);
	float along = clamp(log(r0 / max(r, 0.001)), -0.2, 3.0);
	float line = atan(planet.z, planet.x) + along * along * RIVER_TURNS * 0.35;
	float da = atan(p.z, p.x) - line;
	da = atan(sin(da), cos(da));
	float w = mix(0.75, 0.16, smoothstep(0.0, 1.5, along)) * (0.35 + 0.65 * r / r0);
	vec2 off = vec2(da * r, p.y) / w;
	flow = vec2(along * 6.0 - clock * 1.5, da * r / w);
	float ends = smoothstep(-0.1, 0.25, along) * smoothstep(rs * 1.6, rs * 3.0, r);
	return exp(-dot(off, off) * 1.6) * ends;
}

void fragment() {
	vec2 uv = (UV - 0.5) * vec2(2.0 * 16.0 / 9.0, -2.0);
	vec3 v = normalize(cam_x * uv.x + cam_y * uv.y - cam_z * zoom);
	vec3 p = cam_pos;
	vec3 h = cross(p, v);
	float h2 = dot(h, h);
	vec3 e = normalize(-planet);
	float river_k = smoothstep(0.02, 0.2, eaten) * (1.0 - smoothstep(0.93, 1.0, eaten));
	float disk = smoothstep(0.05, 0.75, eaten);
	vec3 light = vec3(0.0);
	float see = 1.0;
	bool gone = length(p) < rs;
	float core = max(rs, 0.05);
	float trip = 0.0;
	// Un poco de ruido en el primer paso: el río no sale a rodajas.
	float jitter = bh_hash(floor(UV * vec2(640.0, 360.0)) + fract(clock) * 13.0);
	for (int i = 0; i < STEPS && see > 0.02 && !gone; i++) {
		float r = length(p);
		if (r < rs) {
			gone = true;
			break;
		}
		if (r > 14.0 && dot(p, v) > 0.0) {
			break;
		}
		float dt = clamp((r - rs * 0.7) * 0.2, core * 0.05, 1.2);
		if (eaten < 0.999) {
			float crust;
			vec3 q = p - planet;
			float d = planet_sdf(q, e, crust);
			if (d < 0.004) {
				vec2 k = vec2(0.012, 0.0);
				float u;
				vec3 n = normalize(vec3(
					planet_sdf(q + k.xyy, e, u) - planet_sdf(q - k.xyy, e, u),
					planet_sdf(q + k.yxy, e, u) - planet_sdf(q - k.yxy, e, u),
					planet_sdf(q + k.yyx, e, u) - planet_sdf(q - k.yyx, e, u)
				));
				light += planet_color(q, n, e, crust, v) * see;
				see = 0.0;
				break;
			}
			dt = min(dt, max(d, 0.006));
			// Halo de aire.
			float air = exp(-max(crust - 1.0, 0.0) * 16.0) * (1.0 - eaten);
			light += vec3(0.12, 0.28, 0.6) * air * dt * 0.8 * see;
		}
		if (river_k > 0.0 && abs(p.y) < 1.3 && r < length(planet) + 0.4) {
			dt = min(dt, 0.09 + abs(p.y) * 0.4);
			vec2 flow;
			float k = river(p + v * dt * (jitter - 0.5), flow);
			if (k > 0.02) {
				float lump = bh_noise3(vec3(flow * vec2(2.2, 2.6), p.y * 7.0 + 5.0));
				float grit = bh_noise3(vec3(flow * vec2(7.0, 8.0), p.y * 20.0));
				float rock = smoothstep(0.62, 0.7, grit) * smoothstep(0.1, 0.4, k);
				float dens = k * smoothstep(0.25, 0.8, lump + k * 0.35) * river_k;
				float heat = clamp(0.12 + 0.5 * lump * lump + 0.55 * rs / r, 0.0, 0.92);
				float alpha = 1.0 - exp(-dens * dt * 9.0);
				vec3 c = bh_ember(heat) * vec3(1.0, 0.8, 0.62) * (0.7 + 1.5 * heat);
				c = mix(c, vec3(0.05, 0.025, 0.02), rock * 0.85);
				light += c * alpha * see;
				see *= 1.0 - alpha;
			}
		}
		v = normalize(v - 1.5 * rs * h2 * p / pow(r, 5.0) * dt);
		vec3 q2 = p + v * dt;
		if (disk > 0.0 && p.y * q2.y < 0.0) {
			vec4 d = bh_disk(mix(p, q2, p.y / (p.y - q2.y)), v, AX, AY, rs, disk, clock);
			light += d.rgb * d.a * see;
			see *= 1.0 - d.a;
		}
		if (seed > 0.0) {
			light += vec3(1.0, 0.55, 0.3) * seed * exp(-r * r * 90.0) * dt * 26.0 * see;
			light += vec3(1.0, 0.12, 0.05) * seed * exp(-r * r * 7.0) * dt * 1.3 * see;
		}
		if (wave > 0.0 && p.y * q2.y < 0.0) {
			float off = length(mix(p, q2, p.y / (p.y - q2.y))) - wave;
			light += vec3(1.0, 0.45, 0.2) * exp(-off * off * 60.0) * 3.0 / (1.0 + wave) * see;
		}
		for (int k = 0; k < 4; k++) {
			vec4 look = seal_look[k];
			if (look.w <= 0.0) {
				continue;
			}
			vec3 n = cross(seal_x[k], seal_y[k]);
			float s0 = dot(p - seal_at[k], n);
			float s1 = dot(q2 - seal_at[k], n);
			if (s0 * s1 < 0.0) {
				vec3 at = mix(p, q2, s0 / (s0 - s1)) - seal_at[k];
				vec2 on = vec2(dot(at, seal_x[k]), dot(at, seal_y[k])) / look.x;
				float far = trip + dt * s0 / (s0 - s1);
				light += doom_seal_light(on, SEAL_KIND[k], seal_spin[k], far * PIXEL / look.x, look.y, look.z)
					* look.w * see;
			}
		}
		trip += dt;
		p = q2;
	}
	if (!gone) {
		light += stars(v) * see;
	}
	light *= exposure;
	// Hombro suave: lo muy brillante se va a blanco sin recortarse.
	light = light * (1.0 + light * 0.12) / (1.0 + light * 0.75);
	COLOR = vec4(pow(light, vec3(0.62)), 1.0);
}
