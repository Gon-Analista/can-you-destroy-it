shader_type spatial;
// Lo que brilla solo en los de la horda: mechas, brasas, veneno y ventanas. `power` lo aviva.
render_mode unshaded, shadows_disabled;

instance uniform float power = 1.0;

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c * (1.0 + 0.7 * power);
}
