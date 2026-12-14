extends "res://scripts/world.gd"
## Small lot for the realism pass, light enough for software rendering:
## Block 6 (panelka) on the main street with the real ground, kerbs, lamp posts, the trolleybus,
## then rain on the puddles and a night with the flashlight in mist.
##   godot --path game res://dev/realism.tscn -- --out=<folder> [--only=street,foot]
var out := ""
var only: PackedStringArray = []
var cam := Camera3D.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(960, 540)
	seed(1986)
	set_process(false)
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a9b4ba")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b4c0cc")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.12
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_density = 0.004
	env.fog_light_color = Color("a9b4ba")
	we.environment = env
	add_child(we)
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color("ffedce")
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	add_child(cam)
	cam.fov = 75
	cam.far = 800
	for g in [["zone_wet", 0.0], ["zone_wind", 0.3], ["zone_rain", 0.0]]:
		RenderingServer.global_shader_parameter_set(g[0], g[1])
	_init_lot()
	_street(Vector2(-90, -35), Vector2(90, -35), 7.0, "road")
	building(Vector3(0, 0, -50), 41.6, 12.0, 29.4, 0, m_wall, "Block 6 (9 floors)", 0, true, [-13.4, 13.4], "panelka")
	building(Vector3(-4, 0, -19), 38.5, 11.8, 16, 180, m_wall3, "Block 8 (5 floors)", 0, true, [-8.9, 8.9], "khrush2")
	ground = Ground.new()
	ground.prepare(footprints, streets, [[Vector2(0, -42), 4.5]])
	add_child(ground)
	ground.build(_body)
	_curbs()
	_lamp_row(Vector3(-60, 0, -40.8), Vector3(60, 0, -40.8), 180.0)
	put("trolley", _o(11.0, "x", {"rust": 0.3, "dirt": 1.0, "sat": 0.45, "moss": 0.8}), Vector3(8, 0, -37.0), -3.0)
	if has_method("_trolley_wires"):
		call("_trolley_wires")
	ground.finish()
	Kit.flush(self)
	var clouds := Weather.make_clouds()
	add_child(clouds)
	Weather.place_clouds(clouds, sun, Vector3(0, 0, -35), Vector2(60, 20), 0.45)
	await snap("street", Vector3(16, 1.7, -29), Vector3(-6, 5, -46))
	await snap("foot", Vector3(4, 1.6, -40.5), Vector3(7, 0.3, -44.3))
	await snap("balcony", Vector3(-3, 1.7, -39), Vector3(-7, 6.5, -44))
	await snap("khrush", Vector3(14, 1.7, -33), Vector3(0, 5.5, -25))
	await snap("wires", Vector3(26, 1.7, -32), Vector3(4, 6.5, -36))
	await snap("kbalc", Vector3(-13, 1.7, -32), Vector3(-21.5, 5.5, -26))
	await snap("pbalc", Vector3(17, 1.7, -40.0), Vector3(10, 6.0, -45.0))
	await snap("snapped", Vector3(-58, 1.7, -32.5), Vector3(-80, 0.5, -36.5))
	await snap("kback", Vector3(2, 1.7, -3), Vector3(-6, 5.5, -12.5))
	# rain: everything soaks, puddles fill
	RenderingServer.global_shader_parameter_set("zone_wet", 1.0)
	RenderingServer.global_shader_parameter_set("zone_rain", 1.0)
	sun.light_energy = 0.35
	env.ambient_light_energy = 0.4
	env.background_color = Color("6d757a")
	env.fog_light_color = env.background_color
	env.ssr_enabled = true
	var w := Weather.new()       # the real rain, splashing where it lands
	add_child(w)
	w._clouds.visible = false
	w._rain.global_position = Vector3(-1, 10.6, -33)
	w._roof.global_position = Vector3(-1, 14, -33)
	w._rain.emitting = true
	await get_tree().create_timer(2.5).timeout
	await snap("puddle", Vector3(-2, 1.6, -31), Vector3(1, 0, -36))
	# night in mist (dry again), with the player's flashlight
	w.queue_free()
	RenderingServer.global_shader_parameter_set("zone_wet", 0.0)
	RenderingServer.global_shader_parameter_set("zone_rain", 0.0)
	env.ssr_enabled = false
	sun.visible = false
	env.ambient_light_energy = 0.05
	env.background_color = Color("10141a")
	env.fog_light_color = env.background_color
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.03
	env.volumetric_fog_length = 40.0
	var ps: GDScript = load("res://scripts/player.gd")
	var has_new := ps.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "make_flashlight")
	var torch: SpotLight3D = ps.call("make_flashlight") if has_new else _old_flashlight()
	torch.visible = true
	cam.add_child(torch)
	await snap("night", Vector3(-12, 1.65, -36), Vector3(10, 1.0, -37.5))
	get_tree().quit()

## player.gd's flashlight as it was before the realism pass.
func _old_flashlight() -> SpotLight3D:
	var f := SpotLight3D.new()
	f.light_color = Color(1.0, 0.93, 0.8)
	f.light_energy = 3.0
	f.spot_range = 35.0
	f.spot_angle = 24.0
	f.spot_attenuation = 0.8
	f.shadow_enabled = true
	f.position = Vector3(0.15, -0.1, 0)
	return f

func snap(id: String, eye: Vector3, target: Vector3) -> void:
	if not only.is_empty() and id not in only:
		return
	cam.position = eye
	cam.look_at(target)
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(id + ".jpg"), 0.92)
