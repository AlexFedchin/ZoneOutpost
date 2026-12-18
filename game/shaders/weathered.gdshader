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
uniform bool window_pane = false;          // glass (a car window, a lamp): never rusts, only grimes over
#ifdef FACADE
#include "res://shaders/cut.gdshaderinc"
uniform mat4 to_local;
uniform vec2 rail_gap = vec2(0.0);
uniform vec4 clip = vec4(-999.0, 999.0, -999.0, 999.0);   // keep only this part of the model: x from, to, y from, to
uniform vec3 inner = vec3(0.0);     // half width, height, half depth of the rooms
uniform vec4 doors = vec4(999.0);   // x of up to four entrances on the +Z side
#include "res://shaders/rooms.gdshaderinc"
uniform bool glass = false;         // an untextured pane: a dim room behind dirty glass
uniform float floor_h = 2.95;
uniform float floor_y = 0.0;
uniform float room_w = 3.0;
uniform float top = 999.0;          // height of the roof edge (stains under it)
uniform float tame = 0.4;           // how far white panel joints and frames are toned down
uniform float tone = 0.0;           // per-block variation (0..1)
uniform sampler2D skin_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float skin = 0.0;           // a sharp tiling surface (plaster, brick) over a scan's own blurred one
uniform float skin_scale = 0.4;     // its repeats per metre
#endif
#ifdef FADE
global uniform float zone_detail;
uniform float fade_r = 85.0;
varying flat float v_fade;
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
#endif
varying vec3 wpos;
varying float v_h;                  // height above the thing's own origin: rust gathers low down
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
varying vec3 ln;
#endif

global uniform float zone_wind;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_h = wpos.y - MODEL_MATRIX[3].y;
#ifdef PAPER
	// A loose page skitters and lifts during a gust. Interior pages stay put.
	float pulse = smoothstep(0.35, 1.0, sin(TIME * 1.3 + wpos.x * 0.35 + wpos.z * 0.27));
	float lift = zone_wind * pulse;
	vec3 page = vec3(0.75, 0.24 + 0.12 * sin(TIME * 9.0 + wpos.x * 6.0), 0.42) * lift;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(page,0.0)).xyz;
	wpos += page;
#endif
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
	float w = (0.25 + 2.1 * zone_wind) * sin(TIME * 1.3 + wpos.x * 0.35 + wpos.z * 0.27) + 0.5 * sin(TIME * 2.9 + wpos.x);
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
	ln = mat3(to_local) * wn;
#endif
}

void fragment() {
#ifdef FADE
	if (v_fade > ign(FRAGCOORD.xy)) discard;      // the picture of this tree (impostor.gdshader) shows through here
#endif
#ifdef FACADE
	if (cut_out(wpos)) discard;
	// Only elevated balcony fronts, leaving the slab and the two corner posts intact.
	if (rail_gap.y > 0.0 && lp.z > 6.78 && abs(lp.x - rail_gap.x) < 1.18
			&& lp.y > rail_gap.y && lp.y < rail_gap.y + 1.03) discard;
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
#ifdef FACADE
	if (skin > 0.0) {      // projected along the building's own axes; the scan's light and dark stays under it
		vec3 an = abs(ln);
		vec2 su = an.y > 0.6 ? lp.xz : (an.x > an.z ? lp.zy : lp.xy);
		vec3 sk = texture(skin_tex, su * skin_scale).rgb;
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, sk * (0.45 + 1.1 * lum), skin);
	}
#endif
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
	// joints and frames are bright in the photo: tone them down to grime
	float lum0 = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	float pale = smoothstep(0.4, 0.65, lum0) * (1.0 - clamp((max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b))) * 4.0, 0.0, 1.0));
	c *= 1.0 - tame * pale;
	// every panel and every storey a little different
	vec2 pid = vec2(floor(lp.x / 3.0), floor((lp.y - floor_y) / floor_h));
	float ph = h21(pid + vec2(tone * 31.0, 7.0));
	c *= 0.92 + 0.16 * ph;
	// Remnants of different paint jobs, strongest on the sheltered panels.
	vec3 wash = mix(vec3(0.59,0.77,0.76),vec3(0.96,0.68,0.48),step(0.48,tone));
	float paint = pale * smoothstep(0.34,0.67,n1 + 0.15 * ph) * (1.0 - smoothstep(0.45,0.7,n2));
	c *= mix(vec3(1.0),wash,paint * 0.84);
	float damp = (1.0-smoothstep(0.08,0.95,lp.y)) * smoothstep(0.18,0.65,n1 + 0.25*n2);
	c *= mix(vec3(1.0),vec3(0.43,0.49,0.32),damp);
	c = mix(c, c * vec3(0.8, 0.85, 0.9), step(0.8, h21(pid * 1.3 + 2.0)) * 0.5);
	// long streaks below sills and the roof edge, darker with every storey down the wall
	float fy = fract((lp.y - floor_y) / floor_h);
	// a few irregular runs of rain under some windows only
	float wh = h21(pid + vec2(9.0 + tone * 5.0, 2.0));
	float wid = 0.25 + 0.5 * h21(pid + 4.0);
	float run_len = 0.25 + 0.55 * h21(pid + 8.0);
	float sx = (fract(lp.x / 3.0) - 0.5) / wid;
	float streak = texture(noise_tex, vec2(lp.x * 0.5 + wh * 7.0, lp.y * 0.05)).r;
	float rain = step(0.66, wh) * smoothstep(1.0, 0.3, abs(sx)) * smoothstep(run_len, 0.0, fy) * smoothstep(0.35, 0.65, streak);
	c *= 1.0 - dirt * 0.22 * rain;
	c *= 1.0 - dirt * 0.4 * smoothstep(3.5, 0.0, top - lp.y) * (0.5 + streak);
	c *= mix(0.9, 1.0, smoothstep(0.0, 14.0, lp.y));
	// the odd burnt-out flat: soot above its window
	float burnt = step(0.93, h21(pid + vec2(5.0, 17.0 + tone * 13.0))) * step(floor_h, lp.y);
	float cx = abs(fract(lp.x / 3.0) - 0.5) * 3.0;      // only above the window, not across the whole panel
	float plume = smoothstep(0.0, 0.5, fy - 0.5) * smoothstep(1.3, 0.5, cx) * (0.7 + 0.5 * texture(noise_tex, vec2(lp.x * 0.3, lp.y * 0.06)).r);
	c *= 1.0 - burnt * clamp(plume, 0.0, 0.85);
	float foot = smoothstep(3.2 + n1 * 3.0, 0.0, lp.y);
	c = mix(c, c * vec3(0.42, 0.45, 0.32), foot * 0.85);
	c = mix(c, vec3(0.10, 0.10, 0.045), smoothstep(0.55, 0.75, n2) * foot * moss);
#else
	c = mix(c, c * vec3(0.50, 0.45, 0.37), dirt * smoothstep(0.3, 0.7, n1));
#endif
	if (rust > 0.0 && !window_pane) {
		// Real rust: broad soft patches that gather low down, where water stands and salt
		// splashes, with the rust photo's own grain breaking up their edges and brown runs
		// below them. Dark and brown, not the orange of a fresh scratch.
		vec2 ru = abs(pn.y) > 0.6 ? pp.xz : (abs(pn.x) > abs(pn.z) ? pp.zy : pp.xy);
		vec3 rt = texture(rust_tex, ru * 0.55).rgb;
		float grain = dot(rt, vec3(0.3, 0.59, 0.11));
		float big = texture(noise_tex, pp.xz * 0.045 + pp.yy * 0.035 + vec2(0.31, 0.17)).r;
		float low = 1.0 - smoothstep(0.15, 1.1, v_h);
		float lip = smoothstep(0.55, 0.95, pn.y) * 0.15;         // tops and sills hold water
		float m = big * 0.75 + n2 * 0.2 + low * 0.35 + lip + (grain - 0.45) * 0.35;
		float k = smoothstep(0.78 - rust * 0.3, 1.02 - rust * 0.3, m);
		// runs of rust down a vertical face, below the patches
		float run = texture(noise_tex, vec2((pp.x + pp.z) * 0.8, pp.y * 0.05)).r;
		float wall = 1.0 - smoothstep(0.3, 0.7, abs(pn.y));
		k = max(k, wall * smoothstep(0.62, 0.8, run) * smoothstep(0.55, 0.85, big) * 0.45 * rust);
		// glass painted into the same texture (dark and bluish, or see-through) stays clear
		float lum_t = dot(t.rgb, vec3(0.3, 0.59, 0.11));
		k *= 1.0 - (1.0 - smoothstep(0.1, 0.28, lum_t)) * smoothstep(0.0, 0.05, t.b - t.r);
		k *= smoothstep(0.6, 0.95, t.a);
		vec3 rc = mix(vec3(grain), rt, 0.65) * vec3(0.62, 0.48, 0.38);
		c = mix(c, rc * mix(0.55, 0.9, n1), k * 0.8);
		r = mix(r, 0.92, k);
	}
	float up = smoothstep(0.45, 0.9, pn.y) * smoothstep(0.42, 0.66, n1 * 0.6 + n2 * 0.4);
	c = mix(c, mix(vec3(0.11, 0.108, 0.045), vec3(0.16, 0.13, 0.08), n2), up * moss);
#ifdef SWAY
	BACKLIGHT = c * 0.7;
#endif
	ALBEDO = c;
	ROUGHNESS = mix(max(r, 0.35), 1.0, up * moss);
	if (window_pane) {      // dark, smooth and a little reflective, with grime where rain dried
		float grime = smoothstep(0.35, 0.85, n1 * 0.7 + n2 * 0.3);
		c = t.rgb * mix(0.35, 0.6, grime) * mix(vec3(1.0), vec3(0.62, 0.58, 0.5), grime * dirt);
		up = 0.0;
		ALBEDO = c;
		ROUGHNESS = mix(0.06, 0.55, grime * dirt);
	}
	ALBEDO *= 1.0 - zone_wet * 0.28;
	ROUGHNESS *= 1.0 - zone_wet * 0.35;
	METALLIC = window_pane ? 0.0 : metal * (1.0 - dirt * 0.6);
	SPECULAR = window_pane ? 0.7 : 0.35;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
#ifdef FACADE
	{
		// windows in the photo (dark, bluish) catch the sky
		float gl = (1.0 - smoothstep(0.08, 0.2, lum0)) * smoothstep(0.0, 0.04, t.b - t.r);   // dark and bluish
		if (!glass) {
			ROUGHNESS = mix(ROUGHNESS, 0.12 + 0.3 * n2, gl * 0.9);
			SPECULAR = 0.35 + 0.5 * gl;
		} else if (abs(ln.z) > 0.8) {
			vec2 pane = floor(vec2(lp.x / 1.1, (lp.y - floor_y) / (floor_h * 0.5)));
			float broken = step(0.82, h21(pane + 3.0));
			vec3 cam = (to_local * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
			vec3 rc = room_color(lp, ln, cam, room_w, floor_h, floor_y, 4.5, noise_tex);
			rc *= mix(1.0, 0.12, step(0.95, h21(pid + vec2(5.0, 17.0 + tone * 13.0))));   // a burnt-out room
			float grime = smoothstep(0.3, 0.9, texture(noise_tex, lp.xy * 0.25).r) * 0.7;
			ALBEDO = rc * mix(0.9, 0.35, grime * (1.0 - broken));
			ROUGHNESS = mix(0.04 + 0.3 * grime, 0.95, broken);
			SPECULAR = mix(0.9, 0.1, broken);
			METALLIC = 0.0;
			NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		}
	}
#endif
}
