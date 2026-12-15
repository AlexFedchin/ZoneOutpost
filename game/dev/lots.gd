extends "res://scripts/world.gd"
## Single buildings on a flat lot, for checking the spots of player reports in software rendering.
##   godot --path game res://dev/lots.tscn -- --out=<folder> [--only=tower2,tower,block4,porches,gate,shop] [--probe]
## Each building stands at the origin with its own turn (0), so the cameras are in its own space.
## --probe: also casts fans of rays at the reported spots and prints what they hit (invisible walls).
var out := ""
var only: PackedStringArray = []
var cam := Camera3D.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var probe := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
		if a == "--probe": probe = true
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(960, 540)
	seed(1986)
	set_process(false)
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("94a4ad")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b0c1d5")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color("ffedce")
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)
	add_child(cam)
	cam.fov = 70
	_init_lot()
	ground = Ground.new()
	ground.h.resize(Ground.N * Ground.N)
	add_child(ground)
	box(self, Vector3(0, -0.06, 0), Vector3(400, 0.1, 400), m_floor, false)
	print("[lots] ready")
	if want("tower2"):
		await _lot(func() -> void: _tower(Vector3.ZERO, 0, "Tower 2 (12 floors)", 2))
		print("[lots] tower 2 built")
		# the reported spots (Tower 2 turned back to 0): outside at the left front corner, the stairwell, a flat
		await snap("t2_corner", Vector3(-9.0, 1.6, 11.3), Vector3(-9.0, 1.6, 11.3) + Vector3(0.78, 0, -0.63))
		await snap("t2_stairs", Vector3(-0.6, 1.6, 7.1), Vector3(-0.67, 1.6, 6.1))
		await snap("t2_flat", Vector3(-6.1, 1.6, 6.4), Vector3(-6.0, 1.6, 7.4))
		await snap("t2_front", Vector3(-4, 1.7, 22), Vector3(-2, 3, 0))
		await snap("t2_back", Vector3(3, 1.7, -22), Vector3(1, 3, 0))
		await snap("t2_plate", Vector3(1.5, 1.7, 14.5), Vector3(0, 2.75, 10.9))
		_probe("t2_stairs", Vector3(-0.6, 1.2, 7.1))
		_probe("t2_flat", Vector3(-6.1, 1.2, 6.4))
		_probe("t2_corner", Vector3(-9.0, 1.2, 11.3))
		_clear()
	if want("tower"):
		await _lot(func() -> void: _tower(Vector3.ZERO, 0, "Tower (12 floors)", 3))
		await snap("t1_back", Vector3(2.5, 1.6, -13.7), Vector3(2.5, 1.6, -13.7) + Vector3(0, 0, 1))
		await snap("t1_back_wide", Vector3(4, 1.7, -24), Vector3(0, 3, 0))
		_clear()
	if want("block4"):
		await _lot(func() -> void: building(Vector3.ZERO, 45.6, 11.4, 31, 0, m_wall3, "Block 4 (9 floors)", 3, true, [-11.4, 11.4], "brick9"))
		await snap("b4_back", Vector3(-1.8, 1.6, -9.4), Vector3(-1.8, 2.6, 0))
		await snap("b4_back_wide", Vector3(-4, 1.7, -22), Vector3(0, 4, 0))
		_clear()
	if want("porches"):
		var kinds := [["Block 6 (9 floors)", "panelka", 41.6, 12.0, 29.4, [-13.4, 13.4]]] if "--panelka" in OS.get_cmdline_user_args() else [["Block 6 (9 floors)", "panelka", 41.6, 12.0, 29.4, [-13.4, 13.4]], ["Block 8 (5 floors)", "khrush2", 38.5, 11.8, 16.0, [-8.9, 8.9]],
			["Block 2 (9 floors)", "panelapt", 58.5, 11.7, 28.3, [-21.9, -7.3, 7.3, 21.9]]]
		for k in kinds:
			await _lot(func() -> void: building(Vector3.ZERO, k[2], k[3], k[4], 0, m_wall, k[0], 2, true, k[5], k[1]))
			var x: float = k[5][1] if k[5].size() == 2 else k[5][2]
			var front: float = k[3] * 0.5
			await snap("porch_" + k[1], Vector3(x + 3.5, 1.7, front + 6.5), Vector3(x, 2.4, front))
			await snap("porch_" + k[1] + "_plate", Vector3(x + 1.2, 1.7, front + 3.0), Vector3(x, 2.75, front))
			await snap("porch_" + k[1] + "_side", Vector3(x + 5.5, 1.7, front + 1.2), Vector3(x, 2.6, front + 0.8))
			cam.fov = 22
			await snap("porch_" + k[1] + "_profile", Vector3(x + 7.0, 2.8, front + 1.3), Vector3(x, 2.8, front + 1.3))
			cam.fov = 70
			_clear()
	if want("camp"):
		await _lot(func() -> void: _outpost())
		await snap("gate_north", Vector3(1.0, 1.7, -8.5), Vector3(3.2, 2.5, -14.3))
		await snap("gate_east", Vector3(29.5, 1.7, 5.0), Vector3(35.0, 2.5, 3.3))
		env.ambient_light_energy = 0.25
		await snap("shop_shelf", Vector3(-24.3, -2.4, 4.4), Vector3(-26.5, -2.75, 4.6))
		cam.fov = 30
		await snap("shop_cans", Vector3(-25.0, -2.6, 4.6), Vector3(-26.5, -2.75, 4.6))
		cam.fov = 70
		await snap("bunker_stairs", Vector3(-15.5, -1.3, 1.7), Vector3(-20, -1.5, 1.9))
		env.ambient_light_energy = 0.62
		_clear()
	get_tree().quit()

func want(id: String) -> bool:
	return only.is_empty() or id in only

var _made: Array[Node] = []

func _lot(make: Callable) -> void:
	var before := get_children()
	make.call()
	Kit.flush(self)
	for c in get_children():
		if c not in before:
			_made.append(c)
	for i in 4:
		await get_tree().physics_frame

func _clear() -> void:
	for c in _made:
		c.queue_free()
	_made.clear()
	for c in _body.get_children():
		c.queue_free()
	await get_tree().process_frame

func snap(id: String, eye: Vector3, target: Vector3) -> void:
	if DisplayServer.get_name() == "headless":       # (a --probe run: nothing is drawn)
		return
	cam.position = eye
	cam.look_at(target)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(id + ".jpg"), 0.92)

## Rays out in every direction at knee and chest height; prints the near hits and what they belong to.
func _probe(id: String, at: Vector3) -> void:
	if not probe:
		return
	var space := get_world_3d().direct_space_state
	for h in [0.0, 0.6]:
		for i in 24:
			var a := TAU * i / 24.0
			var dir := Vector3(sin(a), 0, cos(a))
			var from: Vector3 = at + Vector3.UP * float(h)
			var q := PhysicsRayQueryParameters3D.create(from, from + dir * 3.0, Game.LAYER_WORLD)
			var hit := space.intersect_ray(q)
			if hit:
				var owner_: Node = hit.collider
				var shape_owner := (owner_ as CollisionObject3D).shape_owner_get_owner((owner_ as CollisionObject3D).shape_find_owner(hit.shape)) if owner_ is CollisionObject3D else null
				var what := str(shape_owner.get_path()) if shape_owner else str(owner_.get_path())
				if shape_owner is CollisionShape3D:
					var s: Shape3D = (shape_owner as CollisionShape3D).shape
					what += " " + s.get_class() + (" %s" % (s as BoxShape3D).size if s is BoxShape3D else "") + " at %s" % (shape_owner as Node3D).global_position.snapped(Vector3.ONE * 0.01)
				print("[probe] %s h=%.1f dir=%3d° d=%.2f %s" % [id, at.y + h, int(rad_to_deg(a)), from.distance_to(hit.position), what])
