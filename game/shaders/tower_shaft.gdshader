shader_type spatial;
// Light falling in through the open top: soft streaks that drift, fading to the edge and towards the ground.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float strength = 0.07;
void fragment() {
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float s = texture(noise_tex, vec2(UV.x * 3.0 + TIME * 0.004, UV.y * 0.15)).r;
	float s2 = texture(noise_tex, vec2(UV.x * 7.0 - TIME * 0.006, UV.y * 0.3 + 0.3)).r;
	float rays = smoothstep(0.35, 0.75, s * 0.6 + s2 * 0.5);
	ALBEDO = vec3(0.62, 0.72, 0.82);
	ALPHA = strength * f * f * (0.25 + rays) * smoothstep(0.0, 0.3, 1.0 - UV.y) * (0.5 + 0.5 * UV.y);
}
