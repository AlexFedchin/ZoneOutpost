shader_type spatial;
// Still, dark bog water: it mirrors the sky at a low angle, shows the muddy bottom near the shore, barely moves.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.012, 0.022, 0.018);
uniform vec3 shallow : source_color = vec3(0.07, 0.075, 0.04);
uniform vec3 scum : source_color = vec3(0.12, 0.17, 0.06);
uniform vec2 centre = vec2(0.0);
uniform float radius = 5.0;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float r = length(wp.xz - centre) / radius;
	float shore = smoothstep(0.55, 1.0, r);
	float n = texture(noise_tex, wp.xz * 0.05 + TIME * 0.004).r;
	float n2 = texture(noise_tex, wp.xz * 0.21 - TIME * 0.006).r;
	vec3 c = mix(deep, shallow, shore);
	float film = smoothstep(0.52, 0.7, n * 0.7 + n2 * 0.5) * (0.4 + shore);     // algae and duckweed in patches
	c = mix(c, scum, film * 0.7);
	ALBEDO = c;
	ROUGHNESS = mix(0.06, 0.4, film);
	METALLIC = 0.0;
	SPECULAR = 0.55;
	vec3 nn = vec3((n2 - 0.5) * 0.04, 1.0, (n - 0.5) * 0.04);     // ripples hardly there
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nn), 0.0)).xyz);
	ALPHA = mix(0.93, 0.8, shore) * smoothstep(1.12, 0.93, r);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
	ALBEDO += vec3(0.25, 0.3, 0.32) * rim * 0.3;
}
