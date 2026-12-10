extends Node3D
## Both hands on the rifle, in everything an armed stalker does:
## python dev/hidden.py engine:res://dev/grip.tscn --out=<folder>
func _ready() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.4, 0.44, 0.48)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.9
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 150, 0); sun.light_energy = 1.3; add_child(sun)
	get_window().size = Vector2i(1600, 760)
	var cam := Camera3D.new(); cam.fov = 26; add_child(cam); cam.current = true
	cam.position = Vector3(0, 1.35, -6.6); cam.look_at(Vector3(0, 1.02, 0))
	for d in [["stand", 0.0], ["walk", 1.4], ["run", 4.2], ["aim", 0.0], ["aimwalk", 1.4], ["guard", 0.0], ["reload", 0.0], ["flinch", 0.0], ["warm", 0.0]]:
		var cast := []
		var i := 0
		for k in ["degtyarov", "csky", "ecolog", "stsuit", "bandit", "viktor"]:
			var p := Person.make(k, "stand", true)
			p.position = Vector3(2.0 - i * 0.8, 0, 0); add_child(p); cast.append(p); p.phase = 3.0 + i; i += 1
			p.pose = {"aim": "aim", "aimwalk": "aim", "guard": "guard", "reload": "aim", "warm": "warm"}.get(d[0], "stand")
			p.walk = d[1]
		var worst := 0.0
		for side in 2:
			for p in cast: p.rotation.y = [0.55, -1.0][side]
			if side == 1 or d[0] != "reload":
				for f in 100: await get_tree().process_frame
			if d[0] == "reload":
				for p in cast: p.act("rifle-reload", {"only": Person.UPPER})
				for f in 45 + 25 * side: await get_tree().process_frame
			if d[0] == "flinch":
				for p in cast: p.flinch()
				for f in 12: await get_tree().process_frame
			for f in 60:
				for p in cast:
					if "grip_error" in p: worst = maxf(worst, p.get("grip_error"))
				if d[0] in ["reload", "flinch"]: break
				await get_tree().process_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg(out.path_join("%s_%d.jpg" % [d[0], side]), 0.92)
		print("[grip] %s: hands at most %.0f mm off" % [d[0], worst * 1000.0])
		for p in cast: p.queue_free()
	get_tree().quit()
