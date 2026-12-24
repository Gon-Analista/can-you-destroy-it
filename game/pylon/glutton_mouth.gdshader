shader_type spatial;
// La boca del Tragón por dentro: un hueco blandito y rosa, con la lengua pintada abajo. La malla es
// una esfera de radio 1 que coincide con el hueco de la piel (`mouth_hole` en glutton_face); sólo se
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
global uniform vec4 world_tint;

#include "res://pylon/glutton_face.gdshaderinc"

varying vec3 local_pos;
varying vec3 body_pos;

void vertex() {
	local_pos = VERTEX;
	// Un pelín más grande que el hueco: que nunca quede una rendija.
	vec3 p = VERTEX * 1.06 * vec3(mouth_size.x, VERTEX.y > 0.0 ? mouth_size.y : mouth_size.z, mouth_size.w);
	p.y += lip_wave(p.x) * smoothstep(-0.6, 0.0, VERTEX.y);
	body_pos = mouth_center + p;
	VERTEX = body_pos;
}

void fragment() {
	vec3 p = body_pos - bend_face(body_pos);
	if (min(length((p - head_center) / head_radii), length((p - base_center) / base_radii)) > 1.02) {
		discard;
	}
	vec3 col = mix(c_wall.rgb, c_deep.rgb, smoothstep(-0.2, 0.9, local_pos.z));
	float t = length((local_pos.xy - vec2(0.0, -0.95)) / vec2(0.72, 0.75));
	col = mix(col, c_tongue.rgb, smoothstep(1.0, 0.93, t));
	ALBEDO = col * mix(world_tint.rgb, vec3(1.0), 0.45);
}
