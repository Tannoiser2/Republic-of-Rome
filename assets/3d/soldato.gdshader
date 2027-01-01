shader_type spatial;
// soldatini della battaglia: le parti con alfa 0 prendono il colore dell'esercito (INSTANCE_CUSTOM)
varying vec3 squadra;
void vertex() { squadra = INSTANCE_CUSTOM.rgb; }
void fragment() {
	vec3 c = COLOR.rgb;
	if (COLOR.a < 0.5) {
		c = squadra * (0.6 + 0.8 * COLOR.r);
	}
	ALBEDO = c;
	ROUGHNESS = 0.8;
}
