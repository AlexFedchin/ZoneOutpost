shader_type spatial;
// The plain outer walls of the buildings: the same look as the world-triplanar StandardMaterial
// they replace (Game.mat), plus the openings of cut.gdshaderinc.
#include "res://shaders/cut.gdshaderinc"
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

vec4 tri(sampler2D t) {
	return texture(t, tpos.zy) * tw.x + texture(t, tpos.xz) * tw.y + texture(t, tpos.xy) * tw.z;
}

void fragment() {
	if (cut_out(wpos)) discard;
	ALBEDO = tri(albedo_tex).rgb * tint.rgb;
	ROUGHNESS = tri(rough_tex).r;
	NORMAL_MAP = tri(normal_tex).rgb;
}
