shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;
// A pool of acid lying flush with the ground: slow ripples, darker and thicker in
// the middle, thinning into the earth at the edge, with a ring of burnt ground round it.
uniform float pool = 0.55;          // pool radius as a fraction of the plane's half width
uniform float seed = 0.0;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float height(vec2 p, float t) {
	return vnoise(p * 2.3 + vec2(t * 0.18, -t * 0.12)) * 0.6 + vnoise(p * 5.1 - vec2(t * 0.25, t * 0.2)) * 0.3
		+ 0.1 * sin(p.x * 7.0 + t * 0.9) * sin(p.y * 6.0 - t * 0.7);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float n0 = vnoise(q * 3.0 + seed);
	float d = length(q) * (1.0 + n0 * 0.25);               // noise only shrinks the shape: it never reaches the quad's border
	float body = 1.0 - smoothstep(pool * 0.6, pool, d);
	// the burnt ring stays close to the liquid: the plane is flat, and a wide ring cut straight lines where it met sloping ground
	float burn = (1.0 - smoothstep(pool * 0.9, pool * 1.2, d)) * (0.6 + 0.4 * vnoise(q * 7.0 + seed));
	float mud = smoothstep(pool * 0.45, pool * 0.9, d) * (1.0 - smoothstep(pool, pool * 1.15, d));   // wet dark mud at the margin
	float t = TIME;
	vec2 p = wpos.xz;
	float e = 0.06;
	float h0 = height(p, t);
	vec3 nw = normalize(vec3((h0 - height(p + vec2(e, 0), t)) * 0.45, 1.0, (h0 - height(p + vec2(0, e), t)) * 0.45));
	float bub = 0.0;
	vec2 g = p * 1.6;
	vec2 gi = floor(g);
	for (int k = 0; k < 4; k++) {
		vec2 c = gi + vec2(float(k & 1), float(k >> 1));
		float h = hash(c);
		if (h < 0.6) continue;
		float ph = fract(t * (0.12 + h * 0.1) + h * 9.0);
		vec2 cp = c + vec2(hash(c + 3.1), hash(c + 7.7)) * 0.8;
		float dd = length(g - cp);
		float rr = 0.05 + ph * 0.22;
		bub += smoothstep(0.05, 0.0, abs(dd - rr)) * (1.0 - ph);
		bub += smoothstep(0.1 * (1.0 - ph) + 0.03, 0.0, dd) * (1.0 - smoothstep(0.0, 0.5, ph)) * 0.6;
	}
	bub *= body;
	float mid = smoothstep(pool * 0.85, 0.0, d);
	vec3 deep = vec3(0.022, 0.034, 0.008);                 // murky olive-brown in the middle
	vec3 edge = vec3(0.10, 0.12, 0.012);
	vec3 liquid = mix(edge, deep, mid) * (0.8 + 0.4 * h0);
	vec3 V = normalize(VIEW);
	vec3 nv = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(nv, V), 0.0, 1.0), 3.0);
	vec3 mudc = vec3(0.03, 0.026, 0.014) * (0.6 + 0.8 * vnoise(wpos.xz * 5.0));
	vec3 scorch = vec3(0.05, 0.036, 0.016) * (0.6 + 0.8 * vnoise(wpos.xz * 4.0));
	vec3 ground = mix(scorch, mudc, mud);
	ALBEDO = mix(ground, liquid, body);
	ALPHA = clamp(max(body * mix(0.8, 1.0, mid), burn * 0.7), 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(vec3(0, 1, 0), nw, body), 0.0)).xyz);
	ROUGHNESS = mix(mix(0.95, 0.4, mud), 0.04, body);
	SPECULAR = mix(0.3, 1.0, body);
	// a yellow-green sheen only at the surface, and a faint glow near the edge and in the bubbles
	EMISSION = vec3(0.5, 0.6, 0.03) * body * (fres * 0.12 + (1.0 - mid) * 0.05 + bub * 0.45);
}
