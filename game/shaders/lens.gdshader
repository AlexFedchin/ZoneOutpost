shader_type canvas_item;
// The last touch on the picture: rain on the glass, colour fringes, a little
// sharpening against TAA blur, a grade for shadows and lights, vignette, film
// grain and interference. mood.gd sets all of it for the place you're in.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float grain = 0.028;
uniform float sharp = 0.42;
uniform float vignette = 0.42;
uniform float aberration = 0.0;      // in pixels at the edge
uniform float drops = 0.0;
uniform float noise_burst = 0.0;
uniform float hurt = 0.0;           // 0 well, 1 dying: the edges blur and close in, with the heart
uniform float yellow_cut = 0.0;     // takes the saturation out of yellows (dry grass), towards grey-green
uniform vec3 shadows = vec3(0.94, 1.0, 1.04);
uniform vec3 lights = vec3(1.04, 1.0, 0.94);

float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// Drops on the glass: each one lands, sits and runs off.
vec2 drop_layer(vec2 uv, float n, float t) {
	vec2 g = uv * n;
	vec2 id = floor(g);
	float ph = h1(id + 3.7);
	float c = t * (0.10 + 0.12 * ph) + ph * 9.0;
	float life = fract(c);
	float seed = h1(id + floor(c) * 1.31);
	if (seed > drops * 0.42) return vec2(0.0);
	vec2 at = vec2(h1(id + floor(c) + 0.5), h1(id + floor(c) + 1.9)) * 0.5 + 0.25;
	at.y += life * life * 0.22;
	vec2 d = fract(g) - at;
	float r = (0.07 + 0.11 * h1(id + floor(c) + 7.0)) * (1.0 - life * 0.5);
	float l = length(d * vec2(1.0, 0.82));
	return d / r * smoothstep(r, r * 0.55, l) * (1.0 - smoothstep(0.75, 1.0, life));
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec2 mid = uv - 0.5;
	if (drops > 0.01) {
		vec2 sq = uv * vec2(px.y / px.x, 1.0);
		uv -= (drop_layer(sq, 13.0, TIME) + drop_layer(sq + 4.3, 24.0, TIME * 1.3) * 0.6) * 0.016;
	}
	float tear = step(0.985, h1(vec2(floor(uv.y * 90.0), floor(TIME * 18.0)))) * noise_burst;
	uv.x += tear * (h1(vec2(floor(TIME * 30.0), 2.0)) - 0.5) * 0.05;
	vec3 c = texture(screen, uv).rgb;
	if (aberration > 0.05) {
		vec2 o = mid * dot(mid, mid) * aberration * 3.0 * px.x * 2.0;
		c.r = texture(screen, uv + o).r;
		c.b = texture(screen, uv - o).b;
	}
	float far = length(mid * vec2(1.0, 0.86));
	float beat = pow(max(0.0, sin(TIME * mix(5.0, 8.0, hurt))), 4.0);
	float blur = smoothstep(0.2, 0.95, hurt) * (smoothstep(0.10, 0.50, far) * 13.0 + hurt * (1.0 + beat * 2.0));
	if (blur > 0.2) {
		vec3 sum = c;
		for (int i = 0; i < 20; i++) {
			float t = float(i) * 2.399963;
			sum += texture(screen, uv + vec2(cos(t), sin(t)) * sqrt((float(i) + 0.5) / 20.0) * blur * px * (1.0 / px.y / 1000.0)).rgb;
		}
		c = mix(c, sum / 21.0, smoothstep(0.2, 1.5, blur));
	}
	vec3 n = texture(screen, uv + vec2(px.x, 0.0)).rgb + texture(screen, uv - vec2(px.x, 0.0)).rgb
		+ texture(screen, uv + vec2(0.0, px.y)).rgb + texture(screen, uv - vec2(0.0, px.y)).rgb;
	vec3 d = c - n * 0.25;
	if (blur <= 0.2) c += clamp(d, -0.08, 0.08) * sharp * 2.0;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float yw = smoothstep(0.015, 0.16, min(c.r, c.g) - c.b);
	c = mix(c, vec3(l) * vec3(0.96, 1.0, 0.93) + (c - vec3(l)) * 0.45, yw * yellow_cut);
	c *= mix(shadows, lights, smoothstep(0.05, 0.75, l));
	float v = length(mid);
	c *= 1.0 - smoothstep(0.36, 0.92, v) * vignette;
	float tunnel = smoothstep(0.35, 1.0, hurt);
	float open = mix(0.75, 0.15, tunnel) - beat * 0.05 * tunnel;
	c *= mix(vec3(1.0), vec3(0.06, 0.012, 0.01), smoothstep(open, open + 0.42, far) * min(1.0, tunnel * 1.6));
	float r = h1(floor(SCREEN_UV / px / 1.4) + fract(TIME * 7.0) * 100.0);
	c += (r - 0.5) * (grain + noise_burst * 0.06) * (1.0 - l * 0.5);
	COLOR = vec4(c, 1.0);
}
