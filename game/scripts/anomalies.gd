extends Node
## The anomaly fields of the district, the artifacts that grow in them, and the detector
## (docs/campaign.md, stream A). Made by main.gd as a feature node.

signal anomaly_triggered(a: Anomaly, by: Node)     # something set one off (a Bolt: it was thrown)

const WorldScript := preload("res://scripts/world.gd")
const ANCHORS := [Vector2(-80, -70), Vector2(30, -100), Vector2(88, -60), Vector2(-90, 75), Vector2(20, 122), Vector2(92, 82)]
const NAMES := ["the burnt playground", "the rusted tank yard", "the sunken orchard", "the collapsed greenhouses", "the old quarry", "the dead pond"]
const KINDS := ["burner", "vortex", "electro", "acid"]
const ART_IDS := ["thorns", "cyan", "brain", "crystal"]
const GLOW := {"thorns": Color(0.9, 0.6, 0.2), "cyan": Color(0.3, 0.8, 1.0), "brain": Color(1.0, 0.5, 0.6), "crystal": Color(1.0, 0.45, 0.1)}
const SHOW := 90.0               # farther than this an anomaly is not drawn
const BEEP_RANGE := 8.0
const CLICK_RANGE := 15.0

var main: Node
var anomalies: Array[Anomaly] = []
var fields: Array = []           # [{"n", "label", "pos": Vector3, "r", "list": Array[Anomaly]}]
var arts: Array = []             # the Art nodes lying about
var _torch_energy := 1.0
var _scan := 0.0
var _beep := 0.0
var _click := 0.0
var _anom_d := 99.0              # metres to the nearest anomaly's edge
var _art_d := 99.0

## An artifact lying on the ground: look at it and press E.
class Art extends StaticBody3D:
	var id := ""
	var field := 0
	var mgr: Node
	var pivot: Node3D
	var _t := randf() * TAU
	func prompt() -> String:
		return tr("Take the %s") % Items.title("art:" + id)
	func interact(_p) -> void:
		mgr.take(self)
	func _process(delta: float) -> void:
		_t += delta
		pivot.position.y = 0.45 + sin(_t * 1.6) * 0.04
		pivot.rotation.y += delta * 0.6

# ------------------------------------------------------------ the world
func ready_world() -> void:
	_torch_energy = main.player.flashlight.light_energy
	_build_fields()
	_extras()
	for a in anomalies:
		a.dress_grass()
	if arts.is_empty():                  # day 1: a couple lie about already
		if main.expedition:
			for i in mini(2, fields.size()):
				_grow(i)
		else:
			_grow(0)
			_grow(2)
	Game.emission_ended.connect(_on_emission_end)

func _ground() -> Ground:
	Anomaly.ground = main.world.ground
	return main.world.ground

## Open ground: no street, building or yard, and a good way from the camp.
func _open(p: Vector2, margin: float) -> bool:
	if absf(p.x) > 132.0 or absf(p.y) > 132.0:
		return false
	if p.distance_to(Vector2(Game.camp.x, Game.camp.z)) < 40.0 + margin:
		return false
	if WorldScript.YARD.grow(margin + 4.0).has_point(p):
		return false
	for s in main.world.streets:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < float(s[2]) * 0.5 + margin + 2.0:
			return false
	for f in main.world.footprints:
		var c: Vector3 = f[0]
		var half: Vector2 = f[1]
		var l := Basis(Vector3.UP, float(f[2])).inverse() * Vector3(p.x - c.x, 0, p.y - c.z)
		if absf(l.x) < half.x + margin + 1.5 and absf(l.z) < half.y + margin + 1.5:
			return false
	if _ground().kind(p.x, p.y) in ["building", "road", "pave"]:
		return false
	for k in Game.places:
		if str(k) in ["heli", "lab"] and p.distance_to(Vector2(Game.places[k]["pos"].x, Game.places[k]["pos"].z)) < 20.0:
			return false
	return true

func _build_fields() -> void:
	if main.expedition:
		_build_trip_fields()
		return
	for i in ANCHORS.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = 4100 + i * 31
		var spots := _find(i, rng)
		var f := {"n": i, "label": NAMES[i], "pos": Vector3.ZERO, "r": 10.0, "list": []}
		var mid := Vector2.ZERO
		for s in spots:
			mid += s[0]
		mid /= maxf(1.0, spots.size())
		var reach := 6.0
		for s in spots:
			var a := Anomaly.make(s[1], _ground().on(Vector3(s[0].x, 0, s[0].y)), NAMES[i])
			add_child(a)
			a.triggered.connect(func(by: Node) -> void: anomaly_triggered.emit(a, by))
			anomalies.append(a)
			f["list"].append(a)
			reach = maxf(reach, mid.distance_to(s[0]) + a.r)
		f["pos"] = _ground().on(Vector3(mid.x, 0, mid.y))
		f["r"] = reach + 2.0
		fields.append(f)
		Game.places["field_%d" % i] = {"pos": f["pos"], "label": NAMES[i], "r": f["r"]}

## The trip to the plant: the fields expedition.gd lists ({"pos", "label", "kinds", "r"}).
func _build_trip_fields() -> void:
	var defs: Array = main.world.trip_fields()
	for i in defs.size():
		var d: Dictionary = defs[i]
		var rng := RandomNumberGenerator.new()
		rng.seed = 7100 + i * 31
		var c := Vector2(d["pos"].x, d["pos"].z)
		var spots := []
		for k in d["kinds"]:
			var rr: float = Anomaly.RADIUS[k]
			for t in 80:
				var q := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, maxf(0.0, float(d["r"]) - rr))
				var clear := true
				for s in spots:
					if q.distance_to(s[0]) < rr + float(Anomaly.RADIUS[s[1]]) + 1.5:
						clear = false
				if clear:
					spots.append([q, k])
					break
		var f := {"n": i, "label": d["label"], "pos": d["pos"], "r": float(d["r"]) + 2.0, "list": []}
		for s in spots:
			var a := Anomaly.make(s[1], _ground().on(Vector3(s[0].x, 0, s[0].y)), d["label"])
			add_child(a)
			a.triggered.connect(func(by: Node) -> void: anomaly_triggered.emit(a, by))
			anomalies.append(a)
			f["list"].append(a)
		fields.append(f)
		Game.places["field_%d" % i] = {"pos": f["pos"], "label": d["label"], "r": f["r"]}

## Spots for one field: [[Vector2, kind], ...], three to six of them, the same every run.
func _find(i: int, rng: RandomNumberGenerator) -> Array:
	var best := []
	for attempt in 80:
		var c: Vector2 = ANCHORS[i] + Vector2(rng.randf_range(-24, 24), rng.randf_range(-24, 24))
		if not _open(c, 2.0):
			continue
		var want := rng.randi_range(3, 6)
		var spots := []
		for t in 120:
			if spots.size() >= want:
				break
			var q := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 11.0)
			var k: String = KINDS[(i + spots.size()) % KINDS.size()]
			var rr: float = Anomaly.RADIUS[k]
			if not _open(q, rr + 1.0):
				continue
			var clear := true
			for s in spots:
				if q.distance_to(s[0]) < rr + float(Anomaly.RADIUS[s[1]]) + 1.5:
					clear = false
			if clear:
				spots.append([q, k])
		if spots.size() >= 3:
			return spots
		if spots.size() > best.size():
			best = spots
	return best

## The burners by the helicopter, and the electro in the lab corridor (if those places exist).
func _extras() -> void:
	if Game.places.has("heli"):
		var at: Vector3 = Game.places["heli"]["pos"]
		for a in [0.7, 3.9]:
			var d := 8.0 + 1.0 * sin(a * 3.0)
			_add(Anomaly.make("burner", _ground().on(at + Vector3(cos(a), 0, sin(a)) * d), "the crash site"))
	if Game.places.has("lab_corridor"):
		_add(Anomaly.make("electro", Game.places["lab_corridor"]["pos"], "the lab corridor"))

func _add(a: Anomaly) -> void:
	add_child(a)
	a.triggered.connect(func(by: Node) -> void: anomaly_triggered.emit(a, by))
	anomalies.append(a)

## The field that covers this spot, or -1.
func field_at(pos: Vector3) -> int:
	for f in fields:
		if Vector2(pos.x - f["pos"].x, pos.z - f["pos"].z).length() < float(f["r"]):
			return int(f["n"])
	return -1

# ------------------------------------------------------------ artifacts
func _on_emission_end() -> void:
	for f in fields:
		if _count(int(f["n"])) < 2 and randf() < 0.5:       # (about three a day: they pay well)
			_grow(int(f["n"]))

func _count(field: int) -> int:
	var n := 0
	for a in arts:
		if a.field == field:
			n += 1
	return n

## A new artifact in field `n`, in or beside one of its anomalies.
func _grow(n: int, id := "", at := Vector3.INF) -> Art:
	var f: Dictionary = fields[n]
	if at == Vector3.INF:
		if f["list"].is_empty():
			return null
		var a: Anomaly = f["list"].pick_random()
		var ang := randf() * TAU
		var o := Vector3(cos(ang), 0, sin(ang))
		at = _ground().on(a.global_position + o * randf_range(0.0, a.r * 0.6))
	if id == "":
		id = ART_IDS.pick_random()
	return _put_art(n, id, at)

func _put_art(n: int, id: String, at: Vector3) -> Art:
	var a := Art.new()
	a.id = id
	a.field = n
	a.mgr = self
	a.collision_layer = Game.LAYER_BODY
	a.collision_mask = 0
	add_child(a)
	a.global_position = at
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.4
	cs.shape = sh
	cs.position.y = 0.45
	a.add_child(cs)
	a.pivot = Node3D.new()
	a.pivot.position.y = 0.45
	a.add_child(a.pivot)
	var m := Game.load_glb("res://assets/m/art_%s.glb" % id)
	var col: Color = GLOW[id]
	if m == null:
		var sm := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.09
		sp.height = 0.18
		sm.mesh = sp
		m = sm
	a.pivot.add_child(m)
	var box := Game.local_aabb(m)
	var k := 0.28 / maxf(0.01, maxf(box.size.x, maxf(box.size.y, box.size.z)))
	m.scale = Vector3.ONE * k
	m.position = -box.get_center() * k
	for mi in m.find_children("*", "MeshInstance3D", true, false) + ([m] if m is MeshInstance3D else []):
		var mesh := mi as MeshInstance3D
		for s in (mesh.mesh.get_surface_count() if mesh.mesh else 0):
			var src := mesh.get_active_material(s)
			var mat: BaseMaterial3D = (src.duplicate() as BaseMaterial3D) if src is BaseMaterial3D else StandardMaterial3D.new()
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			mat.emission_texture = mat.albedo_texture
			mat.emission_energy_multiplier = 1.2
			mesh.set_surface_override_material(s, mat)
	Sfx.source(a, "art_hum", -12.0, 2.0, Vector3(0, 0.4, 0))
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 1.1
	l.omni_range = 2.5
	l.position.y = 0.45
	a.add_child(l)
	arts.append(a)
	return a

func take(a: Art) -> void:
	if not is_instance_valid(a) or not arts.has(a):
		return
	var t := Items.title("art:" + a.id)
	if Bag.room("art:" + a.id, 1) <= 0:
		Game.notify.emit("Too heavy. Leave something.")
		return
	Items.give("art:" + a.id)
	Game.tally("arts")
	Sfx.at("get_item", a.global_position, -2.0, 6.0)
	Sfx.quiet_notify(tr("Found: %s") % t)
	Game.log_event("Newbie took a %s out of %s." % [t, NAMES[a.field]])
	var hands = get_tree().current_scene.get("hands")
	if hands and a.pivot.get_child_count() > 0:
		hands.show_art(a.pivot.get_child(0), GLOW[a.id])
	arts.erase(a)
	a.queue_free()

# ------------------------------------------------------------ the detector
func _process(delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.dead:
		return
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.2
		_look(p.global_position)
	_beep -= delta
	if _anom_d < BEEP_RANGE and _beep <= 0.0:
		_beep = lerpf(0.1, 1.1, _anom_d / BEEP_RANGE)
		Sfx.ui("pda_beep", -22.0, 0.02)
	_click -= delta
	if _art_d < CLICK_RANGE and _click <= 0.0:
		_click = lerpf(0.15, 1.3, _art_d / CLICK_RANGE)
		Sfx.ui("pda_tick", -17.0, 0.1)
	if main.hud:
		var t := []
		if _anom_d < BEEP_RANGE:
			t.append(tr("ANOMALY  %.0f m") % _anom_d)
		if _art_d < CLICK_RANGE:
			t.append(tr("ARTIFACT  %.0f m") % _art_d)
		main.hud.detector("   ".join(t))

func _look(pos: Vector3) -> void:
	_anom_d = 99.0
	var closest: Anomaly
	var closest_d := 16.0
	for a in anomalies:
		var d := Vector2(pos.x - a.global_position.x, pos.z - a.global_position.z).length()
		a.set_near(d < SHOW + a.r)
		if absf(pos.y - a.global_position.y) < 6.0:
			if d < closest_d:
				closest = a
				closest_d = d
			_anom_d = minf(_anom_d, maxf(0.0, d - a.r))
	var land := _ground()
	if land and land._mat:
		var ripple := Vector3.ZERO
		if closest:
			ripple = Vector3(closest.position.x, closest.position.z, 1.0 - smoothstep(10, 16, closest_d))
		land._mat.set_shader_parameter("ripple", ripple)
	if main.player.flashlight:
		var interference := closest and closest.kind == "electro" and closest_d < closest.r + 4.0
		main.player.flashlight.light_energy = _torch_energy * (0.32 if interference and sin(Time.get_ticks_msec() * 0.035) > 0.5 else 1.0)
	_art_d = 99.0
	for a in arts:
		_art_d = minf(_art_d, pos.distance_to(a.global_position))

# ------------------------------------------------------------ saving
func save_state() -> Dictionary:
	var out := []
	for a in arts:
		out.append({"f": a.field, "id": a.id, "p": [a.global_position.x, a.global_position.y, a.global_position.z]})
	return {"arts": out}

func load_state(d: Dictionary) -> void:
	for a in arts:
		a.queue_free()
	arts.clear()
	for e in d.get("arts", []):
		var n := int(e["f"])
		if n >= 0 and n < fields.size() and ART_IDS.has(str(e["id"])):
			_put_art(n, str(e["id"]), Vector3(float(e["p"][0]), float(e["p"][1]), float(e["p"][2])))

# ------------------------------------------------------------ test
func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func selftest() -> void:
	var p = Game.player
	var kinds := {}
	for a in anomalies:
		kinds[a.kind] = int(kinds.get(a.kind, 0)) + 1
	print("[test] fields: %d, anomalies: %d %s" % [fields.size(), anomalies.size(), kinds])
	for f in fields:
		print("[test]   %s at (%.0f, %.0f), r %.0f: %d anomalies %s, place registered: %s" % [f["label"], f["pos"].x, f["pos"].z, f["r"], f["list"].size(), f["list"].map(func(a: Anomaly) -> String: return a.kind), Game.places.has("field_%d" % f["n"])])
	print("[test] artifacts at the start: %d (fields %s)" % [arts.size(), arts.map(func(a) -> int: return a.field)])
	# a bolt into a burner
	var burner: Anomaly = anomalies.filter(func(a: Anomaly) -> bool: return a.kind == "burner")[0]
	p.global_position = Game.camp
	await _frames(5)
	var bolt := Bolt.new()
	main.add_child(bolt)
	bolt.global_position = burner.global_position + Vector3(0, 1.2, 0)
	await _frames(90)
	print("[test] a bolt dropped into a burner sets it off: %s (fired %d)" % [burner.fired > 0, burner.fired])
	# the player in each kind
	for k in KINDS:
		var a: Anomaly = anomalies.filter(func(x: Anomaly) -> bool: return x.kind == k and x.fired == 0)[0]
		p.health = 100.0
		p.velocity = Vector3.ZERO
		p.global_position = a.global_position + Vector3(a.r * 0.4, 0.15, 0)
		await _frames(120)
		print("[test] the player in a %s: health 100 -> %d (fired %d)" % [k, int(p.health), a.fired])
		p.global_position = Game.camp + Vector3(0, 0.5, 0)
		p.velocity = Vector3.ZERO
		await _frames(30)
	p.health = 100.0
	# artifacts after an emission
	var before := arts.size()
	for i in 3:
		Game.emission_ended.emit()
	var per := fields.map(func(f) -> int: return _count(int(f["n"])))
	print("[test] artifacts: %d at the start, %d after three emissions, per field %s (never above 2: %s)" % [before, arts.size(), per, per.all(func(n) -> bool: return n <= 2)])
	# take one
	var art: Art = arts[0]
	var id := "art:" + art.id
	var had := int(Game.loot.get(id, 0))
	var found := Game.artifacts_found
	art.interact(p)
	await _frames(2)
	print("[test] picked up %s: loot %d -> %d, artifacts_found %d -> %d, left on the ground: %d" % [id, had, int(Game.loot.get(id, 0)), found, Game.artifacts_found, arts.size()])
	# radiation
	Game.rad = 0.0
	Game.places["test_hot"] = {"pos": p.global_position, "label": "test", "r": 6.0, "rad": 4.0}
	await _frames(60)
	var hot := Game.rad
	var rate: float = p.rad_rate
	var worn: String = Game.suit
	Game.suit = "ozk"
	await _frames(2)
	var suited: float = p.rad_rate
	Game.suit = worn
	Game.places.erase("test_hot")
	print("[test] next to a hot place: dose %.1f, %.2f/s (%.2f/s in the suit); carrying %s the dose rises by %.3f/s" % [hot, rate, suited, id, Items.art_rad() * Game.MIN_PER_SEC])
	await _frames(2)
	Game.rad = 70.0
	Game.loot["anti-rad"] = 1
	p.use_antirad()
	print("[test] anti-rad: 70 -> %d, left %d" % [int(Game.rad), int(Game.loot.get("anti-rad", 0))])
	Game.rad = 90.0
	p.health = 100.0
	await _frames(60)
	print("[test] a dose of 90 for a second: health 100 -> %.1f" % p.health)
	Game.rad = 0.0
	p.health = 100.0
	# saving
	var d := save_state()
	var n0 := arts.size()
	var ids0 := arts.map(func(a) -> String: return "%d:%s" % [a.field, a.id])
	load_state(d)
	var ids1 := arts.map(func(a) -> String: return "%d:%s" % [a.field, a.id])
	print("[test] save and load: %d -> %d artifacts, the same: %s" % [n0, arts.size(), ids0 == ids1])
