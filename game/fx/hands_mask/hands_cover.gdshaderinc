// Lo que está lejos en el valle va por detrás de las manos (ver HandsMask). Se incluye después de
// world_occlusion.gdshaderinc, que declara `world_view_shift`.
global uniform sampler2D hands_mask : filter_nearest;
global uniform float hands_mask_on;

// 1 donde hay una mano delante.
float hands_cover(vec2 screen_uv) {
	return hands_mask_on * step(0.5, texture(hands_mask, screen_uv - world_view_shift).a);
}
