shader_type spatial;
// El cristal del castillo: caras talladas con su tono según adónde miran, luz que late por dentro,
// los cantos blancos y un pulso ancho que sube despacio. Se pone rojo cuando lo hieren (`tone`).
render_mode unshaded, cull_back;

uniform vec3 tone : source_color = vec3(0.08, 0.58, 1.0);
// 0..1: el fogonazo del último golpe.
uniform float flash = 0.0;
global uniform vec4 world_tint;

varying vec3 v_nrm;
varying vec3 v_pos;

void vertex() {
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(v_nrm);
	float lit = dot(n, normalize(vec3(-0.45, 0.75, 0.5))) * 0.5 + 0.5;
	// Cada cara, su tono: escalones como en los demás cristales del juego.
	float facet = fract(sin(dot(floor(n * 5.0 + 0.5), vec3(12.9, 78.2, 37.7))) * 43758.5);
	float level = floor((lit + (facet - 0.5) * 0.35) * 4.0) / 4.0;
	vec3 c = mix(tone * 0.42, tone, smoothstep(0.1, 0.55, level));
	c = mix(c, mix(tone, vec3(1.0), 0.6), smoothstep(0.55, 1.0, level));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// El núcleo se transparenta por el centro y los cantos cogen luz.
	c += tone * pow(facing, 3.0) * (0.22 + 0.12 * sin(TIME * 1.7 + v_pos.y));
	c = mix(c, vec3(1.0), pow(1.0 - facing, 3.0) * 0.75);
	float rise = fract(v_pos.y * 0.16 - TIME * 0.22);
	c += tone * smoothstep(0.0, 0.12, rise) * smoothstep(0.3, 0.12, rise) * 0.55;
	c = mix(c, vec3(1.0), clamp(flash, 0.0, 0.85));
	ALBEDO = c * mix(world_tint.rgb, vec3(1.0), 0.75) * 1.12;
}
