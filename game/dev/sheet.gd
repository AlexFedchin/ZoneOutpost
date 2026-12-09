extends Node
## Renders every model in assets/m for inspection (python dev/hidden.py engine:res://dev/sheet.tscn --out=<folder> [--only=a,b])
func _ready() -> void:
	_run()
func _run() -> void:
	await get_tree().process_frame
	var out := ""
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var w := Node3D.new(); add_child(w)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.45, 0.5, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.5
	we.environment = e; w.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 30, 0); w.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 35; w.add_child(cam); cam.current = true
	var rep := {}
	for f in DirAccess.get_files_at("res://assets/m"):
		if not f.ends_with(".glb"): continue
		var n := f.get_basename()
		if not only.is_empty() and n not in only: continue
		var ps = load("res://assets/m/" + f)
		if ps == null: continue
		var m: Node3D = ps.instantiate(); w.add_child(m)
		var bb := AABB(); var first := true; var parts := []
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = mi.global_transform * mi.get_aabb()
			bb = b if first else bb.merge(b); first = false
			var tris := 0
			for s in mi.mesh.get_surface_count(): tris += mi.mesh.surface_get_array_index_len(s) / 3
			parts.append([str(m.get_path_to(mi)), b.position.snapped(Vector3.ONE*0.01), b.size.snapped(Vector3.ONE*0.01), tris, mi.mesh.get_surface_count()])
		rep[n] = {"pos": var_to_str(bb.position), "size": var_to_str(bb.size), "parts": parts}
		var r := bb.size.length() * 0.5
		cam.near = maxf(0.01, r * 0.01); cam.far = r * 20
		for k in 2:
			var dir := Vector3(0.55, 0.35, 1).normalized() if k == 0 else Vector3(-0.7, 0.35, -1).normalized()
			cam.global_position = bb.get_center() + dir * r * 3.1
			cam.look_at(bb.get_center())
			for i in 4: await get_tree().process_frame
			var img := get_viewport().get_texture().get_image(); img.resize(640, 360); img.save_jpg(out.path_join("%s_%d.jpg" % [n, k]), 0.85)
		m.queue_free(); await get_tree().process_frame
	var fa := FileAccess.open(out.path_join("report.json"), FileAccess.WRITE); fa.store_string(JSON.stringify(rep, " "))
	get_tree().quit()
