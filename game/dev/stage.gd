extends Node3D
## The real mutants and stalkers acting out short scenes, to film (see dev/anim/film.py).
##   --take=<name>   which one
const Mon := preload("res://scripts/monster.gd")
const Npc := preload("res://scripts/npc.gd")

class Prey extends CharacterBody3D:
	var dead := false
	var health := 100.0
	func hurt(_a, _b = "", _c = null) -> void: pass

var cam: Camera3D
var watch: Node3D
var off := Vector3(4.2, 1.5, 0)
var prey: Prey
var take := ""

func on_player_kill(_m) -> void: pass
func damage_base(_d, _w) -> void: pass
func bullet_hit(_h, _d) -> void: pass

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--take="): take = a.substr(7)
	seed(7)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.30, 0.33, 0.36)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.82, 0.9); e.ambient_light_energy = 0.75
	e.fog_enabled = true; e.fog_light_color = e.background_color; e.fog_density = 0.02; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, 130, 0); sun.light_color = Color(1, 0.93, 0.82); sun.light_energy = 1.5; sun.shadow_enabled = true; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); g.mesh = pm; add_child(g)
	g.material_override = Game.mat("Asphalt026C", 3.0)
	var fl := StaticBody3D.new(); fl.collision_layer = Game.LAYER_WORLD; var cs := CollisionShape3D.new(); cs.shape = WorldBoundaryShape3D.new(); fl.add_child(cs); add_child(fl)
	var nr := NavigationRegion3D.new(); var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-50, 0, -50), Vector3(-50, 0, 50), Vector3(50, 0, 50), Vector3(50, 0, -50)]); nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	nr.navigation_mesh = nm; add_child(nr)
	var fx = load("res://scripts/fx.gd").new(); add_child(fx); Fx.now = fx
	cam = Camera3D.new(); cam.fov = 32; add_child(cam); cam.current = true
	prey = Prey.new(); prey.collision_layer = 0; add_child(prey)
	Game.player = prey; Game.monsters.clear(); Game.npcs.clear()
	Game.camp = Vector3(0, 0, 0)
	await wait(0.3)
	if take.begins_with("m_"): await _mutant(take.substr(2))
	elif take == "guard": await _guard()
	elif take == "fight": await _fight()
	elif take == "dies": await _dies()
	elif take == "walk": await _walk()
	elif take == "turn": await _turn()
	elif take == "falls":          # every way a snork can die, and the slam
		off = Vector3(0, 2.2, 7.0)
		var l := []
		for i in 3:
			var b := Beast.make("snork"); b.position = Vector3(i * 2.2 - 3.3, 0, 0); b.rotation.y = -1.2; add_child(b); l.append(b)
		watch = l[1]
		await wait(0.6)
		l[2].act("man:two-handed-overhead-slam", {"from": 0.1, "to": 1.0, "rate": 1.0, "in": 0.17})
		for i in 2:
			var f: Array = Beast.FALLS[i]
			l[i]._rear(f[0], {"from": f[1], "rate": f[2], "hold": true, "in": 0.3}); l[i].dead = true
		await wait(3.0)
	elif take.begins_with("drop"):   # drop_<kind>: three of them shot dead by a pistol, a rifle and a shotgun
		await _drop(take.substr(5))
	elif take.begins_with("run"):    # run_<kind>: the same, charging at you
		await _drop(take.substr(4), true)
	elif take == "cost":            # what 20 of them cost the processor
		for k in ["zarya", "stzombie", "dog"]:
			var l := []
			for i in 20:
				var p: Node3D = Beast.make(k) if k == "dog" else Person.make(k, "stand" if k == "zarya" else "shamble", k == "zarya")
				p.set_process(false); add_child(p); p.walk = 2.0; l.append(p)
			var t0 := Time.get_ticks_usec()
			for f in 60:
				for p in l: p.animate(1.0 / 60.0)
			print("[cost] %s %.0f us each" % [k, (Time.get_ticks_usec() - t0) / 1200.0])
	get_tree().quit()

func wait(s: float) -> void:
	for i in int(s * 60): await get_tree().physics_frame

func _process(_d: float) -> void:
	if watch and is_instance_valid(watch) and watch.is_inside_tree():
		var c: Vector3 = watch.global_position + Vector3(0, 0.9, 0)
		cam.position = cam.position.lerp(c + off, 0.35) if cam.position != Vector3.ZERO else c + off
		cam.look_at(Vector3(cam.position.x - off.x, c.y - 0.1, cam.position.z - off.z))

func _mutant(k: String) -> void:
	prey.global_position = Vector3(0, 0, 0)
	var m: CharacterBody3D = Mon.new(); m.setup(k); add_child(m)
	m.global_position = Vector3(0, 0.1, 10.0); Game.monsters.append(m)
	watch = m
	off = {"brute": Vector3(8.2, 1.4, -2.6), "tushkano": Vector3(4.0, 0.7, -1.2), "dog": Vector3(5.2, 0.9, -1.6)}.get(k, Vector3(5.4, 0.9, -1.8))
	await wait(8.5)
	prey.global_position = Vector3(1.5, 0, -5)
	await wait(1.2)
	for i in 2:
		m.hit(m.hp * 0.2, null, m.global_position + Vector3(0, 1.0, -0.2), Vector3(0.8 - 1.6 * i, 0, 1))
		await wait(0.7)
	await wait(0.6)
	m.hit(9999, null, m.global_position + Vector3(0, 1.0, -0.2), Vector3(0, 0, 1))
	await wait(2.6)

## Three of a kind in a row, facing a shooter at -Z: shot dead at once with
## the pistol, the AKM and the pump gun (left to right). Frames go to --out.
func _drop(k: String, running := false) -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	prey.global_position = Vector3(0, 0, -60)
	var lead: float = Mon.KINDS[k]["speed"] * 1.4 if running else 0.0
	Game.camp = Vector3(0, 0, -60)
	var gap: float = {"brute": 4.2, "bloodsucker": 3.0, "tushkano": 1.6}.get(k, 2.6)
	var ms := []
	for i in 3:
		var m: CharacterBody3D = Mon.new(); m.setup(k); add_child(m)
		m.global_position = Vector3((i - 1) * gap, 0.0, lead)
		m.set_physics_process(running)
		m.target = prey
		ms.append(m)
	var s: float = Mon.KINDS[k]["size"] * (0.45 if k in ["dog", "tushkano"] else 1.0)
	cam.fov = 40
	cam.position = Vector3(gap * 2.6, 1.6 * s + 0.6, -gap * 1.4) * {"tushkano": 0.6, "dog": 0.7}.get(k, 0.85)
	cam.look_at(Vector3(0, 0.5 * s, 1.2 * s))
	await wait(1.4 if running else 1.0)
	var guns := ["pm", "akm", "pump"]
	for i in 3:
		var m: CharacterBody3D = ms[i]
		if running:
			m._leap = 9.0
			print("[drop] moving ", m.velocity.snapped(Vector3.ONE * 0.1))
		var at: Vector3 = m.global_position + Vector3(0, (0.55 if k in ["dog", "tushkano"] else 1.15) * Mon.KINDS[k]["size"] * (0.5 if k == "tushkano" else 1.0), -0.2)
		var g: Dictionary = Guns.of(guns[i])
		var dmg: float = float(g["dmg"]) * g.get("pellets", 1) + 9999.0
		if m.get_method_argument_count("hit") >= 5:
			m.callv("hit", [dmg, prey, at, Vector3(0, 0, 1), float(g.get("shove", 20.0))])
		else:
			m.hit(dmg, prey, at, Vector3(0, 0, 1))
	if "--clip" in OS.get_cmdline_user_args():      # every other frame for three seconds, to make a clip of
		for f in 90:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(out.path_join("%s%s_c%03d.jpg" % ["run_" if running else "", k, f]), 0.85)
			await wait(2.0 / 60.0)
		return
	var t := 0.0
	for when in [0.0, 0.15, 0.35, 0.7, 1.2, 2.5, 5.0]:
		await wait(when - t)
		t = when
		for m in ms:
			var r: Node3D = m.rig
			print("[drop] %s %.2fs  hips %s head %s footL %s  at %s" % [k, when, r.joint("hips").snapped(Vector3.ONE * 0.01), r.joint("head").snapped(Vector3.ONE * 0.01), r.joint("footL").snapped(Vector3.ONE * 0.01), m.global_position.snapped(Vector3.ONE * 0.01)])
		if out != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(out.path_join("%s%s_%04d.jpg" % ["run_" if running else "", k, int(when * 1000)]), 0.9)
	# a saved body comes back lying the same; one from an old save falls where it lies
	var m0: CharacterBody3D = ms[0]
	if "pose" in m0 and not m0.pose.is_empty():
		var back: CharacterBody3D = Mon.new(); back.setup(k); add_child(back)
		back.global_position = m0.global_position
		back.lie_dead(m0.rotation.y, m0.pose)
		await wait(0.1)
		var off := 0.0
		for j in ["hips", "head", "footL", "handR"]:
			if m0.rig._rest.has(j): off = maxf(off, back.rig.joint(j).distance_to(m0.rig.joint(j)))
		print("[drop] %s restored from the save: off by %.3f m" % [k, off])
		back.queue_free()
	else:
		print("[drop] %s never came to rest" % k)
	if out != "":                  # and from above, to see how they lie
		cam.position = Vector3(gap * 0.4, gap * 2.2 * s / maxf(s, 0.5) + 1.0, -gap * 0.9) * {"tushkano": 0.6, "dog": 0.75}.get(k, 1.0)
		cam.look_at(Vector3(0, 0, 0.6 * s))
		await wait(0.1)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(out.path_join("%s%s_top.jpg" % ["run_" if running else "", k]), 0.9)

func _man(body: String, at: Vector3) -> CharacterBody3D:
	prey.global_position = Vector3(40, 0, 40)
	var n: CharacterBody3D = Npc.new(); n.setup("Test", "", at, at, at, body); add_child(n); Game.npcs.append(n)
	n._wander = 999.0
	return n

func _guard() -> void:
	var n := _man("csky", Vector3(0, 0, 5)); n.idle = "guard"; watch = n; off = Vector3(3.6, 0.6, -1.5)
	await wait(2.0)
	n.home = Vector3(0, 0, -1)
	await wait(4.8)
	n.talking = true; prey.global_position = Vector3(2.2, 0, -2.0)
	await wait(2.5)
	n.talking = false; n.home = Vector3(0, 0, 5)
	await wait(2.0)
	Game.minutes = 23 * 60.0; n.post = Vector3(0, 0, 14); prey.global_position = Vector3(40, 0, 40)
	await wait(2.8)

func _fight() -> void:
	var n := _man("degtyarov", Vector3(0, 0, 0)); watch = n; off = Vector3(3.4, 0.6, -2.2)
	await wait(1.2)
	var m: CharacterBody3D = Mon.new(); m.setup("husk"); add_child(m); m.global_position = Vector3(0.5, 0.1, -15); Game.monsters.append(m); m.hp = 60.0
	await wait(2.5)
	n.hurt(5, "a husk")
	await wait(1.2)
	if is_instance_valid(m): m.hit(9999, null)
	Game.monsters.clear()
	await wait(3.2)

func _dies() -> void:
	var n := _man("bandit", Vector3(0, 0, 0)); watch = n; off = Vector3(4.2, 0.7, -2.5)
	n.home = Vector3(0, 0, -6)
	await wait(1.6)
	n.hurt(20, "a brute")
	await wait(0.8)
	n.hurt(9999, "a brute")
	await wait(3.4)

func _walk() -> void:
	var p := Person.make("zarya", "stand", false); p.rotation.y = 0; add_child(p); watch = p; off = Vector3(3.8, 0.4, -0.6)
	for i in 600:
		var s := i / 60.0
		var v := 0.0
		if s > 1.0: v = minf((s - 1.0) * 1.1, 5.0)
		if s > 7.0: v = maxf(0.0, 5.0 - (s - 7.0) * 3.5)
		p.walk = v; p.position.z -= v / 60.0
		await get_tree().physics_frame

func _turn() -> void:
	var p := Person.make("lesnik", "aim", true); add_child(p); watch = p; off = Vector3(2.2, 0.8, -3.4)
	for i in 540:
		var s := i / 60.0
		var ang := floorf(s / 1.5) * PI / 3.0        # walk in every direction, aiming one way
		if "heading" in p: p.set("heading", wrapf(ang, -PI, PI))
		p.walk = 1.3
		p.position += Vector3(-sin(ang), 0, -cos(ang)) * 1.3 / 60.0
		await get_tree().physics_frame
