extends Node
## Flat, measured pictures of building models (grid: 1 m of the model, thick every 5) and where their walls stand.
##   python dev/hidden.py engine:res://dev/ortho.tscn --out=<folder> --only=a:yaw,b:yaw
func _ready() -> void:
	var out := ""
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1600, 900)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.45, 0.5, 0.55)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.8
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; add_child(cam); cam.current = true
	for o in only:
		var n := o.get_slice(":", 0)
		var m: Node3D = load("res://assets/m/%s.glb" % n).instantiate()
		m.rotation_degrees.y = float(o.get_slice(":", 1)); add_child(m)
		var ins := m.find_children("*", "MeshInstance3D", true, false)
		var bb := AABB(); var first := true
		var hist := [{}, {}, {}]
		for mi in ins:
			var b := Kit.bounds(mi.mesh, mi.global_transform)
			bb = b if first else bb.merge(b); first = false
			print("[part] ", n, " ", mi.name, " ", b.position.snapped(Vector3.ONE * 0.01), " ", b.end.snapped(Vector3.ONE * 0.01))
		var step := maxf(0.05, bb.size.y / 400.0)
		for mi in ins:
			for s in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = mi.global_transform * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				for t in range(0, ix.size(), 3):
					var c := (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]])
					var area := c.length() * 0.5
					if area <= 0.0: continue
					var d := c.normalized().abs()
					var ax := d.max_axis_index()
					if d[ax] < 0.97: continue
					var k := snappedf(v[ix[t]][ax], step)
					hist[ax][k] = hist[ax].get(k, 0.0) + area
		print("[ortho] ", n, " min ", bb.position.snapped(Vector3.ONE * 0.01), " max ", bb.end.snapped(Vector3.ONE * 0.01))
		for ax in 3:
			var keys: Array = hist[ax].keys()
			keys.sort_custom(func(p, q): return hist[ax][p] > hist[ax][q])
			var line := "   %s:" % "xyz"[ax]
			for k in keys.slice(0, 9): line += "  %.2f(%d)" % [k, hist[ax][k]]
			print(line)
		var grid := MeshInstance3D.new(); add_child(grid)
		for side in 3:
			var dir: Vector3 = [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT][side]
			var right: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD][side]
			var across: float = absf(right.dot(bb.size))
			var sz := maxf(bb.size.y * 1.05, across * 900.0 / 1600.0 * 1.05)
			var dist := bb.size.length()
			cam.size = sz; cam.near = 0.01; cam.far = dist * 4.0
			cam.global_position = bb.get_center() + dir * dist * 1.5
			cam.look_at(bb.get_center())
			sun.global_transform = cam.global_transform; sun.rotation_degrees += Vector3(-30, 30, 0)
			var im := ImmediateMesh.new(); im.surface_begin(Mesh.PRIMITIVE_LINES)
			var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true; mat.no_depth_test = true; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var u := pow(10.0, floorf(log(sz / 5.0) / log(10.0)))
			var z0 := bb.get_center() + dir * dist
			for i in range(-200, 200):
				for h in 2:
					var base := z0 - (right * z0.dot(right) if h == 0 else Vector3.UP * z0.y)
					var ax2: Vector3 = right.abs() if h == 0 else Vector3.UP
					var p: Vector3 = base + ax2 * i * u
					var l: Vector3 = (Vector3.UP if h == 0 else right) * sz * 4.0
					im.surface_set_color(Color.RED if i == 0 else Color(1, 1, 0, 0.9 if i % 5 == 0 else 0.2))
					im.surface_add_vertex(p - l); im.surface_set_color(Color.RED if i == 0 else Color(1, 1, 0, 0.9 if i % 5 == 0 else 0.2)); im.surface_add_vertex(p + l)
			im.surface_end(); grid.mesh = im; grid.material_override = mat
			for i in 4: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg(out.path_join("%s_%s.jpg" % [n, ["front", "back", "right"][side]]), 0.9)
		grid.queue_free(); m.queue_free(); await get_tree().process_frame
	get_tree().quit()
