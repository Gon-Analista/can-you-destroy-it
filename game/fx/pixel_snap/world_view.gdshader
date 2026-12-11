shader_type canvas_item;
// Dibuja el valle desplazado lo que le falta al giro redondeado de la cámara (PixelSnapCamera)
// para coincidir con el giro suave. El desplazamiento se nota en píxeles de la pantalla (más finos
// que los del valle): el movimiento es suave y la rejilla de pixel art no se mueve.
// El escalado a la pantalla es "sharp bilinear" (`sharp_sample.gdshaderinc`): nítido y sin
// píxeles de tamaños desiguales cuando la ventana no es un múltiplo exacto del valle.
// En los bordes se repite la última fila o columna (nunca más de medio píxel del valle).

#include "res://fx/pixel_snap/sharp_sample.gdshaderinc"

uniform vec2 shift_uv = vec2(0.0);
// Resolución a la que se dibuja el valle (Opciones > Detalle del valle).
uniform vec2 low_res = vec2(640.0, 360.0);

void fragment() {
	vec2 uv = clamp(UV - shift_uv, vec2(0.5) / low_res, vec2(1.0) - vec2(0.5) / low_res);
	COLOR = texture(TEXTURE, sharp_uv(uv, low_res));
}
