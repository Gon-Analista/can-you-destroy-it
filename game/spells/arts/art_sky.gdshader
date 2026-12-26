shader_type spatial;
// El cielo de un Arte: una bóveda alrededor de la cámara que se abre desde `focus` y tapa el cielo del
// valle (sólo el cielo: el cristal y las montañas la tapan a ella). `mode`: 0 vacío resquebrajado
// (Corte), 1 eclipse en llamas (Forja), 2 noche estrellada con la Vía Láctea (Constelación), 3 aurora
// boreal (Dragón), 4 cielo de roca con vetas de oro (Titán), 5 el ojo del huracán visto desde abajo
// (Huracán). Va detrás del resto de la magia.
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_front, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform int mode = 0;
uniform vec4 color : source_color = vec4(0.7, 0.4, 1.0, 1.0);
uniform vec4 hot : source_color = vec4(1.0);
// 0..1: cuánto cielo ha tapado y, aparte, un fogonazo del remate.
uniform float amount = 0.0;
uniform float flash = 0.0;
uniform float clock = 0.0;
// Cuánto se ve reflejado en el cristal.
uniform float reflection = 0.7;
// Sólo la noche (2): 0..1, el cielo gira alrededor de `focus` y se arma una galaxia.
uniform float whirl = 0.0;
// 0..1: el cielo se apaga (las estrellas, las últimas).
uniform float dim = 0.0;
// Modo 5: lo que ha girado la tormenta (rad); lo mueve el Arte.
uniform float turn = 0.0;
// Modo 5: 0..1, lo que la tormenta ha tomado el color de un hechizo (0: nubes y cielo de verdad).
uniform float tinted = 0.0;
uniform vec3 focus = vec3(0.0, 0.5, -0.8);

// Las manos son sprites del valle y no están en su profundidad: su silueta llega aparte.
global uniform sampler2D hands_mask : filter_nearest;
global uniform float hands_mask_on;

varying vec3 dir;

void vertex() {
	dir = normalize(VERTEX);
}

float stars(vec3 d, float scale, float cut) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	float h = hd_hash(cell);
	float near = length(fract(p) - 0.5);
	return step(cut, h) * smoothstep(0.42, 0.0, near) * (0.55 + 0.45 * sin(clock * 5.0 + h * 90.0));
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 f = normalize(focus);
	float away = acos(clamp(dot(d, f), -1.0, 1.0)) / PI;
	float n = hd_fbm(d * 3.0 + vec3(0.0, clock * 0.05, 0.0));
	// Se abre desde el foco con el borde rasgado y encendido.
	float front = amount * 1.35 - away - (n - 0.5) * 0.22;
	float open = smoothstep(0.0, 0.03, front);
	float rim = exp(-pow(front / 0.035, 2.0)) * (1.0 - smoothstep(0.9, 1.0, amount));
	vec3 c;
	if (mode == 0) {
		c = color.rgb * (0.03 + 0.3 * pow(n, 2.5));
		float ridge = 1.0 - abs(hd_noise(d * 4.5 + n * 0.8) * 2.0 - 1.0);
		float crack = smoothstep(0.955, 0.995, ridge);
		c += (hot.rgb * crack * 1.3 + color.rgb * smoothstep(0.8, 1.0, ridge) * 0.35) * (0.8 + flash);
		c += hot.rgb * stars(d, 55.0, 0.965);
	} else if (mode == 1) {
		vec3 side = normalize(cross(f, vec3(0.0, 1.0, 0.01)));
		float a = atan(dot(d, cross(f, side)), dot(d, side));
		float flow = hd_fbm(vec3(cos(a) * 4.0, sin(a) * 4.0, away * 5.0 - clock * 0.9));
		float beam = smoothstep(0.42, 0.75, flow) * exp(-away * 3.2);
		c = mix(vec3(0.05, 0.01, 0.03), color.rgb * 0.28, exp(-away * 4.0));
		c += color.rgb * beam * 1.1 + hot.rgb * beam * beam * exp(-away * 7.0);
		c += color.rgb * smoothstep(0.5, 0.75, n) * 0.18;
	} else if (mode == 2) {
		float band = exp(-pow(dot(d, normalize(vec3(0.55, 0.6, 0.35))) / 0.2, 2.0));
		c = mix(vec3(0.012, 0.016, 0.07), vec3(0.06, 0.05, 0.2), clamp(d.y + 0.2, 0.0, 1.0));
		c += (color.rgb * 0.28 + vec3(0.16, 0.12, 0.4)) * band * pow(n, 1.5) * 0.95;
		c += hot.rgb * (stars(d, 70.0, 0.95 - band * 0.05) + stars(d, 32.0, 0.975) * 1.6) * (1.0 - 0.6 * whirl);
		if (whirl > 0.001) {
			vec3 gx = normalize(cross(f, vec3(0.35, 0.1, 1.0)));
			float a = atan(dot(d, cross(f, gx)), dot(d, gx));
			// Dos brazos en espiral de polvo y luz, y el núcleo.
			float wind = a * 2.0 + log(away + 0.02) * 5.5 + clock * (0.5 + 1.6 * whirl);
			float dust = hd_fbm(vec3(d.xz * 7.0 + d.y * 3.0, clock * 0.12));
			float arm = pow(0.5 + 0.5 * cos(wind), 2.0) * (0.35 + 1.1 * dust);
			float disc = exp(-away * 5.0) * smoothstep(0.0, 0.05, away);
			vec3 tone = mix(vec3(0.45, 0.25, 1.0), color.rgb, exp(-away * 9.0));
			c += tone * arm * disc * 1.8 * whirl + vec3(0.1, 0.3, 0.8) * (1.0 - arm) * disc * 0.35 * whirl;
			// Trazas de estrella: el cielo gira tan deprisa que cada una deja su arco.
			float lane = floor(away * 260.0);
			float seed = hd_hash(vec3(lane, 3.0, 8.0));
			float at = fract(a / TAU + seed * 7.0 - clock * (0.02 + 0.05 * whirl));
			float len = (0.04 + 0.3 * seed) * whirl;
			float arc = smoothstep(1.0 - len, 1.0, at) * smoothstep(0.5, 0.15, abs(fract(away * 260.0) - 0.5));
			c += mix(vec3(0.6, 0.75, 1.0), hot.rgb, seed) * arc * step(0.55, hd_hash(vec3(lane, 1.0, 2.0))) * 0.8 * whirl;
		}
		// Esferas armilares: tres círculos finísimos que giran despacio.
		for (int i = 0; i < 3; i++) {
			float t = clock * (0.12 + 0.05 * float(i)) + float(i) * 2.1;
			vec3 axis = normalize(vec3(sin(t), 0.7 + 0.3 * float(i), cos(t)));
			float ring = exp(-pow((dot(d, axis) - 0.25 * float(i)) / 0.004, 2.0));
			c += color.rgb * ring * 0.7;
		}
	} else if (mode == 4) {
		// La bóveda de una caverna sin fin: estratos que ondulan, vetas de oro y polvo que sube.
		float h = d.y * 5.0 + hd_fbm(d * 2.2 + 3.0) * 2.4 + clock * 0.06;
		float layer = fract(h);
		float tone = hd_hash(vec3(floor(h), 3.0, 7.0));
		c = mix(vec3(0.05, 0.022, 0.03), vec3(0.24, 0.105, 0.045), tone * 0.7 + 0.3 * n);
		c *= 0.45 + 0.75 * smoothstep(0.0, 0.25, layer);
		c += color.rgb * exp(-max(d.y, 0.0) * 7.0) * 0.38;
		float ridge = 1.0 - abs(hd_noise(d * 5.0 + n * 1.3) * 2.0 - 1.0);
		float vein = smoothstep(0.965, 1.0, ridge) * 0.3 * (0.55 + 0.45 * sin(clock * 2.0 + n * 18.0));
		c += (hot.rgb * vein + color.rgb * smoothstep(0.85, 1.0, ridge) * 0.06) * (0.75 + flash);
		c += hot.rgb * stars(d + vec3(0.0, -clock * 0.012, 0.0), 46.0, 0.975) * 0.8;
	} else if (mode == 5) {
		// Los brazos se enroscan hacia el ojo (`focus`): cuanto más cerca, más deprisa y más prietos.
		vec3 side = normalize(cross(f, vec3(0.31, 0.2, 0.93)));
		vec3 other = cross(f, side);
		float r = away * 3.1415927;
		float a = atan(dot(d, other), dot(d, side)) + log(r + 0.05) * 2.6 - turn * (0.35 + 0.65 / (1.0 + r * 5.0));
		vec3 q = vec3(cos(a) * 1.7, sin(a) * 1.7, r * 5.5);
		float cloud = hd_fbm(q + vec3(0.0, 0.0, 4.0));
		float arms = 0.5 + 0.5 * sin(a * 4.0 + cloud * 5.0);
		float thick = clamp(cloud * 0.95 + arms * 0.4 - 0.12, 0.0, 1.0);
		vec3 dark = mix(vec3(0.006, 0.02, 0.04), color.rgb * 0.045, tinted);
		vec3 pale = mix(mix(vec3(0.14, 0.27, 0.31), color.rgb * 0.3, tinted), color.rgb * 0.62, exp(-r * 1.6));
		c = mix(dark, pale, smoothstep(0.35, 0.8, thick));
		// El ojo: cielo limpio dentro y una pared de luz alrededor.
		float eye = 1.0 - smoothstep(0.085, 0.11, r);
		c = mix(c, mix(vec3(0.16, 0.42, 0.62), color.rgb * 0.75 + hot.rgb * 0.2, tinted), eye);
		c += hot.rgb * exp(-pow((r - 0.115) / 0.022, 2.0)) * (0.5 + 0.35 * cloud);
		c += color.rgb * exp(-r * 4.5) * 0.4 * thick;
	} else {
		c = mix(vec3(0.01, 0.05, 0.1), vec3(0.01, 0.02, 0.08), clamp(d.y, 0.0, 1.0));
		float a = atan(d.x, d.z) * 3.0;
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float base = 0.16 + 0.17 * fi + 0.09 * sin(a * (1.0 + 0.4 * fi) + clock * (0.35 + 0.1 * fi) + fi * 2.0);
			float h = d.y - base;
			float folds = 0.45 + 0.55 * hd_noise(vec3(a * 5.0 + fi * 9.0, clock * 0.7, fi));
			float veil = smoothstep(0.0, 0.02, h) * exp(-max(h, 0.0) * 6.5) * folds;
			vec3 tone = mix(vec3(0.15, 1.0, 0.65), mix(color.rgb, vec3(0.6, 0.35, 1.0), clamp(h * 4.0, 0.0, 1.0)), 0.35 + 0.2 * fi);
			c += tone * veil * 0.62;
		}
		c += hot.rgb * stars(d, 60.0, 0.97) * 0.8;
	}
	c = mix(c, c * c * 0.35, dim);
	c += hot.rgb * rim * 1.4 + mix(color.rgb, hot.rgb, 0.4) * flash * (0.25 + 0.9 * exp(-away * 5.0));
	// El cristal hace de espejo: de cerca llena casi todo el cielo, así que el Arte se refleja en él.
	float sky = 1.0;
	float mirror = 0.0;
	if (world_depth_on > 0.5) {
		float far = world_scene_distance(SCREEN_UV, INV_PROJECTION_MATRIX);
		sky = smoothstep(420.0, 640.0, far);
		mirror = reflection * smoothstep(22.0, 60.0, far) * smoothstep(-0.02, 0.06, d.y);
	}
	float a = max(open, rim);
	if (hands_mask_on > 0.5) {
		a *= 1.0 - texture(hands_mask, SCREEN_UV - world_view_shift).a;
	}
	ALBEDO = c * a * max(sky, mirror);
	ALPHA = a * max(sky * 0.97, mirror * 0.45);
}
