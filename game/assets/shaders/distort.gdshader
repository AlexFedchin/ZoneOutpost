shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Heat haze and vortices: bends what is behind the surface with a drifting noise
// normal. Put it on a quad, sphere or cylinder. Edges fade out by themselves
// on a mesh with vertex colour alpha, or use `edge` for a quad (uv based).
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float strength = 0.02;        // how far the picture is pushed (screen fraction)
uniform float speed = 0.35;           // how fast the noise drifts
uniform float scale = 1.2;            // noise size over the surface
uniform float swirl = 0.0;            // 0 rises like heat, 1 turns around the centre (uv 0.5)
uniform float edge = 0.35;            // fade towards the border of the uv square
uniform float ball = 0.0;             // 1 on a sphere: fades out towards its outline
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // a for how much colour is added

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - 0.5;
	vec2 dir = mix(vec2(0.0, -1.0), vec2(-c.y, c.x) * 2.0, swirl);
	vec2 t = TIME * speed * dir;
	vec2 a = texture(noise_tex, uv * scale + t).rg;
	vec2 b = texture(noise_tex, uv * scale * 1.7 - t * 0.6 + 0.37).rg;
	vec2 n = (a + b) - 1.0;
	float fade = ball > 0.5 ? clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0) : 1.0 - smoothstep(0.5 - edge, 0.5, length(c));
	vec2 suv = SCREEN_UV + n * strength * fade;
	vec3 col = textureLod(screen, suv, 0.0).rgb;
	ALBEDO = mix(col, col * tint.rgb, tint.a * fade);
	ALPHA = mix(1.0, smoothstep(0.05, 0.75, dot(normalize(NORMAL), normalize(VIEW))), ball);
}
