class_name Fire
extends Node3D
## A campfire: layered flames, coals, sparks, smoke, hot air and flickering light.

var size := 1.0
var light: OmniLight3D
var glow: OmniLight3D
var strength := 1.0
var _t := randf() * 50.0
var _noise := FastNoiseLite.new()

static func make(s := 1.0, power := 1.0) -> Fire:
	var f := Fire.new()
	f.size = s
	f.strength = power
	return f

func _ready() -> void:
	_noise.frequency = 1.0
	# flames: a big soft one, and quicker ones in front of and behind it
	for e in [[Vector3(0, 0, 0), 1.25, 1.55, 0.55], [Vector3(0.10, 0, 0.07), 0.8, 1.15, 0.7], [Vector3(-0.15, 0, 0.05), 0.65, 0.9, 0.75], [Vector3(0.03, 0, -0.14), 0.95, 1.3, 0.5], [Vector3(-0.02, 0, 0.16), 0.5, 0.62, 0.9]]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.center_offset = Vector3(0, 0.5, 0)
		mi.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/flame.gdshader")
		m.set_shader_parameter("noise_tex", Kit.noise())
		m.set_shader_parameter("seed", randf() * 3.0)
		m.set_shader_parameter("power", e[3])
		mi.material_override = m
		mi.position = (e[0] as Vector3) * size + Vector3(0, 0.04 * size, 0)
		mi.scale = Vector3(e[1], e[2], 1) * size
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var coals := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.25, 1.25) * size
	coals.mesh = pm
	var cm := ShaderMaterial.new()
	cm.shader = load("res://shaders/ember.gdshader")
	cm.set_shader_parameter("noise_tex", Kit.noise())
	coals.material_override = cm
	coals.position.y = 0.09 * size
	coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(coals)
	var hz := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(1.6, 2.2) * size
	hz.mesh = hq
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/haze.gdshader")
	hm.set_shader_parameter("noise_tex", Kit.noise())
	hm.render_priority = -1
	hz.material_override = hm
	hz.position.y = 1.5 * size
	hz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hz)
	_sparks()
	_smoke()
	Sfx.source(self, "lp_fire", 2.0, 3.0 * size, Vector3(0, 0.4, 0))
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.63, 0.33)
	light.omni_range = 15.0 * size
	light.omni_attenuation = 1.15
	light.shadow_enabled = true
	light.shadow_blur = 1.6
	light.light_size = 0.12
	light.light_volumetric_fog_energy = 1.5
	light.position.y = 0.9 * size
	add_child(light)
	glow = OmniLight3D.new()          # the coals light the ground and the faces from below
	glow.light_color = Color(1.0, 0.45, 0.16)
	glow.omni_range = 4.5 * size
	glow.position.y = 0.28 * size
	glow.light_energy = 1.0
	add_child(glow)

func _soft(inner := 0.0) -> Texture2D:
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 64
	g.height = 64
	var gr := Gradient.new()
	gr.set_color(0, Color.WHITE)
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(clampf(inner + 0.45, 0.1, 0.9), Color(1, 1, 1, 0.35))
	g.gradient = gr
	return g

func _sparks() -> void:
	var p := GPUParticles3D.new()
	p.amount = 60
	p.lifetime = 2.6
	p.randomness = 0.6
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.26 * size
	m.direction = Vector3.UP
	m.spread = 18.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 2.4
	m.gravity = Vector3(0.25, 0.55, 0.1)
	m.damping_min = 0.1
	m.damping_max = 0.5
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.3
	m.turbulence_noise_scale = 1.9
	m.turbulence_influence_min = 0.05
	m.turbulence_influence_max = 0.22
	m.scale_min = 0.4
	m.scale_max = 1.2
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 0.8, 0.45, 1))
	cr.set_color(1, Color(0.7, 0.08, 0.0, 0))
	cr.add_point(0.5, Color(1, 0.4, 0.08, 1))
	var ct := GradientTexture1D.new()
	ct.gradient = cr
	m.color_ramp = ct
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.016, 0.016)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.vertex_color_use_as_albedo = true
	mt.albedo_color = Color(5, 4, 3)
	mt.albedo_texture = _soft(0.2)
	q.material = mt
	p.draw_pass_1 = q
	p.position.y = 0.3 * size
	add_child(p)

func _smoke() -> void:
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.visibility_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 12, 10))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.15 * size
	m.direction = Vector3.UP
	m.spread = 9.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.1
	m.gravity = Vector3(0.10, 0.05, 0.04)
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -14.0
	m.angular_velocity_max = 14.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.25))
	sc.add_point(Vector2(1, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	m.scale_curve = sct
	m.scale_min = 0.9
	m.scale_max = 1.4
	var cr := Gradient.new()
	cr.set_color(0, Color(0.3, 0.26, 0.24, 0))
	cr.set_color(1, Color(0.2, 0.2, 0.2, 0))
	cr.add_point(0.2, Color(0.26, 0.24, 0.23, 0.10))
	cr.add_point(0.6, Color(0.22, 0.22, 0.22, 0.06))
	var ct := GradientTexture1D.new()
	ct.gradient = cr
	m.color_ramp = ct
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5) * size
	var mt := StandardMaterial3D.new()
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _soft()
	mt.backlight_enabled = true
	mt.backlight = Color(0.5, 0.5, 0.5)
	mt.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mt.proximity_fade_enabled = true
	mt.proximity_fade_distance = 0.5
	q.material = mt
	p.draw_pass_1 = q
	p.position.y = 1.25 * size
	add_child(p)

func _process(delta: float) -> void:
	_t += delta
	# flicker: a slow breath, a quick tremble, and the flame's own wandering
	var f := 1.0 + _noise.get_noise_1d(_t * 1.3) * 0.28 + _noise.get_noise_1d(_t * 6.0 + 40.0) * 0.22
	light.light_energy = 3.3 * strength * f
	light.position = Vector3(_noise.get_noise_1d(_t * 2.6 + 9.0) * 0.09, 0.9 + _noise.get_noise_1d(_t * 2.1 + 77.0) * 0.08, _noise.get_noise_1d(_t * 2.6 + 130.0) * 0.09) * size
	glow.light_energy = 0.5 * strength * (1.0 + _noise.get_noise_1d(_t * 0.8 + 5.0) * 0.4)
