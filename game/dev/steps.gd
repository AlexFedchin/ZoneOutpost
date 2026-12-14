extends Node3D
## Boot prints (fx.gd footprint) on mud and on wet asphalt, by day and under the torch at night.
##   godot --path game res://dev/steps.tscn -- --out=<folder>
var out := ""
var cam := Camera3D.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(960, 540)
	seed(7)
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a9b4ba")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b4c0cc")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	add_child(we)
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)
	add_child(cam)
	cam.fov = 75
	_patch(Vector3(-2.0, 0, 0), "Ground037", 1.0, Color(0.8, 0.72, 0.62))      # mud
	_patch(Vector3(2.0, 0, 0), "Asphalt026C", 0.45, Color(0.7, 0.7, 0.7))     # wet asphalt
	var fx := Fx.new()
	add_child(fx)
	await get_tree().process_frame
	# a walk from the mud onto the road, curving a little
	var right := false
	for i in 14:
		var x := -3.6 + i * 0.52
		var z := sin(i * 0.35) * 0.5
		var dir := Vector3(1.0, 0.0, cos(i * 0.35) * 0.18).normalized()
		var side := dir.cross(Vector3.UP) * (0.1 if right else -0.1)
		var road := x > 0.0
		fx.footprint(Vector3(x, 0.0, z) + side, Vector3.UP, dir, right, 0.45 if road else 0.9, "road" if road else "dirt")
		right = not right
	await _snap("steps", Vector3(0.0, 1.7, 2.6), Vector3(0.0, 0.0, -0.3))
	await _snap("steps_close", Vector3(-1.6, 1.0, 1.2), Vector3(-1.9, 0.0, -0.1))
	# night: only the torch. The old one and the new one, the same views
	sun.visible = false
	env.ambient_light_energy = 0.03
	env.background_color = Color("0c0f14")
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.02
	env.volumetric_fog_length = 40.0
	var wall := MeshInstance3D.new()      # a wall to throw the beam on, 6 m off
	var bm := BoxMesh.new()
	bm.size = Vector3(10, 4, 0.3)
	wall.mesh = bm
	var wm := StandardMaterial3D.new()
	wm.albedo_texture = load("res://assets/tex/Concrete035_Color.jpg")
	wall.material_override = wm
	wall.position = Vector3(-2.0, 2.0, -4.5)
	add_child(wall)
	var lane := MeshInstance3D.new()      # and a long strip of ground to look down
	var lm := PlaneMesh.new()
	lm.size = Vector2(6, 60)
	lane.mesh = lm
	lane.material_override = wm
	lane.position = Vector3(12, 0.0, -25)
	add_child(lane)
	for which in ["old", "new"]:
		var torch: SpotLight3D = _old_torch() if which == "old" else load("res://scripts/player.gd").make_flashlight()
		torch.visible = true
		cam.add_child(torch)
		await _snap("torch_%s_wall" % which, Vector3(-2.0, 1.65, 1.5), Vector3(-2.0, 1.2, -4.5))
		await _snap("torch_%s_prints" % which, Vector3(-4.5, 1.65, 1.5), Vector3(-0.5, 0.0, 0.0))
		await _snap("torch_%s_lane" % which, Vector3(12, 1.65, 4), Vector3(12, 0.8, -20))
		torch.queue_free()
		await get_tree().process_frame
	get_tree().quit()

## player.gd's flashlight as it was before.
func _old_torch() -> SpotLight3D:
	var f := SpotLight3D.new()
	f.light_color = Color(1.0, 0.93, 0.8)
	f.light_energy = 3.0
	f.spot_range = 35.0
	f.spot_angle = 24.0
	f.spot_attenuation = 0.8
	f.shadow_enabled = true
	f.position = Vector3(0.15, -0.1, 0)
	return f

func _patch(at: Vector3, tex: String, rough: float, tint: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/%s_Color.jpg" % tex)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/tex/%s_NormalGL.jpg" % tex)
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_scale = Vector3(2, 2, 2)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.0, 6.0)
	mi.mesh = pm
	mi.material_override = m
	mi.position = at
	add_child(mi)

func _snap(id: String, eye: Vector3, target: Vector3) -> void:
	cam.position = eye
	cam.look_at(target)
	for i in 8:                           # (the volumetric fog settles over a few frames)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(id + ".jpg"), 0.92)
