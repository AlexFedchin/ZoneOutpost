shader_type spatial;
// Mist lying low over the water: drifting noise, fading to the edge, to the ground and close to the eye.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 colour : source_color = vec3(0.5, 0.56, 0.58);
uniform float density = 0.2;
void fragment() {
	vec2 c = UV - 0.5;
	float edge = smoothstep(0.5, 0.12, length(c));
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = texture(noise_tex, wp.xz * 0.045 + vec2(TIME * 0.006, TIME * 0.003)).r;
	float n2 = texture(noise_tex, wp.xz * 0.11 - vec2(TIME * 0.004, 0.0) + 0.5).r;
	float m = smoothstep(0.25, 0.8, n * 0.65 + n2 * 0.55);
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_z = -v.xyz.z / v.w;
	float soft = clamp((scene_z + VERTEX.z) / 0.7, 0.0, 1.0);
	float near = smoothstep(0.5, 3.0, -VERTEX.z);
	ALBEDO = colour;
	ALPHA = density * edge * m * soft * near;
}
