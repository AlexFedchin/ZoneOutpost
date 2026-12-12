shader_type spatial;
// Crackling arcs of light on a shell round the Heart: thin bright lines that flicker.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec3 colour : source_color = vec3(0.5, 0.9, 1.0);
uniform float energy = 3.0;
varying vec3 lp;
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 n = normalize(lp);
	float t = floor(TIME * 7.0) / 7.0;                         // the arcs jump about
	float a = abs(vn(n * 3.0 + t * 3.1) - 0.5);
	float b = abs(vn(n * 5.5 - t * 2.3 + 4.0) - 0.5);
	float l = max(smoothstep(0.03, 0.0, a), smoothstep(0.025, 0.0, b));
	float on = step(0.45, vn(vec3(t * 5.0, floor(n.y * 2.0), 3.0)));
	float fl = 0.5 + 0.5 * sin(TIME * 41.0 + n.x * 9.0);
	float fres = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = colour * l * (0.4 + 0.6 * on) * (0.6 + 0.8 * fl) * energy * (0.4 + 0.6 * fres);
}
