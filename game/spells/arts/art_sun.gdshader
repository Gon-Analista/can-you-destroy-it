shader_type spatial;
// El sol de la Forja Solar, como uno de verdad: granos de plasma con surcos oscuros, regiones
// activas doradas, manchas casi negras con su penumbra, filamentos que serpentean y el borde más
// hondo con un hilo de fuego. `density` 0..1: comprimido, hierve más deprisa y se le abren más vetas
// de oro. Nunca llega al blanco.
// Tapa con su color (no se lava sobre el cristal claro) y sólo las vetas calientes florecen.
render_mode unshaded, blend_premul_alpha, depth_draw_always, cull_back, fog_disabled, shadows_disabled;

#include "res://fx/world_depth/world_occlusion.gdshaderinc"

#include "res://fx/hd/hd_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform float density = 0.0;
uniform float energy = 1.0;
uniform float clock = 0.0;
// 0..1: late al recibir plasma o al comprimirse.
uniform float pulse = 0.0;

varying vec3 dir;

void vertex() {
	dir = normalize(VERTEX);
	float bump = hd_noise(dir * 5.0 + vec3(0.37, clock * 0.9, 0.0)) - 0.5;
	VERTEX *= 1.0 + bump * mix(0.09, 0.03, density) + pulse * 0.05 * sin(clock * 30.0);
}

// Plasma revuelto: crestas cada vez más finas, cada una torcida por la anterior (0..1).
float plasma(vec3 p, float t) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		float ridge = 1.0 - abs(hd_noise(p + vec3(0.0, -t, 0.0)) * 2.0 - 1.0);
		sum += amp * ridge * ridge;
		p = p * 2.03 + vec3(ridge * 0.9, 11.7, -ridge * 0.7);
		amp *= 0.56;
		t *= 1.5;
	}
	return sum / 1.02;
}

void fragment() {
	float t = clock * mix(0.35, 1.0, density);
	vec3 warp = vec3(hd_noise(dir * 1.8 + t * 0.5), hd_noise(dir * 1.8 + 7.0 - t * 0.5), hd_noise(dir * 1.8 + 13.0)) - 0.5;
	// Regiones: grandes zonas más hondas o más encendidas.
	float zone = hd_fbm(dir * 2.1 + warp * 1.5 + vec3(0.0, -t * 0.25, 0.0));
	float heat = smoothstep(0.3, 0.72, zone);
	// Granos y hebras de plasma, estirados por el remolino.
	float grain = smoothstep(0.12, 0.78, plasma(dir * 6.5 + warp * 3.0, t * 0.5));
	float grit = hd_noise(dir * 58.0 + warp * 20.0 + t * 1.6);
	// Manchas: sombra casi negra y penumbra de hebras alrededor, en unas pocas zonas.
	float blot = hd_noise(dir * 5.5 + warp * 1.6 + 31.0) + (grain - 0.5) * 0.12;
	blot -= 0.3 * (1.0 - smoothstep(0.42, 0.6, hd_noise(dir * 1.9 + 71.0)));
	float shade = smoothstep(0.76, 0.84, blot);
	float penumbra = smoothstep(0.64, 0.77, blot);
	// Filamentos: hilos oscuros y, donde más hierve, vetas de oro.
	float line = 1.0 - abs(hd_noise(dir * 2.7 + warp * 2.6 + 3.0 - vec3(t * 0.12)) * 2.0 - 1.0);
	float filament = smoothstep(0.93, 0.985, line + (grit - 0.5) * 0.03) * smoothstep(0.35, 0.6, hd_noise(dir * 2.3 + 57.0));
	float veins = 1.0 - abs(hd_noise(dir * 5.2 + warp * 3.0 - vec3(t * 0.4)) * 2.0 - 1.0);
	veins = pow(clamp(veins, 0.0, 1.0), 9.0) * smoothstep(0.45, 0.75, zone + 0.12 * density);

	// Todo se suma en una temperatura y la paleta pone el color: lo hondo es rojo, nunca gris.
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float temp = 0.13 + 0.36 * heat + 0.42 * (grain - 0.35) + 0.12 * (grit - 0.5) + 0.06 * density;
	temp += veins * (0.35 + 0.25 * density) * (1.0 - penumbra);
	temp -= 0.24 * penumbra + 0.4 * shade + 0.3 * filament;
	// El borde se hunde, como en el de verdad, y acaba en un hilo de fuego.
	temp -= 0.22 * (1.0 - pow(facing, 0.5));
	temp += (0.75 + 0.4 * pulse) * pow(1.0 - facing, 5.0);
	temp = clamp(temp, 0.0, 1.0);
	vec3 gold = vec3(1.0, 0.66, 0.14);
	vec3 c = mix(color.rgb * vec3(0.16, 0.04, 0.03), color.rgb * vec3(0.62, 0.3, 0.2), smoothstep(0.0, 0.22, temp));
	c = mix(c, color.rgb * vec3(1.0, 0.85, 0.7), smoothstep(0.18, 0.45, temp));
	c = mix(c, gold, smoothstep(0.42, 0.8, temp));
	c *= mix(1.0, 1.25 * energy, smoothstep(0.7, 1.0, temp));
	c *= 1.0 + 0.2 * pulse;
	float world_fade = world_soft_fade(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, 2.5);
	ALBEDO = c * world_fade;
	ALPHA = world_fade;
}
