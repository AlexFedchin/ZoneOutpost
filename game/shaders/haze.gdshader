shader_type spatial;
// Hot air above the fire bends what is behind it.
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float power = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float m = smoothstep(1.0, 0.0, length((UV - vec2(0.5, 0.6)) * vec2(2.4, 1.9)));
	vec2 o = vec2(texture(noise_tex, UV * vec2(0.5, 0.35) + vec2(0.0, TIME * 0.3)).r, texture(noise_tex, UV.yx * 0.45 + vec2(TIME * 0.27, 0.3)).r) - 0.5;
	ALBEDO = textureLod(screen, SCREEN_UV + o * 0.016 * m, 0.0).rgb;
	ALPHA = m * power;
}
