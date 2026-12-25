shader_type spatial;
// El tubo del trasero del Tragón al Pilón: goma violeta por la que se ve pasar el maná. Cada
// bocado es un bulto (más gordo cuanto mayor era el cristal) que recorre el tubo brillando.
// UV.x = recorrido (0 = ventosa, 1 = Pilón).
render_mode unshaded, cull_back;

const int BLOBS = 12;
// x = por dónde va (0..1), y = cuánto abulta (m; 0 = libre).
uniform vec2 blobs[BLOBS];
// Largo del tubo (m), para que los bultos midan lo mismo en cualquier tramo.
uniform float hose_length = 9.05;
// Lo que sube el extremo de la ventosa al saltar (m).
uniform float lift = 0.0;
uniform vec4 c_surface : source_color = vec4(0.79, 0.96, 1.0, 1.0);
uniform vec4 c_top : source_color = vec4(1.0, 0.48, 0.85, 1.0);
uniform vec4 c_deep : source_color = vec4(0.36, 0.22, 0.62, 1.0);
global uniform vec4 world_tint;

varying float v_along;
varying float v_glow;

void vertex() {
	v_along = UV.x;
	v_glow = 0.0;
	float bulge = 0.0;
	for (int i = 0; i < BLOBS; i++) {
		if (blobs[i].y > 0.0) {
			float w = 0.16 + blobs[i].y;
			float d = (UV.x - blobs[i].x) * hose_length / w;
			float g = exp(-d * d);
			bulge = max(bulge, g * blobs[i].y);
			v_glow = max(v_glow, g);
		}
	}
	// Por los extremos (ventosa y brida) no abulta.
	float free = smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.96, UV.x);
	VERTEX += NORMAL * bulge * free;
	VERTEX.y += lift * (1.0 - smoothstep(0.0, 0.3, UV.x));
}

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// En reposo queda un hilillo de maná que se mueve despacio.
	float idle = smoothstep(0.35, 0.0, abs(fract(v_along * 7.0 - TIME * 0.35) - 0.5)) * 0.25;
	vec3 col = mix(c_deep.rgb, c_top.rgb, idle);
	col = mix(col, c_top.rgb * 1.15, smoothstep(0.1, 0.6, v_glow));
	col = mix(col, c_surface.rgb * 1.3, smoothstep(0.72, 1.0, v_glow));
	col *= 1.0 - 0.45 * smoothstep(0.35, 1.0, rim);
	// Brillo de goma mojada.
	float gleam = smoothstep(0.93, 0.97, dot(NORMAL, normalize(vec3(-0.35, 0.75, 0.55))));
	col = mix(col, vec3(1.1), gleam * 0.6);
	ALBEDO = col * mix(world_tint.rgb, vec3(1.0), 0.35 + 0.5 * v_glow);
}
