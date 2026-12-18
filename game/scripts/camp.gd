extends Node3D
## The main menu: a night camp in the forest. Stalkers sit around the fire and
## your PDA stands on a stack of ammo crates beside you, its screen to you, with the menu on it.

var cam: Camera3D
var board: PropUi
var fire: Fire
var people: Array[Person] = []
var _lamp: OmniLight3D
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _bump := FastNoiseLite.new()
const FIRE := Vector3(1.25, 0, -2.6)
# where the PDA stands, as your eyes see it when they are still: left of the middle, a little low,
# leaning back against an ammo can
const PDA_AT := Vector3(-0.12, -0.065, -0.33)
const PDA_TURN := Vector3(-0.3, 0.26, 0.015)
var _pda_tf := Transform3D()

func _ready() -> void:
	_rng.seed = 41
	_bump.seed = 4
	_bump.frequency = 0.12
	Kit.reset()
	Settings.graphics_to(get_viewport(), null)
	_air()
	_ground()
	_camp()
	_stalkers()
	_forest()
	Kit.flush(self)
	_view()
	for a in OS.get_cmdline_user_args():      # python dev/hidden.py engine:res://camp.tscn --campshot=<file>
		if a.begins_with("--campshot="):
			_shots(a.substr(11))

func _y(x: float, z: float) -> float:
	var d := Vector2(x - FIRE.x, z - FIRE.z).length()
	return _bump.get_noise_2d(x, z) * 0.22 * smoothstep(2.0, 6.0, d) + maxf(0.0, d - 6.0) * 0.045

func _on(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, _y(x, z) + up, z)

func _air() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/night_sky.gdshader")
	sm.set_shader_parameter("noise_tex", Kit.noise())
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.22, 0.30, 0.46)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.3
	e.ssao_enabled = true
	e.ssao_radius = 0.7
	e.ssao_intensity = 2.4
	e.ssil_enabled = Settings.graphics > 1
	e.ssil_intensity = 1.3
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.1
	e.volumetric_fog_enabled = Settings.graphics > 0
	e.volumetric_fog_density = 0.018
	e.volumetric_fog_albedo = Color(0.75, 0.82, 0.95)
	e.volumetric_fog_anisotropy = 0.45
	e.volumetric_fog_length = 48.0
	e.volumetric_fog_ambient_inject = 0.25
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 1.05
	we.environment = e
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.50, 0.62, 0.95)
	moon.light_energy = 0.16
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 45.0
	moon.light_volumetric_fog_energy = 5.0
	moon.look_at_from_position(Vector3(-0.5, 0.45, -0.75) * 10.0, Vector3.ZERO)
	add_child(moon)

func _ground() -> void:
	var n := 96
	var s := 0.75
	var g := Ground.new()
	var mat: Material
	# only the look is borrowed from the city's ground: soil, leaves and a worn patch
	g.mask.resize(Ground.M * Ground.M * 3)
	g.mask.fill(0)
	g.tufts.resize(4)
	g._raster_spot(Vector2(FIRE.x, FIRE.z), 4.6)
	g._raster_spot(Vector2(FIRE.x, FIRE.z), 3.2)
	g.district = Rect2(-9, -11, 20, 18)
	mat = g._material()
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var tg := PackedFloat32Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for iz in n + 1:
		for ix in n + 1:
			var x := (ix - n / 2) * s
			var z := (iz - n / 2) * s
			v.append(Vector3(x, _y(x, z), z))
			nn.append(Vector3(_y(x - 0.4, z) - _y(x + 0.4, z), 0.8, _y(x, z - 0.4) - _y(x, z + 0.4)).normalized())
			tg.append_array([1.0, 0.0, 0.0, -1.0])
			uv.append(Vector2(x, z))
	for iz in n:
		for ix in n:
			var i := iz * (n + 1) + ix
			idx.append_array([i, i + 1, i + n + 1, i + 1, i + n + 2, i + n + 1])
	add_child(g)
	g._mesh(v, nn, tg, uv, idx, mat)

func _o(size: float, axis: String, extra := {}) -> Dictionary:
	return {"size": size, "axis": axis, "range": 900.0, "gi": false, "moss": 0.15, "dirt": 0.55}.merged(extra, true)

func _put(model: String, o: Dictionary, x: float, z: float, yaw := 0.0, up := 0.0, tilt := Vector3.ZERO) -> Vector3:
	var it := Kit.item(model, o)
	if it["ok"]:
		Kit.place(it, _on(x, z, up), yaw, 1.0, tilt)
	return it["size"]

## A log to sit on.
func _log(x: float, z: float, yaw: float, r := 0.21, length := 2.1) -> void:
	for p in ["DeciduousLog"]:
		var it := Kit.item("forestpack", _o(length, "x", {"pick": p, "moss": 0.6}))
		if it["ok"]:
			var sz: Vector3 = it["size"]
			var k := r * 2.0 / maxf(sz.y, 0.01)
			var b := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_scale(Vector3(1, k, k))
			Kit.add(it, Transform3D(b, _on(x, z, -0.03)))

func _camp() -> void:
	var f := FIRE
	_put("campfire", _o(1.5, "x", {"pick": "rock_015", "moss": 0.05, "dirt": 0.35}), f.x, f.z, 24.0, -0.08)
	_put("campfire", _o(0.85, "x", {"pick": "burnt", "moss": 0.0}), f.x, f.z, 24.0)
	# an old kettle and a pot on a grill by the coals
	_put("utensils", _o(0.62, "y", {"moss": 0.0, "dirt": 0.3}), f.x + 0.82, f.z + 0.12, 30.0)
	fire = Fire.make(0.95, 1.5)
	fire.position = _on(f.x, f.z, 0.06)
	add_child(fire)
	_log(f.x + 0.25, f.z - 1.72, -4.0, 0.22, 3.3)
	_log(f.x - 1.62, f.z - 0.75, 62.0, 0.21, 1.9)
	_log(f.x + 1.6, f.z + 0.95, -40.0, 0.19, 1.9)
	# behind: a lean-to, a tent, the jeep
	_put("shelter_tent", _o(2.9, "x", {"dirt": 0.3}), f.x - 4.1, f.z - 2.3, 48.0)
	_put("tent", _o(2.0, "y", {"dirt": 0.4}), f.x + 4.3, f.z - 2.9, -62.0)
	_put("uaz469", _o(4.0, "x", {"rust": 0.3, "dirt": 0.9, "sat": 0.6}), f.x + 1.5, f.z - 6.4, 158.0)
	_put("sleepingbag", _o(1.8, "x", {"dirt": 0.6, "sat": 0.7}), f.x - 3.9, f.z - 2.0, 48.0, 0.02)
	# things around the fire
	_put("backpack", _o(0.62, "y"), f.x + 1.55, f.z + 1.05, 200.0, -0.02, Vector3(-0.25, 0, 0.15))
	_put("backpack", _o(0.56, "y"), f.x - 2.5, f.z + 0.62, 70.0, -0.02, Vector3(-0.3, 0, 0))
	_put("weaponbox", _o(1.0, "x"), f.x - 1.95, f.z - 2.1, 35.0)
	_put("radio", _o(0.34, "z", {"dirt": 0.3}), f.x - 1.95, f.z - 2.1, 10.0, 0.34)
	_put("ammobox", _o(0.5, "x"), f.x + 1.55, f.z - 1.95, -20.0)
	_put("lantern", _o(0.34, "y", {"dirt": 0.2}), f.x + 1.5, f.z - 1.92, 0.0, 0.24)
	_put("cratesbarrels", _o(2.6, "x"), f.x + 3.6, f.z - 4.6, -30.0)
	_put("vodka", _o(0.27, "y", {"dirt": 0.2}), f.x - 1.15, f.z - 0.1, 0.0)
	_put("bottles", _o(0.3, "y", {"pick": "Material_002", "dirt": 0.2}), f.x - 1.28, f.z - 0.2, 0.0)
	_put("bottles", _o(0.29, "y", {"pick": "Material_003", "dirt": 0.2}), f.x + 1.0, f.z + 0.62, 0.0, 0.05, Vector3(1.5, 0, 0))
	for c in [["Can_01", 0.9, 0.75], ["Can_02", -0.75, 1.0], ["Can_03", 1.35, -0.8], ["Can_01", -1.0, -0.95]]:
		_put("cans", _o(0.13, "y" if c[0] == "Can_01" else "x", {"pick": c[0]}), f.x + c[1], f.z + c[2], _rng.randf() * 360.0)
	_put("sticks", _o(0.8, "x", {"moss": 0.3}), f.x - 0.95, f.z - 1.0, 70.0)
	_put("canister", _o(0.47, "y"), f.x + 3.1, f.z - 2.2, 30.0)
	_pda_stand()
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.38)
	l.light_energy = 0.8
	l.omni_range = 3.2
	l.position = _on(f.x + 1.5, f.z - 1.92, 0.42)
	add_child(l)

## Your eyes when they are still (the camera sways about this, see _move).
func _eye() -> Transform3D:
	return Transform3D(Basis(), _on(0.05, 1.15) + Vector3(0, 1.08, 0)).looking_at(Vector3(0.25, 0.93, FIRE.z - 1.0))

## Three long ammo crates stacked at your side, off to the left; the PDA stands on the top one
## near its right end, leaning back against an ammo can.
func _pda_stand() -> void:
	var e := _eye()
	_pda_tf = e * Transform3D(Basis.from_euler(PDA_TURN), PDA_AT)
	var foot := _pda_tf * Vector3(0, -0.062, -0.012)            # the middle of its bottom edge
	var back := (-e.basis.z).slide(Vector3.UP).normalized()     # away from you
	var left := Vector3.UP.cross(back)
	var yaw := rad_to_deg(atan2(back.x, back.z)) + 180.0         # the crates' long side to you
	var g := _y(foot.x, foot.z)
	var hh := (foot.y - g) / 3.0                                 # three of them, as high as its foot
	for i in 3:
		var crate := Kit.item("ammocrate", _o(hh, "y", {"dirt": 0.5, "moss": 0.08}))
		if not crate["ok"]:
			return
		var sz: Vector3 = crate["size"]
		var c := foot + left * (sz.x * 0.5 - 0.1 - 0.03 * i) + back * (sz.z * 0.5 - 0.07 + 0.02 * (i % 2))
		Kit.place(crate, Vector3(c.x, g + hh * i - 0.004 * i, c.z), yaw + [3.0, -4.0, 1.5][i])
	var can := Kit.item("ammobox", _o(0.17, "x", {"dirt": 0.4}))     # lying across behind it, lower than its top
	if can["ok"]:
		Kit.place(can, Vector3(foot.x, foot.y - 0.012, foot.z) + back * (0.04 + can["size"].x * 0.5), yaw + 90.0)

func _person(kind: String, pose: String, x: float, z: float, face := FIRE, up := 0.0) -> Person:
	var p := Person.make(kind, pose, false)
	p.position = _on(x, z, up)
	var d := face - p.position
	p.rotation.y = atan2(-d.x, -d.z)
	p.look = FIRE + Vector3(0, 0.6, 0)
	add_child(p)
	people.append(p)
	return p

func _prop(model: String, o: Dictionary) -> Node3D:
	var n := Node3D.new()
	var it := Kit.item(model, o)
	for q in it["parts"]:
		var mi := MeshInstance3D.new()
		mi.mesh = q[0]
		mi.transform = q[1]
		n.add_child(mi)
	return n

func _stalkers() -> void:
	var f := FIRE
	var a := _person("bandit", "guitar", f.x - 0.75, f.z - 1.82)
	guitarist = a
	var gt := _prop("guitar", _o(1.02, "y", {"dirt": 0.35, "moss": 0.0}))
	# across the lap: neck to the left hand, strings towards the fire
	gt.transform = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5 - 0.34) * Basis(Vector3(0, 1, 0), PI), Vector3(0.30, 0.70, -0.245))
	a.add_child(gt)
	_person("degtyarov", "sit", f.x + 1.22, f.z - 1.62)
	var d := _person("sttrader", "drink", f.x - 1.62, f.z - 0.72)
	var bt := _prop("vodka", _o(0.26, "y", {"dirt": 0.1, "moss": 0.0}))
	bt.position = Vector3(0, -0.1, 0)
	var grip := Node3D.new()
	grip.add_child(bt)
	grip.set_meta("grip", Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3.ZERO))
	d.add_child(grip)
	d.held = grip
	var m := _person("lesnik", "recline", f.x + 1.2, f.z + 0.72)
	m.rotation.y += 0.1
	_person("zarya", "warm", f.x + 2.0, f.z - 0.75)
	# rifles left within reach
	for e in [[f.x - 2.25, f.z - 0.75, 1.25, 0.3], [f.x + 0.95, f.z - 2.15, 1.2, -0.2]]:
		var r := Person.rifle()
		r.transform = Transform3D(Basis(Vector3.UP, e[3]) * Basis(Vector3.RIGHT, e[2]), _on(e[0], e[1], 0.5))
		add_child(r)

func _forest() -> void:
	var leaf := {"sway": true, "gi": false, "moss": 0.0, "dirt": 0.25, "sat": 0.75, "bright": 0.85, "range": 900.0, "shadow": true}
	var near := []
	for e in [["FirTree", 15.0], ["PineTree", 16.0], ["NobleFir", 10.0], ["Birch1", 15.0], ["Birch3", 16.0]]:
		near.append(Kit.item("forestpack", {"pick": "/" + e[0] + "_", "size": e[1]}.merged(leaf)))
	var scrub := []
	for e in [["ConiferousShrub", 2.2], ["DeciduousShrub_", 2.0], ["Coniferous Sapling", 2.4], ["RaspberryShrub", 1.4]]:
		scrub.append(Kit.item("forestpack", {"pick": e[0], "size": e[1]}.merged(leaf)))
	var far := []
	for id in ["", "_003", "_006", "_007"]:
		far.append(Kit.item("treepack", {"pick": "Background_Tree_Atlas%s/" % id, "size": 17.0}.merged(leaf).merged({"shadow": false, "bright": 1.2}, true)))
	var n := 0
	for k in 520:
		var r := 7.2 + pow(_rng.randf(), 1.4) * 42.0
		var an := _rng.randf() * TAU
		var x := FIRE.x + cos(an) * r
		var z := FIRE.z + sin(an) * r
		if z > 2.5 and absf(x) < 9.0:
			continue          # behind the camera
		if r < 15.0 and Vector2(x - FIRE.x - 1.5, z - FIRE.z + 6.4).length() < 3.4:
			continue          # the jeep
		# a gap to the north-west shows the moon and the dead block
		if absf(wrapf(an - -2.02, -PI, PI)) < 0.24 and r > 9.0:
			continue
		n += 1
		var it: Dictionary = near[_rng.randi() % near.size()] if r < 24.0 else far[_rng.randi() % far.size()]
		if it["ok"]:
			Kit.place(it, _on(x, z, -0.12), _rng.randf() * 360.0, _rng.randf_range(0.75, 1.2), Vector3(_rng.randf_range(-0.05, 0.05), 0, _rng.randf_range(-0.05, 0.05)))
		if r < 16.0 and _rng.randf() < 0.5:
			var s: Dictionary = scrub[_rng.randi() % scrub.size()]
			if s["ok"]:
				Kit.place(s, _on(x + 1.2, z + 0.8, -0.05), _rng.randf() * 360.0, _rng.randf_range(0.6, 1.1))
	# grass, ferns and leaves, thinning towards the fire
	var g := {"shadow": false, "grass": true, "bright": 0.9}.merged(leaf)
	var low := []
	for k in ["Grass main aged/", "Grass main dry/", "Grass main dry_002/", "Grass main fresh_001/", "Grass tall low/"]:
		low.append(Kit.item("grasspack", {"pick": k, "size": 0.4}.merged(g)))
	low.append(Kit.item("fern", {"size": 0.6}.merged(g).merged({"bright": 0.42, "sat": 0.6}, true)))
	for k in 5200:
		var r := 2.6 + pow(_rng.randf(), 0.75) * 13.0
		var an := _rng.randf() * TAU
		var x := FIRE.x + cos(an) * r
		var z := FIRE.z + sin(an) * r
		if z > 2.2 or _rng.randf() > smoothstep(2.4, 5.5, r) + 0.06:
			continue
		var it: Dictionary = low[_rng.randi() % low.size()]
		if it["ok"]:
			Kit.add(it, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.4)), _on(x, z, -0.03)))
	# a dead panel block beyond the trees, with one window alight
	var block := Kit.item("panel12", {"pick": "LOD0", "size": 40.0, "range": 900.0, "dirt": 0.9, "gi": false, "bright": 0.5})
	if block["ok"]:
		var bp := Vector3(-25, -8.0, -52)
		Kit.place(block, bp, 18.0)
		var w := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.5, 1.3)
		w.mesh = q
		w.material_override = Game.flat(Color(1.0, 0.62, 0.25), 1.0, 2.2)
		w.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(18.0)), bp + Vector3(4.0, 24.5, 0) + Basis(Vector3.UP, deg_to_rad(18.0)) * Vector3(0, 0, 7.2))
		add_child(w)

func _view() -> void:
	cam = Camera3D.new()
	cam.fov = 48.0
	cam.near = 0.03
	cam.far = 400.0
	var at := CameraAttributesPractical.new()
	at.dof_blur_far_enabled = true
	at.dof_blur_far_distance = 9.0
	at.dof_blur_far_transition = 14.0
	at.dof_blur_amount = 0.035
	cam.attributes = at
	add_child(cam)
	cam.current = true
	board = PropUi.pda()
	add_child(board)
	board.transform = _pda_tf
	_lamp = OmniLight3D.new()           # the reading lamp at your side
	_lamp.light_color = Color(1.0, 0.74, 0.42)
	_lamp.omni_range = 1.1
	_lamp.light_energy = 0.36
	_lamp.position = Vector3(-0.02, 0.22, -0.16)
	cam.add_child(_lamp)
	_move(0.0)

func _move(delta: float) -> void:
	_t += delta
	# a slow sway, small: the PDA on the crates is near, and would swim
	var b := Vector3(sin(_t * 0.21) * 0.008, sin(_t * 0.9) * 0.002 + sin(_t * 0.17) * 0.004, sin(_t * 0.13) * 0.006)
	cam.position = _on(0.05, 1.15) + Vector3(0, 1.08, 0) + b
	cam.look_at(Vector3(0.25 + sin(_t * 0.11) * 0.03, 0.93, FIRE.z - 1.0))
	_lamp.light_energy = 0.36 + sin(_t * 9.0) * 0.008 + sin(_t * 2.3) * 0.015

func _process(delta: float) -> void:
	_move(delta)
	_talk(delta)

# a conversation: one speaks, the others turn to him, somebody nods, and then everyone watches the fire
var _turn := 4.0
var _speaker := -1
var _nod := 0.0
func _talk(delta: float) -> void:
	_turn -= delta
	if _turn <= 0.0:
		if _speaker >= 0:
			_speaker = -1
			_turn = randf_range(4.0, 9.0)
		else:
			_speaker = [1, 2, 4][randi() % 3]          # the player plays, and the old man rests
			var p := people[_speaker]
			p.gesture("idle-talking" if p.pose == "warm" else "sitting-talking")
			_turn = randf_range(4.0, 6.0)
			_nod = randf_range(1.5, 3.0)
	if _nod > 0.0:
		_nod -= delta
		if _nod <= 0.0 and _speaker >= 0:
			var q := people[(_speaker + 1 + randi() % 3) % people.size()]
			if q != people[_speaker]:
				q.gesture("head-nod")
	for i in people.size():
		var at := FIRE + Vector3(0, 0.6, 0)
		if _speaker >= 0 and i != _speaker and not (people[i].pose == "guitar" and sin(_t * 0.7) < 0.3):
			at = people[_speaker].joint("head")
		elif _speaker >= 0 and i == _speaker:
			at = people[(i + 1 + int(_t / 2.5)) % people.size()].joint("head") if int(_t / 2.5) % people.size() != people.size() - 1 else at
		elif sin(_t * 0.19 + i * 2.1) > 0.75:
			at = people[(i + 1) % people.size()].joint("head")
		people[i].look = at

var guitarist: Node3D

func _shots(file: String) -> void:
	for i in 3:
		for f in 130:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg(file.replace(".jpg", "_%d.jpg" % i), 0.92)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for f in 20:
		await get_tree().process_frame
	print("[perf] camp gpu %.1f ms vram %d MB" % [RenderingServer.viewport_get_measured_render_time_gpu(vp), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	board.visible = false
	cam.set_script(null)
	for f in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(file.replace(".jpg", "_x.jpg"), 0.92)
	if "--closeups" in OS.get_cmdline_user_args():     # the guitarist up close, around him, as he plays
		var c := Camera3D.new()
		add_child(c)
		c.current = true
		c.fov = 40.0
		var at := guitarist.global_transform * Vector3(0.05, 0.85, -0.2)
		for i in 4:
			var turn := guitarist.global_basis * Basis(Vector3.UP, [0.0, 0.9, -0.9, 0.35][i]) * Vector3(0, 0.25, -1.3)
			c.global_position = at + turn
			c.look_at(at)
			for f in 23:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg(file.replace(".jpg", "_g%d.jpg" % i), 0.92)
	get_tree().quit()
