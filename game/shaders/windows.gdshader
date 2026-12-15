shader_type spatial;
// The plain wall behind the window holes of a facade: a fake room behind every hole
// (interior mapping). Rooms sit on a grid of room_w x floor_h metres, each with its own
// dim, dirty colours. Faces that are not an outer front/back wall look like wall_cut.gdshader.
#include "res://shaders/cut.gdshaderinc"
#include "res://shaders/rooms.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 uv_scale = vec3(0.25);
uniform mat4 to_local;
uniform bool rooms = false;
uniform float room_w = 3.0;
uniform float floor_h = 2.95;
uniform float floor_y = 0.0;
uniform float room_d = 4.5;
uniform float rooms_from = -100.0;   // no rooms below this height (the ground floor: through open porches and lobbies they looked stretched)
varying vec3 wpos;
varying vec3 tpos;
varying vec3 tw;
varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tpos = wpos * uv_scale * vec3(1.0, -1.0, 1.0);
	tw = abs(mat3(MODEL_MATRIX) * NORMAL);
	tw /= (tw.x + tw.y + tw.z);
	lpos = (to_local * vec4(wpos, 1.0)).xyz;
	lnrm = mat3(to_local) * (mat3(MODEL_MATRIX) * NORMAL);
	vec3 an = abs(NORMAL);
	TANGENT = normalize(vec3(0.0, 0.0, -1.0) * an.x + vec3(1.0, 0.0, 0.0) * an.y + vec3(1.0, 0.0, 0.0) * an.z);
	BINORMAL = vec3(0.0, 1.0, 0.0) * an.x + vec3(0.0, 0.0, -1.0) * an.y + vec3(0.0, 1.0, 0.0) * an.z;
}

vec4 tri(sampler2D t) {
	return texture(t, tpos.zy) * tw.x + texture(t, tpos.xz) * tw.y + texture(t, tpos.xy) * tw.z;
}

void fragment() {
	if (cut_out(wpos)) discard;
	vec3 base = tri(albedo_tex).rgb * tint.rgb;
	float rgh = tri(rough_tex).r;
	vec3 nm = tri(normal_tex).rgb;
	bool room = false;
	vec3 rc = vec3(0.0);
	if (rooms && abs(lnrm.z) > 0.9 && lnrm.z * lpos.z > 0.0 && lpos.y > rooms_from) {
		room = true;
		vec3 cam = (to_local * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
		rc = room_color(lpos, lnrm, cam, room_w, floor_h, floor_y, room_d, noise_tex);
	}
	if (room) {
		ALBEDO = rc;
		ROUGHNESS = 0.95;
		SPECULAR = 0.1;
	} else {
		ALBEDO = base;
		ROUGHNESS = rgh;
		NORMAL_MAP = nm;
	}
}
