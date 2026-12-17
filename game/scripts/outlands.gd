
extends RefCounted
## The places out past the district, in the forest the map grew into (HALF 260):
##   the pioneer camp "Izumrudny" (north-west), the derailed army train (east, past the highway),
##   the church on the bog (south, past the power line) and the storm collector (under the forest
##   north of the tower, from a pump house down to a hatch 120 m on).
## plan() runs before the ground is made (tracks, levelled plots), build() after it.
## What moves or is taken (keepers, caches, papers, artifacts, anomalies) goes in `sites`
## for sites.gd, which runs it.

const CAMP := Vector3(-170, 0, -185)            # the assembly square
const RAIL_X := 205.0                           # the railway runs north-south here
const WRECK := Vector3(205, 0, -30)
const CHURCH := Vector3(-150, 0, 214)
const PUMP := Vector3(62, 0, -121)              # the pump house over the collector
const FL := -5.0                                # the collector's floor (the ground over it is levelled to 0)

var w                                           # the World
var sites := {"guards": [], "caches": [], "notes": [], "arts": [], "anoms": []}
var spots: Array = []                           # dirt patches for the ground
var flats: Array = []                           # levelled plots for the ground
var _r := RandomNumberGenerator.new()
var _water: StandardMaterial3D

# ------------------------------------------------------------ before the ground
func plan() -> void:
	_r.seed = 7731
	# the camp: a track north off the western dirt road, a level plot, the barracks
	w._street(Vector2(-150, -52), Vector2(-158, -110), 4.0, "dirt")
	w._street(Vector2(-158, -110), Vector2(-170, -148), 4.0, "dirt")
	w._street(Vector2(-170, -148), Vector2(-170, -165), 4.0, "dirt")           # the avenue, gate to the fountain
	flats.append([CAMP + Vector3(0, 0, 2), Vector2(42, 40), 0.0])
	spots.append([Vector2(CAMP.x, CAMP.z), 15.0])
	w._blocked.append(Rect2(CAMP.x - 45, CAMP.z - 45, 90, 90))
	for b in _barracks():
		w.footprints.append([b[0], Vector2(11.5, 4.6), deg_to_rad(b[1])])
	w.footprints.append([CAMP + Vector3(-21, 0, 23.5), Vector2(4.8, 3.8), 0.0])   # the office
	# the train: the railway bed the whole way, a track from the highway, the wreck's plot
	w._street(Vector2(RAIL_X, -262), Vector2(RAIL_X, 262), 4.6, "dirt")
	w._street(Vector2(116, -35), Vector2(RAIL_X - 4, -35), 4.0, "dirt")
	flats.append([Vector3(RAIL_X, 0, 0), Vector2(3.5, 262), 0.0])
	flats.append([WRECK + Vector3(0, 0, -8), Vector2(14, 40), 0.0])
	w._blocked.append(Rect2(RAIL_X - 18, WRECK.z - 50, 36, 92))
	spots.append([Vector2(WRECK.x - 4, WRECK.z - 10), 16.0])
	# the church: a track south from the end of the south street, across the power line
	w._street(Vector2(-52, 101), Vector2(-72, 140), 3.5, "dirt")
	w._street(Vector2(-72, 140), Vector2(-120, 196), 3.5, "dirt")
	w._street(Vector2(-120, 196), Vector2(-136, 210), 3.5, "dirt")
	flats.append([CHURCH, Vector2(17, 11), 0.0])
	w._blocked.append(Rect2(CHURCH.x - 40, CHURCH.z - 34, 80, 68))
	# the collector: a strip levelled along it (no ground pokes into the tunnel), a path to the pump house
	flats.append([Vector3(63.5, 0, -183), Vector2(9, 70), 0.0])
	w._street(Vector2(64, -80), Vector2(61, -114), 2.4, "dirt")
	w.footprints.append([PUMP, Vector2(3.9, 6.4), 0.0])
	w.footprints.append([PUMP + Vector3(-10.5, 0, 2.0), Vector2(3.6, 2.6), deg_to_rad(90.0)])     # the shed beside it
	w._blocked.append(Rect2(55, -130, 16, 16))
	w._blocked.append(Rect2(58, -252, 11, 10))

func _barracks() -> Array:
	return [[CAMP + Vector3(-24, 0, -4), 90.0], [CAMP + Vector3(24, 0, -4), -90.0], [CAMP + Vector3(0, 0, -30), 0.0]]

# ------------------------------------------------------------ after it
func build() -> void:
	_water = StandardMaterial3D.new()
	_water.albedo_color = Color(0.05, 0.065, 0.045, 0.88)
	_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water.roughness = 0.04
	_water.metallic = 0.4
	_camp()
	_train()
	_church()
	_collector()

func _on(p: Vector3, up := 0.0) -> Vector3:
	return w.ground.on(p, up)

func _light(parent: Node3D, at: Vector3, col: Color, energy: float, rng: float, flicker := false, shadow := true) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = shadow
	l.position = at
	parent.add_child(l)
	if flicker:
		w._flicker.append([l, energy, _r.randf() * 6.0])
	return l

func _bulb(parent: Node3D, at: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	mi.mesh = sm
	mi.material_override = Game.flat(col, 0.5, 4.0)
	mi.position = at
	parent.add_child(mi)

## Out of the weather (rain, sky light): an Area that counts the bodies in it, like the lab's.
func _shelter(parent: Node3D, c: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.name = "Shelter"
	area.collision_layer = 0
	area.collision_mask = Game.LAYER_PLAYER | Game.LAYER_NPC
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	area.add_child(cs)
	area.position = c
	parent.add_child(area)
	area.body_entered.connect(w._shelter_in)
	area.body_exited.connect(w._shelter_out)

func _probe(parent: Node3D, c: Vector3, size: Vector3, col: Color, energy: float) -> void:
	var probe := ReflectionProbe.new()
	probe.position = c
	probe.size = size
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = col
	probe.ambient_color_energy = energy
	parent.add_child(probe)

## Bones in a scatter, like the dog den's.
func _bones(c: Vector3, n: int, sx: float, sz: float, flat_y := INF) -> void:
	var bone := Game.flat(Color(0.78, 0.74, 0.64), 0.85)
	var list: Array[Transform3D] = []
	for k in n:
		var q := c + Vector3(_r.randf_range(-sx, sx), 0, _r.randf_range(-sz, sz))
		q = Vector3(q.x, flat_y + 0.04, q.z) if flat_y != INF else _on(q, 0.04)
		list.append(Transform3D(Basis(Vector3.UP, _r.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2.0 + _r.randf_range(-0.2, 0.2)), q))
	w._mm(list, w._cyl_mesh(0.022, 0.022, 0.32), bone)

## A room inside `r` (x, z): walls 0.3 thick outside it, floor and ceiling slabs, openings.
## gaps: side ("n" smaller z, "s", "w" smaller x, "e") -> [[from, to], ...] along that wall.
## holes: Rect2s left out of the ceiling.
## skip: sides with no wall (a neighbour's wall, with its opening, stands there).
func _room(n: Node3D, r: Rect2, fl: float, ce: float, wall: Material, gaps := {}, floor_m: Material = null, ceil_m: Material = null, holes: Array[Rect2] = [], lintel := 2.45, skip: Array = []) -> void:
	var t := 0.3
	var h := ce - fl
	if floor_m:              # (just the room: a neighbour's slab never shares its top face)
		w.box(n, Vector3(r.get_center().x, fl - 0.15, r.get_center().y), Vector3(r.size.x, 0.3, r.size.y), floor_m)
	if ceil_m:
		for q in w._around(holes, r):
			if q.size.x > 0.01 and q.size.y > 0.01:
				w.box(n, Vector3(q.get_center().x, ce + 0.15, q.get_center().y), Vector3(q.size.x, 0.3, q.size.y), ceil_m)
	for side in ["n", "s", "w", "e"]:
		if side in skip:
			continue
		var along_x: bool = side in ["n", "s"]
		var a: float = r.position.x - t if along_x else r.position.y
		var b: float = r.end.x + t if along_x else r.end.y
		var fixed: float = (r.position.y - t / 2 if side == "n" else r.end.y + t / 2) if along_x else (r.position.x - t / 2 if side == "w" else r.end.x + t / 2)
		var cuts: Array = gaps.get(side, [])
		cuts.sort_custom(func(p, q): return p[0] < q[0])
		var at := a
		var pieces: Array = []
		for g in cuts:
			pieces.append([at, float(g[0]), false])
			pieces.append([float(g[0]), float(g[1]), true])
			at = float(g[1])
		pieces.append([at, b, false])
		for pc in pieces:
			var len: float = pc[1] - pc[0]
			if len < 0.01:
				continue
			var mid: float = (pc[0] + pc[1]) / 2.0
			var y0 := fl + (lintel if pc[2] else 0.0)
			if pc[2] and floor_m:      # the floor goes on under the opening
				w.box(n, Vector3(mid, fl - 0.15, fixed) if along_x else Vector3(fixed, fl - 0.15, mid), Vector3(len, 0.3, t) if along_x else Vector3(t, 0.3, len), floor_m)
			if pc[2] and h - lintel < 0.05:
				continue
			var hh := ce - y0
			var pos := Vector3(mid, y0 + hh / 2.0, fixed) if along_x else Vector3(fixed, y0 + hh / 2.0, mid)
			var size := Vector3(len, hh, t) if along_x else Vector3(t, hh, len)
			w.box(n, pos, size, wall)

func _cache(id: String, at: Vector3, yaw: float, model: String, size: float, axis: String, what: String, where: String, contents: Array) -> void:
	var sz: Vector3 = w.put(model, w._o(size, axis, {"dirt": 0.6, "moss": 0.0}), at, yaw, false)
	sites["caches"].append({"id": id, "pos": at if at.y != 0.0 else _on(at), "yaw": yaw, "what": what, "where": where,
		"size": Vector3(maxf(sz.x, 0.5), maxf(sz.y, 0.4), maxf(sz.z, 0.4)) if sz != Vector3.ZERO else Vector3(0.9, 0.6, 0.6), "contents": contents})

func _paper(id: String, at: Vector3, title: String, text: String, model := "journal", size := 0.26) -> void:
	sites["notes"].append({"id": id, "pos": at, "title": title, "text": text, "model": model, "size": size})

## Big painted letters (a sign) or a scrawl on a wall.
func _words(parent: Node3D, at: Vector3, yaw: float, text: String, h: float, ink: Color, hand := false, width := 0.0) -> void:
	var l: Label3D = w._letter(parent, at, text, h, ink, hand, width)
	l.rotation_degrees.y = yaw

# ============================================================ the pioneer camp "Izumrudny"
func _camp() -> void:
	var n: Node3D = w._node(Vector3.ZERO, 0, "PioneerCamp")
	n.set_meta("label", "Pioneer camp")
	var c := _on(CAMP)
	var brick := Game.mat("Bricks060", 2.6, Color(0.36, 0.32, 0.29))
	var plaster := Game.mat("PaintedPlaster018", 3.0, Color(0.62, 0.66, 0.6))
	var conc := Game.mat("Concrete035", 3.0, Color(0.6, 0.6, 0.57))
	var paint := Game.mat("Rust009", 1.5, Color(0.55, 0.32, 0.26))
	var weathered := {"dirt": 0.7, "moss": 0.6, "sat": 0.65, "bright": 0.85}
	# the dormitories round the square
	for b in _barracks():
		w.put("camp_barrack", w._o(23.0, "x", weathered), b[0] * WorldScript_FLAT(), b[1], true)
	# the gate: two brick pillars, a steel arch, the camp's name
	var gate := c + Vector3(0, 0, 37)
	for sx in [-3.6, 3.6]:
		w.box(n, gate + Vector3(sx, 1.7, 0), Vector3(0.8, 3.4, 0.8), brick)
		w.box(n, gate + Vector3(sx, 3.48, 0), Vector3(0.95, 0.16, 0.95), conc, false)
	w.box(n, gate + Vector3(0, 3.75, 0), Vector3(7.6, 0.14, 0.14), paint, false)
	w.box(n, gate + Vector3(0, 4.55, 0), Vector3(7.6, 0.14, 0.14), paint, false)
	w.box(n, gate + Vector3(-1.2, 4.15, 0.02), Vector3(5.2, 0.62, 0.05), plaster, false, Vector3(0, 0, 3.0))   # the board, one bolt gone
	_words(n, gate + Vector3(-1.2, 4.16, 0.06), 0.0, "ПИОНЕРСКИЙ ЛАГЕРЬ\n«ИЗУМРУДНЫЙ»", 0.2, Color(0.55, 0.12, 0.08), false, 4.8)
	_words(n, gate + Vector3(-1.2, 4.16, -0.03), 180.0, "ПИОНЕРСКИЙ ЛАГЕРЬ\n«ИЗУМРУДНЫЙ»", 0.2, Color(0.55, 0.12, 0.08), false, 4.8)
	# the fence along the south side, panels missing
	for side in [-1.0, 1.0]:
		for k in 9:
			if _r.randf() < 0.22:
				continue
			var x: float = side * (6.2 + k * 2.65)
			w.put("fence_po2", w._o(2.6, "x", {"dirt": 0.6, "moss": 0.9}), Vector3(c.x + x, 0, gate.z + _r.randf_range(-0.2, 0.2)), 90.0 + _r.randf_range(-4, 4), true, Vector3(_r.randf_range(-0.08, 0.08), 0, 0))
	# the square: a flagpole with the rag of a flag, the plinth and its pioneer, the fountain
	var pole := c + Vector3(-6, 0, -14)
	w.cyl(n, pole + Vector3(0, 5.5, 0), 0.06, 11.0, w.m_metal, true)
	var rag := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 0.55)
	rag.mesh = qm
	rag.material_override = Kit.cloth(Color(0.42, 0.1, 0.08), 0.3, true)
	rag.position = pole + Vector3(0.52, 10.4, 0)
	rag.rotation_degrees = Vector3(0, 8, -14)
	n.add_child(rag)
	var plinth := c + Vector3(0, 0, -15)
	w.box(n, plinth + Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 1.8), conc)
	w.box(n, plinth + Vector3(0, 1.25, 0), Vector3(2.0, 0.1, 2.0), conc, false)
	w.put("boy_rocket", w._o(2.1, "y", {"dirt": 0.4, "moss": 0.3, "bright": 0.9}), plinth + Vector3(0, 1.3, 0), 180.0, false)
	for k in 7:                                  # (its back is a moss scan: a hedge grows round it)
		var a := PI * (0.15 + 0.7 * k / 6.0)
		w.put("bush", w._o(1.6, "y", {"tint": Color(0.75, 0.7, 0.55)}), plinth + Vector3(cos(a) * 2.6, 0, -sin(a) * 2.2), _r.randf() * 360.0, false)
	_words(n, plinth + Vector3(0, 0.75, 0.92), 0.0, "БУДЬ ГОТОВ!", 0.16, Color(0.35, 0.3, 0.25))
	var well := c + Vector3(0, 0, 14)              # the fountain: dry, a vortex where the jet stood
	var segs := 16
	for k in segs:
		var a := TAU * k / segs
		var p := well + Vector3(cos(a), 0, sin(a)) * 5.4
		w.box(n, p + Vector3(0, 0.3, 0), Vector3(0.4, 0.6, 2.2), conc, true, Vector3(0, -rad_to_deg(a), 0))
	w._patch(well, 5.0, Color(0.18, 0.16, 0.13, 0.85), 0.0, 0.05)
	w.cyl(n, well + Vector3(0, 0.5, 0), 0.35, 1.0, conc, false)
	sites["anoms"].append({"kind": "vortex", "pos": well + Vector3(1.6, 0, 1.2), "label": "the camp fountain"})
	sites["arts"].append({"id": "camp_fountain", "art": "brain", "pos": well + Vector3(1.4, 0.05, 1.0), "where": "the camp fountain"})
	_bones(well + Vector3(1.6, 0, 1.2), 18, 2.0, 2.0)
	# the stage for the evening line-ups, the loudspeaker on its pole
	var stage := c + Vector3(19, 0, 22)
	w.box(n, stage + Vector3(0, 0.45, 0), Vector3(4.0, 0.9, 9.0), conc)
	w.box(n, stage + Vector3(2.15, 2.5, 0), Vector3(0.3, 5.0, 9.4), plaster)
	_words(n, stage + Vector3(1.98, 3.6, 0), -90.0, "ЗА ДЕЛО ЛЕНИНА —\nБУДЬ ГОТОВ!", 0.4, Color(0.6, 0.15, 0.1), false, 7.5)
	w._ramp(stage + Vector3(-3.6, 0.02, -3.0), stage + Vector3(-2.0, 0.9, -3.0), 1.2, conc, 4, false, true)
	var sp := stage + Vector3(-1.5, 0, 6.0)
	w.cyl(n, sp + Vector3(0, 3.5, 0), 0.07, 7.0, w.m_metal, true)
	var horn: MeshInstance3D = w.cyl(n, sp + Vector3(0.0, 6.7, 0.35), 0.05, 0.6, Game.flat(Color(0.3, 0.32, 0.28), 0.6), false, 0.26)
	horn.rotation_degrees = Vector3(-80, 0, 0)
	Sfx.source(horn, "radio_static", -24.0, 3.0)
	# the office by the gate, its roof half fallen in: the director's safe
	var off := Rect2(c.x - 25.5, c.z + 20.0, 9.0, 7.0)
	_room(n, off, c.y, c.y + 3.0, brick, {"e": [[off.position.y + 2.4, off.position.y + 3.6]], "s": [[off.position.x + 2.0, off.position.x + 3.4], [off.position.x + 5.6, off.position.x + 7.0]]})
	w.box(n, Vector3(off.get_center().x, c.y + 3.15, off.position.y + 1.6), Vector3(9.6, 0.25, 3.8), conc)          # what is left of the roof
	w.box(n, Vector3(off.get_center().x + 1.0, c.y + 1.4, off.position.y + 5.1), Vector3(5.5, 0.22, 3.2), conc, true, Vector3(32, 6, 0))   # and what came down
	w.put("debris", w._o(2.2, "x", {"dirt": 1.0}), Vector3(off.get_center().x - 2.6, 0, off.end.y - 1.5), 40.0, false)
	w.put("schooldesk", w._o(1.1, "x", {"dirt": 0.8}), Vector3(off.position.x + 1.4, 0, off.position.y + 1.2), 90.0, false)
	w.put("brokenchair", w._o(0.85, "y"), Vector3(off.position.x + 2.6, 0, off.position.y + 2.2), 140.0, false)
	w.put("posters", w._o(0.7, "y", {"pick": "", "dirt": 0.6}), Vector3(off.position.x + 0.2, 1.4, off.position.y + 3.5), 90.0, false)
	_shelter(n, Vector3(off.get_center().x, c.y + 1.4, off.position.y + 1.8), Vector3(9.0, 2.8, 3.5))
	_cache("camp_safe", Vector3(off.position.x + 0.55, 0, off.position.y + 0.6), 90.0, "safe", 0.95, "y", "director's safe", "the pioneer camp",
		[{"kind": "money", "n": 1400}, {"kind": "gun", "id": "val"}, {"kind": "rounds", "cal": "9x39", "n": 40}, {"kind": "item", "name": "Soviet medals"}])
	_paper("camp_log", _on(Vector3(off.position.x + 1.4, 0, off.position.y + 1.2), 0.79), "Senior counsellor's log, Izumrudny", CAMP_LOG)
	_paper("camp_warning", _on(stage + Vector3(-2.2, 0, 4.0), 0.92), "A note under a stone on the stage", CAMP_NOTE, "paper", 0.3)
	# junk of a summer: bikes, a sandbox, a dead counsellor's bag
	w.put("bicycle", w._o(1.7, "x", {"dirt": 0.9, "rust": 0.5}), Vector3(c.x - 15, 0, c.z - 6), 70.0, false, Vector3(0, 0, 1.45))
	w.put("pedalcar", w._o(1.0, "x", {"dirt": 1.0}), Vector3(c.x + 13, 0, c.z + 4), 200.0, false)
	w.put("teddy", w._o(0.4, "y", {"dirt": 1.0}), Vector3(c.x + 17.5, 0, c.z - 5.5), 30.0, false, Vector3(1.3, 0, 0))
	w._playground(Vector3(c.x + 30, 0, c.z + 26), 180.0)
	for k in 6:
		w.put_any([["deadtree2", w.tree_o("deadtree2", 7.0)], ["fallentree", w._o(5.0, "z", {"moss": 1.0, "sink": 0.12})]], Vector3(c.x + _r.randf_range(-40, 40), 0, c.z + _r.randf_range(-40, -32)), _r.randf() * 360.0, false)
	# the ones that knock on the doors at night
	var bs := _barracks()
	sites["guards"].append({"id": "out_camp", "label": "the pioneer camp", "pos": c, "r": 32.0,
		"mobs": [["snork", 4]], "spots": [_on(bs[0][0] + Vector3(6, 0, 3)), _on(bs[1][0] + Vector3(-6, 0, -3)), _on(bs[2][0] + Vector3(-4, 0, 6)), _on(Vector3(off.get_center().x, 0, off.get_center().y))]})
	w._place("out_camp", c, "the pioneer camp \"Izumrudny\"", 40.0)

static func WorldScript_FLAT() -> Vector3:
	return Vector3(1, 0, 1)

# ============================================================ the derailed train
func _train() -> void:
	var n: Node3D = w._node(Vector3.ZERO, 0, "Train")
	n.set_meta("label", "Derailed train")
	var wood := Game.mat("Planks033B", 1.2, Color(0.35, 0.3, 0.26))
	var steel := Game.mat("Rust009", 1.6, Color(0.5, 0.45, 0.4))
	# the line: sleepers and rails, torn up where the train came off
	var sleepers: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var z := -262.0
	while z < 262.0:
		var torn := z > WRECK.z - 36 and z < WRECK.z - 4
		if not torn or _r.randf() < 0.25:
			var p := _on(Vector3(RAIL_X, 0, z), 0.04)
			sleepers.append(Transform3D(Basis(Vector3.UP, _r.randf_range(-0.04, 0.04) + (0.5 if torn else 0.0)).scaled(Vector3(2.6, 0.14, 0.24)), p))
		z += 0.62 + _r.randf_range(-0.05, 0.05)
	for side in [-0.76, 0.76]:
		for seg in [[-262.0, WRECK.z - 36], [WRECK.z - 4, 262.0]]:
			var a := Vector3(RAIL_X + side, 0.2, seg[0])
			var b := Vector3(RAIL_X + side, 0.2, seg[1])
			rails.append(Transform3D(Basis().scaled(Vector3(0.08, 0.14, b.z - a.z)), (a + b) / 2.0))
	for k in 5:                                  # rails ripped out and flung
		var p := Vector3(RAIL_X + _r.randf_range(-5, 6), 0.15, WRECK.z - 32 + k * 6.5)
		rails.append(Transform3D(Basis(Vector3.UP, _r.randf_range(-0.9, 0.9)) * Basis(Vector3.RIGHT, _r.randf_range(-0.12, 0.12)) * Basis().scaled(Vector3(0.08, 0.14, 11.0)), p))
	for k in 4:                                  # spare sections, thrown off the flat wagon
		w.put("rail_old", w._o(2.6, "x", {"dirt": 0.9, "moss": 0.4}), WRECK + Vector3(_r.randf_range(-7, 7), 0, -30 + k * 6.0), _r.randf() * 360.0, false, Vector3(_r.randf_range(-0.2, 0.2), 0, _r.randf_range(-0.3, 0.3)))
	w._mm(sleepers, w._unit_box(), wood)
	w._mm(rails, w._unit_box(), steel)
	var rusty := {"dirt": 0.8, "rust": 0.6, "sat": 0.55, "bright": 0.75, "moss": 0.2}
	# the locomotive, on its side in the trees
	w.put("loco_chme3", w._o(17.0, "x", rusty), WRECK + Vector3(9.5, 0, -34), 82.0, true, Vector3(-1.32, 0, 0), 1.1)       # (rolled about its length, onto its side)
	_paper("train_log", _on(WRECK + Vector3(5.6, 0, -28.5), 0.05), "Driver's log, ChME3-2214", TRAIN_LOG)
	# a gondola thrown across, a tank wagon tipped and leaking
	w.put("gondola", w._o(13.8, "x", rusty.merged({"skip": ["Sleepers", "Rails", "Stone", "Power"]})), WRECK + Vector3(2.5, 0, -16), 62.0, true, Vector3(0.14, 0, 0.03))
	w.put("tank_wagon", w._o(12.0, "x", {"dirt": 0.3, "rust": 0.1, "moss": 0.0, "sat": 0.45, "bright": 0.5}), WRECK + Vector3(-6.5, 0, -2), 108.0, true, Vector3(0, 0, -0.5), -0.2)       # (its length is along the model's z: this rolls it)
	var leak := _on(WRECK + Vector3(-11, 0, -4))
	w._patch(leak, 4.5, Color(0.22, 0.6, 0.1, 0.8), 1.4, 0.06)
	_light(n, leak + Vector3(0, 0.6, 0), Color(0.4, 1.0, 0.25), 0.9, 8.0, false, false)
	for e in [Vector3(-12.5, 0, -6.5), Vector3(-10.5, 0, 1.5)]:
		sites["anoms"].append({"kind": "acid", "pos": _on(WRECK + e), "label": "the leaking tank wagon"})
	sites["arts"].append({"id": "train_acid", "art": "thorns", "pos": _on(WRECK + Vector3(-12.0, 0, -2.0)), "where": "the leaking tank wagon"})
	# the second gondola, still on the rails: its load is hot
	var hot := WRECK + Vector3(0, 0, 8)
	w.put("gondola", w._o(13.8, "x", rusty.merged({"skip": ["Sleepers", "Rails", "Stone", "Power"]})), hot, 90.0, true)
	for k in 5:
		var q := hot + Vector3(_r.randf_range(2.2, 4.5) * (1.0 if k % 2 == 0 else -1.0), 0, _r.randf_range(-6, 6))
		w.put_any([["debris", w._o(2.0, "x", {"dirt": 1.0, "rust": 0.8})], ["rubble1", w._o(1.8, "x", {"dirt": 1.0})], ["barrels", w._o(0.9, "y", {"rust": 0.8, "pick": "barrel_OLD"})]], q * WorldScript_FLAT(), _r.randf() * 360.0, false)
	w.put("radsign2", w._o(2.0, "y"), hot + Vector3(-4.2, 0, -7.5), 200.0, false)
	w._place("out_train_hot", _on(hot + Vector3(-3.5, 0, 0)), "the hot gondola", 10.0, 1.3)
	# the sealed army wagon
	_army_wagon(n, WRECK + Vector3(0, 0, 24))
	sites["guards"].append({"id": "out_train", "label": "the derailed train", "pos": _on(WRECK), "r": 34.0,
		"mobs": [["dog", 5]], "spots": [_on(WRECK + Vector3(-6, 0, -20)), _on(WRECK + Vector3(7, 0, 14)), _on(WRECK + Vector3(-5, 0, 30))]})
	w._place("out_train", _on(WRECK), "the derailed train", 40.0)

## A covered steel wagon on the rails, its side door slid half open; inside, the lead containers
## and the escort's crate. Very hot in there.
func _army_wagon(parent: Node3D, at: Vector3) -> void:
	var g: float = w.ground.at(at.x, at.z)
	var n: Node3D = w._node(Vector3(at.x, g, at.z), 0, "ArmyWagon")
	n.reparent(parent)
	var body := Game.mat("Rust009", 1.6, Color(0.36, 0.40, 0.31))
	var dark := Game.flat(Color(0.06, 0.06, 0.06), 0.9)
	var fl := 1.3                                 # the floor, over the frame
	var L := 14.0
	var W := 2.9
	var H := 2.7
	w.box(n, Vector3(0, fl - 0.2, 0), Vector3(W, 0.4, L), Game.mat("Planks037A", 1.4, Color(0.4, 0.36, 0.3)))
	for sz in [-4.8, 4.8]:                        # the bogies
		w.box(n, Vector3(0, 0.62, sz), Vector3(2.3, 0.55, 2.6), dark, false)
		for sx in [-0.76, 0.76]:
			for wz in [-0.9, 0.9]:
				var wh: MeshInstance3D = w.cyl(n, Vector3(sx, 0.48, sz + wz), 0.45, 0.14, dark, false)
				wh.rotation_degrees = Vector3(0, 0, 90)
	w._solid(Vector3(at.x, g + 0.55, at.z), Vector3(W, 1.1, L))       # (nothing crawls under it)
	var t := 0.08
	var door := Vector2(-1.3, 1.3)                # z along the east side
	w.box(n, Vector3(-W / 2, fl + H / 2, 0), Vector3(t, H, L), body)                                             # west side
	w.box(n, Vector3(W / 2, fl + H / 2, (-L / 2 + door.x) / 2), Vector3(t, H, door.x + L / 2), body)            # east side, either side of the door
	w.box(n, Vector3(W / 2, fl + H / 2, (door.y + L / 2) / 2), Vector3(t, H, L / 2 - door.y), body)
	w.box(n, Vector3(W / 2 + 0.12, fl + H / 2, door.y + 1.0), Vector3(t, H, 2.0), body)                          # the door, slid along
	for e in [-L / 2, L / 2]:
		w.box(n, Vector3(0, fl + H / 2, e), Vector3(W + t, H, t), body)
	var roof: MeshInstance3D = w.box(n, Vector3(0, fl + H + 0.1, 0), Vector3(W + 0.2, 0.2, L + 0.1), body)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for k in 9:                                   # ribs on the sides
		var rz := -L / 2 + 0.7 + k * (L - 1.4) / 8.0
		if absf(rz) < 1.4:
			continue
		for sx in [-1.0, 1.0]:
			w.box(n, Vector3(sx * (W / 2 + 0.05), fl + H / 2, rz), Vector3(0.06, H, 0.1), body, false)
	_words(n, Vector3(W / 2 + 0.07, fl + 1.9, -4.2), 90.0, "СОБСТВЕННОСТЬ МО СССР", 0.22, Color(0.85, 0.82, 0.7), false, 4.0)
	_words(n, Vector3(W / 2 + 0.07, fl + 1.2, -4.2), 90.0, "ОСОБЫЙ ГРУЗ\nНЕ ВСКРЫВАТЬ", 0.26, Color(0.8, 0.15, 0.1), false, 3.0)
	_words(n, Vector3(-W / 2 - 0.07, fl + 1.9, 0), -90.0, "СОБСТВЕННОСТЬ МО СССР", 0.22, Color(0.85, 0.82, 0.7), false, 4.0)
	# steps of crates and a plank up to the door
	var out := Vector3(at.x + W / 2 + 2.4, g + 0.02, at.z)
	w._ramp(out, Vector3(at.x + W / 2 - 0.05, g + fl, at.z), 1.9, Game.mat("Planks037A", 1.4, Color(0.45, 0.4, 0.33)), 5, false, true)
	# inside: lead containers, one split open and glowing, the lieutenant, his crate
	var lead := Game.flat(Color(0.22, 0.23, 0.24), 0.5, 0.0)
	for e in [[-0.6, -5.6], [0.55, -5.4], [-0.6, -3.6], [0.55, 5.4], [-0.6, 5.6]]:
		w.cyl(n, Vector3(e[0], fl + 0.55, e[1]), 0.42, 1.1, lead, true)
	var split := Vector3(0.6, fl + 0.3, 3.4)
	var glow: MeshInstance3D = w.cyl(n, split, 0.42, 0.4, Game.flat(Color(0.5, 1.0, 0.35), 0.6, 2.2), false)
	glow.rotation_degrees = Vector3(0, 0, 70)
	_light(n, split + Vector3(0, 0.4, 0), Color(0.45, 1.0, 0.35), 1.1, 6.0, true, true)
	w.put("dead_stalker", w._o(1.8, "x", {"dirt": 0.9, "moss": 0.0, "bright": 0.8}), Vector3(at.x + 0.3, g + fl, at.z - 2.4), 15.0, false)
	_cache("train_suit", Vector3(at.x - 0.75, g + fl, at.z + 2.4), 0.0, "weaponbox", 1.1, "x", "army crate", "the sealed wagon",
		[{"kind": "give", "id": "suit:seva", "n": 1}, {"kind": "give", "id": "anti-rad", "n": 3}, {"kind": "rounds", "cal": "5.45x39", "n": 60}])
	_paper("train_report", Vector3(at.x - 0.6, g + fl + 0.02, at.z - 1.6), "Lt. Gorelov's report", TRAIN_REPORT, "clipboard", 0.32)
	_shelter(n, Vector3(0, fl + 1.3, 0), Vector3(W - 0.2, 2.4, L - 0.2))
	_probe(n, Vector3(0, fl + 1.3, 0), Vector3(W, 2.6, L), Color(0.5, 0.8, 0.5), 0.06)
	w._place("out_train_wagon", Vector3(at.x, g + fl + 0.5, at.z + 2.0), "the sealed army wagon", 7.0, 2.4)

# ============================================================ the church on the bog
func _church() -> void:
	var n: Node3D = w._node(Vector3.ZERO, 0, "Church")
	n.set_meta("label", "Church")
	var c := _on(CHURCH)
	var sz: Vector3 = w.put("church_ruin", w._o(26.0, "x", {"skip": ["Plane"], "dirt": 0.5, "moss": 0.4, "bright": 0.9, "range": 400.0, "cells": 12, "cap": 9.0}), CHURCH, 0.0, true)
	Sfx.source(n, "bells_far", -16.0, 8.0, c + Vector3(-sz.x * 0.35, 14.0, 0))
	# the bog all round: black water in the hollows, reeds, drowned trees
	var grey := {"tint": Color(0.5, 0.48, 0.44), "bright": 0.7, "moss": 0.3}
	for k in 16:
		var a := _r.randf() * TAU
		var d := _r.randf_range(18.0, 34.0)
		var q := c + Vector3(cos(a) * d, 0, sin(a) * d * 0.85)
		if Vector2(q.x, q.z).distance_to(Vector2(-136, 210)) < 7.0:
			continue                                 # the track comes in from the north-east
		var r := _r.randf_range(2.5, 5.5)
		w._patch(q, r * 1.3, Color(0.06, 0.065, 0.045, 0.7), 0.0, 0.04)      # wet ground round it
		w._patch(q, r, Color(0.015, 0.02, 0.014, 0.95), 0.0, 0.05)           # and the black water
		for j in _r.randi_range(3, 6):
			var b := _r.randf() * TAU
			w.put("reeds", w._o(_r.randf_range(1.3, 2.0), "y", {"tint": Color(0.75, 0.68, 0.5), "sway": true, "gi": false}), (q + Vector3(cos(b), 0, sin(b)) * r * _r.randf_range(0.7, 1.1)) * WorldScript_FLAT(), _r.randf() * 360.0, false)
		if k % 3 == 0:
			var t: String = w.dead_tree(_r)
			w.put(t, w.tree_o(t, _r.randf_range(4.5, 7.5), grey), (q + Vector3(_r.randf_range(-2, 2), 0, _r.randf_range(-2, 2))) * WorldScript_FLAT(), _r.randf() * 360.0, false)
	# the graveyard east of the church
	var yard := c + Vector3(sz.x * 0.5 + 9.0, 0, 0)
	var crosses := ["pCube39", "polySurface7", "pCube47"]
	var earth := Game.flat(Color(0.12, 0.1, 0.07), 1.0)
	for i in 5:
		for j in 4:
			if _r.randf() < 0.18:
				continue
			var g: Vector3 = yard + Vector3(i * 2.6 - 5.2 + _r.randf_range(-0.3, 0.3), 0, j * 3.2 - 4.8 + _r.randf_range(-0.3, 0.3))
			var mound := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			sm.radial_segments = 8
			sm.rings = 4
			mound.mesh = sm
			mound.material_override = earth
			mound.scale = Vector3(0.9, 0.28, 1.9)
			mound.position = _on(g + Vector3(0, 0, 0.9), -0.02)
			n.add_child(mound)
			w.put("grave_props", w._o(1.5, "y", {"pick": crosses[(i + j) % 3], "dirt": 0.8, "moss": 0.4}), g * WorldScript_FLAT(), _r.randf_range(-12, 12), false, Vector3(_r.randf_range(-0.12, 0.12), 0, _r.randf_range(-0.15, 0.15)))
			if (i * 4 + j) % 5 == 1:
				w.put("grave_fence", w._o(2.2, "x", {"tint": Color(0.3, 0.26, 0.22), "rust": 1.0, "dirt": 0.8}), (g + Vector3(0, 0, -0.4)) * WorldScript_FLAT(), 0.0, false)
	# the porch burns: fire anomalies at the west door, a glass ember between them
	var porch := c + Vector3(-sz.x * 0.5 - 3.0, 0, 0)
	for e in [Vector3(0, 0, -2.6), Vector3(-2.2, 0, 1.8)]:
		sites["anoms"].append({"kind": "burner", "pos": _on(porch + e), "label": "the church porch"})
	sites["arts"].append({"id": "church_porch", "art": "crystal", "pos": _on(porch + Vector3(-1.0, 0, -0.3)), "where": "the church porch"})
	w._patch(porch, 4.0, Color(0.02, 0.016, 0.012, 0.85))
	# the priest's corner on the south side: his lectern, his chest, his diary
	var cell := c + Vector3(-2.0, 0, sz.z * 0.5 + 2.5)
	w.put("sovtable", w._o(0.86, "y", {"dirt": 0.7}), cell * WorldScript_FLAT(), 0.0, false)
	w.put("lantern", w._o(0.3, "y", {"moss": 0.0}), _on(cell + Vector3(0.3, 0, 0.2), 0.86), 0.0, false)
	_paper("church_diary", _on(cell + Vector3(-0.2, 0, 0.0), 0.88), "Diary of Father Mikhail", CHURCH_DIARY)
	_cache("church_chest", cell + Vector3(2.4, 0, 0.6), 10.0, "suitcase", 0.8, "x", "priest's chest", "the church on the bog",
		[{"kind": "item", "name": "old icon"}, {"kind": "medkit", "n": 1}, {"kind": "medkit", "n": 1}, {"kind": "money", "n": 350}])
	w.put("sleepingbag", w._o(1.9, "x", {"dirt": 0.8}), (cell + Vector3(-2.6, 0, 1.0)) * WorldScript_FLAT(), 80.0, false)
	w.put("bucket", w._o(0.32, "y"), (cell + Vector3(1.0, 0, 1.6)) * WorldScript_FLAT(), 0.0, false)
	_bones(c + Vector3(sz.x * 0.2, 0, -sz.z * 0.5 - 2.5), 24, 3.0, 1.5)
	# who keeps it: the thing under the bell tower (once), and the grey congregation among the graves
	sites["guards"].append({"id": "out_church", "label": "the church on the bog", "pos": c, "r": 26.0, "once": true,
		"mobs": [["bloodsucker", 1]], "spots": [_on(c + Vector3(sz.x * 0.25, 0, -sz.z * 0.5 - 3.0))]})
	sites["guards"].append({"id": "out_graves", "label": "the graveyard", "pos": _on(yard), "r": 20.0,
		"mobs": [["husk", 3]], "spots": [_on(yard + Vector3(-3, 0, -3)), _on(yard + Vector3(3, 0, 2)), _on(yard + Vector3(0, 0, 6))]})
	w._place("out_church", _on(porch + Vector3(-4.0, 0, 0)), "the church on the bog", 34.0)          # (at its door: the church itself is solid)

# ============================================================ the storm collector
## Pump house at PUMP (z -127..-115), its hall below with the stairs down the east side; the
## collector runs north from z -129 to -235 (x 61.5..65.5), Krot's den off its west side at
## z -165, the drowned section z -197..-181, the nest off its east side at z -216, and stairs up
## at the north end to a hatch in the forest (z -246..-235).
func _collector() -> void:
	var n: Node3D = w._node(Vector3.ZERO, 0, "Collector")
	n.set_meta("label", "Collector")
	var wall := Game.mat("Concrete042C", 2.4, Color(0.45, 0.47, 0.44))
	var floor_m := Game.mat("Concrete044D", 3.0, Color(0.36, 0.37, 0.34))
	var ceil_m := Game.mat("Concrete035", 3.0, Color(0.42, 0.43, 0.4))
	var brick := Game.mat("Bricks060", 2.6, Color(0.5, 0.45, 0.4))
	var g: float = w.ground.at(PUMP.x, PUMP.z)
	# ---- the pump house: brick, a door to the south, the stair well in its floor
	var ph := Rect2(PUMP.x - 3.5, PUMP.z - 6.0, 7.0, 12.0)
	_room(n, ph, g, g + 3.4, brick, {"s": [[PUMP.x - 2.6, PUMP.x - 1.2]]}, null, Game.mat("Concrete035", 3.0, Color(0.5, 0.5, 0.47)), [], 2.2)
	w.put("steeldoor", w._o(2.1, "y", {"dirt": 0.8, "rust": 0.7}), Vector3(PUMP.x - 1.0, g, PUMP.z + 6.6), 110.0, false)
	w.put("elpanel", w._o(1.4, "y", {"dirt": 0.8}), Vector3(PUMP.x - 3.2, g, PUMP.z + 4.5), 90.0, false)
	w.put("pump", w._o(1.6, "x", {"rust": 0.8, "dirt": 0.8}), Vector3(PUMP.x - 1.6, g, PUMP.z - 3.8), 0.0, true)
	_shelter(n, Vector3(PUMP.x, g + 1.6, PUMP.z), Vector3(7.0, 3.0, 12.0))
	w.put("pumphouse", w._o(7.0, "x", {"dirt": 0.7, "moss": 0.6, "sat": 0.7, "bright": 0.8}), PUMP + Vector3(-10.5, 0, 2.0), 90.0, true)
	_words(n, Vector3(PUMP.x - 1.9, g + 2.65, PUMP.z + 6.32), 0.0, "НАСОСНАЯ СТАНЦИЯ №3\nПОСТОРОННИМ ВХОД ВОСПРЕЩЁН", 0.13, Color(0.85, 0.82, 0.72), false, 2.6)
	# the stair well: from the floor by the door down along the east wall
	var hole := Rect2(int(PUMP.x), int(PUMP.z) - 1, 3, 5)       # (whole metres: x 62..65, z -122..-117)
	w._cut_land(hole)
	var top := Vector3(hole.get_center().x, g + 0.03, hole.end.y)
	var bottom := Vector3(hole.get_center().x, FL, hole.end.y - 9.0)
	w._ramp(top, bottom, hole.size.x - 0.06, floor_m, 18, false, true)
	for x in [hole.position.x - 0.15, hole.end.x + 0.15]:       # the well's walls, up to the floor (the west one only above the hall)
		if x < hole.get_center().x:
			w.box(n, Vector3(x, g - 0.6, hole.get_center().y), Vector3(0.3, 1.2, hole.size.y), wall)
	w.box(n, Vector3(hole.get_center().x, g + 0.5, hole.position.y - 0.04), Vector3(hole.size.x, 1.0, 0.06), w.m_metal, false)    # a rail across the far end
	for k in 3:
		w.box(n, Vector3(hole.position.x - 0.02, g + 0.5, hole.position.y + 0.5 + k * 1.5), Vector3(0.05, 1.0, 0.05), w.m_metal, false)
	w.box(n, Vector3(hole.position.x - 0.02, g + 1.0, hole.get_center().y), Vector3(0.05, 0.05, hole.size.y), w.m_metal, false)
	# ---- the hall under it: tall, the pumps, the stairs along its east wall
	var hall := Rect2(PUMP.x - 3.5, PUMP.z - 8.0, 7.0, 12.0)    # z -129..-117
	var hall_top: float = g - 0.32
	_room(n, hall, FL, hall_top, wall, {"n": [[61.5, 65.5]]}, floor_m, ceil_m, [hole])
	for z in [-125.0, -121.0]:
		w.put("pump", w._o(1.8, "x", {"rust": 0.9, "dirt": 0.9}), Vector3(60.0, FL, z), 90.0, true)
	w.put("rusty_pipes", w._o(3.6, "x", {"pick": "Object_4", "rust": 0.6}), Vector3(hall.position.x + 0.5, FL + 2.6, hall.get_center().y), 90.0, false)
	w.put("valve_wheel", w._o(0.7, "x", {"pick": "", "rust": 0.6}), Vector3(hall.position.x + 0.2, FL + 1.3, hall.position.y + 7.0), 0.0, false, Vector3(0, 0, PI / 2.0))
	var rail_a := Vector3(hole.position.x - 0.05, top.y + 0.95, top.z)
	var rail_b := Vector3(hole.position.x - 0.05, bottom.y + 0.95, bottom.z)
	var rail: MeshInstance3D = w.box(n, (rail_a + rail_b) / 2.0, Vector3(0.05, 0.05, rail_a.distance_to(rail_b)), w.m_metal, false)
	rail.rotation.x = -atan2(rail_a.y - rail_b.y, rail_a.z - rail_b.z)
	_light(n, Vector3(PUMP.x - 1.0, hall_top - 0.4, PUMP.z - 3.0), Color(1.0, 0.85, 0.6), 1.6, 11.0, true)
	_bulb(n, Vector3(PUMP.x - 1.0, hall_top - 0.3, PUMP.z - 3.0), Color(1.0, 0.85, 0.6))
	_shelter(n, Vector3(hall.get_center().x, (FL + hall_top) / 2.0, hall.get_center().y), Vector3(hall.size.x, hall_top - FL - 0.2, hall.size.y))
	_probe(n, Vector3(hall.get_center().x, (FL + hall_top) / 2.0, hall.get_center().y), Vector3(hall.size.x, hall_top - FL, hall.size.y), Color(0.6, 0.65, 0.6), 0.08)
	# ---- the collector
	var col := Rect2(61.5, -235.0, 4.0, 105.7)                 # (z -235..-129.3: the hall's north wall is its end)
	var top_c := FL + 3.2
	_room(n, col, FL, top_c, wall, {"w": [[-165.0, -162.0]], "e": [[-218.0, -214.0]], "n": [[62.0, 65.0]]}, floor_m, ceil_m, [], 2.45, ["s"])
	# the gutter down the middle, and the water in it
	var gutter := Game.flat(Color(0.2, 0.21, 0.19), 0.6)
	for sx in [-0.75, 0.75]:
		w.box(n, Vector3(63.5 + sx, FL + 0.06, col.get_center().y), Vector3(0.12, 0.12, col.size.y), gutter, false)
	_pool(n, Vector3(63.5, FL + 0.05, -229.0 + 50.0), Vector2(1.4, 100.0))
	# the drowned section: water from wall to wall, the cable that fell into it
	var deep := Vector2(-197.0, -181.0)
	_pool(n, Vector3(63.5, FL + 0.38, (deep.x + deep.y) / 2.0), Vector2(4.0, deep.y - deep.x))
	for e in [-193.5, -185.0]:
		sites["anoms"].append({"kind": "electro", "pos": Vector3(63.5 + (0.6 if e < -190 else -0.7), FL, e), "label": "the drowned collector"})
	sites["arts"].append({"id": "collector_water", "art": "cyan", "pos": Vector3(63.0, FL, -189.0), "where": "the drowned collector"})
	var cable: MeshInstance3D = w.cyl(n, Vector3(64.9, FL + 1.6, deep.y + 1.0), 0.03, 3.4, Game.flat(Color(0.04, 0.04, 0.04), 0.6), false)
	cable.rotation_degrees = Vector3(28, 0, 14)
	w.put("jbox", w._o(0.5, "y", {"dirt": 0.9}), Vector3(65.3, FL + 2.5, deep.y + 2.4), -90.0, false)
	_words(n, Vector3(61.52, FL + 1.6, deep.y + 3.0), 90.0, "ВОДА КУСАЕТСЯ", 0.32, Color(0.75, 0.1, 0.06), true, 2.4)
	# lamps that half work, a pipe along the ceiling, drips
	for k in 9:
		var lz := -134.0 - k * 12.5
		var side := 61.6 if k % 2 == 0 else 65.4
		var on := k != 4 and k != 7                 # (two are dead: the drowned section is dark)
		_bulb(n, Vector3(side + (0.15 if side < 63 else -0.15), top_c - 0.35, lz), Color(0.75, 1.0, 0.8) if on else Color(0.2, 0.2, 0.18))
		if on:
			_light(n, Vector3(63.5, top_c - 0.5, lz), Color(0.72, 0.95, 0.78), 1.4, 10.0, k % 3 == 1, k % 2 == 0)
	var pipe: MeshInstance3D = w.cyl(n, Vector3(65.1, top_c - 0.25, col.get_center().y), 0.12, col.size.y, w.m_rust, false)
	pipe.rotation_degrees = Vector3(90, 0, 0)
	for k in 6:
		var d := Node3D.new()
		d.position = Vector3(63.5, top_c - 0.2, -140.0 - k * 17.0)
		n.add_child(d)
		Sfx.source(d, "drip_%d" % (k % 6 + 1), -14.0, 2.0)
	_shelter(n, Vector3(63.5, FL + 1.6, col.get_center().y), Vector3(col.size.x, 3.0, col.size.y))
	_probe(n, Vector3(63.5, FL + 1.6, col.get_center().y), Vector3(col.size.x, 3.2, col.size.y), Color(0.55, 0.65, 0.6), 0.08)
	# ---- Krot's den, west
	var den := Rect2(52.0, -170.0, 9.2, 12.0)
	var den_top := FL + 2.6
	_room(n, den, FL, den_top, brick, {}, floor_m, ceil_m, [], 2.45, ["e"])
	_shelter(n, Vector3(den.get_center().x, FL + 1.3, den.get_center().y), Vector3(den.size.x, 2.4, den.size.y))
	_probe(n, Vector3(den.get_center().x, FL + 1.3, den.get_center().y), Vector3(den.size.x, 2.6, den.size.y), Color(1.0, 0.8, 0.6), 0.05)
	w.put("mattress", w._o(1.9, "x", {"dirt": 0.9}), Vector3(53.4, FL, -167.5), 90.0, false)
	w.put("sovtable", w._o(0.86, "y", {"dirt": 0.6}), Vector3(57.0, FL, -168.6), 0.0, false)
	w.put("lantern", w._o(0.3, "y", {"moss": 0.0}), Vector3(57.3, FL + 0.86, -168.3), 0.0, false)
	_light(n, Vector3(57.3, FL + 1.3, -168.3), Color(1.0, 0.72, 0.4), 0.7, 6.0, false)
	w.put("ammocrate", w._o(0.95, "x", {"dirt": 0.6}), Vector3(53.0, FL, -160.0), 20.0, true)
	w.put("cratesbarrels", w._o(2.4, "x", {"dirt": 0.6}), Vector3(58.5, FL, -159.6), 0.0, true)
	w.put("vodka", w._o(0.3, "y"), Vector3(56.6, FL + 0.86, -168.9), 0.0, false)
	_paper("collector_krot", Vector3(56.7, FL + 0.88, -168.2), "Krot's notebook", COLLECTOR_NOTES)
	_cache("collector_stash", Vector3(53.2, FL, -169.0), 90.0, "weaponbox", 1.1, "x", "Krot's stash", "the storm collector",
		[{"kind": "give", "id": "suit:merc_hood", "n": 1}, {"kind": "money", "n": 900}, {"kind": "medkit", "n": 1}, {"kind": "give", "id": "anti-rad", "n": 1}, {"kind": "item", "name": "vodka"}])
	_words(n, Vector3(61.52, FL + 1.7, -160.0), 90.0, "КРОТ ←", 0.3, Color(0.85, 0.8, 0.7), true, 1.6)
	# ---- the nest, east: what Krot's partners became
	var nest := Rect2(65.8, -222.0, 9.2, 14.0)
	_room(n, nest, FL, FL + 3.0, wall, {}, floor_m, ceil_m, [], 2.45, ["w"])
	_shelter(n, Vector3(nest.get_center().x, FL + 1.4, nest.get_center().y), Vector3(nest.size.x, 2.8, nest.size.y))
	_probe(n, Vector3(nest.get_center().x, FL + 1.4, nest.get_center().y), Vector3(nest.size.x, 3.0, nest.size.y), Color(0.5, 0.55, 0.5), 0.02)
	_bones(Vector3(nest.get_center().x, 0, nest.get_center().y), 40, 3.8, 5.5, FL)
	w.put("dead_stalker", w._o(1.8, "x", {"dirt": 1.0, "bright": 0.7}), Vector3(72.5, FL, -219.5), 200.0, false)
	w.put("backpack", w._o(0.6, "y", {"dirt": 1.0}), Vector3(71.0, FL, -210.0), 60.0, false)
	sites["guards"].append({"id": "out_nest", "label": "the nest in the collector", "pos": Vector3(nest.get_center().x, FL, nest.get_center().y), "r": 14.0,
		"mobs": [["husk", 4]], "spots": [Vector3(68.5, FL, -219.0), Vector3(72.0, FL, -212.0), Vector3(70.0, FL, -216.0), Vector3(73.0, FL, -219.5)]})
	sites["guards"].append({"id": "out_collector", "label": "the storm collector", "pos": Vector3(63.5, FL, -150.0), "r": 30.0,
		"mobs": [["tushkano", 4]], "spots": [Vector3(63.5, FL, -146.0), Vector3(63.5, FL, -158.0), Vector3(63.0, FL, -172.0)]})
	# ---- the far end: stairs up to a hatch in the forest
	var g2: float = w.ground.at(63.5, -244.0)
	var exit := Rect2(62.0, -247.0, 3.0, 11.7)                   # z -247..-235.3
	var hatch := Rect2(62, -247, 3, 6)                             # x 62..65, z -247..-241
	w._cut_land(hatch)
	var e_top: float = g2 - 0.32
	_room(n, exit, FL, e_top, wall, {}, floor_m, ceil_m, [hatch], 2.45, ["s"])
	w._ramp(Vector3(63.5, FL + 0.02, -236.5), Vector3(63.5, g2 + 0.03, -246.95), 2.94, floor_m, 20, false, true)
	# above: a concrete collar round the hole (open to the north, where you step out), its lid thrown back
	for e in [[Vector3(63.5, g2 + 0.3, -240.85), Vector3(3.6, 0.6, 0.3)], [Vector3(61.85, g2 + 0.3, -244.0), Vector3(0.3, 0.6, 6.0)], [Vector3(65.15, g2 + 0.3, -244.0), Vector3(0.3, 0.6, 6.0)]]:
		w.box(n, e[0], e[1], Game.mat("Concrete035", 3.0, Color(0.55, 0.55, 0.52)))
	w.box(n, Vector3(66.6, g2 + 0.45, -244.0), Vector3(0.06, 2.0, 2.8), w.m_rust, false, Vector3(0, 0, -25))
	_shelter(n, Vector3(63.5, (FL + e_top) / 2.0 - 0.5, -238.0), Vector3(3.0, e_top - FL - 1.0, 5.0))
	_words(n, Vector3(63.5, FL + 2.8, -234.97), 0.0, "ВЫХОД", 0.3, Color(0.85, 0.8, 0.7), true)
	w._place("out_collector", Vector3(62.5, FL, -133.0), "the storm collector", 20.0)
	w._place("out_pump", _on(PUMP + Vector3(-1.9, 0, 7.5)), "the pump house", 6.0)
	w._place("out_hatch", _on(Vector3(63.5, 0, -249.0)), "the collector's hatch", 5.0)

## Still water: a dark sheet you wade through.
func _pool(parent: Node3D, c: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = _water
	mi.position = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# ============================================================ what is written there
const CAMP_LOG := """27 April 1986. The buses came at four in the morning. Two hundred and twelve children counted on, two hundred and twelve counted off. Lena from the third squad cried for her rabbit. We told them it was an exercise.

28 April. Director Vasilenko says the camp must be kept in order for the inspection. There will be no inspection. I am staying to lock up.

2 May. The dosimeter from the medical room clicks so fast it sounds like rain on the roof. The swallows are gone. I found them in the fountain, all of them.

9 May. Victory Day. I raised the flag by myself and sang to nobody. The loudspeaker answered me after I had switched it off.

(the rest of the pages are torn out)"""

const CAMP_NOTE := """To whoever comes after Hasan.

Don't sleep in the cabins. At night something runs along the verandas on all fours and knocks on the doors, three times, like a counsellor waking the squad. Don't answer it.

Keep away from the fountain. It took Hasan's bolt, and then it took Hasan.

The director kept a safe in the office by the gate. I never got that far.

- Bes"""

const TRAIN_LOG := """# Locomotive ChME3-2214. Driver's log.

26.04.86, 23:50. Ordered out of Yanov with empty wagons for the plant. Return load: equipment from the laboratory block. One sealed wagon, with an army escort.

27.04.86, 03:10. Red signal at kilometre 14. Waited. The escort lieutenant ordered us through on red.

27.04.86, 03:40. A light ahead, low over the trees, like a second dawn. The rails are humming under us. Brakes"""

const TRAIN_REPORT := """# To the commander of unit 3517. Report.

The wagon was sealed at the plant in my presence. Load: six lead containers, numbered, contents not stated, and protective suits of the new SEVA pattern for the laboratory staff. One was issued to me.

At 03:40 the train left the rails. The driver and his assistant are dead. Corporal Mamedov is sick and cannot stand. Container No. 4 has split.

I have put on the suit. While I wear it the counter is quiet. Without it I would not have lasted the hour.

Whoever finds this: do not open the other containers. Take the suit from the crate. It is the only thing in this wagon that wants you to live.

Lt. A. Gorelov"""

const CHURCH_DIARY := """They come every night now. Not to the church: past it. Dogs, and the poor souls with grey faces who were men once, and larger things I have no names for. They all walk south-east, towards the plant, in one direction, the way geese fly. Before dawn they come back, and then they are angry.

Something there is calling them. A bell I cannot hear.

I have stopped ringing ours. The last time I rang it, one of them stopped at the gate and listened, and then it came in. It is still here. It lives in the dark under the bell tower, and I hear it breathing while I pray. It has not touched me. I think it is waiting for me to stop praying.

I have hidden the icon of St Nicholas in my chest. Whoever finds it: carry it out of here. He should not have to watch this.

- Father Mikhail"""

const COLLECTOR_NOTES := """Rule one: the collector runs under the cordon and comes up at the pump house by the town. No patrols, no dogs, no questions. Two runs a week: vodka in, artifacts out.

Rule two: walk on the ledges, never in the water.

Spring. The water rose this year. An old cable fell into the deep section and now the water bites. Throw a bolt, count to five, run.

Summer. Lost Gusev and Plotnik. They went into the deep section after a cold blue stone and came back without their faces. Now they walk the east chamber with the others. They still turn their heads when I whistle our signal.

Autumn. I'm leaving the stash here in the den. The good suit too. If I don't come back for it, it's yours, stranger.

Don't whistle.

- Krot"""
