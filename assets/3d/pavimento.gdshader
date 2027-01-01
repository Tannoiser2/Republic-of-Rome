shader_type spatial;
// opus sectile della Curia: quadrati di porfido e serpentino con tondi di giallo antico
uniform vec3 porfido : source_color = vec3(0.34, 0.14, 0.12);
uniform vec3 serpentino : source_color = vec3(0.17, 0.24, 0.19);
uniform vec3 giallo : source_color = vec3(0.62, 0.52, 0.34);
uniform vec3 bianco : source_color = vec3(0.72, 0.69, 0.62);
uniform float modulo = 1.15;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int i = 0; i < 4; i++) { s += a * n2(p); p *= 2.1; a *= 0.5; } return s; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = wp.xz / modulo;
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	bool alterna = mod(cell.x + cell.y, 2.0) < 1.0;
	float grana = fbm(wp.xz * 3.0);
	vec3 c;
	float bordo = max(abs(f.x), abs(f.y));
	if (bordo > 0.46) {
		c = bianco;                                   // listelli di marmo bianco
	} else if (alterna) {
		float r = length(f);
		if (r < 0.30) c = giallo * (0.85 + 0.3 * grana);
		else if (r < 0.34) c = bianco;
		else c = porfido * (0.8 + 0.4 * grana);
	} else {
		float d = abs(f.x) + abs(f.y);               // rombo
		if (d < 0.34) c = giallo * (0.85 + 0.3 * grana);
		else if (d < 0.38) c = bianco;
		else c = serpentino * (0.8 + 0.4 * grana);
	}
	ALBEDO = c;
	ROUGHNESS = 0.45;
	SPECULAR = 0.45;
}
