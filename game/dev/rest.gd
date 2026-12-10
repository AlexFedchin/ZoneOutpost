extends Node3D
## Models in their rest pose, from the side, front and top:
## python dev/hidden.py engine:res://dev/rest.tscn --out=<folder> --only=brute,snork
func _ready() -> void:
	var out := ""
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.4, 0.44, 0.48)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.9
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 150, 0); add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; add_child(cam); cam.current = true
	for n in only:
		var m: Node3D = (load("res://assets/m/%s.glb" % n) as PackedScene).instantiate()
		add_child(m)
		for a in m.find_children("*", "AnimationPlayer", true, false): a.free()
		for s in m.find_children("*", "Skeleton3D", true, false): s.reset_bone_poses()
		var box := AABB()
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = mi.global_transform * mi.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		print(n, " box ", box)
		var c := box.get_center()
		var sz := box.size[box.get_longest_axis_index()] * 1.15
		cam.size = sz; cam.near = 0.001 * sz; cam.far = sz * 8
		var i := 0
		for d in [Vector3.RIGHT, Vector3.BACK, Vector3.UP]:
			cam.position = c + d * sz * 2
			cam.look_at(c, Vector3.UP if d != Vector3.UP else Vector3.FORWARD)
			for f in 12: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg(out.path_join("%s_%d.jpg" % [n, i]))
			i += 1
		m.queue_free()
	get_tree().quit()
