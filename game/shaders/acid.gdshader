shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;
// A pool of acid lying flush with the ground. Thick murky yellow-green liquid that moves
// slowly, an oily film that shimmers in colour, crusty scum adrift on it, bubbles that rise
// and burst, a crust of salts crystallised round the edge and ground stained and killed
// round that. A bolt (hit, hit_t) sends rings out over it.
uniform sampler2D soil : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float pool = 0.55;          // pool radius as a fraction of the plane's half width
uniform float seed = 0.0;
uniform vec2 hit = vec2(0.0);       // where a bolt fell in (world xz)
uniform float hit_t = 99.0;         // seconds since
// a place can give its pool a look of its own (anomaly.gd: the "look" meta); the defaults are the usual pool
uniform vec3 deep_col = vec3(0.01, 0.014, 0.003);
uniform vec3 shallow_col = vec3(0.07, 0.075, 0.012);
uniform vec3 salt_lo = vec3(0.38, 0.37, 0.26);      // the crust round the edge
uniform vec3 salt_hi = vec3(0.66, 0.64, 0.48);
uniform vec3 dead_out = vec3(0.75, 0.65, 0.4);      // the killed ground, outer edge to the crust
uniform vec3 dead_in = vec3(0.3, 0.27, 0.15);
uniform float reach = 1.4;                          // how far the stain goes, in pool radii
uniform float spec = 0.9;
uniform float gloss = 0.03;                         // the liquid's roughness
uniform vec3 sheen = vec3(0.0);                     // a coloured shine at a glancing angle, so the sky's reflection doesn't wash it pale
uniform vec3 glow_col = vec3(0.35, 0.45, 0.02);
varying vec3 wpos;

// no sin(): it loses its precision on the GPU far from the origin, and the noise turns to blocks
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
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
float height(vec2 p, float t) {
	return vnoise(p * 2.3 + vec2(t * 0.12, -t * 0.08)) * 0.6 + vnoise(p * 5.1 - vec2(t * 0.17, t * 0.13)) * 0.3
		+ 0.06 * sin(p.x * 7.0 + t * 0.6) * sin(p.y * 6.0 - t * 0.5);
}
float rings(vec2 p) {
	float r = length(p - hit);
	float front = hit_t * 1.1;
	return sin((r - front) * 22.0) * exp(-pow((r - front) / 0.35, 2.0)) * exp(-hit_t * 0.9) * step(r, front + 0.5);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float n0 = fbm(q * 2.2 + seed);
	float d = length(q) * (0.9 + n0 * 0.3);                // noise only shrinks the shape: it never reaches the quad's border
	float body = 1.0 - smoothstep(pool * 0.86, pool * 0.98, d);
	float crust = smoothstep(pool * 0.8, pool * 0.97, d) * (1.0 - smoothstep(pool * 1.02, pool * 1.14, d));
	float stain = 1.0 - smoothstep(pool * 1.05, pool * reach, d);
	float t = TIME;
	vec2 p = wpos.xz;
	float e = 0.05;
	float h0 = height(p, t) + rings(p) * 0.6;
	vec3 nw = normalize(vec3((h0 - height(p + vec2(e, 0), t) - rings(p + vec2(e, 0)) * 0.6) * 0.5, 1.0,
		(h0 - height(p + vec2(0, e), t) - rings(p + vec2(0, e)) * 0.6) * 0.5));
	// bubbles: a dome swells, bursts and leaves a ring
	float bub = 0.0;
	float dome = 0.0;
	vec2 g = p * 2.2;
	vec2 gi = floor(g);
	for (int k = 0; k < 4; k++) {
		vec2 c = gi + vec2(float(k & 1), float(k >> 1));
		float h = hash(c + seed);
		if (h < 0.45) continue;
		float ph = fract(t * (0.15 + h * 0.12) + h * 9.0);
		vec2 cp = c + vec2(hash(c + 3.1), hash(c + 7.7)) * 0.8;
		float dd = length(g - cp);
		float grow = smoothstep(0.0, 0.55, ph) * (1.0 - step(0.6, ph));
		dome += smoothstep(0.12 * grow + 0.001, 0.0, dd) * grow;
		float pr = (ph - 0.6) / 0.4;
		bub += smoothstep(0.035, 0.0, abs(dd - 0.05 - pr * 0.3)) * (1.0 - pr) * step(0.6, ph);
	}
	bub *= body;
	dome *= body;
	nw = normalize(nw + vec3(0.0, 0.0, 0.0));
	// the liquid: murky, darker deep in the middle, with slow clouds turning in it
	float mid = smoothstep(pool * 0.9, 0.0, d);
	float cloud = fbm(p * 1.2 + vec2(t * 0.03, -t * 0.02) + fbm(p * 0.8 - t * 0.02) * 1.5);
	vec3 deep = deep_col;
	vec3 shallow = shallow_col;
	vec3 liquid = mix(shallow, deep, mid) * (0.65 + 0.7 * cloud);
	liquid = mix(liquid, vec3(0.3, 0.32, 0.06), smoothstep(0.62, 0.8, cloud) * 0.35);
	// scum adrift, thicker towards the edge
	vec2 drift = vec2(t * 0.012, t * 0.008);
	float scum = smoothstep(0.74, 0.8, fbm(p * 2.6 + drift + seed) + (1.0 - mid) * 0.12) * body;
	vec3 scumc = vec3(0.22, 0.21, 0.1) * (0.6 + 0.6 * vnoise(p * 18.0));
	// the crystallised crust and the dead ground
	vec3 earth = texture(soil, p * 0.33).rgb;
	float grains = vnoise(p * 40.0) * vnoise(p * 13.0 + 2.0);
	vec3 salt = mix(salt_lo, salt_hi, grains) * (0.7 + 0.4 * fbm(p * 6.0));
	vec3 dead = earth * mix(dead_out, dead_in, stain);
	vec3 ground = mix(dead, salt, crust * smoothstep(0.35, 0.6, fbm(p * 7.0 + seed)));
	vec3 V = normalize(VIEW);
	vec3 nv = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(nv, V), 0.0, 1.0), 4.0);
	// an oily film: thin colours that shift with the angle and the slow flow
	float film = fbm(p * 1.6 + vec2(t * 0.02, 0.0)) * 3.0 + fres * 2.0;
	vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (film + vec3(0.0, 0.33, 0.67)));
	liquid += rainbow * 0.022 * smoothstep(0.45, 0.7, fbm(p * 0.9 - seed)) * (1.0 - scum);
	vec3 surf = mix(liquid, scumc, scum);
	surf = mix(surf, vec3(0.3, 0.33, 0.08), dome * 0.5);
	ALBEDO = mix(ground, surf, body);
	ALPHA = clamp(max(body, max(crust, stain * 0.85)), 0.0, 1.0);
	vec3 n_ground = texture(soil_n, p * 0.33).rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(vec3(0, 1, 0), nw, body * (1.0 - scum * 0.7)), 0.0)).xyz);
	NORMAL_MAP = mix(n_ground, vec3(0.5, 0.5, 1.0), body);
	ROUGHNESS = mix(mix(0.9, 0.55, crust), mix(gloss, 0.75, scum), body);
	SPECULAR = mix(0.35, spec, body);
	METALLIC = 0.0;
	// a faint sickly glow from within, strongest in the thin edge, and in the bursting bubbles
	EMISSION = glow_col * body * ((1.0 - mid) * 0.05 + bub * 0.5 + dome * 0.06) * (1.0 - scum)
		+ sheen * body * fres * (1.0 - scum * 0.6);
}
