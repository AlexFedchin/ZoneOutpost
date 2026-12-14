extends "res://scripts/world.gd"
## Small, flat test lot with the production tower and camp for software rendering.
var out := ""
var cam := Camera3D.new()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(960, 540)
	seed(1986)
	set_process(false)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("94a4ad")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b0c1d5")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color("ffedce")
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)
	add_child(cam)
	cam.fov = 60
	_init_lot()
	ground = Ground.new()
	ground.h.resize(Ground.N * Ground.N)
	add_child(ground)
	_tower(Vector3(0, 0, -40), 0, "Tower (12 floors)", 0)
	_outpost()
	_radio_table()
	Kit.flush(self)
	box(self, Vector3(0, -0.06, 0), Vector3(140, 0.1, 140), m_floor, false)
	await snap("porch", Vector3(0, 1.65, -23), Vector3(0, 1.6, -29))
	await snap("side", Vector3(4, 1.6, -25), Vector3(0, 1.5, -29))
	await snap("door", Vector3(-1, 1.6, -27.6), Vector3(0, 1.5, -31))
	await snap("board", Vector3(-8.75, 1.33, 5.0), Vector3(-8.74, 0.79, 3.56))
	sun.visible = false
	env.ambient_light_energy = 0.12
	env.background_color = Color("172232")
	await snap("shop", Vector3(-21, -2.35, 2), TRADER + Vector3.UP * 1.4)
	await snap("yard", Vector3(1, 1.65, 5), Vector3(7, 1.4, 13))
	await snap("radio", Vector3(8.5, 1.6, 6), Vector3(13, 1.3, 5.5))
	grow_camp(3)
	await snap("laundry", Vector3(3.2, 1.6, 19.5), Vector3(4, 1.5, 24.2))
	sun.visible = true
	env.ambient_light_energy = 0.62
	env.background_color = Color("94a4ad")
	building(Vector3(38, 0, 0), 41.6, 12.0, 29.4, 0, m_wall, "Block 6 (9 floors)", 0, true, [-13.4, 0.0, 13.4], "panelka")
	Kit.flush(self)
	await snap("block", Vector3(56, 1.65, 17), Vector3(53, 5, 6))
	get_tree().quit()

func snap(id: String, eye: Vector3, target: Vector3) -> void:
	cam.position = eye
	cam.look_at(target)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(id + ".jpg"), 0.94)
