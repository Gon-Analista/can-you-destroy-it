// Luz de las nubes esculpidas (tools/sky_clouds.py): cada píxel trae cuánta luz le llega desde
// seis lados, así que el sol o la luna las iluminan estén donde estén. La usan el cielo
// (sky.gdshader) y las nubes sueltas (cloud.gdshader); los colores los reparte DayNight.

// a: R derecha, G arriba, B izquierda, A cobertura. b: R de frente, G desde detrás, B abajo.
uniform sampler2D clouds_a : filter_linear, repeat_enable;
uniform sampler2D clouds_b : filter_linear, repeat_enable;
uniform vec4 cloud_lit : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform vec4 cloud_shade : source_color = vec4(0.42, 0.5, 0.78, 1.0);
// Color del borde que se enciende con el sol (o la luna) detrás.
uniform vec4 cloud_rim : source_color = vec4(1.0, 0.93, 0.8, 1.0);
// El astro que manda (sol de día, luna de noche), dirección desde la cámara.
uniform vec3 light_dir = vec3(0.3, 0.6, -0.7);

// `d`: dirección en la que se mira. `quant`: 0 = pintado, 1 = tres tonos (pixel art) con `dither`.
vec3 cloud_color(vec3 a, vec3 b, vec3 d, float quant, float dither) {
	vec3 right = normalize(cross(d, vec3(0.0, 1.0, 0.0)) + vec3(1e-5));
	vec3 up = cross(right, d);
	vec3 l = vec3(dot(light_dir, right), dot(light_dir, up), dot(light_dir, d));
	vec3 w = l * l;
	float lit = w.x * (l.x > 0.0 ? a.r : a.b) + w.y * (l.y > 0.0 ? a.g : b.b)
		+ w.z * (l.z > 0.0 ? b.g : b.r);
	// Algo de luz del cielo desde arriba siempre: modela los bollos aunque el sol esté detrás.
	lit = lit * 0.8 + a.g * 0.2;
	float k = smoothstep(0.16, 0.8, lit);
	k = mix(k, floor(k * 3.0 + 0.25 + dither * 0.5) / 3.0, quant);
	vec3 c = mix(cloud_shade.rgb * (0.62 + 0.25 * b.r + 0.35 * a.g), cloud_lit.rgb, k);
	float behind = pow(max(l.z, 0.0), 6.0);
	return c + cloud_rim.rgb * behind * b.g * b.g * 0.38;
}
