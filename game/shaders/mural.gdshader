shader_type spatial;
uniform sampler2D artwork : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
varying vec2 offset;

void vertex() {
	offset = fract(MODEL_MATRIX[3].xz * 0.17);
}

void fragment() {
	vec2 grid = UV * vec2(48.0, 240.0);
	vec2 edge = abs(fract(grid) - 0.5);
	float mortar = 1.0 - smoothstep(0.41, 0.49, max(edge.x, edge.y));
	float detail = 1.0 - smoothstep(0.28, 0.72, fwidth(grid.y));
	vec2 p = UV * vec2(1.0, 5.0) + offset;
	float chips = texture(wear, floor(grid) / 32.0 + offset).r;
	float patch = texture(wear, p * 0.48).r;
	float grit = texture(wear, p * 4.8).r;
	float run = texture(wear, p * vec2(2.4, 0.105)).r;
	float rim = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y) * 5.0);
	float damage = (1.0 - smoothstep(0.0, 0.15, rim)) * 0.22;
	float bond = 0.56 * patch + 0.28 * grit + 0.16 * chips - damage;
	// Gaps in the tile bed reveal the building's own concrete and panel seams.
	float glaze = smoothstep(0.34, 0.55, bond) * mix(0.85, mortar, detail);
	vec3 pigment = texture(artwork, UV).rgb;
	float grey = dot(pigment, vec3(0.30, 0.59, 0.11));
	pigment = mix(pigment, grey * vec3(1.0, 0.90, 0.72), 0.39);
	vec3 cement = vec3(0.20, 0.175, 0.135) * (0.68 + grit * 0.5);
	vec3 col = mix(cement, pigment * 0.53, glaze);
	col *= 0.95 - 0.38 * smoothstep(0.47, 0.76, run) - 0.12 * UV.y;
	if (bond < 0.315) discard;
	ALBEDO = col;
	ROUGHNESS = 0.96;
}
