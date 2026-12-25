extends Node
## The places out past the district (outlands.gd builds them, world.sites lists what moves):
## the mutants that keep each place, the things that lie there only once, the papers you can
## read, and their own anomalies and artifacts. Made by main.gd as a feature node.

const WAKE := 75.0              # m: closer than this, a place's keepers are there
const SLEEP := 150.0            # m: farther than this, the ones still alive go (they come back)
const BACK_AFTER := 3           # days before a cleared place has keepers again
const CrateScript := preload("res://scripts/crate.gd")

var main: Node
var taken: Array = []           # caches emptied and artifacts picked up: never again
var read: Array = []            # papers read
var cleared := {}               # place -> the day its keepers were all killed
var left := {}                  # cache -> what you had no room for
var _keepers := {}              # place -> [monsters]
var _t := 0.0
var _paper: CanvasLayer
var _paper_open := false
var seen: Array = []            # the places you have been to: their names show on the PDA
const NAMES := {"out_camp": "PIONEER CAMP", "out_train": "TRAIN WRECK", "out_church": "CHURCH", "out_collector": "PUMP HOUSE"}

## A box, a safe or a bag with fixed contents; when it is empty it stays empty.
class Cache extends "res://scripts/crate.gd":
	var key := ""
	var sites: Node
	func interact(p) -> void:
		super.interact(p)
		sites.left[key] = contents
		if contents.is_empty() and not sites.taken.has(key):
			sites.taken.append(key)

## A paper lying somewhere: E reads it.
class Paper extends StaticBody3D:
	var key := ""
	var title := ""
	var text := ""
	var sites: Node
	func prompt() -> String:
		return tr("Read: %s") % tr(title)
	func interact(_p) -> void:
		sites.show_paper(self)

func _sites() -> Dictionary:
	return main.world.get("sites") if main.world.get("sites") != null else {}

# ------------------------------------------------------------ the world
func ready_world() -> void:
	var s := _sites()
	var am = main.features.get("Anomalies")
	for a in s.get("anoms", []):
		var an := Anomaly.make(a["kind"], a["pos"], a["label"])
		an.lens = float(a.get("lens", 1.0))
		if a.has("look"):
			an.set_meta("look", a["look"])          # (read when it builds itself, on entering the tree)
		if am:
			am._add(an)
		else:
			add_child(an)
		if a.has("dress"):
			an.dress_grass()
	for c in s.get("caches", []):
		_cache(c)
	for n in s.get("notes", []):
		_note(n)
	for a in s.get("arts", []):
		_art(a)
	Game.killed.connect(func(m: Node3D, _by: bool) -> void: m.set_meta("site_dead", true))
	Game.dawn.connect(_stay)

## At dawn every mutant runs off (main.gd); the keepers of these places stay where they live.
func _stay() -> void:
	for g in _sites().get("guards", []):
		for m in _keepers.get(g["id"], []):
			if is_instance_valid(m) and not m.get("dead"):
				m.fleeing = false
				if m.has_method("guard"):
					m.guard(m.get_meta("home", g["pos"]), float(g.get("r", 18.0)))

func _cache(c: Dictionary) -> void:
	if taken.has(c["id"]):
		return
	var cr := Cache.new()
	cr.key = c["id"]
	cr.sites = self
	cr.what = c.get("what", "stash")
	cr.where = c.get("where", "")
	cr.collision_layer = Game.LAYER_WORLD
	cr.set_meta("fixed", true)
	add_child(cr)
	cr.global_position = c["pos"]
	cr.rotation.y = deg_to_rad(float(c.get("yaw", 0.0)))
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = c.get("size", Vector3(0.9, 0.6, 0.6))
	cs.shape = sh
	cs.position.y = sh.size.y * 0.5
	cr.add_child(cs)
	cr.contents = (c["contents"] as Array).duplicate(true)

func _note(n: Dictionary) -> void:
	var p := Paper.new()
	p.key = n["id"]
	p.title = n["title"]
	p.text = n["text"]
	p.sites = self
	p.collision_layer = Game.LAYER_BODY
	p.collision_mask = 0
	add_child(p)
	p.global_position = n["pos"]
	p.rotation.y = randf() * TAU
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.45, 0.25, 0.4)
	cs.shape = sh
	cs.position.y = 0.1
	p.add_child(cs)
	var model: String = n.get("model", "journal")
	var it := Kit.item(model, {"size": float(n.get("size", 0.26)), "axis": "x", "dirt": 0.6, "moss": 0.0})
	if it["ok"]:
		for part in it["parts"]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.transform = part[1]
			p.add_child(mi)
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.21, 0.01, 0.3)
		mi.mesh = bm
		mi.material_override = Game.flat(Color(0.78, 0.74, 0.62), 0.9)
		p.add_child(mi)

func _art(a: Dictionary) -> void:
	if taken.has(a["id"]):
		return
	var am = main.features.get("Anomalies")
	if am == null:
		return
	var art = am._put_art(0, a["art"], a["pos"])
	am.arts.erase(art)                   # (not one of the fields': it is saved here, once)
	art.mgr = self
	art.set_meta("key", a["id"])
	art.set_meta("where", a.get("where", ""))

## (Art.interact calls this: the artifacts of these places are taken once)
func take(art) -> void:
	if not is_instance_valid(art):
		return
	var t := Items.title("art:" + art.id)
	if Bag.room("art:" + art.id, 1) <= 0:
		Game.notify.emit("Too heavy. Leave something.")
		return
	Items.give("art:" + art.id)
	Game.tally("arts")
	Sfx.at("get_item", art.global_position, -2.0, 6.0)
	Sfx.quiet_notify(tr("Found: %s") % tr(t))
	Game.log_event("Newbie took a %s from %s." % [t, art.get_meta("where", "the outlands")])
	taken.append(art.get_meta("key"))
	art.queue_free()

# ------------------------------------------------------------ the keepers
func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or main.player == null:
		return
	_t = 1.0
	var me: Vector3 = main.player.global_position
	for id in NAMES:
		if not seen.has(id) and Game.places.has(id):
			var p: Vector3 = Game.places["out_pump" if id == "out_collector" else id]["pos"]
			if Vector2(me.x - p.x, me.z - p.z).length() < float(Game.places[id]["r"]) + 12.0:
				seen.append(id)
				Game.notify.emit(tr("New place on the map: %s") % tr(NAMES[id]).capitalize())
	for g in _sites().get("guards", []):
		var id: String = g["id"]
		var d := Vector2(me.x - g["pos"].x, me.z - g["pos"].z).length()
		var list: Array = _keepers.get(id, []).filter(func(m): return is_instance_valid(m) and not m.get("dead") and not m.has_meta("site_dead"))
		if _keepers.has(id) and list.is_empty() and not _keepers[id].is_empty():
			var killed: bool = _keepers[id].all(func(m): return not is_instance_valid(m) or m.get("dead") or m.has_meta("site_dead"))
			if killed:
				cleared[id] = Game.day                # all of them dead: the place is quiet for a while
				Game.log_event("Newbie cleared %s." % g["label"])
			_keepers[id] = []
		elif _keepers.has(id):
			_keepers[id] = list
		if d < WAKE and _keepers.get(id, []).is_empty() and _ready_again(g):
			_wake(g)
		elif d > SLEEP and not _keepers.get(id, []).is_empty():
			for m in _keepers[id]:
				Game.monsters.erase(m)
				m.queue_free()
			_keepers.erase(id)

func _ready_again(g: Dictionary) -> bool:
	if not cleared.has(g["id"]):
		return true
	if g.get("once", false):
		return false
	return Game.day - int(cleared[g["id"]]) >= BACK_AFTER

func _wake(g: Dictionary) -> void:
	var list: Array = []
	var spots: Array = g.get("spots", [g["pos"]])
	var i := 0
	for e in g["mobs"]:
		for k in int(e[1]):
			var at: Vector3 = spots[i % spots.size()]
			i += 1
			var m = main._spawn_monster(str(e[0]), at + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)))
			if m.has_method("guard"):
				m.guard(at, float(g.get("r", 18.0)))
			m.set_meta("home", at)
			list.append(m)
	_keepers[g["id"]] = list

## For the PDA map: where each place is, and its name once you have been there ("?" before).
func map_marks() -> Array:
	var out := []
	for id in NAMES:
		if Game.places.has(id):
			out.append({"pos": Game.places["out_pump" if id == "out_collector" else id]["pos"], "title": tr(NAMES[id]) if seen.has(id) else "?", "seen": seen.has(id)})
	return out

# ------------------------------------------------------------ papers
func show_paper(p: Paper) -> void:
	if _paper_open or main.player == null:
		return
	if not read.has(p.key):
		read.append(p.key)
		Game.log_event("Newbie read %s." % p.title)
	Sfx.play("cloth_2", -12.0)
	_paper_open = true
	main.player.frozen = true
	_paper = CanvasLayer.new()
	_paper.layer = 40
	add_child(_paper)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper.add_child(dim)
	var sheet := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.80, 0.76, 0.64)
	st.border_color = Color(0.45, 0.38, 0.28)
	st.set_border_width_all(1)
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 18
	st.set_content_margin_all(34)
	sheet.add_theme_stylebox_override("panel", st)
	sheet.set_anchors_preset(Control.PRESET_CENTER)
	sheet.custom_minimum_size = Vector2(620, 0)
	sheet.rotation_degrees = randf_range(-1.2, 1.2)
	_paper.add_child(sheet)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	sheet.add_child(box)
	var hand: Font = load("res://assets/fonts/MarckScript-Regular.ttf")
	var type: Font = load("res://assets/fonts/SpecialElite-Regular.ttf")
	var typed: bool = p.text.begins_with("#")         # "#" first: typed, not handwritten
	var head := Label.new()
	head.text = tr(p.title)
	head.add_theme_font_override("font", type)
	head.add_theme_font_size_override("font_size", 22)
	head.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12))
	box.add_child(head)
	var body := Label.new()
	body.text = tr(p.text).trim_prefix("#").strip_edges()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(560, 0)
	body.add_theme_font_override("font", type if typed else hand)
	body.add_theme_font_size_override("font_size", 19 if typed else 25)
	body.add_theme_color_override("font_color", Color(0.12, 0.10, 0.16) if typed else Color(0.10, 0.12, 0.30))
	body.add_theme_constant_override("line_spacing", 2)
	box.add_child(body)
	var hint := Label.new()
	hint.text = tr("E or Esc: put it down")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.35, 0.3, 0.24))
	box.add_child(hint)
	await get_tree().process_frame
	sheet.position = (sheet.get_viewport_rect().size - sheet.size) * 0.5

func _input(e: InputEvent) -> void:
	if not _paper_open:
		return
	if e.is_action_pressed("interact") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_paper()

func _close_paper() -> void:
	_paper_open = false
	if _paper:
		_paper.queue_free()
		_paper = null
	if main.player:
		main.player.frozen = false

func is_reading() -> bool:
	return _paper_open

# ------------------------------------------------------------ saving
func save_state() -> Dictionary:
	return {"taken": taken, "read": read, "cleared": cleared, "seen": seen, "left": left}

func load_state(d: Dictionary) -> void:
	taken = d.get("taken", [])
	read = d.get("read", [])
	cleared = d.get("cleared", {})
	seen = d.get("seen", [])
	left = d.get("left", {})
	for n in get_children():           # what was taken in the save is not lying about any more
		if (n is Cache and taken.has(n.key)):
			n.queue_free()
		elif n is Cache and left.has(n.key):
			n.contents = left[n.key]
	var am = main.features.get("Anomalies")
	if am:
		for a in am.get_children():
			if a.has_meta("key") and taken.has(a.get_meta("key")):
				a.queue_free()

# ------------------------------------------------------------ test
func selftest() -> void:
	var t0 := Time.get_ticks_msec()
	while not main.nav_ready:
		await get_tree().process_frame
	print("[test] navmesh ready %d ms after the test began: %d polygons" % [Time.get_ticks_msec() - t0, main.world.nav_polygons()])
	var s := _sites()
	print("[test] sites: %d keepers, %d caches, %d papers, %d artifacts, %d anomalies" % [s.get("guards", []).size(), s.get("caches", []).size(), s.get("notes", []).size(), s.get("arts", []).size(), s.get("anoms", []).size()])
	for line in main.world.check_places():
		if line.begins_with("out_"):
			print("[test] ", line)
	for g in s.get("guards", []):
		main.player.global_position = g["pos"] + Vector3(0, 1, 0)
		_t = 0.0
		await get_tree().physics_frame
		_process(0.0)
		print("[test] %s: woke %d" % [g["id"], _keepers.get(g["id"], []).size()])
		for m in _keepers.get(g["id"], []):
			m.queue_free()
			Game.monsters.erase(m)
		_keepers.erase(g["id"])
	for c in get_children():
		if c is Cache:
			print("[test] cache %s at %s: %s" % [c.key, c.global_position.snapped(Vector3.ONE * 0.1), c.contents])
