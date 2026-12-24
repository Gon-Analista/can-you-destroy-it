shader_type spatial;
// Trazo entre dos estrellas (SkyDome): punteado y tenue mientras duerme; al despertar, la luz corre
// de una a otra y se queda encendida, con destellos que suben por la rama.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

// Ancho del cuadrado en px de la interfaz.
uniform float width = 14.0;

instance uniform vec4 tint : source_color = vec4(1.0);
// Largo en px.
instance uniform float span = 40.0;
// 0..1: hasta dónde ha llegado la luz.
instance uniform float fill = 0.0;
// 0..1: camino abierto (se puede comprar lo del final) aunque aún no esté encendido.
instance uniform float open = 0.0;
instance uniform float dim = 1.0;
instance uniform float seed = 0.0;

void fragment() {
	float x = UV.x * span;
	float y = abs(UV.y - 0.5) * width;
	float line = smoothstep(1.0, 0.25, y);
	float halo = exp(-y / 1.7) * 0.32;
	float dash = step(0.5, fract(x / 5.0));
	float ends = smoothstep(0.0, 5.0, x) * smoothstep(0.0, 5.0, span - x);
	float asleep = line * dash * mix(0.24, 0.55, open);
	float on = step(UV.x, fill);
	float head = exp(-abs(UV.x - fill) * span / 5.0) * step(0.001, fill) * step(fill, 0.999);
	float run = pow(0.5 + 0.5 * sin((x / 60.0 - TIME * 0.55 + seed) * 6.2831), 14.0);
	float lit = (line * 0.8 + halo) * (0.75 + 1.3 * run);
	vec3 c = tint.rgb * mix(asleep, lit, on) + mix(tint.rgb, vec3(1.0), 0.6) * head * exp(-y / 3.0) * 2.5;
	ALBEDO = c * ends * dim;
	ALPHA = 1.0;
}
