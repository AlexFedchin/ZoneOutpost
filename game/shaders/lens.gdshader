shader_type canvas_item;
// The last touch on the picture: rain on the glass, colour fringes, a little
// sharpening against TAA blur, a grade for shadows and lights, vignette, film
// grain and interference. mood.gd sets all of it for the place you're in.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform bool distort = true;
uniform bool motion = true;
uniform float grain = 0.028;
uniform float sharp = 0.42;
uniform float vignette = 0.42;
uniform float aberration = 0.0;      // in pixels at the edge
uniform float drops = 0.0;
uniform float noise_burst = 0.0;
uniform float rad = 0.0;            // 0...1: a hot place. Grain, and white specks where particles strike the camera
uniform float sick = 0.0;           // 0 well, 1 a heavy dose taken: colour drains and the edges swim
uniform float hurt = 0.0;           // 0 well, 1 dying: the edges blur and close in, with the heart
uniform float aim = 0.0;            // 0...1 down the sights: the eye on the sights, the edges go soft and a little darker
uniform vec3 shadows = vec3(0.94, 1.0, 1.04);
uniform vec3 lights = vec3(1.04, 1.0, 0.94);

// no sin(): it loses its precision on the GPU for big pixel numbers, and the grain turns to blocks
float h1(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

// Drops on the glass: each one lands, sits, then creeps down in fits and
// starts, uneven and heavier at the bottom, leaving a thin wet trail.
vec2 drop_layer(vec2 uv, float n, float t) {
	vec2 g = uv * n;
	vec2 id = floor(g);
	float ph = h1(id + 3.7);
	float c = t * (0.05 + 0.06 * ph) + ph * 9.0;
	float life = fract(c);
	float k = floor(c);
	float seed = h1(id + k * 1.31);
	if (seed > drops * 0.42) return vec2(0.0);
	float s1 = h1(id + k + 7.0), s2 = h1(id + k + 11.3), s3 = h1(id + k + 4.1);
	vec2 start = vec2(0.32 + 0.36 * h1(id + k + 0.5), 0.22 + 0.12 * h1(id + k + 1.9));
	// stick and slip: sits a while, then slides, a little sideways now and then
	float slide = smoothstep(0.25, 1.0, life);
	float go = slide + 0.05 * sin(slide * 21.0 + s2 * 6.0);
	vec2 at = start + vec2(0.035 * sin(go * 9.0 + s3 * 6.3), go * 0.36);
	vec2 d = fract(g) - at;
	float r = (0.085 + 0.09 * s1) * (1.0 - slide * 0.2) * smoothstep(0.0, 0.04, life);
	float ang = atan(d.y, d.x);
	float wob = 1.0 + 0.07 * sin(ang * 2.0 + s2 * 6.3) + 0.05 * sin(ang * 3.0 + s3 * 9.0) + 0.02 * sin(ang * 5.0 + s1 * 4.0);
	vec2 q = d / (r * wob);
	q.y *= d.y < 0.0 ? mix(1.0, 0.72, slide) : mix(1.0, 1.15, slide);    // a tail above once it runs
	q.x *= (1.0 + 0.12 * (s1 - 0.5)) * (1.0 + 0.6 * slide * clamp(-d.y / r, 0.0, 1.0));    // narrower on top: a teardrop
	float l = length(q);
	float fade = 1.0 - smoothstep(0.82, 1.0, life);
	vec2 drop = q * smoothstep(1.0, 0.72, l) * fade;
	// the trail it leaves above itself
	float above = start.y - 0.02 < fract(g).y && d.y < 0.0 ? 1.0 : 0.0;
	float wide = r * 0.3 * (0.75 + 0.25 * sin(fract(g).y * 40.0 + s2 * 9.0));
	vec2 trail = vec2(d.x / max(wide, 1e-3), 0.0) * smoothstep(wide, wide * 0.3, abs(d.x)) * above * slide * 0.2 * fade;
	return drop + trail;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec2 mid = uv - 0.5;
	if (distort && motion && drops > 0.01) {
		vec2 sq = uv * vec2(px.y / px.x, 1.0);
		uv -= (drop_layer(sq, 13.0, TIME) + drop_layer(sq + 4.3, 24.0, TIME * 1.3) * 0.6) * 0.016;
	}
	if (distort && motion && sick > 0.001) {
		float sw = sin(TIME * 0.9) * sin(TIME * 0.37 + 2.0);
		uv += mid * dot(mid, mid) * sick * 0.03 * sw + vec2(sin(uv.y * 9.0 + TIME * 1.3), cos(uv.x * 7.0 + TIME)) * 0.0015 * sick;
	}
	float tear = step(0.985, h1(vec2(floor(uv.y * 90.0), floor(TIME * 18.0)))) * noise_burst;
	if (distort && motion) uv.x += tear * (h1(vec2(floor(TIME * 30.0), 2.0)) - 0.5) * 0.05;
	vec3 c = texture(screen, uv).rgb;
	if (aberration > 0.05) {
		vec2 o = mid * dot(mid, mid) * aberration * 3.0 * px.x * 2.0;
		c.r = texture(screen, uv + o).r;
		c.b = texture(screen, uv - o).b;
	}
	float far = length(mid * vec2(1.0, 0.86));
	float beat = motion ? pow(max(0.0, sin(TIME * mix(5.0, 8.0, hurt))), 4.0) : 0.0;
	float blur = smoothstep(0.2, 0.95, hurt) * (smoothstep(0.10, 0.50, far) * 13.0 + hurt * (1.0 + beat * 2.0));
	blur = max(blur, aim * smoothstep(0.26, 0.62, far) * 3.2);
	if (!distort) blur = 0.0;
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
	c *= mix(shadows, lights, smoothstep(0.05, 0.75, l));
	float v = length(mid);
	c *= 1.0 - smoothstep(0.36, 0.92, v) * vignette;
	c *= 1.0 - aim * 0.2 * smoothstep(0.24, 0.8, far);
	float tunnel = smoothstep(0.35, 1.0, hurt);
	float open = mix(0.75, 0.15, tunnel) - beat * 0.05 * tunnel;
	c *= mix(vec3(1.0), vec3(0.06, 0.012, 0.01), smoothstep(open, open + 0.42, far) * min(1.0, tunnel * 1.6));
	float r = h1(floor(SCREEN_UV / px / 1.4) + fract(TIME * 7.0) * 100.0);
	c += (r - 0.5) * (grain + noise_burst * 0.06 + rad * 0.16) * (1.0 - l * 0.4);
	if (rad > 0.001) {
		// what radiation does to a camera: pixels struck for a frame, a few in a cluster,
		// and now and then a short bright track where a particle skims across the sensor
		vec2 pix = SCREEN_UV / px / max(1.0, 1.0 / (px.y * 720.0));     // as on a 720-line sensor: specks stay visible on a big screen
		vec2 cell = floor(pix / 3.0);
		float f = floor(TIME * 24.0);
		float hit = h1(cell + f * 1.37);
		float speck = step(1.0 - rad * rad * 0.006 - rad * 0.0015, hit);
		vec2 at = (cell + vec2(h1(cell + f), h1(cell - f)) * 0.6 + 0.2) * 3.0;
		speck *= smoothstep(1.6, 0.4, length(pix - at));
		vec2 big = floor(pix / 40.0);
		float th = h1(big + f * 2.17);
		float track = 0.0;
		if (th > 1.0 - rad * 0.03) {
			vec2 o = (big + vec2(h1(big + f + 3.0), h1(big + f + 7.0))) * 40.0;
			float a = h1(big + f + 11.0) * 6.2831;
			vec2 dir = vec2(cos(a), sin(a));
			float along = dot(pix - o, dir);
			float len = 6.0 + 18.0 * h1(big + f + 13.0);
			float across = abs(dot(pix - o, vec2(-dir.y, dir.x)));
			track = smoothstep(1.2, 0.2, across) * step(0.0, along) * step(along, len) * (1.0 - along / len * 0.6);
		}
		c = mix(c, vec3(0.95, 0.97, 0.92), clamp(speck * (0.6 + 0.4 * h1(cell + 5.1)) + track, 0.0, 1.0));
		// the picture flickers a little with the noise
		c *= 1.0 - rad * 0.06 * h1(vec2(f, 3.0));
	}
	if (sick > 0.001) {
		// radiation sickness: the colour drains in slow waves, and the edges darken and swim
		float wave = 0.5 + 0.5 * sin(TIME * 0.7) * sin(TIME * 0.31 + 1.0);
		float g = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, vec3(g) * vec3(0.95, 1.0, 0.88), sick * (0.25 + 0.35 * wave));
		c *= 1.0 - smoothstep(0.3, 0.9, far) * sick * (0.25 + 0.3 * wave);
	}
	COLOR = vec4(c, 1.0);
}
