shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// A far-off tree: a picture of the real one, seen from the nearest of eight
// sides and lit by the surface directions recorded with it. See trees.gd.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float size = 15.0;
uniform float dirt = 0.25;
uniform float fade_r = 85.0;
uniform float depth_shade = 0.35;     // how dark the inside of the crown is
global uniform float zone_wet;
global uniform float zone_detail;
varying flat float v_a;
varying flat float v_b;
varying flat float v_mix;
varying flat float v_fade;
varying flat float v_yaw;
varying vec3 wpos;
#include "res://shaders/autumn.gdshaderinc"
varying flat float v_age;

float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	v_age = smoothstep(0.35, 0.65, textureLod(noise_tex, o.xz * 0.037, 0.0).r);
	float sc = length(MODEL_MATRIX[1].xyz);
	vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float r = fade_r * zone_detail;
	v_fade = smoothstep(r - 7.0, r + 7.0, distance(cam.xz, o.xz));
	vec3 to = IN_SHADOW_PASS ? INV_VIEW_MATRIX[2].xyz : cam - o;
	to.y = 0.0;
	to = normalize(to + vec3(0.0001, 0.0, 0.0));
	v_yaw = atan(MODEL_MATRIX[2].x, MODEL_MATRIX[2].z);
	float a = fract((atan(to.x, to.z) - v_yaw) / TAU + 1.0) * 8.0;
	v_a = mod(floor(a), 8.0);
	v_b = mod(v_a + 1.0, 8.0);
	v_mix = fract(a);
	vec3 right = vec3(to.z, 0.0, -to.x);
	float s = size * sc * (v_fade > 0.0 ? 1.0 : 0.0);
	float up = 1.0 - UV.y;
	wpos = o + right * (UV.x - 0.5) * s + vec3(0.0, up * s, 0.0);
	float w = sin(TIME * 1.3 + wpos.x * 0.35 + wpos.z * 0.27);
	wpos += vec3(w, 0.0, w * 0.6) * 0.06 * up;
	if (IN_SHADOW_PASS) wpos -= to * size * sc * 0.22;      // so that it doesn't shade its own picture
	VERTEX = wpos;
	NORMAL = to;
}

void fragment() {
	// the two sides lie apart in the atlas: take the derivatives before choosing
	vec2 gx = dFdx(UV) / vec2(4.0, 2.0), gy = dFdy(UV) / vec2(4.0, 2.0);
	float h = ign(FRAGCOORD.xy);
	if (v_fade <= h) discard;
	float v = fract(h * 7.31 + 0.37) < smoothstep(0.2, 0.8, v_mix) ? v_b : v_a;
	vec2 uv = (vec2(mod(v, 4.0), floor(v * 0.25)) + UV) / vec2(4.0, 2.0);
	vec4 t = textureGrad(albedo_tex, uv, gx, gy);
	float lod = 0.5 * log2(max(dot(gx * vec2(1024.0, 512.0), gx * vec2(1024.0, 512.0)), dot(gy * vec2(1024.0, 512.0), gy * vec2(1024.0, 512.0))));
	ALPHA = t.a * (1.0 + max(0.0, lod) * 0.22);      // keep the crown full as it shrinks
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 n = textureGrad(normal_tex, uv, gx, gy).rgb * 2.0 - 1.0;
	float cs = cos(v_yaw), sn = sin(v_yaw);
	n = normalize(vec3(n.x * cs + n.z * sn, n.y, -n.x * sn + n.z * cs) + 0.0001);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float n1 = texture(noise_tex, wpos.xz * 0.13 + wpos.yy * 0.09).r;
	t.rgb = wither(t.rgb, v_age);
	vec3 c = mix(t.rgb, t.rgb * vec3(0.50, 0.45, 0.37), dirt * smoothstep(0.3, 0.7, n1));
	// the real one shades itself: leaves facing down or lying deep are darker
	c *= 1.0 - depth_shade * smoothstep(0.5, -0.6, n.y);
	c = max(c, vec3(0.045, 0.055, 0.02));      // the darkest foliage is never pure black
	ALBEDO = c * (1.0 - zone_wet * 0.28);
	BACKLIGHT = c * vec3(1.0, 0.95, 0.45);      // light comes through the leaves, yellow-green
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
