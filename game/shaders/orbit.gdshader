shader_type spatial;
// What the vortex carries round: leaves, twigs and grit circling, faster in the middle.
// It all draws in as it collapses, flies out when it snaps, lies where it fell, then is
// gathered up again. Per piece (INSTANCE_CUSTOM): orbit radius 0..1, start angle, height, a random.
render_mode cull_disabled, skip_vertex_transform;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform bool leaf = true;
uniform float R = 3.0;
uniform float spin = 1.0;
uniform float collapse = 0.0;       // 0 calm, 1 drawn into the middle
uniform float blast_t = -1.0;       // seconds since it snapped (<0: it hasn't)
uniform float gather = 1.0;         // 1 in orbit, 0 lying where it fell
uniform vec3 tint : source_color = vec3(1.0);
varying vec2 cell;

mat3 turn(vec3 ax, float a) {
	float c = cos(a), s = sin(a), t = 1.0 - c;
	return mat3(vec3(t * ax.x * ax.x + c, t * ax.x * ax.y + s * ax.z, t * ax.x * ax.z - s * ax.y),
		vec3(t * ax.x * ax.y - s * ax.z, t * ax.y * ax.y + c, t * ax.y * ax.z + s * ax.x),
		vec3(t * ax.x * ax.z + s * ax.y, t * ax.y * ax.z - s * ax.x, t * ax.z * ax.z + c));
}

void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float rnd = cu.w;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 origin = MODEL_MATRIX[3].xyz;
	float rad = (0.25 + cu.x * 0.75) * R;
	float w = spin * (0.5 + rnd) * 2.2 / max(rad, 0.5);
	float ang = cu.y + TIME * w + collapse * collapse * 14.0 * (0.5 + rnd);
	float h = cu.z + sin(TIME * (0.8 + rnd) + cu.y * 3.0) * 0.25;
	float rr = rad * (1.0 - collapse * 0.93);
	h = mix(h, 1.1 + (rnd - 0.5) * 0.6, collapse);
	vec3 orbit = vec3(cos(ang) * rr, h, sin(ang) * rr);
	vec3 pos = orbit;
	if (blast_t >= 0.0) {
		float t = blast_t;
		vec3 out_ = normalize(vec3(cos(ang), 0.0, sin(ang)));
		float v = 5.0 + rnd * 9.0;
		float drag = leaf ? 1.6 : 0.4;
		float k = (1.0 - exp(-drag * t)) / drag;
		vec3 fly = vec3(0.0, 1.1, 0.0) + out_ * v * k + vec3(0.0, (3.0 + rnd * 5.0) * k - (leaf ? 1.2 : 4.9) * t * t, 0.0);
		float ground_y = leaf ? 0.03 : 0.02 + size * 0.3;
		fly.y = max(fly.y, ground_y);
		pos = mix(fly, orbit, gather);
	}
	float tumble = TIME * (2.0 + rnd * 5.0) * (1.0 + collapse * 3.0);
	vec3 ax = normalize(vec3(sin(rnd * 40.0), cos(rnd * 17.0), sin(rnd * 9.0 + 1.0)));
	mat3 rot = turn(ax, tumble * (blast_t >= 0.0 && gather < 0.05 && pos.y < 0.06 ? 0.0 : 1.0) + rnd * 6.28);
	vec3 world = origin + pos + rot * (VERTEX * size);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (rot * NORMAL));
	float i = floor(rnd * 8.0);
	cell = vec2(mod(i, 4.0), floor(i / 4.0));
}

void fragment() {
	if (leaf) {
		vec4 c = texture(atlas, (UV + cell) / vec2(4.0, 2.0));
		if (c.a < 0.5) discard;
		ALBEDO = c.rgb * tint * 0.8;
		BACKLIGHT = c.rgb * 0.4;
		ROUGHNESS = 0.8;
	} else {
		ALBEDO = tint;
		ROUGHNESS = 0.95;
	}
}
