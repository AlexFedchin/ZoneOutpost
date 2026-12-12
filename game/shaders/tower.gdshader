shader_type spatial;
// The cooling tower's concrete: world-space triplanar at several scales (no tile shows from 300 m),
// rain and rust streaks from the rim, a damp dark foot.
render_mode cull_disabled;
uniform sampler2D c1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D c2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n1 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D r1 : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D streak_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D blotch_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 centre = vec3(0.0);
uniform float top = 70.0;
uniform float damp_h = 9.0;
uniform float legs_h = 7.0;
uniform vec4 tint : source_color = vec4(0.72, 0.71, 0.68, 1.0);
uniform float streaks = 1.0;
global uniform float zone_wet;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

vec3 tri(sampler2D t, vec3 p, vec3 w, float s, float rot) {
	float cs = cos(rot), sn = sin(rot);
	vec2 a = vec2(p.z, p.y) * s; a = vec2(a.x * cs - a.y * sn, a.x * sn + a.y * cs);
	vec2 b = vec2(p.x, p.z) * s; b = vec2(b.x * cs - b.y * sn, b.x * sn + b.y * cs) + 0.31;
	vec2 c = vec2(p.x, p.y) * s; c = vec2(c.x * cs - c.y * sn, c.x * sn + c.y * cs) + 0.67;
	return texture(t, a).rgb * w.x + texture(t, b).rgb * w.y + texture(t, c).rgb * w.z;
}

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 w = pow(abs(wn), vec3(6.0)); w /= (w.x + w.y + w.z);
	vec3 rel = wp - centre;
	float h = rel.y;
	// big, slow blotches decide which of two differently turned and sized samples shows
	float bl = texture(blotch_tex, wp.xz * 0.006 + vec2(wp.y * 0.011, 0.0)).r;
	float bl2 = texture(blotch_tex, vec2(rel.x + rel.z, wp.y * 1.3) * 0.004 + 0.4).r;
	float m = smoothstep(0.38, 0.62, bl);
	vec3 col = mix(tri(c1, wp, w, 0.19, 0.0), tri(c1, wp, w, 0.113, 0.6), m);
	vec3 far_t = tri(c2, wp, w, 0.037, 1.1);          // a coarse layer over it, with its own mottling
	col *= 0.55 + 0.9 * dot(far_t, vec3(0.33));
	col *= 0.7 + 0.6 * bl2;
	// streaks run down, stronger the higher they begin: noise stretched along y, in two planes
	vec2 sx = vec2(wp.z * 0.55, wp.y * 0.016);
	vec2 sz = vec2(wp.x * 0.55, wp.y * 0.016);
	float s1 = texture(streak_tex, sx).r * (w.x + w.z * 0.0) + texture(streak_tex, sz).r * (w.z + w.y);
	float s2 = texture(streak_tex, vec2(sx.x * 2.3 + 0.2, sx.y * 0.5)).r * w.x + texture(streak_tex, vec2(sz.x * 2.3 + 0.2, sz.y * 0.5)).r * (w.z + w.y);
	float up = smoothstep(2.0, 40.0, h) * (1.0 - 0.5 * smoothstep(60.0, 90.0, h));
	float dark = smoothstep(0.52, 0.8, s1) * (0.35 + 0.65 * up) * streaks;
	float rustm = smoothstep(0.66, 0.86, s2) * smoothstep(8.0, 55.0, h) * streaks;
	col = mix(col, col * vec3(0.5, 0.52, 0.5), dark * 0.85);
	col = mix(col, vec3(0.38, 0.2, 0.1) * (0.6 + col), rustm * 0.7);
	// the rim is soot-black, the foot damp and green
	col *= 1.0 - 0.45 * smoothstep(top - 7.0, top, h);
	float dp = 1.0 - smoothstep(0.0, damp_h * (0.6 + 0.8 * bl), h);
	col = mix(col, col * vec3(0.38, 0.42, 0.34), dp * 0.7);
	// under the legs the shell reads as a dark gap, except at the doorway (north, -z)
	float door = (1.0 - smoothstep(7.0, 12.0, abs(rel.x))) * step(rel.z, -15.0);
	col *= mix(0.3, 1.0, smoothstep(1.0, legs_h, h)) * 1.0 + door * (1.0 - mix(0.3, 1.0, smoothstep(1.0, legs_h, h)));
	ALBEDO = col * tint.rgb * (1.0 - 0.2 * zone_wet);
	float ro = dot(tri(r1, wp, w, 0.19, 0.0), vec3(0.33));
	ROUGHNESS = clamp(ro * (1.0 - 0.45 * zone_wet) * (1.0 - 0.4 * dp) * (1.0 - 0.3 * dark), 0.1, 1.0);
	// whiteout blended normals
	vec3 tx = texture(n1, vec2(wp.z, wp.y) * 0.19).xyz * 2.0 - 1.0;
	vec3 ty = texture(n1, vec2(wp.x, wp.z) * 0.19 + 0.31).xyz * 2.0 - 1.0;
	vec3 tz = texture(n1, vec2(wp.x, wp.y) * 0.19 + 0.67).xyz * 2.0 - 1.0;
	tx = vec3(tx.xy * 0.8 + wn.zy, abs(tx.z) * wn.x);
	ty = vec3(ty.xy * 0.8 + wn.xz, abs(ty.z) * wn.y);
	tz = vec3(tz.xy * 0.8 + wn.xy, abs(tz.z) * wn.z);
	vec3 nw = normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	EMISSION = ALBEDO * 0.06;
}
