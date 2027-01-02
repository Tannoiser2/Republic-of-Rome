shader_type spatial;
render_mode cull_disabled;
// la toga: la fascia colorata del modello prende il colore della fazione, ben visibile
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 tinta : source_color = vec3(0.6, 0.15, 0.12);
uniform float luce = 0.0;
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float lum = dot(c, vec3(0.3, 0.5, 0.2));
	// fascia blu del corpo comune o viola dei senatori fatti dalle immagini
	float blu = max(smoothstep(0.055, 0.11, c.b - max(c.r, c.g)), smoothstep(0.06, 0.14, min(c.r, c.b) - c.g)) * (1.0 - smoothstep(0.5, 0.7, lum));
	vec3 fascia = tinta * clamp(0.7 + 1.3 * lum, 0.7, 1.25);
	c = mix(c, fascia, blu);
	// il bianco della lana non deve bruciare sotto le luci
	c = min(c, vec3(0.82));
	ALBEDO = c;
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.95, 0.75, 0.35) * fr * luce * 0.6;
}
