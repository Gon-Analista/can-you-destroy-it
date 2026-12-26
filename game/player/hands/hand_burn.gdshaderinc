// La mano se deshace en brasas desde el centro de la pantalla hacia fuera (la consume el agujero
// de DOOM). `burned`: 0 entera .. 1 no queda nada.
uniform float burned = 0.0;

float hand_burn_cell(vec2 p) {
	return fract(sin(dot(floor(p), vec2(41.3, 289.1))) * 43758.5453);
}

// Lo que falta para que se queme ese punto (negativo: ya no está).
float hand_burn(vec2 screen, vec2 uv) {
	if (burned <= 0.0) {
		return 1.0;
	}
	vec2 d = (screen - 0.5) * vec2(1.7778, 1.0);
	float bits = hand_burn_cell(screen * vec2(320.0, 180.0)) * 0.1 + hand_burn_cell(uv * 60.0) * 0.08;
	return length(d) + bits - burned * 1.25;
}
