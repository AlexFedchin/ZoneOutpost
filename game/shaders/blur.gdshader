shader_type canvas_item;
// Behind the PDA held up: everything drawn under this layer (the world, the HUD, the map in
// the corner, the gun's rounds) goes soft and a little darker, as your eyes leave it.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float lod = amount * 3.4;
	vec2 px = SCREEN_PIXEL_SIZE * exp2(lod) * 1.2;
	vec3 c = textureLod(screen, SCREEN_UV, lod).rgb * 0.2;
	// a ring of eight more, turned a little so the steps do not line up
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398 + 0.39;
		c += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * px, lod).rgb * 0.1;
	}
	c = mix(textureLod(screen, SCREEN_UV, 0.0).rgb, c, smoothstep(0.0, 0.35, amount));
	c *= mix(1.0, 0.72, amount);
	COLOR = vec4(c, 1.0);
}
