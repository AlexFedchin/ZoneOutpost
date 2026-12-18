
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
const CHURCH_ROOM := Vector3(-149, 0, 214)        # the room inside the church (World.building)
const PUMP := Vector3(62, 0, -121)              # the pump house over the collector
const FL := -5.0                                # the collector's floor (the ground over it is levelled to 0)
const RAIL_BED := 0.42                          # the ballast's top over the ground
const RAIL_TOP := RAIL_BED + 0.19               # the rails' heads, where wheels stand
const TORN := Vector2(-66.0, -34.0)             # z between which the rails were torn up (WRECK.z - 36 .. - 4)
## The pools by the tank wagon: oily, dark yellow-green, rust and black round them, a sickly haze (acid.gdshader)
const ACID_LOOK := {"deep_col": Vector3(0.01, 0.012, 0.003), "shallow_col": Vector3(0.04, 0.045, 0.01),
	"salt_lo": Vector3(0.05, 0.04, 0.025), "salt_hi": Vector3(0.24, 0.13, 0.05), "dead_out": Vector3(0.42, 0.37, 0.25),
	"dead_in": Vector3(0.07, 0.06, 0.04), "reach": 1.55, "spec": 0.06, "gloss": 0.32, "sheen": Vector3(0.03, 0.04, 0.004),
	"glow_col": Vector3(0.25, 0.33, 0.03), "fume": Color(0.4, 0.44, 0.24, 0.05)}

var w                                           # the World
var sites := {"guards": [], "caches": [], "notes": [], "arts": [], "anoms": []}
var spots: Array = []                           # dirt patches for the ground
var flats: Array = []                           # levelled plots for the ground
var hollows: Array = []                         # bowls pressed into the ground (the bog's pools)
var _r := RandomNumberGenerator.new()
var _water: StandardMaterial3D
var _tr := RandomNumberGenerator.new()          # the train's own dice for what it added later (_r's stay as they were)
var _bare: PackedByteArray                      # Ground.blocked while the train is built: where no plant may grow

# ------------------------------------------------------------ before the ground
func plan() -> void:
	_r.seed = 7731
	# the camp: a track north off the western dirt road, a level plot, the barracks
	w._street(Vector2(-150, -52), Vector2(-158, -110), 4.0, "drive")         # old asphalt, broken up
	w._street(Vector2(-158, -110), Vector2(-170, -148), 4.0, "drive")
	w._street(Vector2(-170, -148), Vector2(-170, -165), 3.2, "drive")         # the avenue, gate to the square
	var o := Vector2(CAMP.x, CAMP.z)
	for s in _alleys():
		w._street(o + s[0], o + s[1], 2.4, "drive")
	spots.append([o + Vector2(-34, 25), 10.0])                                  # the sports ground
	spots.append([o + Vector2(3, 50), 7.0])                                     # where the bus stood
	w.footprints.append([CAMP + Vector3(34, 0, -36), Vector2(3.4, 2.9), 0.0])  # the boiler house
	w._blocked.append(Rect2(o.x - 30, o.y + 40, 40, 20))
	flats.append([CAMP + Vector3(0, 0, 2), Vector2(42, 40), 0.0])
	spots.append([Vector2(CAMP.x, CAMP.z), 15.0])
	w._ragged.append([Rect2(CAMP.x - 56, CAMP.z - 56, 112, 112), 9.0])           # (no trunk nearer the fence than 3 m, an uneven edge beyond)
	for b in _barracks():
		w.footprints.append([b[0], Vector2(10.3, 3.8), deg_to_rad(b[1])])
	w.footprints.append([CAMP + Vector3(-21, 0, 23.5), Vector2(4.6, 6.2), 0.0])   # the office
	# the train: the railway bed the whole way, a track from the highway, the wreck's plot
	w._street(Vector2(RAIL_X, -258), Vector2(RAIL_X, 258), 12.0, "dirt")        # (the bank and its ditches: sparse grass, no ferns)
	w._street(Vector2(116, -35), Vector2(RAIL_X - 4, -35), 4.0, "dirt")
	flats.append([Vector3(RAIL_X, 0, 0), Vector2(5.0, 262), 0.0])               # (level out past the ditches: the bank is built on it, _train_bed)
	flats.append([WRECK + Vector3(0, 0, -8), Vector2(14, 40), 0.0])
	w._street(Vector2(116, 70), Vector2(262, 74), 4.0, "dirt")               # the level crossing's road
	w.footprints.append([Vector3(RAIL_X + 13.0, 0, 83.3), Vector2(4.6, 4.0), deg_to_rad(90.0)])   # the keeper's house
	w._blocked.append(Rect2(RAIL_X + 5, 74, 17, 18))
	w._blocked.append(Rect2(RAIL_X + 1, 116, 9, 40))                          # the halt
	w._blocked.append(Rect2(RAIL_X - 9, -262, 18, 524))                       # the line's cleared strip
	w._blocked.append(Rect2(162, -50, 26, 30))                                # the army's post
	w._blocked.append(Rect2(RAIL_X - 18, WRECK.z - 50, 36, 92))
	spots.append([Vector2(WRECK.x - 4, WRECK.z - 10), 16.0])
	# the church: a track south from the end of the south street, across the power line
	w._street(Vector2(-52, 101), Vector2(-72, 140), 3.5, "dirt")
	w._street(Vector2(-72, 140), Vector2(-120, 196), 3.5, "dirt")
	w._street(Vector2(-120, 196), Vector2(-136, 210), 3.5, "dirt")
	flats.append([CHURCH_ROOM, Vector2(26, 26), 0.0])
	w.footprints.append([CHURCH_ROOM, Vector2(6.0, 7.0), deg_to_rad(-90.0)])   # the church (no grass in it)
	var dir := Vector2(-0.651, 0.759)                                         # the village of Dubrovka along the track
	var right := Vector2(0.759, 0.651)
	for h in [[40.0, 10.0, 49.4], [64.0, -11.0, -130.6], [48.0, -11.0, 0.0]]:
		var p: Vector2 = Vector2(-72, 140) + dir * h[0] + right * h[1]
		w.footprints.append([Vector3(p.x, 0, p.y), Vector2(5.2, 4.2), deg_to_rad(h[2])])
		w._blocked.append(Rect2(p.x - 11, p.y - 11, 22, 22))
		spots.append([p, 7.0])
	w._ragged.append([Rect2(CHURCH.x - 46, CHURCH.z - 40, 92, 80), 12.0])        # (the bog's edge: the forest comes and goes)
	for e in CHURCH_POOLS:                                                    # the bog's pools, filled with water by _church_bog
		hollows.append([Vector2(e.x, e.y), e.z, e.w])
	# the collector: a strip levelled along it (no ground pokes into the tunnel), a path to the pump house
	flats.append([Vector3(63.5, 0, -183), Vector2(9, 70), 0.0])
	w._street(Vector2(64, -80), Vector2(61, -110), 3.4, "drive")
	w._street(Vector2(57, -109.5), Vector2(65, -109.5), 6.0, "drive")         # the yard by the door
	w._blocked.append(Rect2(44, -134, 29, 30))                                # the fenced yard
	w._blocked.append(Rect2(59.5, -240, 8, 106))                              # the strip kept clear over the collector
	w.footprints.append([PUMP, Vector2(3.9, 6.4), 0.0])
	w.footprints.append([PUMP + Vector3(-10.5, 0, 2.0), Vector2(3.6, 2.6), deg_to_rad(90.0)])     # the shed beside it
	w._blocked.append(Rect2(55, -130, 16, 16))
	w._blocked.append(Rect2(58, -252, 11, 10))
	# paths trodden through the grass: from the gap in the fence round to the door, to the fire barrel and the tarp;
	# outside, along the strip over the collector to the hatch (straight into the list: no trees kept off it)
	for p in [[Vector2(58.5, -132.5), Vector2(57.5, -128.0)], [Vector2(57.5, -128.0), Vector2(57.3, -116.2)], [Vector2(57.3, -116.2), Vector2(59.9, -113.8)],
			[Vector2(60.8, -113.4), Vector2(66.0, -111.8)], [Vector2(66.4, -111.5), Vector2(68.2, -110.3)]]:
		w._street(p[0], p[1], 1.0, "dirt")
	for p in [[Vector2(58.5, -133.5), Vector2(60.6, -145.0)], [Vector2(60.6, -145.0), Vector2(61.0, -200.0)], [Vector2(61.0, -200.0), Vector2(61.6, -237.8)]]:
		w.streets.append([p[0], p[1], 0.9, "dirt"])
	spots.append([Vector2(66.4, -111.5), 2.2])                                  # round the fire barrel

## The camp's asphalt alleys, from the square's centre: [from, to].
func _alleys() -> Array:
	return [[Vector2(-14, 18), Vector2(14, 18)], [Vector2(14, 18), Vector2(14, -20)], [Vector2(14, -20), Vector2(-14, -20)], [Vector2(-14, -20), Vector2(-14, 18)],
		[Vector2(-14, -4), Vector2(-20.5, -4)], [Vector2(14, -4), Vector2(20.5, -4)], [Vector2(0, -20), Vector2(0, -26.5)],
		[Vector2(-14, 18), Vector2(-15.8, 23)], [Vector2(14, -20), Vector2(32.5, -33)], [Vector2(-14, 10), Vector2(-30, 4)]]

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
	_flush()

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
	var dice := _r.state                         # (the camp's own dice: the other places come out the same whatever is done here)
	var n: Node3D = w._node(Vector3.ZERO, 0, "PioneerCamp")
	n.set_meta("label", "Pioneer camp")
	var c := _on(CAMP)
	var brick := Game.mat("Bricks060", 2.6, Color(0.36, 0.32, 0.29))
	var plaster := Game.mat("PaintedPlaster018", 3.0, Color(0.62, 0.66, 0.6))
	var conc := Game.mat("Concrete035", 3.0, Color(0.6, 0.6, 0.57))
	var paint := Game.mat("Rust009", 1.5, Color(0.55, 0.32, 0.26))
	var weathered := {"dirt": 0.7, "moss": 0.6, "sat": 0.65, "bright": 0.85}
	# the dormitories round the square
	var names := ["Camp dormitory 1", "Camp dormitory 2", "Camp canteen"]
	var bs0 := _barracks()
	for i in 3:
		_building(bs0[i][0] * WorldScript_FLAT(), 20.0, 7.0, 5.9, bs0[i][1], plaster, names[i], "barrack_dayz")
	_words(n, Vector3(CAMP.x, c.y + 3.12, CAMP.z - 30 + 3.62), 0.0, "СТОЛОВАЯ", 0.34, Color(0.75, 0.2, 0.12))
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
	# the square: a flagpole with what is left of the flag, the plinth and its pioneer, the fountain
	var pole := c + Vector3(-6, 0, -14)
	w.cyl(n, pole + Vector3(0, 5.5, 0), 0.06, 11.0, w.m_metal, true)
	_camp_flag(n, pole + Vector3(0.05, 10.85, 0), 200.0, Vector2(1.35, 0.9), false, Color(0.62, 0.1, 0.07), 0.0)
	_camp_rope(n, pole, 10.9, 1.1, true)
	var plinth := c + Vector3(0, 0, -15)
	w.box(n, plinth + Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 1.8), conc)
	w.box(n, plinth + Vector3(0, 1.25, 0), Vector3(2.0, 0.1, 2.0), conc, false)
	w.put("boy_rocket", w._o(2.1, "y", {"dirt": 0.4, "moss": 0.3, "bright": 0.9}), plinth + Vector3(0, 1.3, 0), 180.0, false)
	for k in 7:                                  # (its back is a moss scan: a hedge grows round it)
		var a := PI * (0.15 + 0.7 * k / 6.0)
		w.put("bush", w._o(1.6, "y", {"tint": Color(0.95, 0.92, 0.72), "moss": 0.0, "dirt": 0.3}), plinth + Vector3(cos(a) * 2.6, 0, -sin(a) * 2.2), _r.randf() * 360.0, false)
	_words(n, plinth + Vector3(0, 0.75, 0.92), 0.0, "БУДЬ ГОТОВ!", 0.16, Color(0.35, 0.3, 0.25))
	var well := c + Vector3(0, 0, 14)              # the fountain: dry, a vortex where the jet stood
	var segs := 16
	for k in segs:
		var a := TAU * k / segs
		var p := well + Vector3(cos(a), 0, sin(a)) * 5.4
		w.box(n, p + Vector3(0, 0.3, 0), Vector3(0.4, 0.6, 2.2), conc, true, Vector3(0, -rad_to_deg(a), 0))
	w._patch(well, 5.0, Color(0.18, 0.16, 0.13, 0.85), 0.0, 0.05)
	w.cyl(n, well + Vector3(0, 0.5, 0), 0.35, 1.0, conc, false)
	sites["anoms"].append({"kind": "vortex", "pos": well + Vector3(1.6, 0, 1.2), "label": "the camp fountain", "lens": 0.42})    # (its bent light stays in the bowl: the dormitory behind it is left straight)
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
	_camp_speaker(horn)
	# the office by the gate (camp_office: a plastered hut with a tile roof and a tower over its back, at 1.3 times
	# the model's size round a room of 10.6 x 6.9, its door east towards the square): the director's safe
	var oc := Vector3(c.x - 21.0, 0, c.z + 23.5)
	_camp_office(_building(oc, 10.61, 6.88, 7.0, 90.0, plaster, "Camp office", "camp_office"), conc, paint)
	var off := Rect2(oc.x - 3.44, oc.z - 5.3, 6.88, 10.6)        # (its room, in the world: x across, z along)
	_shelter(n, Vector3(oc.x, c.y + 1.5, oc.z), Vector3(6.4, 3.0, 10.0))
	_cache("camp_safe", Vector3(off.position.x + 0.55, 0, off.position.y + 0.7), 90.0, "safe", 0.95, "y", "director's safe", "the pioneer camp",
		[{"kind": "money", "n": 1400}, {"kind": "gun", "id": "val"}, {"kind": "rounds", "cal": "9x39", "n": 40}, {"kind": "item", "name": "Soviet medals"}])
	_paper("camp_log", _on(Vector3(off.position.x + 0.6, 0, off.end.y - 0.8), 0.05), "Senior counsellor's log, Izumrudny", CAMP_LOG)
	_paper("camp_warning", _on(stage + Vector3(-2.2, 0, 4.0), 0.92), "A note under a stone on the stage", CAMP_NOTE, "paper", 0.3)
	# junk of a summer: bikes, a sandbox, a dead counsellor's bag
	# (little moss and dirt on small things: the weathering's moss darkens every face that looks up, near to black)
	w.put("bicycle", w._o(1.7, "x", {"dirt": 0.5, "rust": 0.5, "moss": 0.1}), Vector3(c.x - 15, 0, c.z - 6), 70.0, false, Vector3(0, 0, 1.45))
	w.put("pedalcar", w._o(1.0, "x", {"dirt": 0.5, "moss": 0.1, "bright": 1.2}), Vector3(c.x + 13, 0, c.z + 4), 200.0, false)
	w.put("teddy", w._o(0.4, "y", {"dirt": 0.6, "moss": 0.1}), Vector3(c.x + 17.5, 0, c.z - 5.5), 30.0, false, Vector3(1.3, 0, 0))
	w._playground(Vector3(c.x + 30, 0, c.z + 26), 180.0)
	for k in 6:
		w.put_any([["deadtree2", w.tree_o("deadtree2", 7.0)], ["fallentree", w._o(5.0, "z", {"moss": 1.0, "sink": 0.12})]], Vector3(c.x + _r.randf_range(-40, 40), 0, c.z + _r.randf_range(-40, -32)), _r.randf() * 360.0, false)
	# the ones that knock on the doors at night
	var bs := _barracks()
	sites["guards"].append({"id": "out_camp", "label": "the pioneer camp", "pos": c, "r": 32.0,
		"mobs": [["snork", 4]], "spots": [_on(bs[0][0] + Vector3(6, 0, 3)), _on(bs[1][0] + Vector3(-6, 0, -3)), _on(bs[2][0] + Vector3(-4, 0, 6)), _on(Vector3(off.get_center().x, 0, off.get_center().y))]})
	w._place("out_camp", c, "the pioneer camp \"Izumrudny\"", 40.0)
	_camp_dress(n, c, brick, conc, plaster)
	_r.state = dice

## A building of the city's kind (World.building): a model for its outside, a room inside it,
## furnished by Interiors by its label. (World's dice are kept as they were: the map stays the same.)
func _building(at: Vector3, wd: float, dp: float, h: float, yaw: float, wall: Material, label: String, look: String) -> Node3D:
	var keep: int = w.rng.state
	var b: Node3D = w.building(Vector3(at.x, 0, at.z), wd, dp, h, yaw, wall, label, 0, false, [0.0], look)
	w.rng.state = keep
	for k in b.get_children():                         # no concrete canopy over the door
		if k is MeshInstance3D and k.mesh is BoxMesh and absf(k.position.y - 2.75) < 0.05 and k.position.z > dp / 2.0:
			k.queue_free()
	return b

## The scan's flat patch of ground round a model: drop the triangles that lie low outside `half` (x, z in the
## building's own space), keep the walls and what rises out of the ground.
func _no_patch(b: Node3D, half: Vector2, low: float) -> void:
	for mi in b.get_children():
		if not (mi is MeshInstance3D) or not (mi.mesh is ArrayMesh) or mi.mesh.get_surface_count() == 0 or mi.get_surface_override_material(0) == null:
			continue
		var src: ArrayMesh = mi.mesh
		var out := ArrayMesh.new()
		var mats: Array[Material] = []
		for si in src.get_surface_count():
			var a := src.surface_get_arrays(si)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var inside := false
				for k in 3:
					var q: Vector3 = mi.transform * v[idx[t + k]]
					if q.y > low or (absf(q.x) < half.x and absf(q.z) < half.y):
						inside = true
						break
				if inside:
					keep.append(idx[t])
					keep.append(idx[t + 1])
					keep.append(idx[t + 2])
			if keep.is_empty():
				continue
			a[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mats.append(mi.get_surface_override_material(si))
		mi.mesh = out
		for si in mats.size():
			mi.set_surface_override_material(si, mats[si])

## A few trees grown up inside a clearing since '86: in the band between `inner` and `outer` (half sizes round `c`),
## clear of the buildings (footprints), of `keep_off` ([centre, radius]) and of the paths ([from, to, width]).
func _lone_trees(c: Vector2, inner: Vector2, outer: Vector2, count: int, keep_off: Array, paths: Array) -> void:
	var keep: int = w.rng.state
	var placed := 0
	var tries := 0
	var kinds := ["yard1", "yard2", "yard4", "yardpine", "yard1"]
	while placed < count and tries < count * 20:
		tries += 1
		var d := Vector2(_r.randf_range(-outer.x, outer.x), _r.randf_range(-outer.y, outer.y))
		if absf(d.x) < inner.x and absf(d.y) < inner.y:
			continue
		var p := c + d
		var ok := true
		for f in w.footprints:
			var q: Vector3 = Basis(Vector3.UP, -float(f[2])) * Vector3(p.x - f[0].x, 0, p.y - f[0].z)
			if absf(q.x) < f[1].x + 3.0 and absf(q.z) < f[1].y + 3.0:
				ok = false
				break
		for e in keep_off:
			if ok and p.distance_to(e[0]) < float(e[1]):
				ok = false
		for s in paths:
			if ok and Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p) < float(s[2]) / 2.0 + 2.0:
				ok = false
		if not ok:
			continue
		w._grow_tree(kinds[_r.randi() % kinds.size()], p, _r.randf_range(0.7, 1.05))
		w._trunk_shape(p, 0.28, 6.0)
		placed += 1
	w.rng.state = keep

## A pump set on its concrete plinth: the motor and the pump (water_pump, its pivot in its middle: 1.55 x 1.01 x 1.57,
## the bottom 0.53 below it), `len` long, turned by `yaw`; a riser up to `riser` (the ceiling) if one is given.
func _pump_set(n: Node3D, at: Vector3, len: float, riser := -INF, yaw := 90.0) -> void:
	var conc := Game.mat("Concrete035", 2.0, Color(0.45, 0.45, 0.42))
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var k := len / 1.554
	var plinth := 0.3
	w.box(n, at + Vector3(0, plinth / 2.0, 0), (turn * Vector3(1.554 * k + 0.3, 0, 0)).abs() + Vector3(0, plinth, 0) + (turn * Vector3(0, 0, 1.57 * k + 0.2)).abs(), conc)
	# Soviet machine paint, dark green-grey gone matte, flaking to rust, oily
	w.put("water_pump", w._o(len, "x", {"tint": Color(0.5, 0.6, 0.5), "sat": 0.45, "bright": 0.62, "rust": 0.55, "dirt": 1.0, "moss": 0.0}), at + Vector3(0, plinth, 0), yaw, false)        # (put() stands a model on its lowest point)
	w._solid(at + Vector3(0, plinth + 0.5 * k, 0), (turn * Vector3(1.554 * k, 0, 0)).abs() + Vector3(0, 1.0 * k, 0) + (turn * Vector3(0, 0, 1.2 * k)).abs())
	var paint := Game.mat("Rust009", 1.4, Color(0.34, 0.42, 0.35))
	var iron := Game.mat("Rust009", 1.0, Color(0.42, 0.4, 0.36))
	_coll_decal(n, at + Vector3(0, 0.2, 0), Basis(Vector3.UP, deg_to_rad(yaw + 23.0)), Vector3(1.554 * k + 1.4, 0.9, 1.57 * k + 1.1), "oil")      # years of oil round the plinth
	# the suction: out of the pump's head, a gate valve, an elbow down through the floor
	var r := 0.05 * k + 0.05
	var sy := at.y + plinth + 0.4 * k
	var s := at + turn * Vector3(-0.98 * k, 0, 0)
	_coll_rod(n, Vector3(s.x, at.y - 0.05, s.z), Vector3(s.x, sy + r, s.z), r, paint)
	_coll_rod(n, at + turn * Vector3(-0.98 * k - r, 0, 0) + Vector3(0, sy - at.y, 0), at + turn * Vector3(-0.7 * k, 0, 0) + Vector3(0, sy - at.y, 0), r, paint)
	for f in [Vector3(s.x, at.y + 0.03, s.z), Vector3(s.x, (at.y + sy) / 2.0, s.z)]:
		w.cyl(n, f, r + 0.07, 0.06, iron, false)                                      # bolted flanges
	var valve := at + turn * Vector3(-0.84 * k, 0, 0) + Vector3(0, sy - at.y, 0)
	_coll_rod(n, valve - turn * Vector3(0.07, 0, 0), valve + turn * Vector3(0.07, 0, 0), r + 0.07, iron)
	_coll_rod(n, valve, valve + Vector3(0, 0.32 + r, 0), 0.02, iron)                  # the spindle
	w.put("valve_wheel", w._o(0.36, "x", {"pick": "object 1", "rust": 0.8, "tint": Color(0.55, 0.2, 0.15)}), valve + Vector3(0, 0.33 + r, 0), yaw, false, Vector3(PI / 2.0, 0, 0))
	# a pressure gauge on a stub, its glass gone grey
	var gp := Vector3(s.x, sy - 0.32, s.z)
	var out := turn * Vector3(0, 0, 1)
	_coll_rod(n, gp, gp + out * (r + 0.1), 0.012, iron)
	var dial: MeshInstance3D = w.cyl(n, gp + out * (r + 0.12), 0.075, 0.035, Game.flat(Color(0.12, 0.12, 0.11), 0.5), false)
	dial.basis = Basis(Quaternion(Vector3.UP, out))
	var face: MeshInstance3D = w.cyl(n, gp + out * (r + 0.138), 0.062, 0.004, Game.flat(Color(0.74, 0.71, 0.62), 0.35), false)
	face.basis = dial.basis
	w.box(n, gp + out * (r + 0.142) + Vector3(0, 0.02, 0), Vector3(0.006, 0.05, 0.006), Game.flat(Color(0.5, 0.06, 0.04), 0.6), false)
	if riser > -INF:                              # the delivery pipe, up from the pump's casing through the ceiling
		var p := at + turn * Vector3(-0.45 * k, 0, 0)
		var y0 := at.y + plinth + 0.9 * k
		w.cyl(n, Vector3(p.x, (y0 + riser) / 2.0, p.z), 0.13, riser - y0, paint, true)
		for y in [y0 + 0.4, y0 + 1.6, riser - 0.1]:
			w.cyl(n, Vector3(p.x, y, p.z), 0.21, 0.07, iron, false)                  # flanges
		w.put("valve_wheel", w._o(0.45, "x", {"pick": "", "rust": 0.6}), Vector3(p.x, y0 + 0.9, p.z) + turn * Vector3(0, 0, 0.2), yaw, false, Vector3(PI / 2.0, 0, 0))

## A model drawn with the facade shader (weathered.gdshader, FACADE), so that a room of our own can stand inside it:
## `xf` places the model (world), `frame` is the room's own space (its +z the side with the doors, y up from its floor),
## `inner` hides what lies within |x|, y, |z| of the frame (zero: nothing), `doors` are the x of the holes cut in its +z side.
func _cut_model(n: Node3D, model: String, pick: Dictionary, xf: Transform3D, frame: Transform3D, inner: Vector3, doors: Vector4, opts: Dictionary) -> void:
	if not Kit.has(model):
		return
	var root: Node3D = (load("res://assets/m/%s.glb" % model) as PackedScene).instantiate()
	var parts := []
	Kit._collect(root, Transform3D(), "", pick, parts)
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		n.add_child(mi)
		var at: Transform3D = n.global_transform if n.is_inside_tree() else n.transform
		mi.transform = at.affine_inverse() * xf * (p[1] as Transform3D)
		for si in mi.mesh.get_surface_count():
			var m: ShaderMaterial = Kit.weather(mi.mesh.surface_get_material(si), opts, true)
			m.set_shader_parameter("to_local", frame.affine_inverse())
			m.set_shader_parameter("clip", Vector4(-999, 999, -999, 999))
			m.set_shader_parameter("inner", inner)
			m.set_shader_parameter("doors", doors)
			m.set_shader_parameter("top", 99.0)
			mi.set_surface_override_material(si, m)
	root.free()

static func WorldScript_FLAT() -> Vector3:
	return Vector3(1, 0, 1)

# ============================================================ the derailed train
func _train() -> void:
	_tr.seed = 2214
	_bare = w.ground.blocked
	var n: Node3D = w._node(Vector3.ZERO, 0, "Train")
	n.set_meta("label", "Derailed train")
	var wood := Game.mat("Planks033B", 1.2, Color(0.35, 0.3, 0.26))
	var steel := Game.mat("Rust009", 1.6, Color(0.5, 0.45, 0.4))
	# the bed: ballast heaped on a low bank the whole way, a ditch either side
	_train_bed(n)
	# the line: sleepers bedded in the ballast (only their tops show) and rails, torn up where the train came off
	var sleepers: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var z := -258.0
	while z < 258.0:
		var torn := z > TORN.x and z < TORN.y
		if not torn or _r.randf() < 0.25:
			var p := Vector3(RAIL_X, w.ground.at(RAIL_X, z) + RAIL_BED - 0.02, z)
			sleepers.append(Transform3D(Basis(Vector3.UP, _r.randf_range(-0.04, 0.04) + (0.5 if torn else 0.0)).scaled(Vector3(2.6, 0.14, 0.24)), p))
		z += 0.62 + _r.randf_range(-0.05, 0.05)
	for side in [-0.76, 0.76]:
		for seg in [[-258.0, TORN.x], [TORN.y, 258.0]]:        # (the ground ends at 260; in 40 m lengths, so they're culled)
			var a: float = seg[0]
			while a < seg[1] - 0.01:
				var b := minf(a + 40.0, seg[1])
				var y: float = w.ground.at(RAIL_X, (a + b) / 2.0) + RAIL_TOP - 0.07
				rails.append(Transform3D(Basis().scaled(Vector3(0.08, 0.14, b - a)), Vector3(RAIL_X + side, y, (a + b) / 2.0)))
				a = b
	for k in 5:                                  # rails ripped out and flung: lying along their length, over the bank where they cross it
		var yaw := _r.randf_range(-0.9, 0.9)
		var c := Vector3(RAIL_X + _r.randf_range(-5, 6), 0, WRECK.z - 32 + k * 6.5)
		var along := Vector3(sin(yaw), 0, cos(yaw)) * 5.5
		var ha := _bed_y(c.x - along.x, c.z - along.z)
		var hb := _bed_y(c.x + along.x, c.z + along.z)
		var p := Vector3(c.x, maxf((ha + hb) / 2.0, _bed_y(c.x, c.z)) + 0.05, c.z)
		rails.append(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(hb - ha, 11.0)) * Basis(Vector3.FORWARD, _r.randf_range(-0.3, 0.3)) * Basis().scaled(Vector3(0.08, 0.14, 11.0)), p))
	for k in 4:                                  # spare sections, thrown off the flat wagon
		var q := WRECK + Vector3(_r.randf_range(-7, 7), 0, -30 + k * 6.0)
		var yaw := _r.randf() * 360.0
		var tilt := Vector3(_r.randf_range(-0.2, 0.2), 0, _r.randf_range(-0.3, 0.3))
		w.put("rail_old", w._o(2.6, "x", {"dirt": 0.9, "moss": 0.4}), Vector3(q.x, _bed_y(q.x, q.z), q.z), yaw, false, tilt)
	_train_crash(n, sleepers, rails)
	w._mm(sleepers, w._unit_box(), wood, 40.0)
	w._mm(rails, w._unit_box(), steel, 40.0)
	var rusty := {"dirt": 0.8, "rust": 0.6, "sat": 0.55, "bright": 0.75, "moss": 0.2}
	# the locomotive, on its side in the trees
	w.put("loco_chme3", w._o(17.0, "x", rusty), WRECK + Vector3(9.5, 0, -34), 82.0, true, Vector3(-1.32, 0, 0), 1.1)       # (rolled about its length, onto its side)
	_paper("train_log", _on(WRECK + Vector3(5.6, 0, -28.5), 0.05), "Driver's log, ChME3-2214", TRAIN_LOG)
	# a gondola thrown across, a tank wagon tipped and leaking
	w.put("gondola", w._o(13.8, "x", rusty.merged({"skip": ["Sleepers", "Rails", "Stone", "Power"]})), WRECK + Vector3(2.5, 0, -16), 62.0, true, Vector3(0.14, 0, 0.03))
	# (its 12 m are along the model's z: this rolls it onto its side, and lifts it till the tank rests on the ground, then
	# a little less: it lies half a frame deep in the earth it ploughed up)
	w.put("tank_wagon", w._o(12.0, "z", {"dirt": 0.3, "rust": 0.1, "moss": 0.0, "sat": 0.45, "bright": 0.5}), WRECK + Vector3(-6.5, 0, -2), 108.0, true, Vector3(0, 0, -1.45), 0.97)
	var leak := _on(WRECK + Vector3(-11, 0, -4))
	# (rust and black seepage where it ran out under the tank, clear of the pools: the pools kill the ground round themselves)
	w._patch(_on(Vector3(199.8, 0, -36.6)), 1.9, Color(0.13, 0.075, 0.03, 0.85), 0.0, 0.05)
	_light(n, leak + Vector3(0, 0.5, 0), Color(0.62, 0.85, 0.18), 0.35, 6.0, false, false)
	for e in [Vector3(-12.5, 0, -6.5), Vector3(-10.5, 0, 1.5)]:
		sites["anoms"].append({"kind": "acid", "pos": _on(WRECK + e), "label": "the leaking tank wagon", "dress": true, "look": ACID_LOOK})
	sites["arts"].append({"id": "train_acid", "art": "thorns", "pos": _on(WRECK + Vector3(-12.0, 0, -2.0)), "where": "the leaking tank wagon"})
	_train_tank(n)
	# the second gondola, still on the rails: its load is hot
	var hot := WRECK + Vector3(0, 0, 8)
	w.put("gondola", w._o(13.8, "x", rusty.merged({"skip": ["Sleepers", "Rails", "Stone", "Power"]})), hot, 90.0, true, Vector3.ZERO, RAIL_TOP)
	for k in 5:
		var q := hot + Vector3(_r.randf_range(2.2, 4.5) * (1.0 if k % 2 == 0 else -1.0), 0, _r.randf_range(-6, 6))
		w.put_any([["debris", w._o(2.0, "x", {"dirt": 1.0, "rust": 0.8})], ["rubble1", w._o(1.8, "x", {"dirt": 1.0})], ["barrels", w._o(0.9, "y", {"rust": 0.8, "pick": "barrel_OLD"})]], Vector3(q.x, _bed_y(q.x, q.z) - 0.05, q.z), _r.randf() * 360.0, false)
	w.put("radsign2", w._o(2.0, "y"), hot + Vector3(-4.2, 0, -7.5), 200.0, false)
	w._place("out_train_hot", _on(hot + Vector3(-3.5, 0, 0)), "the hot gondola", 10.0, 1.3)
	_train_hot(n, hot)
	# the sealed army wagon
	_army_wagon(n, WRECK + Vector3(0, 0, 24))
	sites["guards"].append({"id": "out_train", "label": "the derailed train", "pos": _on(WRECK), "r": 34.0,
		"mobs": [["dog", 5]], "spots": [_on(WRECK + Vector3(-6, 0, -20)), _on(WRECK + Vector3(7, 0, 14)), _on(WRECK + Vector3(-5, 0, 30))]})
	w._place("out_train", _on(WRECK), "the derailed train", 40.0)
	_train_dress(n)
	_train_life(n)
	w.ground.blocked = _bare               # (no grass on the bank or in the dead ground: the plants are sown after this)

## A covered steel wagon on the rails, its side door slid half open; inside, the lead containers
## and the escort's crate. Very hot in there.
func _army_wagon(parent: Node3D, at: Vector3) -> void:
	var g: float = w.ground.at(at.x, at.z)
	var n: Node3D = w._node(Vector3(at.x, g, at.z), 0, "ArmyWagon")
	n.reparent(parent)
	var body := Game.mat("Rust009", 1.6, Color(0.36, 0.40, 0.31))
	# the outside is a covered wagon (army_boxcar: 143 x 171 x 609 units, its floor at 46, its walls at x ±64.5 up to 165,
	# its ribs out to ±69.3, the door in the middle of each side), its door hole cut in the east side by the facade shader
	var s := 0.0227
	var fl := RAIL_TOP + 46.0 * s                 # the floor, over the frame (the wheels stand on the rails' tops)
	var L := 12.3
	var W := 2.75                                 # the plain walls inside, just within the model's
	var H := 2.5
	var frame := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(at.x, g + fl, at.z))     # its +z is the door side (east)
	_cut_model(n, "army_boxcar", {"skip": ["Object_6"]}, Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(at.x, g + RAIL_TOP + 1.45 * s, at.z + 0.94 * s)),
		frame, Vector3(0, 0, 64.5 * s), Vector4(0, 999, 999, 999), {"dirt": 0.9, "rust": 0.7, "moss": 0.2, "sat": 0.6, "bright": 0.9})
	w.box(n, Vector3(0, fl - 0.1, 0), Vector3(W, 0.2, L), Game.mat("Planks037A", 1.4, Color(0.4, 0.36, 0.3)))
	w._solid(Vector3(at.x, g + (RAIL_BED + fl) / 2.0, at.z), Vector3(W, fl - RAIL_BED, L))       # (nothing crawls under it)
	var t := 0.08
	var door := Vector2(-1.3, 1.3)                # z along the east side
	w.box(n, Vector3(-W / 2, fl + H / 2, 0), Vector3(t, H, L), body)                                             # west side
	w.box(n, Vector3(W / 2, fl + H / 2, (-L / 2 + door.x) / 2), Vector3(t, H, door.x + L / 2), body)            # east side, either side of the door
	w.box(n, Vector3(W / 2, fl + H / 2, (door.y + L / 2) / 2), Vector3(t, H, L / 2 - door.y), body)
	w.box(n, Vector3(69.3 * s + 0.06, fl + 1.3, door.y + 1.0), Vector3(t, 2.6, 2.0), body)                      # the door, slid along outside
	for e in [-L / 2, L / 2]:
		w.box(n, Vector3(0, fl + H / 2, e), Vector3(W + t, H, t), body)
	w.box(n, Vector3(0, fl + H + 0.05, 0), Vector3(W, 0.1, L), body)
	var side := 69.3 * s + 0.02                   # (the stencils on the ribs' faces)
	_words(n, Vector3(side, fl + 1.9, -4.2), 90.0, "СОБСТВЕННОСТЬ МО СССР", 0.22, Color(0.85, 0.82, 0.7), false, 4.0)
	_words(n, Vector3(side, fl + 1.2, -4.2), 90.0, "ОСОБЫЙ ГРУЗ\nНЕ ВСКРЫВАТЬ", 0.26, Color(0.8, 0.15, 0.1), false, 3.0)
	_words(n, Vector3(-side, fl + 1.9, 0), -90.0, "СОБСТВЕННОСТЬ МО СССР", 0.22, Color(0.85, 0.82, 0.7), false, 4.0)
	# steps of crates and a plank up to the door
	var out := Vector3(at.x + W / 2 + 2.9, g + 0.02, at.z)          # (from the ditch, past the bank's foot)
	w._ramp(out, Vector3(at.x + W / 2 - 0.05, g + fl, at.z), 1.9, Game.mat("Planks037A", 1.4, Color(0.45, 0.4, 0.33)), 5, false, true)
	# inside: lead containers, one split open and glowing, the lieutenant, his crate
	var lead := Game.flat(Color(0.22, 0.23, 0.24), 0.5, 0.0)
	for e in [[-0.6, -5.3], [0.55, -5.1], [-0.6, -3.4], [0.55, 5.1], [-0.6, 5.3]]:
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

# ---- the railway's bed, and what the crash left on it

## The bank's height over the ground, by distance from the rails' middle: ballast, its slope, the ditch, the lip of
## earth thrown up out of it.
const BANK := [[0.0, RAIL_BED], [2.5, RAIL_BED], [3.75, 0.08], [4.15, 0.0], [5.2, 0.02], [5.8, 0.17], [6.9, 0.0]]

## The surface there: the top of the ballast or ditch where the line runs, else the ground.
func _bed_y(x: float, z: float) -> float:
	var g: float = w.ground.at(x, z)
	if absf(z) > 258.0:
		return g
	var d := absf(x - RAIL_X)
	for i in BANK.size() - 1:
		var b: Array = BANK[i + 1]
		if d <= b[0]:
			var a: Array = BANK[i]
			return g + lerpf(a[1], b[1], (d - a[0]) / (b[0] - a[0]))
	return g

## A bank of ballast the whole length of the line (on the levelled strip plan() keeps for it), the sleepers bedded in
## it; a ditch either side with a lip of earth. 40 m pieces, walked on through boxes along the top and the slopes.
## Nothing grows on the ballast; weeds come up at its foot.
func _train_bed(n: Node3D) -> void:
	var ballast := Game.mat("Rocks006", 0.9, Color(0.7, 0.67, 0.62)).duplicate() as StandardMaterial3D
	ballast.vertex_color_use_as_albedo = true
	var earth := Game.mat("Ground067", 3.0, Color(0.92, 0.88, 0.82)).duplicate() as StandardMaterial3D
	earth.vertex_color_use_as_albedo = true
	var noise := FastNoiseLite.new()
	noise.seed = 2214
	noise.frequency = 0.07
	var toe := Color(0.52, 0.49, 0.43)
	var slope := Color(0.66, 0.63, 0.58)
	var edge := Color(0.76, 0.74, 0.7)
	var shoulder := Color(0.72, 0.69, 0.64)
	var rust := Color(0.62, 0.52, 0.42)              # (under the rails: rust and oil dripped for fifty years)
	var mid := Color(0.58, 0.51, 0.43)
	var bed := [[-4.15, -0.06, toe], [-3.75, 0.08, slope], [-2.5, RAIL_BED, edge], [-1.45, RAIL_BED, shoulder], [-0.76, RAIL_BED + 0.01, rust],
		[0.0, RAIL_BED + 0.02, mid], [0.76, RAIL_BED + 0.01, rust], [1.45, RAIL_BED, shoulder], [2.5, RAIL_BED, edge], [3.75, 0.08, slope], [4.15, -0.06, toe]]
	var dry := Color(0.6, 0.56, 0.49)
	var damp := Color(0.38, 0.35, 0.29)
	var lip := Color(0.66, 0.61, 0.52)
	var east := [[4.0, -0.03, dry], [4.5, 0.015, damp], [5.2, 0.02, damp], [5.8, 0.17, lip], [6.9, -0.04, lip]]
	var west := []
	for i in range(east.size() - 1, -1, -1):
		west.append([-east[i][0], east[i][1], east[i][2]])
	# coal dust and soot where the wreck lies across it, oil under the tank wagon, the hot gondola's spill
	var soot := [[Vector2(204.8, -46.0), 6.5, 0.35], [Vector2(210.0, -61.0), 5.5, 0.45], [Vector2(203.5, -33.5), 3.0, 0.55], [Vector2(203.4, -22.0), 2.6, 0.5]]
	var z0 := -258.0
	while z0 < 257.9:
		var z1 := minf(z0 + 40.0, 258.0)
		_train_strip(n, bed, z0, z1, ballast, noise, soot, 0.08)
		_train_strip(n, east, z0, z1, earth, noise, [], 0.0)
		_train_strip(n, west, z0, z1, earth, noise, [], 0.0)
		var zc := (z0 + z1) / 2.0
		var g: float = w.ground.at(RAIL_X, zc)
		w._solid(Vector3(RAIL_X, g + RAIL_BED - 0.3, zc), Vector3(5.0, 0.6, z1 - z0))
		for s in [-1.0, 1.0]:
			var top := Vector3(RAIL_X + s * 2.5, g + RAIL_BED, zc)
			var foot := Vector3(RAIL_X + s * 3.95, g + 0.03, zc)
			var tilt := Basis(Vector3.BACK, atan2(foot.y - top.y, foot.x - top.x) if s > 0 else atan2(top.y - foot.y, top.x - foot.x))
			w._solid((top + foot) / 2.0 - tilt.y * 0.15, Vector3(top.distance_to(foot) + 0.1, 0.3, z1 - z0), tilt)
		z0 = z1
	for e in [[-258.0, -1.0], [258.0, 1.0]]:           # its ends, at the map's edge
		_train_cap(n, bed, e[0], e[1], ballast)
	_train_bare(Vector2(RAIL_X, 0.0), Vector2(3.0, 258.0))
	# weeds at its foot, puddles in the ditches
	var g2 := {"shadow": false, "gi": false, "grass": true, "bright": 1.0, "sway": true, "moss": 0.0, "dirt": 0.25, "sat": 0.75}
	var plants: Array = []
	for k in ["Grass tall high/", "Grass tall low/", "Grass tall low_001/", "Grass main dry/"]:
		plants.append(Kit.item("grasspack", {"pick": k, "size": 0.95 if "high" in k else (0.6 if "tall" in k else 0.42), "range": 60.0}.merged(g2)))
	for k in ["Lactuca_001", "Lactuca_002", "Dandelion_001", "Plantain_002"]:
		plants.append(Kit.item("undergrowth", {"pick": k, "range": 32.0}.merged(g2)))
	var z := -256.0
	while z < 256.0:
		z += _tr.randf_range(0.5, 2.0)
		if absf(z - 72.3) < 11.0 or (z > 112.0 and z < 158.0) or (z > -36.0 and z < 2.0):    # the crossing, the halt, the dead ground
			continue
		for s in [-1.0, 1.0]:
			if noise.get_noise_1d(z * 0.6 + s * 40.0) < -0.3:
				continue                                  # (bare stretches)
			var x: float = RAIL_X + s * _tr.randf_range(3.8, 4.9)
			var it: Dictionary = plants[_tr.randi() % plants.size()]
			if it["ok"]:
				Kit.place(it, Vector3(x, _bed_y(x, z) - 0.03, z), _tr.randf() * 360.0, _tr.randf_range(0.7, 1.35))
	for k in 7:
		var pz := _tr.randf_range(-250.0, 250.0)
		if absf(pz - 72.3) > 12.0 and (pz < 112.0 or pz > 158.0) and (pz < -80.0 or pz > 4.0):
			var s := 1.0 if _tr.randf() < 0.5 else -1.0
			_pool(n, Vector3(RAIL_X + s * 4.75, w.ground.at(RAIL_X + s * 4.75, pz) + 0.035, pz), Vector2(0.9, _tr.randf_range(2.0, 6.0)))

## A strip along the line from z0 to z1: `prof` across it ([x from the middle, height, colour], x rising), a row every
## 2 m (1 m where the wreck ploughed it, `rough` m lumpy there). `soot`: [[centre, radius, darkest]] dark patches.
func _train_strip(n: Node3D, prof: Array, z0: float, z1: float, m: Material, noise: FastNoiseLite, soot: Array, rough: float) -> void:
	var rows: Array = []
	var z := z0
	while true:
		var torn := z > TORN.x - 6.0 and z < TORN.y
		var shade := 0.92 + 0.16 * noise.get_noise_1d(z)
		var row: Array = []
		for p in prof:
			var x: float = RAIL_X + p[0]
			var y: float = w.ground.at(x, z) + p[1]
			if torn and rough > 0.0 and absf(p[0]) < 3.9:
				y += noise.get_noise_2d(x * 3.0, z * 1.3) * rough - rough * 0.4       # (ploughed: lumpy, lower)
			var c: Color = p[2] * (shade + 0.08 * noise.get_noise_2d(x * 9.0, z * 0.6))
			for s in soot:
				var k := clampf(1.0 - Vector2(x, z).distance_to(s[0]) / float(s[1]), 0.0, 1.0)
				c *= lerpf(1.0, s[2], smoothstep(0.0, 0.6, k))
			c.a = 1.0
			row.append([Vector3(x, y, z), c])
		rows.append(row)
		if z >= z1:
			break
		z = minf(z + (1.0 if torn else 2.0), z1)
	_train_rows(n, rows, m)

## A mesh from rows of [point, colour]: each row across (left to right seen along it), the rows one after another.
## Faces up.
func _train_rows(n: Node3D, rows: Array, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: int = (rows[0] as Array).size()
	for row in rows:
		for v in row:
			st.set_color(v[1])
			st.add_vertex(v[0])
	for r in rows.size() - 1:
		for i in cols - 1:
			var a := r * cols + i
			for k in [a, a + 1, a + cols + 1, a, a + cols + 1, a + cols]:
				st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	n.add_child(mi)
	return mi

## The bank's cut end at z, facing `dir` (+1: +z).
func _train_cap(n: Node3D, prof: Array, z: float, dir: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(RAIL_X, w.ground.at(RAIL_X, z) - 0.1, z)
	for i in prof.size() - 1:
		var a := Vector3(RAIL_X + prof[i][0], w.ground.at(RAIL_X + prof[i][0], z) + prof[i][1], z)
		var b := Vector3(RAIL_X + prof[i + 1][0], w.ground.at(RAIL_X + prof[i + 1][0], z) + prof[i + 1][1], z)
		for v in ([c, a, b] if dir > 0.0 else [c, b, a]):
			st.set_color(prof[i][2])
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	n.add_child(mi)

## Marks the ground as built on (Ground.blocked) so no grass is sown there: a box (half size), or a ragged disc (half.x).
func _train_bare(c: Vector2, half: Vector2, disc := false) -> void:
	var M := Ground.M
	var H := float(Ground.HALF)
	var ext := Vector2(half.x, half.x) * 1.2 if disc else half
	for iz in range(maxi(0, int((c.y - ext.y + H) * 2.0)), mini(M, int((c.y + ext.y + H) * 2.0) + 1)):
		for ix in range(maxi(0, int((c.x - ext.x + H) * 2.0)), mini(M, int((c.x + ext.x + H) * 2.0) + 1)):
			var p := Vector2(ix * 0.5 - H + 0.25, iz * 0.5 - H + 0.25)
			if disc and p.distance_to(c) > half.x * (0.85 + 0.3 * w.ragged_edge(p * 3.0)):
				continue
			if not disc and (absf(p.x - c.x) > half.x or absf(p.y - c.y) > half.y):
				continue
			_bare[iz * M + ix] = 1

## A stain on the ground (World._patch), its ragged edge from the train's own dice, not World's.
func _train_stain(c: Vector3, r: float, col: Color, up := 0.05) -> void:
	var keep: int = w.rh.state
	w.rh.seed = _tr.randi()
	w._patch(c, r, col, 0.0, up)
	w.rh.state = keep

## A heap (coal, earth, ballast) on whatever is under it: ragged, rounded, its edge sunk. rx along `yaw` (rad).
func _train_heap(n: Node3D, c: Vector2, rx: float, rz: float, h: float, yaw: float, m: Material) -> void:
	var A := 16
	var R := 5
	var jag: Array[float] = []
	for j in A:
		jag.append(_tr.randf_range(0.78, 1.18))
	var bs := Basis(Vector3.UP, yaw)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.add_vertex(Vector3(c.x, _bed_y(c.x, c.y) + h, c.y))
	for k in range(1, R + 1):
		var f := float(k) / R
		for j in A:
			var a := TAU * j / A
			var l := bs * Vector3(cos(a) * rx, 0, sin(a) * rz) * f * lerpf(1.0, jag[j], f)
			var x := c.x + l.x
			var z := c.y + l.z
			var y := _bed_y(x, z) + h * pow(1.0 - f * f, 0.75) * (1.0 + 0.2 * _tr.randf_range(-1.0, 1.0) * f) - 0.07 * f * f
			st.add_vertex(Vector3(x, y, z))
	for j in A:
		for k in [0, 1 + j, 1 + (j + 1) % A]:
			st.add_index(k)
	for k in R - 1:
		for j in A:
			var i0 := 1 + k * A + j
			var i1 := 1 + k * A + (j + 1) % A
			for q in [i0, i0 + A, i1 + A, i0, i1 + A, i1]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	n.add_child(mi)

## A gouge where something heavy slid along pts (x, z): a churned trough between banks of earth it pushed up,
## growing as it went, the earth heaped at its end if `heap`.
func _train_furrow(n: Node3D, pts: Array, wd: float, m: Material, heap_m: Material, heap := true) -> void:
	var path: Array[Vector2] = []
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var k := maxi(1, int(a.distance_to(b) / 0.8))
		for j in k:
			path.append(a.lerp(b, float(j) / k))
	path.append(pts[-1])
	var hw := wd / 2.0
	var prof := [[-hw - 1.2, -0.05, 0.66], [-hw - 0.45, 0.34, 0.62], [-hw, 0.1, 0.45], [-hw * 0.4, 0.04, 0.33], [0.0, 0.02, 0.3],
		[hw * 0.4, 0.04, 0.33], [hw, 0.1, 0.45], [hw + 0.45, 0.34, 0.62], [hw + 1.2, -0.05, 0.66]]
	var rows: Array = []
	for i in path.size():
		var d := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var u := Vector3.UP.cross(Vector3(d.x, 0, d.y))
		var grow := clampf(float(i) / (path.size() - 1) * 1.6, 0.25, 1.0)
		var row: Array = []
		for p in prof:
			var q := Vector3(path[i].x, 0, path[i].y) + u * float(p[0]) * (0.7 + 0.3 * grow)
			var hgt: float = p[1] * (grow if p[1] > 0.05 else 1.0) * _tr.randf_range(0.8, 1.2)
			row.append([Vector3(q.x, _bed_y(q.x, q.z) + hgt, q.z), Color(p[2], p[2] * 0.94, p[2] * 0.84)])
		rows.append(row)
	_train_rows(n, rows, m)
	if heap:
		var e: Vector2 = pts[-1]
		var d2: Vector2 = (e - (pts[-2] as Vector2)).normalized()
		_train_heap(n, e + d2 * 0.6, wd * 0.75, 1.2, 0.6, atan2(-d2.x, -d2.y), heap_m)

## A box from a to b, wd wide and ht high, upright as far as it can be (for MultiMeshes of the unit box).
func _train_bar(a: Vector3, b: Vector3, wd: float, ht: float) -> Transform3D:
	var along := b - a
	var z := along.normalized()
	var x := Vector3.UP.cross(z)
	x = (x if x.length() > 0.01 else Vector3.RIGHT).normalized()
	var y := z.cross(x)
	return Transform3D(Basis(x * wd, y * ht, z * along.length()), (a + b) / 2.0)

## A rail bent and curled off the bed: 0.7 m lengths, each turned (`turn` rad, left positive) and lifted a little more.
func _train_curl(rails: Array[Transform3D], at: Vector3, head: Vector3, segs: int, turn: float, lift: float) -> void:
	var p := at
	var d := head.normalized()
	for i in segs:
		var ax := d.cross(Vector3.UP)
		if ax.length() > 0.05:
			d = (Basis(Vector3.UP, turn) * Basis(ax.normalized(), lift) * d).normalized()
		var q := p + d * 0.7
		rails.append(_train_bar(p, q, 0.08, 0.14))
		p = q

## Not within r of any of the segments [a, b, r] (x, z).
func _train_clear(p: Vector2, keep_off: Array) -> bool:
	for k in keep_off:
		var a: Vector2 = k[0]
		var b: Vector2 = k[1]
		var t := clampf((p - a).dot(b - a) / maxf(0.001, (b - a).length_squared()), 0.0, 1.0)
		if p.distance_to(a.lerp(b, t)) < float(k[2]):
			return false
	return true

## Where the train came off: the rails' torn ends curled up, sleepers broken and thrown about, the trench the
## locomotive ploughed, scorched ground round it, the coal the thrown gondola spilled.
func _train_crash(n: Node3D, sleepers: Array[Transform3D], rails: Array[Transform3D]) -> void:
	var y := RAIL_TOP - 0.07
	_train_curl(rails, Vector3(RAIL_X - 0.76, y, TORN.y), Vector3.FORWARD, 9, 0.1, 0.07)       # (FORWARD: -z, the way it ran)
	_train_curl(rails, Vector3(RAIL_X + 0.76, y, TORN.y), Vector3.FORWARD, 5, -0.06, 0.12)
	_train_curl(rails, Vector3(RAIL_X - 0.76, y, TORN.x), Vector3.BACK, 6, -0.12, 0.07)
	_train_curl(rails, Vector3(RAIL_X + 0.76, y, TORN.x), Vector3.BACK, 8, 0.08, -0.025)
	# (the wagons and the locomotive lie here: nothing under them)
	var keep_off := [[Vector2(204.3, -39.9), Vector2(210.7, -52.1), 1.9], [Vector2(214.5, -72.5), Vector2(214.5, -55.5), 2.3],
		[Vector2(192.8, -30.2), Vector2(204.2, -33.8), 2.0], [Vector2(201.7, -57.9), Vector2(210.5, -56.0), 0.6]]
	var placed := 0
	var tries := 0
	while placed < 40 and tries < 500:
		tries += 1
		var p := Vector2(_tr.randf_range(197.5, 213.0), _tr.randf_range(TORN.x - 4.0, TORN.y + 1.0))
		if not _train_clear(p, keep_off):
			continue
		placed += 1
		var yaw := _tr.randf() * TAU
		if _tr.randf() < 0.35:                      # snapped in two
			for h in [-1.0, 1.0]:
				var l := _tr.randf_range(0.9, 1.3)
				var bs := Basis(Vector3.UP, yaw + _tr.randf_range(-0.6, 0.6))
				var c := Vector3(p.x, 0, p.y) + bs * Vector3(h * (l / 2.0 + _tr.randf_range(0.05, 0.6)), 0, 0)
				sleepers.append(Transform3D((bs * Basis(Vector3.BACK, _tr.randf_range(-0.12, 0.12))).scaled_local(Vector3(l, 0.14, 0.24)), Vector3(c.x, _bed_y(c.x, c.z) + 0.03, c.z)))
		else:
			var lift := _tr.randf_range(0.05, 0.3) if _tr.randf() < 0.4 else 0.0     # (one end on another, or on the rubble)
			var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, lift) * Basis(Vector3.RIGHT, _tr.randf_range(-0.15, 0.15))
			sleepers.append(Transform3D(bs.scaled_local(Vector3(2.6, 0.14, 0.24)), Vector3(p.x, _bed_y(p.x, p.y) + 0.03 + sin(lift) * 1.1, p.y)))
	var earth := Game.mat("Ground067", 3.0, Color(0.92, 0.88, 0.82)).duplicate() as StandardMaterial3D
	earth.vertex_color_use_as_albedo = true
	var clod := Game.mat("Ground067", 2.0, Color(0.5, 0.46, 0.4))
	# the locomotive went off to the east and slid on, ploughing a trench to where it lies
	_train_furrow(n, [Vector2(208.0, -36.0), Vector2(211.0, -42.0), Vector2(213.6, -48.5), Vector2(214.2, -54.2)], 2.6, earth, clod)
	for e in [[Vector3(212.0, 0, -60.5), 4.2], [Vector3(216.8, 0, -66.0), 3.6], [Vector3(211.0, 0, -69.5), 3.0], [Vector3(217.0, 0, -58.0), 2.4]]:
		_train_stain(_on(e[0]), e[1], Color(0.035, 0.032, 0.028, 0.88))
	for e in [Vector3(211.3, 0, -62.5), Vector3(217.6, 0, -64.0), Vector3(212.2, 0, -68.0)]:
		w.put("sticks", w._o(0.9, "x", {"tint": Color(0.09, 0.08, 0.07), "moss": 0.0}), e, _tr.randf() * 360.0, false)
	# the thrown gondola's coal, spilled out of its low side onto the ballast, lumps of it further off
	var coal := Game.mat("Gravel024", 0.7, Color(0.2, 0.2, 0.21))
	var d := Vector2(0.469, -0.883)                  # (along it)
	for e in [[-5.0, 2.2, 1.3, 0.5], [-2.0, 1.8, 1.2, 0.42], [1.2, 2.0, 1.4, 0.55], [4.0, 1.4, 1.0, 0.35]]:
		var c := Vector2(207.5, -46.0) + d * float(e[0]) + Vector2(-0.883, -0.469) * 2.7
		_train_heap(n, c, e[1], e[2], e[3], atan2(-d.y, d.x), coal)
	for e in [Vector3(201.6, 0, -47.5), Vector3(206.4, 0, -53.2)]:
		w.put("rubble1", w._o(1.5, "x", {"tint": Color(0.1, 0.1, 0.1), "dirt": 1.0}), Vector3(e.x, _bed_y(e.x, e.z) - 0.05, e.z), _tr.randf() * 360.0, false)

## The tank wagon: earth and ballast it shoved up against its sides as it went over, the scrape it slid along, a bogie
## torn off it, the ground the acid killed round the pools.
func _train_tank(n: Node3D) -> void:
	var clod := Game.mat("Ground067", 2.0, Color(0.5, 0.46, 0.4))
	var stones := Game.mat("Rocks006", 0.9, Color(0.5, 0.48, 0.44))
	var u := Vector2(0.951, -0.309)                  # (along it: its 12 m lie across the line)
	var north := Vector2(0.309, 0.951)               # (its frame and the stumps of its bogies face this way)
	var c := Vector2(198.5, -32.0)
	var yaw := atan2(-u.y, u.x)
	for e in [[0.5, 1.95, clod, 0.8], [3.6, 2.0, stones, 0.7], [-2.0, -1.95, clod, 0.7], [2.2, -2.0, stones, 0.6]]:
		_train_heap(n, c + u * float(e[0]) + north * float(e[1]), 2.1, 1.0, e[3], yaw, e[2])
	var earth := Game.mat("Ground067", 3.0, Color(0.92, 0.88, 0.82)).duplicate() as StandardMaterial3D
	earth.vertex_color_use_as_albedo = true
	_train_furrow(n, [Vector2(203.2, -38.9), Vector2(200.8, -38.0), Vector2(198.9, -37.1)], 2.0, earth, clod, false)
	_train_bogie(n, Vector3(199.4, 0, -25.4), 0.6)
	for p in [Vector2(192.5, -36.5), Vector2(194.5, -28.5)]:          # (the two pools: sites.gd makes them)
		_train_bare(p, Vector2(5.4, 0.0), true)
		for k in 5:
			var a := _tr.randf() * TAU
			var q: Vector2 = p + Vector2(cos(a), sin(a)) * _tr.randf_range(3.9, 5.6)
			if q.distance_to(Vector2(194.5, -28.5)) > 3.8 and q.distance_to(Vector2(192.5, -36.5)) > 3.8:
				w.put("drygrass", w._o(_tr.randf_range(0.4, 0.65), "y", {"tint": Color(0.13, 0.11, 0.08), "moss": 0.0, "dirt": 1.0}), Vector3(q.x, 0, q.y), _tr.randf() * 360.0, false)

## A bogie torn off and lying upside down: two wheelsets, side frames, the bolster.
func _train_bogie(parent: Node3D, at: Vector3, yaw: float) -> void:
	var g := _on(at)
	var n: Node3D = w._node(g + Vector3(0, 1.0, 0), rad_to_deg(yaw), "Bogie")       # (its bolster's edge just in the ground)
	n.reparent(parent)
	n.rotation.x = PI - 0.22                         # (over, and a little on its side)
	var steel := Game.mat("Rust009", 1.2, Color(0.4, 0.33, 0.27))
	for x in [-0.925, 0.925]:
		var axle: MeshInstance3D = w.cyl(n, Vector3(x, 0.475, 0), 0.08, 1.9, steel, false)
		axle.rotation.x = PI / 2.0
		for z in [-0.76, 0.76]:
			var wheel: MeshInstance3D = w.cyl(n, Vector3(x, 0.475, z), 0.475, 0.13, steel, false)
			wheel.rotation.x = PI / 2.0
	for z in [-1.0, 1.0]:
		w.box(n, Vector3(0, 0.56, z), Vector3(2.9, 0.32, 0.2), steel, false)
	w.box(n, Vector3(0, 0.74, 0), Vector3(0.48, 0.36, 2.5), steel, false)
	w._solid(g + Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 2.4), Basis(Vector3.UP, yaw))

## The hot gondola: a green glow over its load and from the lumps it spilled, dead grey ground round it, warnings
## (trefoils, the army's sign, one painted by hand), a soldier who came too close, its coupling torn and bent.
func _train_hot(n: Node3D, hot: Vector3) -> void:
	_light(n, Vector3(hot.x, RAIL_TOP + 5.0, hot.z), Color(0.45, 1.0, 0.3), 0.7, 9.0, false, false)
	var coal := Game.mat("Gravel024", 0.7, Color(0.2, 0.2, 0.21))
	_train_heap(n, Vector2(203.1, -25.0), 1.3, 0.8, 0.3, 0.1, coal)
	_train_heap(n, Vector2(203.3, -18.8), 0.9, 0.7, 0.24, -0.2, coal)
	var lump := Game.flat(Color(0.3, 0.6, 0.22), 0.6, 0.9)
	for k in 8:
		var a := _tr.randf_range(1.6, 4.7)              # (round the heaps' west side, where they show)
		var p := Vector2(203.1, -25.0 if k < 5 else -18.8) + Vector2(cos(a) * 1.15, sin(a) * 0.75) * _tr.randf_range(1.1, 1.6)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = _tr.randf_range(0.05, 0.11)
		sm.height = sm.radius * 1.4
		sm.radial_segments = 6
		sm.rings = 3
		mi.mesh = sm
		mi.material_override = lump
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(p.x, _bed_y(p.x, p.y) + 0.06, p.y)
		n.add_child(mi)
	_light(n, Vector3(202.6, RAIL_BED + 0.5, -24.6), Color(0.45, 1.0, 0.3), 0.25, 3.0, false, false)
	# the dead ground: no plants, grey dust, two dead trees at its edge
	_train_bare(Vector2(206.0, -20.0), Vector2(10.0, 0.0), true)
	_train_stain(_on(Vector3(207.5, 0, -20.0)), 8.5, Color(0.47, 0.47, 0.45, 0.72), 0.04)
	_train_stain(_on(Vector3(200.2, 0, -16.5)), 3.8, Color(0.47, 0.47, 0.45, 0.65), 0.04)
	for e in [["deadtree5", Vector3(215.0, 0, -12.0), 6.5], ["deadtree2", Vector3(196.6, 0, -12.6), 5.5]]:
		w.put(e[0], w.tree_o(e[0], e[2]), e[1], _tr.randf() * 360.0, false)
		w._solid(_on(e[1]) + Vector3(0, 1.5, 0), Vector3(0.4, 3.0, 0.4))
	for k in 7:
		var a := _tr.randf() * TAU
		var q := Vector2(206.0, -20.0) + Vector2(cos(a) * 9.0, sin(a) * 9.0) * _tr.randf_range(0.85, 1.1)
		if absf(q.x - RAIL_X) > 4.5:
			w.put("drygrass", w._o(_tr.randf_range(0.4, 0.6), "y", {"tint": Color(0.38, 0.36, 0.33), "moss": 0.0, "dirt": 1.0}), Vector3(q.x, 0, q.y), _tr.randf() * 360.0, false)
	# warnings
	for e in [[Vector3(199.0, 0, -15.5), -90.0], [Vector3(211.8, 0, -28.0), 90.0]]:
		w.put("radsign", w._o(1.6, "y"), e[0], e[1], false)
		w._solid(_on(e[0]) + Vector3(0, 1.0, 0), Vector3(0.15, 2.0, 0.15))
	_train_trefoil(n, _on(Vector3(200.7, 0, -27.3)), -100.0, 0.42, true, 0.06)
	_train_trefoil(n, _on(Vector3(210.5, 0, -14.6)), 80.0, 0.42, true, -0.08)
	_train_trefoil(n, Vector3(208.4, _bed_y(208.4, -30.4), -30.4), 180.0, 0.38, true, 0.1)
	_train_trefoil(n, Vector3(hot.x - 1.34, RAIL_TOP + 2.9, hot.z - 4.0), -90.0, 0.5, false)
	var red := Color(0.6, 0.07, 0.05)
	_words(n, Vector3(hot.x - 1.36, RAIL_TOP + 2.2, hot.z + 1.5), -90.0, "НЕ ПОДХОДИТЬ!", 0.34, red, true, 3.4)
	_words(n, Vector3(hot.x + 1.36, RAIL_TOP + 2.3, hot.z - 1.0), 90.0, "ФОНИТ!\nНЕ ПОДХОДИТЬ", 0.3, red, true, 3.0)
	var board: Node3D = w._node(_on(Vector3(200.3, 0, -22.6)), -90.0, "Board")        # a plank on a stake, painted by hand
	board.reparent(n)
	board.rotation.z = 0.12
	w.cyl(board, Vector3(0, 0.55, -0.05), 0.04, 1.5, Game.mat("Planks033B", 1.0, Color(0.36, 0.32, 0.28)), false)
	w.box(board, Vector3(0, 1.05, 0), Vector3(1.2, 0.5, 0.04), Game.mat("Planks037A", 1.0, Color(0.62, 0.58, 0.5)), false)
	_words(board, Vector3(0, 1.05, 0.025), 0.0, "НЕ ПОДХОДИТЬ\nСМЕРТЬ", 0.17, red, true, 1.05)
	w._solid(board.position + Vector3(0, 0.6, 0), Vector3(0.15, 1.2, 0.15))
	# the soldier, his gas mask off beside him, his ammo
	w.put("dead_stalker", w._o(1.8, "x", {"dirt": 0.9, "moss": 0.0, "bright": 0.75, "tint": Color(0.8, 0.84, 0.68)}), Vector3(198.0, 0, -19.4), 75.0, false)
	w.put("gp5", w._o(0.3, "y", {"dirt": 0.7}), Vector3(199.0, 0, -18.3), 140.0, false, Vector3(0.4, 0, 0.25))
	_cache("train_soldier", Vector3(197.3, 0, -20.9), 20.0, "ammobox", 0.5, "x", "ammo box", "the dead soldier by the hot gondola",
		[{"kind": "rounds", "cal": "5.45x39", "n": 30}, {"kind": "give", "id": "anti-rad", "n": 1}])
	# its coupling at the south end, wrenched off the tank wagon: the shank bent down to the ballast, the knuckle by it
	var steel := Game.mat("Rust009", 1.2, Color(0.42, 0.35, 0.29))
	var end := hot.z - 6.9
	var c0 := Vector3(RAIL_X, RAIL_TOP + 1.0, end + 0.5)
	var c1 := Vector3(RAIL_X + 0.05, RAIL_TOP + 0.93, end - 0.35)
	var c2 := Vector3(RAIL_X + 0.38, RAIL_BED + 0.3, end - 1.15)
	var bars: Array[Transform3D] = [_train_bar(c0, c1, 0.2, 0.18), _train_bar(c1, c2, 0.19, 0.16),
		Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.5) * Basis.from_scale(Vector3(0.34, 0.3, 0.42)), c2 + Vector3(0.05, -0.08, -0.15)),
		Transform3D(Basis(Vector3.UP, 1.9) * Basis(Vector3.BACK, 1.2) * Basis.from_scale(Vector3(0.34, 0.3, 0.42)), Vector3(RAIL_X - 1.0, RAIL_BED + 0.14, end - 2.7))]
	var p := Vector3(RAIL_X - 0.6, RAIL_BED + 0.03, end - 1.4)          # a length of the safety chain
	for k in 7:
		var q := p + Vector3(_tr.randf_range(-0.12, 0.2), 0, -0.16)
		q.y = _bed_y(q.x, q.z) + 0.03
		bars.append(_train_bar(p, q, 0.05, 0.03))
		p = q
	w._mm(bars, w._unit_box(), steel)

## A radiation plate: the black trefoil on yellow, on a stake (its foot at `at`) or hung at `at`.
func _train_trefoil(parent: Node3D, at: Vector3, yaw: float, size: float, stake := true, lean := 0.0) -> void:
	var n: Node3D = w._node(at, yaw, "Trefoil")
	n.reparent(parent)
	n.rotation.z = lean
	var h := 1.2 if stake else 0.0
	if stake:
		w.cyl(n, Vector3(0, h / 2.0 - 0.1, -0.03), 0.025, h + 0.2 + size * 0.4, w.m_rust, false)
		w._solid(at + Vector3(0, 0.6, 0), Vector3(0.1, 1.2, 0.1))
	w.box(n, Vector3(0, h, 0), Vector3(size, size, 0.015), Game.flat(Color(0.86, 0.68, 0.12), 0.7), false)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0 := size * 0.07
	var r1 := size * 0.11
	var r2 := size * 0.42
	var z := 0.009
	var o := Vector3(0, h, z)
	for j in 12:                                     # the hub
		var a := TAU * j / 12.0
		var b := TAU * (j + 1) / 12.0
		for v in [o, o + Vector3(cos(b), sin(b), 0) * r0, o + Vector3(cos(a), sin(a), 0) * r0]:
			st.add_vertex(v)
	for blade in 3:                                  # the three blades, 60 degrees each, one pointing up
		var start := deg_to_rad(60.0 + blade * 120.0)
		for j in 6:
			var a := start + deg_to_rad(10.0 * j)
			var b := a + deg_to_rad(10.0)
			var ia := o + Vector3(cos(a), sin(a), 0) * r1
			var ib := o + Vector3(cos(b), sin(b), 0) * r1
			var oa := o + Vector3(cos(a), sin(a), 0) * r2
			var ob := o + Vector3(cos(b), sin(b), 0) * r2
			for v in [ia, ib, ob, ia, ob, oa]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Game.flat(Color(0.05, 0.05, 0.05), 0.8)
	n.add_child(mi)

## A telegraph pole by the wreck snapped off at the stump and lying across the bank, its crossarm down, its wires
## on the ground and up to the next pole still standing. `tops`: the crossarms of those (_power).
func _train_pole(n: Node3D, tops: Array) -> void:
	var wood := Game.mat("Planks033B", 1.0, Color(0.36, 0.32, 0.28))
	var base := _on(Vector3(RAIL_X + 5.5, 0, -56.0))
	w.cyl(n, base + Vector3(0, 0.4, 0), 0.14, 1.6, wood, true, 0.13)            # the stump, 1.2 m out of the ground
	for k in 3:                                      # its splinters
		w.box(n, base + Vector3(_tr.randf_range(-0.08, 0.08), 1.3, _tr.randf_range(-0.08, 0.08)), Vector3(0.05, _tr.randf_range(0.2, 0.4), 0.04), wood, false, Vector3(_tr.randf_range(-15, 15), _tr.randf() * 90.0, _tr.randf_range(-15, 15)))
	var a := Vector3(RAIL_X + 4.7, RAIL_BED + 0.25, -56.2)           # (bridging the bank, on its two shoulders)
	var b := Vector3(RAIL_X - 3.3, RAIL_BED + 0.25, -57.9)
	var y := (b - a).normalized()
	var x := Vector3.UP.cross(y).normalized()
	var pole := MeshInstance3D.new()
	pole.mesh = w._cyl_mesh(0.1, 0.14, a.distance_to(b))
	pole.material_override = wood
	pole.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2.0)
	n.add_child(pole)
	w._solid((a + b) / 2.0, Vector3(0.26, a.distance_to(b), 0.26), Basis(x, y, x.cross(y)))
	var arm_dir := (Vector3(0, 0.77, 0) + x * 0.64).normalized()     # the crossarm, on end, its lower tip on the ground
	var arm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 1.7, 0.1)
	arm.mesh = bm
	arm.material_override = wood
	var ay := arm_dir
	var ax := y.cross(ay).normalized()
	arm.transform = Transform3D(Basis(ax, ay, ax.cross(ay)), b + y * -0.2)
	n.add_child(arm)
	var south: Vector3 = Vector3.INF                 # the next pole south, if it still stands
	for t in tops:
		if absf(t.z + 70.0) < 4.0:
			south = t
	for k in 3:
		var tip := b + y * -0.2 + arm_dir * (k - 1) * 0.75
		var lie := Vector3(tip.x + _tr.randf_range(0.5, 1.5), 0, tip.z - _tr.randf_range(0.6, 1.2))
		lie.y = _bed_y(lie.x, lie.z) + 0.03
		_cable(tip, lie, 0.05)
		var to := Vector3(RAIL_X + _tr.randf_range(2.0, 5.0), 0, -64.0 - k * 1.6)
		to.y = _bed_y(to.x, to.z) + 0.03
		_train_wire(lie, to)
		if south != Vector3.INF:
			_cable(to, south + Vector3(0.75 * (k - 1), 0.08, 0), 0.3)

## A wire lying slack on the ground (or the ballast) from a to b.
func _train_wire(a: Vector3, b: Vector3) -> void:
	var prev := a
	var steps := maxi(2, int(a.distance_to(b) / 0.7))
	for i in range(1, steps + 1):
		var q := a.lerp(b, float(i) / steps) + Vector3(_tr.randf_range(-0.12, 0.12), 0, _tr.randf_range(-0.12, 0.12))
		q.y = _bed_y(q.x, q.z) + 0.025
		_cable_xf.append(w._seg(prev, q, 0.022))
		prev = q

## A looping sound (Sfx.source) at `at`, if the file is there (they're fetched separately).
func _train_sound(parent: Node3D, at: Vector3, sound: String, db: float, size: float) -> void:
	if not FileAccess.file_exists("res://assets/sfx/" + sound + ".ogg"):
		return
	var h: Node3D = w._node(at, 0.0, "Sound")
	h.reparent(parent)
	Sfx.source(h, sound, db, size)

## Crows over the wreck: a few wheel round and round high over it, and you hear more of them off in the trees.
func _train_life(n: Node3D) -> void:
	_train_sound(n, WRECK + Vector3(-4.0, 9.0, -22.0), "crows_amb", -10.0, 9.0)
	var crow := load("res://assets/m/crow_flight.glb") as PackedScene
	if crow == null:
		return
	var pivot: Node3D = w._node(WRECK + Vector3(2.0, 17.0, -18.0), 0.0, "Crows")
	pivot.reparent(n)
	for i in 4:
		var arm := Node3D.new()
		pivot.add_child(arm)
		arm.rotation.y = i * TAU / 4.0 + _tr.randf_range(-0.5, 0.5)
		var bird := crow.instantiate() as Node3D
		arm.add_child(bird)
		bird.scale = Vector3.ONE * 0.27
		bird.position = Vector3(_tr.randf_range(7.0, 13.0), _tr.randf_range(-2.0, 3.0), 0)
		bird.rotation = Vector3(0, PI / 2.0, _tr.randf_range(0.15, 0.3))      # (flying the way the wheel turns, banked into it)
		var players := bird.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			var anim: AnimationPlayer = players[0]
			for clip in anim.get_animation_list():
				if clip != "RESET":
					anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
					anim.play(clip, -1, 0.8 + i * 0.09)
					break
	var spin := pivot.create_tween().set_loops()
	spin.tween_property(pivot, "rotation:y", TAU, 28.0).as_relative()

# ============================================================ the church on the bog
func _church() -> void:
	var dice := [_r.state, w.rng.state, w.rh.state]      # (the church's dice are its own: what is built after it stays as it was)
	var n: Node3D = w._node(Vector3.ZERO, 0, "Church")
	n.set_meta("label", "Church")
	var c := _on(CHURCH)
	# the scan, twice its size, round a room of our own (World.building: the scan is its facade, and
	# Interiors._church furnishes it). Its walls stand at x -156..-142, z 208..220; the room inside them,
	# the door in the west wall. Its own +Z is west.
	var ch: Node3D = _building(CHURCH_ROOM, 10.4, 12.4, 11.57, -90.0, Game.mat("PaintedPlaster018", 3.0, Color(0.5, 0.47, 0.42)), "Church", "church_ruin")
	for k in ch.get_children():
		if k is OccluderInstance3D:
			k.queue_free()                               # (roofless: you see through it from above)
		elif k is MeshInstance3D and k.mesh is BoxMesh and absf(k.position.y - 3.35) < 0.02 and (k.mesh as BoxMesh).size.y < 0.15:
			k.queue_free()                               # nor a ceiling over the nave (Interiors._church covers the sanctuary)
	_no_patch(ch, Vector2(6.8, 7.8), 0.35)
	_church_roof(ch)
	var sz := Vector3(14.0, 12.0, 12.0)
	for e in [[Vector3(-155.75, 2.2, 210.35), Vector3(1.1, 4.4, 4.7)], [Vector3(-155.75, 2.2, 217.65), Vector3(1.1, 4.4, 4.7)],
			[Vector3(-149.0, 2.2, 208.3), Vector3(14.0, 4.4, 1.0)], [Vector3(-149.0, 2.2, 219.7), Vector3(14.0, 4.4, 1.0)], [Vector3(-142.3, 2.2, 214.0), Vector3(1.0, 4.4, 12.4)]]:
		w._solid(c + e[0] - Vector3(CHURCH.x, 0, CHURCH.z), e[1])     # the ruin's own walls, outside the room's
	Sfx.source(n, "bells_far", -16.0, 8.0, c + Vector3(-4.0, 12.0, -1.0))
	_church_door(ch)
	# the bog all round: peat water in the hollows plan() pressed into the ground, reeds, drowned trees
	_church_bog(n)
	# the graveyard east of the church
	var yard := c + Vector3(22.0, 0, 0)
	_church_graves(n, yard)
	# the porch burns: fire anomalies at the west door, a glass ember between them
	var porch := c + Vector3(-7.7, 0, 0)               # in front of the west door
	for e in [Vector3(0, 0, -2.6), Vector3(-2.2, 0, 1.8)]:
		sites["anoms"].append({"kind": "burner", "pos": _on(porch + e), "label": "the church porch"})
	sites["arts"].append({"id": "church_porch", "art": "crystal", "pos": _on(porch + Vector3(-1.0, 0, -0.3)), "where": "the church porch"})
	w._patch(porch, 4.0, Color(0.02, 0.016, 0.012, 0.85))
	# the priest's corner is inside now (Interiors._church): his diary lies on his table
	var pt: Vector2 = Interiors.CHURCH_PRIEST
	_paper("church_diary", ch.global_transform * Vector3(pt.x + 0.1, 0.83, pt.y - 0.15), "Diary of Father Mikhail", CHURCH_DIARY)
	_bones(c + Vector3(sz.x * 0.2, 0, -sz.z * 0.5 - 2.5), 24, 3.0, 1.5)
	# who keeps it: the thing under the bell tower (once), and the grey congregation among the graves
	sites["guards"].append({"id": "out_church", "label": "the church on the bog", "pos": c, "r": 26.0, "once": true,
		"mobs": [["bloodsucker", 1]], "spots": [ch.global_transform * Vector3(Interiors.CHURCH_LAIR.x + 0.8, 0.05, Interiors.CHURCH_LAIR.y + 1.2)]})
	sites["guards"].append({"id": "out_graves", "label": "the graveyard", "pos": _on(yard), "r": 20.0,
		"mobs": [["husk", 3]], "spots": [_on(yard + Vector3(-3, 0, -3)), _on(yard + Vector3(3, 0, 2)), _on(yard + Vector3(0, 0, 6))]})
	w._place("out_church", _on(porch + Vector3(-4.0, 0, 0)), "the church on the bog", 34.0)          # (at its door: the church itself is solid)
	_church_dress(n, c, sz, yard)
	# crows round the tower, frogs, the bittern, the birds in the nave (church_life.gd)
	var life = load("res://scripts/church_life.gd").new()
	life.name = "Life"
	life.tower = ch.global_transform * Vector3(-0.5, 12.5, 4.5)
	life.yard = _on(yard, 0.0)
	life.nave = ch.global_transform * Vector3(Interiors.CHURCH_HOLE.x, 0.05, Interiors.CHURCH_HOLE.y)
	life.nave_box = Vector3(6.5, 3.2, 6.0)
	life.reeds = _church_reeds
	for p in _pools:
		if float(p[1]) >= 7.5:
			life.pools.append([Vector3(p[0].x, p[2], p[0].y), p[1]])
	n.add_child(life)
	_r.state = dice[0]
	w.rng.state = dice[1]
	w.rh.state = dice[2]

## The bog's pools (plan() presses them into the ground: x, z, radius, depth). Shallow: you wade, you don't swim.
const CHURCH_POOLS := [Vector4(-146, 193, 7.5, 0.5), Vector4(-167, 199, 7.0, 0.5), Vector4(-177, 215, 8.5, 0.55), Vector4(-168, 234, 7.5, 0.5),
	Vector4(-149, 238, 8.0, 0.55), Vector4(-129, 237, 6.0, 0.45), Vector4(-110, 214, 5.0, 0.45), Vector4(-158, 186, 4.0, 0.4)]
## The boardwalks: one from the track over the north pool round to the porch, one from the porch west over the bog.
const CHURCH_WALKS := [[Vector2(-132.5, 202.5), Vector2(-140.0, 197.5), Vector2(-150.0, 196.5), Vector2(-156.5, 201.5), Vector2(-160.5, 208.0), Vector2(-161.0, 211.0)],
	[Vector2(-163.0, 213.5), Vector2(-169.0, 218.0), Vector2(-176.5, 221.5), Vector2(-186.0, 219.5)]]
## A tree come down across the churchyard's east fence: its two ends.
const CHURCH_FALLEN := [Vector2(-114.0, 221.0), Vector2(-127.0, 216.5)]
var _pools: Array = []                  # [centre Vector2, radius, the water's level], once the ground is made
var _church_reeds: Array = []           # where reeds stand (the bittern calls from them)

## The water's level at (x, z) if there is water there (a pool, and the ground under its level), else -INF.
func _church_water(x: float, z: float) -> float:
	for p in _pools:
		if Vector2(x, z).distance_to(p[0]) < float(p[1]) * 1.5 and w.ground.at(x, z) < float(p[2]):
			return p[2]
	return -INF

func _church_on_walk(q: Vector2, r: float) -> bool:
	for walk in CHURCH_WALKS:
		for i in walk.size() - 1:
			if Geometry2D.get_closest_point_to_segment(q, walk[i], walk[i + 1]).distance_to(q) < r:
				return true
	return false

## The roof over the middle of the nave has fallen in, and the floor of the dome's drum with it: cut out of the scan
## (building space: +Z west; the scan's roof lies at 4.1 m, the drum's floor at 3.7 between z -6 and -1, the tower
## from z 3). The scan's roof is a fan of long thin triangles: every one that reaches into the hole goes, and the
## roof round the hole is laid again in blocks of brick and lime, its edge broken (_church_roof_rim).
func _church_roof(b: Node3D) -> void:
	var hole: Vector2 = Interiors.CHURCH_HOLE
	var gone: Array = []                # the roof's triangles taken out: [p0, p1, p2] in building space
	for mi in b.get_children():
		if not (mi is MeshInstance3D) or not (mi.mesh is ArrayMesh) or mi.mesh.get_surface_count() == 0 or mi.get_surface_override_material(0) == null:
			continue
		var src: ArrayMesh = mi.mesh
		var out := ArrayMesh.new()
		var mats: Array[Material] = []
		var cut := 0
		for si in src.get_surface_count():
			var a := src.surface_get_arrays(si)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var p0: Vector3 = mi.transform * v[idx[t]]
				var p1: Vector3 = mi.transform * v[idx[t + 1]]
				var p2: Vector3 = mi.transform * v[idx[t + 2]]
				var m := (p0 + p1 + p2) / 3.0
				var lo := minf(p0.y, minf(p1.y, p2.y))
				var hi := maxf(p0.y, maxf(p1.y, p2.y))
				var e := INF                         # (anywhere on it: long slivers cross the hole with all three corners outside)
				if lo > 3.3 and hi < 4.7:
					for i in 9:
						for j in 9 - i:
							e = minf(e, _church_hole_e(p0 + (p1 - p0) * (i / 8.0) + (p2 - p0) * (j / 8.0), hole))
				var nave := lo > 3.3 and hi < 4.7 and e < 1.0
				var drum := lo > 3.3 and hi < 3.95 and m.x > -3.6 and m.x < 2.6 and m.z > -6.3 and m.z < -0.6
				if nave or drum:
					cut += 1
					if nave and not drum:
						gone.append([p0, p1, p2])
					continue
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
			if keep.is_empty():
				continue
			a[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mats.append(mi.get_surface_override_material(si))
		if cut == 0:
			continue
		mi.mesh = out
		for si in mats.size():
			mi.set_surface_override_material(si, mats[si])
	_church_roof_rim(b, gone, hole)

## How far out of the hole in the nave's roof a point is (under 1: inside), its edge made ragged by a wobble.
func _church_hole_e(p: Vector3, hole: Vector2) -> float:
	var jag := 1.0 + 0.2 * sin(p.x * 3.1 + p.z * 1.7) * cos(p.z * 2.9 - p.x * 1.1) + 0.08 * sin(p.x * 9.0 - p.z * 7.0)
	return Vector2((p.x - hole.x) / 3.6, (p.z - hole.y) / 2.2).length() * jag

## The roof again where the scan's triangles were taken out, but for the hole: blocks of brick and lime 0.3 m
## thick, each at the height the scan's roof had there; towards the hole they sag, tilt and thin, and the last
## ones hang broken off over the edge. Brick from below, lime-washed above.
func _church_roof_rim(b: Node3D, gone: Array, hole: Vector2) -> void:
	if gone.is_empty():
		return
	var lo := Vector2(INF, INF)
	var hi := -lo
	for t in gone:
		for p in t:
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var step := 0.34
	var xfs: Array[Transform3D] = []
	var x := lo.x + step / 2.0
	while x < hi.x:
		var z := lo.y + step / 2.0
		while z < hi.y:
			var q := Vector2(x, z)
			z += step
			for t in gone:
				var a := Vector2(t[0].x, t[0].z)
				var bb := Vector2(t[1].x, t[1].z)
				var c := Vector2(t[2].x, t[2].z)
				if not Geometry2D.point_is_inside_triangle(q, a, bb, c):
					continue
				# the scan's roof height here (barycentric)
				var den := (bb.y - c.y) * (a.x - c.x) + (c.x - bb.x) * (a.y - c.y)
				if absf(den) < 1e-6:
					break
				var wa := ((bb.y - c.y) * (q.x - c.x) + (c.x - bb.x) * (q.y - c.y)) / den
				var wb := ((c.y - a.y) * (q.x - c.x) + (a.x - c.x) * (q.y - c.y)) / den
				var y: float = wa * t[0].y + wb * t[1].y + (1.0 - wa - wb) * t[2].y
				var e := _church_hole_e(Vector3(q.x, y, q.y), hole)
				if e < 1.0 or (e < 1.12 and _r.randf() < 0.5):
					break                           # the hole, and a few blocks gone from its edge
				var edge := 1.0 - smoothstep(1.0, 1.45, e)
				var th := lerpf(0.3, 0.16, edge) * _r.randf_range(0.8, 1.15)
				var sag := edge * edge * _r.randf_range(0.05, 0.3)
				var bs := Basis.from_euler(Vector3(_r.randf_range(-0.2, 0.2), _r.randf_range(-0.3, 0.3), _r.randf_range(-0.2, 0.2)) * (0.15 + edge * 1.3))
				xfs.append(Transform3D(bs.scaled(Vector3(step * _r.randf_range(1.0, 1.12), th, step * _r.randf_range(1.0, 1.12))), Vector3(x, y - th / 2.0 + 0.04 - sag, q.y)))
				break
		x += step
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "RoofRim"
	mmi.multimesh = mm
	mmi.material_override = Game.mat("Bricks060", 0.7, Color(0.36, 0.3, 0.26))
	b.add_child(mmi)
	print("[church] roof: %d scan triangles out, %d blocks round the hole" % [gone.size(), xfs.size()])

## The west door, in the cut World.building makes through the scan (2.6 x 2.5 at x 0, z 6.2): brick jambs and a
## round arch inside it, and the old double door, plank leaves on iron straps: one hangs open on its last hinge, the
## other lies torn off in the porch.
func _church_door(ch: Node3D) -> void:
	var brick := Game.mat("Bricks060", 1.6, Color(0.42, 0.32, 0.28))
	var zc := 6.45                                       # (the jambs reach through the scan's wall: z 5.75..7.15)
	for sx in [-1.0, 1.0]:
		w.box(ch, Vector3(sx * 1.15, 1.25, zc), Vector3(0.3, 2.5, 1.4), brick)
		var y := 1.5
		while y < 2.5:
			var half := sqrt(maxf(0.0, 1.0 - pow(y + 0.0625 - 1.5, 2.0)))      # the arch: a half circle of 1 m
			w.box(ch, Vector3(sx * (half + (1.3 - half) / 2.0), y + 0.0625, zc), Vector3(1.3 - half + 0.02, 0.13, 1.4), brick, false)
			y += 0.125
	var hang := _church_leaf(ch, 1.0)
	hang.position = Vector3(-1.0, 0.04, 7.2)
	hang.basis = Basis(Vector3.UP, deg_to_rad(-104.0)) * Basis(Vector3.RIGHT, 0.05) * Basis(Vector3.BACK, -0.035)
	w._solid(ch.global_transform * (hang.transform * Vector3(0.5, 1.2, 0.03)), Vector3(1.0, 2.4, 0.08), ch.global_basis * hang.basis)
	var torn := _church_leaf(ch, -1.0)
	torn.position = Vector3(1.0, 0.08, 10.2)
	torn.basis = Basis(Vector3.UP, 0.55) * Basis(Vector3.RIGHT, -PI / 2.0 + 0.1) * Basis(Vector3.BACK, 0.05)

## One leaf of the church door: upright planks cut to the arch, iron straps across, its hinge side at x 0 and the
## leaf along +x (side -1: along -x).
func _church_leaf(parent: Node3D, side: float) -> Node3D:
	var leaf := Node3D.new()
	parent.add_child(leaf)
	var plank := Game.mat("Planks033B", 1.0, Color(0.36, 0.29, 0.23))
	var k := 0
	while k < 7:
		var u := 0.07 + k * 0.143
		var top := 1.5 + sqrt(maxf(0.0, 1.0 - pow(1.0 - u, 2.0))) - 0.04
		if k == 5 and side < 0.0:
			top -= 0.45                                     # split off when it was torn down
		w.box(leaf, Vector3(u * side, top / 2.0, 0), Vector3(0.138, top, 0.05), plank, false, Vector3(0, 0, _r.randf_range(-0.4, 0.4)))
		k += 1
	for y in [0.35, 1.2, 1.95]:
		var reach := 0.98 if y < 1.9 else 0.72
		w.box(leaf, Vector3(reach / 2.0 * side, y, 0.034), Vector3(reach, 0.055, 0.014), w.m_rust, false)
		w.box(leaf, Vector3(0.02 * side, y, 0.0), Vector3(0.05, 0.075, 0.075), w.m_rust, false)     # the hinge's eye
	w.box(leaf, Vector3(0.82 * side, 1.05, 0.05), Vector3(0.05, 0.12, 0.03), w.m_rust, false)       # the ring's plate
	return leaf

## The bog round the church: the pools filled with peat water, mud round them, reeds and cattails at the edges,
## sedge tussocks, birches drowned standing in the water, trunks fallen into it. Keeps clear of the boardwalks.
func _church_bog(n: Node3D) -> void:
	var sh := load("res://shaders/bogwater.gdshader") as Shader
	var grey := {"tint": Color(0.5, 0.48, 0.44), "bright": 0.7, "moss": 0.3}
	var reed_o := {"tint": Color(0.75, 0.68, 0.5), "sway": true, "gi": false}
	var tuft: Dictionary = w._o(0.75, "y", {"pick": "Medium_bush_1", "sway": true, "gi": false, "shadow": false, "sat": 0.75, "bright": 0.8})
	var hump_m := Game.mat("Moss002", 0.8, Color(0.42, 0.42, 0.3))
	var hump := SphereMesh.new()
	hump.radius = 0.34
	hump.height = 0.4
	hump.radial_segments = 10
	hump.rings = 4
	for i in CHURCH_POOLS.size():
		var e: Vector4 = CHURCH_POOLS[i]
		var c2 := Vector2(e.x, e.y)
		# the water stands a little under the lowest point of the rim (rays out from the middle)
		var level := INF
		for k in 32:
			var dir := Vector2.from_angle(TAU * k / 32.0)
			var top := -INF
			var t := 0.3 * e.z
			while t < 1.7 * e.z:
				top = maxf(top, w.ground.at(c2.x + dir.x * t, c2.y + dir.y * t))
				t += 0.5
			level = minf(level, top)
		level = maxf(level - 0.07, w.ground.at(c2.x, c2.y) + 0.15)
		_pools.append([c2, e.z, level])
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * e.z * 3.0
		mi.mesh = pm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("noise_tex", Kit.noise())
		m.set_shader_parameter("centre", c2)
		m.set_shader_parameter("radius", e.z)
		m.set_shader_parameter("duckweed", _r.randf_range(0.25, 0.85))
		mi.material_override = m
		mi.position = Vector3(c2.x, level, c2.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 300.0
		n.add_child(mi)
		w._patch(Vector3(c2.x, 0, c2.y), e.z * 1.45, Color(0.05, 0.04, 0.028, 0.7), 0.0, 0.03)    # black wet mud to past the rim
		# round the edge, where the water thins out: reeds, cattails, tussocks of sedge
		for k in 26:
			var dir := Vector2.from_angle(TAU * (k + _r.randf_range(-0.35, 0.35)) / 26.0)
			var t := 0.25 * e.z
			while t < 1.6 * e.z and w.ground.at(c2.x + dir.x * t, c2.y + dir.y * t) < level - 0.1:
				t += 0.25
			var q := c2 + dir * (t + _r.randf_range(-0.9, 0.3))
			if _church_on_walk(q, 1.3):
				continue
			var roll := _r.randf()
			if roll < 0.42:
				for j in _r.randi_range(2, 4):
					var p := q + Vector2.from_angle(_r.randf() * TAU) * _r.randf_range(0.1, 0.7)
					w.put("reeds", w._o(_r.randf_range(1.3, 2.1), "y", reed_o), Vector3(p.x, 0, p.y), _r.randf() * 360.0, false)
				_church_reeds.append(_on(Vector3(q.x, 0, q.y)))
			elif roll < 0.68:
				for j in _r.randi_range(3, 6):
					var p := q + Vector2.from_angle(_r.randf() * TAU) * _r.randf_range(0.05, 0.6)
					w.put("cattail", w._o(_r.randf_range(1.3, 1.9), "y", reed_o), Vector3(p.x, 0, p.y), _r.randf() * 360.0, false, Vector3(_r.randf_range(-0.1, 0.1), 0, _r.randf_range(-0.1, 0.1)))
				_church_reeds.append(_on(Vector3(q.x, 0, q.y)))
			elif roll < 0.88:
				var top := maxf(w.ground.at(q.x, q.y), level - 0.04)
				var hm := MeshInstance3D.new()
				hm.mesh = hump
				hm.material_override = hump_m
				hm.position = Vector3(q.x, top - 0.04, q.y)
				hm.scale = Vector3(_r.randf_range(0.8, 1.3), _r.randf_range(0.7, 1.1), _r.randf_range(0.8, 1.3))
				hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(hm)
				w.put("tallgrass", tuft, Vector3(q.x, top + 0.1, q.y), _r.randf() * 360.0, false)
		# birches that drowned standing when the water came up; a few other dead trunks
		for k in (2 if e.z > 6.5 else 1):
			var q := c2 + Vector2.from_angle(_r.randf() * TAU) * e.z * _r.randf_range(0.15, 0.55)
			if _church_on_walk(q, 2.2):
				continue
			if _r.randf() < 0.65:
				w.put("birches", w._o(_r.randf_range(4.5, 9.0), "y", {"pick": "birch-%d" % _r.randi_range(1, 4), "skip": ["leaves"], "moss": 0.5, "dirt": 0.3, "sat": 0.6}),
					Vector3(q.x, 0, q.y), _r.randf() * 360.0, false, Vector3(_r.randf_range(-0.14, 0.14), 0, _r.randf_range(-0.14, 0.14)))
			else:
				var tr: String = w.dead_tree(_r)
				w.put(tr, w.tree_o(tr, _r.randf_range(4.5, 7.5), grey), Vector3(q.x, 0, q.y), _r.randf() * 360.0, false)
			w._solid(_on(Vector3(q.x, 0, q.y), 1.5), Vector3(0.3, 3.0, 0.3))
	# trunks fallen into the two biggest pools, half under the water
	for i in [2, 4]:
		var p: Array = _pools[i]
		var q: Vector2 = p[0] + Vector2.from_angle(_r.randf() * TAU) * 1.5
		w.put("fallentree", w._o(_r.randf_range(7.0, 9.0), "z", {"moss": 1.0, "dirt": 0.6}), Vector3(q.x, float(p[2]) - 0.12, q.y), _r.randf_range(0.0, 360.0), false, Vector3(0.04, 0, -0.05))

## The churchyard: rows of graves, most sunk and grassed over, crosses leaning or fallen, some kept up longer (a
## railing, a headstone, an enamel photograph), a few Soviet obelisks with their stars; lilac and elder grown up.
func _church_graves(n: Node3D, yard: Vector3) -> void:
	var crosses := ["pCube39", "polySurface7", "pCube47"]
	var earth := Game.mat("Ground037", 1.4, Color(0.5, 0.44, 0.37))
	var turf := Game.mat("Grass004", 1.2, Color(0.5, 0.48, 0.38))
	var stone := Game.mat("Concrete042C", 0.8, Color(0.55, 0.53, 0.5))
	var rail := {"tint": Color(0.3, 0.26, 0.22), "rust": 1.0, "dirt": 0.8}
	var gates: Array[Vector2] = [Vector2(yard.x - 3.4, yard.z - 6.5), Vector2(yard.x - 7.0, yard.z - 3.5)]
	var hump := SphereMesh.new()
	hump.radius = 0.5
	hump.height = 1.0
	hump.radial_segments = 10
	hump.rings = 5
	var photo := 0
	for i in 5:
		for j in 4:
			if _r.randf() < 0.18:
				continue
			var g: Vector3 = yard + Vector3(i * 2.6 - 5.2 + _r.randf_range(-0.3, 0.3), 0, j * 3.2 - 4.8 + _r.randf_range(-0.3, 0.3))
			var g2 := Vector2(g.x, g.z)
			if g2.distance_to(gates[0]) < 2.8 or g2.distance_to(gates[1]) < 2.8 or Geometry2D.get_closest_point_to_segment(g2, CHURCH_FALLEN[0], CHURCH_FALLEN[1]).distance_to(g2) < 1.2:
				continue                                  # (clear of the gate and of the fallen tree)
			var age := _r.randf()                          # how far gone: sunk, grassed over, the cross down
			var mound := MeshInstance3D.new()
			mound.mesh = hump
			mound.material_override = turf if age > 0.4 else earth
			mound.scale = Vector3(0.95, 0.3 if age < 0.4 else (0.16 if age < 0.75 else 0.07), 1.95)
			mound.rotation.y = _r.randf_range(-0.1, 0.1)
			mound.position = _on(g + Vector3(0, 0, 0.95), -0.03 if age < 0.75 else -0.02)
			n.add_child(mound)
			if age > 0.75:                                 # sunk: a hollow where the coffin gave way
				w._patch(g + Vector3(0, 0, 0.95), 0.75, Color(0.04, 0.035, 0.025, 0.55), 0.0, 0.02)
			var kind := (i * 4 + j) % 7
			if kind == 0 or kind == 4:
				_church_obelisk(n, g, _r.randf_range(-5, 5), photo)
				photo += 1
			elif kind == 2:
				var yaw := _r.randf_range(-6, 6)
				var lean := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, _r.randf_range(-0.12, 0.05))
				var base := _on(g, -0.15)
				var slab: MeshInstance3D = w.box(n, base + lean * Vector3(0, 0.45, 0), Vector3(0.52, 0.9, 0.09), stone, false)
				slab.basis = lean
				_church_plate(n, base + lean * Vector3(0, 0.62, -0.05), lean * Basis(Vector3.UP, PI), photo)
				photo += 1
			else:
				var tilt := Vector3(_r.randf_range(-0.08, 0.08), 0, _r.randf_range(-0.1, 0.1))
				if age > 0.82:
					w.put("grave_props", w._o(1.5, "y", {"pick": crosses[(i + j) % 3], "dirt": 0.9, "moss": 0.8}), _on(g + Vector3(0.2, 0, 0.6), 0.06), _r.randf_range(-30, 30), false, Vector3(-1.5, 0, 0))
					continue
				if age > 0.5:
					tilt = Vector3(_r.randf_range(-0.35, 0.3), 0, _r.randf_range(-0.3, 0.3))
				w.put("grave_props", w._o(1.5, "y", {"pick": crosses[(i + j) % 3], "dirt": 0.8, "moss": 0.4 + age * 0.4}), g * WorldScript_FLAT(), _r.randf_range(-12, 12), false, tilt)
			if (i * 4 + j) % 5 == 1 or kind == 2:            # a low railing round it, a side or two gone
				for s in [[Vector3(0, 0, -0.3), 0.0, 1.3], [Vector3(0, 0, 2.2), 0.0, 1.3], [Vector3(-0.68, 0, 0.95), 90.0, 2.5], [Vector3(0.68, 0, 0.95), 90.0, 2.5]]:
					if _r.randf() < 0.2:
						continue
					var fall := Vector3(_r.randf_range(-0.06, 0.06), 0, 0) if _r.randf() < 0.8 else Vector3(_r.randf_range(0.5, 1.1), 0, 0)
					w.put("grave_fence", w._o(s[2], "x", rail), (g + s[0]) * WorldScript_FLAT(), s[1], false, fall)
	# lilac and elder grown up along the fence and between the graves
	var leaf := {"sway": true, "gi": false, "moss": 0.0, "dirt": 0.25, "sat": 0.7, "shadow": true}
	for e in [[Vector3(-5.8, 0, 6.2), "DeciduousShrub_", 2.8], [Vector3(5.6, 0, -5.2), "DeciduousShrub_", 2.4], [Vector3(6.2, 0, 5.8), "RaspberryShrub", 1.9],
			[Vector3(-1.4, 0, 6.6), "RaspberryShrub", 1.6], [Vector3(8.5, 0, 1.5), "DeciduousShrub_", 3.0], [Vector3(-8.6, 0, 3.4), "HollyShrub", 1.7]]:
		w.put("forestpack", w._o(e[2], "y", leaf.merged({"pick": e[1]})), (yard + e[0]) * WorldScript_FLAT(), _r.randf() * 360.0, false)
	# the tree that came down across the east fence in a storm
	var fd: Vector2 = CHURCH_FALLEN[1] - CHURCH_FALLEN[0]
	var fm: Vector2 = (CHURCH_FALLEN[0] + CHURCH_FALLEN[1]) / 2.0
	w.put("fallentree", w._o(fd.length() * 0.85, "z", {"moss": 1.0, "sink": 0.1}), Vector3(fm.x, 0, fm.y), rad_to_deg(atan2(fd.x, fd.y)), false)
	w._solid(_on(Vector3(fm.x, 0, fm.y), 0.35), Vector3(0.6, 0.7, fd.length() * 0.8), Basis(Vector3.UP, atan2(fd.x, fd.y)))

## A Soviet grave marker: a tapering pyramid of painted sheet iron on a concrete plinth, a red star on top, an enamel
## photograph on its face (towards -Z, the way in).
func _church_obelisk(n: Node3D, g: Vector3, yaw: float, k: int) -> void:
	var base := _on(g)
	var o: Node3D = w._node(base, yaw, "Obelisk")
	o.rotation.x = _r.randf_range(-0.05, 0.05)
	o.rotation.z = _r.randf_range(-0.05, 0.05)
	w.box(o, Vector3(0, 0.07, 0), Vector3(0.52, 0.2, 0.52), Game.mat("Concrete042C", 0.8, Color(0.5, 0.49, 0.46)), false)
	var paint := Game.mat("Rust009", 0.7, Color(0.62, 0.68, 0.74) if k % 2 == 0 else Color(0.55, 0.62, 0.55))
	var p := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = 0.24
	cm.top_radius = 0.07
	cm.height = 1.25
	cm.radial_segments = 4
	cm.rings = 1
	p.mesh = cm
	p.material_override = paint
	p.position = Vector3(0, 0.17 + 0.625, 0)
	p.rotation.y = PI / 4.0
	o.add_child(p)
	w.cyl(o, Vector3(0, 1.48, 0), 0.008, 0.12, w.m_rust, false)
	var st := MeshInstance3D.new()
	st.mesh = _church_star()
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.42, 0.09, 0.06)
	red.roughness = 0.55
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.material_override = red
	st.position = Vector3(0, 1.6, 0)
	st.rotation.y = _r.randf_range(-0.3, 0.3)
	o.add_child(st)
	var y := 0.78
	var face := (0.24 + (0.07 - 0.24) * (y - 0.17) / 1.25) * 0.7071 + 0.006
	_church_plate(o, Vector3(0, y, -face), Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -atan2(0.17 * 0.7071, 1.25)), k, true)
	w._solid(base + Vector3(0, 0.6, 0), Vector3(0.4, 1.2, 0.4))

## A five-pointed star, flat, 0.25 m across, facing ±Z.
var _star: ArrayMesh
func _church_star() -> ArrayMesh:
	if _star:
		return _star
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [1.0, -1.0]:
		st.set_normal(Vector3(0, 0, side))
		for k in 10:
			var a0 := PI / 2.0 + TAU * k / 10.0
			var a1 := PI / 2.0 + TAU * (k + 1) / 10.0
			var r0 := 0.125 if k % 2 == 0 else 0.05
			var r1 := 0.05 if k % 2 == 0 else 0.125
			var v := [Vector3(0, 0, 0.012 * side), Vector3(cos(a0) * r0, sin(a0) * r0, 0.006 * side), Vector3(cos(a1) * r1, sin(a1) * r1, 0.006 * side)]
			for i in ([0, 1, 2] if side > 0.0 else [0, 2, 1]):
				st.add_vertex(v[i])
	_star = st.commit()
	return _star

## An enamel photograph (an oval 11 x 14 cm) at `at` facing along the basis' +Z; local: in the parent's space.
func _church_plate(parent: Node3D, at: Vector3, bs: Basis, k: int, local := false) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.14)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/enamel.gdshader")
	m.set_shader_parameter("photo", Game.tex("res://assets/ui/photo%d.jpg" % (k % 6 + 1)))
	m.set_shader_parameter("noise_tex", Kit.noise())
	m.set_shader_parameter("seed", k * 0.37)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 30.0
	parent.add_child(mi)
	if local:
		mi.transform = Transform3D(bs, at)
	else:
		mi.global_transform = Transform3D(bs, at)

## A churchyard gate post: old soft brick, the lime render mostly flaked off, its top courses crumbled, moss.
func _church_post(n: Node3D, at: Vector3) -> void:
	var brick := Game.mat("Bricks060", 1.4, Color(0.44, 0.33, 0.28))
	var lime := Game.mat("Plaster007", 0.8, Color(0.74, 0.71, 0.64))
	var moss := Game.mat("Moss002", 0.5, Color(0.62, 0.68, 0.5))
	var g := _on(at, -0.05)
	var p: Node3D = w._node(g, _r.randf_range(-5, 5), "Gate post")
	p.rotation.x = _r.randf_range(-0.03, 0.03)
	p.rotation.z = _r.randf_range(-0.045, 0.045)
	w.box(p, Vector3(0, 0.5, 0), Vector3(0.38, 1.0, 0.38), brick, false)
	w.box(p, Vector3(0.03, 1.05, -0.02), Vector3(0.31, 0.12, 0.33), brick, false, Vector3(0, 0, 4))
	w.box(p, Vector3(-0.07, 1.14, 0.05), Vector3(0.17, 0.07, 0.2), brick, false, Vector3(0, 23, -7))
	for k in 4:                                          # what is left of the render, a patch on each face
		var face := Basis(Vector3.UP, PI / 2.0 * k)
		var h := _r.randf_range(0.25, 0.7)
		var y := _r.randf_range(0.15, 0.95 - h / 2.0)
		var mi: MeshInstance3D = w.box(p, face * Vector3(_r.randf_range(-0.08, 0.08), y, 0.194), Vector3(_r.randf_range(0.12, 0.3), h, 0.012), lime, false)
		mi.basis = face
	w.box(p, Vector3(0.02, 1.1, 0), Vector3(0.3, 0.03, 0.3), moss, false, Vector3(0, 0, 3))
	w.box(p, Vector3(0, 0.03, 0), Vector3(0.46, 0.07, 0.46), moss, false)
	w._solid(g + Vector3(0, 0.55, 0), Vector3(0.38, 1.1, 0.38))

## The gate's one leaf: a rusty frame of bars hanging open from its top hinge only, its far corner down in the grass.
func _church_gate(n: Node3D, hinge: Vector3, yaw: float) -> void:
	var g := _on(hinge)
	var leaf: Node3D = w._node(g, 0.0, "Gate leaf")
	leaf.basis = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, -0.14) * Basis(Vector3.RIGHT, 0.05)
	var r: Material = w.m_rust
	for y in [0.18, 0.62, 1.02]:
		w.box(leaf, Vector3(0.62, y, 0), Vector3(1.24, 0.035, 0.03), r, false)
	var x := 0.0
	while x < 1.25:
		w.box(leaf, Vector3(x, 0.62, 0), Vector3(0.018, 0.92 if x > 0.01 and x < 1.2 else 0.98, 0.018), r, false)
		w.box(leaf, Vector3(x, 1.1, 0), Vector3(0.03, 0.06, 0.012), r, false, Vector3(0, 0, 45))     # a spike on each bar
		x += 0.124
	w.box(leaf, Vector3(0.62, 0.4, 0), Vector3(1.25, 0.025, 0.02), r, false, Vector3(0, 0, 19))      # the brace
	w._solid(g + leaf.basis * Vector3(0.62, 0.6, 0), Vector3(1.24, 0.9, 0.06), leaf.basis)

## The wayside cross where the track meets the bog: Orthodox (a short bar above the arms, the foot bar slanting up
## on the right hand of the crucified), adzed oak beams gone silver, a little gabled roof over its head, an
## embroidered towel over each arm, plastic flowers in a jar at its foot.
func _church_cross(n: Node3D, at: Vector3, yaw: float) -> void:
	var oak := Game.mat("Planks037A", 0.8, Color(0.52, 0.5, 0.46))
	var g := _on(at)
	var x: Node3D = w._node(g, yaw, "Wayside cross")
	x.rotation.x = 0.03
	x.rotation.z = -0.03
	var across := Basis(Vector3.BACK, PI / 2.0)
	_church_beam(x, Vector3(0, 1.55, 0), 3.7, 0.17, Basis(), oak)
	_church_beam(x, Vector3(0, 2.5, 0.0), 1.45, 0.14, across, oak)
	_church_beam(x, Vector3(0, 2.98, 0.0), 0.62, 0.11, across, oak)
	_church_beam(x, Vector3(0, 1.32, 0.0), 0.86, 0.12, Basis(Vector3.BACK, PI / 2.0 - 0.4), oak)
	for s in [-1.0, 1.0]:                                # the roof: two boards meeting over its head
		w.box(x, Vector3(s * 0.14, 3.42, 0), Vector3(0.36, 0.024, 0.34), oak, false, Vector3(0, 0, -s * 36.0))
	w.box(x, Vector3(0, 3.52, 0), Vector3(0.05, 0.05, 0.36), oak, false)
	w.box(x, Vector3(0, 2.74, 0.1), Vector3(0.13, 0.17, 0.02), Game.flat(Color(0.3, 0.24, 0.12), 0.5), false)    # a little tin icon
	_church_towel(x, Vector3(-0.5, 2.5, 0), 0.14, 0.62, 0.48, 0.0)
	_church_towel(x, Vector3(0.52, 2.5, 0), 0.14, 0.78, 0.55, 2.1)
	# plastic flowers, faded, in a jar half sunk in the grass
	var jar := g + x.basis * Vector3(0.3, 0, 0.32)
	w.put("jar", w._o(0.2, "y", {"dirt": 0.8}), Vector3(jar.x, 0, jar.z), 0.0, false, Vector3.ZERO, -0.06)
	var petal := [Game.flat(Color(0.62, 0.38, 0.42), 0.6), Game.flat(Color(0.5, 0.52, 0.66), 0.6), Game.flat(Color(0.7, 0.62, 0.36), 0.6), Game.flat(Color(0.66, 0.66, 0.62), 0.6)]
	var stem := Game.flat(Color(0.18, 0.3, 0.14), 0.7)
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var lean := Vector3(cos(a), 2.6, sin(a)).normalized()
		var top := _on(jar, 0.08) + lean * 0.42
		var s: MeshInstance3D = w.box(n, (_on(jar, 0.08) + top) / 2.0, Vector3(0.008, 0.42, 0.008), stem, false)
		s.basis = Basis(Quaternion(Vector3.UP, lean))
		w.box(n, top, Vector3(0.07, 0.035, 0.07), petal[k % 4], false, Vector3(_r.randf_range(-30, 30), _r.randf() * 90.0, _r.randf_range(-30, 30)))
	w._solid(g + Vector3(0, 1.5, 0), Vector3(0.2, 3.0, 0.2))

## A hewn beam: an octagon (a square with its edges taken off), `len` long along the basis' Y.
func _church_beam(parent: Node3D, c: Vector3, len: float, t: float, bs: Basis, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = t * 0.54
	cm.bottom_radius = t * 0.54
	cm.height = len
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.transform = Transform3D(bs * Basis(Vector3.UP, PI / 8.0), c)
	parent.add_child(mi)

## A rushnyk over a beam that runs along X at `c` (`bar` thick): down the front `front` m, over the top, down the
## back `back` m, in soft folds; it hangs free at the ends (rushnyk.gdshader sways those).
func _church_towel(parent: Node3D, c: Vector3, bar: float, front: float, back: float, phase: float) -> void:
	var R := bar * 0.5 + 0.012
	var path: Array = []                              # [z, y, how free it hangs]
	for k in 9:                                       # up the front
		var t := 1.0 - k / 8.0
		path.append([R + 0.06 * t * t, c.y - front * t, t])
	for k in range(1, 8):                             # over the top
		var a := PI * k / 8.0
		path.append([R * cos(a), c.y + R * sin(a), 0.0])
	for k in 9:                                       # down the back
		var t := k / 8.0
		path.append([-R - 0.05 * t * t, c.y - back * t, t])
	var length := 0.0
	var at: Array[float] = [0.0]
	for i in range(1, path.size()):
		length += Vector2(path[i][0] - path[i - 1][0], path[i][1] - path[i - 1][1]).length()
		at.append(length)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 6
	var wd := 0.24
	for i in path.size():
		var fr: float = path[i][2]
		for j in cols + 1:
			var u := float(j) / cols
			var fold := sin(u * TAU * 1.5 + phase + i * 0.15) * 0.018 * fr          # soft folds down the hanging parts
			var spread := 1.0 + 0.12 * fr
			var out := signf(path[i][0]) if absf(path[i][0]) > R * 0.5 else 0.0
			st.set_color(Color(fr, 0, 0))
			st.set_uv(Vector2(u, at[i] / length))
			st.add_vertex(Vector3(c.x + (u - 0.5) * wd * spread, path[i][1], c.z + path[i][0] + fold * out))
	for i in path.size() - 1:
		for j in cols:
			var a := i * (cols + 1) + j
			var b := a + cols + 1
			for v in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rushnyk.gdshader")
	m.set_shader_parameter("noise_tex", Kit.noise())
	m.set_shader_parameter("phase", phase)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.visibility_range_end = 60.0
	parent.add_child(mi)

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
	var fx := _coll_fx()                   # what flickers, sparks and follows the daylight down here
	# ---- the pump house: brick, a door to the south, the stair well in its floor
	var ph := Rect2(PUMP.x - 3.5, PUMP.z - 6.0, 7.0, 12.0)
	_room(n, ph, g, g + 3.4, brick, {"s": [[PUMP.x - 2.6, PUMP.x - 1.2]]}, null, Game.mat("Concrete035", 3.0, Color(0.5, 0.5, 0.47)), [], 2.2)
	w.put("steeldoor", w._o(2.1, "y", {"dirt": 0.8, "rust": 0.7}), Vector3(PUMP.x - 1.0, g, PUMP.z + 6.6), 110.0, false)
	w.put("elpanel", w._o(1.4, "y", {"dirt": 0.8}), Vector3(PUMP.x - 3.2, g, PUMP.z + 4.5), 90.0, false)
	_pump_set(n, Vector3(PUMP.x - 1.6, g, PUMP.z - 3.8), 1.6, -INF, 0.0)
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
		_pump_set(n, Vector3(60.0, FL, z), 2.2, hall_top)
	w.put("rusty_pipes", w._o(3.6, "x", {"pick": "Object_4", "rust": 0.6}), Vector3(hall.position.x + 0.5, FL + 2.6, hall.get_center().y), 90.0, false)
	w.put("valve_wheel", w._o(0.7, "x", {"pick": "", "rust": 0.6}), Vector3(hall.position.x + 0.2, FL + 1.3, hall.position.y + 7.0), 0.0, false, Vector3(0, 0, PI / 2.0))
	var rail_a := Vector3(hole.position.x - 0.05, top.y + 0.95, top.z)
	var rail_b := Vector3(hole.position.x - 0.05, bottom.y + 0.95, bottom.z)
	var rail: MeshInstance3D = w.box(n, (rail_a + rail_b) / 2.0, Vector3(0.05, 0.05, rail_a.distance_to(rail_b)), w.m_metal, false)
	rail.rotation.x = -atan2(rail_a.y - rail_b.y, rail_a.z - rail_b.z)
	# light: a caged lamp on the wall over the pumps, a bad one hanging at the stairs' foot, the day down the well
	_coll_lamp(n, Vector3(hall.position.x + 0.27, FL + 3.4, -123.0), Vector3.LEFT, 0.27, Color(1.0, 0.76, 0.48), "on", 2.4, 9.0, true, fx)
	_coll_lamp(n, Vector3(62.7, hall_top - 1.1, -127.9), Vector3.UP, 1.0, Color(0.74, 0.95, 0.72), "flicker", 1.5, 7.5, false, fx)
	_coll_sky(n, Vector3(PUMP.x - 1.6, g + 2.2, PUMP.z + 5.4), Vector3(63.5, FL + 0.6, -124.5), 32.0, 13.0, 2.6, true, fx)
	_coll_hall(n, hall, hall_top)
	_shelter(n, Vector3(hall.get_center().x, (FL + hall_top) / 2.0, hall.get_center().y), Vector3(hall.size.x, hall_top - FL - 0.2, hall.size.y))
	_probe(n, Vector3(hall.get_center().x, (FL + hall_top) / 2.0, hall.get_center().y), Vector3(hall.size.x, hall_top - FL, hall.size.y), Color(0.6, 0.65, 0.6), 0.1)
	# ---- the collector
	var col := Rect2(61.5, -235.0, 4.0, 105.7)                 # (z -235..-129.3: the hall's north wall is its end)
	var top_c := FL + 3.2
	_room(n, col, FL, top_c, wall, {"w": [[-165.0, -162.0]], "e": [[-218.0, -214.0], [-146.6, -144.4]], "n": [[62.0, 65.0]]}, floor_m, ceil_m, [], 2.45, ["s"])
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
	w.put("jbox", w._o(0.5, "y", {"dirt": 0.9}), Vector3(65.3, FL + 2.5, deep.y + 2.4), -90.0, false)
	_coll_drowned(n, deep, fx)
	_words(n, Vector3(61.52, FL + 1.6, deep.y + 3.0), 90.0, "ВОДА КУСАЕТСЯ", 0.32, Color(0.75, 0.1, 0.06), true, 2.4)
	# lamps that half work (warm, or a sick green-white; one dead in the water, one by the nest), a pipe along the ceiling, drips
	var lamps := [[-134.0, "on", true, true], [-146.5, "on", false, false], [-159.0, "on", false, true], [-171.5, "on", false, false], [-184.0, "dead", false, true],
		[-196.5, "flicker", false, false], [-209.0, "on", true, true], [-221.5, "dead", false, false], [-234.0, "on", false, false]]
	for k in lamps.size():
		var west := k % 2 == 0
		var lc := Color(1.0, 0.74, 0.45) if lamps[k][3] else Color(0.72, 0.95, 0.7)
		_coll_lamp(n, Vector3(61.77 if west else 65.23, FL + 2.55, lamps[k][0]), Vector3.LEFT if west else Vector3.RIGHT, 0.27, lc, lamps[k][1], 2.0, 8.5, lamps[k][2], fx)
	var pipe: MeshInstance3D = w.cyl(n, Vector3(65.1, top_c - 0.25, col.get_center().y), 0.12, col.size.y, w.m_rust, false)
	pipe.rotation_degrees = Vector3(90, 0, 0)
	for k in 6:
		var d := Node3D.new()
		d.position = Vector3(63.5, top_c - 0.2, -140.0 - k * 17.0)
		n.add_child(d)
		Sfx.source(d, "drip_%d" % (k % 6 + 1), -14.0, 2.0)
	_shelter(n, Vector3(63.5, FL + 1.6, col.get_center().y), Vector3(col.size.x, 3.0, col.size.y))
	_probe(n, Vector3(63.5, FL + 1.6, col.get_center().y), Vector3(col.size.x, 3.2, col.size.y), Color(0.55, 0.65, 0.6), 0.1)
	_coll_tunnel(n, col, top_c, fx)
	# the niche off the east wall where someone slept: "the hotel"
	var niche := Rect2(65.8, -147.0, 2.2, 3.0)
	_room(n, niche, FL, FL + 2.45, wall, {}, floor_m, ceil_m, [], 2.45, ["w"])
	_shelter(n, Vector3(niche.get_center().x, FL + 1.2, niche.get_center().y), Vector3(niche.size.x, 2.3, niche.size.y))
	_probe(n, Vector3(niche.get_center().x, FL + 1.2, niche.get_center().y), Vector3(niche.size.x, 2.45, niche.size.y), Color(0.9, 0.8, 0.65), 0.1)
	_coll_niche(n, niche)
	# ---- Krot's den, west
	var den := Rect2(52.0, -170.0, 9.2, 12.0)
	var den_top := FL + 2.6
	_room(n, den, FL, den_top, brick, {}, floor_m, ceil_m, [], 2.45, ["e"])
	_shelter(n, Vector3(den.get_center().x, FL + 1.3, den.get_center().y), Vector3(den.size.x, 2.4, den.size.y))
	_probe(n, Vector3(den.get_center().x, FL + 1.3, den.get_center().y), Vector3(den.size.x, 2.6, den.size.y), Color(1.0, 0.8, 0.6), 0.09)
	w.put("mattress", w._o(1.9, "x", {"dirt": 0.9}), Vector3(53.4, FL, -167.5), 90.0, false)
	w.put("sovtable", w._o(0.86, "y", {"dirt": 0.6}), Vector3(57.0, FL, -168.6), 0.0, false)
	w.put("lantern", w._o(0.3, "y", {"moss": 0.0}), Vector3(57.3, FL + 0.86, -168.3), 0.0, false)
	var lamp := _light(n, Vector3(57.3, FL + 1.3, -168.3), Color(1.0, 0.72, 0.4), 1.2, 6.5, false)
	fx["flame"].append([lamp, 1.2, 0.0])
	var crate: Vector3 = w.put("ammocrate", w._o(0.95, "x", {"dirt": 0.6}), Vector3(53.0, FL, -160.0), 20.0, true)
	_coll_den(n, crate.y, fx)
	w.put("cratesbarrels", w._o(2.4, "x", {"dirt": 0.6}), Vector3(58.5, FL, -159.6), 0.0, true)
	w.put("vodka", w._o(0.3, "y"), Vector3(56.6, FL + 0.86, -168.9), 0.0, false)
	_paper("collector_krot", Vector3(56.7, FL + 0.88, -168.2), "Krot's notebook", COLLECTOR_NOTES)
	_cache("collector_stash", Vector3(53.2, FL, -169.0), 90.0, "weaponbox", 1.1, "x", "Krot's stash", "the storm collector",
		[{"kind": "give", "id": "suit:merc_hood", "n": 1}, {"kind": "money", "n": 900}, {"kind": "medkit", "n": 1}, {"kind": "give", "id": "anti-rad", "n": 1}, {"kind": "item", "name": "vodka"}])
	_words(n, Vector3(61.52, FL + 1.7, -160.0), 90.0, "КРОТ →", 0.3, Color(0.85, 0.8, 0.7), true, 1.6)      # (read from the tunnel, the den is to the right)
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
	_coll_hatch(n, g2, fx)
	_shelter(n, Vector3(63.5, (FL + e_top) / 2.0 - 0.5, -238.0), Vector3(3.0, e_top - FL - 1.0, 5.0))
	_words(n, Vector3(63.5, FL + 2.8, -234.97), 0.0, "ВЫХОД", 0.3, Color(0.85, 0.8, 0.7), true)
	w._place("out_collector", Vector3(62.5, FL, -133.0), "the storm collector", 20.0)
	w._place("out_pump", _on(PUMP + Vector3(-1.9, 0, 7.5)), "the pump house", 6.0)
	w._place("out_hatch", _on(Vector3(63.5, 0, -249.0)), "the collector's hatch", 5.0)
	_pump_dress(n)
	_coll_run(n, fx)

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

# ---- the collector's own helpers: lamps, daylight, stains, sparks (_coll_run drives what moves)
## The lists the collector's timers drive, and its own dice.
func _coll_fx() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6091
	var sky := StandardMaterial3D.new()          # the sky at the top of a vent shaft, seen between its slats
	sky.albedo_color = Color(0.7, 0.75, 0.8)
	sky.emission_enabled = true
	sky.emission = Color(0.78, 0.84, 0.92)
	sky.emission_energy_multiplier = 2.5
	var beam := ShaderMaterial.new()             # a shaft of it in the damp air (soft-edged, faint: the dark tunnel's exposure lifts it)
	beam.shader = load("res://shaders/shaft.gdshader")
	beam.set_shader_parameter("amount", 0.03)
	return {"r": rng, "t": 0.0, "flick": [], "flame": [], "sky_l": [], "sky_m": [[sky, 2.5]], "shaft": [[beam, 0.03]],
		"sky": sky, "beam": beam, "drips": [], "drip": 3.0, "big": Sfx.has("water_drip_big"), "crackle": []}

## A caged bulb: on an angle bracket out of a wall (mount: the way to the wall) or on a cord (mount UP).
## mode: "on", "flicker" (driven by _coll_run) or "dead" (dark glass: only a torch finds its cage).
func _coll_lamp(n: Node3D, at: Vector3, mount: Vector3, reach: float, col: Color, mode: String, energy: float, rng: float, shadow: bool, fx: Dictionary) -> void:
	var metal: Material = w.m_metal
	var cap := at + Vector3(0, 0.075, 0)
	if mount == Vector3.UP:
		w.cyl(n, cap + Vector3(0, reach / 2.0, 0), 0.007, reach, Game.flat(Color(0.05, 0.05, 0.05), 0.7), false)
	else:
		w.box(n, cap + mount * (reach / 2.0) + Vector3(0, 0.03, 0), Vector3(absf(mount.x) * reach + 0.03, 0.03, absf(mount.z) * reach + 0.03), metal, false)
		w.box(n, cap + mount * (reach - 0.01), Vector3(absf(mount.z) * 0.1 + 0.02, 0.14, absf(mount.x) * 0.1 + 0.02), metal, false)
	w.cyl(n, cap, 0.085, 0.05, metal, false, 0.06)
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		w.box(n, at + Vector3(cos(a) * 0.074, -0.015, sin(a) * 0.074), Vector3(0.008, 0.15, 0.008), metal, false)
	for y in [-0.09, -0.01]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.068
		tm.outer_radius = 0.08
		tm.rings = 12
		tm.ring_segments = 4
		ring.mesh = tm
		ring.material_override = metal
		ring.position = at + Vector3(0, y, 0)
		n.add_child(ring)
	w.box(n, at + Vector3(0, -0.09, 0), Vector3(0.15, 0.008, 0.008), metal, false)
	w.box(n, at + Vector3(0, -0.09, 0), Vector3(0.008, 0.008, 0.15), metal, false)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.1
	sm.radial_segments = 12
	sm.rings = 6
	bulb.mesh = sm
	bulb.position = at
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(bulb)
	if mode == "dead":
		bulb.material_override = Game.flat(Color(0.3, 0.29, 0.25), 0.12)
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 4.0
	bulb.material_override = m
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.3          # a pool round the lamp and the dark between
	l.shadow_enabled = shadow
	l.position = at - (Vector3(0, 0.03, 0) if mount == Vector3.UP else mount * 0.05)
	n.add_child(l)
	if mode == "flicker":
		fx["flick"].append([l, m, energy, (fx["r"] as RandomNumberGenerator).randf() * 6.0])

## Daylight falling in from above (a door, the hatch, a vent): a spot whose strength follows the hour (_coll_run).
func _coll_sky(n: Node3D, from: Vector3, to: Vector3, angle: float, rng: float, energy: float, shadow: bool, fx: Dictionary) -> SpotLight3D:
	var sl := SpotLight3D.new()
	sl.light_color = Color(0.84, 0.89, 1.0)
	sl.spot_angle = angle
	sl.spot_range = rng
	sl.light_energy = energy
	sl.shadow_enabled = shadow
	var d := (to - from).normalized()
	sl.transform = Transform3D(Basis.looking_at(d, Vector3.FORWARD if absf(d.y) > 0.98 else Vector3.UP), from)
	n.add_child(sl)
	fx["sky_l"].append([sl, energy])
	return sl

## A round bar from a to b (a pipe, a cable).
func _coll_rod(n: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = w.cyl(n, (a + b) / 2.0, r, a.distance_to(b), m, false)
	var d := (b - a).normalized()
	if d.y < 0.0:
		d = -d
	if d.distance_to(Vector3.UP) > 0.001:
		mi.basis = Basis(Quaternion(Vector3.UP, d))
	return mi

## A decal's frame on a wall facing `nrm`: its x runs down the wall (the stains' "down"), z along it.
func _coll_wall(nrm: Vector3) -> Basis:
	return Basis(Vector3.DOWN, nrm, Vector3.DOWN.cross(nrm))

## A stain projected onto whatever is there: "wet", "salt", "oil" (also soot, darker modulate) or "puddle" (glossy).
## size: x down the wall (or across the floor), y how deep it reaches, z along.
func _coll_decal(n: Node3D, at: Vector3, bs: Basis, size: Vector3, kind: String, mod := Color.WHITE) -> void:
	var t: Array = _coll_tex(kind)
	var d := Decal.new()
	d.texture_albedo = t[0]
	d.texture_orm = t[1]
	d.size = size
	d.modulate = mod
	d.upper_fade = 0.15
	d.lower_fade = 0.15
	d.normal_fade = 0.4
	d.distance_fade_enabled = true
	d.distance_fade_begin = 30.0
	d.distance_fade_length = 8.0
	d.transform = Transform3D(bs, at)
	n.add_child(d)

var _coll_texs := {}

## The stains, drawn once: the image's x is the decal's x (down a wall), its y the decal's z.
func _coll_tex(kind: String) -> Array:
	if _coll_texs.has(kind):
		return _coll_texs[kind]
	var fn := FastNoiseLite.new()
	fn.seed = {"wet": 3, "salt": 5, "oil": 7, "puddle": 9}[kind]
	fn.frequency = 0.05
	fn.fractal_octaves = 3
	var S := 96
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var ink: Color = {"wet": Color(0.05, 0.055, 0.045), "salt": Color(0.86, 0.85, 0.79), "oil": Color(0.03, 0.026, 0.02), "puddle": Color(0.045, 0.05, 0.045)}[kind]
	for y in S:
		var v := (float(y) + 0.5) / S
		var side := smoothstep(0.0, 0.14, v) * (1.0 - smoothstep(0.86, 1.0, v))
		var reach := 0.35 + 0.6 * (fn.get_noise_1d(y * 2.0 + 300.0) * 0.5 + 0.5)
		var strong := clampf(fn.get_noise_1d(y * 3.0) * 1.4 + 0.55, 0.0, 1.0)
		for x in S:
			var u := (float(x) + 0.5) / S
			var a := 0.0
			if kind == "wet":           # runs from the top, each its own length
				a = strong * (1.0 - smoothstep(reach - 0.3, reach, u)) * smoothstep(0.0, 0.06, u) * (0.7 + 0.3 * fn.get_noise_2d(x * 3.0, y * 9.0)) * side * 0.75
			elif kind == "salt":        # a white crust along the top, ragged below
				var crust := smoothstep(-0.1, 0.35, fn.get_noise_2d(x * 4.0, y * 4.0))
				a = crust * (1.0 - smoothstep(0.15, 0.25 + 0.6 * reach * strong, u)) * side * 0.85
			else:                       # a blot with a ragged edge
				var d := Vector2(u - 0.5, v - 0.5).length() * 2.0
				var edge := 0.72 + 0.25 * fn.get_noise_2d(x * 2.0, y * 2.0)
				a = (1.0 - smoothstep(edge - 0.3, edge, d)) * (0.75 + 0.25 * fn.get_noise_2d(x * 6.0 + 50.0, y * 6.0)) * (0.85 if kind == "oil" else 0.9)
			img.set_pixel(x, y, Color(ink, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	var orm := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	orm.fill(Color(1.0, {"wet": 0.3, "salt": 0.95, "oil": 0.2, "puddle": 0.03}[kind], 0.0))
	_coll_texs[kind] = [ImageTexture.create_from_image(img), ImageTexture.create_from_image(orm)]
	return _coll_texs[kind]

## The pump hall's cables and grime.
func _coll_hall(n: Node3D, hall: Rect2, hall_top: float) -> void:
	var tray := Game.mat("Rust009", 1.2, Color(0.55, 0.55, 0.52))
	var black := Game.flat(Color(0.04, 0.04, 0.04), 0.6)
	var ty := hall_top - 0.35
	var z0 := hall.position.y + 0.3
	var z1 := hall.end.y - 0.3
	var zc := (z0 + z1) / 2.0
	var x := 61.6
	w.box(n, Vector3(x, ty, zc), Vector3(0.3, 0.015, z1 - z0), tray, false)            # a cable tray under the ceiling
	for sx in [-0.15, 0.15]:
		w.box(n, Vector3(x + sx, ty + 0.03, zc), Vector3(0.015, 0.06, z1 - z0), tray, false)
	var z := z0 + 0.4
	while z < z1:
		w.box(n, Vector3(x, (ty + hall_top) / 2.0, z), Vector3(0.015, hall_top - ty, 0.015), tray, false)
		z += 2.0
	for k in 3:
		_coll_rod(n, Vector3(x - 0.08 + k * 0.08, ty + 0.03, z0), Vector3(x - 0.08 + k * 0.08, ty + 0.03, z1), 0.018, black)
	for pz in [-125.0, -121.0]:          # down to each pump's motor
		var dz: float = pz - 0.85
		_coll_rod(n, Vector3(x - 0.1, ty, dz), Vector3(x - 0.1, FL + 1.75, dz), 0.025, black)
		_coll_rod(n, Vector3(x - 0.1, FL + 1.75, dz), Vector3(61.0, FL + 1.75, dz), 0.025, black)
	# damp down the walls, salt under the ceiling, a puddle, a dead rat in the corner
	_coll_decal(n, Vector3(hall.position.x, hall_top - 1.4, -119.0), _coll_wall(Vector3.RIGHT), Vector3(2.8, 0.5, 2.2), "wet")
	_coll_decal(n, Vector3(hall.end.x, hall_top - 1.1, -121.5), _coll_wall(Vector3.LEFT), Vector3(2.2, 0.5, 2.8), "wet")
	_coll_decal(n, Vector3(hall.position.x, hall_top - 0.5, -127.0), _coll_wall(Vector3.RIGHT), Vector3(1.0, 0.5, 3.0), "salt")
	_coll_decal(n, Vector3(61.8, FL, -127.4), Basis(Vector3.UP, 0.6), Vector3(1.4, 0.5, 2.0), "puddle")
	_coll_rat(n, Vector3(65.0, FL, -128.5), 200.0)

## The collector's walls and ceiling: pipes, damp, salt, puddles, drips, scrawls, vents with the day in them.
func _coll_tunnel(n: Node3D, col: Rect2, top_c: float, fx: Dictionary) -> void:
	var r: RandomNumberGenerator = fx["r"]
	var iron := Game.mat("Rust009", 1.0, Color(0.42, 0.4, 0.36))
	var paint := Game.mat("Rust009", 1.4, Color(0.34, 0.42, 0.35))
	# the ceiling pipe's flanges and straps; a painted pipe low on the west wall that turns into it by the hall
	var big: Array[Transform3D] = []
	var small: Array[Transform3D] = []
	var straps: Array[Transform3D] = []
	var z := col.end.y - 2.7
	while z > col.position.y + 1.0:
		big.append(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(65.1, top_c - 0.25, z)))
		small.append(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(61.68, FL + 2.25, z - 3.0)))
		straps.append(Transform3D(Basis.from_scale(Vector3(0.04, 0.16, 0.05)), Vector3(65.1, top_c - 0.07, z + 1.5)))
		straps.append(Transform3D(Basis.from_scale(Vector3(0.2, 0.035, 0.05)), Vector3(61.6, FL + 2.13, z - 1.5)))
		z -= 6.0
	w._mm(big, w._cyl_mesh(0.165, 0.165, 0.07), iron)
	w._mm(small, w._cyl_mesh(0.14, 0.14, 0.06), iron)
	w._mm(straps, BoxMesh.new(), iron)
	_coll_rod(n, Vector3(61.68, FL + 2.25, col.position.y), Vector3(61.68, FL + 2.25, -130.0), 0.09, paint)
	_coll_rod(n, Vector3(61.3, FL + 2.25, -130.0), Vector3(61.77, FL + 2.25, -130.0), 0.09, paint)
	# damp running down the walls, salt crusts under the ceiling (not over the openings)
	var keep_off := [[true, -166.0, -161.0], [false, -147.5, -143.5], [false, -219.0, -213.0]]
	z = col.end.y - 2.0
	while z > col.position.y + 1.5:
		var west := r.randf() < 0.5
		var wd := r.randf_range(1.2, 3.2)
		var ok := true
		for k in keep_off:
			if k[0] == west and z + wd / 2.0 > k[1] and z - wd / 2.0 < k[2]:
				ok = false
		if ok:
			var h := r.randf_range(1.6, 2.9)
			var face := _coll_wall(Vector3.RIGHT if west else Vector3.LEFT)
			_coll_decal(n, Vector3(61.5 if west else 65.5, top_c - h / 2.0, z), face, Vector3(h, 0.5, wd), "wet")
			if r.randf() < 0.45:
				var hs := r.randf_range(0.6, 1.1)
				_coll_decal(n, Vector3(61.5 if west else 65.5, top_c - hs / 2.0, z + r.randf_range(-1.5, 1.5)), face, Vector3(hs, 0.5, r.randf_range(1.4, 2.8)), "salt")
		z -= r.randf_range(4.0, 7.5)
	# puddles that hold the lamps (none where it is all water)
	for k in 10:
		var pz := r.randf_range(col.position.y + 2.0, col.end.y - 2.0)
		if pz > -199.0 and pz < -179.0:
			continue
		_coll_decal(n, Vector3(62.05 if r.randf() < 0.5 else 64.95, FL, pz), Basis(Vector3.UP, r.randf() * TAU), Vector3(r.randf_range(0.7, 1.3), 0.4, r.randf_range(1.2, 2.4)), "puddle")
	# drips off the ceiling pipe's joints
	for dz in [-138.0, -156.0, -204.0, -228.0]:
		_coll_drip(n, Vector3(65.1, top_c - 0.42, dz), top_c - 0.42 - FL)
		_coll_decal(n, Vector3(65.0, FL, dz), Basis(Vector3.UP, r.randf() * TAU), Vector3(0.9, 0.4, 1.1), "puddle")
		fx["drips"].append(Vector3(65.1, FL + 0.3, dz))
	# what people wrote (west wall: read from the tunnel, the right hand is north; east wall: the left hand is)
	var chalk := Color(0.8, 0.79, 0.72)
	var red := Color(0.62, 0.1, 0.06)
	for t in [[true, -137.0, 1.5, "К ЛЮКУ →", chalk, 0.26], [false, -152.5, 1.65, "← ВЫХОД 100 м", red, 0.24],
			[false, -177.0, 1.8, "ТОК В ВОДЕ!!!", red, 0.3], [true, -199.5, 1.6, "← ВОДА. ТОК!", chalk, 0.28],
			[false, -211.0, 1.6, "НЕ ХОДИ ←\nТАМ ЖРУТ", red, 0.24], [true, -227.5, 1.3, "ЗДЕСЬ БЫЛ ВАСЯ\n1998", chalk, 0.18],
			[true, -141.5, 1.1, "+ + +   |||| ||", chalk, 0.16], [false, -232.0, 1.7, "ДОМОЙ →", chalk, 0.24]]:
		_words(n, Vector3(61.52 if t[0] else 65.48, FL + t[2], t[1]), 90.0 if t[0] else -90.0, t[3], t[5], t[4], true, 2.2)
	_coll_rat(n, Vector3(64.95, FL, -152.8), 30.0)
	_coll_rat(n, Vector3(62.1, FL, -203.5), 140.0)
	# vents in the ceiling under the pipes on the surface
	for vz in [-152.0, -176.0, -226.0]:
		_coll_vent(n, Vector3(62.1, top_c, vz), fx)

## Water gathering on a pipe and falling, a drop at a time.
func _coll_drip(n: Node3D, at: Vector3, fall: float) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.gravity = Vector3(0, -9.8, 0)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.8, 0.82, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.albedo_texture = Fx.streak_tex()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.05)
	q.material = m
	var p := GPUParticles3D.new()
	p.amount = 1
	p.lifetime = sqrt(2.0 * fall / 9.8)
	p.process_material = pm
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-0.3, -fall - 0.2, -0.3), Vector3(0.6, fall + 0.4, 0.6))
	p.position = at
	n.add_child(p)

## A vent grille in the ceiling, the day showing through it (its pipe stands on the surface above, see _pump_dress).
func _coll_vent(n: Node3D, at: Vector3, fx: Dictionary) -> void:
	var metal: Material = w.m_metal
	w.box(n, at + Vector3(0, -0.006, 0), Vector3(0.6, 0.01, 0.6), fx["sky"], false)
	for k in 5:
		w.box(n, at + Vector3(-0.24 + k * 0.12, -0.035, 0), Vector3(0.045, 0.05, 0.6), metal, false)
	for e in [[Vector3(0, -0.035, 0.31), Vector3(0.68, 0.05, 0.05)], [Vector3(0, -0.035, -0.31), Vector3(0.68, 0.05, 0.05)],
			[Vector3(0.31, -0.035, 0), Vector3(0.05, 0.05, 0.68)], [Vector3(-0.31, -0.035, 0), Vector3(0.05, 0.05, 0.68)]]:
		w.box(n, at + e[0], e[1], metal, false)
	_coll_sky(n, at + Vector3(0, -0.08, 0), at + Vector3(0.15, -3.0, 0.4), 22.0, 5.0, 3.2, false, fx)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.26
	cm.bottom_radius = 0.95
	cm.height = 3.0
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	cone.material_override = fx["beam"]
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.position = at + Vector3(0.05, -1.55, 0.13)
	n.add_child(cone)
	_coll_decal(n, Vector3(at.x + 0.1, FL, at.z + 0.2), Basis(), Vector3(1.1, 0.4, 1.0), "puddle")     # the rain that gets in

## Someone's bed in the niche: a mattress, a sleeping bag, tins, a burnt-down candle, the bottle.
func _coll_niche(n: Node3D, niche: Rect2) -> void:
	var c := niche.get_center()
	w.put("mattress", w._o(1.9, "x", {"dirt": 1.0}), Vector3(c.x + 0.1, FL, c.y), 90.0, false)
	w.put("sleepingbag", w._o(1.7, "z", {"dirt": 0.9, "sat": 0.6}), Vector3(c.x + 0.15, FL + 0.08, c.y + 0.1), 8.0, false)
	for e in [["conserve", 0.1, "y", Vector3(67.75, FL, -146.5), 0.0], ["conserve", 0.1, "y", Vector3(67.6, FL, -146.68), 30.0],
			["condmilk", 0.085, "y", Vector3(67.82, FL, -146.25), 0.0], ["dirtybottle", 0.3, "y", Vector3(67.75, FL, -144.35), 0.0],
			["newspapers", 0.4, "x", Vector3(66.2, FL, -146.55), 20.0]]:
		w.put(e[0], w._o(e[1], e[2], {"dirt": 0.7, "moss": 0.0}), e[3], e[4], false)
	w.put("cans", w._o(0.12, "x", {"pick": "Can_02", "rust": 0.6, "moss": 0.0}), Vector3(67.6, FL + 0.03, -144.6), 70.0, false, Vector3(0, 0, PI / 2.0))
	_coll_candle(n, Vector3(67.78, FL, -146.85), false)
	_words(n, Vector3(65.48, FL + 2.62, -145.5), -90.0, "ГОСТИНИЦА У КРОТА", 0.16, Color(0.8, 0.79, 0.72), true, 1.9)

## A candle stub (lit: a flame, no light of its own) with its wax run out round it; returns where the flame is.
func _coll_candle(n: Node3D, at: Vector3, lit: bool) -> Vector3:
	var h := 0.05 + absf(sin(at.x * 7.0 + at.z)) * 0.06
	w.cyl(n, at + Vector3(0, h / 2.0, 0), 0.016, h, Game.flat(Color(0.86, 0.82, 0.68), 0.6), false)
	w.cyl(n, at + Vector3(0, 0.004, 0), 0.03, 0.008, Game.flat(Color(0.84, 0.8, 0.66), 0.6), false)
	var f := at + Vector3(0, h + 0.016, 0)
	if lit:
		var fl := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.008
		sm.height = 0.03
		fl.mesh = sm
		fl.material_override = Game.flat(Color(1.0, 0.62, 0.26), 0.5, 6.0)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.position = f
		n.add_child(fl)
	return f

## Krot's den: the stove's glow, candles by the lantern and on the crate.
func _coll_den(n: Node3D, crate_h: float, fx: Dictionary) -> void:
	w.put("potbelly", w._o(2.0, "y", {"skip": ["Plane_000"], "dirt": 0.8, "rust": 0.6}), Vector3(55.4, FL, -158.75), 180.0, true)
	var glow := _light(n, Vector3(55.4, FL + 0.4, -159.5), Color(1.0, 0.45, 0.16), 0.9, 3.4, false, false)
	fx["flame"].append([glow, 0.9, 1.3])
	_coll_decal(n, Vector3(55.4, FL, -159.7), Basis(), Vector3(1.4, 0.4, 1.2), "oil", Color(0.6, 0.6, 0.6))      # ash and soot before it
	var f := _coll_candle(n, Vector3(57.5, FL + 0.86, -168.95), true)
	var cl := _light(n, f + Vector3(0, 0.06, 0), Color(1.0, 0.66, 0.32), 0.45, 3.0, false, false)
	fx["flame"].append([cl, 0.45, 2.9])
	_coll_candle(n, Vector3(53.1, FL + crate_h, -160.05), true)
	_coll_candle(n, Vector3(52.95, FL + crate_h, -159.85), true)

## A dead rat on its side.
func _coll_rat(n: Node3D, at: Vector3, yaw: float) -> void:
	var rat := Node3D.new()
	n.add_child(rat)
	rat.position = at
	rat.rotation_degrees.y = yaw
	var fur := Game.flat(Color(0.17, 0.15, 0.13), 0.95)
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.042
	cm.height = 0.2
	body.mesh = cm
	body.material_override = fur
	body.rotation_degrees = Vector3(0, 0, 90)
	body.scale = Vector3(0.8, 1.0, 1.0)
	body.position = Vector3(0, 0.034, 0)
	rat.add_child(body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.05
	head.mesh = sm
	head.material_override = fur
	head.scale = Vector3(1.5, 1.0, 1.0)
	head.position = Vector3(0.12, 0.03, 0.0)
	rat.add_child(head)
	var pink := Game.flat(Color(0.45, 0.32, 0.3), 0.8)
	_coll_rod(rat, Vector3(-0.1, 0.014, 0), Vector3(-0.2, 0.008, 0.05), 0.005, pink)
	_coll_rod(rat, Vector3(-0.2, 0.008, 0.05), Vector3(-0.28, 0.006, 0.02), 0.004, pink)
	for lx in [0.05, -0.05]:
		_coll_rod(rat, Vector3(lx, 0.035, 0.03), Vector3(lx + 0.02, 0.04, 0.08), 0.006, pink)

## The drowned stretch: sparks skating over the water with blue flashes, the hum, the torn cable, a body.
func _coll_drowned(n: Node3D, deep: Vector2, fx: Dictionary) -> void:
	var wy := FL + 0.38
	var mid := (deep.x + deep.y) / 2.0
	var cable := Game.flat(Color(0.04, 0.04, 0.04), 0.6)
	var pts := [Vector3(65.25, FL + 2.38, deep.y + 2.4), Vector3(65.1, FL + 1.9, deep.y + 1.2), Vector3(64.75, FL + 1.05, deep.y - 0.2), Vector3(64.35, wy + 0.05, deep.y - 1.1)]
	for i in pts.size() - 1:
		_coll_rod(n, pts[i], pts[i + 1], 0.022, cable)
	var tip: Vector3 = pts[-1]
	var copper := Game.flat(Color(0.7, 0.4, 0.2), 0.35)
	for k in 5:                         # its frayed copper
		var a := TAU * k / 5.0
		_coll_rod(n, tip, tip + Vector3(cos(a) * 0.05, -0.02 + 0.03 * sin(a * 2.0), sin(a) * 0.05), 0.004, copper)
	var bl := OmniLight3D.new()
	bl.light_color = Color(0.55, 0.72, 1.0)
	bl.omni_range = 6.5
	bl.light_energy = 0.0
	bl.visible = false
	n.add_child(bl)
	fx["crackle"].append({"p": _coll_sparks(n, 28, 0.35, 0.85), "l": bl, "e": 3.2, "at": Vector3(63.5, wy + 0.02, mid),
		"box": Vector3(1.6, 0, (deep.y - deep.x) / 2.0 - 0.5), "gap": Vector2(0.12, 1.0), "hold": 0.0, "wait": 0.5})
	var tl := OmniLight3D.new()
	tl.light_color = Color(0.75, 0.85, 1.0)
	tl.omni_range = 3.0
	tl.light_energy = 0.0
	tl.visible = false
	n.add_child(tl)
	fx["crackle"].append({"p": _coll_sparks(n, 16, 0.4, 0.3), "l": tl, "e": 1.8, "at": tip, "box": Vector3.ZERO, "gap": Vector2(0.7, 3.2), "hold": 0.0, "wait": 1.5})
	if Sfx.has("hum_electric"):         # the live water hums
		var hum := Node3D.new()
		hum.position = Vector3(63.5, FL + 1.0, mid)
		n.add_child(hum)
		Sfx.source(hum, "hum_electric", -10.0, 2.5)
	# one who tried it, face down, mostly under
	var opts: Dictionary = w._o(1.8, "x", {"dirt": 1.0, "bright": 0.6, "moss": 0.0, "sat": 0.6})
	var it: Dictionary = Kit.item("dead_stalker", opts)
	var h: float = (it["size"] as Vector3).y if it.get("ok", false) else 0.6       # (a model that fails to load leaves {})
	w.put("dead_stalker", opts, Vector3(63.2, wy - maxf(h - 0.24, 0.0), mid - 1.5), 75.0, false)

## A burst of blue-white sparks, restarted by _coll_crackle; `flat` near 1 keeps them skating over the water.
func _coll_sparks(n: Node3D, amount: int, life: float, flat: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.2
	pm.direction = Vector3.UP
	pm.spread = 90.0
	pm.flatness = flat
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.6
	pm.gravity = Vector3(0, -5.0, 0)
	pm.damping_min = 1.5
	pm.damping_max = 3.0
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	pm.color = Color(0.8, 0.9, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Fx.streak_tex()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.14)
	q.material = m
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.75
	p.emitting = false
	p.process_material = pm
	p.draw_pass_1 = q
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 3, 4))
	n.add_child(p)
	return p

## Now and then the current gets out: a burst of sparks somewhere in `box` round `at`, a flash of light.
func _coll_crackle(s: Dictionary, dt: float) -> void:
	var l: OmniLight3D = s["l"]
	var hold: float = s["hold"]
	if hold > 0.0:
		s["hold"] = hold - dt
		l.light_energy = randf_range(0.6, 1.0) * float(s["e"])
	else:
		l.light_energy *= 0.35
		s["wait"] = float(s["wait"]) - dt
		if float(s["wait"]) <= 0.0:
			var gap: Vector2 = s["gap"]
			var box: Vector3 = s["box"]
			s["wait"] = randf_range(gap.x, gap.y)
			s["hold"] = randf_range(0.05, 0.22)
			var q: Vector3 = s["at"] + Vector3(randf_range(-box.x, box.x), 0.0, randf_range(-box.z, box.z))
			var ps: GPUParticles3D = s["p"]
			ps.position = q
			ps.restart()
			l.position = q + Vector3(0, 0.45, 0)
			if randf() < 0.4:
				Sfx.at("anom_electro", q, -20.0, 3.0, 0.1, 1.4)
	l.visible = l.light_energy > 0.04

## The far end's way out: a weathered collar round the hole, roofed over its south half, two steel leaves
## thrown open, staples down the wall, leaves blown onto the stairs, warnings stencilled on, the day falling in.
func _coll_hatch(n: Node3D, g2: float, fx: Dictionary) -> void:
	var r: RandomNumberGenerator = fx["r"]
	var conc := Game.mat("Concrete042C", 2.0, Color(0.52, 0.52, 0.48))
	var lip := Game.mat("Concrete035", 2.0, Color(0.58, 0.58, 0.54))
	var top := g2 + 0.9
	var low := g2 - 0.42
	for e in [[Vector3(63.5, 0, -240.8), Vector3(3.8, 0, 0.4)], [Vector3(61.8, 0, -244.0), Vector3(0.4, 0, 6.8)], [Vector3(65.2, 0, -244.0), Vector3(0.4, 0, 6.8)]]:
		var c: Vector3 = e[0]
		var sz: Vector3 = e[1]
		w.box(n, Vector3(c.x, (low + top) / 2.0, c.z), Vector3(sz.x, top - low, sz.z), conc)
		w.box(n, Vector3(c.x, top + 0.035, c.z), Vector3(sz.x + 0.08, 0.07, sz.z + 0.08), lip, false)
	w.box(n, Vector3(63.5, top + 0.11, -242.0), Vector3(3.8, 0.22, 2.8), conc)          # the roof over its south half
	w.cyl(n, Vector3(64.6, top + 0.5, -241.6), 0.11, 0.6, w.m_rust, false)               # and its air pipe
	w.cyl(n, Vector3(64.6, top + 0.84, -241.6), 0.2, 0.08, w.m_rust, false)
	for d in [[Vector3(65.4, top - 0.55, -244.3), _coll_wall(Vector3.RIGHT), Vector3(1.2, 0.4, 3.4)], [Vector3(63.5, top - 0.5, -240.6), _coll_wall(Vector3.BACK), Vector3(1.3, 0.4, 3.2)],
			[Vector3(61.6, top - 0.6, -243.5), _coll_wall(Vector3.LEFT), Vector3(1.2, 0.4, 3.0)]]:
		_coll_decal(n, d[0], d[1], d[2], "wet")
	_words(n, Vector3(63.5, g2 + 0.5, -240.585), 0.0, "ГОРВОДОКАНАЛ\nКОЛЛЕКТОР  Л-7", 0.14, Color(0.82, 0.8, 0.72), false, 2.6)
	_words(n, Vector3(65.415, g2 + 0.45, -243.2), 90.0, "ОПАСНО!\nЗАГАЗОВАННОСТЬ", 0.14, Color(0.62, 0.1, 0.06), false, 2.4)
	# the leaves: the west one flung over onto the ground, the east one standing open
	_coll_leaf(n, Vector3(61.6, top + 0.07, -245.2), 1.0, 217.0, false)
	var east := _coll_leaf(n, Vector3(65.4, top + 0.07, -245.2), -1.0, -100.0, true)
	var no: Label3D = w._letter(east, Vector3(-0.7, -0.11, 0.55), "НЕ\nЗАКРЫВАТЬ!", 0.15, Color(0.62, 0.1, 0.06), true, 0.95)
	no.basis = Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))        # (on its ribbed side, upright)
	# staples down the east wall under the roof, from the stairs up to the rim
	var rise := (g2 + 0.03 - (FL + 0.02)) / 20.0
	var step_top := func(z: float) -> float:
		return g2 + 0.03 - rise * (19 - clampi(int((-236.5 - z) / 10.45 * 20.0), 0, 19))
	var st: Array[Transform3D] = []
	var y: float = step_top.call(-242.2) + 0.45
	while y < top - 0.1:
		st.append(Transform3D(Basis.from_scale(Vector3(0.025, 0.025, 0.4)), Vector3(64.86, y, -242.2)))
		for dz in [-0.19, 0.19]:
			st.append(Transform3D(Basis.from_scale(Vector3(0.14, 0.025, 0.025)), Vector3(64.93, y, -242.2 + dz)))
		y += 0.3
	w._mm(st, BoxMesh.new(), w.m_metal)
	# leaves blown in: thick on the top steps, a few all the way down, more on the roof
	var q := QuadMesh.new()
	q.size = Vector2(0.13, 0.13)
	var lists: Array = [[], [], []]
	for k in 140:
		var lx := r.randf_range(62.15, 64.85)
		var lz := -247.0 + pow(r.randf(), 1.8) * 10.3
		var ly: float = step_top.call(lz) if lz < -236.5 else FL
		if k >= 110:                        # on the roof
			lx = r.randf_range(61.7, 65.3)
			lz = r.randf_range(-243.3, -240.7)
			ly = top + 0.22
		lists[k % 3].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, -PI / 2.0 + r.randf_range(-0.25, 0.25)), Vector3(lx, ly + 0.006, lz)))
	var cols := [Color(0.42, 0.27, 0.12), Color(0.55, 0.4, 0.16), Color(0.3, 0.22, 0.13)]
	for i in 3:
		var xf: Array[Transform3D] = []
		xf.assign(lists[i])
		var lm := ShaderMaterial.new()                # real leaves from the atlas, one of eight per leaf
		lm.shader = load("res://shaders/litter_leaf.gdshader")
		lm.set_shader_parameter("atlas", load("res://assets/tex/flying_leaves.png"))
		lm.set_shader_parameter("tint", Vector3(cols[i].r, cols[i].g, cols[i].b) * 0.6)
		w._mm(xf, q, lm)
	_coll_sky(n, Vector3(63.5, g2 + 2.4, -248.6), Vector3(63.5, FL + 0.4, -238.0), 30.0, 14.0, 3.0, true, fx)

## One steel leaf of the hatch, hinged along z at `hinge`, reaching toward `s` x (+1 or -1) when shut, swung `deg` about z.
func _coll_leaf(n: Node3D, hinge: Vector3, s: float, deg: float, solid: bool) -> Node3D:
	var leaf := Node3D.new()
	n.add_child(leaf)
	leaf.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(deg)), hinge)
	var plate := Game.mat("Rust009", 1.2, Color(0.36, 0.4, 0.35))
	var iron: Material = w.m_rust
	w.box(leaf, Vector3(s * 0.7, 0.0, 0), Vector3(1.4, 0.03, 3.4), plate, solid)
	for x in [0.35, 1.05]:                  # ribs underneath
		w.box(leaf, Vector3(s * x, -0.05, 0), Vector3(0.05, 0.08, 3.3), iron, false)
	for z in [-1.1, 0.0, 1.1]:
		w.box(leaf, Vector3(s * 0.7, -0.05, z), Vector3(1.35, 0.08, 0.05), iron, false)
	for z in [-0.25, 0.25]:                 # the handle on top
		w.box(leaf, Vector3(s * 1.2, 0.05, z), Vector3(0.025, 0.08, 0.025), iron, false)
	w.box(leaf, Vector3(s * 1.2, 0.09, 0), Vector3(0.03, 0.03, 0.55), iron, false)
	for z in [-1.3, 0.0, 1.3]:              # hinges
		var h: MeshInstance3D = w.cyl(leaf, Vector3(0, 0, z), 0.045, 0.22, iron, false)
		h.rotation_degrees = Vector3(90, 0, 0)
	return leaf

## The timers: lamps that flicker, flames, the sparks (only with the player near), the day in the shafts, big drips.
func _coll_run(n: Node3D, fx: Dictionary) -> void:
	var fast := Timer.new()
	fast.wait_time = 0.05
	fast.autostart = true
	n.add_child(fast)
	fast.timeout.connect(func() -> void:
		if not is_instance_valid(Game.player):
			return
		var p: Vector3 = Game.player.global_position
		if p.x < 35.0 or p.x > 90.0 or p.z < -265.0 or p.z > -95.0:
			return
		fx["t"] = float(fx["t"]) + 0.05
		var t: float = fx["t"]
		for e in fx["flick"]:
			var ph: float = e[3]
			var k := clampf(0.8 + 0.3 * sin(t * 21.0 + ph) * sin(t * 6.3 + ph * 1.7), 0.1, 1.0)
			if fmod(t * 0.31 + ph, 1.0) > 0.88:
				k = 0.04 if randf() < 0.85 else 0.7
			(e[0] as Light3D).light_energy = float(e[2]) * k
			(e[1] as StandardMaterial3D).emission_energy_multiplier = 4.0 * k
		for e in fx["flame"]:
			var ph: float = e[2]
			(e[0] as Light3D).light_energy = float(e[1]) * (0.84 + 0.09 * sin(t * 9.1 + ph) + 0.07 * sin(t * 23.7 + ph * 3.1))
		for s in fx["crackle"]:
			_coll_crackle(s, 0.05))
	var slow := Timer.new()
	slow.wait_time = 0.5
	slow.autostart = true
	n.add_child(slow)
	var day := func() -> void:
		var h: float = Game.minutes / 60.0
		var f := clampf(minf(h - 5.2, 20.8 - h) / 1.4, 0.0, 1.0) * (1.0 - 0.45 * Game.rain)
		f = maxf(f, 0.04)                   # (the moon)
		for e in fx["sky_l"]:
			var sl: Light3D = e[0]
			sl.light_energy = float(e[1]) * f
			sl.visible = f > 0.05
		for e in fx["sky_m"]:
			(e[0] as StandardMaterial3D).emission_energy_multiplier = float(e[1]) * f
		for e in fx["shaft"]:
			(e[0] as ShaderMaterial).set_shader_parameter("amount", float(e[1]) * f)
		fx["drip"] = float(fx["drip"]) - 0.5
		if float(fx["drip"]) <= 0.0:
			fx["drip"] = randf_range(2.0, 7.0)
			var pts: Array = fx["drips"]
			if fx["big"] and not pts.is_empty():
				Sfx.at("water_drip_big", pts[randi() % pts.size()], -8.0, 3.5, 0.12)
	slow.timeout.connect(day)
	day.call()

# ============================================================ what people built round them
## Wooden poles, crossarms and sagging wires, kept in lists and drawn as multimeshes at the end.
var _pole_xf: Array[Transform3D] = []
var _arm_xf: Array[Transform3D] = []
var _cable_xf: Array[Transform3D] = []
var _board_xf: Array[Transform3D] = []

func _flush() -> void:
	w._mm(_pole_xf, w._cyl_mesh(0.1, 0.14, 8.6), Game.mat("Planks033B", 1.0, Color(0.36, 0.32, 0.28)), 60.0)
	w._mm(_arm_xf, w._unit_box(), Game.mat("Planks033B", 1.0, Color(0.32, 0.29, 0.25)), 60.0)
	w._mm(_cable_xf, w._unit_box(), Game.flat(Color(0.07, 0.07, 0.07), 0.5), 60.0)
	w._mm(_board_xf, w._unit_box(), Game.mat("Planks033B", 1.3, Color(0.46, 0.43, 0.39)), 30.0)

## A power or telegraph line along points (x, z): a pole every `step` m, some knocked over
## (`down`), their wires snapped and hanging.
func _power(pts: Array, step := 30.0, down := 0.08) -> Array:
	var at: Array = []
	var carry := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var L := a.distance_to(b)
		var t := carry
		while t <= L:
			at.append([a.lerp(b, t / L), (b - a) / L])
			t += step
		carry = t - L
	var prev: Array = []
	var tops: Array = []
	for s in at:
		var p2: Vector2 = s[0]
		var d2: Vector2 = s[1]
		var g := _on(Vector3(p2.x, 0, p2.y), -0.4)
		var fallen := _r.randf() < down
		var lean := Basis.from_euler(Vector3(_r.randf_range(-0.04, 0.04), 0, _r.randf_range(-0.04, 0.04)))
		if fallen:
			lean = Basis(Vector3(d2.x, 0, d2.y), _r.randf_range(0.9, 1.45) * (1.0 if _r.randf() < 0.5 else -1.0))
		_pole_xf.append(Transform3D(lean, g + lean * Vector3(0, 4.3, 0)))
		var side := Vector3(-d2.y, 0, d2.x)
		var top := g + lean * Vector3(0, 8.0, 0)
		_arm_xf.append(Transform3D(lean * Basis.looking_at(side, Vector3.UP) * Basis.from_scale(Vector3(0.1, 0.1, 1.7)), top))
		var tips := [top + lean * (side * -0.75 + Vector3(0, 0.08, 0)), top + lean * (side * 0.75 + Vector3(0, 0.08, 0)), top + lean * Vector3(0, 0.45, 0)]
		if not fallen:
			w._solid(g + Vector3(0, 4.0, 0), Vector3(0.3, 8.0, 0.3))
			tops.append(top)
		if not prev.is_empty():
			for k in 3:
				var a3: Vector3 = prev[k]
				var b3: Vector3 = tips[k]
				if fallen or prev.size() > 3:              # snapped: the end on the fallen pole's side lies on the ground
					var mid := a3.lerp(b3, 0.55)
					var low := _on(mid, 0.03)
					_cable(a3 if prev.size() == 3 else b3, low, 0.3)
				else:
					_cable(a3, b3, 0.5 + a3.distance_to(b3) * 0.012)
		prev = tips.duplicate()
		if fallen:
			prev.append(true)                            # (marks it: the next span is snapped too)
	return tops

func _cable(a: Vector3, b: Vector3, sag: float) -> void:
	var prev := a
	for i in range(1, 7):
		var t := i / 6.0
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		_cable_xf.append(w._seg(prev, p, 0.022))
		prev = p

## A sign on steel posts, its face towards `yaw` (0: +z). face: one of road_signs' boards;
## text: painted on a plate of its own colour. up: the ground under it is that much higher (a platform).
func _sign(at: Vector3, yaw: float, face := "", text := "", plate := Color(0.1, 0.24, 0.5), ink := Color(0.92, 0.92, 0.88), width := 0.0, tall := 2.3, posts := 1, up := 0.0, crossed := false) -> Node3D:
	var g := _on(at, up)
	var n: Node3D = w._node(g, yaw, "Sign")
	n.rotation.x = _r.randf_range(-0.04, 0.04)
	n.rotation.z = _r.randf_range(-0.05, 0.05)
	var pw := width if width > 0.0 else 0.72
	for k in posts:
		var x := 0.0 if posts == 1 else (float(k) - 0.5) * pw * 0.8
		w.cyl(n, Vector3(x, tall / 2.0, -0.04), 0.035, tall, w.m_metal, false)
	if face != "":
		w.put("road_signs", w._o(0.7, "x", {"pick": face, "dirt": 0.5, "sat": 0.7, "bright": 0.9}), g + n.basis * Vector3(0, tall - 0.72, 0), yaw, false)
	if text != "":
		var lines := text.split("\n").size()
		var ph := 0.16 + 0.22 * lines
		w.box(n, Vector3(0, tall - ph / 2.0, 0), Vector3(pw, ph, 0.035), Game.flat(plate, 0.65), false)
		_words(n, Vector3(0, tall - ph / 2.0, 0.021), 0.0, text, 0.16, ink, false, pw - 0.14)
		if crossed:
			w.box(n, Vector3(0, tall - ph / 2.0, 0.026), Vector3(pw * 1.02, 0.05, 0.005), Game.flat(Color(0.6, 0.08, 0.06), 0.6), false, Vector3(0, 0, rad_to_deg(atan2(ph, pw))))
	w._solid(g + Vector3(0, 1.0, 0), Vector3(0.15, 2.0, 0.15))
	return n

## A row of panels (a fence model) from a to b, each turned along it; `axis`: the model's long axis.
func _fence(a: Vector2, b: Vector2, model: String, len: float, axis: String, opts: Dictionary, miss := 0.1, solid := true) -> void:
	var d := b - a
	var L := d.length()
	var n := maxi(1, int(round(L / len)))
	var dir := d / L
	var yaw := rad_to_deg(atan2(-dir.y, dir.x)) if axis == "x" else rad_to_deg(atan2(dir.x, dir.y))
	for k in n:
		if _r.randf() < miss:
			continue
		var p := a + dir * (k + 0.5) * L / n
		w.put(model, w._o(len, axis, opts), Vector3(p.x, 0, p.y), yaw + _r.randf_range(-1.5, 1.5), solid, Vector3(_r.randf_range(-0.04, 0.04), 0, _r.randf_range(-0.03, 0.03)))

## A village picket fence: sections of 2.5 m, some leaning, some gone.
func _pickets(a: Vector2, b: Vector2) -> void:
	var d := b - a
	var L := d.length()
	var dir := d / L
	var d3 := Vector3(dir.x, 0, dir.y)
	var frame := Basis(d3, Vector3.UP, d3.cross(Vector3.UP))
	var n := maxi(1, int(round(L / 2.5)))
	var sl := L / n
	for s in n:
		if _r.randf() < 0.14:
			continue
		var lean := _r.randf_range(-0.08, 0.08) if _r.randf() < 0.75 else _r.randf_range(-0.7, 0.7)
		var c2 := a + dir * (s + 0.5) * sl
		var e0 := a + dir * s * sl
		var e1 := a + dir * (s + 1) * sl                # (each section follows the slope along its run)
		var climb := atan2(w.ground.at(e1.x, e1.y) - w.ground.at(e0.x, e0.y), sl)
		var bs := Basis(d3.cross(Vector3.UP).normalized(), climb) * Basis(d3, lean) * frame
		var c := _on(Vector3(c2.x, 0, c2.y), -0.08)
		for y in [0.35, 0.95]:
			_board_xf.append(Transform3D(bs * Basis.from_scale(Vector3(sl, 0.08, 0.03)), c + bs * Vector3(0, y, 0.03)))
		var k := 0.0
		while k < sl - 0.05:
			if _r.randf() > 0.08:
				var q := c + bs * Vector3(k - sl / 2.0 + 0.06, 0.62 + _r.randf_range(-0.04, 0.04), 0.0)
				_board_xf.append(Transform3D(bs * Basis.from_scale(Vector3(0.085, 1.25, 0.022)), q))
			k += 0.17

## A yard round a house: pickets on four sides of a box beside the road, a gate gap facing it.
func _yard(house: Vector2, along: Vector2, away: Vector2, half: float, near: float, far: float) -> void:
	var a := house + away * -near
	var z := house + away * far
	_pickets(a - along * half, a - along * 1.0)
	_pickets(a + along * 0.6, a + along * half)
	_pickets(a + along * half, z + along * half)
	_pickets(z + along * half, z - along * half)
	_pickets(z - along * half, a - along * half)

## A Soviet park lamp, 3.8 m: a concrete post on a plinth, a steel crook, a milky globe (or a cone shade) over the path.
## kind 0: standing, 1: its globe smashed, 2: leaning, 3: knocked down (the stump left).
func _lamp(p: Vector3, yaw: float, kind := 0) -> void:
	var g := _on(p, -0.05)
	var conc := Game.mat("Concrete035", 1.2, Color(0.5, 0.5, 0.47))
	var steel := Game.flat(Color(0.2, 0.22, 0.2), 0.75)
	var cone := _r.randf() < 0.35
	var root: Node3D = w._node(g, yaw, "ParkLamp")
	w.box(root, Vector3(0, 0.15, 0), Vector3(0.34, 0.3, 0.34), conc, false)
	var post: Node3D = root
	if kind == 3:                                  # down: the stump on its plinth, the rest in the grass
		w.cyl(root, Vector3(0, 0.55, 0), 0.1, 0.6, conc, false, 0.095)
		post = Node3D.new()
		root.add_child(post)
		post.position = Vector3(0, 0.14, -0.35)
		post.rotation = Vector3(-PI / 2.0 + 0.05, 0, 0.1)              # (lying along -z, its crook up)
		w._solid(g + root.basis * Vector3(0, 0.18, -2.4), Vector3(0.3, 0.3, 3.6), root.basis)
	else:
		if kind == 2:
			post = Node3D.new()
			root.add_child(post)
			post.rotation = Vector3(_r.randf_range(0.16, 0.24), 0, _r.randf_range(-0.06, 0.06))
		w._solid(g + Vector3(0, 1.9, 0), Vector3(0.3, 3.8, 0.3))
	var y0 := 0.85 if kind == 3 else 0.3
	w.cyl(post, Vector3(0, y0 + 1.6, 0), 0.1, 3.2, conc, false, 0.065)
	w.cyl(post, Vector3(0, y0 + 3.25, 0), 0.08, 0.12, steel, false)              # the steel cap, the crook out over the path
	var arm: MeshInstance3D = w.cyl(post, Vector3(0, y0 + 3.45, 0.22), 0.025, 0.5, steel, false)
	arm.rotation_degrees.x = 62.0
	var head := Vector3(0, y0 + 3.5, 0.45)
	w.cyl(post, head + Vector3(0, -0.04, 0), 0.05, 0.1, steel, false)
	if kind == 1 or (kind == 3 and not cone):     # smashed: the socket and a ring of glass teeth; the rest in the grass
		for k in 5:
			var t: MeshInstance3D = w.box(post, head + Vector3(cos(k * 1.26) * 0.08, -0.12, sin(k * 1.26) * 0.08), Vector3(0.05, _r.randf_range(0.04, 0.1), 0.01), Game.flat(Color(0.72, 0.72, 0.66), 0.25), false)
			t.rotation.y = -k * 1.26
		var shards: Array[Transform3D] = []
		for k in 14:
			var q := _on(g + root.basis * Vector3(_r.randf_range(-0.9, 0.9), 0, (-4.3 if kind == 3 else 0.45) + _r.randf_range(-0.9, 0.9)), 0.01)
			shards.append(Transform3D(Basis(Vector3.UP, _r.randf() * TAU).scaled(Vector3(_r.randf_range(0.03, 0.09), 0.006, _r.randf_range(0.03, 0.07))), q))
		w._mm(shards, w._unit_box(), Game.flat(Color(0.75, 0.75, 0.7), 0.2))
	elif cone:
		var sh := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.06
		cm.bottom_radius = 0.26
		cm.height = 0.24
		cm.radial_segments = 14
		cm.cap_bottom = false
		sh.mesh = cm
		sh.material_override = Game.flat(Color(0.2, 0.3, 0.22), 0.7)
		sh.position = head + Vector3(0, -0.18, 0)
		if kind == 3:
			sh.rotation.z = 0.5
		post.add_child(sh)
	else:
		var gl := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		gl.mesh = sm
		gl.material_override = Game.flat(Color(0.8, 0.78, 0.7), 0.3)
		gl.position = head + Vector3(0, -0.26, 0)
		post.add_child(gl)

## A lamp on the road in: a tarred wooden pole, a steel arm out over the road, a dead lamp-head.
func _camp_road_lamp(p: Vector3, yaw: float) -> void:
	var g := _on(p, -0.1)
	var pole: Node3D = w._node(g, yaw, "RoadLamp")
	pole.rotation.x = _r.randf_range(-0.035, 0.035)
	pole.rotation.z = _r.randf_range(-0.035, 0.035)
	var wood := Game.mat("Planks033B", 1.0, Color(0.3, 0.26, 0.22))
	var steel := Game.flat(Color(0.22, 0.2, 0.18), 0.8)
	w.cyl(pole, Vector3(0, 3.8, 0), 0.13, 7.6, wood, false, 0.1)
	var arm: MeshInstance3D = w.cyl(pole, Vector3(0, 6.9, 0.7), 0.035, 1.5, steel, false)
	arm.rotation_degrees.x = 75.0
	var brace: MeshInstance3D = w.cyl(pole, Vector3(0, 6.45, 0.35), 0.025, 0.9, steel, false)
	brace.rotation_degrees.x = 45.0
	for y in [6.55, 7.0]:
		w.cyl(pole, Vector3(0, y, 0), 0.14, 0.06, steel, false)            # the straps
	w.box(pole, Vector3(0, 7.04, 1.5), Vector3(0.26, 0.12, 0.55), Game.flat(Color(0.3, 0.32, 0.3), 0.6), false, Vector3(-8, 0, 0))
	w.box(pole, Vector3(0, 6.96, 1.52), Vector3(0.2, 0.04, 0.4), Game.flat(Color(0.55, 0.55, 0.5), 0.2), false, Vector3(-8, 0, 0))
	w._solid(g + Vector3(0, 3.8, 0), Vector3(0.3, 7.6, 0.3))

## A board on two posts with words painted on it (a slogan, a timetable).
func _board(parent: Node3D, at: Vector3, yaw: float, size: Vector2, col: Color, text: String, ink: Color, lift := 1.0) -> void:
	var g := _on(at)
	var n: Node3D = w._node(g, yaw, "Board")
	n.reparent(parent)
	for x in [-size.x * 0.4, size.x * 0.4]:
		w.cyl(n, Vector3(x, (lift + size.y) / 2.0, -0.06), 0.05, lift + size.y, w.m_rust, false)
	w.box(n, Vector3(0, lift + size.y / 2.0, 0), Vector3(size.x, size.y, 0.06), Game.flat(col, 0.8), false)
	_words(n, Vector3(0, lift + size.y / 2.0, 0.035), 0.0, text, minf(0.3, size.y / (text.split("\n").size() + 0.6)), ink, false, size.x - 0.25)
	w._solid(g + Vector3(0, (lift + size.y) / 2.0, 0), Vector3(size.x, lift + size.y, 0.15), Basis(Vector3.UP, deg_to_rad(yaw)))

## A simple goal of steel pipe.
func _goal(parent: Node3D, at: Vector3, yaw: float, m: Material) -> void:
	var n: Node3D = w._node(_on(at), yaw, "Goal")
	n.reparent(parent)
	for x in [-1.5, 1.5]:
		w.cyl(n, Vector3(x, 1.0, 0), 0.05, 2.0, m, false)
		var back: MeshInstance3D = w.cyl(n, Vector3(x, 1.0, -0.6), 0.03, 2.3, m, false)
		back.rotation_degrees.x = -28.0
	w.box(n, Vector3(0, 2.0, 0), Vector3(3.1, 0.1, 0.1), m, false)

# ---- the camp: a fence all round, asphalt alleys and lamps, the life of a summer
func _camp_dress(n: Node3D, c: Vector3, brick: Material, conc: Material, plaster: Material) -> void:
	var o := Vector2(CAMP.x, CAMP.z)
	var po2 := {"dirt": 1.0, "moss": 1.0, "sat": 0.55, "bright": 0.7}
	# the fence round the camp (concrete panels, along each side), the gate in the south one, a breach in the east
	_camp_fence(n, o, [[Vector2(-44, 37), Vector2(-4.1, 37)], [Vector2(4.1, 37), Vector2(44, 37)], [Vector2(-44, -44), Vector2(-44, 37)],
			[Vector2(44, 37), Vector2(44, 1.0)], [Vector2(44, -9.0), Vector2(44, -44)], [Vector2(-44, -44), Vector2(44, -44)]])
	w.put("fallentree", w._o(9.0, "z", {"moss": 1.0, "sink": 0.12}), Vector3(o.x + 45, 0, o.y - 4), 20.0, false)
	for k in 2:                                    # the panels it knocked flat
		w.put("fence_po2", w._o(2.6, "x", po2), _on(Vector3(o.x + 46.5 + k * 0.6, 0, o.y - 1.5 - k * 2.8), 0.12), 90.0, false, Vector3(0, 0, PI / 2.0 - 0.05))
	# the alleys' asphalt, broken into slabs with grass in the cracks (the ground's own asphalt does not show out here)
	var runs := _alleys().map(func(s): return [o + s[0], o + s[1], 2.4])
	runs.append([Vector2(-170, -148), Vector2(-170, -165), 3.2])                  # the avenue, gate to the square
	_camp_tar(runs)
	# birches and pines come up in the camp's outer ring, away from the paths and what stands there
	_lone_trees(o, Vector2(28, 27), Vector2(41, 40), 8, [[o + Vector2(30, 26), 9.0], [o + Vector2(-34, 25), 11.0], [o + Vector2(34, 6), 4.5],
		[o + Vector2(-35, -12), 4.5], [o + Vector2(-36, -36), 6.0], [o + Vector2(0, -40), 9.0], [o + Vector2(45, -4), 6.0]], runs)
	# the young forest that has come in since: saplings, willow and bushes, thickest towards the fence
	_camp_growth(o, runs)
	# park lamps along the avenue and round the square, dead since '86: one leans, one is down, globes smashed
	var lamps := [Vector2(2.6, 31), Vector2(-2.6, 23), Vector2(16, 10), Vector2(16, -12), Vector2(-16, 10), Vector2(-16, -12), Vector2(7, -22), Vector2(-7, -22)]
	for i in lamps.size():
		_lamp(Vector3(o.x + lamps[i].x, 0, o.y + lamps[i].y), [-90.0, 90.0, -90.0, -90.0, 90.0, 90.0, 0.0, 0.0][i], [0, 2, 0, 1, 3, 0, 2, 1][i])
	# benches along the alleys, beds of dead flowers in concrete
	for e in [[Vector2(-8, 16.4), 90.0], [Vector2(8, 16.4), 90.0], [Vector2(-12.3, 2), 0.0], [Vector2(12.3, 2), 180.0], [Vector2(12.3, -12), 180.0], [Vector2(-12.3, -12), 0.0], [Vector2(-1.9, 27), 0.0]]:
		w.bench(Vector3(o.x + e[0].x, 0, o.y + e[0].y), e[1] + _r.randf_range(-6, 6))
	for b in [Vector2(-8, 3), Vector2(8, 3), Vector2(-8, -7), Vector2(8, -7)]:
		var bc := Vector3(o.x + b.x, c.y, o.y + b.y)
		for e in [[Vector3(0, 0, -1.0), Vector3(3.2, 0.3, 0.16)], [Vector3(0, 0, 1.0), Vector3(3.2, 0.3, 0.16)], [Vector3(-1.52, 0, 0), Vector3(0.16, 0.3, 1.9)], [Vector3(1.52, 0, 0), Vector3(0.16, 0.3, 1.9)]]:
			w.box(n, _on(bc + e[0], 0.1), e[1], conc, false)
		w._patch(_on(bc), 1.3, Color(0.13, 0.1, 0.07, 0.9), 0.0, 0.04)
		for k in 3:
			w.put("bush", w._o(_r.randf_range(0.7, 1.1), "y", {"tint": Color(0.92, 0.82, 0.6), "moss": 0.0, "dirt": 0.3}), (bc + Vector3(_r.randf_range(-1.0, 1.0), 0, _r.randf_range(-0.5, 0.5))) * WorldScript_FLAT(), _r.randf() * 360.0, false)
	# a second flagpole: its rope frayed through, a squad's pennant caught half way down; stands for the timetable
	# and the squads, a slogan at the gate
	var pole2 := Vector3(o.x + 6, c.y, o.y - 14)
	w.cyl(n, pole2 + Vector3(0, 5.5, 0), 0.06, 11.0, w.m_metal, true)
	_camp_rope(n, pole2, 10.9, 4.6, false)
	_camp_flag(n, pole2 + Vector3(0.05, 6.3, 0), 150.0, Vector2(0.95, 0.55), true, Color(0.66, 0.22, 0.06), 3.7)
	_board(n, Vector3(o.x - 4.2, 0, o.y + 29), 90.0, Vector2(1.8, 1.2), Color(0.55, 0.5, 0.42), "РАСПОРЯДОК ДНЯ\n8.00 подъём   8.15 зарядка\n9.00 завтрак   10.00 линейка\n13.00 обед   15.00 тихий час\n21.30 отбой", Color(0.12, 0.1, 0.08))
	_board(n, Vector3(o.x + 4.2, 0, o.y + 27), -90.0, Vector2(1.8, 1.2), Color(0.5, 0.15, 0.12), "НАШИ ОТРЯДЫ\n1 «Орлята»   2 «Искра»\n3 «Звёздочка»   4 «Буревестник»", Color(0.9, 0.85, 0.7))
	_board(n, Vector3(o.x - 9, 0, o.y + 33.5), 0.0, Vector2(4.6, 1.0), Color(0.6, 0.12, 0.08), "ПИОНЕР — ВСЕМ РЕБЯТАМ ПРИМЕР!", Color(0.92, 0.88, 0.7), 1.4)
	# the water tower over the north-west corner, the boiler house and its chimney in the north-east
	w.put("watertower", w._o(15.0, "y", {"rust": 0.6, "dirt": 0.6, "range": 900.0}), Vector3(o.x - 36, 0, o.y - 36), 30.0)
	# (brick_shed: a scanned brick shed at 1.42 times its size round a room of 4.3 x 3.95, the door south; Interiors._camp_boiler
	# furnishes it), a brick stack beside it on the east
	var bc := Vector3(o.x + 34.0, 0, o.y - 36.0)
	var bh := Rect2(bc.x - 2.15, bc.z - 1.975, 4.3, 3.95)
	var shed: Node3D = _building(bc, 4.3, 3.95, 4.06, 0.0, brick, "Camp boiler house", "brick_shed")
	_no_patch(shed, Vector2(2.4, 2.2), 0.2)
	w.put("brick_stack", w._o(19.0, "y", {"skip": ["Object_6"], "dirt": 0.8, "rust": 0.2, "sat": 0.75, "range": 900.0}), Vector3(bh.end.x + 1.2, 0, bc.z), 0.0)
	w.box(n, Vector3(bh.end.x + 0.35, c.y + 0.9, bc.z), Vector3(0.9, 0.5, 0.5), brick, false)                 # the flue into it
	_words(n, Vector3(bc.x, c.y + 3.0, bh.end.y + 0.17), 0.0, "КОТЕЛЬНАЯ", 0.22, Color(0.85, 0.82, 0.72))
	var coal := Vector3(bh.position.x - 2.5, 0, bh.end.y + 2.0)
	w._patch(_on(coal), 2.6, Color(0.03, 0.03, 0.03, 0.95), 0.0, 0.05)
	w.put("rubble1", w._o(2.6, "x", {"tint": Color(0.12, 0.12, 0.12), "dirt": 1.0}), coal, 40.0, false)
	_shelter(n, Vector3(bc.x, c.y + 1.6, bc.z), Vector3(4.2, 3.0, 3.8))
	# the summer-houses where the counsellors smoked, the wash-stand, the latrines behind the north block
	w.put("gazebo", w._o(5.0, "x", {"dirt": 0.7, "moss": 0.6, "sat": 0.55, "bright": 0.8, "cells": 8, "cap": 1.4}), Vector3(o.x + 34, 0, o.y + 6), 0.0)
	w.put("gazebo", w._o(5.0, "x", {"dirt": 0.7, "moss": 0.6, "sat": 0.55, "bright": 0.8, "cells": 8, "cap": 1.4}), Vector3(o.x - 35, 0, o.y - 12), 90.0)
	var ws := _on(Vector3(o.x - 34, 0, o.y + 2))
	w.box(n, ws + Vector3(0, 0.75, 0), Vector3(0.6, 0.3, 5.0), conc)
	for z in [-2.2, 0.0, 2.2]:
		w.box(n, ws + Vector3(0, 0.3, z), Vector3(0.4, 0.6, 0.3), conc, false)
	w.cyl(n, ws + Vector3(0, 1.35, 0), 0.03, 5.0, w.m_rust, false).rotation_degrees.x = 90.0
	for k in 7:
		w.cyl(n, ws + Vector3(0, 1.22, -2.1 + k * 0.7), 0.018, 0.22, w.m_rust, false)
	for e in [Vector3(-0.8, 0, -2.4), Vector3(0.8, 0, -2.4), Vector3(-0.8, 0, 2.4), Vector3(0.8, 0, 2.4)]:
		w.cyl(n, ws + e + Vector3(0, 1.15, 0), 0.04, 2.3, w.m_rust, false)
	w.box(n, ws + Vector3(0, 2.33, 0), Vector3(2.0, 0.06, 5.6), w.m_rust, false, Vector3(6, 0, 0))
	for x in [16.0, 19.5]:
		w.put("outhouse", w._o(2.5, "y", {"dirt": 0.8}), Vector3(o.x + x, 0, o.y - 40), 180.0)
	# the sports ground west of the office: goals, the bars
	var pitch := Vector3(o.x - 34, 0, o.y + 25)
	var pipe := Game.flat(Color(0.55, 0.53, 0.48), 0.7)
	_goal(n, pitch + Vector3(0, 0, -9.5), 0.0, pipe)
	_goal(n, pitch + Vector3(0, 0, 9.5), 180.0, pipe)
	w.put("gymprops", w._o(1.4, "y", {"pick": "gym_frame", "rust": 0.6, "dirt": 0.6}), pitch + Vector3(7.5, 0, 0), 90.0, false)
	# outside: the camp's bus stop, the bus that never left, the suitcases they did not take
	w.put("busstop2", w._o(2.4, "y", {"dirt": 0.7, "moss": 0.5}), Vector3(o.x - 7.5, 0, o.y + 47), 0.0)
	_sign(Vector3(o.x - 4.8, 0, o.y + 44.5), 0.0, "BusStop_BusStop_0")
	w.put("lazbus", w._o(10.5, "z", {"dirt": 1.0, "rust": 0.6, "sat": 0.6, "bright": 0.8}), Vector3(o.x + 10.0, 0, o.y + 45.5), 188.0, true, Vector3(0, 0, 0.03))      # (pulled over by the fence)
	for k in 5:
		w.put_any([["suitcase", w._o(0.7, "x", {"dirt": 0.5, "moss": 0.1, "bright": 1.3})], ["backpack", w._o(0.5, "y", {"dirt": 0.5, "moss": 0.1, "bright": 1.3})]], Vector3(o.x + 6.0 + _r.randf_range(-1.2, 1.2), 0, o.y + 43 + k * 2.2), _r.randf() * 360.0, false)
	w.put("teddy", w._o(0.35, "y", {"dirt": 0.6, "moss": 0.1}), Vector3(o.x + 5.5, 0, o.y + 53), 120.0, false, Vector3(1.4, 0, 0))
	# the road in: signs, lamps, the power line that fed the boiler house
	_sign(Vector3(o.x + 7.0, 0, o.y + 70), 197.0, "Children_Kids_0")
	_sign(Vector3(o.x + 9.5, 0, o.y + 95), 197.0, "SpeedLimit_SpeedLimit_0")
	_sign(Vector3(-146.5, 0, -48.5), 90.0, "", "П/Л «ИЗУМРУДНЫЙ»  1,5", Color(0.1, 0.24, 0.5), Color(0.92, 0.92, 0.88), 1.9, 2.4, 2)
	for e in [[Vector2(-147.0, -60), 0.0], [Vector2(-150.6, -86), 0.0], [Vector2(-154.2, -112), 20.0], [Vector2(-162.0, -132), 20.0]]:
		_camp_road_lamp(Vector3(e[0].x + 3.0, 0, e[0].y), -90.0 - e[1] * 0.9)      # (the arm out over the road, west)
	_camp_soviet(n, o, c, conc)
	_power([Vector2(-145, -57), Vector2(-152, -110), Vector2(-163, -146), Vector2(o.x + 47.5, o.y + 39), Vector2(o.x + 47.5, o.y - 36), Vector2(o.x + 40.5, o.y - 33.0)], 30.0, 0.1)      # (the last pole beside the boiler house, clear of its stack)

# ---- the camp's own pieces
## What is left of a flag (camp_flag.gdshader): hung from `at` on its pole, turned by `yaw`, `size` metres.
func _camp_flag(parent: Node3D, at: Vector3, yaw: float, size: Vector2, pennant: bool, dye: Color, seed_: float) -> void:
	var qm := QuadMesh.new()
	qm.size = size
	qm.subdivide_width = 14
	qm.subdivide_depth = 6
	qm.center_offset = Vector3(size.x / 2.0, -size.y / 2.0, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/camp_flag.gdshader")
	m.set_shader_parameter("grain", Kit.noise())
	m.set_shader_parameter("dye", Vector3(dye.r, dye.g, dye.b))
	m.set_shader_parameter("pennant", pennant)
	m.set_shader_parameter("seed", seed_)
	m.set_shader_parameter("span", size.x)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = m
	mi.position = at
	mi.rotation_degrees.y = yaw
	mi.extra_cull_margin = 1.0                 # (the shader moves it)
	parent.add_child(mi)

## The halyard down a flagpole from `top` (y over its foot): tied off at the cleat, or (`whole` false) frayed through
## and hanging to `low`.
func _camp_rope(parent: Node3D, foot: Vector3, top: float, low: float, whole: bool) -> void:
	var hemp := Game.flat(Color(0.42, 0.38, 0.3), 0.95)
	var x := Vector3(0.07, 0, 0.02)
	var mid := (top + low) / 2.0
	w.cyl(parent, foot + x + Vector3(0, mid, 0), 0.007, top - low, hemp, false)
	w.cyl(parent, foot + Vector3(0, top + 0.06, 0), 0.07, 0.1, w.m_metal, false)        # the truck at the top
	if whole:
		w.box(parent, foot + Vector3(0.07, 1.05, 0), Vector3(0.04, 0.16, 0.05), w.m_rust, false)          # the cleat, the slack below it
		var slack: MeshInstance3D = w.cyl(parent, foot + Vector3(0.12, 0.62, 0.05), 0.007, 0.9, hemp, false)
		slack.rotation_degrees = Vector3(14, 0, 18)
	else:
		var end: MeshInstance3D = w.cyl(parent, foot + x + Vector3(0.05, low - 0.25, 0.02), 0.006, 0.55, hemp, false)   # blown out from the pole
		end.rotation_degrees = Vector3(0, 0, 22)

## The loudspeaker: radio hiss by day; at night, quietly, the camp's song, out of nowhere.
func _camp_speaker(horn: Node3D) -> void:
	var day := Sfx.source(horn, "radio_static", -24.0, 3.0)
	var night := Sfx.source(horn, "pioneer_song", -28.0, 3.5)
	var tick := Timer.new()
	tick.wait_time = 6.0
	tick.autostart = true
	horn.add_child(tick)
	var swap := func() -> void:
		var dark := Game.is_night()
		day.stream_paused = dark
		night.stream_paused = not dark
	tick.timeout.connect(swap)
	swap.call()

## The office: a sharp plaster-over-brick over the scan's blurred walls, and its tower finished as a tower: a cornice,
## a tin hip roof and a spire, windows, the clock that stopped. (The tower, measured from the model in the building's
## own space: x -4.91..-0.48, z -7.96..-3.68, its flat top at 7.48.)
func _camp_office(ob: Node3D, conc: Material, tin: Material) -> void:
	var skin := Game.tex("res://assets/tex/PaintedPlaster016_Color.jpg")
	for mi in ob.get_children():
		if not (mi is MeshInstance3D) or mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(si)
			var m := mi.get_surface_override_material(si) as ShaderMaterial
			if m and src and "Concrete" in src.resource_name:
				m.set_shader_parameter("skin_tex", skin)
				m.set_shader_parameter("skin", 0.85)
				m.set_shader_parameter("skin_scale", 0.42)
	var tc := Vector3(-2.695, 0, -5.82)
	var ts := Vector2(4.43, 4.28)
	var top := 7.48
	w.box(ob, tc + Vector3(0, top + 0.02, 0), Vector3(ts.x + 0.34, 0.16, ts.y + 0.34), conc, false)
	w.box(ob, tc + Vector3(0, top + 0.13, 0), Vector3(ts.x + 0.18, 0.08, ts.y + 0.18), conc, false)
	var roof := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = (ts.x + 0.5) * 0.7071
	cm.height = 1.9
	cm.radial_segments = 4
	cm.rings = 1
	roof.mesh = cm
	roof.material_override = tin
	roof.position = tc + Vector3(0, top + 0.17 + 0.95, 0)
	roof.rotation_degrees.y = 45.0
	ob.add_child(roof)
	w.cyl(ob, tc + Vector3(0, top + 2.6, 0), 0.025, 1.3, w.m_rust, false)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	ball.mesh = sm
	ball.material_override = w.m_rust
	ball.position = tc + Vector3(0, top + 3.0, 0)
	ob.add_child(ball)
	# a window on each side (one boarded), the clock over the hall's roof on the front
	var dark := Game.flat(Color(0.04, 0.045, 0.05), 0.15)
	var frame := Game.flat(Color(0.62, 0.6, 0.52), 0.8)
	var plank := Game.mat("Planks033B", 1.0, Color(0.42, 0.36, 0.3))
	for e in [[Vector3(1, 0, 0), ts.x / 2.0], [Vector3(-1, 0, 0), ts.x / 2.0], [Vector3(0, 0, 1), ts.y / 2.0], [Vector3(0, 0, -1), ts.y / 2.0]]:
		var nrm: Vector3 = e[0]
		var along := Vector3(nrm.z, 0, -nrm.x)
		var face: Vector3 = tc + nrm * (float(e[1]) + 0.03)
		var wy := 5.25 if nrm.z > 0.5 else 5.7
		var sz := along.abs() * 0.8 + nrm.abs() * 0.04 + Vector3(0, 1.15, 0)
		w.box(ob, face + Vector3(0, wy, 0), sz, dark, false)
		for y in [-0.6, 0.6]:
			w.box(ob, face + nrm * 0.02 + Vector3(0, wy + y, 0), along.abs() * 0.92 + nrm.abs() * 0.06 + Vector3(0, 0.07, 0), frame, false)
		for x in [-0.43, 0.0, 0.43]:
			w.box(ob, face + nrm * 0.02 + along * x + Vector3(0, wy, 0), along.abs() * 0.06 + nrm.abs() * 0.06 + Vector3(0, 1.2, 0), frame, false)
		if nrm.x < -0.5:
			for k in 3:
				w.box(ob, face + nrm * 0.06 + Vector3(0, wy - 0.35 + k * 0.33, 0), along.abs() * 1.0 + nrm.abs() * 0.03 + Vector3(0, 0.22, 0), plank, false, Vector3(0, 0, _r.randf_range(-6, 6)) if nrm.x == 0.0 else Vector3(_r.randf_range(-6, 6), 0, 0))
		if nrm.z > 0.5:                            # the clock, stopped at twenty to two
			var dial: MeshInstance3D = w.cyl(ob, face + nrm * 0.03 + Vector3(0, 6.85, 0), 0.42, 0.05, Game.flat(Color(0.72, 0.7, 0.62), 0.7), false)
			dial.rotation_degrees.x = 90.0
			w.cyl(ob, face + nrm * 0.01 + Vector3(0, 6.85, 0), 0.47, 0.05, conc, false).rotation_degrees.x = 90.0
			for h in [[0.36, 120.0], [0.24, -50.0]]:      # (the minute hand at eight, the hour hand short of two)
				var hand: MeshInstance3D = w.box(ob, face + nrm * 0.07 + Vector3(0, 6.85, 0), Vector3(0.035, h[0], 0.015), Game.flat(Color(0.08, 0.08, 0.08), 0.6), false, Vector3(0, 0, h[1]))
				hand.position += Vector3(sin(deg_to_rad(-float(h[1]))), cos(deg_to_rad(float(h[1]))), 0) * float(h[0]) * 0.5
	_words(ob, Vector3(0, 2.85, 3.66), 0.0, "ШТАБ ЛАГЕРЯ", 0.2, Color(0.55, 0.13, 0.09))

## The alleys' old asphalt (runs: [from, to, width]), as one mesh: each slab cracked into irregular pieces with crumbled
## corners, some sunk so the earth comes over their edges, some heaved up by roots; moss and dirt in the cracks,
## grass coming up through them, whole slabs gone to grass.
func _camp_tar(runs: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tuft := Kit.item("grasspack", {"pick": "Grass main aged/", "size": 0.42, "range": 44.0, "shadow": false, "gi": false, "grass": true, "bright": 1.0, "sway": true, "moss": 0.0, "dirt": 0.25, "sat": 0.75})
	for run in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var wd: float = run[2]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var L := a.distance_to(b)
		var t := 0.0
		while t < L - 0.2:
			var step := minf(_r.randf_range(0.9, 2.2), L - t)
			var shift := _r.randf_range(-0.12, 0.12)
			if _r.randf() < 0.13:                    # gone: earth and grass
				for k in 3:
					_camp_tuft(tuft, a + dir * (t + _r.randf() * step) + side * _r.randf_range(-wd * 0.4, wd * 0.4))
			else:
				var across := wd * _r.randf_range(0.84, 0.98)
				var nx := 1 if _r.randf() < 0.5 else 2
				var nz := 1 if step < 1.3 or _r.randf() < 0.5 else 2
				for i in nx:
					for j in nz:
						var u0 := t + step * j / nz
						var u1 := t + step * (j + 1) / nz
						var s0 := shift - across / 2.0 + across * i / nx
						var s1 := shift - across / 2.0 + across * (i + 1) / nx
						if nx * nz > 1 and _r.randf() < 0.1:
							_camp_tuft(tuft, a + dir * (u0 + u1) / 2.0 + side * (s0 + s1) / 2.0)
							continue
						_camp_chunk(st, a, dir, side, Rect2(u0, s0, u1 - u0, s1 - s0))
				for k in _r.randi_range(1, 3):          # grass in the crack across the slab's end, and where it split
					_camp_tuft(tuft, a + dir * (t + step) + side * _r.randf_range(-wd * 0.45, wd * 0.45))
				if nx == 2 and _r.randf() < 0.5:
					_camp_tuft(tuft, a + dir * (t + _r.randf() * step) + side * shift)
			t += step
	var m := StandardMaterial3D.new()
	m.albedo_texture = Game.tex("res://assets/tex/Asphalt031_Color.jpg")
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.94
	m.metallic_specular = 0.3
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 2.2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var mi := MeshInstance3D.new()
	mi.name = "CampAsphalt"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 260.0
	w.add_child(mi)

## One piece of a slab: `q` in (along, across) metres from `a`. Its outline is the rectangle's with the corners crumbled
## away and the edges wandering; its top follows the ground, tilted a little.
func _camp_chunk(st: SurfaceTool, a: Vector2, dir: Vector2, side: Vector2, q: Rect2) -> void:
	var mid := q.get_center()
	var corners := [q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]
	var pts: Array[Vector2] = []
	for k in 4:
		var p0: Vector2 = corners[k]
		var p1: Vector2 = corners[(k + 1) % 4]
		pts.append(p0 + (mid - p0).normalized() * _r.randf_range(0.03, 0.13))
		for f in [0.33, 0.67]:
			var e := p0.lerp(p1, f + _r.randf_range(-0.12, 0.12))
			pts.append(e + (mid - e).normalized() * _r.randf_range(0.01, 0.05))
	var roll := _r.randf()
	var lift := _r.randf_range(0.012, 0.028)
	var tilt := Vector2(_r.randf_range(-0.02, 0.02), _r.randf_range(-0.02, 0.02))
	var hue := _r.randf()
	var base := Color(0.6, 0.59, 0.57).lerp(Color(0.64, 0.58, 0.5), hue) * _r.randf_range(0.75, 1.05)
	var rim := base * Color(0.8, 0.78, 0.7)            # dirt gathers at the cracks (a little: a green rim made every piece a cushion)
	if roll < 0.22:                                   # sunk: the earth has come over its edges
		lift = _r.randf_range(-0.022, 0.0)
		rim = base * Color(0.62, 0.6, 0.5)
	elif roll < 0.32:                                 # heaved up by a root
		lift = _r.randf_range(0.035, 0.06)
		tilt *= 3.5
	base.a = 1.0
	rim.a = 1.0
	var cw := a + dir * mid.x + side * mid.y
	var up := Vector3(-tilt.x, 1.0, -tilt.y).normalized()
	var ctr := Vector3(cw.x, w.ground.at(cw.x, cw.y) + lift, cw.y)
	var top: Array[Vector3] = []
	for p in pts:
		var g := a + dir * p.x + side * p.y
		top.append(Vector3(g.x, w.ground.at(g.x, g.y) + lift + tilt.dot(g - cw), g.y))
	var low := Color(base.r * 0.5, base.g * 0.5, base.b * 0.45)
	for k in top.size():
		var e0: Vector3 = top[k]
		var e1: Vector3 = top[(k + 1) % top.size()]
		_camp_tri(st, [ctr, e0, e1], [base, rim, rim], up)
		var out := (e1 - e0).cross(Vector3.UP).normalized()
		if out.dot(e0 - ctr) < 0.0:
			out = -out
		var b0 := Vector3(e0.x, w.ground.at(e0.x, e0.z) - 0.05, e0.z)
		var b1 := Vector3(e1.x, w.ground.at(e1.x, e1.z) - 0.05, e1.z)
		_camp_tri(st, [e0, e1, b1], [rim, rim, low], out)
		_camp_tri(st, [e0, b1, b0], [rim, low, low], out)

## A triangle that faces along `n` (Godot's front faces wind clockwise).
func _camp_tri(st: SurfaceTool, v: Array, c: Array, n: Vector3) -> void:
	var order := [0, 1, 2]
	if ((v[1] - v[0]) as Vector3).cross(v[2] - v[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	for i in order:
		st.set_color(c[i])
		st.set_normal(n)
		st.add_vertex(v[i])

func _camp_tuft(tuft: Dictionary, p: Vector2) -> void:
	Kit.place(tuft, w.ground.on(Vector3(p.x, 0, p.y), -0.03), _r.randf() * 360.0, _r.randf_range(0.6, 1.15))

## The concrete fence: panels darkened, mossy and stained along the foot, a few leaning, a few gone (one lying in the
## grass), paint on some of them: the pioneers' slogans, faded, and what came after.
func _camp_fence(n: Node3D, o: Vector2, segs: Array) -> void:
	var looks := [{"dirt": 1.0, "moss": 1.0, "sat": 0.55, "bright": 0.7}, {"dirt": 1.0, "moss": 0.9, "sat": 0.5, "bright": 0.6},
		{"dirt": 0.9, "moss": 1.0, "sat": 0.6, "bright": 0.78, "tint": Color(0.96, 0.92, 0.84)}]
	var paint := [["МИР! ТРУД! МАЙ!", false, Color(0.55, 0.16, 0.1), 0.22], ["ЛЕНА + ВОВА", true, Color(0.32, 0.1, 0.08), 0.2],
		["ДМБ-85", true, Color(0.1, 0.12, 0.22), 0.26], ["СЛАВА ТРУДУ!", false, Color(0.5, 0.15, 0.1), 0.22], ["ЦОЙ ЖИВ", true, Color(0.12, 0.12, 0.12), 0.26],
		["НЕ ХОДИ ТУДА", true, Color(0.45, 0.08, 0.05), 0.2], ["2-й отряд\n«Искра» —\nлучший!", true, Color(0.15, 0.25, 0.45), 0.13]]
	var grime := SurfaceTool.new()
	grime.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pn := 0
	for seg in segs:
		var a: Vector2 = o + seg[0]
		var b: Vector2 = o + seg[1]
		var d := b - a
		var L := d.length()
		var dir := d / L
		var cnt := maxi(1, int(round(L / 2.6)))
		var yaw := rad_to_deg(atan2(-dir.y, dir.x))
		var inw := Vector2(-dir.y, dir.x)
		if inw.dot(o - (a + b) / 2.0) < 0.0:
			inw = -inw
		var inw3 := Vector3(inw.x, 0, inw.y)
		for k in cnt:
			var p := a + dir * (k + 0.5) * L / cnt
			var roll := _r.randf()
			if roll < 0.06:                              # gone; now and then it lies in the grass inside
				if _r.randf() < 0.5:
					w.put("fence_po2", w._o(2.6, "x", looks[1]), _on(Vector3(p.x, 0, p.y) + inw3 * 1.9, 0.08), yaw + _r.randf_range(-12, 12), false, Vector3(-PI / 2.0 + 0.04, 0, 0))
				continue
			var lean := _r.randf_range(-0.03, 0.03)
			if roll > 0.89:
				lean = _r.randf_range(0.07, 0.17) * (1.0 if _r.randf() < 0.5 else -1.0)
			w.put("fence_po2", w._o(2.6, "x", looks[_r.randi() % looks.size()]), Vector3(p.x, 0, p.y), yaw + _r.randf_range(-1.5, 1.5), true, Vector3(lean, 0, _r.randf_range(-0.03, 0.03)))
			if absf(lean) < 0.05:
				_camp_grime(grime, p, dir, inw)
				if roll > 0.06 and roll < 0.155 and pn < paint.size():
					var e: Array = paint[pn]
					pn += 1
					var at := _on(Vector3(p.x, 0, p.y), 1.25 + _r.randf_range(-0.2, 0.25)) + inw3 * 0.11
					_words(n, at, rad_to_deg(atan2(inw.x, inw.y)), e[0], e[3], e[2], e[1], 2.2)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	var mi := MeshInstance3D.new()
	mi.name = "FenceGrime"
	mi.mesh = grime.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	w.add_child(mi)

## Damp, moss and splashed earth up the foot of a panel, on both faces: dark at the ground, gone by half a metre or so.
func _camp_grime(st: SurfaceTool, p: Vector2, dir: Vector2, inw: Vector2) -> void:
	for s in [-1.0, 1.0]:
		var off: Vector2 = inw * s * 0.1
		var nrm: Vector3 = Vector3(inw.x, 0, inw.y) * s
		var cols := 5
		for i in cols:
			var x0 := -1.28 + 2.56 * i / cols
			var x1 := -1.28 + 2.56 * (i + 1) / cols
			var q0: Vector2 = p + off + dir * x0
			var q1: Vector2 = p + off + dir * x1
			var h0 := _r.randf_range(0.3, 0.8)
			var h1 := _r.randf_range(0.3, 0.8)
			var g0: float = w.ground.at(q0.x, q0.y)
			var g1: float = w.ground.at(q1.x, q1.y)
			var dark := Color(0.1, 0.1, 0.06, 0.78)
			var clear := Color(0.16, 0.15, 0.1, 0.0)
			var a0 := Vector3(q0.x, g0 - 0.05, q0.y)
			var a1 := Vector3(q1.x, g1 - 0.05, q1.y)
			var t0 := Vector3(q0.x, g0 + h0, q0.y)
			var t1 := Vector3(q1.x, g1 + h1, q1.y)
			_camp_tri(st, [a0, a1, t1], [dark, dark, clear], nrm)
			_camp_tri(st, [a0, t1, t0], [dark, clear, clear], nrm)

## The young forest come in over twenty years: willow and alder scrub, birch saplings, bushes; few in the square, more
## towards the fence and thick along it outside, so the forest's edge has no line. Along the walls and the alleys' edges,
## saplings come up through the cracks. The paths and what stands by them stay clear.
func _camp_growth(o: Vector2, runs: Array) -> void:
	var keep: int = w.rng.state
	var leaf := {"sway": true, "gi": false, "moss": 0.0, "dirt": 0.25, "sat": 0.75}
	var shrubs := [Kit.item("bush", {"size": 1.6, "range": 110.0, "tint": Color(1.0, 0.95, 0.75)}.merged(leaf)),
		w._atlas_tree("_010", 1.6, 110.0), w._atlas_tree("_011", 1.4, 110.0), w._atlas_tree("_012", 1.7, 110.0)]
	var willow: Dictionary = w._atlas_tree("_009", 3.2, 150.0)
	var sapling := Kit.item("birches", {"pick": "birch-3", "size": 4.5, "range": 160.0, "shadow": true, "cell": 16.0}.merged(leaf).merged(Trees.YARD))
	var clear := [[o + Vector2(0, 14), 7.0], [o + Vector2(0, -15), 3.2], [o + Vector2(19, 22), 6.0], [o + Vector2(30, 26), 9.0], [o + Vector2(-34, 25), 11.5],
		[o + Vector2(34, 6), 3.8], [o + Vector2(-35, -12), 3.8], [o + Vector2(-36, -36), 5.5], [o + Vector2(-34, 2), 3.2], [o + Vector2(17.7, -40), 3.2],
		[o + Vector2(-6, -14), 1.5], [o + Vector2(6, -14), 1.5], [o + Vector2(34, -36), 4.5], [o + Vector2(24, 31), 3.2], [o + Vector2(0, 37), 5.0],
		[o + Vector2(45, -4), 6.0], [o + Vector2(-7.6, 21.5), 2.0], [o + Vector2(7.6, 21.5), 2.0], [o + Vector2(-4.2, 29), 1.8], [o + Vector2(4.2, 27), 1.8], [o + Vector2(-9, 33.5), 2.8], [o + Vector2(13, 29), 1.8]]
	var free_at := func(p: Vector2, wall: float, path: float) -> bool:
		for f in w.footprints:
			var q: Vector3 = Basis(Vector3.UP, -float(f[2])) * Vector3(p.x - f[0].x, 0, p.y - f[0].z)
			if absf(q.x) < f[1].x + wall and absf(q.z) < f[1].y + wall:
				return false
		for e in clear:
			if p.distance_to(e[0]) < float(e[1]):
				return false
		for s in runs:
			if Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p) < float(s[2]) / 2.0 + path:
				return false
		return true
	var grow := func(p: Vector2, big: float) -> void:
		var y: float = w.ground.at(p.x, p.y) - 0.05
		var roll := _r.randf()
		if roll < 0.5 - big * 0.25:
			Kit.place(shrubs[_r.randi() % shrubs.size()], Vector3(p.x, y, p.y), _r.randf() * 360.0, _r.randf_range(0.7, 1.4))
		elif roll < 0.75 - big * 0.2:
			Kit.place(willow, Vector3(p.x, y, p.y), _r.randf() * 360.0, _r.randf_range(0.6, 1.2))
		else:
			var sc := _r.randf_range(0.45, 0.85) + big * 0.45
			Kit.place(sapling, Vector3(p.x, y, p.y), _r.randf() * 360.0, sc, Vector3(_r.randf_range(-0.06, 0.06), 0, _r.randf_range(-0.06, 0.06)))
			if sc > 0.9:
				w._trunk_shape(p, 0.08, 3.0)
	# inside the fence: sparse in the square, thicker out towards the fence
	for k in 720:
		var d := Vector2(_r.randf_range(-43.2, 43.2), _r.randf_range(-43.2, 43.2))
		var edge := smoothstep(14.0, 42.0, maxf(absf(d.x), absf(d.y)))
		if _r.randf() > 0.06 + 0.6 * edge:
			continue
		var p := o + d
		if free_at.call(p, 1.6, 1.6):
			grow.call(p, edge * 0.6)
	# along the walls of the barracks: under the eaves, where nobody cut it back
	for e in _barracks():
		var bc: Vector3 = e[0]
		var bs := Basis(Vector3.UP, deg_to_rad(e[1]))
		for k in 14:
			var side := 1.0 if _r.randf() < 0.5 else -1.0
			var q := bs * Vector3(_r.randf_range(-9.8, 9.8), 0, side * _r.randf_range(4.3, 5.4))
			var p := Vector2(bc.x + q.x, bc.z + q.z)
			if free_at.call(p, 0.4, 1.0):
				grow.call(p, 0.0)
	# up through the alleys' edges
	for s in runs:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var dir := (b - a).normalized()
		var t := _r.randf_range(0.5, 3.0)
		while t < a.distance_to(b):
			var p := a + dir * t + Vector2(-dir.y, dir.x) * (1.0 if _r.randf() < 0.5 else -1.0) * (float(s[2]) / 2.0 + _r.randf_range(0.1, 0.5))
			if free_at.call(p, 0.4, -0.05):
				Kit.place(sapling if _r.randf() < 0.45 else shrubs[_r.randi() % shrubs.size()], Vector3(p.x, w.ground.at(p.x, p.y) - 0.05, p.y), _r.randf() * 360.0, _r.randf_range(0.25, 0.5))
			t += _r.randf_range(2.0, 6.0)
	# outside, between the fence and the old forest: a thicket, so the clearing has no hard edge
	for k in 420:
		var d := Vector2(_r.randf_range(-56.0, 56.0), _r.randf_range(-56.0, 56.0))
		var far := maxf(absf(d.x), absf(d.y))
		if far < 45.2:
			continue
		if d.y > 34.0 and d.x > -16.0 and d.x < 20.0:   # the bus stop, the bus and the road in
			continue
		var p := o + d
		var wire := absf(d.x - 47.5) < 2.2 or absf(d.y - 39.0) < 2.2      # (under the power line: low scrub only)
		if free_at.call(p, 1.5, 1.5):
			if wire:
				Kit.place(shrubs[_r.randi() % shrubs.size()], Vector3(p.x, w.ground.at(p.x, p.y) - 0.05, p.y), _r.randf() * 360.0, _r.randf_range(0.8, 1.4))
			else:
				grow.call(p, 1.0)
	# one birch has come up through the summer-house's roof; another leans on the east dormitory's corner
	var gz := o + Vector2(34.4, 6.3)
	Trees.plant("yard1", Transform3D(Basis(Vector3.UP, 1.1).scaled_local(Vector3.ONE * 0.62), Vector3(gz.x, w.ground.at(gz.x, gz.y) - 0.08, gz.y)))
	w._trunk_shape(gz, 0.12, 5.0)
	var cr := o + Vector2(28.6, -15.0)
	Trees.plant("yard2", Transform3D((Basis(Vector3.BACK, 0.2) * Basis(Vector3.UP, 2.4)).scaled_local(Vector3.ONE * 0.55), Vector3(cr.x, w.ground.at(cr.x, cr.y) - 0.08, cr.y)))
	w._trunk_shape(cr, 0.12, 5.0)
	w.rng.state = keep

## The camp as it was meant to be: a mosaic on the canteen's end wall, plywood pioneers, the swings, the band's things
## left on the stage after the last line-up.
func _camp_soviet(n: Node3D, o: Vector2, c: Vector3, conc: Material) -> void:
	# the mosaic (a sun, a rocket, children) on a wall of its own off the canteen's east end, facing the avenue (the
	# gable has its door in the middle, and a slab against it sank into the scan's wall), its tiles in the grass below
	var mo: Dictionary = Kit.item("mosaic", {"size": 6.0, "axis": "x", "dirt": 0.6, "moss": 0.3, "sat": 0.9, "range": 120.0})
	var mx := Vector3(o.x + 15.0, 0, o.y - 30.0)
	if mo.get("ok", false):
		var foot := _on(mx)
		w.box(n, foot + Vector3(-0.3, 0.25, 0), Vector3(0.9, 0.7, 6.4), conc)                          # its plinth
		Kit.add(mo, Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(1.0, 1.8, 1.0)), foot + Vector3(0, 0.55, 0)))
		w._solid(foot + Vector3(-0.2, 1.5, 0), Vector3(0.6, 3.0, 6.0))
	for col in [Color(0.62, 0.2, 0.12), Color(0.2, 0.36, 0.55), Color(0.75, 0.6, 0.2)]:
		var tiles: Array[Transform3D] = []
		for k in 9:
			var q := _on(mx + Vector3(_r.randf_range(0.4, 1.6), 0, _r.randf_range(-2.8, 2.8)), 0.008)
			tiles.append(Transform3D(Basis(Vector3.UP, _r.randf() * TAU).scaled(Vector3(0.05, 0.012, 0.05)), q))
		w._mm(tiles, w._unit_box(), Game.flat(col, 0.5))
	# plywood pioneers by the avenue: one saluting still, one blown down; "Be prepared!" across from him
	_camp_cutout(n, Vector3(o.x + 7.6, 0, o.y + 21.5), -90.0, false)
	_camp_cutout(n, Vector3(o.x + 13.0, 0, o.y + 29.0), 200.0, true)
	_board(n, Vector3(o.x - 7.6, 0, o.y + 21.5), 90.0, Vector2(2.2, 1.0), Color(0.6, 0.14, 0.1), "БУДЬ ГОТОВ!\nВСЕГДА ГОТОВ!", Color(0.92, 0.86, 0.66), 1.1)
	# the swings by the playground, one seat hanging from a single chain
	_camp_swing(n, Vector3(o.x + 24.0, 0, o.y + 31.0), 0.0)
	# on the stage: the drum and the bugle of the last line-up, the piano (its lid off, keys gone)
	var st := c + Vector3(19, 0.9, 22)
	var red := Game.flat(Color(0.5, 0.11, 0.08), 0.6)
	var rim := Game.flat(Color(0.72, 0.7, 0.62), 0.5)
	var drum := Node3D.new()
	n.add_child(drum)
	drum.position = st + Vector3(-0.5, 0.21, -2.0)
	drum.rotation = Vector3(PI / 2.0, 0.6, 0)
	w.cyl(drum, Vector3.ZERO, 0.2, 0.24, red, false)
	for y in [-0.12, 0.12]:
		w.cyl(drum, Vector3(0, y, 0), 0.205, 0.025, rim, false)
	for k in 2:
		var stick: MeshInstance3D = w.cyl(n, st + Vector3(-0.1 + k * 0.12, 0.012, -2.5 + k * 0.08), 0.009, 0.36, Game.flat(Color(0.6, 0.48, 0.3), 0.7), false)
		stick.rotation = Vector3(PI / 2.0, 0.3 + k * 0.5, 0)
	var brass := Game.flat(Color(0.5, 0.4, 0.18), 0.35)
	var bugle := Node3D.new()
	n.add_child(bugle)
	bugle.position = st + Vector3(0.4, 0.035, -1.3)
	bugle.rotation = Vector3(0, 0.9, PI / 2.0)
	w.cyl(bugle, Vector3(0, 0.0, 0), 0.011, 0.42, brass, false)
	w.cyl(bugle, Vector3(0, 0.27, 0), 0.06, 0.14, brass, false, 0.013)
	w.cyl(bugle, Vector3(0.045, 0.0, 0), 0.009, 0.34, brass, false)
	_camp_piano(n, st + Vector3(1.66, 0, 2.2))

## A plywood pioneer on two posts (art/pioneer.svg, peeling), standing or blown down on its face's back.
func _camp_cutout(n: Node3D, at: Vector3, yaw: float, down: bool) -> void:
	var g := _on(at)
	var cn: Node3D = w._node(g, yaw, "Cutout")
	cn.reparent(n)
	var ply := Game.mat("Planks033B", 1.0, Color(0.45, 0.43, 0.4))
	var face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.75)
	face.mesh = qm
	face.material_override = w.patina(Color(0.86, 0.82, 0.74), true, "res://assets/art/pioneer.svg")
	var board := Node3D.new()
	cn.add_child(board)
	if down:
		board.position = Vector3(0, 0.03, 0)
		board.rotation = Vector3(-PI / 2.0 + 0.03, 0, 0.05)
		w.cyl(cn, Vector3(-0.3, 0.12, -0.05), 0.035, 0.25, w.m_rust, false)
		w.cyl(cn, Vector3(0.3, 0.12, -0.05), 0.035, 0.25, w.m_rust, false)
	else:
		board.position = Vector3(0, 0.25, 0)
		board.rotation = Vector3(-0.04, 0, 0.03)
		for x in [-0.3, 0.3]:
			w.cyl(cn, Vector3(x, 0.8, -0.05), 0.035, 1.6, w.m_rust, false)
		w._solid(g + Vector3(0, 1.0, 0), Vector3(1.0, 2.0, 0.15), Basis(Vector3.UP, deg_to_rad(yaw)))
	w.box(board, Vector3(0, 0.875, -0.012), Vector3(1.04, 1.79, 0.02), ply, false)
	board.add_child(face)
	face.position = Vector3(0, 0.875, 0.001)

## Rusty swings: an A-frame each end, two seats, one hanging from a single chain.
func _camp_swing(n: Node3D, at: Vector3, yaw: float) -> void:
	var g := _on(at, -0.05)
	var sw: Node3D = w._node(g, yaw, "Swings")
	sw.reparent(n)
	var pipe: Material = w.m_rust
	var chain := Game.flat(Color(0.22, 0.17, 0.13), 0.8)
	var seat := Game.mat("Planks033B", 1.0, Color(0.42, 0.3, 0.22))
	var tilt := rad_to_deg(atan2(0.8, 2.5))
	for x in [-1.5, 1.5]:
		for zs in [-1.0, 1.0]:
			var leg: MeshInstance3D = w.cyl(sw, Vector3(x, 1.25, zs * 0.4), 0.04, 2.63, pipe, false)
			leg.rotation_degrees.x = -zs * tilt          # (leaning in to the bar)
	var bar: MeshInstance3D = w.cyl(sw, Vector3(0, 2.5, 0), 0.045, 3.1, pipe, false)
	bar.rotation_degrees.z = 90.0
	for x in [-0.85, -0.35]:                     # the first seat, straight
		w.cyl(sw, Vector3(x, 1.5, 0), 0.008, 2.0, chain, false)
	w.box(sw, Vector3(-0.6, 0.5, 0), Vector3(0.58, 0.04, 0.24), seat, false, Vector3(0, 6, 0))
	var one: MeshInstance3D = w.cyl(sw, Vector3(0.4, 1.55, 0.02), 0.008, 1.9, chain, false)       # the second: one chain gone
	one.rotation_degrees.z = -4.0
	var hang: MeshInstance3D = w.box(sw, Vector3(0.5, 0.36, 0.03), Vector3(0.58, 0.04, 0.24), seat, false, Vector3(0, 10, 74))
	hang.position += Vector3(0.06, 0.0, 0)
	w.cyl(sw, Vector3(0.88, 1.05, 0.0), 0.008, 0.5, chain, false).rotation_degrees.z = 8.0          # the broken end, dangling
	for x in [-1.5, 1.5]:
		w._solid(g + sw.basis * Vector3(x, 1.2, 0), Vector3(0.15, 2.4, 1.7), sw.basis)

## An upright piano left on the stage, its back to the wall (`at`: the floor under its middle; its keys face -x): the
## lid thrown back, the fallboard on the boards, keys missing.
func _camp_piano(n: Node3D, at: Vector3) -> void:
	var pn := Node3D.new()
	n.add_child(pn)
	pn.position = at
	var wood := Game.flat(Color(0.13, 0.075, 0.05), 0.45)
	var worn := Game.flat(Color(0.24, 0.15, 0.1), 0.8)
	var ivory := Game.flat(Color(0.78, 0.74, 0.62), 0.5)
	var ebony := Game.flat(Color(0.05, 0.045, 0.04), 0.5)
	w.box(pn, Vector3(0.08, 0.66, 0), Vector3(0.46, 1.22, 1.46), wood, false)            # the case
	w.box(pn, Vector3(-0.17, 0.98, 0), Vector3(0.08, 0.6, 1.46), wood, false)            # the upper front
	w.box(pn, Vector3(-0.32, 0.7, 0), Vector3(0.34, 0.05, 1.42), wood, false)            # the key bed
	for z in [-0.68, 0.68]:
		w.box(pn, Vector3(-0.3, 0.68, z), Vector3(0.38, 0.12, 0.06), wood, false)         # the cheeks
		w.cyl(pn, Vector3(-0.38, 0.33, z), 0.035, 0.66, worn, false)                     # the front posts
	w.box(pn, Vector3(-0.34, 0.735, 0), Vector3(0.24, 0.02, 1.28), ivory, false)
	var gaps: Array[Transform3D] = []
	var blacks: Array[Transform3D] = []
	for k in 36:
		var z := -0.62 + k * 0.0355
		if k % 7 in [0, 1, 3, 4, 5]:
			blacks.append(Transform3D(Basis.from_scale(Vector3(0.13, 0.022, 0.016)), pn.position + Vector3(-0.3, 0.755, z + 0.017)))
		if _r.randf() < 0.18:
			gaps.append(Transform3D(Basis.from_scale(Vector3(0.24, 0.024, 0.03)), pn.position + Vector3(-0.34, 0.74, z)))
	w._mm(blacks, w._unit_box(), ebony)
	w._mm(gaps, w._unit_box(), Game.flat(Color(0.08, 0.06, 0.05), 0.9))
	var lid: MeshInstance3D = w.box(pn, Vector3(0.34, 1.36, 0.05), Vector3(0.5, 0.03, 1.48), wood, false, Vector3(0, 0, 58))
	lid.position += Vector3(0.05, 0, 0)
	var fall: MeshInstance3D = w.box(n, at + Vector3(-0.9, 0.02, -0.3), Vector3(0.18, 0.025, 1.3), wood, false, Vector3(0, 23, 0))  # the fallboard, on the boards
	fall.rotation_degrees.x = 3.0
	w._solid(at + Vector3(-0.05, 0.65, 0), Vector3(0.75, 1.3, 1.5))

# ---- the railway: telegraph poles all along it, a level crossing with its keeper's house, a halt,
## a signal, and the army's checkpoint on the track to the wreck
func _train_dress(n: Node3D) -> void:
	var wood := Game.mat("Planks033B", 1.2, Color(0.35, 0.3, 0.26))
	var conc := Game.mat("Concrete035", 3.0, Color(0.58, 0.58, 0.55))
	_power([Vector2(RAIL_X + 5.5, -256), Vector2(RAIL_X + 5.5, -74)], 38.0, 0.05)
	var wreck_tops := _power([Vector2(RAIL_X + 5.5, -70), Vector2(RAIL_X + 5.5, 36)], 38.0, 0.6)
	_train_pole(n, wreck_tops)
	_power([Vector2(RAIL_X + 5.5, 40), Vector2(RAIL_X + 5.5, 256)], 38.0, 0.05)
	# the level crossing (z 72): a plank deck flush with the rails' heads on the sleepers, the road built up
	# over the bank to it, the signals, a barrier up and one down, the keeper's house
	var xz := 72.3
	var g: float = w.ground.at(RAIL_X, xz)
	var deck := RAIL_TOP - RAIL_BED - 0.05
	for x in [RAIL_X - 1.65, RAIL_X, RAIL_X + 1.65]:
		w.box(n, Vector3(x, g + RAIL_BED + 0.05 + deck / 2.0, xz), Vector3(1.3 if x == RAIL_X else 1.6, deck, 4.2), wood)
	var road := Game.mat("Ground067", 3.0, Color(0.78, 0.74, 0.68))
	for s in [-1.0, 1.0]:
		var top := Vector3(RAIL_X + s * 2.45, g + RAIL_TOP, xz)
		var foot := Vector3(RAIL_X + s * 10.0, w.ground.at(RAIL_X + s * 10.0, xz) - 0.02, xz)
		var tilt := Basis(Vector3.BACK, atan2(foot.y - top.y, foot.x - top.x) if s > 0 else atan2(top.y - foot.y, top.x - foot.x))
		w._slab((top + foot) / 2.0 - tilt.y * 0.25, Vector3(top.distance_to(foot), 0.5, 4.2), tilt, road)
	_train_sound(n, Vector3(RAIL_X + 5.5, 7.5, 78.0), "wires_wind", -16.0, 5.0)      # (the line's pole by the crossing)
	_train_sound(n, Vector3(RAIL_X + 5.5, 7.5, 40.0), "wires_wind", -19.0, 4.0)
	w.put("rail_signal", w._o(1.9, "x", {"dirt": 0.6, "rust": 0.4}), Vector3(RAIL_X - 4.2, 0, xz - 3.0), -90.0)
	w.put("rail_signal", w._o(1.9, "x", {"dirt": 0.6, "rust": 0.4}), Vector3(RAIL_X + 4.2, 0, xz + 3.0), 90.0)
	var red := Game.flat(Color(0.6, 0.1, 0.08), 0.7)
	var white := Game.flat(Color(0.8, 0.78, 0.72), 0.7)
	for e in [[Vector3(RAIL_X - 6.5, 0, xz - 2.6), -1.3, 1.0], [Vector3(RAIL_X + 6.5, 0, xz + 2.6), 0.05, -1.0]]:      # (one raised, one down across the road)
		var bp := _on(e[0])
		w.cyl(n, bp + Vector3(0, 0.55, 0), 0.09, 1.1, w.m_metal, true)
		var arm: Node3D = w._node(bp + Vector3(0, 1.0, 0), 0.0, "Barrier")
		arm.reparent(n)
		arm.rotation.x = e[1]
		for k in 8:
			w.box(arm, Vector3(0, 0, (0.3 + k * 0.6) * e[2]), Vector3(0.09, 0.09, 0.6), red if k % 2 == 0 else white, false)
	w.put("izba_grey", w._o(9.0, "x", {"dirt": 0.7, "moss": 0.5, "sat": 0.6, "bright": 0.8}), Vector3(RAIL_X + 13.0, 0, xz + 11.0), 90.0)
	_yard(Vector2(RAIL_X + 13.0, xz + 11.0), Vector2(0, 1), Vector2(1, 0), 8.0, 6.5, 7.0)
	_sign(Vector3(RAIL_X - 30.0, 0, xz - 4.0), -90.0, "SpeedLimit_SpeedLimit_0")
	_sign(Vector3(RAIL_X + 30.0, 0, xz + 4.5), 90.0, "SpeedLimit_SpeedLimit_0")
	# the halt north of it: a concrete platform, a shelter, its name, two dead lamps
	var pl := Rect2(RAIL_X + 1.9, 120.0, 3.0, 30.0)
	var pg: float = w.ground.at(pl.get_center().x, pl.get_center().y)
	w.box(n, Vector3(pl.get_center().x, pg - 0.15, pl.get_center().y), Vector3(pl.size.x, 2.1, pl.size.y), conc)      # (deep enough that no slope shows under it)
	w._ramp(Vector3(pl.get_center().x, pg + 0.03, pl.end.y + 4.0), Vector3(pl.get_center().x, pg + 0.9, pl.end.y), 2.6, conc, 4, true, true)
	w.put("busstop2", w._o(2.4, "y", {"dirt": 0.7, "moss": 0.5}), Vector3(pl.end.x - 1.0, pg + 0.9, pl.get_center().y), 180.0)
	_sign(Vector3(pl.end.x - 0.3, 0, pl.position.y + 6.0), -90.0, "", "ПЛ. 117 КМ", Color(0.85, 0.84, 0.8), Color(0.08, 0.08, 0.08), 1.8, 2.5, 2, 0.9)
	_sign(Vector3(pl.end.x - 0.3, 0, pl.end.y - 6.0), -90.0, "", "ПЛ. 117 КМ", Color(0.85, 0.84, 0.8), Color(0.08, 0.08, 0.08), 1.8, 2.5, 2, 0.9)
	# a signal mast before the wreck, still showing red, very faintly
	var sm := _on(Vector3(RAIL_X - 3.2, 0, -118))
	w.cyl(n, sm + Vector3(0, 3.2, 0), 0.09, 6.4, w.m_metal, true)
	w.box(n, sm + Vector3(0, 6.0, 0.12), Vector3(0.55, 1.3, 0.25), Game.flat(Color(0.06, 0.06, 0.06), 0.8), false)
	_bulb(n, sm + Vector3(0, 6.3, 0.27), Color(0.9, 0.12, 0.06))
	_light(n, sm + Vector3(0, 6.3, 0.5), Color(1.0, 0.2, 0.1), 0.4, 4.0, true, false)
	# the army's post on the track to the wreck: barrier, sandbags, a trailer, a jeep, a warning
	var cp := Vector3(181.0, 0, -35.0)
	w.put("barrier", w._o(4.4, "x", {"rust": 0.4, "dirt": 0.6}), cp, 90.0)
	for e in [[Vector3(-1.5, 0, -5.5), 0.0], [Vector3(-1.5, 0, 5.5), 180.0]]:
		w.put("sandbags", w._o(5.0, "x", {"cells": true}), cp + e[0], e[1])
	w.put("line_booth", w._o(4.2, "x", {"dirt": 0.7, "rust": 0.3}), cp + Vector3(-5.0, 0, -8.5), 10.0)
	w.put("uaz469", w._o(4.0, "x", {"rust": 0.5, "dirt": 1.0, "sat": 0.6}), cp + Vector3(-10.0, 0, 6.5), 75.0)
	w.put("tent", w._o(3.2, "y", {"dirt": 0.8}), cp + Vector3(-12.0, 0, -9.0), 20.0)
	w.put("radsign", w._o(1.6, "y"), cp + Vector3(1.5, 0, 3.6), -90.0, false)
	_sign(cp + Vector3(-0.5, 0, -3.4), -90.0, "", "СТОЙ!\nЗАПРЕТНАЯ ЗОНА\nПРОЕЗД ЗАПРЕЩЁН", Color(0.62, 0.1, 0.07), Color(0.95, 0.92, 0.85), 1.5, 2.4, 2)
	_sign(cp + Vector3(-40.0, 0, 4.0), -90.0, "NoEntry_NoEntry_0")

# ---- the church: the village of Dubrovka along the track, its houses and yards, the power line,
## a wayside cross, the boardwalk round to the porch, the fence round the graves
func _church_dress(n: Node3D, c: Vector3, sz: Vector3, yard: Vector3) -> void:
	var dir := Vector2(-0.651, 0.759)                 # the track, from the south street towards the church
	var right := Vector2(0.759, 0.651)
	var at := func(t: float, off: float) -> Vector2: return Vector2(-72, 140) + dir * t + right * off
	var weathered := {"dirt": 0.7, "moss": 0.6, "sat": 0.55, "bright": 0.8}
	var h1: Vector2 = at.call(40.0, 10.0)
	w.put("izba_blue", w._o(10.0, "x", weathered), Vector3(h1.x, 0, h1.y), 49.4)
	_yard(h1, dir, right, 9.0, 6.0, 7.5)
	var h2: Vector2 = at.call(64.0, -11.0)
	w.put("izba_grey", w._o(10.0, "x", weathered), Vector3(h2.x, 0, h2.y), -130.6)
	_yard(h2, dir, -right, 9.0, 6.0, 7.5)
	var h3: Vector2 = at.call(48.0, -11.0)              # one burned to the stove
	var brick := Game.mat("Bricks060", 2.6, Color(0.4, 0.34, 0.3))
	var b3 := _on(Vector3(h3.x, 0, h3.y))
	w.box(n, b3 + Vector3(0, 1.7, 0), Vector3(1.4, 3.4, 1.4), brick)
	w.box(n, b3 + Vector3(0, 4.0, 0), Vector3(0.6, 1.4, 0.6), brick, false)
	var char_m := Game.flat(Color(0.05, 0.045, 0.04), 0.95)
	for k in 7:
		# each charred beam lies on the ground under both its ends (the slope tips it), two propped on the stove
		var q := Vector2(h3.x + _r.randf_range(-4, 4), h3.y + _r.randf_range(-3.5, 3.5))
		var len := _r.randf_range(2.5, 5.0)
		var yaw := _r.randf() * TAU
		var along := Vector2(cos(yaw), -sin(yaw))
		var e0 := q - along * len / 2.0
		var e1 := q + along * len / 2.0
		var y0: float = w.ground.at(e0.x, e0.y) + 0.1
		var y1: float = w.ground.at(e1.x, e1.y) + 0.1
		if k < 2:                                        # its upper end on the stove's shoulder
			e1 = Vector2(h3.x, h3.y) + (q - Vector2(h3.x, h3.y)).normalized() * 0.75
			along = (e1 - e0).normalized()
			yaw = atan2(-along.y, along.x)
			len = e0.distance_to(e1) + 0.3
			y1 = b3.y + _r.randf_range(1.0, 1.6)
		var mid := Vector3((e0.x + e1.x) / 2.0, (y0 + y1) / 2.0, (e0.y + e1.y) / 2.0)
		var pitch := atan2(y1 - y0, e0.distance_to(e1))
		var beam: MeshInstance3D = w.box(n, mid, Vector3(len, 0.22, 0.22), char_m, false)
		beam.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, _r.randf_range(-0.5, 0.5))
	w._patch(b3, 5.0, Color(0.04, 0.035, 0.03, 0.85), 0.0, 0.04)
	_pickets(at.call(42.0, -5.0), at.call(54.0, -5.0))
	# the well with its sweep between the houses
	var wl := _on(Vector3(at.call(56.0, -5.0).x, 0, at.call(56.0, -5.0).y))
	for e in [[Vector3(0, 0.4, -0.55), Vector3(1.2, 0.8, 0.1)], [Vector3(0, 0.4, 0.55), Vector3(1.2, 0.8, 0.1)], [Vector3(-0.55, 0.4, 0), Vector3(0.1, 0.8, 1.0)], [Vector3(0.55, 0.4, 0), Vector3(0.1, 0.8, 1.0)]]:
		w.box(n, wl + e[0], e[1], Game.mat("Planks033B", 1.2, Color(0.3, 0.27, 0.23)), true)
	w.cyl(n, wl + Vector3(2.2, 1.7, 0), 0.1, 3.4, Game.mat("Planks033B", 1.0, Color(0.3, 0.27, 0.23)), true)
	var sweep: MeshInstance3D = w.box(n, wl + Vector3(1.3, 3.0, 0), Vector3(6.0, 0.1, 0.1), Game.mat("Planks033B", 1.0, Color(0.3, 0.27, 0.23)), false, Vector3(0, 0, -24))
	sweep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	w.cyl(n, wl + Vector3(-1.4, 2.1, 0), 0.012, 2.4, w.m_rust, false)
	# the road: a sign at the turn off the south street, the bus stop, the village's name, a dead car
	_sign(Vector3(-49.5, 0, 102.6), 90.0, "", "ДУБРОВКА  2", Color(0.1, 0.24, 0.5), Color(0.92, 0.92, 0.88), 1.4, 2.4, 2)
	w.put("busstop2", w._o(2.4, "y", {"dirt": 0.7, "moss": 0.5}), Vector3(-36.0, 0, 107.0), 90.0)
	_sign(Vector3(-39.5, 0, 106.2), 90.0, "BusStop_BusStop_0")
	var s1: Vector2 = at.call(24.0, 3.6)
	_sign(Vector3(s1.x, 0, s1.y), 139.4, "", "ДУБРОВКА", Color(0.86, 0.85, 0.8), Color(0.08, 0.08, 0.08), 1.6, 2.3, 2)
	var s2: Vector2 = at.call(72.0, -3.6)
	_sign(Vector3(s2.x, 0, s2.y), -40.6, "", "ДУБРОВКА", Color(0.86, 0.85, 0.8), Color(0.08, 0.08, 0.08), 1.6, 2.3, 2, 0.0, true)
	var car: Vector2 = at.call(15.0, 2.8)
	w.put("moskvich", w._o(4.2, "z", {"dirt": 1.0, "rust": 0.7, "sat": 0.6}), Vector3(car.x, 0, car.y), -25.0)
	_power([Vector2(-47, 106), at.call(0.0, 4.5), at.call(70.0, 4.5), Vector2(-127, 206)], 28.0, 0.15)
	# the wayside cross where the track meets the bog
	_church_cross(n, Vector3(-131.0, 0, 203.5), -40.0)
	# the boardwalks over the pools: from the track round the north side to the porch, and from the porch out west
	for walk in CHURCH_WALKS:
		_walk(walk)
	# a few birches out on the bog, the forest's first steps into the clearing (not in the water)
	var off: Array = [[Vector2(-128, 214.75), 11.0], [Vector2(-163, 214), 6.0]]
	for p in _pools:
		off.append([p[0], float(p[1]) * 1.3])
	_lone_trees(Vector2(CHURCH.x, CHURCH.z), Vector2(20, 16), Vector2(36, 30), 5, off,
		[[Vector2(-120, 196), Vector2(-136, 210), 3.5], [CHURCH_WALKS[0][0], CHURCH_WALKS[0][2], 2.0], [CHURCH_WALKS[1][0], CHURCH_WALKS[1][3], 2.0]])
	# the churchyard fence, its gate towards the track
	var gf := {"tint": Color(0.3, 0.26, 0.22), "rust": 1.0, "dirt": 0.8}
	var yr := Rect2(yard.x - 7.0, yard.z - 6.5, 14.0, 14.5)
	# (the track comes in across the north-west corner, x -136..-132, z 207..210: the corner stands open there, a gap
	# in each side, with the gate posts either side of it; the east side is broken where the tree came down on it)
	var gx := yr.position.x + 3.6
	var gz := yr.position.y + 3.0
	var cut = Geometry2D.segment_intersects_segment(CHURCH_FALLEN[0], CHURCH_FALLEN[1], Vector2(yr.end.x, yr.position.y), yr.end)
	var hit: Vector2 = cut if cut != null else Vector2(yr.end.x, yr.get_center().y)
	_fence(Vector2(gx, yr.position.y), Vector2(yr.end.x, yr.position.y), "grave_fence", 2.2, "x", gf, 0.12, false)
	_fence(Vector2(yr.end.x, yr.position.y), Vector2(yr.end.x, hit.y - 1.6), "grave_fence", 2.2, "x", gf, 0.12, false)
	_fence(Vector2(yr.end.x, hit.y + 2.0), Vector2(yr.end.x, yr.end.y), "grave_fence", 2.2, "x", gf, 0.0, false)
	w.put("grave_fence", w._o(2.2, "x", gf), Vector3(yr.end.x - 0.3, 0, hit.y + 0.2), -90.0, false, Vector3(1.15, 0, 0.12))     # flattened under it
	_fence(Vector2(yr.end.x, yr.end.y), Vector2(yr.position.x, yr.end.y), "grave_fence", 2.2, "x", gf, 0.12, false)
	_fence(Vector2(yr.position.x, yr.end.y), Vector2(yr.position.x, yr.get_center().y + 1.2), "grave_fence", 2.2, "x", gf, 0.12, false)
	_fence(Vector2(yr.position.x, yr.get_center().y - 1.2), Vector2(yr.position.x, gz), "grave_fence", 2.2, "x", gf, 0.12, false)
	_church_post(n, Vector3(gx, 0, yr.position.y))
	_church_post(n, Vector3(yr.position.x, 0, gz))
	_church_gate(n, Vector3(gx - 0.25, 0, yr.position.y - 0.05), 112.0)

## Planks laid across on short posts, from point to point. Over a pool (_church_water) the deck stands a hand above
## the water on taller posts, and there boards are gone, broken short or sunk at an angle into it.
func _walk(pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var L := a.distance_to(b)
		var d := (b - a) / L
		var d3 := Vector3(d.x, 0, d.y)
		var frame := Basis(d3, Vector3.UP, d3.cross(Vector3.UP))
		var deck := func(t: float) -> float:
			var x := a.x + d.x * t
			var z := a.y + d.y * t
			return maxf(w.ground.at(x, z) + 0.18, _church_water(x, z) + 0.15)
		var t := 0.0
		while t < L:
			var x := a.x + d.x * t
			var z := a.y + d.y * t
			var wet := _church_water(x, z) > -INF
			var y: float = deck.call(t) + _r.randf_range(-0.02, 0.02)
			var roll := _r.randf()
			var bs := frame * Basis(Vector3.UP, _r.randf_range(-0.06, 0.06))
			if roll < (0.12 if wet else 0.06):
				pass                                        # gone
			elif wet and roll < 0.2:                        # sunk at an angle, one end under the water
				var tip := _r.randf_range(0.22, 0.42) * (1.0 if _r.randf() < 0.5 else -1.0)
				_board_xf.append(Transform3D(Basis(d3, tip) * bs * Basis.from_scale(Vector3(0.24, 0.05, 1.3)), Vector3(x, y - 0.14, z)))
			elif wet and roll < 0.27:                       # broken short
				var s := 1.0 if _r.randf() < 0.5 else -1.0
				_board_xf.append(Transform3D(bs * Basis.from_scale(Vector3(0.24, 0.05, 0.62)), Vector3(x, y, z) + frame.z * 0.34 * s))
			else:
				_board_xf.append(Transform3D(bs * Basis.from_scale(Vector3(0.24, 0.05, 1.3)), Vector3(x, y, z)))
			t += 0.3
		var k := 0.0
		while k < L:
			for s in [-0.55, 0.55]:
				var q: Vector3 = Vector3(a.x + d.x * k, 0, a.y + d.y * k) + frame.z * s
				var g: float = w.ground.at(q.x, q.z)
				var top: float = deck.call(k) - 0.03
				var h: float = top - g + 0.25                         # (from a quarter metre down in the mud)
				var lean := Basis.from_euler(Vector3(_r.randf_range(-0.05, 0.05), 0, _r.randf_range(-0.05, 0.05))) if top - g > 0.25 else Basis()
				_board_xf.append(Transform3D(lean * Basis.from_scale(Vector3(0.12, h, 0.12)), Vector3(q.x, g - 0.25 + h / 2.0, q.z)))
			k += 1.6 if _church_water(a.x + d.x * k, a.y + d.y * k) > -INF else 2.0
		var u := 0.0
		while u < L:                                        # its floor to walk on, piece by piece
			var piece := minf(1.5, L - u)
			var mt := u + piece / 2.0
			w._solid(Vector3(a.x + d.x * mt, float(deck.call(mt)) - 0.1, a.y + d.y * mt), Vector3(piece + 0.05, 0.2, 1.3), frame)
			u += 1.5

# ---- the pump house: a yard behind chain-link, the power coming in, the van, the manholes that
## give away the collector under the forest, the hatch fenced off
func _pump_dress(n: Node3D) -> void:
	var cl := {"dirt": 0.6, "rust": 0.5}
	for seg in [[Vector2(45, -106), Vector2(59, -106)], [Vector2(64.5, -106), Vector2(72, -106)], [Vector2(72, -106), Vector2(72, -133)],
			[Vector2(72, -133), Vector2(66.6, -133)], [Vector2(50.4, -133), Vector2(45, -133)], [Vector2(45, -133), Vector2(45, -106)]]:
		_fence(seg[0], seg[1], "chainlink", 5.6, "z", cl, 0.1)
	# the smugglers' gap in the north side: a panel trodden flat into the grass, the ones either side sagging out
	w.put("chainlink", w._o(5.6, "z", cl), Vector3(63.9, 0, -133), -90.0, true, Vector3(0.02, 0, 0.15), -0.06)
	w.put("chainlink", w._o(5.6, "z", cl), Vector3(58.5, 0, -133), -91.5, false, Vector3(0.05, 0, 1.32), 0.04)
	w.put("chainlink", w._o(5.6, "z", cl), Vector3(53.1, 0, -133), -89.0, true, Vector3(-0.03, 0, 0.11), -0.05)
	w.put("rustyfence", w._o(2.0, "x", {"dirt": 0.6}), Vector3(58.3, 0, -107.0), 70.0, false)
	_sign(Vector3(57.6, 0, -105.4), 0.0, "", "НАСОСНАЯ СТАНЦИЯ №3\nГОРВОДОКАНАЛ", Color(0.1, 0.24, 0.5), Color(0.92, 0.92, 0.88), 1.7, 2.2, 2)
	_sign(Vector3(65.6, 0, -105.4), 0.0, "NoEntry_NoEntry_0")
	var g: float = w.ground.at(PUMP.x, PUMP.z)
	w.put("elcab", w._o(1.5, "y", {"rust": 0.6, "dirt": 0.7}), Vector3(PUMP.x + 4.3, 0, PUMP.z + 2.0), -90.0)
	_words(n, Vector3(PUMP.x + 3.82, g + 2.3, PUMP.z + 2.0), 90.0, "ОПАСНО!\nВЫСОКОЕ НАПРЯЖЕНИЕ", 0.12, Color(0.75, 0.6, 0.1), false, 1.3)
	var tops := _power([Vector2(67.5, -78), Vector2(68.0, -104), Vector2(69.0, -116)], 26.0, 0.0)
	if not tops.is_empty():
		_cable(tops[-1], Vector3(PUMP.x + 3.9, g + 2.9, PUMP.z + 2.0), 0.3)
	w.put("uaz452", w._o(4.4, "z", {"dirt": 1.0, "rust": 0.6, "sat": 0.6}), Vector3(53.5, 0, -110.5), 25.0)
	var rust := w.m_rust as Material
	for k in 3:
		var pp: MeshInstance3D = w.cyl(n, _on(Vector3(48.5 + k * 1.15, 0, -128.0), 0.5), 0.5, 4.2, rust, true)
		pp.rotation_degrees = Vector3(90, _r.randf_range(-6, 6), 0)
	var drum: MeshInstance3D = w.cyl(n, _on(Vector3(69.0, 0, -127.5), 0.85), 0.85, 0.7, Game.mat("Planks033B", 1.2, Color(0.35, 0.3, 0.26)), true)
	drum.rotation_degrees = Vector3(0, 0, 90)
	# the line of the collector, read off the forest floor
	for z in [-142.0, -163.0, -207.0, -228.0]:
		w.put("manhole", w._o(0.85, "x"), Vector3(63.5, 0, z), _r.randf() * 360.0, false, Vector3.ZERO, -0.03)
	var vent := Game.mat("Concrete035", 3.0, Color(0.55, 0.55, 0.52))
	for z in [-152.0, -176.0, -226.0]:              # (over the grilles in the collector's ceiling)
		var v := _on(Vector3(62.1, 0, z))
		w.cyl(n, v + Vector3(0, 0.6, 0), 0.32, 1.2, vent, true)
		w.cyl(n, v + Vector3(0, 1.26, 0), 0.52, 0.12, vent, false)
	_sign(Vector3(67.0, 0, -139.0), 0.0, "", "ОХРАННАЯ ЗОНА\nКОЛЛЕКТОРА", Color(0.78, 0.62, 0.12), Color(0.08, 0.08, 0.08), 1.2, 1.6)
	_sign(Vector3(67.5, 0, -250.0), 180.0, "", "ОХРАННАЯ ЗОНА\nКОЛЛЕКТОРА", Color(0.78, 0.62, 0.12), Color(0.08, 0.08, 0.08), 1.2, 1.6)
	for seg in [[Vector2(59.5, -251.5), Vector2(59.5, -238.5)], [Vector2(59.5, -238.5), Vector2(67.5, -238.5)], [Vector2(67.5, -238.5), Vector2(67.5, -251.5)]]:
		_fence(seg[0], seg[1], "rustyfence", 2.0, "x", {"dirt": 0.6}, 0.25, false)
	_coll_yard(n, g)

## Krot's partners lived in the yard: a tarp over their crates, a fire barrel with butts round it, a warning on the door.
func _coll_yard(n: Node3D, g: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4417
	# the stack under the tarp: six crates, a tarp weighed down with bricks
	var wood := Game.mat("Planks033B", 1.0, Color(0.5, 0.46, 0.36))
	var c := _on(Vector3(69.3, 0, -109.6))
	var turn := Basis(Vector3.UP, deg_to_rad(8.0))
	for e in [[Vector3(-0.5, 0.275, -0.31), 0.0], [Vector3(0.5, 0.275, -0.31), 2.0], [Vector3(-0.5, 0.275, 0.31), -3.0], [Vector3(0.52, 0.275, 0.31), 4.0],
			[Vector3(-0.45, 0.83, 0.0), 6.0], [Vector3(0.48, 0.83, 0.02), -5.0]]:
		var b: MeshInstance3D = w.box(n, c + turn * e[0], Vector3(0.98, 0.55, 0.6) if e[0].y < 0.5 else Vector3(0.95, 0.55, 1.1), wood, false)
		b.basis = turn * Basis(Vector3.UP, deg_to_rad(e[1]))
	w._solid(c + Vector3(0, 0.56, 0), Vector3(2.0, 1.12, 1.24), turn)
	_coll_tarp(n, c, Vector2(1.02, 0.64), 1.14, Vector2(1.55, 1.05), 8.0, Color(0.2, 0.235, 0.16))
	var brick := Game.mat("Bricks060", 0.5, Color(0.6, 0.45, 0.38))
	for p in [Vector3(-0.8, 1.17, -0.4), Vector3(0.75, 1.17, 0.45), Vector3(0.1, 1.17, -0.5)]:
		w.box(n, c + turn * p, Vector3(0.25, 0.065, 0.12), brick, false, Vector3(0, r.randf_range(0, 90), 0))
	w.put("ammocrate", w._o(0.95, "x", {"dirt": 0.7}), Vector3(70.9, 0, -111.0), 75.0)
	w.put("canister", w._o(0.45, "y", {"dirt": 0.8, "rust": 0.5}), Vector3(67.7, 0, -108.4), 20.0, false)
	# the fire barrel: burnt through, ash in it, charred ends; seats round it, bottles, cigarette ends
	var bb := _on(Vector3(66.4, 0, -111.5))
	w.cyl(n, bb + Vector3(0, 0.44, 0), 0.29, 0.88, Game.mat("Rust009", 1.0, Color(0.45, 0.36, 0.3)), true)
	for y in [0.3, 0.6]:
		w.cyl(n, bb + Vector3(0, y, 0), 0.3, 0.03, w.m_rust, false)
	w.cyl(n, bb + Vector3(0, 0.87, 0), 0.272, 0.02, Game.flat(Color(0.05, 0.045, 0.04), 0.95), false)
	var char_m := Game.flat(Color(0.06, 0.05, 0.045), 0.95)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		_coll_rod(n, bb + Vector3(cos(a) * 0.08, 0.7, sin(a) * 0.08), bb + Vector3(cos(a) * 0.24, 1.02, sin(a) * 0.24), 0.022, char_m)
	_coll_decal(n, bb + Vector3(0, 0.2, 0), Basis(), Vector3(2.2, 0.8, 2.2), "oil", Color(0.55, 0.55, 0.55, 0.85))      # soot and trodden ash
	w.put("a_box", w._o(0.6, "x", {"dirt": 0.8}), Vector3(67.6, 0, -112.5), 30.0, false)
	w.put("bucket", w._o(0.32, "y", {"dirt": 0.8, "rust": 0.6}), Vector3(65.3, 0, -110.6), 0.0, false)
	w.put("bottles", w._o(0.35, "x", {"dirt": 0.6}), Vector3(65.7, 0, -112.7), 50.0, false)
	var butts: Array[Transform3D] = []
	var tips: Array[Transform3D] = []
	for k in 48:
		var at := Vector2(60.4, -113.7) if k % 3 == 0 else Vector2(66.4, -111.5)
		var a := r.randf() * TAU
		var d := r.randf_range(0.1 if k % 3 == 0 else 0.4, 1.5)
		var p := _on(Vector3(at.x + cos(a) * d, 0, at.y + sin(a) * d), 0.006)
		var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.BACK, PI / 2.0)
		butts.append(Transform3D(b, p))
		tips.append(Transform3D(b, p + b * Vector3(0, 0.016, 0)))
	w._mm(butts, w._cyl_mesh(0.0045, 0.0045, 0.022), Game.flat(Color(0.86, 0.84, 0.78), 0.8))
	w._mm(tips, w._cyl_mesh(0.0046, 0.0046, 0.012), Game.flat(Color(0.78, 0.55, 0.3), 0.8))
	# a board by the door
	w.box(n, Vector3(63.3, g + 1.55, -114.68), Vector3(1.2, 0.56, 0.03), Game.mat("Planks033B", 1.0, Color(0.62, 0.56, 0.48)), false, Vector3(0, 0, 3.0))
	_words(n, Vector3(63.3, g + 1.55, -114.66), 0.0, "НЕ ВХОДИТЬ\n— КРОТ", 0.17, Color(0.6, 0.08, 0.05), true, 1.05)

## A tarpaulin thrown over a stack (`foot`: half its size, `top` its height): flat on top, falling to the ground round it.
func _coll_tarp(n: Node3D, c: Vector3, foot: Vector2, top: float, half: Vector2, yaw: float, col: Color) -> void:
	var fn := FastNoiseLite.new()
	fn.seed = 17
	fn.frequency = 0.9
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	var nx := 16
	var nz := 12
	var pts: Array[Vector3] = []
	for j in nz + 1:
		for i in nx + 1:
			var lx := lerpf(-half.x, half.x, float(i) / nx)
			var lz := lerpf(-half.y, half.y, float(j) / nz)
			var out := Vector2(maxf(absf(lx) - foot.x, 0.0), maxf(absf(lz) - foot.y, 0.0)).length()
			var p := c + bs * Vector3(lx, 0, lz)
			var y := c.y + top - out * 1.7 + fn.get_noise_2d(lx * 3.0, lz * 3.0) * 0.06 * minf(out * 4.0, 1.0)
			if out == 0.0:                  # it sags between the crates
				y -= 0.03 * (1.0 - absf(lx) / foot.x)
			pts.append(Vector3(p.x, maxf(y, w.ground.at(p.x, p.z) + 0.03 + absf(fn.get_noise_2d(lx * 5.0, lz * 5.0)) * 0.07), p.z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz:
		for i in nx:
			var a := pts[j * (nx + 1) + i]
			var b := pts[j * (nx + 1) + i + 1]
			var d := pts[(j + 1) * (nx + 1) + i]
			var e := pts[(j + 1) * (nx + 1) + i + 1]
			for v in [a, b, e, a, e, d]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	n.add_child(mi)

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
