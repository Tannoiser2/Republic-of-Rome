shader_type spatial;
render_mode cull_disabled;
// la toga: il bordo colorato del modello prende il colore della fazione
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 tinta : source_color = vec3(0.6, 0.15, 0.12);
uniform float luce = 0.0;
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float blu = smoothstep(0.06, 0.18, c.b - max(c.r, c.g));
	c = mix(c, tinta * (0.45 + 0.9 * dot(c, vec3(0.33))), blu);
	// il bianco della lana non deve bruciare sotto le luci
	c = min(c, vec3(0.82));
	ALBEDO = c;
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.95, 0.75, 0.35) * fr * luce * 0.6;
}
