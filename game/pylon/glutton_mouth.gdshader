shader_type spatial;
// La boca del Tragón por dentro: un hueco blandito y rosa, con la lengua pintada abajo. La malla es
// una esfera de radio 1 que coincide con el hueco de la piel (`mouth_*` en critter_toon); sólo se
// dibuja lo que queda dentro del cuerpo, para que no asome de perfil.
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 c_wall : source_color = vec4(1.0, 0.56, 0.62, 1.0);
uniform vec4 c_deep : source_color = vec4(0.72, 0.24, 0.40, 1.0);
uniform vec4 c_tongue : source_color = vec4(1.0, 0.70, 0.74, 1.0);
// Los dos elipsoides de los que está hecho el cuerpo (espacio del modelo).
uniform vec3 head_center;
uniform vec3 head_radii;
uniform vec3 base_center;
uniform vec3 base_radii;
uniform vec3 mouth_center;
uniform vec3 mouth_radii;
global uniform vec4 world_tint;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 p = mouth_center + local_pos * mouth_radii;
	if (min(length((p - head_center) / head_radii), length((p - base_center) / base_radii)) > 1.03) {
		discard;
	}
	vec3 col = mix(c_wall.rgb, c_deep.rgb, smoothstep(-0.2, 0.9, local_pos.z));
	float t = length((local_pos.xy - vec2(0.0, -0.95)) / vec2(0.72, 0.75));
	col = mix(col, c_tongue.rgb, smoothstep(1.0, 0.93, t));
	ALBEDO = col * mix(world_tint.rgb, vec3(1.0), 0.45);
}
