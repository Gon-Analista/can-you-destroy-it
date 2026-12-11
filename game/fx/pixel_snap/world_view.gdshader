shader_type canvas_item;
// Dibuja el valle (640x360) desplazado lo que le falta al giro redondeado de la cámara
// (PixelSnapCamera) para coincidir con el giro suave. Como el valle ya está escalado a la
// pantalla con filtro nearest, el desplazamiento se nota en píxeles de la pantalla (más finos
// que los del valle): el movimiento es suave y la rejilla de pixel art no se mueve.
// En los bordes se repite la última fila o columna (nunca más de medio píxel del valle).

uniform vec2 shift_uv = vec2(0.0);
uniform vec2 low_res = vec2(640.0, 360.0);

void fragment() {
	vec2 uv = clamp(UV - shift_uv, vec2(0.5) / low_res, vec2(1.0) - vec2(0.5) / low_res);
	COLOR = texture(TEXTURE, uv);
}
