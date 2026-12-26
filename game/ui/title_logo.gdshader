shader_type canvas_item;
// Brillo que cruza el logotipo en diagonal, a píxel entero. Sólo toca lo claro: el contorno no.

uniform float sweep = -100.0;
uniform float width = 12.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float d = floor(at.x) + floor(at.y) * 0.5 - sweep;
	float lum = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	if (d > 0.0 && d < width && lum > 0.3) {
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.98, 0.9), d < width - 4.0 ? 0.6 : 0.3);
	}
}
