shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// The ground an anomaly has marked, on a mesh that follows the terrain (UV 0..1 across it).
//   mode 0, burner: charred and crazed with cracks that smoulder, ash, singed earth round it
//   mode 1, electro: scorched black-glassy earth with branching burn figures that flare blue
//   mode 2, vortex: earth scoured into a spiral, a rim of what it swept up, dust turning on it
uniform sampler2D soil : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform int mode = 0;
uniform float pool = 0.5;          // marked radius as a fraction of the half width
uniform float heat = 0.0;          // 0 at rest, 1 while it goes off
uniform float seed = 0.0;
varying vec3 wpos;

// no sin(): it loses its precision on the GPU far from the origin, and the noise turns to blocks
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
vec2 hash2(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.xx + p3.yz) * p3.zy); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { s += vnoise(p) * a; p = p * 2.03 + 7.1; a *= 0.5; }
	return s;
}
// distance to the nearest cell edge
float cells(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float d1 = 8.0, d2 = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = hash2(i + g) * 0.85;
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return d2 - d1;
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float d = length(q) / pool;
	float ang = atan(q.y, q.x);
	float rim = fbm(vec2(ang * 1.6, seed) + q * 1.5);
	float dd = d * (0.82 + rim * 0.45);
	vec2 w = wpos.xz;
	vec3 base = texture(soil, w * 0.33).rgb;
	float lum = dot(base, vec3(0.3, 0.59, 0.11)) * 2.2;      // only the soil's grain, not its colour
	vec3 nm = texture(soil_n, w * 0.33).rgb;
	float mask = 1.0 - smoothstep(0.55, 1.0, dd);
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	vec3 emit = vec3(0.0);
	float rough = 0.95;
	if (mode == 0) {
		// soot over everything, thickest in the middle; ash lying in patches; singed brown at the edge
		float charr = 1.0 - smoothstep(0.2, 0.95, dd);
		col = mix(vec3(0.09, 0.06, 0.035), vec3(0.025, 0.022, 0.02), charr) * (0.6 + 0.6 * lum);
		alpha = mask * mix(0.55, 0.95, charr);
		float ash = smoothstep(0.5, 0.72, fbm(w * 2.2 + seed * 3.0)) * charr;
		col = mix(col, vec3(0.26, 0.25, 0.24) * (0.7 + 0.5 * lum), ash * 0.8);
		float c1 = cells(w * 2.3 + seed);
		float c2 = cells(w * 6.1 + seed * 2.0);
		float crack = (1.0 - smoothstep(0.0, 0.06, c1)) + (1.0 - smoothstep(0.0, 0.04, c2)) * 0.5;
		crack *= smoothstep(0.3, 0.6, fbm(w * 3.0 + 4.0)) * charr;
		col *= 1.0 - clamp(crack, 0.0, 1.0) * 0.8;
		float inner = 1.0 - smoothstep(0.0, 0.75, dd);
		float breathe = 0.3 + 0.7 * fbm(w * 1.3 + vec2(TIME * 0.15, -TIME * 0.11));
		emit = vec3(1.0, 0.25, 0.04) * crack * inner * (0.5 * breathe * breathe + heat * 6.0);
		emit += vec3(1.0, 0.4, 0.1) * heat * inner * inner * 0.5;
		NORMAL_MAP_DEPTH = 1.0 + crack;
	} else if (mode == 1) {
		float charr = 1.0 - smoothstep(0.1, 0.95, dd);
		col = vec3(0.03, 0.03, 0.035) * (0.6 + 0.6 * lum);
		alpha = mask * mix(0.4, 0.92, charr);
		// branching burn figures: wiggling spokes, more of them, thinner, further out
		float fig = 0.0;
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float n = 5.0 + fk * 7.0 + fk * fk * 4.0;
			float from = fk * 0.22;
			float to = 1.0 - fk * 0.2 - 0.15 * vnoise(vec2(ang * n, seed + fk));
			float wig = (fbm(vec2(d * (3.0 + fk * 2.0), ang * 1.3 + fk * 5.0) + seed) - 0.5) * (1.6 - fk * 0.3) / n;
			float a = (ang / 6.2831853 + wig) * n + seed;
			float off = abs(fract(a) - 0.5) / n * 6.2831853 * max(d, 0.08) * pool;
			float wid = (0.022 - fk * 0.006) * (1.0 - d / max(to, 0.1) * 0.6);
			float line = (1.0 - smoothstep(wid * 0.3, wid, off)) * step(from, d) * (1.0 - smoothstep(to - 0.1, to, d));
			fig = max(fig, line * (1.0 - fk * 0.2));
		}
		col = mix(col, vec3(0.008, 0.008, 0.01), fig);
		alpha = max(alpha, fig * 0.95);
		rough = mix(0.95, 0.3, charr * 0.5 + fig * 0.5);       // fused, glassy where it struck
		float buzz = 0.02 + 0.05 * step(0.9, hash(vec2(floor(TIME * 20.0), seed)));
		emit = vec3(0.45, 0.65, 1.0) * fig * (buzz + heat * 7.0) + vec3(0.3, 0.45, 1.0) * heat * charr * 0.4;
	} else {
		float r = max(d, 0.02);
		float sp = sin(ang * 9.0 + log(r) * 7.0 + fbm(q * 4.0 + seed) * 3.0);
		float streak = smoothstep(0.5, 1.0, sp) * smoothstep(0.05, 0.4, d);
		col = vec3(0.06, 0.05, 0.04) * (0.6 + 0.6 * lum);
		alpha = streak * 0.25 + (1.0 - smoothstep(0.0, 0.35, d)) * 0.35;
		// a rim of what it swept up
		float ridge = exp(-pow((dd - 0.8) / 0.09, 2.0)) * smoothstep(0.35, 0.65, fbm(w * 5.0));
		col = mix(col, vec3(0.42, 0.37, 0.29) * (0.7 + 0.5 * lum), ridge);
		alpha = max(alpha, ridge * 0.6);
		// dust that turns on the ground, faster towards the middle
		float t = TIME * (0.5 / (r + 0.25));
		vec2 rq = vec2(cos(ang + t), sin(ang + t)) * r;
		float dust = smoothstep(0.55, 0.8, fbm(rq * 3.0 + seed)) * (1.0 - smoothstep(0.4, 1.0, d));
		col = mix(col, vec3(0.5, 0.45, 0.36), dust);
		alpha = max(alpha, dust * 0.35 + heat * 0.25);
		alpha *= mask;
	}
	// Moisture condenses on the cold perimeter. Use the existing soil normal
	// as crystalline grain, keeping all the detail in the original draw.
	float edge = smoothstep(0.55,0.84,dd) * (1.0-smoothstep(0.86,1.08,dd));
	float crystals = smoothstep(0.35,0.64,nm.g + (lum-0.45)*0.4);
	if (mode == 2) {
		float frost = edge * crystals;
		col = mix(col,vec3(0.48,0.57,0.60),frost);
		alpha = max(alpha,frost * 0.84);
		rough = mix(rough,0.21,frost);
	} else if (mode == 0) {
		col = mix(col,vec3(0.04,0.025,0.012),edge);
		alpha = max(alpha,edge * crystals * 0.82);
	} else {
		rough = mix(rough,0.09,edge);
		alpha = max(alpha,edge * crystals * 0.68);
		emit += vec3(0.09,0.21,0.32) * edge * crystals * (0.4+heat);
	}
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
	NORMAL_MAP = nm;
	ROUGHNESS = rough;
	EMISSION = emit * mask;
}
