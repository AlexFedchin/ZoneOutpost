extends Node
## Side views of the guns, to measure grips and sights on (thin lines every 2.5 % of the length, thick every 25 %).
##   python dev/hidden.py engine:res://dev/guns.tscn --out=<folder> --only=g_tt,g_aps
func _ready() -> void:
	var out := ""
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.5, 0.55, 0.6)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 1.6
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 20, 0); add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; add_child(cam); cam.current = true
	for n in only:
		var found := []
		var root: Node3D = load("res://assets/m/%s.glb" % n).instantiate()
		Kit._collect(root, Transform3D(), "", {}, found)
		var bb := AABB(); var w := Node3D.new(); add_child(w)
		var first := true
		for f in found:
			if n == "fpsak" and not ("97" in f[2].name): continue
			if n == "g_nagant" and ("patron" in str(root.get_path_to(f[2]))): continue
			var mi := MeshInstance3D.new(); mi.mesh = f[0]; mi.transform = f[1] if n != "fpsak" else Transform3D(); w.add_child(mi)
			var b := Kit.bounds(mi.mesh, mi.transform)
			bb = b if first else bb.merge(b); first = false
			print("[part] %s %s %s %s" % [n, root.get_path_to(f[2]), b.position, b.end])
		var along_x := bb.size.x > bb.size.z
		var L := bb.size.x if along_x else bb.size.z
		print("[gun] %s from %s size %s along %s" % [n, bb.position, bb.size, "x" if along_x else "z"])
		w.position = -bb.get_center()
		# a grid in front of it
		var g := ImmediateMesh.new(); g.surface_begin(Mesh.PRIMITIVE_LINES)
		for i in range(-20, 21):
			var c := Color.RED if i % 10 == 0 else Color(0, 0, 0, 1)
			g.surface_set_color(c); g.surface_add_vertex(Vector3(i * 0.025 * L, -0.3 * L, 0)); g.surface_set_color(c); g.surface_add_vertex(Vector3(i * 0.025 * L, 0.3 * L, 0))
			if absi(i) <= 12:
				g.surface_set_color(c); g.surface_add_vertex(Vector3(-0.5 * L, i * 0.025 * L, 0)); g.surface_set_color(c); g.surface_add_vertex(Vector3(0.5 * L, i * 0.025 * L, 0))
		g.surface_end()
		var gi := MeshInstance3D.new(); gi.mesh = g; var gm := StandardMaterial3D.new(); gm.vertex_color_use_as_albedo = true; gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gi.material_override = gm; add_child(gi)
		# picture x = the model's +x, or its +z
		var view := Basis() if along_x else Basis(Vector3.UP, -PI / 2.0)
		cam.global_transform = Transform3D(view, view.z * L * 3.0)
		gi.transform = Transform3D(view, view.z * L)
		cam.size = L * 0.62; cam.near = 0.001 * L; cam.far = L * 8.0
		for i in 5: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg(out.path_join(n + ".jpg"), 0.9)
		w.queue_free(); gi.queue_free(); root.free()
	get_tree().quit()
