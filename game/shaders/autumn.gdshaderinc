// Late autumn: whatever is green turns to straw, olive and rust. Bark, dry
// stalks and flowers keep their colour. The same for real plants, the ground
// and the pictures of distant trees, so that they always match.
// age: 0 straw and olive, 1 rusty brown.
vec3 wither(vec3 c, float age) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float green = smoothstep(-0.12, 0.22, (c.g - c.r) / max(c.g, 0.001));
	vec3 dead = l * mix(vec3(1.20, 0.99, 0.30), vec3(1.42, 0.89, 0.32), 0.2 + 0.8 * age);
	c = mix(c, dead, green * 0.96);
	return mix(vec3(l), c, 0.88);
}
