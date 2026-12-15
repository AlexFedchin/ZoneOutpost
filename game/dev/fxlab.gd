extends Node3D
## The effects on their own, for screenshots: anomalies, bullet hits, the radiation lens.
##   xvfb-run godot --path game --audio-driver Dummy res://dev/fxlab.tscn -- --out=<folder> [--only=burner,electro,...]
var out := ""
var only := PackedStringArray()
var cam: Camera3D
var lens: ColorRect

class Dummy extends Node3D:
	var linear_velocity := Vector3.ZERO

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	seed(3)
	var we := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new(); sm.sky_top_color = Color(0.35, 0.42, 0.5); sm.sky_horizon_color = Color(0.62, 0.64, 0.64); sm.ground_horizon_color = Color(0.4, 0.38, 0.34); sky.sky_material = sm
	e.background_mode = Environment.BG_SKY; e.sky = sky; e.background_color = Color(0.5, 0.52, 0.53); e.ssr_enabled = true
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.75, 0.8); e.ambient_light_energy = 0.55
	e.fog_enabled = true; e.fog_light_color = e.background_color; e.fog_density = 0.015
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.glow_enabled = true
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 140, 0); sun.light_color = Color(1, 0.92, 0.8); sun.light_energy = 1.1; sun.shadow_enabled = true; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); g.mesh = pm; add_child(g)
	g.material_override = Game.mat("Ground037", 3.0)
	var fl := StaticBody3D.new(); fl.collision_layer = Game.LAYER_WORLD; var cs := CollisionShape3D.new(); cs.shape = WorldBoundaryShape3D.new(); fl.add_child(cs); add_child(fl)
	var fx = load("res://scripts/fx.gd").new(); add_child(fx); Fx.now = fx
	cam = Camera3D.new(); cam.fov = 60; add_child(cam); cam.current = true
	var p := Dummy.new(); add_child(p); p.position = Vector3(0, -50, 0)
	Game.player = null
	await wait(0.3)
	if want("burner"): await _anom("burner", 4.2, 1.5, [0.15, 0.6, 1.6])
	if want("electro"): await _anom("electro", 5.0, 1.6, [0.05, 0.15])
	if want("acid"): await _anom("acid", 5.5, 2.4, [0.3, 1.2])
	if want("vortex"): await _anom("vortex", 8.5, 2.0, [0.5, 0.95, 1.3, 2.2, 4.5])
	if want("impact"): await _impact()
	if want("rad"): await _rad()
	get_tree().quit()

func want(k: String) -> bool:
	return only.is_empty() or only.has(k)

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(n + ".jpg"), 0.9)

func _anom(k: String, dist: float, h: float, times: Array) -> void:
	var a := Anomaly.make(k, Vector3.ZERO)
	add_child(a)
	cam.fov = 60
	cam.position = Vector3(0, h, dist); cam.look_at(Vector3(0, 0.8, 0))
	await wait(3.0)
	await shot(k + "_idle")
	if k == "electro":
		for i in 3:
			await wait(0.4)
			await shot(k + "_idle%d" % i)
	var b := Bolt.new()
	b._poked = true
	add_child(b)
	b.global_position = Vector3(a.r * 0.8, 0.4, 0.5) if k == "vortex" else Vector3(0.4, 0.1, 0.6)
	a.poke(b)
	var tt := 0.0
	for i in times.size():
		await wait(times[i] - tt)
		tt = times[i]
		await shot(k + "_fired%d" % i)
	a.queue_free(); b.queue_free()
	await wait(0.3)

func _impact() -> void:
	var w := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(6, 3, 0.4); w.mesh = bm
	w.material_override = Game.mat("Concrete035", 2.0); w.position = Vector3(0, 1.5, -0.2); add_child(w)
	var b := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(1.2, 1.2, 1.2); b.mesh = bb
	b.material_override = Game.mat("Bricks060", 1.5); b.position = Vector3(1.8, 0.6, 0.8); add_child(b)
	cam.fov = 45
	cam.position = Vector3(1.3, 1.45, 2.3); cam.look_at(Vector3(0.1, 1.15, 0.3))
	for close in [false, true]:
		if close:
			cam.position = Vector3(1.15, 1.3, 0.55); cam.look_at(Vector3(0.0, 1.2, 0.4))
		else:
			cam.position = Vector3(1.3, 1.45, 2.3); cam.look_at(Vector3(0.1, 1.15, 0.3))
		for kind in ["concrete", "wood", "metal", "soil"]:
			if close and kind == "soil":
				continue
			var at := Vector3(0, 1.25, 0.0) if kind != "soil" else Vector3(0.6, 0.0, 0.9)
			var n := Vector3.BACK if kind != "soil" else Vector3.UP
			var tag: String = ("close_" if close else "") + kind
			Fx.now.impact(kind, at, n)
			await wait(0.06)
			await shot("impact_%s_a" % tag)
			await wait(0.25)
			await shot("impact_%s_b" % tag)
			await wait(2.0)
	w.queue_free(); b.queue_free()

func _rad() -> void:
	var a := Anomaly.make("acid", Vector3.ZERO); add_child(a)
	cam.fov = 60; cam.position = Vector3(0, 1.7, 5); cam.look_at(Vector3(0, 0.6, 0))
	var cl := CanvasLayer.new(); add_child(cl)
	lens = ColorRect.new(); lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/lens.gdshader"); lens.material = sm; cl.add_child(lens)
	await wait(2.0)
	await shot("rad_0")
	for arg in OS.get_cmdline_user_args():       # --rad=<strength>: one more shot at that strength
		if arg.begins_with("--rad="):
			sm.set_shader_parameter("rad", float(arg.substr(6))); await wait(0.5); await shot("rad_" + arg.substr(6))
	sm.set_shader_parameter("rad", 0.4); await wait(0.5); await shot("rad_half")
	sm.set_shader_parameter("rad", 1.0); await wait(0.5); await shot("rad_full")
	sm.set_shader_parameter("rad", 0.3); sm.set_shader_parameter("sick", 1.0); await wait(1.5); await shot("rad_sick")
	a.queue_free(); cl.queue_free()
