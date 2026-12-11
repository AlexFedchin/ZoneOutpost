shader_type spatial;
// Blood on your hands and the knife: laid over their own material.
render_mode blend_mix, depth_prepass_alpha;
uniform float amount = 0.0;
uniform float tile = 2.0;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
void fragment() {
	float n = texture(noise_tex, UV * tile).r * 0.65 + texture(noise_tex, UV * tile * 4.3).r * 0.35;
	float a = smoothstep(0.80 - amount * 0.30, 0.86 - amount * 0.30, n) * smoothstep(0.0, 0.15, amount);
	ALBEDO = mix(vec3(0.034, 0.001, 0.0008), vec3(0.013, 0.0006, 0.0006), smoothstep(0.5, 0.9, n));
	ROUGHNESS = 0.35;
	SPECULAR = 0.35;
	ALPHA = a * 0.94;
}
