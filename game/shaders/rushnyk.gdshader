shader_type spatial;
// An embroidered towel (rushnyk) on a wayside cross: linen gone grey, a woven band of red cross-stitch near each
// end, a fringe, water stains. UV.x across, UV.y along it (0 and 1 are the ends); COLOR.r says how freely that part
// hangs (0 where it lies over the arm), for the wind.
render_mode cull_disabled;
global uniform float zone_wind;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 linen : source_color = vec3(0.62, 0.6, 0.55);
uniform vec3 thread : source_color = vec3(0.5, 0.09, 0.06);
uniform float phase = 0.0;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float free_ = COLOR.r;
	float gust = sin(TIME * 1.1 + phase + p.y * 0.8) * 0.7 + sin(TIME * 3.3 + phase * 2.0 + p.y * 3.0) * 0.3;
	VERTEX += NORMAL * free_ * free_ * gust * (0.015 + zone_wind * 0.09);
}

// the stitched band: a row of eight-pointed stars and diamonds between solid lines
float stitch(vec2 q) {
	vec2 g = floor(q * vec2(28.0, 28.0)) / 28.0;      // cross-stitch: square cells
	vec2 c = fract(vec2(g.x * 2.2, g.y * 5.0)) - 0.5;
	float star = step(abs(c.x) + abs(c.y), 0.32) * (1.0 - step(abs(c.x) + abs(c.y), 0.14));
	star = max(star, step(max(abs(c.x), abs(c.y)), 0.06));
	star = max(star, step(abs(c.x), 0.04) * step(abs(c.y), 0.42) + step(abs(c.y), 0.04) * step(abs(c.x), 0.42));
	return clamp(star, 0.0, 1.0);
}

void fragment() {
	float e = min(UV.y, 1.0 - UV.y);                 // metres-ish from the nearer end, as a fraction
	float n = texture(noise_tex, UV * vec2(1.5, 6.0) + phase).r;
	float weave = 0.5 + 0.5 * sin(UV.x * 520.0) * sin(UV.y * 2400.0);
	vec3 c = linen * (0.78 + 0.22 * weave) * (0.75 + 0.45 * n);
	float band = step(0.045, e) * step(e, 0.16);
	float lines = smoothstep(0.004, 0.0, abs(e - 0.05)) + smoothstep(0.004, 0.0, abs(e - 0.155));
	float st = stitch(vec2(UV.x, e * 3.0));
	vec3 red = thread * (0.7 + 0.4 * n);
	red = mix(red, vec3(0.42, 0.3, 0.26), 0.35);     // faded by thirty summers
	c = mix(c, red, clamp(band * st + lines, 0.0, 1.0));
	// fringe: loose threads at the very end
	if (e < 0.03 && fract(UV.x * 60.0) > 0.55) discard;
	// grey and brown with age: rain stains running down from where it lies over the arm
	float stain = smoothstep(0.45, 0.8, texture(noise_tex, vec2(UV.x * 0.8, UV.y * 0.25) + 3.0).r);
	c = mix(c, c * vec3(0.62, 0.56, 0.48), stain * 0.7);
	c *= 0.85 + 0.15 * COLOR.r;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	BACKLIGHT = c * 0.3;
}
