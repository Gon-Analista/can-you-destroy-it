shader_type spatial;
// Fondo de la panza del Tragón: se ve la pared de atrás de la esfera, oscura por arriba y con el
// maná líquido por abajo.
render_mode unshaded, cull_front, shadows_disabled;

#include "res://pylon/glutton_belly.gdshaderinc"

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float d = belly_depth(local_pos);
	vec3 col = mix(vec3(0.10, 0.03, 0.12), vec3(0.24, 0.06, 0.2), smoothstep(0.9, -0.2, local_pos.y));
	if (d > 0.0) {
		col = mix(c_mid.rgb, c_deep.rgb, smoothstep(0.05, 0.9, d));
		col = mix(col, c_top.rgb, smoothstep(0.16, 0.0, d) * 0.8);
	}
	ALBEDO = col * mix(world_tint.rgb, vec3(1.0), d > 0.0 ? 0.6 : 0.2);
}
