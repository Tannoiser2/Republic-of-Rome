shader_type spatial;
// campo di battaglia: erba secca e terra battuta, senza ripetizioni evidenti
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int i = 0; i < 5; i++) { s += a * n2(p); p *= 2.07; a *= 0.5; } return s; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float g = fbm(wp.xz * 0.08);
	float d = fbm(wp.xz * 0.6 + 7.0);
	vec3 erba = mix(vec3(0.30, 0.36, 0.16), vec3(0.50, 0.48, 0.24), g);
	vec3 terra = vec3(0.45, 0.36, 0.25);
	float strada = smoothstep(0.55, 0.75, fbm(wp.xz * 0.03 + 3.0));
	vec3 c = mix(erba, terra, strada * 0.7);
	c *= 0.85 + 0.3 * d;
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
