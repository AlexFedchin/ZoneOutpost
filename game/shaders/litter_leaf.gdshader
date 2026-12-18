shader_type spatial;
// Fallen leaves lying about (MultiMesh): one of eight real ones from the atlas per instance, curled a little, still.
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(0.4, 0.3, 0.2);

varying float v_seed;

void vertex() {
	float seed = fract(sin(float(INSTANCE_ID) * 12.9898 + tint.r * 7.0) * 43758.5453);
	v_seed = seed;
	float f = floor(seed * 8.0);
	vec3 v = VERTEX;
	v.z += (v.x * v.x * 6.0 - v.y * v.y * 2.0) * 0.5 + v.x * (seed - 0.5) * 0.4;     // curled, slightly tilted
	VERTEX = v;
	UV = (UV + vec2(mod(f, 4.0), floor(f / 4.0))) / vec2(4.0, 2.0);
}

void fragment() {
	vec4 t = texture(atlas, UV);
	ALBEDO = t.rgb * tint * (0.8 + 0.4 * v_seed);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.9;
}
