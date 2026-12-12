shader_type spatial;
// A model's own textures plus thirty years outdoors: dirt, rust, moss.
// kit.gd replaces CULL_MODE, and adds SCISSOR / FACADE / SWAY / OBJECT defines.
// OBJECT: rust and dirt stay put on the model, for doors and anything else that moves.
render_mode CULL_MODE;
//DEFINES
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D rust_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
global uniform float zone_wet;
#ifdef GRASS
global uniform vec4 zone_clear;
#endif
uniform float rough = 1.0;
uniform float metal = 0.0;
uniform float rust = 0.0;
uniform float moss = 0.5;
uniform float dirt = 0.6;
uniform float sat = 0.8;
uniform float bright = 1.0;
#ifdef FACADE
#include "res://shaders/cut.gdshaderinc"
uniform mat4 to_local;
uniform vec4 clip = vec4(-999.0, 999.0, -999.0, 999.0);   // keep only this part of the model: x from, to, y from, to
uniform vec3 inner = vec3(0.0);     // half width, height, half depth of the rooms
uniform vec4 doors = vec4(999.0);   // x of up to four entrances on the +Z side
#endif
#ifdef FADE
global uniform float zone_detail;
uniform float fade_r = 85.0;
varying flat float v_fade;
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
#endif
varying vec3 wpos;
#ifdef SWAY
#include "res://shaders/autumn.gdshaderinc"
varying flat float v_age;
#endif
varying vec3 wn;
#ifdef OBJECT
varying vec3 opos;
varying vec3 onrm;
#endif
#ifdef FACADE
varying vec3 lp;
#endif

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef OBJECT
	// the model's own position in metres: turning it changes nothing
	opos = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	onrm = NORMAL;
#endif
#ifdef SWAY
#ifdef FADE
	vec2 root = INSTANCE_CUSTOM.xz;
#else
	vec2 root = MODEL_MATRIX[3].xz;
#endif
	v_age = smoothstep(0.35, 0.65, textureLod(noise_tex, root * 0.037, 0.0).r);
	float w = sin(TIME * 1.3 + wpos.x * 0.35 + wpos.z * 0.27) + 0.5 * sin(TIME * 2.9 + wpos.x);
	vec3 off = vec3(w, 0.0, w * 0.6) * 0.035 * clamp((wpos.y - MODEL_MATRIX[3].y) * 0.5, 0.0, 2.0);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
#endif
#ifdef FADE
	float fr = fade_r * zone_detail;
	v_fade = smoothstep(fr - 7.0, fr + 7.0, distance(MAIN_CAM_INV_VIEW_MATRIX[3].xz, INSTANCE_CUSTOM.xz));
	if (v_fade >= 1.0) VERTEX = vec3(0.0);
#endif
#ifdef GRASS
	{       // trodden down where you are at work (zone_clear: a place and how far round it)
		float near = zone_clear.w - distance(MODEL_MATRIX[3].xz, zone_clear.xz);
		VERTEX *= 1.0 - 0.9 * smoothstep(0.0, 0.35, near);
	}
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
#endif
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
#ifdef FACADE
	lp = (to_local * vec4(wpos, 1.0)).xyz;
#endif
}

void fragment() {
#ifdef FADE
	if (v_fade > ign(FRAGCOORD.xy)) discard;      // the picture of this tree (impostor.gdshader) shows through here
#endif
#ifdef FACADE
	if (cut_out(wpos)) discard;
	if (lp.x < clip.x || lp.x > clip.y || lp.y < clip.z || lp.y > clip.w) discard;
	if (abs(lp.x) < inner.x && lp.y < inner.y && abs(lp.z) < inner.z) discard;
	if (lp.z > inner.z - 1.0 && lp.z < inner.z + 2.0 && lp.y < 2.5) {
		vec4 dd = abs(doors - vec4(lp.x));
		if (min(min(dd.x, dd.y), min(dd.z, dd.w)) < 1.3) discard;
	}
#endif
	vec4 t = texture(albedo_tex, UV) * albedo;
#ifdef SCISSOR
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
#endif
	vec3 c = t.rgb * bright;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, sat);
#ifdef SWAY
	c = wither(c, v_age);
#endif
#ifdef OBJECT
	vec3 pp = opos;
	vec3 pn = normalize(onrm);
#else
	vec3 pp = wpos;
	vec3 pn = wn;
#endif
	float n1 = texture(noise_tex, pp.xz * 0.13 + pp.yy * 0.09).r;
	float n2 = texture(noise_tex, pp.zx * 0.71 + pp.yy * vec2(0.63, 0.41)).r;
	float r = rough * texture(rough_tex, UV).g;
#ifdef FACADE
	// rain streaks, soot under the roof line, damp and moss at the foot
	float run = texture(noise_tex, vec2((wpos.x + wpos.z) * 0.21, wpos.y * 0.012)).r;
	float run2 = texture(noise_tex, vec2((wpos.x - wpos.z) * 0.05, wpos.y * 0.03 + 0.3)).r;
	c *= mix(vec3(1.0), vec3(0.52, 0.50, 0.46), dirt * smoothstep(0.45, 0.8, run));
	c *= mix(vec3(1.0), vec3(0.72, 0.64, 0.54), dirt * smoothstep(0.45, 0.8, run2));
	float foot = smoothstep(3.2 + n1 * 3.0, 0.0, lp.y);
	c = mix(c, c * vec3(0.42, 0.45, 0.32), foot * 0.85);
	c = mix(c, vec3(0.10, 0.10, 0.045), smoothstep(0.55, 0.75, n2) * foot * moss);
#else
	c = mix(c, c * vec3(0.50, 0.45, 0.37), dirt * smoothstep(0.3, 0.7, n1));
#endif
	if (rust > 0.0) {
		float k = smoothstep(0.74 - rust * 0.25, 0.84 - rust * 0.25, n2 * 0.7 + n1 * 0.4);
		vec2 ru = abs(pn.y) > 0.6 ? pp.xz : (abs(pn.x) > abs(pn.z) ? pp.zy : pp.xy);
		c = mix(c, texture(rust_tex, ru * 0.9).rgb * 0.75, k * 0.85);
		r = mix(r, 0.95, k);
	}
	float up = smoothstep(0.45, 0.9, pn.y) * smoothstep(0.42, 0.66, n1 * 0.6 + n2 * 0.4);
	c = mix(c, mix(vec3(0.11, 0.108, 0.045), vec3(0.16, 0.13, 0.08), n2), up * moss);
#ifdef SWAY
	BACKLIGHT = c * 0.7;
#endif
	ALBEDO = c;
	ROUGHNESS = mix(max(r, 0.35), 1.0, up * moss);
	ALBEDO *= 1.0 - zone_wet * 0.28;
	ROUGHNESS *= 1.0 - zone_wet * 0.35;
	METALLIC = metal * (1.0 - dirt * 0.6);
	SPECULAR = 0.35;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
