// Muestreo "sharp bilinear" de la imagen del valle al escalarla a la pantalla.
// Con filtro nearest y un escalado que no es entero (1,5x, 2,25x...), unos píxeles del valle
// salen de 2 píxeles de pantalla y otros de 3: al moverse la cámara esa irregularidad corre por
// la imagen y "hierve" (mareaba). Aquí cada píxel del valle se ve sólido y sólo el borde entre
// dos (un píxel de pantalla) se mezcla: nítido como nearest, sin dientes ni tamaños desiguales.
// Necesita la textura con filtro lineal (`texture_filter` LINEAR en la vista del valle).
// Devuelve la UV a muestrear: `texture(TEXTURE, sharp_uv(uv, res))` (TEXTURE no se puede pasar a
// una función en los shaders canvas_item).
vec2 sharp_uv(vec2 uv, vec2 res) {
	vec2 t = uv * res;
	// Píxeles de pantalla por píxel del valle.
	vec2 s = 1.0 / max(fwidth(t), vec2(1e-4));
	vec2 b = floor(t + 0.5);
	vec2 c = b + clamp((t - b) * s, vec2(-0.5), vec2(0.5));
	return c / res;
}
