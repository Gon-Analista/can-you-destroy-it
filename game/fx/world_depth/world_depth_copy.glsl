#[compute]
#version 450

// Copia la profundidad del valle (640x360) a una textura R32F que la capa de magia HD puede
// leer (parámetro global `world_depth`). Ver WorldDepthCopy.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D depth_tex;
layout(r32f, set = 0, binding = 1) uniform restrict writeonly image2D out_img;

layout(push_constant, std430) uniform Params {
	vec2 size;
	vec2 pad;
} params;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x >= int(params.size.x) || p.y >= int(params.size.y)) {
		return;
	}
	imageStore(out_img, p, vec4(texelFetch(depth_tex, p, 0).r));
}
