shader_type spatial;
// il mare della battaglia navale: onde lente, niente riflessi bruciati
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wp.x * 0.35 + TIME * 1.1) * 0.15 + cos(wp.z * 0.28 + TIME * 0.8) * 0.12;
}
void fragment() {
	float w = sin(wp.x * 0.9 + TIME) * cos(wp.z * 0.7 - TIME * 0.6);
	vec3 c = mix(vec3(0.05, 0.18, 0.24), vec3(0.10, 0.30, 0.34), 0.5 + 0.5 * w);
	ALBEDO = c;
	ROUGHNESS = 0.25;
	SPECULAR = 0.35;
}
