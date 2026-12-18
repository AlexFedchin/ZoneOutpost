shader_type spatial;
// Inside the church: brick under lime render, the render painted long ago (a row of saints in arched panels,
// halos, ornament bands, a painted curtain below), most of it faded, sooted, streaked with damp and fallen off
// in sheets down to the brick. mode 1: an icon panel by its UVs (gold ground, a saint, dark varnish, cracks).
// Walls need no texture coordinates (the position along the wall is used).
render_mode cull_disabled;
uniform int mode = 0;
uniform float floor_y = 0.0;
uniform float seed = 0.0;
uniform sampler2D brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float circle(vec2 p, vec2 c, float r) { return smoothstep(r + 0.01, r - 0.01, length(p - c)); }

// one saint, standing, in a panel `q` (0..1 across, metres up from the panel's foot), facing out
vec4 saint(vec2 q, float k) {
	vec3 ground = mix(vec3(0.17, 0.24, 0.34), vec3(0.48, 0.36, 0.2), step(0.5, fract(k * 7.13)));
	vec3 robe = mix(vec3(0.5, 0.17, 0.12), vec3(0.2, 0.3, 0.24), step(0.5, fract(k * 3.71)));
	vec3 c = ground;
	float x = q.x - 0.5;
	float body = step(abs(x), mix(0.24, 0.15, clamp(q.y / 1.6, 0.0, 1.0))) * step(q.y, 1.62) * step(0.0, q.y);
	float cloak = step(abs(x + 0.03 * sin(q.y * 9.0)), mix(0.27, 0.12, clamp(q.y / 1.5, 0.0, 1.0))) * step(q.y, 1.4) * step(0.25, q.y) * step(0.0, x * sign(fract(k * 5.3) - 0.5) + 0.02);
	float halo = circle(q, vec2(0.5, 1.82), 0.2);
	float head = circle(q, vec2(0.5, 1.8), 0.085);
	float hand = circle(q, vec2(0.5 + 0.09, 1.3), 0.04);
	float book = step(abs(q.x - 0.4), 0.07) * step(abs(q.y - 1.22), 0.09);
	c = mix(c, vec3(0.72, 0.56, 0.26), halo);
	c = mix(c, vec3(0.75, 0.62, 0.4) * 0.55, smoothstep(0.012, 0.0, abs(length(q - vec2(0.5, 1.82)) - 0.2)));
	c = mix(c, robe, body);
	c = mix(c, robe * 0.55 + vec3(0.12, 0.1, 0.06), cloak);
	c = mix(c, vec3(0.62, 0.45, 0.32), max(head, hand));
	c = mix(c, vec3(0.45, 0.12, 0.08), book);
	// folds: darker lines down the robe
	c *= 1.0 - 0.25 * body * smoothstep(0.75, 1.0, sin(x * 70.0 + q.y * 3.0));
	return vec4(c, 1.0);
}

void fragment() {
	vec3 c;
	float rough = 0.95;
	if (mode == 1) {
		// an icon: varnish gone almost black over gold and a saint, the paint cracked into a grid of craquelure
		vec2 q = vec2(UV.x, (1.0 - UV.y) * 2.1);
		vec4 s = saint(vec2(q.x, q.y - 0.05) * vec2(1.0, 1.0), seed);
		vec3 gold = vec3(0.55, 0.4, 0.15);
		float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		c = mix(gold, s.rgb, step(0.07, edge) * step(abs(q.x - 0.5), 0.32) * step(q.y, 1.95));
		c = mix(c, gold * 0.9, smoothstep(0.012, 0.0, abs(edge - 0.07)));
		float n = texture(noise_tex, UV * 1.3 + seed).r;
		float crack = smoothstep(0.03, 0.0, abs(fract(texture(noise_tex, UV * 5.0 + seed * 3.0).r * 9.0) - 0.5) - 0.47);
		c *= 0.32 + 0.35 * n;                         // smoke and varnish
		c *= 1.0 - 0.4 * crack;
		c = mix(c, vec3(0.32, 0.27, 0.2), smoothstep(0.72, 0.82, n) * 0.8);     // paint gone to the gesso
		ALBEDO = c;
		ROUGHNESS = 0.55;
		SPECULAR = 0.35;
	} else {
	float h = wpos.y - floor_y;
	bool flr = abs(wn.y) > 0.6;
	vec2 uv = flr ? wpos.xz : vec2(dot(wpos.xz, vec2(wn.z, -wn.x)), h);
	float n1 = texture(noise_tex, uv * vec2(0.13, 0.1) + wn.xz * 0.37 + seed).r;
	float n2 = texture(noise_tex, uv * 0.61 + wn.zx * 0.53).r;
	float n3 = texture(noise_tex, uv * 2.9).r;
	vec3 br = texture(brick, uv * 0.42).rgb * vec3(0.62, 0.48, 0.42);
	vec3 pl = texture(plaster, uv * 0.35).rgb;
	vec3 lime = vec3(0.66, 0.63, 0.56) * (0.75 + 0.4 * pl.r);
	// the painted scheme on the render
	vec3 paint = lime;
	float band_lo = 1.22;
	float band_hi = 3.55;
	if (h < band_lo - 0.12) {          // a painted curtain: ochre-red with hanging folds
		float fold = 0.5 + 0.5 * sin(uv.x * 9.0);
		paint = mix(vec3(0.42, 0.22, 0.14), vec3(0.55, 0.36, 0.22), fold) * (0.8 + 0.25 * pl.r);
		paint = mix(paint, lime, smoothstep(band_lo - 0.4, band_lo - 0.12, h) * step(0.5, fract(uv.x * 0.9)) * 0.6);
	} else if (h < band_lo + 0.02 || (h > band_hi && h < band_hi + 0.16)) {     // ornament: a running zigzag between lines
		float t = h < band_lo + 0.02 ? (h - band_lo + 0.12) / 0.14 : (h - band_hi) / 0.16;
		float zig = abs(fract(uv.x * 3.0) - 0.5) * 2.0;
		float on = smoothstep(0.1, 0.0, abs(t - (0.2 + 0.6 * zig)));
		paint = mix(vec3(0.55, 0.45, 0.3), vec3(0.45, 0.13, 0.08), on);
		paint = mix(paint, vec3(0.25, 0.17, 0.1), step(t, 0.08) + step(0.92, t));
	} else if (h < band_hi) {          // the saints, one to each arched panel
		float w = 1.35;
		float cell = floor(uv.x / w);
		vec2 q = vec2(fract(uv.x / w), h - band_lo - 0.08);
		float arch = step(length(vec2((q.x - 0.5) * w, max(q.y - 1.68, 0.0))), 0.56) * step(abs(q.x - 0.5) * w, 0.56);
		vec4 s = saint(vec2(0.5 + (q.x - 0.5) * w / 1.1, q.y), cell + seed);
		paint = mix(vec3(0.55, 0.47, 0.34), s.rgb, arch);
		paint = mix(paint, vec3(0.3, 0.2, 0.12), smoothstep(0.02, 0.0, abs(length(vec2((q.x - 0.5) * w, max(q.y - 1.68, 0.0))) - 0.57)) * step(q.y, 2.3));
	}
	// faded: a white bloom of lime and damp over the colours, stronger up high where the rain got in
	float fade = 0.35 + 0.35 * n1 + 0.2 * smoothstep(2.6, 4.0, h);
	paint = mix(paint, lime, clamp(fade, 0.0, 0.85));
	// the render has come off in sheets: the brick shows, a raw edge of lime round each hole
	float off = n1 * 0.62 + n2 * 0.38 + (n3 - 0.5) * 0.08 + 0.12 * smoothstep(0.8, 0.0, h) + 0.1 * smoothstep(3.0, 4.1, h);
	float gone = smoothstep(0.585, 0.6, off);
	float rim = smoothstep(0.03, 0.0, abs(off - 0.592));
	c = mix(paint, br, gone);
	c = mix(c, lime * 1.08, rim * 0.7);
	// soot from a thousand candles, damp runs, green at the foot
	float run = texture(noise_tex, vec2(uv.x * 0.37 + n2 * 0.03, uv.y * 0.04)).r;
	c *= 1.0 - 0.35 * smoothstep(0.5, 0.85, run);
	c *= 1.0 - 0.3 * smoothstep(2.4, 4.2, h) * n2;
	c = mix(c, c * vec3(0.55, 0.62, 0.42), smoothstep(0.9, 0.0, h) * 0.6 * n2);
	c *= 0.75 + 0.25 * smoothstep(0.0, 0.45, h);
	if (flr) c = br * 0.6;
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	}
}
