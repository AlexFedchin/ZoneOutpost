shader_type spatial;
// Peat water in the bog's pools: black-brown where it is deep, the mud showing through where it thins out at the
// shore (measured against the depth buffer, so any shape of hollow works), the sky mirrored at a low angle, slow
// ripples, and duckweed floating in patches near the edges. Needs no UVs: one disc per pool.
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;
global uniform float zone_wind;
global uniform float zone_rain;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.016, 0.012, 0.006);
uniform vec3 peat : source_color = vec3(0.075, 0.05, 0.022);
uniform vec3 weed : source_color = vec3(0.21, 0.27, 0.07);
uniform vec2 centre = vec2(0.0);
uniform float radius = 6.0;
uniform float duckweed = 0.5;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// how much water there is in front of the bottom along this ray
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float thick = max(VERTEX.z - v.z / v.w, 0.0);
	float shore = 1.0 - smoothstep(0.02, 0.32, thick);
	float r = length(wp.xz - centre) / radius;
	// slow wind ripples: two layers of noise sliding past each other, rain pocks when it rains
	float s = 0.4 + zone_wind * 1.6;
	vec2 p = wp.xz;
	float a = texture(noise_tex, p * 0.09 + vec2(TIME * 0.006, TIME * 0.004) * s).r;
	float b = texture(noise_tex, p * 0.31 - vec2(TIME * 0.011, -TIME * 0.007) * s).r;
	float c = texture(noise_tex, p * 1.3 + vec2(TIME * 0.02, TIME * 0.013)).r;
	vec2 slope = vec2(a - 0.5, b - 0.5) * 0.09 + vec2(c - 0.5) * 0.035 * (0.4 + zone_rain);
	float pock = zone_rain * smoothstep(0.82, 0.9, texture(noise_tex, p * 2.7 + floor(TIME * 3.0) * 0.37).r);
	slope += vec2(pock) * 0.15;
	// duckweed: in rafts near the shore and in the lee of things, still (it barely drifts)
	float raft = texture(noise_tex, p * 0.21 + 7.3).r * 0.75 + texture(noise_tex, p * 0.9 + 2.1).r * 0.35;
	float film = smoothstep(0.62, 0.7, raft + shore * 0.25 + smoothstep(0.55, 1.0, r) * 0.2 - (1.0 - duckweed) * 0.4);
	vec3 col = mix(deep, peat, shore * 0.8 + 0.15 * b);
	col = mix(col, weed * (0.75 + 0.5 * c), film);
	ALBEDO = col;
	ROUGHNESS = mix(0.03, 0.75, film);
	SPECULAR = mix(0.5, 0.2, film);
	METALLIC = 0.0;
	vec3 n = normalize(vec3(slope.x * (1.0 - film), 1.0, slope.y * (1.0 - film)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// clear only in the last few centimetres at the edge; the duckweed is opaque
	ALPHA = clamp(mix(0.93, 0.25, shore) + film, 0.0, 1.0) * smoothstep(0.0, 0.03, thick) * (1.0 - smoothstep(1.35, 1.45, r));
}
