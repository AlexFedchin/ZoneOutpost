extends Node3D
## The story's missions on the HUD, the name tags and the PDA, without the city: stand-in
## stalkers, the real jobs.gd and story.gd, a made-up map.
##   python dev/hidden.py engine:res://dev/missions.tscn --out=<folder> [--state=lab_wait]
## or on Linux: xvfb-run engine/Godot_*linux* --audio-driver Dummy --path game res://dev/missions.tscn -- --out=<folder>
## Shots: hud.jpg (the corner and a name tag), pda_missions.jpg, pda_map*.jpg, pda_<tab>.jpg,
## and lap_<page>.jpg (the main menu's pages drawn on the same PDA).

class Stub extends Node3D:
	var weapon := "ak"
	var frozen := false
	var dead := false
	var reloading := 0.0
	var health := 80.0
	var healing := false
	var eating := 0.0
	var skinning := false
	var safe := 0
	var shelter := 0
	var hurt_flash := 0.0
	var rad_rate := 0.0
	var cam: Camera3D
	var gun := {"ads": 0.0}
	func hurting() -> float: return 0.0
	func g() -> Dictionary: return {}
	func error() -> float: return 0.01
	func rounds() -> int: return 24
	func rounds_max() -> int: return 30
	func spare() -> int: return 90
	func lowered() -> bool: return false

class Who extends Node3D:
	var voice_id := ""
	var npc_name := ""
	var role := ""
	var alive := true
	var downed := false
	var talking := false
	var asked := {}
	func prompt() -> String: return ""        # (a real stalker is a CharacterBody3D: the HUD shows no prompt for one)

var out := ""
var state := "heli"
var features := {}
var started := true
var game_over := false
var world: Node = null
var hud: CanvasLayer
var menu: CanvasLayer
var _pl: Stub
var _look: Who

class FakeWorld extends Node:
	var footprints: Array = []

func _npc(n: String):
	for x in Game.npcs:
		if x.npc_name == n:
			return x
	return null

func _spawn_monster(_kind: String, _at: Vector3) -> Node3D:
	var m := Node3D.new()
	add_child(m)
	return m

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--state="): state = a.substr(8)
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1920, 1080)
	Game.test_mode = true
	Game.day = 3
	Game.minutes = 14.0 * 60.0
	_scene()
	# the stalkers
	var spots := {"belov": [-6, -3], "vera": [0, -4], "kuzmich": [5, 2], "grisha": [-3, 6], "tolik": [8, -10]}
	var names := {"belov": "Major Belov", "vera": "Vera", "kuzmich": "Kuzmich", "grisha": "Grisha 'Lantern'", "tolik": "Tolik 'Mute'"}
	var roles := {"belov": "Commander", "vera": "Medic", "kuzmich": "Trader", "grisha": "Technician", "tolik": "Gunner"}
	Game.npcs.clear()
	for vid in spots:
		var w := Who.new()
		w.voice_id = vid
		w.npc_name = names[vid]
		w.role = roles[vid]
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.3
		cm.height = 1.8
		mi.mesh = cm
		mi.position.y = 0.9
		mi.material_override = Game.flat(Color(0.25, 0.27, 0.22), 0.9, 0.0)
		w.add_child(mi)
		add_child(w)
		w.global_position = Vector3(spots[vid][0], 0, spots[vid][1])
		Game.npcs.append(w)
	_look = _npc("Vera")
	# you
	_pl = Stub.new()
	add_child(_pl)
	_pl.global_position = Vector3(0, 0, 0)
	_pl.cam = Camera3D.new()
	_pl.cam.position = Vector3(0, 1.65, 0)
	_pl.cam.fov = 75.0
	_pl.add_child(_pl.cam)
	_pl.cam.current = true
	_pl.cam.look_at(_look.global_position + Vector3(0.4, 1.5, 0))
	Game.player = _pl
	# the features, as main.gd makes them
	for n in ["jobs", "story"]:
		var f: Node = load("res://scripts/%s.gd" % n).new()
		f.name = n.capitalize()
		f.set("main", self)
		add_child(f)
		features[f.name] = f
	var jobs: Node = features["Jobs"]
	jobs._fake_places()
	Game.places["radio"]["pos"] = Vector3(4, 0, 6)
	hud = load("res://scripts/hud.gd").new()
	add_child(hud)
	var hands := Hands.new()
	add_child(hands)
	hands.amber = _amber()
	hud.hands = hands
	menu = load("res://scripts/menu.gd").new()
	add_child(menu)
	menu.hands = hands
	for f in features.values():
		f.ready_world()
	await _frames(3)
	_story(jobs, features["Story"])
	var tt: Array = features["Story"].talk_targets() if features["Story"].has_method("talk_targets") else []
	if not tt.is_empty():                  # look at someone a mission wants
		_look = features["Jobs"]._npc(tt[0])
		_pl.cam.look_at(_look.global_position + Vector3(0.4, 1.5, 0))
	await _frames(40)
	await _snap("hud")
	for p in ["missions", "map"]:
		menu.show_page(p)
		await _frames(50)
		await _snap("pda_" + p)
	for m in hands.pda.root.find_children("*", "", true, false):     # zoomed in on you, then moved east
		if m is Hands.MapPage:
			m.on_me()
			m.zoom_by(3.0)
			await _frames(10)
			await _snap("pda_map_zoom")
			m.pan(Vector2(-200, 60))
			await _frames(10)
			await _snap("pda_map_pan")
			m.show_all()
	for p in ["me", "log", "system", "settings", "controls"]:
		menu.show_page(p)
		await _frames(30)
		await _snap("pda_" + p)
	for p in ["main", "confirm", "settings", "controls"]:      # the main menu's pages, on the same PDA
		hands.pda.clear()
		menu._lap(hands.pda.root, p)
		await _frames(30)
		await _snap("lap_" + p)
	get_tree().quit()

## Where the story stands in the pictures.
func _story(jobs: Node, story: Node) -> void:
	jobs.offers.clear()
	jobs.active.clear()
	Game.story = {"chapter": 0, "met_belov": true, "radio_offered": true}
	match state:
		"arrival":
			Game.day = 1
			Game.story = {"chapter": 0}
		"radio":
			story._offer("radio")
			jobs.accept(jobs._offer_for("belov"))
			Items.give("scrap copper", 1)
		"lab_wait":
			Game.story = {"chapter": 2, "radio_fixed": true, "radio_played": true, "met_belov": true, "radio_offered": true, "lab_wait": Game.day}
		"dampener":
			Game.story = {"chapter": 3, "radio_fixed": true, "radio_played": true, "suit_for_sale": true, "met_belov": true, "radio_offered": true}
			story._offer("dampener")
			jobs.accept(jobs._offer_for("grisha"))
			Items.give("art:thorns", 1)
		_:                                  # the evening after the radio: Vera's and Tolik's jobs
			Game.story = {"chapter": 1, "radio_fixed": true, "radio_played": true, "met_belov": true, "radio_offered": true}
			story._offer("heli")
			story._offer("bolts")
			jobs.accept(jobs._offer_for("vera"))
	if story.has_method("_refresh"):
		story._refresh()
	# and one ordinary job, from Kuzmich
	var j: Dictionary = jobs._b_fetch("kuzmich")
	jobs.add_offer(j, false)
	jobs.accept(j)
	if state != "radio" and state != "dampener":
		for a in jobs.active:
			if a.get("story", false):
				jobs.tracked = str(a["id"])

func _process(delta: float) -> void:
	if hud and _pl and menu and not menu.is_open():
		hud.update(_pl, {"focus": _look, "who": _look, "tint": 0.0, "warn": ""})

func _scene() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.46, 0.48, 0.47)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.8)
	e.ambient_light_energy = 0.6
	e.fog_enabled = true
	e.fog_light_color = Color(0.5, 0.52, 0.5)
	e.fog_density = 0.02
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 140, 0)
	sun.light_energy = 1.2
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	g.mesh = pm
	g.material_override = Game.flat(Color(0.28, 0.27, 0.23), 1.0, 0.0)
	add_child(g)
	var fw := FakeWorld.new()
	for b in [[Vector3(-20, 0, -25), Vector2(14, 5), 0.0], [Vector3(25, 0, -18), Vector2(5, 16), 0.2], [Vector3(-30, 0, 20), Vector2(10, 6), -0.4], [Vector3(18, 0, 30), Vector2(12, 5), 0.0]]:
		fw.footprints.append(b)
	add_child(fw)
	world = fw

## A made-up plan of the district for the minimap.
func _amber() -> Texture2D:
	var n := 256
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	img.fill(Color(0.05, 0.03, 0.01))
	for i in 60:
		var r := Rect2i(randi() % n, randi() % n, 4 + randi() % 14, 4 + randi() % 14)
		img.fill_rect(r, Color(0.16, 0.10, 0.03))
	img.fill_rect(Rect2i(0, n / 2 - 2, n, 4), Color(0.12, 0.08, 0.03))
	img.fill_rect(Rect2i(n / 2 - 2, 0, 4, n), Color(0.12, 0.08, 0.03))
	return ImageTexture.create_from_image(img)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(n + ".jpg"), 0.92)
	print("[missions] ", n)
