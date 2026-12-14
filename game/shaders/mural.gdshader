shader_type spatial;
uniform sampler2D artwork : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wear : filter_linear_mipmap;
void fragment() {
	vec2 grid = UV * vec2(48.0, 240.0);
	vec2 edge = abs(fract(grid) - 0.5);
	float chips = texture(wear, floor(grid) / 32.0).r;
	float streak = texture(wear, UV * vec2(6.0, 2.0)).r;
	float mortar = 1.0 - smoothstep(0.42, 0.49, max(edge.x, edge.y));
	float detail = 1.0 - smoothstep(0.28, 0.72, fwidth(grid.y));
	vec3 pigment = texture(artwork, UV).rgb;
	vec3 concrete = vec3(0.28, 0.26, 0.22);
	float glaze = mix(0.83, mortar * smoothstep(0.19, 0.42, chips), detail);
	ALBEDO = mix(concrete, pigment, glaze) * (0.53 + 0.62 * streak);
	ROUGHNESS = 0.82;
}
