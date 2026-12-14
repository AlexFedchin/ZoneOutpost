shader_type spatial;
// Shared by old paper, chalkboards and enamel plaques. Vary stains with placement.
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform sampler2D print_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform bool paper = false;
uniform bool flakes_only = false;
varying vec2 offset;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	offset = (at.xz + at.y * vec2(0.7, -0.5)) * 0.073;
}

void fragment() {
	vec2 p = UV + offset;
	float cloud = texture(wear, p * 0.78).r;
	float grain = texture(wear, p * 6.7).r;
	float flecks = texture(wear, p * vec2(20.0, 15.0)).r;
	vec2 margin = min(UV, 1.0 - UV);
	float edge = min(margin.x, margin.y);
	float grime = 1.0 - smoothstep(0.0, 0.18, edge + 0.09 * (grain - 0.5));
	float spots = smoothstep(0.57, 0.78, cloud * 0.45 + grain * 0.35 + flecks * 0.2);
	vec3 col = tint * (0.73 + 0.35 * grain + 0.18 * flecks);
	if (paper) {
		// Water wicks into the bottom edge, leaving a darker tide line.
		float tide = UV.y + 0.23 * cloud + 0.055 * grain;
		float damp = smoothstep(0.91, 0.95, tide);
		float ring = 1.0 - smoothstep(0.0, 0.027, abs(tide - 0.94));
		vec3 ink = texture(print_tex, UV).rgb;
		col *= mix(vec3(1.0), ink, 0.89 - spots * 0.22);
		col *= 0.87 + 0.25 * cloud;
		col *= mix(vec3(1.0), vec3(0.47, 0.33, 0.22),
				clamp(grime * 0.67 + spots + damp * 0.48 + ring * 0.39, 0.0, 1.0));
		if (edge < max(0.0, grain + 0.55 * flecks - 0.89) * 0.058) discard;
	} else {
		float corrosion = flecks * 0.48 + grain * 0.52 + grime * 0.23;
		if (flakes_only) {
			float pits = texture(wear, p * vec2(13.0, 3.0)).r;
			if (corrosion * 0.55 + pits * 0.45 < 0.696) discard;
		}
		float chip = smoothstep(0.64, 0.86, corrosion);
		col = mix(col, vec3(0.15, 0.075, 0.031), chip);
		col *= 0.93 - 0.42 * spots - 0.24 * grime;
	}
	ALBEDO = col;
	ROUGHNESS = 0.96;
}
