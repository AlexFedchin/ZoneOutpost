// Interior mapping: a dim, dirty Soviet room behind a window pane. lpos/lnrm are in the
// building's own space (to_local), the room is found from the camera ray.
float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// distance along the ray to the wall of a slab [lo, hi]
float slab(float p, float d, float lo, float hi) {
	if (abs(d) < 1e-5) return 1e5;
	return d > 0.0 ? (hi - p) / d : (lo - p) / d;
}

vec3 room_color(vec3 lpos, vec3 lnrm, vec3 cam, float room_w, float floor_h, float floor_y, float room_d, sampler2D nz) {
	vec3 rc = vec3(0.0);
	{
		vec3 dir = normalize(lpos - cam);
		float s = sign(lnrm.z);          // outward
		float fl = floor((lpos.y - floor_y) / floor_h);
		float cx = floor(lpos.x / room_w);
		vec2 id = vec2(cx, fl);
		float hr = h21(id + vec2(floor(lpos.z * 0.1) * 7.0, 3.0));
		float hr2 = h21(id * 1.7 + 11.0);
		float hr3 = h21(id * 0.7 + 5.0);
		float ty = slab(lpos.y, dir.y, floor_y + fl * floor_h, floor_y + (fl + 1.0) * floor_h);
		float tx = slab(lpos.x, dir.x, cx * room_w, (cx + 1.0) * room_w);
		float tz = (-s * dir.z) > 1e-5 ? room_d * (0.8 + 0.4 * hr3) / (-s * dir.z) : 1e5;
		// the plane we start on is the wall's own; depth is measured into the building
		float dd = room_d * (0.8 + 0.4 * hr3);
		tz = (dd) / max(-s * dir.z, 1e-4);
		float t = min(min(tx, ty), tz);
		vec3 hp = lpos + dir * t;
		// wallpaper and paint tones
		vec3 paper = mix(vec3(0.20, 0.17, 0.11), vec3(0.14, 0.19, 0.16), step(0.5, hr));
		paper = mix(paper, vec3(0.20, 0.12, 0.11), step(0.8, hr2));
		paper = mix(paper, vec3(0.1), step(0.9, hr3) * 0.8);
		float stripe = 0.85 + 0.15 * step(0.5, fract(hp.x * 5.0 + hr * 3.0)) * step(hr2, 0.5);
		float damp = texture(nz, hp.xy * 0.4 + hr * 4.0).r;
		vec3 col;
		float lit = 1.0;
		if (t == ty) {
			if (dir.y > 0.0) col = vec3(0.30, 0.29, 0.26);                        // ceiling
			else col = vec3(0.10, 0.075, 0.055) * (0.7 + 0.6 * h21(floor(hp.xz * 3.0)));   // floor
		} else {
			col = paper * stripe * (0.7 + 0.5 * damp);
			float fl_h = hp.y - (floor_y + fl * floor_h);
			col *= mix(0.5, 1.0, smoothstep(0.0, 0.25, fl_h));                  // skirting
			if (t == tz) {
				// a dark doorway, a cupboard or a bright window of the next room, now and then
				vec2 q = vec2(fract(hp.x / room_w) - 0.5, fl_h);
				if (hr2 > 0.55 && abs(q.x - (hr - 0.5) * 0.5) < 0.4 && q.y < 2.0 + hr * 0.3) col = vec3(0.02);
				else if (hr3 < 0.3 && abs(q.x) < 0.7 && q.y > 0.8 && q.y < 1.8) col = vec3(0.04, 0.03, 0.025);
			}
		}
		// the light comes in at the window: brighter near it, darker in the depth
		float depth = clamp(t * 0.22, 0.0, 1.0);
		lit = mix(1.0, 0.25, depth);
		rc = col * lit * mix(0.45, 1.0, hr3) * 0.8;
	}
	return rc;
}
