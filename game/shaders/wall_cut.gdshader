shader_type spatial;
// The plain outer walls of the buildings: the same look as the world-triplanar StandardMaterial
// they replace (Game.mat), plus the openings of cut.gdshaderinc.
#include "res://shaders/cut.gdshaderinc"
#include "res://shaders/antitile.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 uv_scale = vec3(0.25);
varying vec3 wpos;
varying vec3 tpos;
varying vec3 tw;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tpos = wpos * uv_scale * vec3(1.0, -1.0, 1.0);
	tw = abs(mat3(MODEL_MATRIX) * NORMAL);
	tw /= (tw.x + tw.y + tw.z);
	vec3 an = abs(NORMAL);
	TANGENT = normalize(vec3(0.0, 0.0, -1.0) * an.x + vec3(1.0, 0.0, 0.0) * an.y + vec3(1.0, 0.0, 0.0) * an.z);
	BINORMAL = vec3(0.0, 1.0, 0.0) * an.x + vec3(0.0, 0.0, -1.0) * an.y + vec3(0.0, 1.0, 0.0) * an.z;
}

uniform bool turn = true;      // anti-tiling by a turned second sample; false for bricks and joints (they have a direction)
vec4 tri_s(sampler2D t, vec2 uv, int mode, float at_k) {
	vec4 a = texture(t, uv);
	if (!turn) return a;
	vec4 b = texture(t, at_uv(uv, 0.0));
	if (mode == 0) return vec4(at_color(a.rgb, b.rgb, textureLod(t, vec2(0.5), 9.0).rgb, at_k), 1.0);
	if (mode == 2) b.rgb = at_normal(b.rgb);
	return mix(a, b, at_k);
}
vec4 tri(sampler2D t, int mode, float k) {
	return tri_s(t, tpos.zy, mode, k) * tw.x + tri_s(t, tpos.xz, mode, k) * tw.y + tri_s(t, tpos.xy, mode, k) * tw.z;
}

void fragment() {
	if (cut_out(wpos)) discard;
	float at_k = at_weight(wpos);
	ALBEDO = tri(albedo_tex, 0, at_k).rgb * tint.rgb;
	ROUGHNESS = tri(rough_tex, 1, at_k).r;
	NORMAL_MAP = tri(normal_tex, 2, at_k).rgb;
}
