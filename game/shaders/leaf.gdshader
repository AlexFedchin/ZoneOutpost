shader_type spatial;
// The leaves blowing about: one of eight real ones from an atlas (CUSTOM.z picks it),
// curled a little and fluttering on their long axis as they tumble.
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(0.5, 0.45, 0.38);

void vertex() {
	float f = mod(floor(INSTANCE_CUSTOM.z * 8.0), 8.0);
	float seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	vec3 v = VERTEX;
	v.z += v.x * v.x * 9.0 - v.y * v.y * 3.0;          // curled, not a flat card
	float a = sin(TIME * (1.6 + seed * 2.6) + seed * 40.0) * 1.1;
	VERTEX = vec3(v.x * cos(a) - v.z * sin(a), v.y, v.x * sin(a) + v.z * cos(a));
	NORMAL = vec3(-sin(a), 0.0, cos(a));
	UV = (UV + vec2(mod(f, 4.0), floor(f / 4.0))) / vec2(4.0, 2.0);
}

void fragment() {
	vec4 t = texture(atlas, UV);
	ALBEDO = t.rgb * tint;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.85;
	BACKLIGHT = t.rgb * tint * 0.7;
}
