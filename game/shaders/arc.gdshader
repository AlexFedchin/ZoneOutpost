shader_type spatial;
// Lightning: a ribbon turned to the eye. Across it (UV.x) a thin white-hot core in a wide
// blue glow; vertex alpha says how strong this piece is (branches and tips are weaker).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 glow : source_color = vec3(0.32, 0.5, 1.0);
uniform float energy = 1.0;
void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float core = exp(-x * x * 70.0);
	float halo = exp(-x * x * 6.0);
	float a = COLOR.a;
	ALBEDO = (vec3(0.92, 0.96, 1.0) * core * 3.0 + glow * halo * 0.9 * (0.6 + 0.4 * a)) * a * energy;
}
