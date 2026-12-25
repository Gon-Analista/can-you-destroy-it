shader_type spatial;
// Ojo del Tragón: iris miel con hebras, pupila que se dilata, dos destellos que no se mueven y
// párpados con su pestaña. La malla es una esfera de radio 1 que mira a -Z.
render_mode unshaded, shadows_disabled;

uniform vec4 c_dark : source_color = vec4(0.10, 0.045, 0.09, 1.0);
uniform vec4 c_iris : source_color = vec4(0.26, 0.10, 0.12, 1.0);
uniform vec4 c_warm : source_color = vec4(0.80, 0.36, 0.24, 1.0);
uniform vec4 c_lid : source_color = vec4(0.93, 0.58, 0.36, 1.0);
// Hacia dónde mira el iris, tamaño de la pupila y cuánto se le hacen chiribitas (0..1).
uniform vec2 look = vec2(0.0);
uniform float pupil = 0.46;
uniform float sparkle = 0.0;
// Párpado de arriba y de abajo (0 = abierto, 1 = cerrado).
uniform float lid_top = 0.0;
uniform float lid_low = 0.0;
global uniform vec4 world_tint;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float star(vec2 p, float r) {
	p = abs(p) / r;
	return smoothstep(1.0, 0.8, pow(p.x, 0.55) + pow(p.y, 0.55));
}

void fragment() {
	// Visto de frente, el -X local queda a la derecha.
	vec2 p = vec2(-local_pos.x, local_pos.y);
	vec2 q = p - look;
	float r = length(q);
	float ang = atan(q.y, q.x);
	float fibre = 0.5 + 0.5 * sin(ang * 23.0 + sin(ang * 7.0) * 2.0);
	float low = smoothstep(0.55, -0.75, q.y);
	vec3 iris = mix(c_iris.rgb, c_warm.rgb, low * (0.75 + 0.25 * fibre));
	vec3 col = mix(iris, c_dark.rgb, smoothstep(0.7, 0.86, r));
	col = mix(col, c_dark.rgb, smoothstep(pupil + 0.1, pupil - 0.04, r));
	// Reflejo del suelo: una media luna cálida abajo.
	float moon = smoothstep(0.1, 0.0, abs(length(p - vec2(0.0, 0.12)) - 0.8)) * smoothstep(-0.35, -0.75, p.y);
	col += c_warm.rgb * moon * 0.35;
	// El globo se oscurece bajo el párpado.
	col *= mix(0.6, 1.0, smoothstep(0.95, 0.35, p.y + lid_top));
	col *= mix(world_tint.rgb, vec3(1.0), 0.5);
	vec2 a = (p - vec2(-0.3, 0.36)) * vec2(1.0, 0.85);
	float shine = mix(smoothstep(0.31, 0.27, length(a)), star(p - vec2(-0.27, 0.33), 0.62), sparkle);
	shine = max(shine, smoothstep(0.15, 0.12, length(p - vec2(0.36, -0.3))));
	shine = max(shine, star(p - vec2(0.34, 0.42), 0.3) * sparkle);
	col = mix(col, vec3(1.08), shine);
	// Párpados.
	float bow = p.x * p.x * 0.3;
	float top = mix(1.15, -0.2, lid_top) - bow;
	float bottom = mix(-1.15, -0.2, lid_low) + bow;
	float inside = min(top - p.y, p.y - bottom);
	vec3 lid = c_lid.rgb * mix(world_tint.rgb, vec3(1.0), 0.35) * (0.86 + 0.14 * p.y);
	lid = mix(c_dark.rgb, lid, smoothstep(0.05, 0.09, -inside));
	ALBEDO = mix(lid, col, smoothstep(-0.02, 0.02, inside));
}
