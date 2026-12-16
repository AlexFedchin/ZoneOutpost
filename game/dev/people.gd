extends Node3D
## Every stalker in every pose (python dev/hidden.py engine:res://dev/people.tscn --out=<folder> [--only=dolg,exo] [--sheets=1])
func _ready() -> void:
	var out := ""
	var poses := ["guard", "stand", "guard", "stand", "guard"]
	var yaw := 0.0
	var only: Array = []
	var sheets := 3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--poses="): poses = Array(a.substr(8).split(","))      # one for each stalker, e.g. clean,repair,rest,lean,chat
		if a.begins_with("--yaw="): yaw = float(a.substr(6))
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))         # just these models
		if a.begins_with("--sheets="): sheets = int(a.substr(9))                 # 1: only stand/aim/guard/walk/counter
	DirAccess.make_dir_recursive_absolute(out)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.4, 0.44, 0.48)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.6
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 150, 0); sun.shadow_enabled = true; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); g.mesh = pm; add_child(g)
	var cam := Camera3D.new(); cam.fov = 40; add_child(cam); cam.current = true
	var kinds := Person.MODELS.keys().filter(func(k): return only.is_empty() or k in only)
	var cast := []
	for i in kinds.size():
		var p := Person.make(kinds[i], poses[i % poses.size()])
		p.rotation.y = yaw
		p.position = Vector3(1.7 - i * 0.85, 0, 0); p.phase = 3.0 + i
		add_child(p); cast.append(p); p.look = Vector3(0, 1.5, -4)
	g.material_override = Game.mat("Asphalt026C", 3.0)
	cam.position = Vector3(0, 1.25, -4.1); cam.look_at(Vector3(0, 0.95, 0))
	for f in 60: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(out.path_join("cast.jpg"), 0.92)
	for p in cast: p.queue_free()
	for sheet in [["stand", "aim", "guard", "walk", "counter"], ["sit", "hands", "drink", "guitar", "warm"], ["ground", "recline", "sleep", "dead", "run"]].slice(0, sheets):
		var made := []
		for zi in kinds.size():
			for xi in sheet.size():
				var ps: String = sheet[xi]
				var p := Person.make(kinds[zi], "stand" if ps in ["walk", "run"] else ps, true)
				if ps == "walk": p.walk = 1.4
				if ps == "run": p.walk = 4.0
				p.position = Vector3(xi * 1.9 - 3.8, 0, 0)
				p.rotation.y = 0.5
				add_child(p); made.append(p); p.visible = false
		cam.position = Vector3(0, 1.5, -11); cam.look_at(Vector3(0, 0.85, 0))
		for zi in kinds.size():
			for i in made.size(): made[i].visible = i / sheet.size() == zi
			for f in 25: await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			img = img.get_region(Rect2i(0, 200, 1600, 500)); img.save_jpg(out.path_join("%s_%s.jpg" % [sheet[0], kinds[zi]]), 0.88)
		for p in made: p.queue_free()
	get_tree().quit()
