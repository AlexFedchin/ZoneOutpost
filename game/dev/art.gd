extends Node3D
## An artifact held up in the left hand, as when you pick one up:
## python dev/hidden.py engine:res://dev/art.tscn --out=<folder> [--turns=0,1,2] [--tilts=0.35] [--ins=0.032]
func _ready() -> void:
	var out := ""
	var turns := [-1.6]
	var tilts := [0.5]
	var ins := [0.06]
	var sides := [-0.03]
	var size := 0.065
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--turns="): turns = Array(a.substr(8).split(",")).map(func(x): return float(x))
		if a.begins_with("--tilts="): tilts = Array(a.substr(8).split(",")).map(func(x): return float(x))
		if a.begins_with("--sides="): sides = Array(a.substr(8).split(",")).map(func(x): return float(x))
		if a.begins_with("--size="): size = float(a.substr(7))
		if a.begins_with("--ins="): ins = Array(a.substr(6).split(",")).map(func(x): return float(x))
	DirAccess.make_dir_recursive_absolute(out)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.42, 0.45, 0.48)
	we.environment = e; add_child(we)
	var c := Camera3D.new(); add_child(c); c.current = true
	var h := Hands.new()
	add_child(h)
	for f in 5: await get_tree().process_frame
	var art := Node3D.new()                # as anomalies.gd lays one out: centred, 0.28 m across
	var m: Node3D = Game.load_glb("res://assets/m/art_thorns.glb")
	if m == null:
		m = _ball()
	art.add_child(m)
	var box := Game.local_aabb(m)
	var k := 0.28 / maxf(0.01, maxf(box.size.x, maxf(box.size.y, box.size.z)))
	m.scale = Vector3.ONE * k
	m.position = -box.get_center() * k
	for turn in turns:
		for tilt in tilts:
			for i_ in ins:
				for sd in sides:
					h.art_turn = turn; h.art_tilt = tilt; h.art_in = i_; h.art_side = sd; h.art_size = size
					h.show_art(art, Color(0.4, 0.8, 1.0))
					h._art_t = 99.0
					for f in 40: await get_tree().process_frame
					get_viewport().get_texture().get_image().save_jpg(out.path_join("art_t%.2f_l%.2f_i%.3f_s%.3f.jpg" % [turn, tilt, i_, sd]), 0.9)
					h._drop_art()
					for f in 30: await get_tree().process_frame
	get_tree().quit()

func _ball() -> Node3D:
	var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.14; s.height = 0.28; m.mesh = s
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.5, 0.8, 0.95); m.material_override = mt
	return m
