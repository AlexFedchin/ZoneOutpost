shader_type spatial;
// The vortex bends the light round its middle: what is behind it is twisted round and
// pulled in. `pinch` grows as it collapses; `ring` is the shock that runs out when it snaps.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float pinch = 0.22;
uniform float twist = 0.9;
uniform float ring = -1.0;
uniform float ring_power = 0.0;
uniform float dust = 0.25;
uniform float amount = 1.0;       // how far it bends (less for one with a building close behind)
uniform vec3 dust_col : source_color = vec3(0.5, 0.45, 0.36);

void vertex() {
	mat4 m = mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	if (d > 1.0) discard;
	float fall = pow(1.0 - d, 1.6);
	float ang = atan(p.y, p.x);
	float n = texture(noise_tex, vec2(ang / 6.2831853 + TIME * 0.11, d * 0.4 - TIME * 0.07)).r - 0.5;
	float a = twist * fall * (1.0 + 0.6 * n) + sin(TIME * 0.7) * 0.15 * fall;
	vec2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	r *= 1.0 - pinch * fall;
	if (ring >= 0.0) {
		float k = exp(-pow((d - ring) / 0.09, 2.0)) * ring_power * (1.0 - d);
		r -= normalize(p + 1e-5) * k * 0.35;
	}
	// fade out where the quad meets the ground (or anything): no seam there
	float zd = texture(depth_tex, SCREEN_UV).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, zd, 1.0);
	float soft = clamp((VERTEX.z - up.z / up.w) / 1.5, 0.0, 1.0);
	fall *= soft;
	r = mix(p, r, soft);
	vec2 s = vec2(dFdx(SCREEN_UV.x) / dFdx(UV.x), dFdy(SCREEN_UV.y) / dFdy(UV.y)) * 0.5;
	vec3 col = textureLod(screen, SCREEN_UV + (r - p) * s * amount, 0.0).rgb;
	// thin dust drawn round in streaks
	float sw = texture(noise_tex, vec2(ang / 6.2831853 * 2.0 - TIME * 0.35 / (d + 0.35), d * 1.2 + TIME * 0.03)).r;
	float veil = smoothstep(0.45, 0.8, sw) * dust * fall * 2.0;
	col = mix(col, dust_col * (0.75 + 0.5 * sw), clamp(veil, 0.0, 0.6));
	col *= 1.0 - pinch * fall * fall * 0.35;          // the middle darkens as it closes in
	ALBEDO = col;
}
