shader_type spatial;
// The Heart: a churning ball of energy. Noise flows over and through it, the skin heaves, the rim burns.
render_mode unshaded, cull_back, shadows_disabled;
uniform vec3 colour : source_color = vec3(0.25, 0.8, 1.0);
uniform float energy = 3.0;
uniform float white = 0.0;
varying vec3 lp;

float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vn(p); p = p * 2.03 + 11.7; a *= 0.5; } return s; }
vec3 swirl(vec3 p, float t) { float a = t * 0.5 + p.y * 1.5; float c = cos(a), s = sin(a); return vec3(p.x * c - p.z * s, p.y, p.x * s + p.z * c); }

void vertex() {
	vec3 p = swirl(VERTEX * 2.2, TIME);
	float d = fbm(p + vec3(0.0, -TIME * 0.7, 0.0));
	VERTEX += NORMAL * (d - 0.45) * 0.28;
	lp = VERTEX;
}
void fragment() {
	vec3 n = normalize(lp);
	vec3 p = swirl(n * 2.4, TIME * 1.3);
	vec3 q = vec3(fbm(p + TIME * 0.35), fbm(p + 5.2 - TIME * 0.25), fbm(p + 9.1));
	float f = fbm(p * 1.4 + q * 2.2 + vec3(0, TIME * 0.5, 0));
	float vein = 1.0 - abs(f * 2.0 - 1.0);
	vein = pow(vein, 5.0);
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	vec3 deep = colour * vec3(0.05, 0.25, 0.5);
	vec3 col = mix(deep, colour, smoothstep(0.25, 0.75, f)) * (0.7 + 0.8 * f);
	col += vec3(0.3, 0.8, 1.0) * vein * 1.6;
	col += colour * fres * 2.0 + vec3(0.5, 0.9, 1.0) * pow(fres, 5.0) * 1.2;
	col = mix(col, vec3(1.0), white);
	ALBEDO = col * energy * 0.13;
}
