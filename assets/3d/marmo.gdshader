shader_type spatial;
// marmo procedurale con venature (coordinate del mondo: niente cuciture fra i pezzi)
uniform vec3 base : source_color = vec3(0.86, 0.83, 0.76);
uniform vec3 vena : source_color = vec3(0.55, 0.50, 0.44);
uniform float scala = 0.35;
uniform float forza = 0.6;
uniform float lucido = 0.35;
varying vec3 wp;
float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float a = 0.5; float s = 0.0; for (int i = 0; i < 5; i++) { s += a * n3(p); p *= 2.03; a *= 0.5; } return s; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 p = wp * scala;
	float t = fbm(p * 1.7);
	float v = abs(sin((p.x + p.z * 0.6 + p.y * 0.4) * 3.0 + t * 7.0));
	v = pow(1.0 - v, 9.0) * forza;
	vec3 c = mix(base, vena, v);
	c *= 0.93 + 0.14 * fbm(p * 6.0);
	ALBEDO = c;
	ROUGHNESS = 1.0 - lucido;
	SPECULAR = 0.4;
}
