// Toon de los bichos y los familiares (como fx/toon.gdshader) con lo que necesitan: un tinte por
// instancia (chamuscado, congelado, el color de la baba de cada trozo), un destello blanco, brillo
// húmedo y partes blandas que se mecen. Las mallas de tools/blender/ llevan en UV.x cuánto se mece
// cada vértice (hojas, pelo, antenas) y en UV.y cuánto brilla (cristales, dientes).
// En pintado llevan la misma mano de pintura que el valle: manchas, polvo arriba, sombra añil abajo
// y brillo mate, para que no parezcan de plástico.
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
// false en las mallas con UV de verdad (esferas del motor): ni se mecen ni sacan brillo de ahí.
uniform bool uv_data = true;
uniform float bands = 3.0;
uniform float rim = 0.45;
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.85, 1.0);
// Luz propia: los colores saturados se leen también en la sombra.
uniform float self_light = 0.22;
// Viveza del color en pintado (1 = tal cual).
uniform float vivid = 1.25;
// Manchas de pintura (1 = como el valle; 0 = liso, para los ojos).
uniform float paint = 1.0;
// Brillo húmedo (baba) de toda la malla, además del de UV.y.
uniform float wet = 0.0;
// Tinte (rgb) y cuánto se mezcla (a).
instance uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float flash = 0.0;
// Hacia dónde se quedan atrás las partes blandas (m, espacio del modelo) y si las mueve el aire.
instance uniform vec3 drag = vec3(0.0);
instance uniform float breeze = 1.0;

#include "res://fx/art_style/art_style.gdshaderinc"
#include "res://ending/doom/doom_pull.gdshaderinc"

#ifdef FACE_BEND
#include "res://pylon/glutton_face.gdshaderinc"
// Donde estaba la piel antes de estirarse: ahí va pegada la pintura.
varying vec3 v_rest;
#endif

#ifdef SKIN_HOLE
// Hueco elíptico en la piel (la panza transparente del Tragón), en espacio del modelo.
uniform vec3 hole_center = vec3(0.0);
uniform vec3 hole_radii = vec3(1.0);
uniform vec4 lip_color : source_color = vec4(0.86, 0.42, 0.45, 1.0);
#endif

#ifdef FUR
// Pelaje por capas: la misma malla, cada vez más hinchada, y en cada capa sólo quedan las puntas que
// llegan. `layer` 0..1; `fur_length` en metros. De lejos (FUR_FAR) no hace falta y se acorta.
instance uniform float layer = 0.0;
uniform float fur_length = 0.1;
varying float v_fur;
varying float v_clump;
#endif
#if defined(FUR) || defined(FUR_ROOT)
const float FUR_NEAR = 16.0;
const float FUR_FAR = 24.0;
varying float v_near;
#endif

#ifdef FOE
#include "res://defense/foe_skin.gdshaderinc"
// Cuánto aviva lo que brilla solo (mechas, brasas, veneno, ventanas).
instance uniform float power = 1.0;
varying flat int v_skin;
// El brillo con el dibujo puesto (lo calcula fragment() y lo usa light()).
varying float v_shine;
#define SHINE v_shine
#else
#define SHINE v_gloss
#endif

varying float v_gloss;
// Posición y normal del modelo: la pintura va pegada al bicho y no resbala al andar.
varying vec3 v_pos;
varying vec3 v_nrm;

void vertex() {
	v_gloss = wet;
	v_pos = VERTEX;
	v_nrm = NORMAL;
#ifdef FOE
	// Con huesos, VERTEX llega ya doblado: la posición en reposo viene en las UV.
	v_pos = vec3(UV2, CUSTOM0.x);
	v_skin = int(COLOR.a * 10.0 + 0.5);
#endif
#ifdef FACE_BEND
	v_rest = VERTEX;
	if (gape + gape_wide + puff.x + puff.y + abs(gulp.y) > 0.001) {
		// La normal se rehace con dos puntos vecinos, también estirados.
		vec3 t1 = normalize(cross(NORMAL, abs(NORMAL.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 t2 = cross(NORMAL, t1);
		vec3 at = bend_face(VERTEX);
		vec3 e1 = t1 * 0.03 + bend_face(VERTEX + t1 * 0.03) - at;
		vec3 e2 = t2 * 0.03 + bend_face(VERTEX + t2 * 0.03) - at;
		vec3 bent = normalize(cross(e1, e2));
		NORMAL = dot(bent, NORMAL) < 0.0 ? -bent : bent;
		VERTEX += at;
		// Labio: bulto alrededor del hueco.
		float edge = (mouth_hole(VERTEX) - 1.0) * mouth_size.x;
		vec3 out_dir = normalize(VERTEX - vec3(0.0, 2.95, -0.1));
		VERTEX += out_dir * 0.07 * gape * exp(-edge * edge / 0.02);
		v_pos = VERTEX;
	}
#endif
#if defined(FUR) || defined(FUR_ROOT)
	v_near = smoothstep(FUR_FAR, FUR_NEAR, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
#endif
#ifdef FUR
	// Ni en los mechones sueltos ni pegado a la boca y la nariz.
	v_clump = art_noise3(VERTEX * vec3(9.0, 4.0, 9.0) + 5.0);
	v_fur = (1.0 - step(0.01, UV.x)) * v_near;
	vec3 flow = vec3(0.0, -1.0, 0.25);
#ifdef FACE_BEND
	vec3 snout = v_rest - vec3(0.0, 2.7, -1.72);
	float face = length(snout / vec3(1.0, 0.8, 1.0));
	v_fur *= mix(0.12, 1.0, smoothstep(0.28, 1.1, face)) * mix(0.35, 1.0, smoothstep(0.3, 0.75, v_rest.y));
	// En la cara el pelo sale peinado desde el hocico.
	flow = mix(normalize(snout + 0.001) + vec3(0.0, -0.3, 0.0), flow, smoothstep(0.8, 1.7, face));
#endif
	flow -= NORMAL * dot(flow, NORMAL);
	VERTEX += normalize(NORMAL + flow * (0.35 + 0.9 * layer)) * fur_length * layer * v_fur;
#endif
	if (uv_data) {
		v_gloss = max(wet, UV.y);
		float phase = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z;
		vec3 air = vec3(sin(TIME * 2.3 + phase), 0.0, cos(TIME * 1.7 + phase)) * 0.022 * breeze;
		VERTEX += UV.x * (drag + air);
	}
	VERTEX = doom_pull(VERTEX, MODEL_MATRIX);
}

void fragment() {
#ifdef FUR
#ifdef FACE_BEND
	vec3 root = v_rest;
#else
	vec3 root = v_pos;
#endif
	// Hebras alargadas hacia abajo, en mechones de distinto largo.
	float hair = art_noise3(root * vec3(46.0, 15.0, 46.0));
	if (v_fur < 0.02 || hair * 0.75 + v_clump * 0.45 < 0.28 + layer * 0.62) {
		discard;
	}
#endif
#ifdef SKIN_HOLE
	if (length((v_pos - hole_center) / hole_radii) < 1.0) {
		discard;
	}
	float q = mouth_hole(v_pos);
	bool under_lip = v_rest.y < lip_top(v_rest.x);
	// Casi cerrada no pinta labio: si no, asoma una raya rosa por las comisuras.
	if (q < 1.0 && under_lip) {
		discard;
	}
	float lip = under_lip && q < 9.0 ? smoothstep(0.075, 0.05, (q - 1.0) * max(mouth_size.x, 0.2)) * smoothstep(0.15, 0.5, gape) : 0.0;
#endif
	vec3 c = albedo.rgb;
	if (use_vertex_color) {
		// Los colores por vértice llegan en sRGB: pasarlos a lineal o todo sale lavado.
		vec3 v = COLOR.rgb;
		c *= mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045)));
	}
	// El tono AgX del valle apaga los colores vivos: en pintado se compensan aquí.
	float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(c, max(mix(vec3(grey), c, vivid), 0.0) * 0.9, art_style);
	vec3 n = normalize(v_nrm);
	// Un bicho mide menos de un metro: las manchas del valle, a su tamaño.
#ifdef FUR
	// Raíces en sombra y puntas al sol, con hebras más claras y más oscuras.
	c *= mix(0.74, 1.12, layer) * (0.9 + 0.22 * hair);
#elif defined(FACE_BEND)
	c = art_paint(c, v_rest * 4.5, n, art_style * paint);
#else
	c = art_paint(c, v_pos * 4.5, n, art_style * paint * (v_gloss > 2.5 ? 0.25 : 1.0));
#endif
#ifdef FOE
	// De lejos el dibujo es más pequeño que un píxel: se apaga antes de que parpadee.
	float near = smoothstep(0.05, 0.012, length(fwidth(v_pos)));
	float shine = min(v_gloss, 1.0);
	if (v_skin > 0 && near > 0.0) {
		c *= skin_detail(v_skin, v_pos, n, near, shine);
	}
	v_shine = shine;
#endif
#ifdef FUR_ROOT
	c *= mix(1.0, 0.8, v_near);
#endif
	float under = smoothstep(0.35, -0.8, n.y) * art_style * paint;
	c *= mix(vec3(1.0), vec3(0.66, 0.66, 0.88), under);
#ifdef SKIN_HOLE
	c = mix(c, lip_color.rgb, lip);
#endif
	c = mix(c, tint.rgb, tint.a);
	ALBEDO = c;
	EMISSION = c * self_light + vec3(flash);
#ifdef FOE
	if (v_gloss > 2.5) {
		// Los ojos se leen también a contraluz.
		EMISSION = c * 0.36 + vec3(flash);
	} else if (v_gloss > 1.5) {
		ALBEDO = vec3(0.0);
		EMISSION = c * (1.0 + 0.7 * power);
	}
#endif
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl_raw = dot(NORMAL, LIGHT);
	float ndl = clamp(ndl_raw, 0.0, 1.0) * ATTENUATION;
	float q = floor(ndl * bands + 0.35) / bands;
	// Pintado: degradado suave en vez de bandas.
	q = mix(q, art_soft_diffuse(ndl_raw) * ATTENUATION, art_style);
	DIFFUSE_LIGHT += q * LIGHT_COLOR / PI;
	float r = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = mix(step(0.72, r), smoothstep(0.55, 1.0, r) * 0.6, art_style);
	edge *= mix(1.0, 0.45, art_style);
	DIFFUSE_LIGHT += edge * smoothstep(0.1, 0.3, ndl) * rim * rim_color.rgb * LIGHT_COLOR / PI;
	if (SHINE > 0.0) {
		float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
		float hard = step(0.9, nh) * wet;
		float soft = pow(nh, 26.0) * 0.16;
		SPECULAR_LIGHT += mix(hard, soft * SHINE, art_style) * step(0.05, ndl) * LIGHT_COLOR;
	}
}
