shader_type spatial;
// Walls, ceilings and floors inside the buildings: paint, wallpaper, tiles and
// parquet after forty years without people. Needs no texture coordinates.
uniform int style = 0;          // 0 painted to the shoulder, 1 wallpaper, 2 tiles, 3 floor, 4 rug (uses UV)
uniform vec3 base : source_color = vec3(0.6);       // whitewash, paper or the rug's ground
uniform vec3 ink : source_color = vec3(0.2, 0.3, 0.3);   // paint, or the pattern
uniform int pattern = 0;
uniform float floor_y = 0.0;
uniform float line_y = 1.55;    // how high the paint or the tiles reach
uniform float tile = 1.0;       // metres per tile
uniform float worn = 1.0;
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mould : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float flower(vec2 p) {          // a bouquet in the middle of each cell
	vec2 c = fract(p) - 0.5;
	float r = length(c) * 2.0;
	float a = atan(c.y, c.x);
	return smoothstep(0.08, -0.04, r - 0.52 - 0.18 * cos(a * 5.0)) * (0.55 + 0.45 * smoothstep(0.1, 0.25, abs(r - 0.28)));
}

void fragment() {
	float h = wpos.y - floor_y;
	vec2 uv = abs(wn.y) > 0.6 ? wpos.xz : vec2(dot(wpos.xz, vec2(wn.z, -wn.x)), h);
	float n1 = texture(noise_tex, uv * vec2(0.11, 0.09) + wn.xz * 0.37).r;
	float n2 = texture(noise_tex, uv * 0.67 + wn.zx * 0.53).r;
	float n3 = texture(noise_tex, uv * 3.1).r;
	vec3 pl = texture(plaster, uv * 0.35).rgb;
	vec3 white = base * (0.72 + 0.45 * pl.r);
	vec3 c;
	float r = 0.92;
	if (style == 0) {
		float edge = line_y + (n3 - 0.5) * 0.012;
		float paint = step(h, edge) * step(abs(wn.y), 0.5);
		c = mix(white, ink * (0.85 + 0.3 * pl.r), paint);
		c = mix(c, ink * 0.45, paint * smoothstep(0.035, 0.03, abs(h - line_y + 0.02)));
		float chip = smoothstep(0.64, 0.67, n1 * 0.65 + n2 * 0.4 + (n3 - 0.5) * 0.08);
		c = mix(c, pl * vec3(0.46, 0.44, 0.40), chip * worn * mix(0.55, 1.0, paint));
		c *= mix(1.0, 0.55, smoothstep(0.015, 0.0, abs(n1 * 0.65 + n2 * 0.4 + (n3 - 0.5) * 0.08 - 0.652)) * paint);
		r = mix(0.95, 0.5, paint * (1.0 - chip));
	} else if (style == 1) {
		float k;
		if (pattern == 0) k = flower(vec2(uv.x / 0.21, uv.y / 0.28 + 0.5 * mod(floor(uv.x / 0.21), 2.0)));
		else if (pattern == 1) k = smoothstep(0.1, 0.2, abs(fract(uv.x / 0.12) - 0.5)) * 0.6 + 0.4 * flower(vec2(uv.x / 0.24 + 0.5, uv.y / 0.3)) ;
		else if (pattern == 2) k = smoothstep(0.45, 0.6, 0.5 + 0.25 * cos(uv.x * 41.9) * cos(uv.y * 31.4) + 0.25 * cos(uv.x * 20.9 + uv.y * 15.7) * cos(uv.x * 20.9 - uv.y * 15.7));
		else k = 0.7 * step(0.62, fract(uv.x / 0.09)) + 0.3 * step(0.9, fract(uv.x / 0.045));
		c = mix(base, ink, k * 0.6) * (0.85 + 0.2 * pl.r);
		c *= 1.0 - 0.25 * smoothstep(0.006, 0.0, abs(fract(uv.x / 0.53) - 0.5) * 0.53);      // seams
		// it comes off in strips, from the top and the seams
		float strip = fract(sin(floor(uv.x / 0.53 + 0.5) * 91.7 + wn.x * 13.0) * 437.5);
		float peel = smoothstep(0.0, 0.015, h - 3.15 + pow(strip, 3.0) * 2.1 + (n3 - 0.5) * 0.35 + (n2 - 0.5) * 0.5);
		float patch_ = smoothstep(0.665, 0.675, n1 * 0.7 + n2 * 0.32 + (n3 - 0.5) * 0.06);
		float off = max(peel, patch_) * worn;
		c = mix(c, pl * vec3(0.50, 0.47, 0.42) * (0.7 + 0.5 * n2), off);
		c *= 1.0 - 0.45 * worn * (smoothstep(0.02, 0.0, abs(n1 * 0.7 + n2 * 0.32 + (n3 - 0.5) * 0.06 - 0.655)) * (1.0 - off));
		if (h < 0.085) c = vec3(0.13, 0.075, 0.045) * (0.7 + 0.6 * n2);      // skirting board
	} else if (style == 2) {
		vec2 cell = floor(uv / 0.15);
		float gone = step(0.93, fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5)) * step(0.4, n1);
		float tiled = step(h, line_y) * step(abs(wn.y), 0.5);
		vec3 t = texture(tex, uv / tile).rgb * base;
		vec2 g = abs(fract(uv / 0.15) - 0.5);
		t = t * (1.0 - 0.35 * smoothstep(0.47, 0.49, max(g.x, g.y)));
		c = mix(white * ink, mix(t, pl * 0.4, gone), tiled);
		r = mix(0.95, 0.3, tiled * (1.0 - gone));
	} else if (style == 3) {
		c = texture(tex, uv / tile).rgb * base;
		r = texture(rough_tex, uv / tile).g;
		float grime = smoothstep(0.35, 0.75, n1);
		c *= mix(1.0, 0.62, grime * worn);
		c = mix(c, vec3(0.20, 0.18, 0.15) * (0.6 + 0.6 * n3), smoothstep(0.45, 1.0, n2 * 0.6 + n1 * 0.5) * 0.45 * worn);      // dust and plaster
		c = mix(c, vec3(0.42, 0.40, 0.36), smoothstep(0.76, 0.78, n3) * smoothstep(0.55, 0.65, n2) * 0.6 * worn);
		r = mix(r, 0.95, 0.6 + 0.4 * grime);
	} else {
		// a machine-made carpet: field of rosettes, a medallion, a border
		vec2 m = (UV - 0.5) * vec2(tile, 1.0) * 2.0;        // -tile..tile, -1..1
		vec2 gap = vec2(tile, 1.0) - abs(m);
		float e = min(gap.x, gap.y);
		vec3 gold = vec3(0.36, 0.27, 0.13);
		c = mix(base, mix(ink, gold, 0.35), flower(m * 4.0) * 0.8);
		float d = abs(m.x) * 0.62 + abs(m.y) + 0.05 * cos(atan(m.y, m.x) * 8.0);
		c = mix(c, ink, step(d, 0.62));
		c = mix(c, gold, smoothstep(0.02, 0.0, abs(d - 0.62)) + smoothstep(0.015, 0.0, abs(d - 0.30)));
		c = mix(c, base * 1.2, step(d, 0.30));
		c = mix(c, gold, flower(m * 2.6 + 0.5) * step(d, 0.62) * 0.7);
		c = mix(c, mix(ink, gold, flower(m * 6.0) * 0.8), step(e, 0.24));
		c = mix(c, gold, smoothstep(0.02, 0.005, abs(e - 0.24)) + smoothstep(0.02, 0.005, abs(e - 0.05)));
		c *= 0.75 + 0.5 * n3;
		c = mix(c, vec3(0.16, 0.14, 0.11), smoothstep(0.45, 0.75, n1) * 0.55);
	}
	if (style < 3) {      // damp, soot and dust
		vec3 mo = texture(mould, uv * 0.28).rgb;
		float wet = smoothstep(0.50, 0.95, n1 + 0.20 * smoothstep(2.2, 3.3, h) + 0.16 * smoothstep(0.7, 0.0, h) - 0.1);
		c = mix(c, c * mix(vec3(1.0), mo, 0.75) * vec3(0.72, 0.68, 0.56), wet * worn);
		float run = texture(noise_tex, vec2(uv.x * 0.31 + n2 * 0.02, uv.y * 0.035)).r;
		c *= 1.0 - 0.22 * worn * smoothstep(0.5, 0.85, run) * step(abs(wn.y), 0.5);
		c *= 0.72 + 0.28 * smoothstep(0.0, 0.5, h);
		c *= 0.80 + 0.20 * smoothstep(3.35, 2.8, h) + 0.2 * step(0.5, abs(wn.y));
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = 0.3;
}
