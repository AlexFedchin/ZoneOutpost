shader_type canvas_item;
// The last touch on the picture: a little sharpening against TAA blur, a cold
// shadow / warm light grade, vignette and film grain.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float grain = 0.028;
uniform float sharp = 0.42;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 n = texture(screen, SCREEN_UV + vec2(px.x, 0.0)).rgb + texture(screen, SCREEN_UV - vec2(px.x, 0.0)).rgb
		+ texture(screen, SCREEN_UV + vec2(0.0, px.y)).rgb + texture(screen, SCREEN_UV - vec2(0.0, px.y)).rgb;
	vec3 d = c - n * 0.25;
	c += clamp(d, -0.08, 0.08) * sharp * 2.0;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c *= mix(vec3(0.94, 1.0, 1.04), vec3(1.04, 1.0, 0.94), smoothstep(0.05, 0.75, l));
	float v = distance(SCREEN_UV, vec2(0.5));
	c *= 1.0 - smoothstep(0.42, 0.95, v) * 0.42;
	float r = fract(sin(dot(floor(SCREEN_UV / px / 1.4) + fract(TIME * 7.0) * 100.0, vec2(12.9898, 78.233))) * 43758.5453);
	c += (r - 0.5) * grain * (1.0 - l * 0.5);
	COLOR = vec4(c, 1.0);
}
