shader_type spatial;
// Glowing coals: noise that breathes.
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 p = UV - 0.5;
	float n1 = texture(noise_tex, UV * 0.9 + vec2(TIME * 0.004, 0.0)).r;
	float n2 = texture(noise_tex, UV * 2.3 - vec2(0.0, TIME * 0.006)).r;
	float g = smoothstep(0.47, 0.66, n1 * 0.5 + n2 * 0.5) * smoothstep(0.5, 0.12, length(p));
	g *= 0.75 + 0.25 * sin(TIME * 1.7 + n1 * 20.0);
	ALBEDO = mix(vec3(0.6, 0.03, 0.0), vec3(1.0, 0.35, 0.06), g) * g * 3.0;
}
