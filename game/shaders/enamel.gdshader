shader_type spatial;
// An enamel photo plate on a grave: an oval of white enamel on iron, the photograph fired into it gone sepia, chips
// knocked out of it down to rust. Drawn on a quad (UV 0..1); outside the oval nothing.
uniform sampler2D photo : source_color, filter_linear_mipmap;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	vec3 photo_ = texture(photo, (UV - 0.5) * vec2(0.62, 0.8) + vec2(0.5, 0.42)).rgb;
	float g = dot(photo_, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(vec3(0.16, 0.12, 0.08), vec3(0.86, 0.78, 0.62), smoothstep(0.08, 0.85, g));     // sepia
	c = mix(c, vec3(0.82, 0.8, 0.74), smoothstep(0.86, 0.9, r));                                    // the enamel rim
	c = mix(c, vec3(0.35, 0.33, 0.3), smoothstep(0.02, 0.0, abs(r - 0.97)));
	float n = texture(noise_tex, UV * 0.9 + seed).r;
	float chip = smoothstep(0.66, 0.69, n + 0.12 * smoothstep(0.6, 1.0, r));
	c = mix(c, vec3(0.25, 0.12, 0.06) * (0.6 + n), chip);
	c *= 0.8 + 0.2 * texture(noise_tex, UV * 4.0 + seed).r;
	ALBEDO = c;
	ROUGHNESS = mix(0.25, 0.9, chip);
	SPECULAR = 0.5;
}
