shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Heat haze and swirl: a camera-facing quad that bends what is behind it (anomaly.gd).

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength = 0.012;
uniform float swirl = 0.0;
uniform float speed = 1.0;
uniform float fade = 1.0;

void vertex() {
	mat4 m = mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV - 0.5;
	float mask = smoothstep(0.5, 0.12, length(p * vec2(1.0, 0.85))) * fade;
	float t = TIME * speed;
	vec2 off = vec2(sin(UV.y * 22.0 + t * 3.1), cos(UV.y * 15.0 - t * 2.4 + UV.x * 7.0)) * strength;
	float a = swirl * mask * (0.7 + 0.3 * sin(t * 1.3));
	vec2 q = vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a)) - p;
	off += q * 0.35 * step(0.001, abs(swirl));
	ALBEDO = texture(screen, SCREEN_UV + off * mask).rgb;
	ALPHA = smoothstep(0.0, 0.25, mask);
}
