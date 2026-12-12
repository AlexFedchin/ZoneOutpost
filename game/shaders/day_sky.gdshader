shader_type sky;
// The sky over the Zone: gradient, two layers of drifting cloud lit by the sun,
// stars at night. main.gd sets the colours for the time of day.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color = vec3(0.3, 0.4, 0.55);
uniform vec3 horizon : source_color = vec3(0.66, 0.68, 0.7);
uniform float energy = 1.0;
uniform float night = 0.0;
uniform float storm = 0.0;
uniform float cover = 0.5;
uniform float flash = 0.0;         // lightning: a white-violet flash over the sky
uniform float veil = 0.0;          // overcast, rain or mist: no disc, only a soft bright patch

float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }

float clouds(vec2 uv, float t) {
	vec2 warp = vec2(texture(noise_tex, uv * 0.11 + t * 0.2).r, texture(noise_tex, uv * 0.11 + 0.4).r) - 0.5;
	uv += warp * 0.6;
	float n = texture(noise_tex, uv * 0.09 + t).r * 0.55 + texture(noise_tex, uv * 0.23 - t * 1.4).r * 0.28 + texture(noise_tex, uv * 0.61 + t * 2.0).r * 0.17;
	return n;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon, top, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, horizon * 0.75, smoothstep(0.0, -0.2, h));
	vec3 sun = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : vec3(0.0, -1.0, 0.0);
	float s = max(dot(d, sun), 0.0);
	vec3 sc = LIGHT0_ENABLED ? LIGHT0_COLOR * min(LIGHT0_ENERGY, 2.5) : vec3(0.0);
	float lit = 1.0 - night;
	col += sc * (pow(s, 8.0) * 0.035 + pow(s, 90.0) * 0.17) * lit;
	if (h > 0.0) {
		float t = TIME * (0.0014 + storm * 0.012);
		vec2 uv = d.xz / (h + 0.13) * 0.8;
		float n = clouds(uv, t);
		float lo = mix(0.60, 0.36, cover);
		float dens = smoothstep(lo, lo + 0.22, n);
		// thicker towards the sun side in shadow: sample again a little closer to it
		float n2 = clouds(uv + sun.xz * 0.22, t);
		float shade = clamp(0.5 + (n - n2) * 4.5, 0.0, 1.0);
		vec3 dark = mix(horizon, top, 0.35) * mix(0.62, 0.40, veil);
		vec3 light_ = horizon * mix(1.02, 0.80, veil) + sc * 0.10 * lit;
		vec3 cc = mix(dark, light_, shade);
		cc += sc * pow(s, 14.0) * (1.0 - dens) * 0.18 * lit;       // silver edges near the sun
		cc = mix(cc, vec3(0.34, 0.07, 0.045) * (0.5 + shade), storm * 0.8);
		float fade = smoothstep(0.015, 0.22, h);
		// stars behind the clouds
		vec3 g = floor(d * 190.0);
		float st = hash(g);
		float star = step(0.9965, st) * smoothstep(0.42, 0.05, length(fract(d * 190.0) - 0.5));
		col += vec3(0.75, 0.82, 1.0) * star * night * (0.6 + 0.4 * sin(TIME * (1.0 + st * 3.0) + st * 900.0)) * fade * 0.9 / max(energy, 0.2);
		col = mix(col, cc, dens * fade * 0.93);
		// the sun's disc, dimmed by cloud (not in the reflections: they know no shadows, and wet ground in the shade would mirror it)
		if (!AT_CUBEMAP_PASS) {
			col += sc * smoothstep(0.99915, 0.9998, s) * 3.0 * (1.0 - dens * 0.92) * (1.0 - veil) * lit;
			col += sc * (pow(s, 260.0) * 0.45 + pow(s, 40.0) * 0.06) * veil * lit;
		}
	}
	COLOR = col * energy + vec3(0.62, 0.58, 1.0) * flash * (0.5 + 0.5 * smoothstep(-0.1, 0.5, h));
}
