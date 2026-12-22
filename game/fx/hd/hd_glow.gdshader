shader_type spatial;
// Halo de luz HD: brillo radial suave que se suma con rayos opcionales. Alfa premultiplicado
// con ALPHA = 0: suma luz sin tapar el fondo (la capa de magia se compone premultiplicada).
// `cover` > 0 tiñe en vez de sumar: sobre el cristal o el cielo claros, sumar naranja lo lava a
// blanco; tapando el fondo en proporción, el halo se ve del color del fuego.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"
// Silueta de las manos (HandsMask): el halo queda casi todo por detrás de ellas.
global uniform sampler2D hands_mask : filter_nearest;
global uniform float hands_mask_on;

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.6, 0.25, 1.0);
uniform float intensity = 1.0;
uniform float falloff = 2.2;
// Rayos de luz (0 = sin rayos).
uniform float rays = 0.0;
uniform float ray_count = 6.0;
uniform float seed = 0.0;
uniform float cover = 0.0;

varying float hd_near;

void vertex() {
	HD_BILLBOARD
	HD_NEAR_FADE(0.25, 0.6)
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float g = pow(clamp(1.0 - r, 0.0, 1.0), falloff);
	if (rays > 0.0) {
		float a = atan(p.y, p.x);
		float rr = pow(abs(sin(a * ray_count * 0.5 + seed + TIME * 0.6)), 24.0);
		rr += pow(abs(sin(a * ray_count * 0.5 * 1.7 - seed * 2.0 - TIME * 0.4)), 40.0) * 0.6;
		g += rr * rays * clamp(1.0 - r, 0.0, 1.0);
	}
	float e = g * intensity * hd_near;
	ALBEDO = color.rgb * e;
	ALPHA = clamp(e * cover, 0.0, 1.0);
	// Tapado por el valle con borde suave (ver world_occlusion.gdshaderinc).
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 1.2);
	ALBEDO *= world_fade;
	ALPHA *= world_fade;
	// Por detrás de las manos: un resto de luz las baña, pero el halo no las tapa (el equipo,
	// 2026-12-22: los brillos de carga fuertes se ponían delante de las manos).
	if (hands_mask_on > 0.5) {
		float hand = texture(hands_mask, SCREEN_UV - world_view_shift).a * 0.8;
		ALBEDO *= 1.0 - hand;
		ALPHA *= 1.0 - hand;
	}
}
