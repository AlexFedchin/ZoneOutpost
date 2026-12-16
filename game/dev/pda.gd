extends Node3D
## The PDA in your left hand over a busy picture and a HUD: a strip of it being lifted, held, put away.
## --only=up: just held up, also seen from the left, from above and from behind (to place the hand).
##   xvfb-run engine/Godot_*linux* --path game --audio-driver Dummy res://dev/pda.tscn -- --out=<folder> [--grip=fingers x;y;z;palm x;y;z;at x;y;z] [--only=up|film]
const DT := 1.0 / 60.0
var out := ""
var hands: Hands

func _ready() -> void:
	var only := ""
	var grip := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--grip="): grip = a.substr(7)
		if a.begins_with("--only="): only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1600, 900)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.35, 0.4, 0.45)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.84, 0.9); e.ambient_light_energy = 0.6
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 150, 0); sun.light_energy = 1.4; add_child(sun)
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for i in 40:                      # something with edges, to see the blur
		var b := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = Vector3(0.6, rng.randf_range(0.5, 3.0), 0.6); b.mesh = m
		b.material_override = Game.flat(Color.from_hsv(rng.randf(), 0.6, 0.8), 0.0, 0.0) if Game.has_method("flat") else null
		b.position = Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-12, -3)); add_child(b)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.2, 0); add_child(cam); cam.current = true
	var hud := CanvasLayer.new(); hud.layer = 1; add_child(hud)
	var map := ColorRect.new(); map.color = Color(1.0, 0.7, 0.26, 0.6); map.position = Vector2(30, 30); map.size = Vector2(200, 200); hud.add_child(map)
	var ammo := Label.new(); ammo.text = "AK-74   30 / 90"; ammo.add_theme_font_size_override("font_size", 40); ammo.position = Vector2(1200, 800); hud.add_child(ammo)
	hands = Hands.new(); add_child(hands)
	if grip != "":
		var v := grip.split(";")
		hands.grip_f = Vector3(float(v[0]), float(v[1]), float(v[2]))
		hands.grip_n = Vector3(float(v[3]), float(v[4]), float(v[5]))
		hands.grip_at = Vector3(float(v[6]), float(v[7]), float(v[8]))
		hands._hold()
	hands.pda.clear()
	hands.backdrop(hands.pda.root)
	var l := PropUi.label("> Back to the game", "mono", 40, PropUi.BRIGHT); l.position = Vector2(60, 200); hands.pda.root.add_child(l)
	await _steps(5)
	if only == "film":               # every frame: 10 still, the lift, held, put away, 10 still
		var n := 0
		for k in 100:
			if k == 10: hands.raise("pda")
			if k == 60: hands.raise("")
			await _snap("f%03d" % n)
			n += 1
		get_tree().quit()
		return
	if only == "art":                # a found artifact in the hand (a 0.28 m ball as it lies in the world)
		var ball := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.14; sm.height = 0.28; ball.mesh = sm
		ball.material_override = Game.flat(Color(0.9, 0.5, 0.2), 0.0, 0.0) if Game.has_method("flat") else null
		hands.show_art(ball, Color(1, 0.6, 0.3))
		hands._art_t = 100.0
	else:
		hands.raise("pda")
	if only == "up" or only == "art":
		await _steps(60)
		await _snap("up")
		var c0 := hands.cam.transform
		var at := hands.pda.global_position
		for v in [["left", Vector3(-0.5, 0.05, -0.02)], ["top", Vector3(-0.08, 0.5, 0.0)], ["behind", Vector3(-0.1, 0.05, -0.5)]]:
			hands.cam.position = at + v[1]
			hands.cam.look_at(at + Vector3(-0.08, -0.05, 0), Vector3.FORWARD if v[0] == "top" else Vector3.UP)
			await _steps(3)
			await _snap(v[0])
		hands.cam.transform = c0
		get_tree().quit()
		return
	for i in 8:
		await _snap("lift_%d" % i)
		await _steps(4)
	await _steps(40)
	await _snap("up")
	hands.raise("")
	for i in 6:
		await _steps(4)
		await _snap("down_%d" % i)
	get_tree().quit()

func _steps(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), 0.9)
