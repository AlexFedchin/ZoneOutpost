extends Node3D
## Your hands alone, against a plain backdrop: the guns and the knife moves, frame by frame.
##   python dev/hidden.py engine:res://dev/hands.tscn --out=<folder> --do=pm,ak,mosin,knife:slash_r,knife:thrust
## A gun: one picture of it held. knife:<move>: a strip of frames through that move (see ViewModel.KNIFE).
const DT := 1.0 / 60.0
var vm: ViewModel
var cam: Camera3D
var out := ""
var fov := 75.0

func _ready() -> void:
	var todo: PackedStringArray = ["pm", "ak", "knife:slash_r"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--do="): todo = a.substr(5).split(",")
		if a.begins_with("--fov="): fov = float(a.substr(6))
	DirAccess.make_dir_recursive_absolute(out)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.42, 0.45, 0.48)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.84, 0.9); e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 150, 0); sun.light_color = Color(1, 0.95, 0.86); sun.light_energy = 1.6; add_child(sun)
	var wall := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); wall.mesh = pm
	wall.rotation_degrees = Vector3(90, 0, 0); wall.position = Vector3(0, 0, -6); add_child(wall)
	wall.material_override = Game.mat("Concrete035", 6.0) if Game.has_method("mat") else null
	cam = Camera3D.new(); cam.fov = fov; add_child(cam); cam.current = true
	vm = ViewModel.new(); cam.add_child(vm)
	vm.set_process(false)
	await _steps(10)
	for t in todo:
		var p := t.split(":")
		if t.begins_with("bolt"):                                # bolt[:<gun>]: throwing one, a strip
			await _hold(p[1] if p.size() > 1 else "ak")
			await _strip("bolt", func() -> void: vm.toss(), 1.3)
			continue
		await _hold(p[0])
		if p.size() > 1 and p[1].begins_with("blade="):        # knife:blade=x;y;z, to find the hand's axes
			var v := p[1].substr(6).split(";")
			vm.set("blade_test", Vector3(float(v[0]), float(v[1]), float(v[2])))
			vm.blade = Vector3(float(v[0]), float(v[1]), float(v[2]))
			await _steps(3)
			await _snap("blade_" + p[1].substr(6))
		elif p.size() > 1 and p[1] == "relaxed":               # <gun>:relaxed, carried low on friendly ground
			vm.set("relaxed", true)
			await _steps(90)
			await _snap(p[0] + "_relaxed")
			vm.set("relaxed", false)
			await _steps(90)
		elif p.size() > 1 and p[1] == "aim":                   # <gun>:aim, down the sights, a red cross on the screen's centre
			vm.aim = true
			await _steps(90)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var c := img.get_size() / 2
			for d in range(-40, 41):
				if absi(d) > 6:
					img.set_pixel(c.x + d, c.y, Color.RED)
					img.set_pixel(c.x, c.y + d, Color.RED)
			img.save_jpg(out.path_join(p[0] + "_aim.jpg"), 0.92)
			vm.aim = false
			await _steps(60)
		elif p.size() > 1 and p[1] == "reload":                # <gun>:reload, a strip through the reload
			await _reload(p[0])
		elif p.size() > 1:
			await _move(p[1])
		else:
			await _snap(p[0])
	get_tree().quit()

var _loading := false
var _load_time := 1.0

func _steps(n: int) -> void:
	for i in n:
		vm.animate(DT, 0.0, true, _loading, _load_time, false)
		vm._process(DT)
		await get_tree().process_frame

func _hold(w: String) -> void:
	if vm.weapon != w:
		vm.swap(w)
		await _steps(70)

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), 0.9)

## Eight frames through a knife move, side by side in one picture.
func _move(m: String) -> void:
	var length := 0.6
	if vm.has_method("knife_move"):
		length = vm.knife_move(m)
	else:
		vm.slash(m in ["thrust", "gut", "hammer", "deep"])
		length = 0.6 if m in ["thrust", "gut", "hammer", "deep"] else 0.4
	var n := 8
	var frames: Array[Image] = []
	var steps := int(ceil(length / DT))
	var every := maxf(1.0, float(steps) / float(n - 1))
	var next := 0.0
	for i in steps + 2:
		if float(i) >= next and frames.size() < n:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(img.get_width() / 2, img.get_height() / 2)
			frames.append(img)
			next += every
		await _steps(1)
	var w := frames[0].get_width(); var h := frames[0].get_height()
	var sheet := Image.create(w * 4, h * 2, false, frames[0].get_format())
	for i in frames.size():
		sheet.blit_rect(frames[i], Rect2i(0, 0, w, h), Vector2i((i % 4) * w, (i / 4) * h))
	sheet.save_jpg(out.path_join("knife_" + m + ".jpg"), 0.88)

## Eight frames through a reload, side by side.
func _reload(g: String) -> void:
	_load_time = float(Guns.of(g).get("time", 2.0))
	print("[hands] separate magazines: ", vm.get("_mags").keys() if vm.get("_mags") != null else [])
	_loading = true
	var n := 8
	var frames: Array[Image] = []
	var steps := int(_load_time / DT)
	for i in steps:
		if i % (steps / n) == 0 and frames.size() < n:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(img.get_width() / 2, img.get_height() / 2)
			frames.append(img)
		await _steps(1)
	_loading = false
	var w := frames[0].get_width(); var h := frames[0].get_height()
	var sheet := Image.create(w * 4, h * 2, false, frames[0].get_format())
	for i in frames.size():
		sheet.blit_rect(frames[i], Rect2i(0, 0, w, h), Vector2i((i % 4) * w, (i / 4) * h))
	sheet.save_jpg(out.path_join("reload_" + g + ".jpg"), 0.88)

## Eight frames over `length` seconds after `start`, side by side.
func _strip(name: String, start: Callable, length: float) -> void:
	start.call()
	var n := 8
	var frames: Array[Image] = []
	var steps := int(length / DT)
	for i in steps:
		if i % (steps / n) == 0 and frames.size() < n:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(img.get_width() / 2, img.get_height() / 2)
			frames.append(img)
		await _steps(1)
	var w := frames[0].get_width(); var h := frames[0].get_height()
	var sheet := Image.create(w * 4, h * 2, false, frames[0].get_format())
	for i in frames.size():
		sheet.blit_rect(frames[i], Rect2i(0, 0, w, h), Vector2i((i % 4) * w, (i / 4) * h))
	sheet.save_jpg(out.path_join(name + ".jpg"), 0.88)
