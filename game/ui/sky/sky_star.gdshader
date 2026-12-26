shader_type spatial;
// Una estrella del Grimorio (SkyDome): punto de luz con rayos, o medallón con su icono (`GameIcons`) y
// los niveles en un anillo. Todo en píxeles de la interfaz (`p`), centrado en la estrella.
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

uniform sampler2D icons : filter_linear_mipmap, source_color, repeat_disable;
// Casillas por lado de la hoja de iconos.
uniform float icon_grid = 1.0;
// Lado del icono, en px de la interfaz.
uniform float icon_px = 21.0;
// Lado del cuadrado, en px de la interfaz.
uniform float extent = 120.0;
uniform float flash_scale = 1.0;

instance uniform vec4 tint : source_color = vec4(1.0);
// StarChart.State: 0 dormida, 1 abierta, 2 lista, 3 encendida.
instance uniform float state = 0.0;
// -1: estrella del tronco; si no, el icono.
instance uniform float icon = -1.0;
instance uniform float level = 0.0;
instance uniform float max_level = 1.0;
// Radio del punto (las del tronco crecen en los hitos).
instance uniform float core = 3.0;
instance uniform float hover = 0.0;
// 1 -> 0 al inscribir.
instance uniform float flash = 0.0;
// 0 -> 1 al despertar.
instance uniform float wake = 1.0;
instance uniform float seed = 0.0;
// Brillo de la constelación entera (la que no se mira, apagada).
instance uniform float dim = 1.0;

float spikes(vec2 p, float len, float thin) {
	vec2 a = abs(p);
	float h = exp(-a.y / thin) * exp(-a.x / len);
	float v = exp(-a.x / thin) * exp(-a.y / len);
	return h + v;
}

float ring(float r, float at, float w) {
	return smoothstep(w, 0.0, abs(r - at));
}

void fragment() {
	vec2 p = (UV - 0.5) * extent;
	float r = length(p);
	float tw = 0.86 + 0.14 * sin(TIME * (1.3 + fract(seed * 7.3) * 1.7) + seed * 40.0);
	bool ready = state > 1.5 && state < 2.5;
	bool lit = state > 2.5;
	bool asleep = state < 0.5;
	float pulse = ready ? 0.5 + 0.5 * sin(TIME * 4.2) : 0.0;
	vec3 gold = vec3(1.0, 0.76, 0.32);
	vec3 white = mix(tint.rgb, vec3(1.0), 0.72);
	vec3 col = vec3(0.0);
	float a = 0.0;
	float power = asleep ? 0.4 : (lit ? 1.0 : 0.62);
	power = max(power, ready ? 0.95 : 0.0);
	power += hover * 0.35;

	if (icon < -0.5) {
		// Tronco: un punto con rayos.
		float c = core * (1.0 + hover * 0.25 + pulse * 0.18);
		if (asleep) {
			c *= 0.55;
		}
		float body = smoothstep(c, c * 0.45, r);
		float halo = exp(-r / (c * 1.15)) * 0.85 + exp(-r / (c * 3.4)) * 0.3;
		float sp = spikes(p, c * (lit ? 3.6 : 2.2) * tw, 0.55 + c * 0.06);
		// Los hitos grandes llevan además rayos en diagonal.
		vec2 q = vec2(p.x + p.y, p.x - p.y) * 0.7071;
		sp += spikes(q, c * 1.4, 0.45) * step(5.0, core) * 0.7;
		vec3 t = ready ? mix(tint.rgb, gold, 0.55) : tint.rgb;
		col += white * body * 1.5 * power;
		col += t * (halo + sp * 0.9) * power * tw;
		if (ready) {
			col += gold * ring(r, core + 5.0 + pulse * 2.0, 1.1) * (0.9 + 0.5 * pulse);
		} else if (state > 0.5 && !lit) {
			col += tint.rgb * ring(r, core + 4.5, 0.8) * 0.5;
		}
	} else {
		// Medallón: disco oscuro para que el icono se lea sobre la nebulosa.
		float R = 13.0 + hover * 1.0;
		float disc = smoothstep(R + 0.6, R - 0.6, r);
		vec3 t = ready ? mix(tint.rgb, gold, 0.45) : tint.rgb;
		float halo = exp(-max(r - R, 0.0) / 7.0) * 0.5 + exp(-max(r - R, 0.0) / 20.0) * 0.16;
		float sp = spikes(p, (lit ? 24.0 : 13.0) * tw, 0.8);
		float g = asleep ? 0.12 : power;
		col += t * (halo + sp * 0.75) * g * tw * (1.0 - disc);
		vec3 inside = mix(vec3(0.012, 0.014, 0.05), tint.rgb * 0.16, asleep ? 0.1 : 0.9 - 0.7 * r / R);
		col = mix(col, inside, disc * 0.94);
		a = disc * 0.94;
		vec2 ic = p / icon_px + 0.5;
		if (ic.x >= 0.0 && ic.x < 1.0 && ic.y >= 0.0 && ic.y < 1.0) {
			float cell_x = mod(icon, icon_grid);
			vec4 tex = texture(icons, (vec2(cell_x, floor(icon / icon_grid + 0.001)) + ic) / icon_grid);
			// Dormida, casi en gris; abierta, a media luz; encendida, con todo su color.
			vec3 icc = mix(vec3(dot(tex.rgb, vec3(0.3, 0.6, 0.1))), tex.rgb, asleep ? 0.25 : (lit || ready ? 1.0 : 0.8));
			float ib = asleep ? 0.22 : (lit ? 1.1 : (ready ? 0.95 + 0.25 * pulse : 0.6));
			col = mix(col, icc * ib, tex.a * mix(disc, 1.0, asleep ? 0.0 : 0.6));
			a = max(a, tex.a * (asleep ? 0.0 : 0.6));
		}
		// Anillo de niveles: un arco por nivel.
		float ang = fract(atan(p.x, -p.y) / 6.2831853 + 1.0);
		float n = max(max_level, 1.0);
		float k = floor(ang * n);
		float cell = fract(ang * n);
		float gap = n > 1.5 ? smoothstep(0.0, 0.035 * n, cell) * smoothstep(1.0, 1.0 - 0.035 * n, cell) : 1.0;
		bool on = k < level - 0.01;
		float arc = ring(r, R + 1.6, 1.7) * gap;
		vec3 rc = on ? mix(tint.rgb, vec3(1.0), 0.35) * 1.35 : tint.rgb * (asleep ? 0.16 : 0.34);
		if (ready && k < level + 0.99 && !on) {
			rc = gold * (0.7 + 0.9 * pulse);
		}
		col = mix(col, rc, arc);
		a = max(a, arc * 0.8);
		col += gold * ring(r, R + 6.0 + pulse * 2.5, 1.0) * (ready ? 0.65 + 0.35 * pulse : 0.0);
	}
	// Señalada: cuatro marcas que giran alrededor.
	float base = icon < -0.5 ? core + 9.0 : 23.0;
	float ha = atan(p.y, p.x) + TIME * 0.7;
	float marks = smoothstep(0.80, 0.86, abs(cos(ha * 2.0)));
	col += vec3(1.0, 0.93, 0.78) * ring(r, base, 1.0) * marks * hover * 1.1;
	// Al inscribir: fogonazo, onda que se abre y rayos largos.
	if (flash > 0.001) {
		float f = flash * flash;
		float t2 = 1.0 - flash;
		vec3 fc = mix(white, gold, 0.25);
		col += fc * exp(-r / (5.0 + 16.0 * f)) * f * 2.6 * flash_scale;
		col += fc * spikes(p, 10.0 + 40.0 * f, 1.0) * f * 1.6 * flash_scale;
		col += tint.rgb * ring(r, 8.0 + t2 * 46.0, 2.2) * flash * 1.6;
		col += gold * ring(r, 4.0 + t2 * 30.0, 1.4) * flash * 1.2;
	}
	float edge = smoothstep(extent * 0.5, extent * 0.36, r);
	float show = dim * smoothstep(0.0, 0.5, wake) * edge;
	ALBEDO = col * show;
	ALPHA = clamp(a * show, 0.0, 1.0);
}
