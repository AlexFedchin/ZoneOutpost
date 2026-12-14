shader_type spatial;
render_mode cull_disabled;
global uniform float zone_wind;
uniform vec3 dye : source_color = vec3(.45,.40,.32);
uniform bool roof = false;
uniform float travel = 0.1;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	float gust = sin(TIME * 1.3 + p.x * .35 + p.z * .27);
	float flap = sin(TIME * 3.9 + p.x * 2.1 + p.z * 1.7);
	float amount = travel * (.08 + zone_wind) * (.8 * gust + .2 * flap);
	if (roof) {
		VERTEX.y += amount * sin(UV.x * 3.14159) * sin(UV.y * 3.14159);
	} else {
		VERTEX += NORMAL * UV.y * amount;
		VERTEX.y += UV.y * amount * amount;
	}
}

void fragment() {
	float wear = texture(grain, UV * .8).r;
	ALBEDO = dye * (.68 + .58 * wear);
	ROUGHNESS = .92;
	BACKLIGHT = ALBEDO * .35;
}
