shader_type spatial;
// El agujero negro sobre el valle. Un quad que mira a la cámara: dentro, cada píxel sigue su rayo
// doblándose; el que escapa enseña el valle de detrás, curvado (lente gravitatoria).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://ending/doom/black_hole.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 center;
// Radio del horizonte (m) y lo ancho del disco (0..1).
uniform float rs = 1.0;
uniform float disk = 0.0;
uniform float clock = 0.0;
uniform vec3 disk_x = vec3(1.0, 0.0, 0.0);
uniform vec3 disk_y = vec3(0.0, 0.25, 0.97);
uniform float glow = 1.0;

varying vec3 v_world;

// Radios de horizonte hasta los que llega el quad (`DoomHole.REACH`).
const float REACH = 9.0;
// Impacto por debajo del que un rayo ya no sale, con estos pasos.
const float SHADOW = 3.77;
const int STEPS = 56;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(v_world - cam);
	vec3 ro = cam - center;
	float b = dot(ro, rd);
	float impact = sqrt(max(dot(ro, ro) - b * b, 0.0)) / rs;
	float fade = 1.0 - smoothstep(REACH * 0.62, REACH * 0.98, impact);
	if (fade <= 0.0) {
		discard;
	}
	// Hasta la esfera de influencia, en línea recta.
	float far = REACH * rs;
	float enter = -b - sqrt(max(b * b - dot(ro, ro) + far * far, 0.0));
	vec3 p = ro + rd * max(enter, 0.0);
	vec3 v = rd;
	vec3 h = cross(p, v);
	float h2 = dot(h, h);
	vec3 n = normalize(cross(disk_x, disk_y));
	vec3 light = vec3(0.0);
	float see = 1.0;
	bool gone = false;
	float side = dot(p, n);
	for (int i = 0; i < STEPS; i++) {
		float r = length(p);
		if (r < rs) {
			gone = true;
			break;
		}
		if (r > far * 1.02 && dot(p, v) > 0.0) {
			break;
		}
		float dt = clamp((r - rs * 0.7) * 0.22, rs * 0.06, rs * 1.3);
		v = normalize(v - 1.5 * rs * h2 * p / pow(r, 5.0) * dt);
		vec3 q = p + v * dt;
		float now = dot(q, n);
		if (disk > 0.0 && side * now < 0.0) {
			vec3 at = mix(p, q, side / (side - now));
			vec4 d = bh_disk(at, v, disk_x, disk_y, rs, disk, clock);
			light += d.rgb * d.a * see;
			see *= 1.0 - d.a;
		}
		side = now;
		p = q;
	}
	vec3 bg = vec3(0.0);
	if (!gone) {
		vec3 out_dir = normalize(mix(rd, v, fade));
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(cam + out_dir * 400.0, 1.0);
		vec2 uv = clip.xy / max(abs(clip.w), 0.001) * 0.5 + 0.5;
		// Lo que cae fuera de la pantalla se refleja: no hay más valle dibujado que ése.
		uv = 1.0 - abs(1.0 - mod(uv, 2.0));
		bg = texture(screen_tex, uv).rgb;
	}
	// Anillo de fotones: la luz que da la vuelta entera antes de escapar.
	float ring = exp(-pow((impact - SHADOW - 0.07) / 0.07, 2.0));
	light += vec3(1.0, 0.78, 0.5) * ring * 2.2 * see;
	// El tono del valle aclara: la brasa va más roja de lo que se quiere ver.
	ALBEDO = bg * see + light * vec3(1.0, 0.7, 0.45) * 0.85 * glow;
	ALPHA = gone ? 1.0 : smoothstep(0.0, 0.25, fade);
}
