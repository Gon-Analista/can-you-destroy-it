// La cara del Tragón al abrir la boca: la piel se estira de verdad (sube el hocico, baja y se adelanta
// la mandíbula, se apartan los lados y los labios hacen bulto). `bend_face` es la misma cuenta que
// `GluttonBody._bend`, que mueve con ella la nariz, los ojos y los mofletes.
// Boca de saludar (0..1) y boca a lo grande (0..1).
uniform float gape = 0.0;
uniform float gape_wide = 0.0;
// Hueco: centro y semiejes hacia el lado, arriba, abajo y al fondo (0 = cerrada).
uniform vec3 mouth_center = vec3(0.0, 2.56, -1.55);
uniform vec4 mouth_size = vec4(0.0);

vec3 bend_face(vec3 p) {
	vec2 d = p.xy - vec2(0.0, 2.55);
	float front = smoothstep(0.2, -0.9, p.z);
	float up = exp(-(d.x * d.x / 0.9 + (d.y - 0.4) * (d.y - 0.4) / 0.55)) * front;
	float down = exp(-(d.x * d.x / 0.6 + (d.y + 0.45) * (d.y + 0.45) / 0.3)) * front;
	float ax = abs(d.x);
	float side = exp(-(d.y * d.y / 0.6 + (ax - 0.7) * (ax - 0.7) / 0.5)) * front;
	return vec3(
		sign(d.x) * smoothstep(0.0, 0.4, ax) * side * (0.05 * gape + 0.35 * gape_wide),
		up * (0.16 * gape + 0.62 * gape_wide) - down * (0.34 * gape + 0.25 * gape_wide),
		-up * 0.1 * gape - down * (0.2 * gape + 0.15 * gape_wide)
	);
}

// El borde de arriba sigue la "w" de la boca cerrada (la malla Smile).
float lip_wave(float x) {
	float k = min(abs(x), 0.42);
	return (0.055 * cos(k * 15.7) + 0.02) * (1.0 - gape_wide);
}

// Menor que 1 dentro del hueco de la boca.
float mouth_hole(vec3 p) {
	if (mouth_size.z < 0.004) {
		return 10.0;
	}
	vec3 d = p - mouth_center;
	d.y -= lip_wave(d.x) * smoothstep(-0.6, 0.0, d.y / mouth_size.z);
	return length(d / vec3(mouth_size.x, d.y > 0.0 ? mouth_size.y : mouth_size.z, mouth_size.w));
}
