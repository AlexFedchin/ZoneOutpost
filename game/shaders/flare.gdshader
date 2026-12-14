shader_type spatial;
// A soft point of light on the camera: where lightning strikes, or the hot heart of a discharge.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.45, 0.62, 1.0);
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float core = exp(-d * d * 30.0);
	float halo = exp(-d * d * 4.0) * (1.0 - d) ;
	// a few thin rays
	float ang = atan(p.y, p.x);
	float rays = pow(abs(sin(ang * 3.0 + COLOR.r * 6.0)), 40.0) * exp(-d * 4.0);
	ALBEDO = (vec3(1.0) * core * 2.5 + tint * (max(halo, 0.0) + rays * 0.6)) * COLOR.a;
}
