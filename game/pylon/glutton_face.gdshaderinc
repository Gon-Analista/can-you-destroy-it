// La cara del Tragón al abrir la boca: la piel se estira de verdad (sube el hocico, baja y se adelanta
// la mandíbula, se apartan los lados y los labios hacen bulto). `bend_face` es la misma cuenta que
// `GluttonBody._bend`, que mueve con ella la nariz, los ojos y los mofletes.
// Boca de saludar (0..1) y boca a lo grande (0..1).
uniform float gape = 0.0;
uniform float gape_wide = 0.0;
// Hueco: centro y semiejes hacia el lado, arriba, abajo y al fondo (0 = cerrada).
uniform vec3 mouth_center = vec3(0.0, 2.56, -1.55);
uniform vec4 mouth_size = vec4(0.0);

// Lo llenos que lleva los mofletes (m: izquierdo, derecho) y el bulto del trago que baja por el cuerpo
// (altura y cuánto abulta, m).
uniform vec2 puff = vec2(0.0);
uniform vec2 gulp = vec2(3.0, 0.0);
// El CHEEK de tools/blender/glutton.py.
const vec3 CHEEK = vec3(0.96, 2.4, -1.12);

vec3 stuffed(vec3 p) {
	vec3 c = CHEEK * vec3(p.x < 0.0 ? -1.0 : 1.0, 1.0, 1.0);
	vec3 d = p - c;
	// Por arriba para antes de los ojos.
	float k = exp(-dot(d, d) / 0.38) * smoothstep(0.12, 0.5, abs(p.x)) * smoothstep(3.15, 2.55, p.y);
	vec3 o = normalize(p - vec3(c.x * 0.45, 2.5, -0.55)) * k * (p.x < 0.0 ? puff.x : puff.y);
	float g = (p.y - gulp.x) / 0.26;
	return o + normalize(vec3(p.x, 0.001, p.z)) * gulp.y * exp(-g * g);
}

vec3 bend_face(vec3 p) {
	vec2 d = p.xy - vec2(0.0, 2.55);
	float front = smoothstep(0.2, -0.9, p.z);
	float up = exp(-(d.x * d.x / 0.9 + (d.y - 0.4) * (d.y - 0.4) / 0.55)) * front;
	float down = exp(-(d.x * d.x / 0.6 + (d.y + 0.45) * (d.y + 0.45) / 0.3)) * front;
	float ax = abs(d.x);
	float side = exp(-(d.y * d.y / 0.6 + (ax - 0.7) * (ax - 0.7) / 0.5)) * front;
	return stuffed(p) + vec3(
		sign(d.x) * smoothstep(0.0, 0.4, ax) * side * (0.05 * gape + 0.35 * gape_wide),
		up * (0.16 * gape + 0.62 * gape_wide) - down * (0.34 * gape + 0.25 * gape_wide),
		-up * 0.1 * gape - down * (0.2 * gape + 0.15 * gape_wide)
	);
}

// Altura de la raya negra (malla Smile de tools/blender/glutton.py) cada 0,05 m desde el centro, en la
// piel sin estirar: la boca nunca se abre por encima de ella, salvo a lo grande.
const float SMILE_Y[9] = { 2.640, 2.581, 2.539, 2.517, 2.511, 2.515, 2.530, 2.574, 2.640 };

float lip_top(float x) {
	float k = min(abs(x), 0.399) / 0.05;
	int i = int(k);
	return mix(SMILE_Y[i], SMILE_Y[i + 1], fract(k)) + max(gape_wide - 0.08, 0.0) * 8.0;
}

// Menor que 1 dentro del óvalo de la boca (por arriba lo corta además `lip_top`).
float mouth_hole(vec3 p) {
	if (mouth_size.z < 0.004) {
		return 10.0;
	}
	vec3 d = p - mouth_center;
	return length(d / vec3(mouth_size.x, d.y > 0.0 ? mouth_size.y : mouth_size.z, mouth_size.w));
}
