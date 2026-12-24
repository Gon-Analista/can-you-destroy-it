shader_type spatial;
// Nubes sueltas alrededor del cristal (CrystalClouds): carteles que miran a la cámara con las
// nubes esculpidas de tools/sky_clouds.py, iluminadas como las del cielo. Se funden donde tocan
// el cristal en vez de cortarse.
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://fx/art_style/art_style.gdshaderinc"
#include "res://world/sky/clouds.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// Trozo de la textura de esta nube (origen y tamaño) y si va reflejada (1 o -1).
instance uniform vec4 region = vec4(0.0, 0.75, 0.25, 0.25);
instance uniform float mirror = 1.0;
// Metros en los que se funde contra lo que tiene detrás.
uniform float soften = 14.0;

varying vec3 world_pos;

void vertex() {
	// Mira a la cámara, con la base horizontal: también se ve entera desde justo debajo.
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - center;
	vec3 z = normalize(to_cam + vec3(1e-4, 0.0, 0.0));
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	vec3 y = cross(z, x);
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	world_pos = center + x * VERTEX.x * size.x + y * VERTEX.y * size.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 uv = region.xy + vec2(mirror > 0.0 ? UV.x : 1.0 - UV.x, UV.y) * region.zw;
	vec4 a = texture(clouds_a, uv);
	vec3 b = texture(clouds_b, uv).rgb;
	if (mirror < 0.0) {
		a.rgb = a.bgr;
	}
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float behind = -q.z / q.w;
	float mine = -(VIEW_MATRIX * vec4(world_pos, 1.0)).z;
	float quant = 1.0 - art_style;
	float alpha = a.a * smoothstep(0.0, soften, behind - mine);
	ALBEDO = cloud_color(a.rgb, b, normalize(world_pos - CAMERA_POSITION_WORLD), quant, 0.5);
	ALPHA = mix(alpha, step(0.5, alpha), quant);
}
