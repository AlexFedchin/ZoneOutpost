shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// Muzzle flash. side 0: a star seen from behind; 1: a tongue of fire along the barrel.
uniform float seed = 0.0;
uniform float side = 0.0;
uniform float power = 8.0;

float h(float n) { return fract(sin(n * 91.3 + seed * 17.7) * 43758.5); }

void fragment() {
	float i;
	if (side < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float a = atan(p.y, p.x) / TAU * 7.0 + seed;
		float k = mix(h(floor(a)), h(floor(a) + 1.0), smoothstep(0.0, 1.0, fract(a)));
		float spike = pow(abs(cos(a * PI)), 3.0);
		i = smoothstep(0.25 + 0.75 * spike * k, 0.0, length(p));
	} else {
		float l = UV.x;
		float w = (0.12 + 0.36 * sin(min(l * 2.4, 3.1))) * (1.0 - l * 0.7);
		i = smoothstep(w, 0.0, abs(UV.y - 0.5)) * smoothstep(1.0, 0.35 + h(3.0) * 0.4, l);
	}
	ALBEDO = mix(vec3(1.0, 0.32, 0.06), vec3(1.0, 0.82, 0.5), i) * power * i * i;
}
