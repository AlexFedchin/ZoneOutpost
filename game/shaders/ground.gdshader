shader_type spatial;
// Grass, dirt, forest floor, broken asphalt and pavements, mixed from a mask
// that ground.gd paints. Layers: 0 grass 1 mossy earth 2 leaves 3 dirt 4 asphalt 5 pavement.
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_arr : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask : filter_linear, repeat_disable;       // r asphalt, g pavement, b dirt
global uniform float zone_wet;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D tufts : filter_linear, repeat_disable, hint_default_black;
uniform float mask_size = 344.0;
uniform vec4 district = vec4(-104.0, -97.0, 96.0, 122.0);     // x0 z0 x1 z1
uniform vec4 hole = vec4(0.0);      // x0 z0 x1 z1: cut away
varying vec3 wpos;
#include "res://shaders/autumn.gdshaderinc"

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	if (p.x > hole.x && p.x < hole.z && p.y > hole.y && p.y < hole.w) discard;
	float n0 = texture(noise_tex, p * 0.011).r;
	float n1 = texture(noise_tex, p * 0.047 + 0.31).r;
	float n2 = texture(noise_tex, p * 0.31).r;
	float n3 = texture(noise_tex, p * 1.3 + 0.7).r;
	vec4 m = texture(mask, p / mask_size + 0.5);
	float rag = (n2 - 0.5) * 0.34 + (n3 - 0.5) * 0.18;
	float asph = smoothstep(0.46, 0.54, m.r + rag);
	float pave = smoothstep(0.46, 0.54, m.g + rag * 0.7) * (1.0 - asph);
	// thirty years of roots: holes in the surface, grown over
	float worn = smoothstep(0.62, 0.70, n1 * 0.62 + n2 * 0.38);
	asph *= 1.0 - worn * 0.95;
	pave *= 1.0 - smoothstep(0.54, 0.62, n1 * 0.5 + n2 * 0.5) * 0.95;
	// plants break through: a collar of soil and moss around every tuft
	float tf = texture(tufts, p / mask_size + 0.5).r;
	float patch_ = smoothstep(0.16, 0.42, tf + (n2 - 0.5) * 0.5 + (n3 - 0.5) * 0.35) * step(0.004, tf);
	float rim = smoothstep(0.02, 0.2, tf + (n2 - 0.5) * 0.4) * step(0.004, tf) * (1.0 - patch_);
	asph *= 1.0 - patch_;
	pave *= 1.0 - patch_;
	vec2 out2 = max(district.xy - p, p - district.zw);
	float forest = smoothstep(-14.0, 6.0, max(out2.x, out2.y) + (n1 - 0.5) * 26.0);
	float dirt = smoothstep(0.42, 0.6, m.b + rag) + smoothstep(0.57, 0.66, n0 * 0.5 + n2 * 0.5) * 0.8 * (1.0 - forest);
	float edge = smoothstep(0.10, 0.45, max(m.r, m.g)) * (1.0 - asph) * (1.0 - pave);
	dirt = clamp(dirt + edge * 0.7 * smoothstep(0.35, 0.6, n2), 0.0, 1.0);
	dirt = mix(dirt, 0.25 + 0.45 * smoothstep(0.4, 0.6, n3), patch_);
	float w[6];
	float soft = 1.0 - clamp(asph + pave, 0.0, 1.0);
	float mossy = mix(smoothstep(0.42, 0.58, n0 * 0.45 + n1 * 0.55), 0.75, patch_);
	w[4] = asph; w[5] = pave;
	w[2] = soft * forest * (1.0 - dirt);
	w[3] = soft * dirt;
	w[1] = soft * (1.0 - forest) * (1.0 - dirt) * mossy;
	w[0] = soft * (1.0 - forest) * (1.0 - dirt) * (1.0 - mossy);
	const float tile[6] = float[](0.42, 0.28, 0.30, 0.33, 0.21, 0.36);
	const vec3 tint[6] = vec3[](vec3(0.80, 0.80, 0.56), vec3(0.50, 0.50, 0.44), vec3(0.50, 0.54, 0.47), vec3(0.52, 0.53, 0.52), vec3(0.92, 0.90, 0.86), vec3(0.58, 0.57, 0.53));
	vec2 dx = dFdx(p), dy = dFdy(p);
	vec4 a = vec4(0.0); vec3 nm = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		if (w[i] > 0.01) {
			vec4 s = textureGrad(albedo_arr, vec3(p * tile[i], float(i)), dx * tile[i], dy * tile[i]);
			s.rgb *= tint[i];
			s.a = textureGrad(rough_arr, vec3(p * tile[i], float(i)), dx * tile[i], dy * tile[i]).r;
			a += s * w[i];
			nm += textureGrad(normal_arr, vec3(p * tile[i], float(i)), dx * tile[i], dy * tile[i]).rgb * w[i];
		}
	}
	float tot = w[0] + w[1] + w[2] + w[3] + w[4] + w[5];
	a /= tot; nm /= tot;
	float soil = clamp(1.0 - asph - pave, 0.0, 1.0);
	a.rgb = mix(a.rgb, mix(vec3(dot(a.rgb, vec3(0.3, 0.59, 0.11))), a.rgb, 0.62) * vec3(1.03, 0.98, 0.84), soil);
	a.rgb = mix(a.rgb, wither(a.rgb, n0), soil);
	// moss creeping over the forest floor
	a.rgb = mix(a.rgb, vec3(0.105, 0.095, 0.045), forest * soil * smoothstep(0.45, 0.65, n1 * 0.5 + n2 * 0.5) * 0.75);
	// the moss itself, brightest in the middle, thinning out over the cracks
	a.rgb = mix(a.rgb, vec3(0.076, 0.070, 0.032) * (0.6 + 0.8 * n3), patch_ * smoothstep(0.35, 0.6, n2 * 0.5 + n3 * 0.5) * 0.7);
	a.rgb *= 1.0 - rim * 0.42;
	// large-scale variation so the tiling does not show
	a.rgb *= 0.72 + 0.5 * n0 * (0.6 + 0.8 * n1);
	// mud and dust on the hard surfaces, damp patches that catch the sky
	float hard = asph + pave;
	a.rgb = mix(a.rgb, vec3(0.13, 0.115, 0.085), hard * smoothstep(0.46, 0.68, n1) * 0.55);
	float wet = asph * smoothstep(0.36, 0.28, n1 * 0.7 + n0 * 0.3);
	// rain: everything soaks, and puddles stand in the hollows
	float pool = (hard + soil * 0.5) * smoothstep(0.50, 0.40, n1 * 0.6 + n0 * 0.4) * zone_wet;
	a.rgb *= 1.0 - zone_wet * 0.32;
	a.a = mix(a.a, a.a * 0.55, zone_wet * hard);
	wet = max(wet, pool);
	nm = mix(nm, vec3(0.5, 0.5, 1.0), pool * 0.85);
	a.rgb *= 1.0 - wet * 0.45;
	ALBEDO = a.rgb;
	ROUGHNESS = mix(mix(a.a, 0.22, wet * 0.8), 0.06, pool * 0.8);
	SPECULAR = 0.35;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.2;
}
