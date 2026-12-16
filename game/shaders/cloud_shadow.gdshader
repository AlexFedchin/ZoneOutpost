shader_type spatial;
// The shadows of clouds drifting over the district. A huge sheet high above you that only casts
// shadows (weather.gd), so the sun alone is cut off, never the sky light, and nothing indoors darkens.
// Solid inside a cloud; dithered only across its rim, so the soft shadow filter blurs the edge.
render_mode unshaded, cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float cover = 0.3;         // 0 clear .. 1 every bit of sky
uniform vec2 drift = vec2(0.0);    // metres the clouds have moved with the wind
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz - drift;
	// big, soft shapes: a cloud's shade is hundreds of metres across, with a wide, blurred edge
	// (a blurred mip of the noise: its own fine grain made the edges lumpy)
	float n = textureLod(noise_tex, p * 0.0016, 3.0).r * 0.8 + textureLod(noise_tex, p * 0.0045 + 0.37, 2.0).r * 0.2;
	float t = mix(0.62, 0.40, cover);
	float c = smoothstep(t - 0.09, t + 0.09, n);
	float d = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	ALBEDO = vec3(0.0);
	ALPHA = c;
	ALPHA_SCISSOR_THRESHOLD = clamp(d, 0.02, 0.98);
}
