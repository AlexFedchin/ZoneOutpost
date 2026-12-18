shader_type spatial;
// A camp flag twenty years on: sun-bleached, frayed at the free end, holed, hanging limp from its
// pole (UV.x 0 at the pole, UV.y 0 at the top) and stirring when the wind comes. `pennant`: a
// triangle narrowing to its point.
render_mode cull_disabled;
global uniform float zone_wind;
uniform vec3 dye : source_color = vec3(0.55, 0.12, 0.09);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool pennant = false;
uniform float seed = 0.0;
uniform float span = 1.2;          // metres from the pole to the free end

void vertex() {
	float u = UV.x;
	float wind = clamp(0.12 + zone_wind, 0.0, 1.0);
	float t = TIME + seed * 7.0;
	// limp, the free end falls towards the pole; folds run out along it, more with the wind
	float droop = mix(0.95, 0.3, wind) * span;
	VERTEX.y -= u * u * droop * 0.75;
	VERTEX.x -= u * u * droop * 0.35;
	VERTEX.z += (sin(u * 8.0 - t * 2.1) * 0.06 + sin(u * 3.1 + UV.y * 2.0 - t * 1.3) * 0.05) * u * (0.35 + wind) * span;
}

void fragment() {
	float n = texture(grain, UV * vec2(1.3, 0.9) + vec2(seed, seed * 0.7)).r;
	float n2 = texture(grain, UV * vec2(5.0, 3.5) + vec2(seed * 3.1, 0.4)).r;
	float fray = 0.76 + 0.24 * texture(grain, vec2(UV.y * 2.3 + seed, 0.31)).r;
	if (UV.x > fray) discard;                                      // the free end, in rags
	if (pennant && abs(UV.y - 0.5) > 0.5 * (1.0 - UV.x / fray) + 0.05 * (n2 - 0.5)) discard;
	if (n2 > 0.8 && UV.x > 0.22) discard;                          // holes
	vec3 bleached = vec3(0.68, 0.53, 0.47);
	vec3 c = mix(dye, dye * 0.55 + bleached * 0.45, smoothstep(0.25, 0.95, n * 0.8 + UV.x * 0.45));
	c *= 0.78 + 0.34 * n2;
	c = mix(c, vec3(0.24, 0.21, 0.16), smoothstep(0.55, 1.0, UV.y + 0.35 * n) * 0.45);   // grime along the lower edge
	ALBEDO = c;
	ROUGHNESS = 0.95;
	BACKLIGHT = c * 0.45;
}
