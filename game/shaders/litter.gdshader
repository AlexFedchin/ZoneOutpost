shader_type spatial;
// A drift of dead leaves and grit blown in on a floor: drawn on a flat quad, its edge ragged (cut out by noise),
// thicker in the middle. The leaves are laid out in the world (not the quad), so drifts that overlap agree.
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float n = texture(noise_tex, wpos.xz * 0.45).r * 0.7 + texture(noise_tex, wpos.xz * 2.3).r * 0.3;
	vec3 c = texture(leaves, wpos.xz * 0.55).rgb;
	ALBEDO = c * vec3(0.62, 0.55, 0.45) * (0.75 + 0.4 * n);
	ROUGHNESS = 0.95;
	ALPHA = 1.0 - r + (n - 0.5) * 0.9;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
}
