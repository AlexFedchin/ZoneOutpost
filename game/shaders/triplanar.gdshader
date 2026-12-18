shader_type spatial;
// World-space triplanar PBR for walls, concrete and floors (what Game.mat() builds), with
// anti-tiling (each sample taken twice, the second turned and stretched) and a slow, subtle
// variation of brightness, hue and grime over 5-20 m so big flat facades do not repeat.
#include "res://shaders/antitile.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float scale = 0.333;       // tiles per metre
uniform float grime_amount = 1.0;
uniform bool turn = true;      // false for textures with a direction (bricks, joints): only the large-scale variation then
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(wnrm);
	vec3 bw = abs(wn);
	bw /= bw.x + bw.y + bw.z;
	float k = at_weight(wpos);
	vec3 col = vec3(0.0); float rg = 0.0; vec3 off = vec3(0.0);
	vec3 mean = textureLod(albedo_tex, vec2(0.5), 9.0).rgb;
	for (int ax = 0; ax < 3; ax++) {
		float bwi = ax == 0 ? bw.x : (ax == 1 ? bw.y : bw.z);
		if (bwi < 0.02) continue;
		vec2 uv = (ax == 0 ? wpos.zy : (ax == 1 ? wpos.xz : wpos.xy)) * scale;
		vec2 gx = dFdx(uv), gy = dFdy(uv);
		vec3 a1 = textureGrad(albedo_tex, uv, gx, gy).rgb;
		vec3 nn = textureGrad(normal_tex, uv, gx, gy).rgb;
		float r1 = textureGrad(rough_tex, uv, gx, gy).r;
		if (turn) {      // a second sample, turned and stretched, mixed in by slow noise
			vec2 u2 = at_uv(uv, float(ax)), g2x = at_grad(gx), g2y = at_grad(gy);
			a1 = at_color(a1, textureGrad(albedo_tex, u2, g2x, g2y).rgb, mean, k);
			nn = mix(nn, at_normal(textureGrad(normal_tex, u2, g2x, g2y).rgb), k);
			r1 = mix(r1, textureGrad(rough_tex, u2, g2x, g2y).r, k);
		}
		col += a1 * bwi;
		rg += r1 * bwi;
		vec2 d = (nn.xy * 2.0 - 1.0) * bwi;
		if (ax == 0) off += vec3(0.0, d.y, d.x);
		else if (ax == 1) off += vec3(d.x, 0.0, -d.y);
		else off += vec3(d.x, d.y, 0.0);
	}
	// slow variation: darker and lighter patches, a hue drift, damp grime and streaks running down
	float big = at_vnoise(wpos * 0.07 + 5.3) * 0.6 + at_vnoise(wpos * 0.19) * 0.4;
	float hue = at_vnoise(wpos * 0.045 + 11.7);
	float dirt = at_vnoise(vec3(wpos.x * 0.9 + wpos.z * 0.9, wpos.y * 0.18, wpos.x * 0.2)) * 0.5 + at_vnoise(wpos * 0.5 + 2.0) * 0.5;
	float grime = smoothstep(0.5, 0.85, dirt) * (0.3 + 0.7 * (1.0 - bw.y)) * grime_amount;
	float shade = mix(0.86, 1.03, big);
	col *= shade * mix(vec3(1.02, 1.0, 0.96), vec3(0.98, 1.0, 1.03), hue) * (1.0 - 0.2 * grime);
	ALBEDO = col * tint.rgb;
	ROUGHNESS = clamp(rg + grime * 0.08, 0.0, 1.0);
	// the stored normal, bent by the texture's slope on each face, back into view space
	vec3 wbent = normalize(wn + off * 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(wbent, 0.0)).xyz);
}
