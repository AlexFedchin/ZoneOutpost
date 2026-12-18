// A shaft of daylight in damp air (the collector's vents): an open cone, added to what is behind it. Faint, and
// fainter where you look at its side face on (so it has no hard edge), towards its foot, and right by your eyes.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 colour = vec3(0.8, 0.86, 0.95);
uniform float amount = 0.03;        // the day outside (outlands.gd _coll_run sets it)
uniform float height = 3.0;         // the cone's own height (its middle is at its origin)

varying float up;

void vertex() {
	up = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);    // 0 at the foot, 1 at the grille
}

void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	edge = pow(1.0 - edge, 1.5) * 0.15 + pow(edge, 2.0);   // through the middle of it, not its rim
	float near = smoothstep(0.4, 2.5, -VERTEX.z);
	float a = amount * edge * near * mix(0.15, 1.0, up * up);
	ALBEDO = colour * a;
	ALPHA = 1.0;
}
