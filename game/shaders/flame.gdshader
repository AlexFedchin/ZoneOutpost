shader_type spatial;
// One sheet of flame: a tapering body torn apart by noise that rushes upwards.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float seed = 0.0;
uniform float power = 1.0;
uniform float lean = 0.0;

void vertex() {
	// turn about the vertical axis towards the camera
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - c;
	to.y = 0.0;
	to = normalize(to);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	float sx = length(MODEL_MATRIX[0].xyz), sy = length(MODEL_MATRIX[1].xyz);
	vec3 w = c + side * VERTEX.x * sx + vec3(0.0, VERTEX.y * sy, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}

float n(vec2 p) { return texture(noise_tex, p).r; }

void fragment() {
	float h = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME + seed * 17.0;
	// slow sway of the whole flame, quick curl of its tips
	x += (n(vec2(seed * 0.37, t * 0.09)) - 0.5) * 1.1 * h * h;
	x += (n(vec2(x * 0.10 + seed, h * 0.16 - t * 0.34)) - 0.5) * 1.5 * h;
	x += (n(vec2(x * 0.26 + seed * 1.7, h * 0.34 - t * 0.62)) - 0.5) * 0.75 * (0.15 + h);
	float wide = (0.70 * pow(1.0 - h, 0.65) + 0.02) * smoothstep(-0.06, 0.16, h);
	float body = 1.0 - abs(x) / max(wide, 0.001);
	// tongues: noise eats the flame away, more and more towards the top
	float e = n(vec2(x * 0.13 + seed * 2.3, h * 0.22 - t * 0.50)) * 0.6 + n(vec2(x * 0.33 + seed, h * 0.52 - t * 0.95)) * 0.4;
	float f = body * 1.15 - (1.0 - smoothstep(0.28, 0.68, e)) * (0.35 + 1.5 * h);
	f = smoothstep(0.0, 0.75, f);
	float core = f * f * (1.0 - h * 0.75);
	vec3 col = mix(vec3(0.55, 0.045, 0.004), vec3(1.0, 0.24, 0.025), smoothstep(0.0, 0.45, f));
	col = mix(col, vec3(1.0, 0.56, 0.13), smoothstep(0.25, 0.85, core + f * 0.25));
	col = mix(col, vec3(1.0, 0.86, 0.52), smoothstep(0.55, 1.0, core));
	col += vec3(0.02, 0.05, 0.22) * smoothstep(0.16, 0.0, h) * f * 0.5;      // blue at the wood
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float soft = clamp((-(up.z / up.w) + VERTEX.z) * 4.0 + 0.45, 0.0, 1.0);
	ALBEDO = col * f * (0.75 + core * 1.5) * power * soft * smoothstep(1.0, 0.8, h);
}
