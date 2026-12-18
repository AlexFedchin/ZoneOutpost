shader_type spatial;
// Grass, dirt, forest floor, broken asphalt and pavements, mixed from a mask
// that ground.gd paints. Layers: 0 grass 1 mossy earth 2 leaves 3 dirt 4 asphalt 5 pavement.
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_arr : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask : filter_linear, repeat_disable;       // r asphalt, g pavement, b dirt
global uniform float zone_wet;
global uniform float zone_rain;
uniform sampler2D litter : filter_linear, repeat_disable, hint_default_black;   // r foot of a wall, g under a leafy tree
uniform vec3 ripple = vec3(0.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D tufts : filter_linear, repeat_disable, hint_default_black;
uniform float mask_size = 344.0;
uniform vec4 district = vec4(-104.0, -97.0, 96.0, 122.0);     // x0 z0 x1 z1
uniform vec4 hole = vec4(0.0);      // x0 z0 x1 z1: cut away
varying vec3 wpos;
#include "res://shaders/autumn.gdshaderinc"
#include "res://shaders/antitile.gdshaderinc"

vec2 h2(vec2 c) { return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453); }
// distance to the nearest cell border (in cells): a net of cracks
float cell_edge(vec2 x) {
	vec2 ip = floor(x), fp = fract(x);
	float d1 = 8.0, d2 = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 r = g + h2(ip + g) - fp;
		float d = dot(r, r);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d;
	}
	return sqrt(d2) - sqrt(d1);
}

// raindrops landing in a puddle: a ring from each, two drops a second per 45 cm cell
vec2 rain_rings(vec2 p, float t) {
	vec2 acc = vec2(0.0);
	for (int k = 0; k < 3; k++) {
		vec2 q = p * 2.2 + vec2(0.37, 0.71) * float(k);
		vec2 id = floor(q);
		vec2 r = h2(id + float(k) * 13.0);
		vec2 d = fract(q) - 0.5 - (r - 0.5) * 0.3;
		float ph = fract(t * (0.8 + 0.4 * r.y) + r.x);
		float dist = length(d);
		float rad = ph * 0.35;
		float ring = sin((dist - rad) * 70.0) * smoothstep(0.06, 0.0, abs(dist - rad)) * (1.0 - ph);
		acc += d / max(dist, 0.001) * ring;
	}
	return acc;
}

// one layer, sampled twice (the second turned and stretched) so that it does not repeat
void layer_s(float li, vec2 uv, vec2 gx, vec2 gy, float k, out vec4 al, out float rg, out vec3 nm) {
	vec3 u1 = vec3(uv, li);
	vec3 u2 = vec3(at_uv(uv, li), li);
	vec2 g2x = at_grad(gx), g2y = at_grad(gy);
	vec3 a1 = textureGrad(albedo_arr, u1, gx, gy).rgb;
	vec3 a2 = textureGrad(albedo_arr, u2, g2x, g2y).rgb;
	al = vec4(at_color(a1, a2, textureLod(albedo_arr, vec3(0.0, 0.0, li), 9.0).rgb, k), 1.0);
	rg = mix(textureGrad(rough_arr, u1, gx, gy).r, textureGrad(rough_arr, u2, g2x, g2y).r, k);
	nm = mix(textureGrad(normal_arr, u1, gx, gy).rgb, at_normal(textureGrad(normal_arr, u2, g2x, g2y).rgb), k);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	if (p.x > hole.x && p.x < hole.z && p.y > hole.y && p.y < hole.w) discard;
	float n0 = texture(noise_tex, p * 0.011).r;
	float n1 = texture(noise_tex, p * 0.047 + 0.31).r;
	float n2 = texture(noise_tex, p * 0.31).r;
	float n3 = texture(noise_tex, p * 1.3 + 0.7).r;
	vec4 m = texture(mask, p / mask_size + 0.5);
	float rag = (n2 - 0.5) * 0.34 + (n3 - 0.5) * 0.18;
	float asph = smoothstep(0.46, 0.54, m.r + rag);
	float pave = smoothstep(0.46, 0.54, m.g + rag * 0.7) * (1.0 - asph);
	// thirty years of roots: holes in the surface, grown over
	float worn = smoothstep(0.62, 0.70, n1 * 0.62 + n2 * 0.38);
	asph *= 1.0 - worn * 0.95;
	pave *= 1.0 - smoothstep(0.54, 0.62, n1 * 0.5 + n2 * 0.5) * 0.95;
	// plants break through: a collar of soil and moss around every tuft
	float tf = texture(tufts, p / mask_size + 0.5).r;
	float patch_ = smoothstep(0.16, 0.42, tf + (n2 - 0.5) * 0.5 + (n3 - 0.5) * 0.35) * step(0.004, tf);
	float rim = smoothstep(0.02, 0.2, tf + (n2 - 0.5) * 0.4) * step(0.004, tf) * (1.0 - patch_);
	asph *= 1.0 - patch_;
	pave *= 1.0 - patch_;
	vec2 out2 = max(district.xy - p, p - district.zw);
	float forest = smoothstep(-14.0, 6.0, max(out2.x, out2.y) + (n1 - 0.5) * 26.0);
	float dirt = smoothstep(0.42, 0.6, m.b + rag) + smoothstep(0.57, 0.66, n0 * 0.5 + n2 * 0.5) * 0.8 * (1.0 - forest);
	float edge = smoothstep(0.10, 0.45, max(m.r, m.g)) * (1.0 - asph) * (1.0 - pave);
	dirt = clamp(dirt + edge * 0.7 * smoothstep(0.35, 0.6, n2), 0.0, 1.0);
	dirt = mix(dirt, 0.25 + 0.45 * smoothstep(0.4, 0.6, n3), patch_);
	float w[6];
	float soft = 1.0 - clamp(asph + pave, 0.0, 1.0);
	float mossy = mix(smoothstep(0.42, 0.58, n0 * 0.45 + n1 * 0.55), 0.75, patch_);
	w[4] = asph; w[5] = pave;
	w[2] = soft * forest * (1.0 - dirt);
	w[3] = soft * dirt;
	w[1] = soft * (1.0 - forest) * (1.0 - dirt) * mossy;
	w[0] = soft * (1.0 - forest) * (1.0 - dirt) * (1.0 - mossy);
	const float tile[6] = float[](0.42, 0.28, 0.30, 0.33, 0.21, 0.36);
	const vec3 tint[6] = vec3[](vec3(0.80, 0.80, 0.56), vec3(0.50, 0.50, 0.44), vec3(0.50, 0.54, 0.47), vec3(0.52, 0.53, 0.52), vec3(0.92, 0.90, 0.86), vec3(0.58, 0.57, 0.53));
	vec2 dx = dFdx(p), dy = dFdy(p);
	float atk = at_weight(vec3(p.x, 0.0, p.y));
	vec4 a = vec4(0.0); vec3 nm = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		if (w[i] > 0.01) {
			vec4 s; float r; vec3 nn;
			layer_s(float(i), p * tile[i], dx * tile[i], dy * tile[i], atk, s, r, nn);
			s.rgb *= tint[i];
			s.a = r;
			a += s * w[i];
			nm += nn * w[i];
		}
	}
	float tot = w[0] + w[1] + w[2] + w[3] + w[4] + w[5];
	a /= tot; nm /= tot;
	float soil = clamp(1.0 - asph - pave, 0.0, 1.0);
	a.rgb = mix(a.rgb, mix(vec3(dot(a.rgb, vec3(0.3, 0.59, 0.11))), a.rgb, 0.62) * vec3(1.03, 0.98, 0.84), soil);
	a.rgb = mix(a.rgb, wither(a.rgb, n0), soil);
	// moss creeping over the forest floor
	a.rgb = mix(a.rgb, vec3(0.105, 0.095, 0.045), forest * soil * smoothstep(0.45, 0.65, n1 * 0.5 + n2 * 0.5) * 0.75);
	// the moss itself, brightest in the middle, thinning out over the cracks
	a.rgb = mix(a.rgb, vec3(0.076, 0.070, 0.032) * (0.6 + 0.8 * n3), patch_ * smoothstep(0.35, 0.6, n2 * 0.5 + n3 * 0.5) * 0.7);
	a.rgb *= 1.0 - rim * 0.42;
	// ---- dry leaves heaped against the walls, along the kerbs and under the yard trees
	vec2 lt = texture(litter, p / mask_size + 0.5).rg;
	float kerb = asph * (1.0 - smoothstep(0.55, 0.8, m.r)) + pave * (1.0 - smoothstep(0.55, 0.8, m.g)) * 0.7;
	// thick in a narrow drift against the wall, thinning to single leaves further out
	float heap = clamp(pow(lt.r, 2.4) * 1.0 + lt.g * 0.75 + kerb * 0.55, 0.0, 1.0);
	float leafy = smoothstep(0.5, 0.85, heap + (n2 - 0.5) * 0.6 + (n3 - 0.5) * 0.55) * (1.0 - forest) * (1.0 - patch_);
	if (leafy > 0.01) {
		vec4 lv; float lr; vec3 ln;
		layer_s(2.0, p * 0.37, dx * 0.37, dy * 0.37, atk, lv, lr, ln);
		lv.rgb = mix(vec3(dot(lv.rgb, vec3(0.3, 0.59, 0.11))), lv.rgb, 0.5) * vec3(0.6, 0.53, 0.42);   // a year old, brown
		lv.a = lr;
		a = mix(a, lv, leafy * 0.9);
		nm = mix(nm, ln, leafy * 0.9);
	}
	// the foot of a wall: shade, and a skirt of dust and soil washed off the roof
	float foot = lt.r * lt.r;
	a.rgb *= 1.0 - foot * 0.38;
	a.rgb = mix(a.rgb, vec3(0.12, 0.105, 0.08) * (0.7 + 0.6 * n3), foot * (asph + pave) * smoothstep(0.3, 0.7, n2) * 0.55);
	// large-scale variation so the tiling does not show
	a.rgb *= 0.72 + 0.5 * n0 * (0.6 + 0.8 * n1);
	// mud and dust on the hard surfaces, damp patches that catch the sky
	float hard = asph + pave;
	a.rgb = mix(a.rgb, vec3(0.13, 0.115, 0.085), hard * smoothstep(0.46, 0.68, n1) * 0.55);
	float wet = asph * smoothstep(0.36, 0.28, n1 * 0.7 + n0 * 0.3);
	// rain: everything soaks, and puddles stand in the hollows
	float pool = (hard + soil * 0.5) * smoothstep(0.50, 0.40, n1 * 0.6 + n0 * 0.4) * zone_wet;
	a.rgb *= 1.0 - zone_wet * 0.32;
	a.a = mix(a.a, a.a * 0.55, zone_wet * hard);
	wet = max(wet, max(pool, foot * zone_wet * 0.8));       // water off the roofs runs down the walls
	nm = mix(nm, vec3(0.5, 0.5, 1.0), pool * 0.85);
	a.rgb *= 1.0 - wet * 0.45;
	float rough = mix(mix(a.a, 0.22, wet * 0.8), 0.06, pool * 0.8);
	// ---- age of the road: cracks, moss, potholes, standing water
	float near = smoothstep(95.0, 25.0, -VERTEX.z);
	float road = asph * (1.0 - pave);
	float pv = max(road, pave * 0.6);
	vec2 wp = p + (vec2(n2, n3) - 0.5) * 0.9;
	float e1 = cell_edge(wp * 0.27);
	float e2 = cell_edge(wp * 0.83 + 7.3);
	float crack = 1.0 - smoothstep(0.0, 0.022 + 0.03 * n3, e1);
	crack = max(crack, (1.0 - smoothstep(0.0, 0.03, e2)) * smoothstep(0.42, 0.58, n1) * 0.8);
	float cwide = 1.0 - smoothstep(0.0, 0.10 + 0.12 * n2, e1 * (0.6 + 0.8 * n3));
	crack *= pv * near * (1.0 - leafy);
	// moss along the cracks and where the asphalt meets the earth
	float rim_band = smoothstep(0.30, 0.52, m.r) * (1.0 - smoothstep(0.62, 0.85, m.r));
	float moss = clamp(cwide * pv * smoothstep(0.35, 0.65, n1 * 0.5 + n2 * 0.5) * 0.85 + rim_band * asph * smoothstep(0.30, 0.55, n2 * 0.6 + n3 * 0.4) * 0.9, 0.0, 1.0);
	a.rgb = mix(a.rgb, vec3(0.065, 0.075, 0.028) * (0.7 + 0.7 * n3), moss * 0.75 * near);
	a.rgb *= 1.0 - crack * 0.72;
	rough = mix(rough, 0.95, crack * 0.5);
	// potholes: a hole in some cells, gravel inside, a broken rim
	vec2 ph = p / 7.0;
	vec2 pi_ = floor(ph);
	vec2 pr = h2(pi_ + 3.7);
	vec2 pc = pi_ + 0.2 + 0.6 * h2(pi_ + 11.1);
	float exists = step(0.62, pr.x) * step(0.35, asph) * pv;
	float pd = length((ph - pc) * 7.0 * vec2(1.0, 1.0 + 0.5 * pr.y)) + (n3 - 0.5) * 0.28 + (n2 - 0.5) * 0.2;
	float prad = 0.30 + 0.55 * pr.y;
	float hole_ = smoothstep(prad, prad * 0.55, pd) * exists * near;
	float prim = smoothstep(prad * 1.45, prad, pd) * (1.0 - smoothstep(prad, prad * 0.8, pd)) * exists * near;
	vec3 gravel = vec3(0.17, 0.155, 0.13) * (0.55 + 0.9 * n3);
	a.rgb = mix(a.rgb, gravel, hole_);
	a.rgb *= 1.0 - prim * 0.25;
	rough = mix(rough, 0.97, hole_);
	vec2 gr = (vec2(texture(noise_tex, p * 1.3 + 0.7 + vec2(0.004, 0.0)).r, texture(noise_tex, p * 1.3 + 0.7 + vec2(0.0, 0.004)).r) - n3) * 40.0;
	nm = mix(nm, vec3(0.5 + gr.x * 0.5, 0.5 + gr.y * 0.5, 1.0), hole_ * 0.8);
	nm.xy += normalize(pc - ph + 0.0001) * 0.18 * prim;
	// puddles: the hollows keep water, the potholes most of all, and more of it in the rain
	float low = smoothstep(0.44, 0.34, texture(noise_tex, p * 0.021 + 0.57).r * 0.7 + n1 * 0.3);
	float keep = 0.45 + 0.55 * zone_wet;
	float pud = clamp(low * pv * keep + hole_ * (0.45 + 0.55 * zone_wet) * smoothstep(0.35, 0.7, n1 + 0.3), 0.0, 1.0);
	pud = smoothstep(0.35, 0.6, pud + (n2 - 0.5) * 0.3) * near;
	a.rgb = mix(a.rgb, a.rgb * vec3(0.36, 0.39, 0.42), pud);
	nm = mix(nm, vec3(0.5, 0.5, 1.0), pud);
	rough = mix(rough, 0.04, pud);
	ALBEDO = a.rgb;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, 0.78, pud);
	if (pud > 0.02 && ripple.z > 0.0) {
		vec2 wave = p - ripple.xy;
		float dist = length(wave);
		nm.xy += wave / max(0.01, dist) * sin(dist * 15.0 - TIME * 5.0)
			* (1.0 - smoothstep(3.0, 9.0, dist)) * 0.054 * pud * ripple.z;
	}
	if (pud > 0.02 && zone_rain > 0.02) {
		nm.xy += rain_rings(p, TIME) * 0.3 * pud * zone_rain * smoothstep(32.0, 12.0, -VERTEX.z);
	}
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.2;
}
