shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Efectos de carga en las manos 3D (HandChargeFx): todas las formas van en una sola malla y
// `UV2.x` dice cuál es. Bordes nítidos y dos tonos, como el resto de la magia pintada.
// Escribe poca opacidad: es luz, y las manos se recortan con el alfa de este mismo visor.

const int SPARK = 0;
const int FLAME = 1;
const int THREAD = 2;
const int RUNES = 3;

varying flat int v_kind;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Todo se dibuja un poco por detrás de su sitio, sin cambiar dónde ni de qué tamaño se ve (se
// empuja a lo largo del rayo de la cámara, que está en el origen): así los dedos y la palma tapan
// las llamas, chispas y aros que les caen detrás (el equipo, 2026-12-22: los brillos de carga
// fuertes se ponían delante de las manos y molestaban).
uniform float behind = 0.06;

void vertex() {
	v_kind = int(UV2.x + 0.5);
	vec3 view = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view *= 1.0 + behind / max(length(view), 0.001);
	POSITION = PROJECTION_MATRIX * vec4(view, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float body = 0.0;
	float core = 0.0;
	if (v_kind == SPARK) {
		// Destello de cuatro puntas.
		vec2 a = abs(p);
		float star = 1.0 - smoothstep(0.55, 0.75, pow(a.x, 0.5) + pow(a.y, 0.5));
		float dot_mask = 1.0 - smoothstep(0.2, 0.32, length(p));
		core = max(star, dot_mask);
		body = max(core, (1.0 - smoothstep(0.0, 1.0, length(p))) * 0.35);
	} else if (v_kind == FLAME) {
		// Lengua de fuego: UV.y 0 abajo, 1 en la punta; UV2.y es su semilla.
		float h = UV.y;
		float wob = (noise(vec2(UV2.y * 17.0, h * 2.5 - TIME * 3.2)) - 0.5) * h * 1.1;
		float width = 0.62 * sqrt(clamp(h * 5.0, 0.0, 1.0)) * (1.0 - h);
		float d = width - abs(p.x + wob);
		body = smoothstep(0.0, 0.05, d) * 0.9;
		core = smoothstep(0.2, 0.26, d - h * 0.2);
	} else if (v_kind == THREAD) {
		// Hilo de energía: pulsos que corren a lo largo de UV.x.
		float d = abs(p.y);
		float run = 0.45 + 0.55 * smoothstep(0.3, 0.7, noise(vec2(UV.x * 5.0 - TIME * 6.0, UV2.y * 31.0)));
		core = (1.0 - smoothstep(0.16, 0.3, d)) * run;
		body = max(core, (1.0 - smoothstep(0.1, 1.0, d)) * 0.3 * run);
	} else {
		// Banda de runas: dos filos y glifos de 3x4 entre ellos.
		float edge = step(0.86, abs(p.y));
		vec2 g = vec2(UV.x * 96.0, UV.y * 10.0 - 2.0);
		vec2 cell = vec2(floor(g.x / 6.0), UV2.y);
		vec2 q = floor(vec2(mod(g.x, 6.0), g.y));
		float glyph = 0.0;
		if (q.x >= 1.0 && q.x <= 4.0 && q.y >= 0.0 && q.y <= 5.0) {
			// Trazo recto con dos patas: lee como runa y no como ruido.
			float stem = step(abs(q.x - 1.0 - floor(hash(cell) * 3.0)), 0.1);
			float leg = step(abs(q.y - floor(hash(cell + 3.0) * 5.0)), 0.1);
			float leg2 = step(abs(q.y - floor(hash(cell + 9.0) * 5.0)), 0.1);
			glyph = max(stem, max(leg, leg2));
		}
		core = max(edge * 0.8, glyph);
		body = max(core, 0.22);
	}
	// El color de vértice llega en sRGB. Cuerpo del color del hechizo; núcleo, casi blanco.
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	// El núcleo aclara sin perder el tono (el naranja va a amarillo, no a rosa).
	vec3 hot = mix(pow(tint, vec3(0.35)), vec3(1.0), 0.3);
	vec3 col = mix(tint, hot, core * (v_kind == RUNES ? 0.25 : 0.9));
	float a = clamp(body, 0.0, 1.0) * COLOR.a;
	// El visor se mezcla ya en sRGB: el alfa se aplica en esa curva o lo tenue sale lechoso.
	ALBEDO = col * pow(a, 2.2);
	ALPHA = a * 0.75;
}
