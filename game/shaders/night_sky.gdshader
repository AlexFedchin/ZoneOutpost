shader_type sky;
// Stars through thin moving cloud, with a low moon.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 moon_dir = vec3(-0.5, 0.45, -0.75);
float hash(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	vec3 d = normalize(EYEDIR);
	float h = max(d.y, 0.0);
	vec3 col = mix(vec3(0.030, 0.042, 0.062), vec3(0.006, 0.010, 0.022), smoothstep(0.0, 0.55, h));
	vec3 c = floor(d * 190.0);
	float s = hash(c);
	vec3 o = fract(d * 190.0) - 0.5;
	float star = step(0.9965, s) * smoothstep(0.42, 0.05, length(o)) * (0.5 + 0.5 * sin(TIME * (1.0 + s * 3.0) + s * 900.0) * 0.5 + 0.25);
	vec2 uv = d.xz / (h + 0.18);
	float cl = texture(noise_tex, uv * 0.07 + TIME * 0.0012).r * 0.6 + texture(noise_tex, uv * 0.21 - TIME * 0.0017).r * 0.4;
	cl = smoothstep(0.46, 0.66, cl);
	col += vec3(0.75, 0.82, 1.0) * star * (1.0 - cl) * smoothstep(0.02, 0.2, h) * 1.1;
	float m = dot(d, normalize(moon_dir));
	float disc = smoothstep(0.99925, 0.9995, m);
	float spots = texture(noise_tex, d.xy * 9.0).r;
	col += vec3(0.95, 0.93, 0.85) * disc * (0.55 + spots * 0.7) * (1.0 - cl * 0.7);
	col += vec3(0.30, 0.36, 0.5) * (pow(max(m, 0.0), 220.0) * 0.5 + pow(max(m, 0.0), 12.0) * 0.06);
	col = mix(col, vec3(0.026, 0.032, 0.045) + vec3(0.14, 0.16, 0.2) * pow(max(m, 0.0), 24.0), cl * 0.85 * smoothstep(0.0, 0.12, h));
	COLOR = col;
}
