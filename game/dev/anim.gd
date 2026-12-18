extends Node3D
## Strips of frames of clips on our models:
## python dev/hidden.py engine:res://dev/anim.tscn --out=<folder> --do=bandit:rifle-idle,stzombie:zombie-run
## --times=0.6,0.7,... : these moments of the clip (seconds, up to six) instead of six across it
func _ready() -> void:
	var out := ""
	var what := PackedStringArray()
	var yaw := 0.7
	var times := PackedFloat64Array()
	var zoom := 2.5
	var at := Vector3(0, 0.95, 0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--do="): what = a.substr(5).split(",")
		if a.begins_with("--yaw="): yaw = float(a.substr(6))
		if a.begins_with("--zoom="): zoom = float(a.substr(7))     # --zoom=0.8 --at=0.9,0.5 : closer, on this spot (x along the row, height)
		if a.begins_with("--at="): at = Vector3(float(a.substr(5).split(",")[0]), float(a.substr(5).split(",")[1]), 0)
		if a.begins_with("--times="):
			for x in a.substr(8).split(","): times.append(float(x))
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1600, 400)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.4, 0.44, 0.48)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.8
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 150, 0); sun.shadow_enabled = true; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); g.mesh = pm; add_child(g)
	g.material_override = Game.mat("Asphalt026C", 3.0)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = zoom; add_child(cam); cam.current = true
	cam.position = at + Vector3(0, 0.85, -8); cam.look_at(at)
	for w in what:
		var k := w.split(":")[0]
		var c := w.substr(k.length() + 1)
		var cast := []
		for i in 6:
			var kk := k.trim_suffix("~")          # "shram~": without the rifle
			var p: Node3D = Beast.make(kk) if kk in Beast.KINDS else Person.make(kk, "easy" if k.ends_with("~") else "stand", k not in ["stzombie", "snork", "brute"] and not k.ends_with("~"))
			p.position = Vector3(4.1 - i * 1.64, 0, 0); p.rotation.y = yaw
			p.set_process(false)
			add_child(p)
			p.test_clip = c
			p._t = 0.0
			p.animate(0.0)
			p._t = 0.0
			p.animate(times[i] if i < times.size() else p.motion.length(c) * (i + 0.02) / 6.0)
			cast.append(p)
		for f in 10: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg(out.path_join("%s_%s.jpg" % [k.replace("~", "-bare"), c.replace(":", "_")]), 0.9)
		for p in cast: p.queue_free()
		await get_tree().process_frame
	get_tree().quit()
