shader_type canvas_item;
// Distorsión del valle (`ScreenDistortion`), sólo sobre la vista del mundo (la magia, las manos y
// el HUD van encima sin deformar). Todo en UV de pantalla con el aspecto corregido; el valle está
// a baja resolución con escalado nítido, así que el aire "tiembla" a píxel entero, como el resto del arte.
// - Burbuja de choque: una esfera que crece desde el golpe; dentro la imagen se abomba (lente) y
//   el frente refracta con un filo de color (aberración cromática).
// - Calor: el aire ondula sobre el fuego (Bola de Fuego en vuelo, fuego que arde, Meteoro).
// - Vacío: la Gravedad y la Supernova chupan la imagen hacia su centro y la retuercen.

#include "res://fx/pixel_snap/sharp_sample.gdshaderinc"

const int MAX_SHOCKS = 4;
const int MAX_HEAT = 6;
const int MAX_PINCH = 2;

// xy centro (UV), z radio (alturas de pantalla), w fuerza (0..1).
uniform vec4 shocks[MAX_SHOCKS];
// xy centro, z radio, w fuerza.
uniform vec4 heats[MAX_HEAT];
// xy centro, z radio, w fuerza (negativa: empuja hacia fuera).
uniform vec4 pinches[MAX_PINCH];
uniform float aspect = 1.7778;
uniform float clock = 0.0;
// Lo que le falta al giro redondeado de la cámara del valle (PixelSnapCamera, en UV).
uniform vec2 shift_uv = vec2(0.0);
uniform vec2 low_res = vec2(640.0, 360.0);

float wobble(vec2 p, float t) {
	return sin(p.x * 1.7 + t * 1.3 + sin(p.y * 2.3 - t * 0.7))
		+ 0.6 * sin(p.y * 3.1 - t * 2.1 + sin(p.x * 1.1 + t));
}

void fragment() {
	vec2 asp = vec2(aspect, 1.0);
	vec2 uv = UV;
	vec2 disp = vec2(0.0);
	float fringe = 0.0;
	vec2 fringe_dir = vec2(0.0);

	for (int i = 0; i < MAX_SHOCKS; i++) {
		vec4 s = shocks[i];
		if (s.w <= 0.0) {
			continue;
		}
		vec2 d = (uv - s.xy) * asp;
		float r = length(d);
		vec2 n = r > 0.0001 ? d / r : vec2(0.0);
		float R = max(s.z, 0.001);
		// Frente: un anillo fino que refracta hacia fuera.
		float w = 0.02 + R * 0.12;
		float front = exp(-pow((r - R) / w, 2.0));
		// Dentro: lente que abomba (la imagen se acerca al centro, como mirar por una gota).
		float inside = 1.0 - smoothstep(R * 0.6, R, r);
		float bulge = inside * (r / R) * (1.0 - r / R) * 4.0;
		disp -= n / asp * (front * 0.028 + bulge * 0.012) * s.w;
		fringe += front * s.w;
		fringe_dir += n * front * s.w;
	}

	for (int i = 0; i < MAX_HEAT; i++) {
		vec4 h = heats[i];
		if (h.w <= 0.0) {
			continue;
		}
		vec2 d = (uv - h.xy) * asp;
		float R = max(h.z, 0.001);
		// Columna de aire caliente: más alta que ancha y más fuerte encima del fuego.
		vec2 q = d / vec2(R, R * 1.8);
		q.y += 0.35;
		float k = exp(-dot(q, q) * 1.6) * h.w;
		vec2 p = uv * vec2(aspect, 1.0) * 60.0 / max(R * 6.0, 0.6);
		float t = clock * 6.0;
		vec2 o = vec2(wobble(p, t), wobble(p.yx + 3.7, t * 1.2 + 1.0) * 1.4);
		disp += o * k * 0.0045;
	}

	for (int i = 0; i < MAX_PINCH; i++) {
		vec4 p = pinches[i];
		if (p.w == 0.0) {
			continue;
		}
		vec2 d = (uv - p.xy) * asp;
		float r = length(d);
		float R = max(p.z, 0.001);
		float k = exp(-pow(r / R, 2.0) * 1.4);
		// Tira hacia el centro (muestrea más lejos) y retuerce.
		float ang = p.w * k * 0.9;
		mat2 rot = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
		vec2 twisted = rot * d * (1.0 + p.w * k * 0.35);
		disp += (twisted - d) / asp;
	}

	uv += disp;
	uv = clamp(uv - shift_uv, vec2(0.5) / low_res, vec2(1.0) - vec2(0.5) / low_res);
	vec4 col = texture(TEXTURE, sharp_uv(uv, low_res));
	if (fringe > 0.02) {
		// Filo de color en el frente de la burbuja (rojo fuera, azul dentro), a píxel entero.
		vec2 fd = normalize(fringe_dir + vec2(0.0001)) / asp * TEXTURE_PIXEL_SIZE.y * low_res.y;
		float a = clamp(fringe, 0.0, 1.0) * 0.0035;
		col.r = texture(TEXTURE, uv + fd * a).r;
		col.b = texture(TEXTURE, uv - fd * a).b;
	}
	COLOR = col;
}
