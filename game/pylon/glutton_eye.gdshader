shader_type spatial;
// Ojo del Tragón: oscuro y brillante, con el fondo cálido abajo y dos destellos que no se mueven.
// La malla es una esfera de radio 1 que mira a -Z.
render_mode unshaded, shadows_disabled;

uniform vec4 c_dark : source_color = vec4(0.13, 0.06, 0.12, 1.0);
uniform vec4 c_warm : source_color = vec4(0.52, 0.24, 0.30, 1.0);
global uniform vec4 world_tint;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	// Visto de frente, el -X local queda a la derecha.
	vec2 p = vec2(-local_pos.x, local_pos.y);
	float glow = smoothstep(0.95, 0.2, length((p - vec2(0.0, -0.62)) / vec2(0.8, 0.5)));
	vec3 col = mix(c_dark.rgb, c_warm.rgb, glow) * mix(world_tint.rgb, vec3(1.0), 0.5);
	float shine = smoothstep(0.33, 0.29, length(p - vec2(-0.3, 0.36)));
	shine = max(shine, smoothstep(0.16, 0.13, length(p - vec2(0.36, -0.3))));
	ALBEDO = mix(col, vec3(1.0), shine);
}
