// El dibujo de la piel de los de la horda (escamas, pelo, piedra...), en su espacio en reposo: va pegado
// a la piel y se dobla con ella. Qué dibujo toca, en el alfa del color (`PAT` de tools/blender/horde_rig.py).

float skin_cells(vec3 p, out float edge) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	float id = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				float h = art_hash13(i + g);
				vec3 o = g + 0.25 + 0.5 * vec3(h, fract(h * 17.3), fract(h * 57.7)) - f;
				float d = dot(o, o);
				if (d < a) {
					b = a;
					a = d;
					id = h;
				} else if (d < b) {
					b = d;
				}
			}
		}
	}
	edge = sqrt(b) - sqrt(a);
	return id;
}

// Multiplicador del color (1 = nada). `k` se apaga de lejos.
float skin_detail(int kind, vec3 p, vec3 n, float k, inout float gloss) {
	float m = 1.0;
	if (kind == 1) {
		// Escamas: placas con el canto claro y la junta oscura.
		float e;
		float id = skin_cells(p * vec3(21.0, 17.0, 21.0), e);
		m = mix(0.62, 1.0, smoothstep(0.02, 0.2, e)) * (0.9 + 0.24 * id);
		m += 0.12 * smoothstep(0.35, 0.6, e);
		gloss = max(gloss, 0.45 * smoothstep(0.1, 0.4, e));
	} else if (kind == 2) {
		// Pelo: hebras hacia abajo, en mechones.
		float hair = art_noise3(p * vec3(62.0, 15.0, 62.0));
		float lock = art_noise3(p * vec3(19.0, 8.0, 19.0) + 4.0);
		m = 0.74 + 0.36 * hair + 0.22 * lock;
	} else if (kind == 3) {
		// Piedra: grano y grietas.
		float e;
		float id = skin_cells(p * 7.5 + art_noise3(p * 14.0) * 0.55, e);
		m = mix(0.55, 1.0, smoothstep(0.0, 0.07, e)) * (0.9 + 0.2 * id);
		m *= 0.86 + 0.28 * art_noise3(p * 55.0);
	} else if (kind == 4) {
		// Veta de madera y cuero.
		m = 0.8 + 0.4 * art_noise3(p * vec3(16.0, 48.0, 16.0) + art_noise3(p * 9.0) * 3.0);
	} else if (kind == 5) {
		// Piel curtida: poros y arrugas suaves.
		float e;
		skin_cells(p * 30.0, e);
		m = mix(0.84, 1.03, smoothstep(0.0, 0.22, e)) * (0.88 + 0.24 * art_noise3(p * 11.0));
	} else if (kind == 6) {
		// Hierro: arañazos y abolladuras.
		float dent = art_noise3(p * 17.0);
		m = 0.8 + 0.3 * dent + 0.16 * art_noise3(p * vec3(9.0, 95.0, 9.0));
		gloss = max(gloss, 0.5 + 0.5 * dent);
	} else if (kind == 7) {
		// Gelatina: burbujas dentro y vetas claras.
		float e;
		float id = skin_cells(p * 9.0, e);
		m = 0.94 + 0.22 * smoothstep(0.45, 0.75, e) * step(0.45, id) + 0.12 * art_noise3(p * 5.0);
	}
	return mix(1.0, m, k);
}
