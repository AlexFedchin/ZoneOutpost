// Anti-tiling for repeating textures: every sample is taken twice, the second time rotated ~37
// degrees, stretched 2.3x and shifted, and the two are mixed by a slow noise in world space.
// The mix keeps the contrast (variance-preserving), so the texture does not wash out.
const mat2 AT_ROT = mat2(vec2(0.7986, 0.6018), vec2(-0.6018, 0.7986)) * 0.43;
float at_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419)) * 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float at_vnoise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(at_hash(i), at_hash(i + vec3(1, 0, 0)), f.x), mix(at_hash(i + vec3(0, 1, 0)), at_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(at_hash(i + vec3(0, 0, 1)), at_hash(i + vec3(1, 0, 1)), f.x), mix(at_hash(i + vec3(0, 1, 1)), at_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// weight of the second sample, 0..1, mostly near 0 or 1 so the two do not ghost
float at_weight(vec3 world) {
	return smoothstep(0.30, 0.70, at_vnoise(world * 0.23) * 0.65 + at_vnoise(world * 0.61 + 3.1) * 0.35);
}
vec2 at_uv(vec2 uv, float seed) { return AT_ROT * uv + vec2(0.37, 0.61) * (seed + 1.0); }
vec2 at_grad(vec2 g) { return AT_ROT * g; }
// for textures with a direction (brick courses, formwork): no turning, only a shift and a slight stretch
vec2 at_uv_s(vec2 uv, float seed) { return uv * 1.13 + vec2(0.37, 0.61) * (seed + 1.0); }
vec2 at_grad_s(vec2 g) { return g * 1.13; }
vec3 at_normal_s(vec3 n2) { return n2; }
// the second normal, turned back to the first one's frame; n is 0..1 as stored
vec3 at_normal(vec3 n2) {
	vec2 d = (n2.xy * 2.0 - 1.0) * mat2(vec2(0.7986, 0.6018), vec2(-0.6018, 0.7986));
	return vec3(d * 0.5 + 0.5, n2.z);
}
// mixes the colours and brings the contrast back to the texture's own
vec3 at_color(vec3 a, vec3 b, vec3 mean, float k) {
	vec3 m = mix(a, b, k);
	return max(mean + (m - mean) * inversesqrt(k * k + (1.0 - k) * (1.0 - k)), vec3(0.0));
}
