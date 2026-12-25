extends NavigationRegion3D
## Block-out of the map: a small Soviet panel microdistrict (~200 x 220 m) with
## the outpost in a central yard, a highway with abandoned trucks along the east
## side and forest all around. The world ends inside the forest. Ways out: the
## highway north and south, and a dirt track west.
## Everything static lives under this node so the navmesh can be baked from it.

signal baked

const CrateScript := preload("res://scripts/crate.gd")
const HALF := 260.0         # playable area (walls at ±HALF, deep in the forest)
const ROAD_X := 110.0       # the highway runs north-south here
const BASE := 14.0          # rough radius of the camp around the fire
const CAMP := Vector3(6, 0, 12)                  # the campfire
const YARD := Rect2(-31.5, -18, 70, 64)          # the barricaded yard (x, z)
const BUNKER := Vector3(-20, -4, 3)              # under the ground: shelter, shop and where you wake up
const BUNKER_DOOR := Vector3(-8.2, 0, 2)         # just outside its door (faces east)
const BUNKER_ALONG := Vector3(0, 0, 1)
const BUNKER_INWARD := Vector3(-1, 0, 0)
const TRADER := Vector3(-25.6, -4, 2)            # behind the counter
const TENTS := [[Vector3(-6, 0, 20.5), 125.0], [Vector3(18, 0, 19), -121.0]]      # the two big ones, facing the fire
const POSTS := [Vector3(-3, 0, -14.5), Vector3(3, 0, -14.5), Vector3(35, 0, -3), Vector3(35, 0, 3)]

var rng := RandomNumberGenerator.new()
var floodlights: Array[SpotLight3D] = []
var _lenses := []      # [floodlight, its lens material]: the glass glows with the light
var fire: Fire
var crates: Array = []
var interiors: Interiors
var _body: StaticBody3D    # shared static body for loose props
var ground: Ground
var streets: Array = []      # [from, to, width, kind]
var footprints: Array = []   # [centre, half size, yaw]
var _blocked: Array[Rect2] = []   # footprints where trees must not grow
var _ragged: Array = []           # [Rect2, band]: clearings whose edge the forest reaches into, up to band metres, unevenly

var m_wall: Material
var m_wall2: Material
var m_wall3: Material
var m_concrete: Material
var m_floor: Material
var m_rust: Material
var m_wood: Material
var m_window: Material
var m_metal: Material

# the campaign's places and changes (see the end of this file)
const BOARDED := ["Block 6 (9 floors)", "Block 8 (5 floors)", "Block 10 (9 floors)", "Block 12 (9 floors)"]     # round the yard
const RECESS := {"khrush2": Vector2(0.12, 0.34), "panelapt": Vector2(0.03, 0.30), "panelka": Vector2(0.02, 0.26)}   # how far a window sits back from the wall
const FLAT := Vector3(1, 0, 1)                    # (put() finds the ground itself where y is 0)
const HELI := Vector3(-132, 0, -24)               # 20 m off the dirt track, in the forest
const DEADWOOD := Vector3(-92, 0, 98)
var rh := RandomNumberGenerator.new()              # the dice for these places, apart from the map's own
var _mine: Array[String] = []                      # the places made here
var _flicker: Array = []                           # [light, base energy, phase]
var _time := 0.0
var _poll := 0.0
var _camp_built := 1                               # the camp's props stand up to this day
var _camp_root: Node3D
var _bldgs := {}                                   # label -> building
var _frames := {}                                  # label -> points on the sunken window frames of the ground floor
var _wins := {}                                 # label -> [[centre, width, height]] (the building's own space)
var _boards: MultiMeshInstance3D
var _boards_level := 0
var _lamps: Array[Vector3] = []                    # where the lamp posts stand (the trolleybus wires hang from them)
var outlands                                       # the places past the district (outlands.gd)
var sites := {}                                    # what moves there, for sites.gd


func _init_lot() -> void:
	rng.seed = 1986
	rh.seed = 4242
	m_wall = Game.mat("Plaster007", 4.0, Color(0.62, 0.6, 0.55))
	m_wall2 = Game.mat("PaintedPlaster016", 4.0, Color(0.62, 0.59, 0.53))
	m_wall3 = Game.mat("Bricks060", 2.6, Color(0.6, 0.58, 0.53))
	m_concrete = Game.mat("Concrete035", 3.0, Color(0.72, 0.71, 0.68))
	m_floor = Game.mat("Concrete044D", 3.0, Color(0.6, 0.6, 0.58))
	m_rust = Game.mat("Rust009", 2.0)
	m_wood = Game.mat("Planks037A", 1.5, Color(0.6, 0.56, 0.5))
	m_window = Game.flat(Color(0.035, 0.04, 0.045), 0.25)
	m_metal = Game.mat("Rust009", 1.5, Color(0.6, 0.58, 0.56))
	_body = StaticBody3D.new()
	_body.name = "Props"
	add_child(_body)
	Kit.reset()
	interiors = Interiors.new()
	interiors.world = self
	add_child(interiors)

func build() -> void:
	_init_lot()
	await _stage(0.05, "Asking the way to Pripyat")
	_streets()
	_buildings()
	outlands = preload("res://scripts/outlands.gd").new()
	outlands.w = self
	outlands.plan()
	await _stage(0.25, "Reading the old map")
	ground = Ground.new()
	var spots := [[Vector2(CAMP.x, CAMP.z), 13.0], [Vector2(0, -14), 7.0], [Vector2(34, 0), 7.0], [Vector2(-7, 2), 6.0], [Vector2(10, -6), 6.0]]
	for f in footprints:
		var front: Vector3 = Basis(Vector3.UP, f[2]) * Vector3(0, 0, (f[1] as Vector2).y + 2.0)
		spots.append([Vector2(f[0].x + front.x, f[0].z + front.z), 4.5])
	spots.append_array(outlands.spots)
	ground.prepare(footprints, streets, spots, outlands.flats, outlands.hollows)
	add_child(ground)
	ground.build(_body)
	_cut_land(Rect2(-86, 40, 4, 4))              # in the school's library: the way down to the lab
	_garage_gravel()
	_curbs()
	await _stage(0.4, "Sneaking past the checkpoint")
	_outpost()
	_town()
	_trolley_wires()
	_litter()
	await _stage(0.55, "Cutting through the wire")
	_lab()
	_roof()
	_depot()
	_garage_den()
	_radio_table()
	_road()
	_distant()
	_heli()
	_deadwood()
	outlands.build()
	sites = outlands.sites
	await _vegetation()
	ground.finish()
	_bounds()
	Kit.flush(self)
	Settle.build(self)
	grow_camp(Game.day)
	board_windows(int(Game.upg["fence"]))
	Game.dawn.connect(func() -> void: grow_camp(Game.day))
	Game.gained.connect(func(id: String, _n: int) -> void:
		if id == "up:fence":
			board_windows(int(Game.upg["fence"])))
	await _stage(0.9, "Almost there")

signal progress(part: float, text: String)

## Let the loading screen draw.
func _stage(part: float, text: String) -> void:
	progress.emit(part, text)
	await get_tree().process_frame

# Buildings are laid out before terrain heights are available.
var _thresholds: Array[Transform3D] = []

func _garage_gravel() -> void:
	var stones := Kit.item("gravel", _o(1.48, "z", {"pick": "Heap_rubble", "range": 28.0, "shadow": false, "gi": false}))
	for door in _thresholds:
		for side in [-1, 1]:
			var p := door * Vector3(side * 1.24, 0, 0.66)
			var bs := ground.slope_basis(p.x, p.z) * door.basis * Basis(Vector3.UP, side * 0.4)
			Kit.add(stones, Transform3D(bs.scaled_local(Vector3(0.7, 0.30, 1.1)), ground.on(p, -0.013)))
	_thresholds.clear()

func _wheel_weeds(xf: Transform3D, size: Vector3) -> void:
	var tuft := Kit.item("grasspack", {"pick": "Grass main aged/", "size": 0.42, "range": 44.0, "shadow": false, "gi": false, "grass": true, "bright": 1.0, "sway": true, "moss": 0.0, "dirt": 0.25, "sat": 0.75})
	var lateral := xf.basis.x if size.z > size.x else xf.basis.z
	var axle := xf.basis.z if size.z > size.x else xf.basis.x
	for side in [-1, 1]:
		for end in [-1, 1]:
			var p: Vector3 = xf.origin + lateral * (side * minf(size.x, size.z) * 0.49) + axle * (end * maxf(size.x, size.z) * 0.31)
			var seed_ := hash(Vector2i(roundi(p.x * 10), roundi(p.z * 10)))
			if seed_ % 4 != 0:
				Kit.place(tuft, ground.on(p, -0.03), seed_ % 360, 0.65 + (seed_ % 49) * 0.01)

## Stand a Sketchfab model on the ground. Returns its size, or zero if missing.
func put(model: String, opts: Dictionary, pos: Vector3, yaw := 0.0, solid := true, tilt := Vector3.ZERO, up := 0.0) -> Vector3:
	var it := Kit.item(model, opts)
	if not it["ok"]:
		return Vector3.ZERO
	var p := ground.on(pos, up) if pos.y == 0.0 else pos
	var lean := (ground.slope_basis(p.x, p.z) if pos.y == 0.0 else Basis()) * Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_euler(tilt)
	Kit.add(it, Transform3D(lean, p))
	Settle.note(model, Transform3D(lean, p), it["size"], pos.y == 0.0)
	var sz: Vector3 = it["size"]
	if pos.y == 0.0 and model in ["zhiguli", "vaz2104", "pirozhok", "moskvich", "uaz469", "wreck1", "wreck2", "wreck4", "crushedvan"]:
		_wheel_weeds(Transform3D(lean, p), sz)
	if solid and opts.get("cells", false):
		_solid_cells(it, p, lean, int(opts["cells"]), float(opts.get("cap", 1.2)))
	elif solid and opts.get("hull", false) and _solid_hull(it, p, lean):
		pass
	elif solid:
		var up_to := sz.y * float(opts.get("low", 1.0))
		_solid(p + lean * Vector3(0, up_to * 0.5, 0), Vector3(sz.x, up_to, sz.z) * 0.92, lean)
	return sz

## Colliders that follow a model's real footprint (0.5 m cells, rows merged), for curved things like sandbag rows.
func _solid_cells(it: Dictionary, p: Vector3, lean: Basis, min_verts := 1, cap := 1.2) -> void:
	var cell := 0.5
	var top := {}
	var count := {}
	for part in it["parts"]:
		var mesh: Mesh = part[0]
		var xf: Transform3D = part[1]
		for si in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w := xf * v
				var k := Vector2i(floori(w.x / cell), floori(w.z / cell))
				top[k] = maxf(float(top.get(k, 0.0)), w.y)
				count[k] = int(count.get(k, 0)) + 1
	var rows := {}
	for k in top:
		if int(count[k]) < min_verts:
			continue
		var r: Array = rows.get(k.y, [])
		r.append(k.x)
		rows[k.y] = r
	for z in rows:
		var xs: Array = rows[z]
		xs.sort()
		var i := 0
		while i < xs.size():
			var j := i
			var h := float(top[Vector2i(xs[i], z)])
			while j + 1 < xs.size() and xs[j + 1] == xs[j] + 1:
				j += 1
				h = maxf(h, float(top[Vector2i(xs[j], z)]))
			h = clampf(h, 0.3, cap)
			var w := (j - i + 1) * cell
			var mid := Vector3((xs[i] * cell) + w * 0.5, h * 0.5, z * cell + cell * 0.5)
			_solid(p + lean * mid, Vector3(w, h, cell), lean)
			i = j + 1

## A collider wrapped round the model itself (cars: the bonnet lower than the roof, so you can jump onto it).
func _solid_hull(it: Dictionary, p: Vector3, lean: Basis) -> bool:
	var seen := {}
	var pts := PackedVector3Array()
	for part in it["parts"]:
		var xf: Transform3D = part[1]
		var mesh: Mesh = part[0]
		for si in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w := xf * v
				var k := Vector3i((w / 0.08).round())          # one point per 8 cm: the hull needs no more
				if not seen.has(k):
					seen[k] = true
					pts.append(w)
	if pts.size() < 8:              # no vertices to read (the headless tests): the plain box instead
		return false
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	cs.transform = Transform3D(lean, p)
	_body.add_child(cs)
	return true

func _solid(c: Vector3, size: Vector3, basis_ := Basis()) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = Transform3D(basis_, c)
	_body.add_child(cs)

## One of several models, whichever is available.
func put_any(list: Array, pos: Vector3, yaw := 0.0, solid := true) -> Vector3:
	var start := rng.randi() % list.size()
	for i in list.size():
		var e: Array = list[(start + i) % list.size()]
		var s := put(e[0], e[1], pos, yaw + (e[2] if e.size() > 2 else 0.0), solid)
		if s != Vector3.ZERO:
			return s
	return Vector3.ZERO


## The navmesh. One piece: baked in pieces (NAV_CHUNKS > 1) their seams didn't join reliably, so
## the map stays one mesh, kept under Recast's vertex limit by leaving the far forest's trunks out
## (see _trunk_shape). The geometry is read once and baked on a thread.
const NAV_CHUNKS := 1
var _nav_left := 0

func bake_async() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = 0.2
	nm.cell_height = 0.25
	nm.agent_radius = 0.4
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 40.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Game.LAYER_WORLD
	navigation_mesh = NavigationMesh.new()          # (empty: the pieces are regions of their own)
	# The border is rounded up to whole cells (2 m / 0.2 m isn't exact in floating point), which can
	# leave up to a cell on either side between two pieces: let the map join edges that far apart.
	NavigationServer3D.map_set_edge_connection_margin(get_world_3d().navigation_map, 0.6)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, self)
	var size := HALF * 2.0 / NAV_CHUNKS
	var border := 2.0                                # (a whole number of cells)
	_nav_left = NAV_CHUNKS * NAV_CHUNKS
	for i in NAV_CHUNKS:
		for j in NAV_CHUNKS:
			var cm: NavigationMesh = nm.duplicate()
			cm.border_size = border
			# from the storm collector (floor -5) up to the boiler house roof (and its stairs)
			cm.filter_baking_aabb = AABB(Vector3(-HALF + i * size - border, -7, -HALF + j * size - border), Vector3(size + border * 2.0, 17.75, size + border * 2.0))
			var r := NavigationRegion3D.new()
			r.name = "Nav%d%d" % [i, j]
			add_child(r)
			NavigationServer3D.bake_from_source_geometry_data_async(cm, src, func() -> void:
				r.navigation_mesh = cm
				_nav_left -= 1
				if _nav_left == 0:
					_on_baked())

## Polygons in all the pieces of the navmesh.
func nav_polygons() -> int:
	var n := 0
	for c in get_children():
		if c is NavigationRegion3D and c.navigation_mesh:
			n += c.navigation_mesh.get_polygon_count()
	return n

func street_point() -> Vector3:
	if rng.randf() < 0.25:
		return Vector3(ROAD_X + rng.randf_range(-5, 5), 0, 150.0 * (1.0 if rng.randf() < 0.5 else -1.0))
	# in the forest, 15-40 m beyond the edge of the district
	var t := rng.randf_range(-130, 130)
	var d := rng.randf_range(132, 155)
	match rng.randi() % 4:
		0: return Vector3(t, 0, -d)
		1: return Vector3(t, 0, d)
		2: return Vector3(-d, 0, t)
		_: return Vector3(d, 0, t)

func _on_baked() -> void:
	# the pieces reach the map at its next sync: paths asked for before that come back empty
	# (the map is rebuilt on its own thread: wait until it answers, at most ten seconds)
	var map := get_world_3d().navigation_map
	var t0 := Time.get_ticks_msec()
	for i in 600:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_closest_point_owner(map, Vector3(0, 0, 0)).is_valid():
			break
	print("[world] navmesh in %d pieces, %d polygons; the map took %d ms to take them" % [NAV_CHUNKS * NAV_CHUNKS, nav_polygons(), Time.get_ticks_msec() - t0])
	baked.emit()

func _shelter_in(body: Node) -> void:
	if "shelter" in body:
		body.shelter += 1

func _shelter_out(body: Node) -> void:
	if "shelter" in body:
		body.shelter -= 1

func box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, collide := true, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	if collide:
		var body := _body_for(parent)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		cs.global_transform = mi.global_transform
	return mi

func cyl(parent: Node3D, pos: Vector3, r: float, h: float, m: Material, collide := true, top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = r
	cm.top_radius = r if top < 0.0 else top
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = h
		cs.shape = sh
		_body_for(parent).add_child(cs)
		cs.global_transform = mi.global_transform
	return mi

func _body_for(parent: Node3D) -> StaticBody3D:
	var b := parent.get_node_or_null("Body") as StaticBody3D
	if b == null:
		if parent == self:
			return _body
		b = StaticBody3D.new()
		b.name = "Body"
		parent.add_child(b)
	return b

func _node(pos: Vector3, rot_y: float, n: String) -> Node3D:
	var b := Node3D.new()
	b.name = n
	add_child(b)
	b.position = pos
	b.rotation_degrees.y = rot_y
	return b

# ------------------------------------------------------------ buildings
func building(pos: Vector3, w: float, d: float, h: float, rot_y: float, wall: Material, label: String,
		n_crates := 2, windows := true, doors: Array = [0.0], look := "") -> Node3D:
	var b := _node(pos, rot_y, label)
	b.set_meta("label", label)
	# models with real windows: the plain walls stand back behind the glass
	var skin := 0.5 if Kit.has(look) and FACADES.get(look, {}).has("s") else 0.0
	var t := 0.35 + skin
	var ih := 3.3 if h > 4.0 else h - 0.3
	var dw := 2.6
	var dh := 2.5
	var a: Vector3 = b.transform * Vector3(-w / 2, 0, -d / 2)
	var c: Vector3 = b.transform * Vector3(w / 2, 0, d / 2)
	footprints.append([pos, Vector2(w / 2, d / 2), deg_to_rad(rot_y)])
	if FACADES.has(look) and FACADES[look].has("porch"):      # a porch outside the box: no grass or trees growing in it
		var pr: Vector2 = FACADES[look]["porch"]
		for dx in doors:
			footprints.append([b.transform * Vector3(dx, 0, d / 2 + pr.y / 2), Vector2(pr.x, pr.y / 2), deg_to_rad(rot_y)])
	var dressed := look != "" and _facade(b, w, d, h, look, doors)
	_occluder(b, w, d, h)
	var dry := GPUParticlesCollisionBox3D.new()       # no rain in here
	dry.size = Vector3(w - 0.1, h, d - 0.1)
	dry.position.y = h / 2.0
	b.add_child(dry)
	_blocked.append(Rect2(Vector2(minf(a.x, c.x), minf(a.z, c.z)) - Vector2(3, 3), Vector2(absf(a.x - c.x), absf(a.z - c.z)) + Vector2(6, 6)))

	_bldgs[label] = b
	if label == "School No. 2":           # the stairs down to the lab
		var gap: Array[Rect2] = [Interiors.SCHOOL_STAIR]
		for q in _around(gap, Rect2(-w / 2, -d / 2, w, d)):
			if q.size.x > 0.01 and q.size.y > 0.01:
				box(b, Vector3(q.get_center().x, 0.02, q.get_center().y), Vector3(q.size.x, 0.04, q.size.y), m_floor)
	else:
		box(b, Vector3(0, 0.02, 0), Vector3(w, 0.04, d), m_floor)
	var rooms := {}
	if skin > 0.0 or look == "tower16":         # a dim room behind every open window hole (windows.gdshader)
		var fs: Dictionary = FACADES[look]
		var fl_h: float = float(fs["floor"]) * float(fs["s"]) if fs.has("s") else h / 12.0
		rooms = {"to_local": b.global_transform.affine_inverse(), "floor_h": fl_h, "rooms_from": ih - 0.05,
			"floor_y": (float(fs["base"]) - float(fs.get("ground", 0.0))) * float(fs["s"]) - 0.25 - fl_h * 3.0 if fs.has("s") else 0.3}
	var cw := Kit.cut_wall(label, wall, rooms)      # the walls windows are cut through while you are inside
	_stand_back(box(b, Vector3(0, ih / 2, -d / 2 + t / 2), Vector3(w, ih, t), cw), Vector3(skin, 0, skin), Vector3.BACK)
	_stand_back(box(b, Vector3(-w / 2 + t / 2, ih / 2, 0), Vector3(t, ih, d - 2 * t), cw), Vector3(skin, 0, 0), Vector3.RIGHT)
	_stand_back(box(b, Vector3(w / 2 - t / 2, ih / 2, 0), Vector3(t, ih, d - 2 * t), cw), Vector3(skin, 0, 0), Vector3.LEFT)
	if look == "tower16":       # the plain side walls show as a pale sliver beside the cladding: its own walls close the tower
		for ch in b.get_children():
			if ch is MeshInstance3D and ch.mesh is BoxMesh and absf(absf(ch.position.x) - (w / 2 - t / 2)) < 0.01 and ch.position.y < ih:
				ch.visible = false
		# but only where the side wings stand (|z| < 6.7, see _tower): beyond them the flats showed through
		var reach := d / 2 - t - 6.7
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				box(b, Vector3(sx * (w / 2 - t / 2), ih / 2, sz * (6.7 + reach / 2)), Vector3(t, ih, reach), cw, false)
	# front wall, split around each entrance
	var ds: Array = doors.duplicate()
	ds.sort()
	var x0 := -w / 2
	for dx in ds:
		var seg: float = (dx - dw / 2) - x0
		if seg > 0.05:
			_stand_back(box(b, Vector3(x0 + seg / 2, ih / 2, d / 2 - t / 2), Vector3(seg, ih, t), cw), Vector3(0, 0, skin), Vector3.FORWARD)
		_stand_back(box(b, Vector3(dx, (dh + ih) / 2, d / 2 - t / 2), Vector3(dw, ih - dh, t), cw), Vector3(0, 0, skin), Vector3.FORWARD)
		if skin > 0.0:          # the sides and top of the opening
			for sx in [-1.0, 1.0]:
				box(b, Vector3(dx + sx * (dw / 2 + 0.08), dh / 2, d / 2 - skin / 2), Vector3(0.16, dh, skin - 0.02), m_concrete, false)
			box(b, Vector3(dx, dh + 0.08, d / 2 - skin / 2), Vector3(dw + 0.32, 0.16, skin - 0.02), m_concrete, false)
		box(b, Vector3(dx, dh + 0.25, d / 2 + 0.8), Vector3(dw + 1.6, 0.2, 1.6), m_concrete, false)   # canopy
		x0 = dx + dw / 2
	if w / 2 - x0 > 0.05:
		_stand_back(box(b, Vector3((x0 + w / 2) / 2, ih / 2, d / 2 - t / 2), Vector3(w / 2 - x0, ih, t), cw), Vector3(0, 0, skin), Vector3.FORWARD)
	if skin > 0.0 and h > ih + 0.2:      # the upper storeys: a thin back wall behind the window holes, with rooms
		for sz in [1.0, -1.0]:
			box(b, Vector3(0, (ih - 0.3 + h) / 2.0, sz * (d / 2 - skin - 0.03)), Vector3(w - 2 * t + 0.2, h - ih + 0.3, 0.05), cw, false)
	if dressed and FACADES[look].has("porch"):      # the model's own porch deck stands 0.55 m up and is cut open at the door (a trench, grass): a floor and low steps of our own
		var pr: Vector2 = FACADES[look]["porch"]
		for dx in ds:
			box(b, Vector3(dx, 0.02, d / 2 + pr.y / 2 - 0.1), Vector3(pr.x * 2.0, 0.04, pr.y + 0.2), m_floor, false)
			for sx in [-1.0, 1.0]:
				box(b, Vector3(dx + sx * (dw / 2 + 0.05 + (pr.x - dw / 2) / 2), 0.15, d / 2 + pr.y - 0.65), Vector3(pr.x - dw / 2, 0.3, 1.3), m_concrete, false)
	var shafts: Array[Rect2] = []       # the stairwells go on up (see Interiors._stairwell)
	if dressed and (label.begins_with("Block") or label.begins_with("Khru") or label.begins_with("Tower")):
		var front := d / 2 - t
		var depth := minf(front * 2.0, 10.4)
		for dx in ds:
			shafts.append(Rect2(dx - 1.65, front - depth, 3.3, depth - 6.0))
	if dressed:
		for q in _around(shafts, Rect2(-w / 2 + t - 0.05, -d / 2 + t - 0.05, w - 2 * t + 0.1, d - 2 * t + 0.1)):
			box(b, Vector3(q.get_center().x, ih + 0.05, q.get_center().y), Vector3(q.size.x, 0.1, q.size.y), m_concrete, false)   # ceiling
	if dressed and (h <= ih + 0.4 or (FACADES[look].has("s") and not FACADES[look].has("canopy"))):
		_hide_outside(b, d)
	if h > ih + 0.2:
		for q in _around(shafts, Rect2(-w / 2, -d / 2, w, d)):
			box(b, Vector3(q.get_center().x, ih + (h - ih) / 2, q.get_center().y), Vector3(q.size.x, h - ih, q.size.y), wall).visible = not dressed   # upper floors (solid)
	else:
		box(b, Vector3(0, ih + 0.15, 0), Vector3(w, 0.3, d), wall).visible = not dressed
	if not dressed:
		box(b, Vector3(0, h + 0.4, 0), Vector3(w + 0.1, 0.8, d + 0.1), m_concrete, false)  # parapet band

	if look == "panelka":
		_panel_details(b, w, h, int(label.get_slice(" ", 1)))
	if look == "garageblock":
		for dx in ds:
			_thresholds.append(b.transform * Transform3D(Basis(), Vector3(dx, 0, d * 0.5)))
	if dressed and (label.begins_with("Block ") or look == "tower16"):
		for i in ds.size():
			_entrance(b, label, d / 2.0, ds[i], i, look == "tower16", look)
	if windows and not dressed:
		_windows(b, w, d, h, ih, h > 12.0)

	var area := Area3D.new()
	area.name = "Shelter"
	area.collision_layer = 0
	area.collision_mask = Game.LAYER_PLAYER | Game.LAYER_NPC
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(w - 2 * t, ih - 0.2, d - 2 * t)
	cs.shape = sh
	area.add_child(cs)
	area.position = Vector3(0, ih / 2, 0)
	b.add_child(area)
	area.body_entered.connect(_shelter_in)
	area.body_exited.connect(_shelter_out)
	Game.shelters.append({"area": area, "node": b, "door": b.transform * Vector3(ds[0], 0, d / 2 - 2.5), "label": label})

	for i in n_crates:          # (keeps the rest of the map as it was: it comes from the same dice)
		rng.randf_range(0.0, 1.0)
		if rng.randf() >= 0.6:
			rng.randf_range(0.0, 1.0)
		rng.randf_range(0.0, 1.0)
	if dressed and h > 7.0 and look != "tower16" and look != "church_ruin":       # (the church has no roof to stand them on)
		_roof_clutter(b, w, d, h, label)
		if label.begins_with("Block "):
			b.set_meta("roof", h)
			_pipes_and_cables(b, w, d, h, label)
	interiors.furnish(b, w, d, h, t, ih, doors, label)
	return b

## TV antennas (some fallen), vent boxes and a lift machine room on a flat roof. Its own dice: the map stays as it was.
func _roof_clutter(b: Node3D, w: float, d: float, h: float, label: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = label.hash()
	var n := 1 + int(w / 18.0)
	for i in n:
		var x := r.randf_range(-w / 2 + 2.5, w / 2 - 2.5)
		var z := r.randf_range(-d / 2 + 2.0, d / 2 - 2.0)
		var yaw := r.randf_range(0.0, TAU)
		var roll := r.randf()
		var it := Kit.item("roof_antenna", {"size": r.randf_range(3.0, 4.2), "axis": "y", "rust": 0.7, "dirt": 1.0, "sat": 0.5, "bright": 0.8, "moss": 0.0, "range": 220.0})
		if not it["ok"]:
			break
		var bs := Basis(Vector3.UP, yaw)
		if roll < 0.3:           # fallen
			bs = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(r.randf_range(78.0, 90.0)))
		elif roll < 0.55:        # leaning
			bs = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(r.randf_range(10.0, 28.0)))
		Kit.add(it, b.global_transform * Transform3D(bs, Vector3(x, h + 0.05, z)))
	for i in r.randi_range(1, 3):       # vent boxes
		var sz := Vector3(r.randf_range(0.8, 1.6), r.randf_range(0.5, 0.9), r.randf_range(0.8, 1.6))
		box(b, Vector3(r.randf_range(-w / 2 + 3.0, w / 2 - 3.0), h + sz.y / 2.0, r.randf_range(-d / 2 + 2.0, d / 2 - 2.0)), sz, m_concrete, false, Vector3(0, r.randf_range(-15.0, 15.0), 0))
	if h > 20.0 and r.randf() < 0.7:     # the lift machine room
		box(b, Vector3(r.randf_range(-w / 4, w / 4), h + 1.3, r.randf_range(-d / 6, d / 6)), Vector3(3.4, 2.6, 3.0), m_concrete, false)

## What is left of a floor around a row of holes that share their front and back.
func _around(holes: Array[Rect2], q: Rect2) -> Array[Rect2]:
	if holes.is_empty():
		return [q]
	var out: Array[Rect2] = []
	var z0 := holes[0].position.y
	var z1 := holes[0].end.y
	out.append(Rect2(q.position.x, z1, q.size.x, q.end.y - z1))
	if z0 - q.position.y > 0.02:
		out.append(Rect2(q.position.x, q.position.y, q.size.x, z0 - q.position.y))
	var x := q.position.x
	for h in holes:
		out.append(Rect2(x, z0, h.position.x - x, z1 - z0))
		x = h.end.x
	out.append(Rect2(x, z0, q.end.x - x, z1 - z0))
	return out

## Shrink what is seen of a wall towards the inside; its collision stays.
func _stand_back(mi: MeshInstance3D, by: Vector3, inward: Vector3) -> void:
	(mi.mesh as BoxMesh).size -= by
	mi.position += inward * by * 0.5

## Old wooden windows, five to a strip, along the walls of plain buildings.
func _windows(b: Node3D, w: float, d: float, h: float, ih: float, _balconies := false) -> void:
	var it := Kit.item("windows", {"size": 7.6, "axis": "x", "range": 260.0, "dirt": 1.0, "bright": 0.6, "moss": 0.2})
	if not it["ok"]:
		return
	var y := 1.0
	while y + 1.5 < h:
		for side in [[0.0, w, d], [PI, w, d], [PI / 2, d, w], [-PI / 2, d, w]]:
			if y < ih and side[0] == 0.0:
				continue          # the entrance side of the ground floor
			var n := int((side[1] - 0.6) / 7.8)
			for i in n:
				var bs := Basis(Vector3.UP, side[0])
				var p: Vector3 = bs * Vector3((i + 0.5) * side[1] / n - side[1] / 2.0, y, side[2] / 2.0 + 0.1)
				Kit.add(it, b.global_transform * Transform3D(bs, p))
		y += 3.1 if y > ih else ih - 0.2

## Sketchfab facades, measured with dev/ortho.gd. In the model's own units, after
## turning it by `yaw` (entrances to +Z): its walls stand at x and z (from, to),
## `roof` is its height, and its `floors` storeys are `floor` tall, the first one
## starting at `base`. `s` is the metres per unit. From these `_floors_of` builds
## blocks of any height and length:
## "cut" models are shortened in the middle, others are squeezed to fit;
## "canopy" models have no porch of their own.
## "fit" models are stretched to the building; "tile" ones are repeated along it.
## "skip": parts of the model left out (node names): what could not hang on a block in 1986,
## khrush2's split-system air conditioners and brick9's notice board of 1990s adverts.
const FACADES := {
	"khrush2": {"s": 1.481, "x": Vector2(-13, 13), "z": Vector2(-8, 0), "base": 0.6, "floor": 2.0, "floors": 5, "roof": 10.8, "cut": true, "canopy": true, "yaw": -90.0, "dirt": 0.9, "sat": 0.75, "bright": 1.1, "skip": ["Object_18"]},
	"panelapt": {"s": 1.25, "x": Vector2(0, 23.4), "z": Vector2(-9.36, 0), "base": 0.77, "floor": 2.34, "floors": 5, "roof": 13.3, "cut": true, "yaw": 0.0, "dirt": 0.9, "sat": 0.8, "bright": 1.05},
	"panelka": {"s": 0.93, "x": Vector2(-27.6, 65.3), "z": Vector2(-12.93, 0), "ground": 0.4, "base": 1.91, "floor": 3.19, "floors": 5, "roof": 19.3, "cut": true, "yaw": -90.0, "dirt": 0.9, "sat": 0.6, "bright": 1.25},
	"brick9": {"s": 1.0, "seam": 2.4, "col": -7.8, "x": Vector2(-19.21, 3.61), "z": Vector2(-12.43, -1.2), "base": 0.0, "floor": 3.0, "floors": 9, "roof": 31.0, "yaw": -90.0, "dirt": 0.8, "sat": 0.85, "bright": 1.2, "skip": ["ads_board", "porch_001_Material_002", "porch_001_Material_005"], "porch": Vector2(2.5, 3.2)},
	"oldbrick": {"s": 1.15, "x": Vector2(-7.25, 7.3), "z": Vector2(-7.25, 7.25), "base": -0.33, "floor": 3.5, "floors": 2, "roof": 7.0, "yaw": 0.0, "dirt": 0.6, "sat": 0.8, "bright": 0.95},
	"factory": {"s": 0.00593, "x": Vector2(-925, 2465), "z": Vector2(-470, 633), "ground": -684.0, "base": -684.0, "floor": 1517.0, "floors": 1, "roof": 832.0, "canopy": true, "yaw": 90.0, "dirt": 0.8, "sat": 0.7, "bright": 1.1},
	"tower16": {"roof": 33.0, "full": 38.0, "half": 11.0, "len": 11.6, "yaw": 0.0, "dirt": 0.9, "sat": 0.75, "bright": 0.95},
	"garageblock": {"roof": 3.0, "full": 3.0, "half": 3.0, "len": 8.3, "yaw": -90.0, "shift": 0.9, "dirt": 0.5, "sat": 0.9, "bright": 1.0, "tile": true},
	"kiosk": {"fit": true, "wx": 0.55, "wz": 0.275, "yaw": 0.0, "dirt": 0.9, "sat": 0.7, "bright": 0.85},
	"substation": {"fit": true, "wx": 0.57, "wz": 0.56, "yaw": 180.0, "shift": 0.03, "dirt": 1.0, "sat": 0.6, "bright": 0.7},
	# the outlands (outlands.gd): the camp's dormitories, and the church on the bog at twice the scan's size round a room
	"barrack_dayz": {"fit": true, "wx": 1.171, "wz": 0.532, "yaw": 0.0, "dirt": 0.7, "sat": 0.6, "bright": 0.8},
	"church_ruin": {"fit": true, "wx": 0.437, "wz": 0.520, "yaw": 90.0, "shift": 0.0829, "dirt": 0.5, "sat": 0.9, "bright": 0.9, "skip": ["Plane"]},
	# the camp's office: the hall's walls (x -4.49..3.79, z -5.64..-0.23 of a model 5.77 tall) round the room, the tower
	# and porch outside it behind; turned so that the door side faces away from the tower. "shiftx": like "shift", across.
	"camp_office": {"fit": true, "wx": 0.7175, "wz": 0.4688, "yaw": 180.0, "shift": -0.3874, "shiftx": 0.0685, "dirt": 0.7, "sat": 0.7, "bright": 0.85},
	# the camp's boiler house: a brick shed (a scan: walls x -123.5..189.1, z -130.3..157.0 of 320 tall, its ground patch below 0)
	"brick_shed": {"fit": true, "wx": 0.4886, "wz": 0.449, "yaw": 0.0, "shift": 0.0333, "shiftx": 0.0053, "lift": -39.5, "dirt": 0.5, "sat": 0.85, "bright": 0.9},
}

func _facade(b: Node3D, w: float, d: float, h: float, look: String, doors: Array) -> bool:
	if not Kit.has(look) or not FACADES.has(look):
		return false
	var f: Dictionary = FACADES[look]
	var root: Node3D = (load("res://assets/m/%s.glb" % look) as PackedScene).instantiate()
	var parts := []
	Kit._collect(root, Transform3D(), "", f, parts)
	var pre := Basis(Vector3.UP, deg_to_rad(f["yaw"]))
	# copies of the model: [placement, the part of it to show (see clip in the shader)]
	var copies: Array
	if f.has("s"):
		copies = _floors_of(f, w, d, h)
	else:
		copies = _whole(f, w, d, h, parts, pre)
	var dv := Vector4(999, 999, 999, 999)
	for i in mini(4, doors.size()):
		dv[i] = doors[i]
	var opts := {"dirt": f["dirt"], "sat": f["sat"], "bright": float(f["bright"]) * rng.randf_range(0.9, 1.08), "moss": 0.45}
	# the storeys on the model: the room grid behind its windows (rooms.gdshaderinc), and a tint for each block
	var fl_h := float(f["floor"]) * float(f["s"]) if f.has("s") else h / 12.0
	var fl_y := (float(f["base"]) - float(f.get("ground", 0.0))) * float(f["s"]) - 0.25 - fl_h * 3.0 if f.has("s") else 0.0
	var tone := fposmod(absf(b.position.x * 0.37 + b.position.z * 0.91), 1.0)      # (not from rng: that would change the map)
	opts["tint"] = Color(0.97 + 0.07 * tone, 0.98 + 0.03 * sin(tone * 9.0), 1.0 - 0.07 * tone)
	var out_faces := PackedVector3Array()
	var slabs := []           # the balconies' floors, for _balconies
	for cp in copies:
		for p in parts:
			var mi := MeshInstance3D.new()
			mi.mesh = p[0]
			mi.transform = (cp[0] as Transform3D) * Transform3D(pre, Vector3.ZERO) * (p[1] as Transform3D)
			var box_: AABB = mi.transform * mi.get_aabb()
			var clip: Vector4 = cp[1]
			if box_.end.x < clip.x or box_.position.x > clip.y or box_.end.y < clip.z or box_.position.y > clip.w:
				mi.free()
				continue
			b.add_child(mi)
			if look in OVERHANG:
				_overhang_faces(mi, clip, w, d, doors, out_faces, slabs, look in BALCONIES)
			if BOARDED.has(str(b.get_meta("label"))) and RECESS.has(look):
				_note_frames(str(b.get_meta("label")), mi, clip, RECESS[look], d / 2.0 + 0.05)
			for si in mi.mesh.get_surface_count():
				var m: ShaderMaterial = Kit.weather(mi.mesh.surface_get_material(si), opts, true)
				Kit.cut_reg(str(b.get_meta("label")), m)
				var src := mi.mesh.surface_get_material(si) as BaseMaterial3D
				if src and src.albedo_texture == null:
					m.set_shader_parameter("moss", 0.0)      # none on the glass
				m.set_shader_parameter("to_local", b.global_transform.affine_inverse())
				m.set_shader_parameter("clip", clip)
				var back := 0.75 if f.has("s") else 0.3
				m.set_shader_parameter("inner", Vector3(w / 2.0 - back, minf(3.35, h - 0.35), d / 2.0 - back))
				m.set_shader_parameter("doors", dv)
				if look == "panelka":
					m.set_shader_parameter("rail_gap", _rail_gap(w, int(str(b.get_meta("label")).get_slice(" ", 1))))
				m.set_shader_parameter("glass", src != null and src.albedo_texture == null)
				m.set_shader_parameter("floor_h", fl_h)
				m.set_shader_parameter("floor_y", fl_y)
				m.set_shader_parameter("top", h)
				m.set_shader_parameter("tone", tone)
				m.set_shader_parameter("tame", 0.95 if look == "tower16" else 0.4)
				mi.set_surface_override_material(si, m)
	root.free()
	if not slabs.is_empty():
		_balconies(b, w, d, fl_h, doors, look, slabs)
	if out_faces.size() > 0:          # what sticks out of the box (balconies, porches, wings) is solid where you walk
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(out_faces)
		var cs := CollisionShape3D.new()
		cs.shape = sh
		_body_for(b).add_child(cs)
	if h > 12.0 and look != "tower16":
		_ivy(b, w, d, h, 4.5 if look == "tower16" else 2.0)
	return true

## Facades whose balconies and porches stand out of the building's box (the others fit it, or are too detailed to collide with).
const OVERHANG := ["khrush2", "panelka", "panelapt", "tower16"]
## Panel blocks whose lower balconies people filled up (see _balconies). (panelapt has none of its own.)
const BALCONIES := ["khrush2", "panelka", "panelapt"]

## The triangles of a facade part (in the building's space) that stand outside the building's box,
## low enough to walk into, and inside the part of the copy that is shown.
## With `floors`, also the flat ones sticking out front or back up to 13 m (balcony floors) into `slabs`:
## [side, y, from x, to x, how far out, area].
func _overhang_faces(mi: MeshInstance3D, clip: Vector4, w: float, d: float, doors: Array, out: PackedVector3Array, slabs: Array = [], floors := false) -> void:
	var f := mi.mesh.get_faces()
	var xf := mi.transform
	for i in range(0, f.size(), 3):
		var a := xf * f[i]
		var bb := xf * f[i + 1]
		var c := xf * f[i + 2]
		var m := (a + bb + c) / 3.0
		if floors and m.y > 2.0 and m.y < 13.0 and absf(m.z) > d / 2.0 + 0.25 and m.x > clip.x and m.x < clip.y and m.y > clip.z and m.y < clip.w:
			var n := (bb - a).cross(c - a)
			if n.y * n.y > 0.81 * n.length_squared() and n.length_squared() > 1e-8:
				slabs.append([signf(m.z), m.y, maxf(clip.x, minf(a.x, minf(bb.x, c.x))), minf(clip.y, maxf(a.x, maxf(bb.x, c.x))),
						maxf(absf(a.z), maxf(absf(bb.z), absf(c.z))), n.length() * 0.5])
		if m.y < 0.15 or m.y > 3.0 or m.x < clip.x or m.x > clip.y:
			continue
		var hx := w / 2.0 + 0.15
		var hz := d / 2.0 + 0.15
		if absf(a.x) < hx and absf(bb.x) < hx and absf(c.x) < hx and absf(a.z) < hz and absf(bb.z) < hz and absf(c.z) < hz:
			continue
		# The facade shader cuts door openings out of the model. Split
		# protruding triangles at the jambs too, or the porch blocks the navmesh.
		var faces := PackedVector3Array([a, bb, c])
		if m.z > d * 0.5 and minf(a.y, minf(bb.y, c.y)) < 2.5:
			for x in doors:
				if maxf(a.x, maxf(bb.x, c.x)) < x - 1.3 or minf(a.x, minf(bb.x, c.x)) > x + 1.3:
					continue
				var kept := PackedVector3Array()
				for j in range(0, faces.size(), 3):
					var poly := faces.slice(j, j + 3)
					for plane in [Plane(Vector3.LEFT, 1.3 - x), Plane(Vector3.RIGHT, x + 1.3), Plane(Vector3.UP, 2.5)]:
						var piece := Geometry3D.clip_polygon(poly, -plane)
						for k in range(2, piece.size()):
							kept.append_array(PackedVector3Array([piece[0], piece[k - 1], piece[k]]))
						poly = Geometry3D.clip_polygon(poly, plane)
						if poly.size() < 3:
							break
				faces = kept
		# Only the part outside the box: a big triangle reaching in made invisible walls in the flats (Tower 2).
		out.append_array(_outside_box(faces, hx, hz))

## The pieces of the triangles `faces` outside the box |x| < hx, |z| < hz (any height).
static func _outside_box(faces: PackedVector3Array, hx: float, hz: float) -> PackedVector3Array:
	var kept := PackedVector3Array()
	var planes := [Plane(Vector3.RIGHT, hx), Plane(Vector3.LEFT, hx), Plane(Vector3.BACK, hz), Plane(Vector3.FORWARD, hz)]
	for j in range(0, faces.size(), 3):
		var poly := faces.slice(j, j + 3)
		for plane in planes:
			var piece := Geometry3D.clip_polygon(poly, -plane)       # beyond this side of the box
			for k in range(2, piece.size()):
				kept.append_array(PackedVector3Array([piece[0], piece[k - 1], piece[k]]))
			poly = Geometry3D.clip_polygon(poly, plane)
			if poly.size() < 3:
				break
	return kept

## What people kept on their balconies: [model, size, axis, yaw] ("skis" are two painted boards).
const BALCONY_JUNK := [["bicycle", 1.7, "x", 0.0], ["tirestack", 0.9, "y", 0.0], ["drawers", 1.15, "x", -90.0], ["cardboard", 0.8, "x", 0.0],
		["suitcase", 0.7, "x", 0.0], ["brokenchair", 0.85, "y", 0.0], ["stool", 0.45, "y", 0.0], ["bucket", 0.32, "y", 0.0],
		["sovchair", 0.95, "y", -90.0], ["pedalcar", 0.9, "x", 0.0], ["skis", 0.0, "", 0.0], ["skis", 0.0, "", 0.0]]
const LAUNDRY := [Color("d8d4c8"), Color("9aa7b4"), Color("b9a58a"), Color("8c5a4e"), Color("6f7d5c"), Color("c9c0a6")]
const SHEET_PAINT := [Color(0.5, 0.6, 0.52), Color(0.5, 0.57, 0.66), Color(0.7, 0.64, 0.54), Color(0.66, 0.66, 0.64)]
var _corr_mesh: ArrayMesh
var _balc_mats := {}

## Street-level balconies as people left them in 1986: some glazed in old wooden frames, some closed with
## corrugated sheet or boards, washing lines, skis, tyres and junk; about half are left bare.
## Found from the facade's own balcony floors (`faces`, see _overhang_faces), on the 2nd to 4th floors.
## Its own dice (from the label): the map stays as it was.
func _balconies(b: Node3D, w: float, d: float, fl_h: float, doors: Array, look: String, faces: Array) -> void:
	var label := str(b.get_meta("label"))
	# the triangles, merged into floors: [side, y, from x, to x, out, area]
	var rows := {}
	for e in faces:
		var k := Vector2i(int(e[0]), roundi(float(e[1]) * 5.0))
		if not rows.has(k):
			rows[k] = []
		rows[k].append(e)
	var all := []
	for k in rows:
		var es: Array = rows[k]
		es.sort_custom(func(p: Array, q: Array) -> bool: return p[2] < q[2])
		var cur := []
		for e in es:
			if not cur.is_empty() and float(e[2]) < float(cur[3]) + 0.15:
				cur[1] = maxf(cur[1], e[1])
				cur[3] = maxf(cur[3], e[3])
				cur[4] = maxf(cur[4], e[4])
				cur[5] = float(cur[5]) + float(e[5])
			else:
				if not cur.is_empty():
					all.append(cur)
				cur = (e as Array).duplicate()
		if not cur.is_empty():
			all.append(cur)
	var taken: Array[Vector2] = []        # _panel_details' glazed balcony and the birch in the broken rail
	if look == "panelka":
		var id := int(label.get_slice(" ", 1))
		var gap := _rail_gap(w, id)
		taken.append(Vector2(14.08 - w * 0.5, 5.57 if id in [6, 14] else 8.54))
		taken.append(Vector2(gap.x + 0.15, gap.y - 0.09))
	var keep := []
	for s in all:
		var wd: float = float(s[3]) - float(s[2])
		var out: float = float(s[4]) - d / 2.0
		if float(s[5]) < 0.8 or wd < 1.8 or wd > 6.5 or out < 0.4 or out > 1.45 or float(s[1]) > 2.5 + fl_h * 3.0:
			continue
		var free := true
		for o in all:
			if is_same(o, s) or o[0] != s[0] or minf(o[3], s[3]) - maxf(o[2], s[2]) < wd * 0.5:
				continue
			var up: float = float(o[1]) - float(s[1])
			if (up > 0.0 and up <= 0.4 and float(o[5]) > 0.8) or (up > 0.4 and up < 2.3 and float(o[5]) > 0.3):
				free = false         # the slab's underside (its floor is just above), or something stands on it already
		if s[0] > 0.0:
			for x in doors:
				if float(x) > float(s[2]) - 0.3 and float(x) < float(s[3]) + 0.3:
					free = false
			for t in taken:
				if t.x > float(s[2]) - 0.3 and t.x < float(s[3]) + 0.3 and t.y - float(s[1]) > -0.5 and t.y - float(s[1]) < fl_h:
					free = false
		if free:
			keep.append(s)
	keep.sort_custom(func(p: Array, q: Array) -> bool:
		if p[0] != q[0]:
			return p[0] > q[0]
		if roundi(float(p[1]) * 2.0) != roundi(float(q[1]) * 2.0):
			return p[1] < q[1]
		return p[2] < q[2])
	var r := RandomNumberGenerator.new()
	r.seed = (label + "/balconies").hash()
	var unit := _unit_box()
	var boards := Game.mat("Planks033B", 1.2, Color(0.62, 0.56, 0.48))
	var rope := Game.flat(Color(0.5, 0.48, 0.42), 0.9)
	var parts := {}
	var prev := []
	var dressed := 0
	for s in keep:
		if not prev.is_empty() and prev[0] == s[0] and absf(float(prev[1]) - float(s[1])) < 0.3 and absf(float(prev[2]) + float(prev[3]) - float(s[2]) - float(s[3])) < 1.0:
			continue             # the same balcony from two copies of the model
		prev = s
		var face := b.transform * Transform3D(Basis(Vector3.UP, 0.0 if s[0] > 0.0 else PI), Vector3.ZERO)
		var x0: float = float(s[2]) if s[0] > 0.0 else -float(s[3])
		var x1: float = float(s[3]) if s[0] > 0.0 else -float(s[2])
		var y: float = s[1]
		var wall := d / 2.0
		var out: float = s[4]
		var deep := out - wall
		var wd := x1 - x0
		var xm := (x0 + x1) / 2.0
		var rail := 1.0                   # the parapet
		var top := y + fl_h - 0.3         # under the floor above
		var roll := r.randf()
		var kind := r.randf()
		var extra := r.randf()
		var paint := _sheet_mat(r.randi() % SHEET_PAINT.size())
		if roll > 0.52:
			continue                      # left bare
		dressed += 1
		var lower := ""
		var upper := ""
		if kind < 0.36:
			upper = "glass"
			lower = "sheet" if extra < 0.45 else ""
		elif kind < 0.56:
			lower = "sheet"
			upper = "sheet" if extra < 0.3 else ""
		elif kind < 0.68:
			lower = "boards"
			upper = "boards" if extra < 0.25 else ""
		if look == "khrush2":             # its balconies are glazed already: only the parapet, and washing out on brackets
			upper = ""
			lower = "sheet" if kind < 0.3 else ("boards" if kind < 0.45 else "")
		# the parapet closed with corrugated sheet or boards
		if lower == "sheet":
			_sheet(parts, paint, face, x0, x1, y - 0.03, y + rail, out + 0.03, wall)
		elif lower == "boards":
			_planks(parts, boards, face, x0, x1, y, y + rail, out + 0.03, r, 0.12)
			for sx in [x0 - 0.015, x1 + 0.015]:
				_balc_add(parts, boards, unit, face * Transform3D(Basis.from_scale(Vector3(0.025, rail, deep)), Vector3(sx, y + rail / 2.0, wall + deep / 2.0)))
		# above it: old wooden frames, or shut up for a storeroom
		var hgt := top - (y + rail)
		if upper == "glass":
			var it := Kit.item("windows", {"size": 3.0, "axis": "x", "range": 80.0, "dirt": 0.9, "bright": 0.75, "moss": 0.0})
			if it["ok"]:
				var sz: Vector3 = it["size"]
				Kit.add(it, face * Transform3D(Basis.from_scale(Vector3(wd / sz.x, hgt / sz.y, 1.0)), Vector3(xm, y + rail, out - 0.06)))
				for sx in [x0 + 0.02, x1 - 0.02]:
					_balc_add(parts, m_wood, unit, face * Transform3D(Basis.from_scale(Vector3(0.04, hgt, deep)), Vector3(sx, y + rail + hgt / 2.0, wall + deep / 2.0)))
				_balc_add(parts, _sheet_mat(3), unit, face * Transform3D(Basis.from_scale(Vector3(wd + 0.1, 0.035, 0.16)), Vector3(xm, y + rail - 0.01, out - 0.02)))
		elif upper == "sheet":
			_sheet(parts, paint, face, x0, x1, y + rail - 0.03, top, out + 0.03, wall)
		elif upper == "boards":
			_planks(parts, boards, face, x0, x1, y + rail, top, out + 0.03, r, 0.3)
		# a washing line, inside or out on two brackets
		if upper == "" and (r.randf() < 0.6 or look == "khrush2"):
			var outside := r.randf() < 0.45 or look == "khrush2"
			var ly := y + (1.3 if outside else 1.8)
			var lz := out + 0.38 if outside else wall + deep * 0.55
			if outside:
				for sx in [x0 + 0.12, x1 - 0.12]:
					_balc_add(parts, _sheet_mat(3), unit, face * Transform3D(Basis.from_scale(Vector3(0.03, 0.03, 0.45)), Vector3(sx, ly, out + 0.2)), false)
			_balc_add(parts, rope, unit, face * Transform3D(Basis.from_scale(Vector3(wd - 0.2, 0.012, 0.012)), Vector3(xm, ly, lz)), false)
			var cx := x0 + 0.2 + r.randf_range(0.0, 0.3)
			while true:
				var cw := r.randf_range(0.3, 0.95)
				var ch := r.randf_range(0.35, 0.8)
				var k := r.randi() % LAUNDRY.size()
				var turn := r.randf_range(-0.1, 0.1)
				if cx + cw > x1 - 0.15:
					break
				_balc_add(parts, _cloth_mat(k), _cloth_mesh(), face * Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(cw, ch, 1.0)), Vector3(cx + cw / 2.0, ly - ch / 2.0 + 0.01, lz)), false)
				cx += cw + r.randf_range(0.05, 0.5)
		# junk against the wall
		if upper in ["", "glass"] and r.randf() < 0.7 and look != "khrush2":
			var used := []
			for n in 1 + r.randi() % 3:
				var e: Array = BALCONY_JUNK[r.randi() % BALCONY_JUNK.size()]
				var xr := r.randf()
				var yaw := r.randf_range(-12.0, 12.0)
				var jars := r.randf() < 0.7
				if e[0] == "skis":
					var sx := x0 + 0.3 if xr < 0.5 else x1 - 0.4
					if _clash(used, sx - 0.15, sx + 0.25):
						continue
					used.append([sx - 0.15, sx + 0.25])
					var lean := Basis(Vector3.RIGHT, -0.2) * Basis(Vector3.UP, deg_to_rad(yaw * 0.5))
					var paint2: Material = m_wood
					if xr > 0.25 and xr < 0.75:
						paint2 = Game.flat(Color(0.42, 0.14, 0.11), 0.6)
					for k in 2:
						var base := Vector3(sx + k * 0.09, y, wall + 0.42)
						_balc_add(parts, paint2, unit, face * Transform3D(lean * Basis.from_scale(Vector3(0.07, 1.75, 0.02)), base + lean * Vector3(0, 0.875, 0)), false)
					continue
				var it := Kit.item(e[0], {"size": e[1], "axis": e[2], "yaw": e[3], "range": 60.0, "shadow": false, "gi": false, "dirt": 0.7, "moss": 0.0, "sat": 0.8})
				if not it["ok"]:
					continue
				var sz: Vector3 = it["size"]
				if sz.x > wd - 0.3:
					continue
				var px := lerpf(x0 + sz.x / 2.0 + 0.1, x1 - sz.x / 2.0 - 0.1, xr)
				if _clash(used, px - sz.x / 2.0, px + sz.x / 2.0):
					continue
				used.append([px - sz.x / 2.0, px + sz.x / 2.0])
				var pz := wall + clampf(sz.z / 2.0 + 0.06, 0.1, maxf(0.1, deep - 0.05))
				Kit.add(it, face * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(px, y, pz)))
				if e[0] in ["drawers", "cardboard"] and jars:      # jars of pickles on top
					var jar := Kit.item("jar", {"size": 0.17, "axis": "y", "range": 45.0, "shadow": false, "gi": false, "dirt": 0.5, "moss": 0.0})
					for j in 2 + n % 3:
						Kit.add(jar, face * Transform3D(Basis(), Vector3(px - sz.x * 0.35 + j * 0.16, y + sz.y, pz)))
	_balc_flush(parts)
	print("[world] balconies on %s: %d found, %d dressed" % [label, keep.size(), dressed])

func _clash(used: Array, a: float, b: float) -> bool:
	for u in used:
		if a < float(u[1]) and b > float(u[0]):
			return true
	return false

## Corrugated sheet across a balcony front (from x0 to x1, y0 to y1, at z) and down both its sides back to the wall.
func _sheet(parts: Dictionary, m: Material, face: Transform3D, x0: float, x1: float, y0: float, y1: float, z: float, wall: float) -> void:
	var c := _corrugated()
	_balc_add(parts, m, c, face * Transform3D(Basis.from_scale(Vector3(x1 - x0 + 0.04, y1 - y0, 1.0)), Vector3((x0 + x1) / 2.0, y0, z)))
	for sx in [x0 - 0.02, x1 + 0.02]:
		_balc_add(parts, m, c, face * Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(z - wall, y1 - y0, 1.0)), Vector3(sx, y0, (z + wall) / 2.0)))

## Odd planks nailed across (some missing).
func _planks(parts: Dictionary, m: Material, face: Transform3D, x0: float, x1: float, y0: float, y1: float, z: float, r: RandomNumberGenerator, miss: float) -> void:
	var n := maxi(3, roundi((y1 - y0) / 0.17))
	var h := (y1 - y0) / n
	for i in n:
		var gone := r.randf() < miss
		var len := x1 - x0 + r.randf_range(0.0, 0.12)
		var dx := r.randf_range(-0.04, 0.04)
		var tilt := r.randf_range(-0.02, 0.02)
		if not gone:
			_balc_add(parts, m, _unit_box(), face * Transform3D(Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3(len, h - 0.025, 0.025)), Vector3((x0 + x1) / 2.0 + dx, y0 + (i + 0.5) * h, z)))

func _balc_add(parts: Dictionary, m: Material, mesh: Mesh, xf: Transform3D, shadow := true) -> void:
	var k := "%d|%d|%s|%s" % [m.get_instance_id(), mesh.get_instance_id(), shadow, Vector2i(floori(xf.origin.x / 16.0), floori(xf.origin.z / 16.0))]
	if not parts.has(k):
		parts[k] = {"m": m, "mesh": mesh, "shadow": shadow, "xf": []}
	parts[k]["xf"].append(xf)

## The balconies' boards, sheets and laundry: a MultiMesh for each material, every 16 m, drawn to 80 m (with the graphics settings).
func _balc_flush(parts: Dictionary) -> void:
	for k in parts:
		var e: Dictionary = parts[k]
		var xfs: Array = e["xf"]
		var origin := Vector3.ZERO
		for x in xfs:
			origin += (x as Transform3D).origin
		origin /= xfs.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = e["mesh"]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			var t: Transform3D = xfs[i]
			t.origin -= origin
			mm.set_instance_transform(i, t)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = e["m"]
		mi.position = origin
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if not e["shadow"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("range", 80.0 if e["shadow"] else 62.0)
		mi.set_meta("from", 0.0)
		mi.set_meta("pad", 8.0)
		mi.add_to_group("kit")
		Kit.fit_range(mi)
		add_child(mi)

func _unit_box() -> BoxMesh:
	if not _balc_mats.has("box"):
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		_balc_mats["box"] = bm
	return _balc_mats["box"]

## A washing-line cloth: a 1 m square hanging from its top edge (cloth.gdshader sways it).
func _cloth_mesh() -> QuadMesh:
	if not _balc_mats.has("quad"):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.subdivide_width = 3
		q.subdivide_depth = 3
		_balc_mats["quad"] = q
	return _balc_mats["quad"]

func _cloth_mat(k: int) -> Material:
	var key := "cloth%d" % k
	if not _balc_mats.has(key):
		_balc_mats[key] = Kit.cloth(LAUNDRY[k], 0.3)
	return _balc_mats[key]

## Old paint on rusty sheet metal, seen from both sides.
func _sheet_mat(k: int) -> Material:
	var key := "sheet%d" % k
	if not _balc_mats.has(key):
		var m := (Game.mat("Rust009", 1.2, SHEET_PAINT[k]) as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_balc_mats[key] = m
	return _balc_mats[key]

## A 1 x 1 m corrugated sheet standing on its lower edge, facing +z.
func _corrugated() -> ArrayMesh:
	if _corr_mesh != null:
		return _corr_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 120
	var waves := 24.0
	var amp := 0.012
	var vs := []
	for i in n + 1:
		var x := float(i) / n
		var a := TAU * waves * x
		vs.append([Vector3(x - 0.5, 0.0, amp * sin(a)), Vector3(-amp * TAU * waves * cos(a) / 3.0, 0.0, 1.0).normalized()])
	for i in n:
		var p: Array = vs[i]
		var q: Array = vs[i + 1]
		# clockwise seen from the front: top left, top right, bottom right; top left, bottom right, bottom left
		for v in [[p, 1.0], [q, 1.0], [q, 0.0], [p, 1.0], [q, 0.0], [p, 0.0]]:
			st.set_normal(v[0][1])
			st.add_vertex(v[0][0] + Vector3(0, v[1], 0))
	_corr_mesh = st.commit()
	return _corr_mesh

## Copies of a model that make a block of this size: sections side by side, each
## shortened by taking its two ends, with storeys repeated or left out.
func _floors_of(f: Dictionary, w: float, d: float, h: float) -> Array:
	var s: float = f["s"]
	var mx: Vector2 = f["x"]
	var mz: Vector2 = f["z"]
	var ground_: float = f.get("ground", 0.0)
	var fl: float = f["floor"] * s
	var base: float = (float(f["base"]) - ground_) * s
	var n0: int = f["floors"]
	var n := maxi(1, n0 + roundi((h - (float(f["roof"]) - ground_) * s) / fl))
	# [storeys up, show from y, to y]
	var rows := []
	if n == n0:
		rows = [[0, -999.0, 999.0]]
	elif n < n0:
		rows = [[0, -999.0, base + n * fl], [n - n0, base + n * fl, 999.0]]
	else:                        # all but the top storey, the middle ones again, the top
		var y := n0 - 1
		rows = [[0, -999.0, base + y * fl]]
		while y < n - 1:
			var take := mini(n0 - 2, n - 1 - y)
			rows.append([y - 1, base + y * fl, base + (y + take) * fl])
			y += take
		rows.append([n - n0, base + y * fl, 999.0])
	var full := (mx.y - mx.x) * s
	var parts_n := maxi(1, roundi(w / full) if not f.has("cut") else ceili(w / full - 0.15))
	var ws := (w + 0.1) / parts_n
	var sz := (d + 0.1) / (mz.y - mz.x)
	var out := []
	for i in parts_n:
		var mid := (i + 0.5) * ws - ws * parts_n / 2.0
		# [show from x, to x, the model's middle, stretch]
		var cols := [[-999.0, 999.0, mid, ws / full]]
		if f.has("cut") and ws < full * 0.97:
			var off := (full - ws) / 2.0
			cols = [[-999.0, mid, mid + off, 1.0], [mid, 999.0, mid - off, 1.0]]
		for c in cols:
			var sc := Vector3(s * float(c[3]), s, sz)
			for r in rows:
				var at := Vector3(float(c[2]) - (mx.x + mx.y) * 0.5 * sc.x, r[0] * fl - ground_ * s - 0.05, -(mz.x + mz.y) * 0.5 * sz)
				# a shortened section shows nothing past the neighbour it meets
				var from: float = maxf(c[0], mid - ws / 2.0 if i > 0 else -999.0)
				var to: float = minf(c[1], mid + ws / 2.0 if i < parts_n - 1 else 999.0)
				out.append([Transform3D(Basis.from_scale(sc), at), Vector4(from, to, r[1], r[2])])
	# The model's ends have no wall (a stairwell recess, 2.4 m each): where two copies meet, a void shows from the street.
	# Fill it with a third copy's stair column (the model's middle, `col`), above the ground floor, `seam` m either side of the join.
	if f.has("seam") and parts_n > 1 and not f.has("cut"):
		var sc2 := Vector3(s * ws / full, s, sz)
		for i in range(1, parts_n):
			var jx := i * ws - ws * parts_n / 2.0
			for r in rows:
				var at2 := Vector3(jx - float(f["col"]) * sc2.x, r[0] * fl - ground_ * s - 0.05, -(mz.x + mz.y) * 0.5 * sz)
				out.append([Transform3D(Basis.from_scale(sc2), at2), Vector4(jx - float(f["seam"]), jx + float(f["seam"]), maxf(float(r[1]), 3.3), r[2])])
	return out

## A whole model fitted to the building, or repeated along it.
func _whole(f: Dictionary, w: float, d: float, h: float, parts: Array, pre: Basis) -> Array:
	var bb := AABB()
	for i in parts.size():
		var pb := Kit.bounds(parts[i][0], Transform3D(pre, Vector3.ZERO) * (parts[i][1] as Transform3D))
		bb = pb if i == 0 else bb.merge(pb)
	var c := bb.get_center()
	var sc := Vector3.ONE
	var shift := 0.0
	var shiftx := 0.0
	var xs := [0.0]
	var drop := -0.05
	if f.has("fit"):
		var tall := bb.size.y
		sc = Vector3((w + 0.15) / (2.0 * float(f["wx"]) * tall), (h + 0.5) / tall, (d + 0.15) / (2.0 * float(f["wz"]) * tall))
		shift = float(f.get("shift", 0.0)) * tall * sc.z
		shiftx = float(f.get("shiftx", 0.0)) * tall * sc.x
		drop = -0.02 + float(f.get("lift", 0.0)) * sc.y
	else:
		var k: float = h / float(f["roof"])          # taller copies of the same model
		var s: float = float(f["full"]) * k / bb.size.y
		sc = Vector3(s, s, s)
		shift = float(f.get("shift", 0.0)) * k
		if f.has("tile"):
			var half_len: float = float(f["len"]) * k
			var n := maxi(1, roundi(w / (2.0 * half_len)))
			sc.x = s * (w + 0.2) / (n * 2.0 * half_len)
			xs.clear()
			for i in n:
				xs.append((i + 0.5) * w / n - w / 2.0)
	var out := []
	for x in xs:
		out.append([Transform3D(Basis.from_scale(sc), Vector3(-c.x * sc.x + x + shiftx, -bb.position.y * sc.y + drop, -c.z * sc.z + shift)), Vector4(-999, 999, -999, 999)])
	return out

## Creepers hanging down the walls.
func _ivy(b: Node3D, w: float, d: float, h: float, margin := 2.0) -> void:
	for i in int(w / 9.0):
		var size := rng.randf_range(4.0, 8.5)
		var it := Kit.item("ivy2", {"size": size, "range": 160.0, "sway": true, "moss": 0.0, "dirt": 0.4, "sat": 0.6, "bright": 0.8, "tint": Color(1.1, 1.0, 0.7)})
		var front := 1.0 if rng.randf() < 0.5 else -1.0
		var loc := Transform3D(Basis(Vector3.UP, 0.0 if front > 0.0 else PI), Vector3(rng.randf_range(-w / 2 + margin, w / 2 - margin), rng.randf_range(0.5, maxf(1.0, h * 0.45 - size)), front * (d / 2.0 + 0.2)))
		Kit.add(it, b.global_transform * loc)

func _hide_outside(b: Node3D, d: float) -> void:
	for c in b.get_children():
		# canopies would stick out of the model
		if c is MeshInstance3D and c.mesh is BoxMesh and c.position.y > 2.6 and c.position.z > d / 2.0:
			c.visible = false

func _occluder(b: Node3D, w: float, d: float, h: float) -> void:
	if h < 6.0:
		return
	var o := OccluderInstance3D.new()
	var bo := BoxOccluder3D.new()
	bo.size = Vector3(w - 2.0, h - 4.5, d - 2.0)
	o.occluder = bo
	o.position.y = 4.0 + (h - 4.5) / 2.0
	b.add_child(o)

func _buildings() -> void:
	#        centre                  w   d    h   rot  wall  label  crates  windows  doors  model
	building(Vector3(-55, 0, -61), 58.5, 11.7, 28.3, 0, m_wall, "Block 2 (9 floors)", 3, true, [-21.9, -7.3, 7.3, 21.9], "panelapt")
	building(Vector3(4, 0, -66), 45.6, 11.4, 31, 4, m_wall3, "Block 4 (9 floors)", 3, true, [-11.4, 11.4], "brick9")
	_tower(Vector3(59, 0, -66), -18, "Tower (12 floors)", 3)
	building(Vector3(-90, 0, -2), 41.6, 12.0, 17.6, 90, m_wall2, "Khrushchyovka (5 floors)", 3, true, [-13.4, 13.4], "panelka")
	building(Vector3(-38, 0, 6), 41.6, 12.0, 29.4, 90, m_wall, "Block 6 (9 floors)", 3, true, [-13.4, 13.4], "panelka")
	building(Vector3(44, 0, -22), 38.5, 11.8, 16, 0, m_wall3, "Block 8 (5 floors)", 2, true, [-8.9, 8.9], "khrush2")
	building(Vector3(45, 0, 33), 38.5, 11.8, 27.8, -90, m_wall2, "Block 10 (9 floors)", 3, true, [-8.9, 8.9], "khrush2")
	building(Vector3(8, 0, 52), 46.8, 11.7, 28.3, 180, m_wall, "Block 12 (9 floors)", 3, true, [-16.1, -7.3, 7.3, 16.1], "panelapt")
	building(Vector3(-79, 0, 73), 32.5, 12.0, 17.6, 165, m_wall3, "Block 14 (5 floors)", 2, true, [-8.9, 8.9], "panelka")
	building(Vector3(-10, 0, 84), 47.6, 12.0, 29.4, 178, m_wall2, "Block 16 (9 floors)", 3, true, [-16.4, 16.4], "panelka")
	_tower(Vector3(49, 0, 82), 12, "Tower 2 (12 floors)", 2)
	building(Vector3(-83, 0, 42), 29.25, 11, 10.8, 90, m_wall3, "School No. 2", 4, true, [-7.3, 7.3], "panelapt")
	building(Vector3(-76, 0, 14), 12, 12, 8, 90, m_wall3, "School gym", 1, true, [0.0], "oldbrick")
	building(Vector3(-73, 0, -18), 23.4, 9, 7.8, 90, m_wall2, "Kindergarten", 3, true, [-4.4, 4.4], "panelapt")
	building(Vector3(82, 0, -53), 24, 14, 4.0, -90, m_wall3, "Grocery store", 3, true, [-6.0, 6.0], "oldbrick")
	var brick := Game.mat("Bricks070", 2.2, Color(0.5, 0.4, 0.36))
	building(Vector3(81, 0, 32), 20.1, 8.4, 9, -90, brick, "Boiler house", 2, true, [0.0], "factory")
	cyl(self, Vector3(92, 23, 41), 1.6, 46.0, brick, true, 1.0)   # chimney
	building(Vector3(-10, 0, -86), 33.4, 5.7, 3.0, 0, m_concrete, "Garages (north)", 3, false, [-12.0, -4.5, 4.5, 12.0], "garageblock")
	building(Vector3(23, 0, -6), 6, 5, 4.2, 0, brick, "Transformer substation", 1, false, [0.0], "substation")
	building(Vector3(80, 0, -26), 8, 6, 3.4, -90, m_wall3, "Kiosk", 1, false, [0.0], "kiosk")
	building(Vector3(90, 0, 88), 14, 10, 4.0, -90, m_concrete, "Bus depot office", 2, true, [0.0], "oldbrick")
	building(Vector3(-95, 0, -63), 29.6, 11.8, 16, 90, m_wall3, "Block 1 (5 floors)", 2, true, [-8.9, 8.9], "khrush2")
	building(Vector3(37, 0, -53), 23.4, 11.7, 16.6, 90, m_wall2, "Block 3 (5 floors)", 2, true, [-4.4, 4.4], "panelapt")
	building(Vector3(84, 0, 0), 29.25, 11.7, 28.3, -90, m_wall, "Block 11 (9 floors)", 3, true, [-7.3, 7.3], "panelapt")
	building(Vector3(84, 0, 62), 29.25, 11.7, 16.6, -90, m_wall3, "Block 13 (5 floors)", 2, true, [-7.3, 7.3], "panelapt")
	building(Vector3(-34, 0, 112), 32.5, 12.0, 17.6, 0, m_wall, "Block 18 (5 floors)", 2, true, [-8.9, 8.9], "panelka")
	building(Vector3(-41, 0, -86), 16.8, 5.7, 3.0, 0, m_concrete, "Garages (west)", 2, false, [-5.0, 4.0], "garageblock")
	# in the outpost
	_blocked.append(Rect2(-19, -1.5, 12, 7))      # the bunker's entrance
	footprints.append([Vector3(-13.2, 0, 2), Vector2(4.2, 1.8), 0.0])
	for t in TENTS:
		footprints.append([t[0], Vector2(3.3, 3.4), deg_to_rad(t[1])])
		_blocked.append(Rect2(t[0].x - 6, t[0].z - 6, 12, 12))

## A cross-shaped tower: the rooms are in one arm, the other one is solid.
func _tower(pos: Vector3, rot: float, label: String, n: int) -> void:
	var b := building(pos, 15, 21.8, 33, rot, m_wall2, label, n, true, [0.0], "tower16")
	for sx in [-1.0, 1.0]:
		var w := CollisionShape3D.new()
		var ws := BoxShape3D.new()
		ws.size = Vector3(4.1, 33, 13.4)
		w.shape = ws
		w.position = Vector3(sx * 9.55, 16.5, 0)
		_body_for(b).add_child(w)
	footprints.append([pos, Vector2(11.6, 6.8), deg_to_rad(rot)])


# ------------------------------------------------------------ streets
func _street(a: Vector2, b: Vector2, width: float, kind: String) -> void:
	streets.append([a, b, width, kind])
	# keep trees off it (axis-aligned bounds of the strip)
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(width, width) * 0.5 - Vector2(2, 2)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(width, width) * 0.5 + Vector2(2, 2)
	_blocked.append(Rect2(lo, hi - lo))

func _streets() -> void:
	_street(Vector2(ROAD_X, -200), Vector2(ROAD_X, 200), 13.0, "drive")                 # the highway
	_street(Vector2(-104, -35), Vector2(ROAD_X - 4, -35), 7.0, "road")                  # main street
	_street(Vector2(-52, -35), Vector2(-52, 101), 7.0, "road")                          # west street
	_street(Vector2(-52, 101), Vector2(ROAD_X - 4, 101), 7.0, "road")                   # south street
	_street(Vector2(69, -35), Vector2(69, 101), 6.0, "road")                            # east lane
	# the yard's driveway: in at the north gate, along the entrances, out at the east gate
	_street(Vector2(0, -35), Vector2(0, -13), 5.0, "drive")
	_street(Vector2(2.5, -13), Vector2(-26, -13), 5.0, "drive")
	_street(Vector2(-26, -15.5), Vector2(-26, 40), 5.0, "drive")
	_street(Vector2(-28.5, 40), Vector2(33, 40), 5.0, "drive")
	_street(Vector2(33, 42.5), Vector2(33, 0), 5.0, "drive")
	_street(Vector2(30.5, 0), Vector2(69, 0), 5.0, "drive")
	_street(Vector2(-52, 66), Vector2(69, 66), 5.0, "road")
	# dirt track west into the forest
	_street(Vector2(-104, -35), Vector2(-150, -52), 5.0, "dirt")
	_street(Vector2(-150, -52), Vector2(-200, -48), 5.0, "dirt")

## Old concrete kerb stones along the streets: crooked, sunken, some missing.
func _curbs() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.18, 0.34, 0.97)
	var xf: Array[Transform3D] = []
	for s in streets:
		if s[3] == "dirt" or s[0].x == ROAD_X:
			continue
		var a: Vector2 = s[0]
		var dir: Vector2 = (s[1] - a).normalized()
		var n := Vector2(-dir.y, dir.x)
		var hw: float = s[2] / 2.0
		for side in [-1.0, 1.0]:
			var t := 0.5
			while t < a.distance_to(s[1]):
				var p: Vector2 = a + dir * t + n * side * (hw + 0.12)
				t += 1.0
				if rng.randf() < 0.1 or absf(p.x - ROAD_X) < 7.5 or _in_street(p, s):
					continue
				var y := ground.at(p.x + n.x * side * 0.9, p.y + n.y * side * 0.9)
				var bs := Basis(Vector3.UP, atan2(dir.x, dir.y) + rng.randf_range(-0.03, 0.03)) * Basis.from_euler(Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.09, 0.09)))
				xf.append(Transform3D(bs, Vector3(p.x, y - 0.13 + rng.randf_range(-0.05, 0.02), p.y)))
	_mm(xf, mesh, Game.mat("Concrete035", 1.3, Color(0.95, 0.93, 0.86)), 60.0)

func _in_street(p: Vector2, except: Array) -> bool:
	for s in streets:
		if s == except or s[3] == "dirt":
			continue
		var a: Vector2 = s[0]
		var dir: Vector2 = (s[1] - a).normalized()
		var t := (p - a).dot(dir)
		if absf((p - a).cross(dir)) < s[2] / 2.0 + 0.1 and t > -0.1 and t < a.distance_to(s[1]) + 0.1:
			return true
	return false


# ------------------------------------------------------------ what stands around
const RUSTY := {"rust": 0.45, "dirt": 0.9, "sat": 0.55, "moss": 0.7}

func _o(size: float, axis: String, extra := {}) -> Dictionary:
	var o := {"size": size, "axis": axis}
	o.merge(extra)
	return o

## One of the dead-tree models, by chance: use it with tree_o().
func dead_tree(r: RandomNumberGenerator = null) -> String:
	var f := (r if r != null else rng).randf()
	if f < 0.35: return "deadtree2"
	if f < 0.70: return "deadtree5"
	if f < 0.85: return "deadtree6"
	return "deadtree3"      # (deadtree4 is left out: its bark is nearly black)

## Options for a dead tree of the requested height: each model's own scale and how deep its roots sink.
func tree_o(model: String, size: float, extra := {}) -> Dictionary:
	var o := {"axis": "y", "size": size}
	o.merge(extra)
	# the weathering's dirt, moss and tints are for walls and cars: on bark they multiply it down to black
	o.erase("tint")
	o["dirt"] = 0.1
	o["moss"] = 0.0
	o["bright"] = float(extra.get("bright", 1.0)) * 1.15
	match model:
		"deadtree2": o["sink"] = size * 0.17      # the root flare is the lowest 17% of the model: buried, only the trunk shows
		"deadtree3":
			o["size"] = size * 0.55
			o["sink"] = size * 0.066
		"deadtree4": o["bright"] = float(extra.get("bright", 1.0)) * 1.6
		"deadtree5": o["sink"] = size * 0.05
		"deadtree6":
			o["size"] = size * 1.3
			o["sink"] = size * 0.16
	return o

## Any of the abandoned cars.
func car(pos: Vector3, yaw: float, wrecks_only := false) -> void:
	var c := {"rust": 0.4, "dirt": 1.0, "sat": 0.5, "moss": 0.9, "bright": 0.85, "hull": true}
	var intact := [["zhiguli", _o(4.15, "z", {"pick": "zhiguli_gray"}.merged(c))], ["zhiguli", _o(4.2, "z", {"pick": "zhiguli_blue"}.merged(c))],
		["zhiguli", _o(4.15, "z", {"pick": "zhiguli_green"}.merged(c))], ["zhiguli", _o(4.15, "z", {"pick": "zhiguli_red"}.merged(c))],
		["vaz2104", _o(4.1, "z", c)], ["pirozhok", _o(4.3, "x", c), 90.0], ["moskvich", _o(4.2, "z", c)], ["uaz469", _o(4.0, "x", c), 90.0]]
	var wrecks := [["wreck1", _o(4.3, "z", {"dirt": 0.6, "bright": 1.4, "sink": 0.12, "hull": true})], ["wreck2", _o(4.6, "z", {"dirt": 0.6, "sat": 0.7, "hull": true})],
		["wreck4", _o(5.0, "x", {"dirt": 0.4, "hull": true}), 90.0], ["crushedvan", _o(5.6, "x", {"dirt": 0.5, "hull": true}), 90.0]]
	put_any(wrecks if wrecks_only else intact + wrecks, pos, yaw)

func truck(pos: Vector3, yaw: float, which: int) -> void:
	var c := {"rust": 0.35, "dirt": 0.9, "sat": 0.6, "moss": 0.9, "hull": true}
	var l := [["zil131", _o(7.0, "x", c), 90.0], ["ural", _o(7.4, "z", c)], ["zil130", _o(6.7, "x", c.merged({"bright": 2.0})), 90.0],
		["btr70", _o(7.5, "z", c)], ["lazbus", _o(10.5, "z", c)], ["uaz452", _o(4.4, "z", c)]]
	for i in l.size():
		var e: Array = l[(which + i) % l.size()]
		if put(e[0], e[1], pos, yaw + (e[2] if e.size() > 2 else 0.0)) != Vector3.ZERO:
			return

func bench(pos: Vector3, yaw: float) -> void:
	put("bench", _o(2.1, "z"), pos, yaw)

func barrel(pos: Vector3) -> void:
	put_any([["barrels", _o(0.92, "y", {"pick": "barrel_OLD"})], ["barrels", _o(0.92, "y", {"pick": "barrel_YELLOW", "rust": 0.5})], ["barrels", _o(0.92, "y", {"pick": "barrel_BLUE", "rust": 0.6})], ["barrels2", _o(0.92, "y", {"rust": 0.5})]], pos, rng.randf() * 360.0)

func _outpost() -> void:
	var b := _node(Vector3.ZERO, 0, "Outpost")
	var c := ground.on(CAMP)
	if put("campfire", _o(1.9, "x", {"pick": "rock_015", "sink": 0.14, "moss": 0.1, "dirt": 0.4}), CAMP, 0, false) == Vector3.ZERO:
		for a in 10:
			var ang := a * TAU / 10.0
			box(b, c + Vector3(cos(ang) * 0.9, 0.12, sin(ang) * 0.9), Vector3(0.35, 0.25, 0.3), m_concrete, false, Vector3(0, a * 40, 0))
	put("campfire", _o(1.0, "x", {"pick": "burnt", "moss": 0.0}), CAMP, 0, false)
	fire = Fire.make()
	fire.position = c
	b.add_child(fire)
	for a in [0.5, 2.2, 4.1]:
		bench(CAMP + Vector3(cos(a) * 3.5, 0, sin(a) * 3.5), -rad_to_deg(a) + 180.0)
	var sp := CAMP + Vector3(-6, 0, -3)
	if put("cratesbarrels", _o(3.6, "x"), sp, 20) == Vector3.ZERO:
		box(b, ground.on(sp, 0.4), Vector3(1.8, 0.8, 0.9), m_wood, true, Vector3(0, 20, 0))
	for i in 3:          # (the dice again)
		rng.randf_range(-40, 40)
	for i in TENTS.size():
		_tent(TENTS[i][0], TENTS[i][1], i == 1)
	for p in [Vector3(-9, 0, -6), Vector3(-8.4, 0, -7), Vector3(14, 0, 2)]:
		barrel(CAMP + p)
	put("canister", _o(0.47, "y"), CAMP + Vector3(-4.2, 0, -2.2), 40, false)
	put("canister", _o(0.47, "y"), Vector3(6.4, 0, -8.0), 10, false)
	put("firstaid", _o(0.36, "x"), CAMP + Vector3(4.4, 0, 3.6), 20, false)
	for p in [[Vector3(6.2, 0, -10), 15.0], [Vector3(13.8, 0, -9.5), 80.0], [Vector3(-5.5, 0, 6), 5.0]]:
		put("weaponbox", _o(1.1, "x"), p[0], p[1])
		put("ammobox", _o(0.55, "x"), p[0] + Vector3(0.9, 0, 0.7), p[1] + 30.0, false)
	put("villagebench", _o(1.6, "z"), CAMP + Vector3(1, 0, -5.5), 80)
	put("pallets", _o(3.0, "x", {"low": 0.22}), Vector3(16, 0, 1), 30)      # low enough to step over
	_bunker()
	_outpost_things()
	_noticeboard()
	_direction_signs()

	# floodlights bolted onto the yard lamp posts by the gates
	for spec in [[Vector3(-5, 0, -15.5), Vector3(-8, 0, -45)], [Vector3(5, 0, -15.5), Vector3(8, 0, -45)],
			[Vector3(35.5, 0, -5), Vector3(65, 0, -8)], [Vector3(35.5, 0, 5), Vector3(65, 0, 8)]]:
		var p: Vector3 = ground.on(spec[0])
		lamp_post(spec[0], 0.0)
		var to: Vector3 = spec[1] - p
		var out := Vector3(to.x, 0, to.z).normalized()
		# a crossarm bolted to the pole, with the searchlight standing on its end
		box(b, p + Vector3(0, 8.0, 0) + out * 0.3, Vector3(0.14, 0.14, 0.9), m_metal, false, Vector3(0, rad_to_deg(atan2(out.x, out.z)), 0))
		box(b, p + Vector3(0, 7.8, 0) + out * 0.2, Vector3(0.1, 0.1, 0.55), m_metal, false, Vector3(-35, rad_to_deg(atan2(out.x, out.z)), 0))
		var at := p + Vector3(0, 8.07, 0) + out * 0.7
		var lamp := Node3D.new()
		b.add_child(lamp)
		lamp.transform = Transform3D(Basis.looking_at((spec[1] - (at + Vector3(0, 0.5, 0))).normalized(), Vector3.UP), at)
		var hull := Kit.item("floodlamp", {"size": 0.8, "axis": "y", "gi": false})
		var mat: StandardMaterial3D = null
		if hull["ok"]:
			var body := Node3D.new()                 # the model looks along +X
			body.rotation_degrees.y = 90.0
			lamp.add_child(body)
			for part in hull["parts"]:
				var mi := MeshInstance3D.new()
				mi.mesh = part[0]
				mi.transform = part[1]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				body.add_child(mi)
			# the model's lens is baked white: a dark glass disc sits on it, and glows when the lamp is lit
			mat = StandardMaterial3D.new()
			mat.albedo_color = Color(0.02, 0.025, 0.03)
			mat.roughness = 0.15
			mat.metallic = 0.3
			mat.emission = Color(0.85, 0.9, 1.0)
			mat.emission_enabled = false
			var disc := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.22
			cm.bottom_radius = 0.22
			cm.height = 0.012
			cm.radial_segments = 24
			cm.rings = 1
			disc.mesh = cm
			disc.material_override = mat
			disc.rotation_degrees.z = -90.0
			disc.position = Vector3(0.262, 0.51, -0.017)
			disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(disc)
		else:
			box(lamp, Vector3(0, 0.5, -0.2), Vector3(0.6, 0.5, 0.6), m_metal, false)
		var sl := SpotLight3D.new()
		sl.light_color = Color(0.85, 0.9, 1.0)
		sl.light_energy = 12.0
		sl.light_volumetric_fog_energy = 1.35
		sl.spot_range = 60.0
		sl.spot_angle = 40.0
		sl.shadow_enabled = true
		sl.distance_fade_enabled = true              # out in the forest its 500 shadows aren't worth drawing
		sl.distance_fade_shadow = 80.0
		sl.distance_fade_begin = 400.0
		sl.distance_fade_length = 20.0
		lamp.add_child(sl)
		sl.position = Vector3(0, 0.51, -0.3)         # just in front of the lens
		floodlights.append(sl)
		if mat != null:
			_lenses.append([sl, mat])

	_barricade(Vector2(-31.5, -18), Vector2(26, -18), [Vector2(28.2, 34.8)])     # north, gate at x = 0
	_barricade(Vector2(38.5, -16), Vector2(38.5, 14), [Vector2(12.7, 19.3)])     # east, gate at z = 0
	_barricade(Vector2(31, 47), Vector2(38.5, 47), [])                           # south-east corner
	_barricade(Vector2(-31.5, 28), Vector2(-31.5, 46), [])                       # south-west corner
	_barricade(Vector2(-31.5, 46), Vector2(-15, 46), [])
	for p in [[Vector3(-4.4, 0, -15.8), 0.0], [Vector3(4.4, 0, -15.8), 0.0], [Vector3(36.5, 0, -4.4), 90.0], [Vector3(36.5, 0, 4.4), 90.0]]:
		if put("sandbags", _o(5.0, "x", {"cells": true}), p[0], p[1]) == Vector3.ZERO:
			_solid(ground.on(p[0], 0.5), Vector3(1.8, 1.0, 0.8), Basis(Vector3.UP, deg_to_rad(p[1])))
	_blocked.append(Rect2(CAMP.x - 11, CAMP.z - 10, 24, 20))

## A big army tent you can walk into (its way in is +Z). One sleeps in it; in the medic's they bandage.
func _tent(pos: Vector3, yaw: float, medic: bool) -> void:
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), ground.on(pos))
	var it := Kit.item("medtent", _o(7.0, "x", {"pick": "Tent_High", "twosided": true, "dirt": 0.7, "sat": 0.6, "moss": 0.1, "bright": 0.8, "gi": false}))
	Kit.add(it, at)
	var sz: Vector3 = it["size"]
	var wall := func(x: float, z: float, w: float, d: float) -> void:
		_solid(at * Vector3(x, 1.2, z), Vector3(w, 2.4, d), at.basis)
	var hx := sz.x / 2.0 - 0.45
	var hz := sz.z / 2.0 - 0.45
	var way := 1.15          # half the way in
	wall.call(-hx, 0.0, 0.3, hz * 2.0)
	wall.call(hx, 0.0, 0.3, hz * 2.0)
	wall.call(0.0, -hz, hx * 2.0, 0.3)
	for s in [-1.0, 1.0]:
		wall.call(s * (way + hx) / 2.0, hz, hx - way, 0.3)
	# boards underfoot
	var n := _node(at.origin, yaw, "Tent")
	box(n, Vector3(0, 0.02, 0), Vector3(hx * 2.0, 0.06, hz * 2.0), m_wood, false)
	var stuff := [["bunkbed", 1.95, "x", -2.1, -1.2, 0.0, true], ["bunkbed", 1.95, "x", 2.1, -1.2, 0.0, true], ["sleepingbag", 1.9, "x", 0.2, -2.1, 5.0, false],
		["weaponbox", 1.1, "x", -2.2, 0.9, 80.0, true], ["backpack", 0.55, "y", 2.1, 0.8, -40.0, false], ["stool", 0.45, "y", -0.9, 0.6, 20.0, false], ["ammobox", 0.5, "x", 2.2, 1.7, 70.0, false]]
	if medic:
		stuff = [["medcab", 1.6, "y", 0.0, -2.35, 0.0, true], ["sovtable", 0.75, "y", -2.0, -2.0, 0.0, true], ["bunkbed", 1.95, "x", 2.1, -0.9, 0.0, true], ["sleepingbag", 1.9, "x", -2.0, 0.6, 85.0, false],
			["firstaid", 0.36, "x", 2.1, 1.4, -70.0, false], ["stool", 0.45, "y", -1.1, -1.5, 10.0, false], ["backpack", 0.5, "y", -2.3, 2.0, 60.0, false]]
	for e in stuff:
		var bed: bool = e[0] == "bunkbed"           # along the wall
		put(e[0], _o(e[1], e[2], {"dirt": 0.5, "moss": 0.0, "range": 30.0}.merged({"yaw": 90.0} if bed else {})), at * Vector3(e[3], 0.05, e[4]), yaw + float(e[5]) + (90.0 if bed else 0.0), e[6])
	if medic:
		put("armymedkit", _o(0.30, "x", {"dirt": 0.3, "moss": 0.0}), at * Vector3(-2.0, 0.8, -2.0), yaw + 20.0, false)
	put("lantern", _o(0.3, "y", {"dirt": 0.2, "moss": 0.0}), at * (Vector3(-0.9, 0.5, 0.6) if not medic else Vector3(-1.1, 0.5, -1.5)), yaw, false)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = 1.3
	l.omni_range = 5.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 35.0
	l.position = Vector3(0, 1.5, 0)
	n.add_child(l)

## The bunker: a concrete wedge with a steel door in the yard, a flight of
## stairs, and one big room. Ground.HOLE is cut out of the land for the stairs.
func _bunker() -> void:
	var b := _node(Vector3.ZERO, 0, "Bunker")
	b.set_meta("label", "Bunker")
	var wall := Game.mat("Concrete042C", 2.4, Color(0.62, 0.61, 0.57))
	# ---- above ground: the sides fall away to the back, with the stairs
	for z in [0.85, 3.15]:
		_wedge(b, [Vector2(-17, -0.4), Vector2(-9.25, -0.4), Vector2(-9.25, 3.0), Vector2(-17, 0.55)], z, 0.3, wall)
		box(b, Vector3(-13.2, -2.4, z), Vector3(7.7, 4.0, 0.3), wall)       # up to where the wedge begins
	box(b, Vector3(-13.0, 1.93, 2), Vector3(8.6, 0.26, 3.1), m_concrete, true, Vector3(0, 0, rad_to_deg(atan2(2.45, 7.75))))      # roof
	box(b, Vector3(-9.4, 2.66, 2), Vector3(0.5, 0.76, 3.0), wall)                 # over the door
	box(b, Vector3(-8.95, 3.06, 2), Vector3(1.1, 0.14, 3.1), m_concrete, false)
	for z in [0.62, 3.38]:                                                       # blast walls either side
		box(b, Vector3(-8.75, 0.6, z), Vector3(1.5, 1.2, 0.3), wall)
	box(b, Vector3(-9.6, -0.13, 2), Vector3(2.8, 0.31, 2.0), m_floor)            # doorstep
	# ---- stairs: a ramp to walk on, steps to look at
	# (its top edge is flush with the doorstep: a lip there would stop you like a wall)
	var fall := atan2(4.0, 6.0)
	var edge := Vector3(-10.99, 0.027, 2) - Vector3(cos(fall), sin(fall), 0) * 3.63 + Vector3(sin(fall), -cos(fall), 0) * 0.15
	box(b, edge, Vector3(7.26, 0.3, 2.0), m_floor, true, Vector3(0, 0, rad_to_deg(fall))).visible = false
	for i in 20:
		var top := -0.2 * i - 0.1
		box(b, Vector3(-11.15 - 0.3 * i, top - 0.25, 2), Vector3(0.32, 0.5, 2.0), m_floor, false)
	var rail := m_metal
	for z in [1.06, 2.94]:
		box(b, Vector3(-14, -1.05, z), Vector3(7.2, 0.05, 0.05), rail, false, Vector3(0, 0, rad_to_deg(atan2(4.0, 6.0))))
	# ---- the room
	# (they stop inside the east wall: their ends in its face flickered over the stair opening)
	box(b, Vector3(-22.075, -4.15, 2), Vector3(10.45, 0.3, 8.6), m_floor)
	box(b, Vector3(-22.075, -1.15, 2), Vector3(10.45, 0.3, 8.6), m_concrete)
	box(b, Vector3(-27.15, -2.65, 2), Vector3(0.3, 3.0, 8.6), wall)
	for z in [-2.15, 6.15]:                     # with a doorway at x = -22.4
		box(b, Vector3(-25.3, -2.65, z), Vector3(4.0, 3.0, 0.3), wall)
		box(b, Vector3(-19.1, -2.65, z), Vector3(4.8, 3.0, 0.3), wall)
		box(b, Vector3(-22.4, -1.5, z), Vector3(1.8, 0.75, 0.3), wall)
	var north := Rect2(-27.2, -7.4, 7.4, 5.1)
	var south := Rect2(-26.0, 6.3, 6.4, 4.3)
	for q in [north, south]:
		var m: Vector2 = q.get_center()
		box(b, Vector3(m.x, -4.15, m.y), Vector3(q.size.x + 0.4, 0.3, q.size.y + 0.4), m_floor)
		box(b, Vector3(m.x, -1.15, m.y), Vector3(q.size.x + 0.4, 0.3, q.size.y + 0.4), m_concrete)
		for x in [q.position.x - 0.12, q.end.x + 0.12]:
			box(b, Vector3(x, -2.65, m.y), Vector3(0.3, 3.0, q.size.y + 0.4), wall)
		box(b, Vector3(m.x, -2.65, q.position.y - 0.12 if q == north else q.end.y + 0.12), Vector3(q.size.x + 0.4, 3.0, 0.3), wall)
	interiors.bunker(b, Rect2(-27, -2, 10, 8), north, south, Vector2(-17, 2))
	for z in [-0.55, 4.55]:                      # (short of the stair walls: no face shared with them)
		box(b, Vector3(-16.85, -2.65, z), Vector3(0.3, 3.0, 2.9), wall)
	box(b, Vector3(-16.85, -0.605, 2), Vector3(0.3, 1.41, 2.0), wall)       # its underside just below the ceiling's: no shared face to flicker
	box(b, Vector3(-17.0, 0.2, 2), Vector3(0.3, 0.75, 3.0), wall)
	for x in [-19.5, -24.5]:                                                     # beams
		box(b, Vector3(x, -1.42, 2), Vector3(0.35, 0.28, 8.0), m_concrete, false)
	for z in [-1.7, 5.7]:                                                        # pipes
		for k in 2:
			var p := cyl(b, Vector3(-22, -1.65 - 0.2 * k, z), 0.07 - 0.02 * k, 10.0, m_rust, false)
			p.rotation_degrees = Vector3(0, 0, 90)
	# ---- light
	for e in [[Vector3(-19.4, -1.75, 2.4), 1.0], [Vector3(-24.2, -1.75, 2.0), 1.25], [Vector3(-14.6, -1.0, 1.13), 0.5], [Vector3(-23.4, -1.6, -4.9), 1.0], [Vector3(-22.6, -1.6, 8.5), 0.9]]:
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.14
		bulb.mesh = sm
		bulb.material_override = Game.flat(Color(1.0, 0.82, 0.5), 0.5, 5.0)
		bulb.position = e[0]
		b.add_child(bulb)
		if (e[0] as Vector3).x > -16.0:          # the stairs' lamp sits on the wall, in a steel cup
			var cup := cyl(b, (e[0] as Vector3) - Vector3(0, 0, 0.07), 0.085, 0.07, m_metal, false)
			cup.rotation_degrees = Vector3(90, 0, 0)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.52)
		l.light_energy = 2.2 * float(e[1])
		l.omni_range = 8.0
		l.omni_attenuation = 0.9
		l.shadow_enabled = e[1] > 0.6
		l.position = (e[0] as Vector3) - Vector3(0, 0.1, 0)
		b.add_child(l)
	var out := OmniLight3D.new()                                                 # over the door
	out.light_color = Color(1.0, 0.75, 0.45)
	out.light_energy = 1.6
	out.omni_range = 6.0
	out.position = Vector3(-8.7, 2.5, 2)
	b.add_child(out)
	box(b, Vector3(-9.1, 2.45, 2), Vector3(0.14, 0.1, 0.3), Game.flat(Color(1.0, 0.8, 0.5), 0.5, 4.0), false)
	# no daylight comes through the ground
	var probe := ReflectionProbe.new()
	probe.position = Vector3(-21.7, -2.65, 1.6)
	probe.size = Vector3(11.4, 3.4, 18.6)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.9, 0.85, 0.75)
	probe.ambient_color_energy = 0.10
	b.add_child(probe)
	var sign_ := Label3D.new()
	sign_.text = "УБЕЖИЩЕ №4"
	sign_.font = load("res://assets/fonts/RobotoCondensed.ttf")
	sign_.font_size = 64
	sign_.pixel_size = 0.0042
	sign_.modulate = Color(0.61, 0.56, 0.43, 0.67)
	sign_.outline_size = 0
	sign_.shaded = true
	sign_.position = Vector3(-9.14, 2.72, 2)
	sign_.rotation_degrees.y = 90
	b.add_child(sign_)
	# ---- a roof over your head
	var area := Area3D.new()
	area.name = "Shelter"
	area.collision_layer = 0
	area.collision_mask = Game.LAYER_PLAYER | Game.LAYER_NPC
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(13.0, 4.0, 8.4)
	cs.shape = sh
	area.add_child(cs)
	area.position = Vector3(-20.5, -2.6, 2)
	for q in [north, south]:
		var more := CollisionShape3D.new()
		var ms := BoxShape3D.new()
		ms.size = Vector3(q.size.x, 4.0, q.size.y + 1.0)
		more.shape = ms
		more.position = Vector3(q.get_center().x + 20.5, 0, q.get_center().y - 2.0)
		area.add_child(more)
	b.add_child(area)
	area.body_entered.connect(_shelter_in)
	area.body_exited.connect(_shelter_out)
	area.body_entered.connect(func(body: Node) -> void:      # our own people: the guns go down
		if "safe" in body:
			body.safe += 1)
	area.body_exited.connect(func(body: Node) -> void:
		if "safe" in body:
			body.safe -= 1)
	Game.shelters.append({"area": area, "node": b, "door": Vector3(-20, -4, 2), "label": "Bunker"})
	_shop()
	put("lantern", _o(0.3, "y", {"moss": 0.0}), Vector3(-19.6, -4.0, 5.0), 0, false)

## A wall with a sloping top: its outline (x, y), seen from the south.
func _wedge(parent: Node3D, outline: Array, z: float, t: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)            # flat sides
	var pts := PackedVector3Array()
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		for p in [a, c, b]:             # Godot's front faces go clockwise
			st.add_vertex(p)
	var n := outline.size()
	var f := []
	var k := []
	for o in outline:
		f.append(Vector3(o.x, o.y, z + t * 0.5))
		k.append(Vector3(o.x, o.y, z - t * 0.5))
	for i in range(1, n - 1):
		tri.call(f[0], f[i], f[i + 1])
		tri.call(k[0], k[i + 1], k[i])
	for i in n:
		var j := (i + 1) % n
		tri.call(f[j], f[i], k[i])
		tri.call(f[j], k[i], k[j])
	pts.append_array(f)
	pts.append_array(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	parent.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	_body_for(parent).add_child(cs)

## Kuzmich's counter, and what he sells. In the shop's own space he stands at
## the back (-Z) and you in front (+Z).
func _shop() -> void:
	var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-24.5, -4.0, 2.0))
	box(_node(Vector3.ZERO, 0, "Shop"), xf * Vector3(0, 0.46, 0), Vector3(0.6, 0.92, 4.2), m_wood)
	_shop_signs(xf)
	var clean := {"dirt": 0.35, "moss": 0.0, "sat": 0.9}
	#   model, size, axis, x from the middle, z from the counter's middle, turn
	for e in [["stbread", 0.24, "x", -1.75, 0.05, 20], ["kolbasa", 0.24, "x", -1.35, 0.10, 70], ["conserve", 0.10, "y", -1.05, 0.12, 0],
			["conserve", 0.10, "y", -0.92, 0.06, 40], ["conserve", 0.10, "y", -0.99, -0.06, 80], ["condmilk", 0.085, "y", -0.72, 0.1, 10],
			["condmilk", 0.085, "y", -0.61, 0.05, 200], ["nonstop", 0.14, "y", -0.45, 0.14, 0], ["nonstop", 0.14, "y", -0.36, 0.08, 120],
			["stwater", 0.24, "y", 0.62, 0.14, 0], ["stwater", 0.24, "y", 0.74, 0.10, 60], ["bandage", 0.15, "x", 0.95, 0.10, 35], ["bandage", 0.15, "x", 1.02, -0.05, -10],
			["stmedkit", 0.24, "x", 1.32, 0.05, -15], ["armymedkit", 0.30, "x", 1.75, 0.02, 180]]:
		put(e[0], _o(e[1], e[2], clean), xf * Vector3(e[3], 0.92, e[4]), e[5] + 90.0, false)
	for e in [["shelf", 1.7, "y", -2.6, 0.0, true], ["wardrobe", 1.9, "y", 2.4, 0.0, true], ["weaponbox", 1.1, "x", 3.4, 0.9, true]]:
		put(e[0], _o(e[1], e[2], {"dirt": 0.5, "moss": 0.0}), xf * Vector3(e[3], 0, -2.05 + float(e[4])), 90.0, e[5])
	put("ammobox", _o(0.5, "x", clean), xf * Vector3(-2.9, 0.73, -2.05), 100.0, false)
	put("ammobox", _o(0.5, "x", clean), xf * Vector3(-2.2, 0.73, -2.1), 80.0, false)
	put("vest", _o(0.5, "y", {"dirt": 0.5, "moss": 0.0}), xf * Vector3(3.4, 0.42, -1.15), 100.0, false, Vector3(-0.15, 0, 0))

func _outpost_things() -> void:
	put("stall", _o(3.2, "x", {"dirt": 0.6}), Vector3(17.5, 0, -8.5), -20)
	put("outhouse", _o(2.5, "y", {"dirt": 0.7}), Vector3(-25, 0, 24), 90)
	for e in [[Vector3(13.6, 0, -7.6), 0.0], [Vector3(13.9, 0, -7.3), 120.0], [Vector3(-8.2, 0, 5.6), 40.0]]:
		put("gascyl", _o(1.15, "y"), e[0], e[1])

## A wall of junk from a to b (x, z), leaving the given gaps (distances along it).
func _barricade(a: Vector2, b: Vector2, gaps: Array) -> void:
	var d := b - a
	var length := d.length()
	var dir := d / length
	var yaw := rad_to_deg(atan2(dir.x, dir.y))
	var t := 0.0
	while t < length - 0.5:
		var in_gap := false
		for g in gaps:
			if t + 0.5 > g.x and t < g.y:
				t = g.y
				in_gap = true
		if in_gap or t >= length - 0.5:
			continue
		var r := rng.randf()
		var piece := 2.6
		if r >= 0.4 and r < 0.62 and length - t > 4.4:
			piece = 4.2
		elif r >= 0.62 and r < 0.74:
			piece = 1.9
		elif r >= 0.74 and r < 0.86:
			piece = 1.5
		var m2 := a + dir * (t + piece / 2.0)
		var mid := Vector3(m2.x, 0, m2.y)
		if piece == 4.2:                     # wrecked car
			car(mid, yaw + rng.randf_range(-6, 6), true)
		elif piece == 1.9:                   # rubbish container
			if put("dumpster", _o(1.8, "x", RUSTY.merged({"low": 0.56})), mid, yaw + 90.0) == Vector3.ZERO:
				box(self, ground.on(mid, 0.65), Vector3(1.3, 1.3, 1.6), m_rust, true, Vector3(0, yaw, 0))
		elif piece == 1.5:                   # tyres
			if put_any([["tirestack", _o(1.1, "y")], ["tires", _o(1.5, "x")]], mid, rng.randf() * 360.0) == Vector3.ZERO:
				box(self, ground.on(mid, 0.6), Vector3(0.8, 1.2, 1.2), m_rust, true)
		elif r < 0.5:                        # concrete fence slab
			if put("fence_po2", _o(2.6, "x", {"dirt": 0.6, "moss": 0.9}), mid, yaw + 90.0 + rng.randf_range(-5, 5), true, Vector3(rng.randf_range(-0.09, 0.09), 0, 0)) == Vector3.ZERO:
				box(self, ground.on(mid, 1.05), Vector3(0.2, 2.2, 2.8), Game.mat("Concrete042C", 2.4, Color(0.7, 0.69, 0.65)), true, Vector3(rng.randf_range(-7, 7), yaw + rng.randf_range(-4, 4), 0))
		else:                                # sheet metal
			box(self, ground.on(mid, 0.95), Vector3(0.06, 2.0, 2.8), m_rust, true, Vector3(rng.randf_range(-10, 10), yaw, 0))
			put("pallets", _o(1.3, "x"), mid + Vector3(dir.y, 0, -dir.x) * 0.9, yaw, false)
		# A loose lower sheet, leaning into a solid section, never into a gate.
		if piece == 2.6 and int(t) % 3 == 0:
			var p := mid + Vector3(dir.y, 0, -dir.x) * -0.24
			var patch := box(self, ground.on(p, 0.61), Vector3(0.038, 1.29, 1.42), m_metal, false, Vector3(6, yaw, -16))
			patch.visibility_range_end = 42
		t += piece - 0.1

## The Pripyat lamp posts. Returns the point the wires hang from.
func lamp_post(pos: Vector3, yaw: float) -> Vector3:
	var o := {"pick": ["LightPole_01", "LightPole_02", "LightPole_03"][rng.randi() % 3], "dirt": 0.25, "moss": 0.2, "bright": 1.5, "range": 350.0, "raw": true}
	var p := ground.on(pos)
	var it := Kit.item("lightpoles", o)
	if it["ok"]:
		# the arms stick out of the model's box: stand the pole itself on the spot
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03)))
		Kit.add(it, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * lean, p))
	else:
		cyl(self, p + Vector3(0, 4.5, 0), 0.14, 9.0, m_concrete, false, 0.1)
	_solid(p + Vector3(0, 4.5, 0), Vector3(0.4, 9, 0.4))
	_lamps.append(p)
	return p + Vector3(0, 8.4, 0)

func _lamp_row(a: Vector3, b: Vector3, yaw: float, step := 30.0) -> void:
	var n := int(a.distance_to(b) / step)
	var prev := Vector3.ZERO
	for i in n + 1:
		var p := a.lerp(b, float(i) / maxi(1, n))
		if ground.kind(p.x, p.z) in ["road", "building"]:
			continue
		var top := lamp_post(p, yaw)
		if prev != Vector3.ZERO and prev.distance_to(top) < step * 1.6 and rng.randf() < 0.8:
			_wire(prev, top)
		prev = top

func _town() -> void:
	_lamp_row(Vector3(-100, 0, -40.8), Vector3(ROAD_X - 12, 0, -40.8), 180.0)
	_lamp_row(Vector3(-57.6, 0, -25), Vector3(-57.6, 0, 95), 90.0)
	_lamp_row(Vector3(73.8, 0, -28), Vector3(73.8, 0, 95), -90.0)
	_lamp_row(Vector3(-40, 0, 70.6), Vector3(62, 0, 70.6), 180.0)
	_playground(Vector3(-13, 0, 26), 5)
	_playground(Vector3(26, 0, 79), -10)
	# benches by the entrances, rubble behind the blocks
	for f in footprints:
		var half: Vector2 = f[1]
		if half.x < 12.0 or half.y > 9.0:
			continue
		var bs := Basis(Vector3.UP, f[2])
		for k in int(half.x / 8.0):
			var p: Vector3 = f[0] + bs * Vector3(rng.randf_range(-half.x + 3, half.x - 3), 0, half.y + rng.randf_range(2.6, 3.4))
			if ground.kind(p.x, p.z) == "soil" and not _near_door(p):
				bench(p, rad_to_deg(f[2]) + (90.0 if rng.randf() < 0.8 else rng.randf() * 360.0))
		for k in 2:
			var p: Vector3 = f[0] + bs * Vector3(rng.randf_range(-half.x, half.x), 0, -half.y - rng.randf_range(1.5, 5.0))
			if ground.kind(p.x, p.z) == "soil":
				_junk(p)
	for p in [Vector3(18, 0, -53), Vector3(20.2, 0, -53), Vector3(-36, 0, 46), Vector3(60, 0, 10), Vector3(-57.5, 0, 54), Vector3(73, 0, -58), Vector3(-30, 0, 70)]:
		put("dumpster", _o(1.8, "x", RUSTY.merged({"low": 0.56})), p, rng.randf_range(-12, 12) + 90.0)
	for spot in [[Vector3(-19, 0, -24.5), 90.0], [Vector3(-12, 0, -24.5), 92.0], [Vector3(14, 0, 24.5), 88.0],
			[Vector3(24.5, 0, -12), 3.0], [Vector3(-30, 0, -37.5), 88.0], [Vector3(40, 0, -32.8), 95.0], [Vector3(-49.8, 0, 30), 4.0],
			[Vector3(-54.3, 0, 88), 176.0], [Vector3(60, 0, 103), 92.0], [Vector3(71, 0, 50), -3.0], [Vector3(-88, 0, -32.5), 80.0],
			[Vector3(22, 0, -37.6), 91.0], [Vector3(-62, 0, -44), 20.0], [Vector3(58, 0, 28), 60.0], [Vector3(30, 0, 64), 88.0],
			[Vector3(-22, 0, 68.5), 93.0], [Vector3(66.8, 0, -12), 178.0], [Vector3(-66, 0, 8), 140.0], [Vector3(60, 0, -44), 35.0]]:
		car(spot[0], spot[1])
	truck(Vector3(-100, 0, 22), 8.0, 0)
	put("trolley", _o(11.0, "x", {"rust": 0.3, "dirt": 1.0, "sat": 0.45, "moss": 0.8}), Vector3(52, 0, -37.0), -3.0)
	put("busstop", _o(2.9, "y"), Vector3(22, 0, -41.6), 0.0, false)
	put("busstop2", _o(2.4, "y"), Vector3(-72, 0, -40.6), -90.0)
	put("lenin", _o(5.2, "y", {"moss": 0.6}), Vector3(-28, 0, -44.5), 0.0)
	put("billboard", _o(5.5, "y", {"dirt": 0.8}), Vector3(96, 0, -42), 200.0)
	# upright (tilting a 21 m tower to the slope lifted its legs), feet down to the lowest ground under them
	var low := INF
	for d in [Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4), Vector2.ZERO]:
		low = minf(low, ground.at(-72 + d.x, -90 + d.y))
	put("watertower", _o(21.0, "y", {"rust": 0.5, "range": 1000.0}), Vector3(-72, low - 0.12, -90), 20.0)
	put("mosaic", _o(11.0, "x", {"dirt": 0.9, "moss": 0.8}), Vector3(-14, 0, -44.0), 0.0)
	put("swingbench", _o(2.2, "y", RUSTY), Vector3(-64, 0, -6), 30.0)
	for p in [Vector3(-30, 0, -35.8), Vector3(26, 0, -34), Vector3(-51, 0, 16), Vector3(-53, 0, 70), Vector3(70, 0, 34), Vector3(12, 0, 65.5), Vector3(-26, 0, 22)]:
		put("manhole", _o(0.85, "x"), p, rng.randf() * 360.0, false, Vector3.ZERO, -0.03)
	put("claw", _o(2.6, "y", {"rust": 0.4, "dirt": 0.7}), Vector3(60, 0, 46), 30.0)
	for i in 11:
		put("rustyfence", _o(2.0, "x"), Vector3(-80.0 + i * 2.0, 0, -5.5), 0.0, i % 4 != 2)
	for i in 5:
		put("chainlink", _o(5.6, "z"), Vector3(-62.5, 0, 24.0 + i * 5.7), 0.0, i != 2)
	for i in 4:
		put("chainlink", _o(5.6, "z"), Vector3(64.0, 0, 20.0 + i * 5.7), 0.0, i != 1)
	for p in [Vector3(-108, 0, -32), Vector3(101, 0, -30), Vector3(-20, 0, -90.5), Vector3(-3, 0, 120)]:
		put("radsign2", _o(2.0, "y"), p, rng.randf() * 360.0, false)
	for i in 36:
		var p := Vector3(rng.randf_range(-98, 94), 0, rng.randf_range(-84, 104))
		if ground.kind(p.x, p.z) in ["soil", "pave"] and Vector2(p.x - CAMP.x, p.z - CAMP.z).length() > 16.0 and not _near_door(p):
			if i < 26:
				_junk(p)
			else:
				barrel(p)

## The trolleybus line down the main street: two contact wires 0.6 m apart over each lane, 5.8 m up, hung
## from cross-span wires between the lamp posts on the south pavement and concrete poles on the north one.
## Two sections have snapped and lie in the road, away from the trolleybus and the yard's gate.
## Thin and dark, nothing to bump into but the poles. Its own dice: the map stays as it was.
func _trolley_wires() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = "trolleybus line".hash()
	const SOUTH := -40.8                 # the lamp posts
	const NORTH := -29.2
	const ROAD_Z := -35.0
	var x_from := -102.0
	var x_to := ROAD_X - 6.0
	var stops := []                      # [x on the south side, a lamp post stands there]
	for p in _lamps:
		if absf(p.z - SOUTH) < 0.3 and p.x > x_from - 2.0 and p.x < x_to + 2.0:
			stops.append([p.x, true])
	stops.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if stops.is_empty() or float(stops[0][0]) - x_from > 8.0:
		stops.push_front([x_from, false])
	if float(stops[-1][0]) < x_to - 8.0:
		stops.append([x_to, false])
	var filled := []                     # no span longer than 40 m: poles of our own between
	for i in stops.size():
		if i > 0:
			var gap: float = float(stops[i][0]) - float(stops[i - 1][0])
			var n := ceili(gap / 36.0) - 1
			for k in n:
				filled.append([lerpf(stops[i - 1][0], stops[i][0], float(k + 1) / (n + 1)), false])
		filled.append(stops[i])
	var concrete := Game.mat("Concrete035", 2.0, Color(0.86, 0.85, 0.82))
	var wire: Array[Transform3D] = []
	var span_ys := []                    # the contact wires' points at each span: [[x, y, z] x4]
	var lanes := [ROAD_Z - 1.75 - 0.3, ROAD_Z - 1.75 + 0.3, ROAD_Z + 1.75 - 0.3, ROAD_Z + 1.75 + 0.3]
	for st in filled:
		var sx: float = st[0]
		if not st[1]:
			sx = _pole_spot(sx, SOUTH)
			_trolley_pole(Vector3(sx, 0, SOUTH), concrete)
		var nx := _pole_spot(sx, NORTH)
		_trolley_pole(Vector3(nx, 0, NORTH), concrete)
		var a := ground.on(Vector3(sx, 0, SOUTH)) + Vector3(0, 7.0, 0.14)
		var b := ground.on(Vector3(nx, 0, NORTH)) + Vector3(0, 7.0, -0.18)
		_sagging(a, b, 0.45, 8, 0.022, wire)
		var pts := []
		for z in lanes:
			var t: float = (z - a.z) / (b.z - a.z)
			var hang := a.lerp(b, t) - Vector3(0, 0.45 * 4.0 * t * (1.0 - t), 0)
			var p := Vector3(hang.x, ground.on(Vector3(hang.x, 0, z)).y + 5.8, z)
			wire.append(_seg(hang, p + Vector3(0, 0.05, 0), 0.014))       # the hanger
			pts.append(p)
		for k in [0, 2]:                 # the bar that holds a pair apart
			wire.append(_seg(pts[k] + Vector3(0, 0.06, -0.05), pts[k + 1] + Vector3(0, 0.06, 0.05), 0.035))
		span_ys.append(pts)
	# two spans away from the trolleybus (x 52) and the gate (x 0) have lost a wire
	var broken := {}
	for range_ in [Vector2(-96, -58), Vector2(72, 100)]:
		var options := []
		for i in span_ys.size() - 1:
			var mid := (float(span_ys[i][0].x) + float(span_ys[i + 1][0].x)) / 2.0
			if mid > range_.x and mid < range_.y:
				options.append(i)
		if not options.is_empty():
			broken[options[r.randi() % options.size()]] = r.randi() % 4
	for i in span_ys.size() - 1:
		for k in 4:
			var p: Vector3 = span_ys[i][k]
			var q: Vector3 = span_ys[i + 1][k]
			if int(broken.get(i, -1)) == k:
				var at := r.randf_range(0.35, 0.6)
				_snapped(p, q, at, r, wire)
				_snapped(q, p, 1.0 - at, r, wire)
			else:
				var slack := 0.9 if int(broken.get(i, -1)) == (k ^ 1) else 0.18       # its pair, gone slack
				_sagging(p, q, slack, 10, 0.028, wire)
	var mi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _unit_box()
	mm.instance_count = wire.size()
	for i in wire.size():
		mm.set_instance_transform(i, wire[i])
	mi.multimesh = mm
	mi.material_override = Game.flat(Color(0.07, 0.065, 0.06), 0.45)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.name = "TrolleyWires"
	add_child(mi)

## A clear spot for a pole on the pavement near x (not in a side street or a building).
func _pole_spot(x: float, z: float) -> float:
	for dx in [0.0, 3.0, -3.0, 6.0, -6.0, 9.0, -9.0]:
		if not ground.kind(x + dx, z) in ["road", "drive", "building"]:
			return x + dx
	return x

## A tapered concrete pole, 8 m tall.
func _trolley_pole(at: Vector3, m: Material) -> void:
	var p := ground.on(at)
	cyl(self, p + Vector3(0, 4.0, 0), 0.17, 8.0, m, false, 0.1).visibility_range_end = 400.0
	_solid(p + Vector3(0, 2.0, 0), Vector3(0.34, 4.0, 0.34))

## A wire from a to b sagging `sag` metres in the middle, as n thin boxes.
func _sagging(a: Vector3, b: Vector3, sag: float, n: int, thick: float, out: Array[Transform3D]) -> void:
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		out.append(_seg(prev, p, thick))
		prev = p

## A contact wire that snapped `at` of the way from its support `from` towards `to`: it droops to the road and lies along it.
func _snapped(from: Vector3, to: Vector3, at: float, r: RandomNumberGenerator, out: Array[Transform3D]) -> void:
	var dir := (to - from) * Vector3(1, 0, 1)
	var len := dir.length() * at
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0, dir.x) * r.randf_range(-0.8, 0.8)
	var down := from + dir * len * 0.45 + side
	down.y = ground.on(Vector3(down.x, 0, down.z)).y + 0.03
	var c := from + dir * len * 0.3 + Vector3(0, -0.6, 0)        # the bezier's middle point: it bends down near the support
	var prev := from
	for i in range(1, 11):
		var t := i / 10.0
		var p := from * (1.0 - t) * (1.0 - t) + c * 2.0 * (1.0 - t) * t + down * t * t
		out.append(_seg(prev, p, 0.028))
		prev = p
	var lie := len * 0.55 + 1.5                                     # then along the road, in a loose curl
	for i in range(1, 9):
		var t := i / 8.0
		var p := down + dir * lie * t + Vector3(-dir.z, 0, dir.x) * sin(t * 5.0 + at * 9.0) * 0.35
		p.y = ground.on(Vector3(p.x, 0, p.z)).y + 0.02
		out.append(_seg(prev, p, 0.028))
		prev = p

func _junk(p: Vector3) -> void:
	put_any([["bricks", _o(2.4, "x")], ["debris", _o(3.2, "x")], ["garbage", _o(2.2, "x")], ["tires", _o(1.5, "x")], ["pallets", _o(2.6, "x")]], p, rng.randf() * 360.0, false)

## Thirty years of rubbish: paper and cans everywhere, heaps where people dumped it.
func _litter() -> void:
	var o := {"range": 55.0, "shadow": false, "gi": false, "moss": 0.2, "dirt": 0.9, "sat": 0.7, "cell": 24.0}
	var small := []
	for i in 6:
		small.append(Kit.item("paper", {"loose": i < 2, "pick": "Paper_0%d" % (i + 1), "size": 0.36, "axis": "x", "bright": 0.75}.merged(o)))
	for i in [0, 1, 4, 5, 6, 7, 8]:
		small.append(Kit.item("newspapers", {"pick": "/Plane_%d/" % i if i == 0 else "/Plane_00%d_%d/" % [i, i], "size": 0.62, "axis": "x", "bright": 0.85}.merged(o)))
	for c in ["Can_01", "Can_02", "Can_03"]:
		small.append(Kit.item("cans", {"pick": c, "size": 0.12, "axis": "x", "rust": 0.5}.merged(o)))
	# (bottles are glass: smooth and shiny, not dirt-black; the lying one is 0.28 long, not across)
	small.append(Kit.item("dirtybottle", {"size": 0.28, "axis": "z", "glass": true, "dirt": 0.4}.merged(o)))
	small.append(Kit.item("bottles", {"pick": "Material_002", "size": 0.28, "axis": "z", "rot": Vector3(90, 0, 0)}.merged(o).merged({"glass": true, "dirt": 0.4}, true)))
	small.append(Kit.item("bottles", {"pick": "Material_001", "size": 0.3}.merged(o).merged({"glass": true, "dirt": 0.4}, true)))
	var bags := []
	for b in ["Plane_002", "Plane/Plane_Bag03", "Plane_004"]:
		bags.append([b, 0.62 if b != "Plane_004" else 0.45])
	var heaps := func(p: Vector3) -> void:       # a dump
		_dumps.append(Vector2(p.x, p.z))
		for k in rng.randi_range(2, 5):
			var q := p + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6))
			var b: Array = bags[rng.randi() % 3]
			put("trashbags", {"pick": b[0], "size": b[1], "range": 90.0, "dirt": 0.9, "moss": 0.4}, q, rng.randf() * 360.0, false)
		if rng.randf() < 0.6:
			put("cardboard", _o(1.7, "x", {"dirt": 0.9, "moss": 0.3}), p + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5)), rng.randf() * 360.0, false)
		if rng.randf() < 0.45:
			_big_junk(p + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)))
		for k in rng.randi_range(8, 16):
			_drop(small, p + Vector3(rng.randfn() * 1.8, 0, rng.randfn() * 1.8))
	# around the entrances and the bins
	for s in Game.shelters:
		var d: Vector3 = s["door"]
		for k in rng.randi_range(6, 12):
			_drop(small, d + Vector3(rng.randfn() * 3.5, 0, rng.randfn() * 3.5))
	for p in [Vector3(16.4, 0, -54), Vector3(22, 0, -51.5), Vector3(-37.5, 0, 44.5), Vector3(61.5, 0, 12), Vector3(-58.5, 0, 56), Vector3(74, 0, -60), Vector3(-31.5, 0, 71.5),
			Vector3(-56, 0, -30), Vector3(64, 0, 63), Vector3(-25, 0, 26), Vector3(19, 0, 40.5), Vector3(-63, 0, -49), Vector3(30, 0, -40.5), Vector3(62, 0, 98)]:
		heaps.call(p)
	# and all over the streets, most of it blown against the kerbs
	for s in streets:
		if s[3] == "dirt":
			continue
		var a: Vector2 = s[0]
		var dir: Vector2 = (s[1] - a).normalized()
		var n := Vector2(-dir.y, dir.x)
		var t := 0.0
		while t < a.distance_to(s[1]):
			t += rng.randf_range(0.3, 1.7)
			var side: float = (1.0 if rng.randf() < 0.5 else -1.0) * (s[2] / 2.0 - absf(rng.randfn()) * 0.5 if rng.randf() < 0.7 else rng.randf_range(-3.5, 3.5))
			var p: Vector2 = a + dir * t + n * side
			_drop(small, Vector3(p.x, 0, p.y))
			if rng.randf() < 0.03:
				_big_junk(Vector3(p.x, 0, p.y) + Vector3(n.x, 0, n.y) * signf(side) * 2.6)

var _dumps: Array[Vector2] = []      # trampled: little grass

## Where the camp sits and stands every day: round the fire (out past the benches), and at the radio table.
func _trodden(p: Vector2) -> bool:
	return p.distance_to(Vector2(CAMP.x, CAMP.z)) < 4.8 + sin(p.y * 2.3) * 0.4 or p.distance_to(Vector2(12.8, 4.9)) < 2.0

func _trampled(p: Vector2) -> bool:
	for d in _dumps:
		if absf(d.x - p.x) < 3.0 and absf(d.y - p.y) < 3.0 and d.distance_to(p) < 2.6 + sin(p.x * 3.1) * 0.4:
			return true
	return false

func _drop(list: Array, p: Vector3) -> void:
	if absf(p.x) > HALF - 4.0 or absf(p.z) > HALF - 4.0 or ground.kind(p.x, p.z) == "building":
		return
	var it: Dictionary = list[rng.randi() % list.size()]
	if it["ok"]:
		Kit.add(it, Transform3D(ground.slope_basis(p.x, p.z) * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.35)), ground.on(p, 0.012)))

## What people carried out of their flats and left.
func _big_junk(p: Vector3) -> void:
	if ground.kind(p.x, p.z) == "building" or _near_door(p):
		return
	put_any([["tv", _o(0.5, "y", {"dirt": 0.9})], ["mattress", _o(1.9, "x", {"dirt": 1.0})], ["brokenchair", _o(0.85, "y")], ["suitcase", _o(0.7, "x", {"dirt": 0.9})],
		["bucket", _o(0.34, "y", {"rust": 0.5})], ["pedalcar", _o(1.0, "z", {"rust": 0.5, "dirt": 0.9, "sat": 0.7})], ["bicycle", _o(1.0, "x", {"rust": 0.6})], ["cardboard", _o(1.6, "x", {"dirt": 0.9})],
		["trash", _o(2.0, "x", {"dirt": 0.6})], ["rubble1", _o(2.6, "x", {"dirt": 0.5})], ["garbage", _o(2.2, "x")]], p, rng.randf() * 360.0, false)

func _near_door(p: Vector3) -> bool:
	for s in Game.shelters:
		var door: Vector3 = s["door"]
		if Vector2(p.x - door.x, p.z - door.z).length() < 5.5:
			return true
	return false

func _playground(at: Vector3, yaw: float) -> void:
	_blocked.append(Rect2(at.x - 8, at.z - 8, 16, 16))
	put("playground", _o(6.4, "x", RUSTY), at, yaw, false)
	put("slide", _o(2.6, "y", RUSTY), at + Vector3(5.5, 0, 3.5), yaw + 20.0)
	put("carousel", _o(2.4, "x", RUSTY), at + Vector3(-5.2, 0, 4.2), yaw)
	put("swingbench", _o(2.2, "y", RUSTY), at + Vector3(-5, 0, -4), yaw + 60.0)
	bench(at + Vector3(0, 0, 7), yaw + 90.0)

# ------------------------------------------------------------ the highway
func _road() -> void:
	var trucks := [[Vector3(ROAD_X - 3, 0, -150), 2.0], [Vector3(ROAD_X + 3, 0, -118), 178.0],
		[Vector3(ROAD_X - 2, 0, -70), 25.0], [Vector3(ROAD_X + 9, 0, -20), 160.0],
		[Vector3(ROAD_X + 3, 0, 40), 181.0], [Vector3(ROAD_X - 3, 0, 72), -4.0],
		[Vector3(ROAD_X - 1, 0, 140), 70.0], [Vector3(ROAD_X + 3, 0, 160), 180.0]]
	for i in trucks.size():
		truck(trucks[i][0], trucks[i][1], i)
	for p in [Vector3(ROAD_X + 3, 0, -35), Vector3(ROAD_X - 3, 0, 100), Vector3(ROAD_X + 2, 0, 128), Vector3(ROAD_X + 4, 0, -90), Vector3(ROAD_X - 3, 0, 10)]:
		car(p, rng.randf_range(-30, 30) + 180.0 * float(rng.randi() % 2))
	for z in [-20.0, -16.0, -12.0]:
		put("jersey", _o(2.4, "z", {"moss": 0.9}), Vector3(ROAD_X + rng.randf_range(-4, 4), 0, z), rng.randf_range(-30, 30))
	put("pripyatsign", _o(11.0, "z"), Vector3(ROAD_X - 13, 0, -100), 0.0)
	for z in [[-460.0, -171.0], [171.0, 460.0]]:      # the highway beyond the map
		box(self, Vector3(ROAD_X, -0.1, (z[0] + z[1]) / 2.0), Vector3(13, 0.04, z[1] - z[0]), Game.mat("Asphalt026C", 4.7), false)

# ------------------------------------------------------------ plants
func _grow(it: Dictionary, p: Vector2, s: float) -> void:
	if it["ok"]:
		var y := ground.at(p.x, p.y) if absf(p.x) < HALF and absf(p.y) < HALF else -0.5
		Kit.place(it, Vector3(p.x, y - 0.08, p.y), rng.randf() * 360.0, s, Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04)))

## _grow() for one of the kinds in trees.gd.
func _grow_tree(k: String, p: Vector2, s: float) -> void:
	var y := ground.at(p.x, p.y) if absf(p.x) < HALF and absf(p.y) < HALF else -0.5
	var yaw := rng.randf() * 360.0
	var tilt := Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04))
	if s > 0.96 and ground.district.has_point(p) and absf(p.x) < 96 and absf(p.y) < 110:
		var root := Kit.item("roots", {"size": 1.75, "axis": "x", "sink": 0.47, "moss": 0.8, "range": 21.0, "shadow": false})
		Kit.place(root, Vector3(p.x, y, p.y), yaw, s)
		Settle.note("roots", Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(p.x, y, p.y)), Vector3(1.4, 0.3, 1.2), true)
	Trees.plant(k, Transform3D((Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_euler(tilt)).scaled_local(Vector3.ONE * s), Vector3(p.x, y - 0.08, p.y)))

func _atlas_tree(id: String, h: float, dist := 1000.0) -> Dictionary:
	return Kit.item("treepack", {"pick": "Background_Tree_Atlas%s/" % id, "size": h, "range": dist, "moss": 0.0, "dirt": 0.2, "sat": 0.8, "bright": 1.35, "sway": true, "gi": false, "shadow": h > 5.0})

func _vegetation() -> void:
	var leaf := {"sway": true, "gi": false, "moss": 0.0, "dirt": 0.25, "sat": 0.75}
	var birch := ["yard1", "yard2", "yard4"]
	var shrubs := [_atlas_tree("_009", 3.2, 90.0), _atlas_tree("_010", 1.6, 90.0), _atlas_tree("_011", 1.4, 90.0), _atlas_tree("_012", 1.7, 90.0)]
	var bush := Kit.item("bush", {"size": 1.5, "range": 90.0}.merged(leaf))
	if bush["ok"]:
		shrubs.append(bush)

	# trees in the yards: thirty years of self-sown birch
	var dist := ground.district
	var planted := 0
	var tries := 0
	while planted < 150 and tries < 6000:
		tries += 1
		var p := Vector2(rng.randf_range(dist.position.x, dist.end.x), rng.randf_range(dist.position.y, dist.end.y))
		if not _free(p) or (YARD.grow(-3).has_point(p) and rng.randf() < 0.75):
			continue
		planted += 1
		var r := rng.randf()
		_grow_tree(birch[rng.randi() % 3] if r < 0.78 else "yardpine", p, rng.randf_range(0.75, 1.15))
		_trunk_shape(p, 0.22, 6.0)
		for k in rng.randi_range(1, 3):
			var q := p + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
			if ground.kind(q.x, q.y) == "soil":
				_grow(shrubs[rng.randi() % shrubs.size()], q, rng.randf_range(0.6, 1.1))
	# bushes against the walls
	for f in footprints:
		var half: Vector2 = f[1]
		var bs := Basis(Vector3.UP, f[2])
		for k in int((half.x + half.y) / 2.2):
			var sx := 1.0 if rng.randf() < 0.5 else -1.0
			var loc := Vector3(rng.randf_range(-half.x, half.x), 0, sx * (half.y + rng.randf_range(0.7, 1.8)))
			if rng.randf() < 0.3:
				loc = Vector3(sx * (half.x + rng.randf_range(0.7, 1.6)), 0, rng.randf_range(-half.y, half.y))
			var q: Vector3 = f[0] + bs * loc
			if ground.kind(q.x, q.z) == "soil" and not _near_door(q):
				_grow(shrubs[rng.randi() % shrubs.size()], Vector2(q.x, q.z), rng.randf_range(0.5, 1.0))

	var near_opts := {"cell": 16.0, "tint": Color(0.95, 1.0, 0.85), "bright": 0.85}.merged(leaf, false)
	var pairs := ["fir", "fir", "pine", "noble", "pine"]
	var leafy := ["birch1", "birch3", "maple", "oak"]
	var scrub := []
	for e in [["ConiferousShrub", 2.6], ["DeciduousShrub_", 2.4], ["Coniferous Sapling", 2.6], ["RaspberryShrub", 1.7], ["HollyShrub", 1.6]]:
		scrub.append(Kit.item("forestpack", {"pick": e[0], "size": e[1], "fade": 70.0, "shadow": true}.merged(near_opts)))
	var rocks := []
	for e in [["BoulderMossyLarge", 1.5], ["BoulderOutcropMossyMedium", 1.6]]:
		rocks.append(Kit.item("forestpack", {"pick": e[0], "size": e[1], "range": 90.0, "moss": 1.0, "bright": 0.7}))

	# the forest
	var n := 0
	var step := 5.0
	var x := -330.0
	while x < 330.0:
		var z := -330.0
		while z < 330.0:
			var p := Vector2(x + rng.randf_range(-2.3, 2.3), z + rng.randf_range(-2.3, 2.3))
			var out := maxf(absf(p.x), absf(p.y))
			z += step if out < HALF + 20.0 else step * 1.35
			var wobble := 4.0 + 8.0 * (0.5 + 0.5 * sin(p.x * 0.045 + 1.3) * cos(p.y * 0.06 - 0.4))
			if dist.grow(-wobble).has_point(p) or not _free(p):
				continue
			var edge := maxf(maxf(dist.position.x - p.x, p.x - dist.end.x), maxf(dist.position.y - p.y, p.y - dist.end.y))
			if edge < 10.0 and rng.randf() < 0.45:
				continue
			n += 1
			var r := rng.randf()
			if r > 0.6 and r < 0.64 and edge < 40.0:
				_grow_tree("yardpine" if r < 0.62 else birch[rng.randi() % 3], p, rng.randf_range(0.7, 1.25))
			else:
				var kind: String = leafy[rng.randi() % 4] if r > 0.64 else pairs[rng.randi() % 5]
				var y := ground.at(p.x, p.y) if out < HALF else -0.5
				var sc := rng.randf_range(0.7, 1.25)
				var tf := Transform3D((Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04)))).scaled_local(Vector3.ONE * sc), Vector3(p.x, y - 0.1, p.y))
				Trees.plant(kind, tf, out < HALF + 130.0)
			if out < HALF:
				_trunk_shape(p, 0.28, 6.0)
				if edge < 45.0 and rng.randf() < 0.07 and ground.kind(p.x, p.y + 2.5) == "soil":
					put_any([["fallentree", _o(5.0, "z", {"moss": 1.0, "sink": 0.12})], ["stump", _o(1.6, "x", {"moss": 1.0})], ["deadtree2", tree_o("deadtree2", 7.0)]], Vector3(p.x, 0, p.y + 2.5), rng.randf() * 360.0, false)
				if edge < 70.0 and rng.randf() < 0.22:
					_grow(scrub[rng.randi() % scrub.size()], p + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)), rng.randf_range(0.6, 1.2))
				if edge < 70.0 and rng.randf() < 0.035:
					_grow(rocks[rng.randi() % 2], p + Vector2(2.2, -1.5), rng.randf_range(0.5, 1.2))
				if edge < 45.0 and rng.randf() < 0.6:
					_grow(shrubs[rng.randi() % shrubs.size()], p + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)), rng.randf_range(0.6, 1.2))
		x += step
	# dead trees that the radiation left standing
	for k in 14:
		var q := Vector2(rng.randf_range(dist.position.x, dist.end.x), rng.randf_range(dist.position.y, dist.end.y))
		if _free(q):
			var _t := dead_tree(rng)
			put(_t, tree_o(_t, rng.randi_range(5, 8) * 1.0), Vector3(q.x, 0, q.y), rng.randf() * 360.0, false)
	print("[world] trees: ", n + planted)
	await _stage(0.75, "Walking through the forest")
	_grass(leaf)

func _grass(leaf: Dictionary) -> void:
	var low := []
	var high := []
	var weeds := []
	var g := {"shadow": false, "gi": false, "grass": true, "bright": 1.0}.merged(leaf)
	for k in ["Grass main aged/", "Grass main aged_001/", "Grass main dry/", "Grass main dry_001/", "Grass main dry_002/", "Grass main fresh_001/"]:
		low.append(Kit.item("grasspack", {"pick": k, "size": 0.42, "range": 44.0}.merged(g)))
	for k in ["Grass tall high/", "Grass tall high_001/", "Grass tall high_002/", "Grass tall low/", "Grass tall low_001/"]:
		high.append(Kit.item("grasspack", {"pick": k, "size": 0.95 if "high" in k else 0.6, "range": 60.0}.merged(g)))
	for k in ["tall_bush_2", "tall_bush_4", "Medium_bush_1", "Medium_bush_3"]:
		high.append(Kit.item("tallgrass", {"pick": k, "size": 1.25 if "tall" in k else 0.75, "range": 60.0}.merged(g)))
	for k in ["Lactuca_001", "Lactuca_002", "Dandelion_001", "Plantain_002", "Dandelion_003"]:
		weeds.append(Kit.item("undergrowth", {"pick": k, "range": 32.0}.merged(g)))
	var fern := Kit.item("fern", {"size": 0.7, "range": 50.0}.merged(g).merged({"bright": 0.42, "sat": 0.6}, true))
	var patch := FastNoiseLite.new()
	patch.seed = 3
	patch.frequency = 0.045
	var area := ground.district.grow(34.0)
	var deep := ground.district.grow(34.0)
	area = Rect2(-HALF, -HALF, HALF * 2, HALF * 2)
	var count := 0
	var was := 0
	var mine := 0
	_site_grass_prepare(low, high, weeds, fern)
	var z := area.position.y
	while z < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var cell := 0.2025
			if not deep.has_point(Vector2(x, z)):
				x += 0.9          # deep in the forest: ferns, further apart
				cell = 0.6075
			var px := x + rng.randf_range(-0.5, 0.5)
			var pz := z + rng.randf_range(-0.5, 0.5)
			x += 0.45
			var kind := ground.kind(px, pz)
			if kind == "building":
				continue
			var v := patch.get_noise_2d(px, pz)
			var r := rng.randf()
			if kind == "road" or kind == "pave":
				continue          # done below, in patches
			# (the dice are cast the same way whatever grows here, so the rest of the world keeps its layout)
			var it: Dictionary = {}
			if kind == "dirt":
				if r <= 0.18:
					it = low[rng.randi() % low.size()]
			elif not ground.district.has_point(Vector2(px, pz)):
				if r <= 0.28:
					it = fern if r < 0.12 and fern["ok"] else (high[rng.randi() % high.size()] if v > 0.1 else low[rng.randi() % low.size()])
			elif not (r > 0.86 or (r > 0.12 and _trampled(Vector2(px, pz)))):
				var tall := 0.2 + v * 1.1
				if YARD.has_point(Vector2(px, pz)):
					tall -= 0.25
				it = high[rng.randi() % high.size()] if rng.randf() < tall else (weeds[rng.randi() % weeds.size()] if r < 0.07 else low[rng.randi() % low.size()])
			var tf := Transform3D()
			if not it.is_empty() and it["ok"]:
				tf = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.6)), Vector3(px, ground.at(px, pz) - 0.03, pz))
			# the outland places have plants of their own (a bog, ruins, a railway)
			var own := _site_tuft(px, pz, v, kind, cell)
			if own >= 0:
				count += own
				mine += own
				if not it.is_empty() and it["ok"] and not (r > 0.12 and _trodden(Vector2(px, pz))):
					was += 1          # (what the forest's own would have been: for the log)
				continue
			if it.is_empty() or not it["ok"]:
				continue
			if r > 0.12 and _trodden(Vector2(px, pz)):
				continue
			count += 1
			Kit.add(it, tf)
		z += 0.45
	var young := _site_saplings()
	print("[world] outland places: %d plants where the forest's own were %d, %d young birch, %d pools on the bog" % [mine, was, young, _gpools.size()])
	# on asphalt and pavements plants come up in clumps, each in its own patch of soil
	for k in 5200:
		var c := Vector2(rng.randf_range(area.position.x, area.end.x + 10.0), rng.randf_range(area.position.y, area.end.y))
		var kd := ground.kind(c.x, c.y)
		if kd != "road" and kd != "pave":
			continue
		var mid := kd == "road" and ground.kind(c.x + 1.6, c.y) == "road" and ground.kind(c.x - 1.6, c.y) == "road" and ground.kind(c.x, c.y + 1.6) == "road" and ground.kind(c.x, c.y - 1.6) == "road"
		if rng.randf() > (0.16 if mid else 0.75) + maxf(0.0, patch.get_noise_2d(c.x, c.y)) * 0.5:
			continue        # mostly along the kerbs
		var rad := rng.randf_range(0.35, 0.95)
		ground.paint_tuft(c.x, c.y, rad * 1.35)
		for j in rng.randi_range(4, 6 + int(rad * 9.0)):
			var q := c + Vector2.from_angle(rng.randf() * TAU) * rad * sqrt(rng.randf()) * 0.75
			var it: Dictionary = weeds[rng.randi() % weeds.size()] if rng.randf() < 0.12 else (high[rng.randi() % high.size()] if rng.randf() < 0.15 else low[rng.randi() % low.size()])
			if it["ok"]:
				count += 1
				Kit.add(it, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.25)), Vector3(q.x, ground.at(q.x, q.y) - 0.03, q.y)))
	print("[world] grass: ", count)

# ---- the ground cover of the outland places (outlands.gd): a bog round the church, weeds round
# ruins, young birch along the camp's alleys, a bare railway bed. Own dice, apart from the map's.
var _gr := RandomNumberGenerator.new()
var _gp := {}                 # name: [Kit items]
var _gwalls: Array = []       # [centre, half size, yaw] of the places' buildings: weeds crowd their walls
var _gpools: Array = []       # [centre, radius] of the bog's black water

func _site_grass_prepare(low: Array, high: Array, weeds: Array, fern: Dictionary) -> void:
	_gr.seed = 52117
	var g := {"shadow": false, "gi": false, "grass": true, "sway": true, "moss": 0.0, "dirt": 0.25, "sat": 0.75, "bright": 1.0}
	var one := func(model: String, o: Dictionary) -> Dictionary: return Kit.item(model, g.merged(o, true))
	var ok := func(l: Array) -> Array: return l.filter(func(it: Dictionary) -> bool: return it["ok"])
	_gp = {
		"low": low, "high": high, "weeds": weeds,
		"fresh": ok.call([low[5], low[0]]),
		"dry": ok.call([low[2], low[3], low[4], one.call("grasspack", {"pick": "Grass tall low/", "size": 0.55, "range": 50.0, "tint": Color(1.0, 0.88, 0.62)})]),
		# the bog: sedge in tussocks, long wet blades, rushes and cattails at the water
		"sedge": ok.call([one.call("vegpack", {"pick": "/6/", "size": 0.7, "range": 50.0, "tint": Color(0.82, 0.95, 0.66)}),
			one.call("vegpack", {"pick": "/8/", "size": 0.75, "range": 50.0, "tint": Color(0.8, 0.92, 0.62)})]),
		"tussock": ok.call([one.call("vegpack", {"pick": "/10/", "size": 0.8, "range": 55.0, "tint": Color(0.9, 0.9, 0.62), "sat": 0.7})]),
		"wet": ok.call([one.call("vegpack", {"pick": "/11/", "size": 0.75, "range": 50.0, "tint": Color(0.7, 0.92, 0.6), "sat": 0.85})]),
		"rush": ok.call([one.call("reeds", {"size": 1.5, "range": 60.0, "tint": Color(0.62, 0.74, 0.48)}),
			one.call("cattail", {"size": 1.8, "range": 60.0, "tint": Color(0.85, 0.9, 0.75)})]),
		# round ruins: nettle (a tall leafy stalk), burdock (big broad leaves), willowherb (tall stalks gone pink)
		"nettle": ok.call([one.call("undergrowth", {"pick": "Lactuca_001", "size": 1.05, "range": 50.0, "tint": Color(0.5, 0.62, 0.4), "bright": 0.55}),
			one.call("undergrowth", {"pick": "Lactuca_003", "size": 0.9, "range": 50.0, "tint": Color(0.48, 0.6, 0.38), "bright": 0.55})]),
		"burdock": ok.call([one.call("undergrowth", {"pick": "Plantain_002", "size": 0.7, "range": 50.0, "tint": Color(0.52, 0.62, 0.42), "bright": 0.6}),
			one.call("undergrowth", {"pick": "Plantain_004", "size": 0.6, "range": 50.0, "tint": Color(0.5, 0.6, 0.4), "bright": 0.6})]),
		"willow": ok.call([one.call("vegpack", {"pick": "/9/", "size": 1.35, "range": 60.0, "tint": Color(1.45, 0.62, 1.05), "sat": 1.05}),
			one.call("undergrowth", {"pick": "Lactuca_002", "size": 1.25, "range": 60.0, "tint": Color(0.7, 0.5, 0.55), "sat": 0.9, "bright": 0.6})]),
	}
	for k in ["fresh", "dry"]:
		if (_gp[k] as Array).is_empty():
			_gp[k] = low
	for k in ["sedge", "tussock", "wet", "nettle", "burdock", "willow"]:
		if (_gp[k] as Array).is_empty():
			_gp[k] = high          # (a model missing: tall grass stands in)
	if (_gp["rush"] as Array).is_empty():
		_gp["rush"] = high
	# the walls the weeds grow against
	_gwalls.clear()
	_gpools.clear()
	if not outlands:
		return                          # the trip to the plant has no outland places
	for f in footprints:
		if _site_at(Vector2(f[0].x, f[0].z))[0] != "":
			_gwalls.append([Vector2(f[0].x, f[0].z), f[1], f[2]])
	# the bog's water (outlands.CHURCH_POOLS: x, z, radius, depth): nothing grows in it, rushes and sedge round it
	_gpools.clear()
	var ch: Vector3 = outlands.CHURCH
	for e in outlands.CHURCH_POOLS:
		_gpools.append([Vector2(e.x, e.y), e.z])
	_bog_ground(ch)

## A darker, mossy floor on the bog: big soft stains (the world's own dice for stains are left as they were).
func _bog_ground(ch: Vector3) -> void:
	var keep := rh.state
	for k in 14:
		var a := _gr.randf() * TAU
		var d := sqrt(_gr.randf()) * 36.0
		var q := Vector3(ch.x + cos(a) * d, 0, ch.z + sin(a) * d * 0.85)
		var col := Color(0.045, 0.06, 0.03, 0.5) if k % 3 else Color(0.07, 0.075, 0.035, 0.42)      # moss, and here and there sedge-brown
		_patch(q, _gr.randf_range(7.0, 12.0), col, 0.0, 0.03)
	rh.state = keep

## Which outland place a spot belongs to and how much (1 inside, fading to 0 over ~10 m at its edge).
func _site_at(p: Vector2) -> Array:
	if not outlands:
		return ["", 0.0]
	var ch: Vector3 = outlands.CHURCH
	var cp: Vector3 = outlands.CAMP
	var rail: float = outlands.RAIL_X
	var d := p.distance_to(Vector2(ch.x, ch.z))
	if d < 50.0:
		return ["bog", 1.0 - smoothstep(34.0, 48.0, d)]
	var e := maxf(absf(p.x - cp.x), absf(p.y - cp.z))
	if e < 56.0:
		return ["camp", 1.0 - smoothstep(42.0, 54.0, e)]
	if absf(p.x - rail) < 11.0:
		return ["rail", 1.0]
	var t := Geometry2D.get_closest_point_to_segment(p, Vector2(-72, 140), Vector2(-136, 210)).distance_to(p)
	if t < 34.0:
		return ["village", 1.0 - smoothstep(22.0, 32.0, t)]
	var yard := Rect2(44, -134, 29, 30)
	if yard.grow(10.0).has_point(p):
		var out := maxf(maxf(yard.position.x - p.x, p.x - yard.end.x), maxf(yard.position.y - p.y, p.y - yard.end.y))
		return ["pump", 1.0 - smoothstep(2.0, 10.0, out)]
	if p.x > 57.0 and p.x < 70.0 and p.y > -252.0 and p.y < -134.0:
		return ["strip", 1.0 - smoothstep(4.0, 6.5, absf(p.x - 63.5))]
	return ["", 0.0]

## Metres to the nearest wall of the places' buildings.
func _site_wall(p: Vector2) -> float:
	var best := 99.0
	for w in _gwalls:
		var c: Vector2 = w[0]
		if absf(c.x - p.x) > 30.0 or absf(c.y - p.y) > 30.0:
			continue
		var l := (p - c).rotated(w[2])
		var h: Vector2 = w[1]
		best = minf(best, Vector2(maxf(absf(l.x) - h.x, 0.0), maxf(absf(l.y) - h.y, 0.0)).length())
	return best

## The plants at one spot of an outland place: how many it planted, or -1 where the forest's own grow.
func _site_tuft(x: float, z: float, v: float, kind: String, cell: float) -> int:
	var p := Vector2(x, z)
	var s: Array = _site_at(p)
	if s[0] == "" or _gr.randf() > s[1]:
		return -1
	var site: String = s[0]
	var want := 0.45                    # plants a square metre (the forest's ~0.46)
	var pick := "fresh"
	var size := _gr.randf_range(0.8, 1.35)
	var r := _gr.randf()
	var wall := _site_wall(p)
	if site == "rail":
		var off := absf(x - float(outlands.RAIL_X))
		if off < 4.6:
			return 0                    # the ballast: nothing
		want = 0.32 if off < 8.5 else 0.4
		pick = "dry" if r < 0.62 else ("burdock" if r < 0.74 else ("nettle" if r < 0.84 else "high"))
	elif site == "bog" and wall > 3.0 and p.distance_to(Vector2(outlands.CHURCH.x + 22.0, outlands.CHURCH.z)) > 8.0:
		if outlands._church_on_walk(p, 1.0):
			return 0                    # the boardwalks' planks
		for w in _gpools:
			var dd: float = p.distance_to(w[0]) / float(w[1])
			if dd < 0.8:
				return 0                # black water
			if dd < 1.3:
				want = 1.0
				pick = "rush" if r < 0.55 else ("wet" if r < 0.85 else "sedge")
				break
		if pick == "fresh":
			want = 0.6 + maxf(v, 0.0) * 0.5
			pick = "sedge" if r < 0.34 else ("tussock" if r < 0.52 else ("wet" if r < 0.82 else ("rush" if r < 0.86 else "fresh")))
		size = _gr.randf_range(0.75, 1.3)
	elif site == "strip":
		if Rect2(61.2, -248.4, 4.6, 8.4).has_point(p):
			return 0                    # the hatch's collar and the steps down (outlands.gd _coll_hatch)
		pick = "high" if r < 0.45 else ("nettle" if r < 0.58 else ("fresh" if r < 0.85 else "low"))
	else:
		# ruins: weeds crowd the walls, willowherb comes up in drifts, tall grass the rest
		var near := 1.0 - smoothstep(0.5, 6.0, wall)
		want = 0.45 + 0.9 * near
		var edge := site == "camp" and _site_alley(x, z)
		if edge:
			want = 0.95                 # the alleys' edges: tall grass
			pick = "high" if r < 0.7 else ("willow" if r < 0.8 else "low")
		elif near > 0.3:
			pick = "nettle" if r < 0.32 else ("burdock" if r < 0.52 else ("willow" if r < 0.66 else ("high" if r < 0.9 else "weeds")))
		elif v > 0.22 and r < 0.55:
			pick = "willow"
		else:
			pick = "high" if r < 0.42 else ("low" if r < 0.74 else ("nettle" if r < 0.86 else ("burdock" if r < 0.92 else "weeds")))
	want *= maxf(1.0, 0.28 / cell / 0.46)  # (nearer the district the forest's own grow thicker, and so do these)
	if kind == "dirt":
		want *= 0.3 if wall > 2.0 else 0.8   # trodden ground: a few tufts
		if pick == "willow" or pick == "high":
			pick = "low"
	if _gr.randf() > want * cell:
		return 0
	var l: Array = _gp[pick]
	var it: Dictionary = l[_gr.randi() % l.size()]
	if not it["ok"]:
		return 0
	var q := p + Vector2(_gr.randf_range(-0.2, 0.2), _gr.randf_range(-0.2, 0.2))
	Kit.add(it, Transform3D(Basis(Vector3.UP, _gr.randf() * TAU).scaled(Vector3.ONE * size), Vector3(q.x, ground.at(q.x, q.y) - 0.03, q.y)))
	return 1

## A soil spot by one of the camp's asphalt alleys.
func _site_alley(x: float, z: float) -> bool:
	for o in [Vector2(2.0, 0), Vector2(-2.0, 0), Vector2(0, 2.0), Vector2(0, -2.0)]:
		if ground.kind(x + o.x, z + o.y) == "road":
			return true
	return false

## Young birch along the camp's alleys, a step back from the asphalt.
func _site_saplings() -> int:
	if not outlands:
		return 0
	var cp: Vector3 = outlands.CAMP
	var kinds := [Kit.item("forestpack", {"pick": "/Birch1_", "size": 3.6, "fade": 70.0, "shadow": true, "cell": 16.0, "sway": true, "gi": false, "sat": 0.8}),
		Kit.item("forestpack", {"pick": "/Birch3_", "size": 2.8, "fade": 70.0, "shadow": true, "cell": 16.0, "sway": true, "gi": false, "sat": 0.8}),
		Kit.item("forestpack", {"pick": "DeciduousSapling", "size": 2.2, "fade": 70.0, "shadow": true, "cell": 16.0, "sway": true, "gi": false, "sat": 0.8})]
	var n := 0
	for a in outlands._alleys():
		var from: Vector2 = Vector2(cp.x, cp.z) + a[0]
		var to: Vector2 = Vector2(cp.x, cp.z) + a[1]
		var dir := (to - from).normalized()
		var side := Vector2(-dir.y, dir.x)
		var t := _gr.randf_range(1.0, 5.0)
		while t < from.distance_to(to):
			var q: Vector2 = from + dir * t + side * (1.0 if _gr.randf() < 0.5 else -1.0) * _gr.randf_range(2.6, 4.2)
			t += _gr.randf_range(4.0, 9.0)
			var it: Dictionary = kinds[_gr.randi() % kinds.size()]
			if not it["ok"] or ground.kind(q.x, q.y) != "soil" or _site_wall(q) < 1.5 or _near_door(Vector3(q.x, 0, q.y)):
				continue
			Kit.place(it, Vector3(q.x, ground.at(q.x, q.y) - 0.08, q.y), _gr.randf() * 360.0, _gr.randf_range(0.7, 1.15), Vector3(_gr.randf_range(-0.05, 0.05), 0, _gr.randf_range(-0.05, 0.05)))
			n += 1
	return n

## Trunks far out in the forest (past NAV_TREES m) stand in a body of their own, outside this
## node: they stop you and the mutants, but the navmesh doesn't cut a hole for each of them
## (thousands of holes are more than one Recast mesh can hold).
const NAV_TREES := 160.0
var _far_trunks: StaticBody3D

func _trunk_shape(p: Vector2, r: float, h: float) -> void:
	if maxf(absf(p.x), absf(p.y)) > NAV_TREES:
		if _far_trunks == null:
			_far_trunks = StaticBody3D.new()
			_far_trunks.name = "FarTrunks"
			_far_trunks.collision_layer = _body.collision_layer
			_far_trunks.collision_mask = 0
			get_parent().add_child.call_deferred(_far_trunks)
		var fc := CollisionShape3D.new()
		var fs := CylinderShape3D.new()
		fs.radius = r
		fs.height = h
		fc.shape = fs
		fc.position = Vector3(p.x, h / 2.0 + ground.at(p.x, p.y), p.y)
		_far_trunks.add_child(fc)
		return
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	col.shape = sh
	col.position = Vector3(p.x, h / 2.0 + ground.at(p.x, p.y), p.y)
	_body.add_child(col)


# ------------------------------------------------------------ the world beyond
# Segments (pylon steel, wires, pipes) are collected into a few MultiMeshes.
var _steel: Array[Transform3D] = []
var _wires: Array[Transform3D] = []
var _pipes: Array[Transform3D] = []
var _pipe_supports: Array[Transform3D] = []

func _seg(a: Vector3, b: Vector3, t: float) -> Transform3D:
	var y := b - a
	var len := y.length()
	if len < 0.001:
		return Transform3D(Basis().scaled(Vector3(t, 0.001, t)), a)
	var yn := y / len
	var ref := Vector3.UP if absf(yn.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x := ref.cross(yn).normalized()
	var z := x.cross(yn).normalized()
	return Transform3D(Basis(x * t, yn * len, z * t), (a + b) * 0.5)

func _distant() -> void:
	# keep the forest off the power-line corridor, the heating main and the far plain
	_blocked.append(Rect2(-700, 136, 1400, 30))        # power-line corridor (south)
	_blocked.append(Rect2(ROAD_X + 4, 24, 600, 12))     # heating main heading east
	# boggy clearings that open sight-lines to the NPP (south-east) and Pripyat (north)
	for i in 7:
		var t := i / 6.0
		var p := Vector2(115, 128).lerp(Vector2(330, 310), t)
		_blocked.append(Rect2(p - Vector2(24, 24), Vector2(48, 48)))
		var q := Vector2(-25, -118).lerp(Vector2(-30, -330), t)
		_blocked.append(Rect2(q - Vector2(22, 22), Vector2(44, 44)))
	_npp(Vector3(560, 0, 450))
	_pripyat(Vector3(-40, 0, -440))
	_duga(Vector3(-1050, 0, 260))
	_power_line()
	_heating_pipes()
	_flush_segments()

func _npp(c: Vector3) -> void:
	var n := _node(c, rad_to_deg(atan2(-c.x, -c.z)), "ChernobylNPP")
	var it := Kit.item("npp", {"size": 640.0, "axis": "x", "yaw": 90.0, "range": 1000.0, "dirt": 0.5, "moss": 0.0, "sat": 0.7, "bright": 2.2})
	if it["ok"]:
		Kit.add(it, Transform3D(n.transform.basis, c + Vector3(0, -4, 0)))
	# unfinished cooling towers of units 5 and 6
	# (hyperboloid shells, stained concrete, their tops left ragged where the building stopped)
	_cooling_tower(n, Vector3(330, 0, -170), 150.0, 62.0, 0.0)
	_cooling_tower(n, Vector3(450, 0, -170), 150.0, 62.0, 0.42)
	# Soviet lattice tower cranes over the unfinished units (KB-674), rusted
	var crane := Kit.item("crane_kb674", {"size": 104.0, "axis": "y", "range": 4000.0, "dirt": 0.5, "moss": 0.0, "sat": 0.6, "bright": 1.3})
	for c2 in [[Vector3(300, 0, -110), 75.0], [Vector3(392, 0, -96), 130.0]]:
		if crane["ok"]:
			Kit.add(crane, Transform3D(n.transform.basis * Basis(Vector3.UP, deg_to_rad(c2[1])), n.transform * (c2[0] as Vector3)))
	_npp_grounds(n)

## What stands round the plant, so it doesn't rise out of an empty plain: a concrete apron with
## workshop halls, a switchyard and a stack on it, and the forest closing in all round, except a
## low bog along the sight-line from the district (so the plant still shows from the camp).
func _npp_grounds(n: Node3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1986
	var tf := n.transform
	var site := Rect2(-380, -280, 920, 520)          # the plant's own ground, in its frame (the front rows of halls at +z)
	# the apron: weathered concrete under the whole site
	var apron := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = site.size
	apron.mesh = pm
	apron.material_override = Game.mat("Concrete035", 14.0, Color(0.52, 0.5, 0.47))
	apron.position = Vector3(site.get_center().x, -0.42, site.get_center().y)
	apron.visibility_range_end = 4000.0
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(apron)
	# halls, stores and offices along the roads of the site, in front of and beside the main block
	var walls := [Game.mat("Concrete035", 8.0, Color(0.62, 0.6, 0.56)), Game.mat("Concrete035", 8.0, Color(0.45, 0.44, 0.42)), Game.mat("Concrete035", 8.0, Color(0.7, 0.66, 0.6))]
	var roof := Game.mat("Concrete035", 10.0, Color(0.25, 0.25, 0.25))
	var spots: Array = []
	for i in 38:
		var p := Vector2(r.randf_range(site.position.x + 20, site.end.x - 20), r.randf_range(site.position.y + 15, site.end.y - 10))
		if p.y > -120 and p.y < 90 and p.x > -330 and p.x < 330:          # the main block itself
			continue
		if p.y > 95:          # the front rows are the halls below
			continue
		var w := r.randf_range(18.0, 70.0)
		var d := r.randf_range(12.0, 30.0)
		var h := r.randf_range(6.0, 22.0) if r.randf() < 0.8 else r.randf_range(25.0, 34.0)
		var clash := false
		for s in spots:
			if absf(p.x - s[0].x) < (w + s[1]) * 0.5 + 8.0 and absf(p.y - s[0].y) < (d + s[2]) * 0.5 + 8.0:
				clash = true
		if clash:
			continue
		spots.append([p, w, d])
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		b.mesh = bm
		b.material_override = walls[r.randi() % walls.size()]
		b.position = Vector3(p.x, h * 0.5 - 0.5, p.y)
		b.rotation.y = (PI * 0.5 if r.randf() < 0.3 else 0.0)
		b.visibility_range_end = 4000.0
		n.add_child(b)
		var top := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(w + 0.8, 0.8, d + 0.8)
		top.mesh = tm
		top.material_override = roof
		top.position = Vector3(0, h * 0.5 + 0.4, 0)
		top.visibility_range_end = 4000.0
		b.add_child(top)
	# the ventilation stack of the second stage: a pipe striped red and white at the top, inside a
	# tapering square lattice truss; and a lower boiler-house chimney
	_vent_stack(n, Vector3(360, 0, 60), 150.0)
	_steel.append(_seg(tf * Vector3(-420, 0, 40), tf * Vector3(-420, 70, 40), 3.0))
	# low halls, stores and workshops out in front of the main block and along its sides
	var packs := [["warehouses3", 105.0], ["halls3", 125.0], ["workshall", 115.0]]
	var lows := [[Vector3(-300, 0, 128), 0, 8.0], [Vector3(-170, 0, 136), 1, -4.0], [Vector3(-40, 0, 128), 2, 0.0],
		[Vector3(95, 0, 132), 0, 182.0], [Vector3(225, 0, 126), 1, 3.0], [Vector3(360, 0, 134), 2, 90.0],
		[Vector3(480, 0, 120), 0, 87.0],
		[Vector3(-330, 0, 205), 1, 2.0], [Vector3(-200, 0, 212), 2, 178.0], [Vector3(-70, 0, 200), 0, -3.0],
		[Vector3(60, 0, 210), 1, 90.0], [Vector3(190, 0, 204), 0, 1.0], [Vector3(320, 0, 214), 1, 176.0], [Vector3(450, 0, 200), 2, 4.0],
		[Vector3(-360, 0, -200), 1, 90.0], [Vector3(500, 0, -40), 2, 0.0], [Vector3(-250, 0, -230), 0, 2.0]]
	for lw in lows:
		var pk: Array = packs[lw[1]]
		var it := Kit.item(pk[0], {"size": pk[1], "axis": "x", "range": 4000.0, "dirt": 0.7, "moss": 0.1, "sat": 0.5, "bright": 0.85})
		if it["ok"]:
			Kit.add(it, Transform3D(tf.basis * Basis(Vector3.UP, deg_to_rad(lw[2])), tf * (lw[0] as Vector3) + Vector3(0, -0.4, 0)))
	# the switchyard: rows of lattice towers beside the site, the lines leaving it
	var pylon := Kit.item("lattice500", {"size": 24.0, "axis": "y", "range": 4000.0, "dirt": 0.5, "moss": 0.0, "sat": 0.4, "bright": 0.7})
	for i in 7:
		for j in 3:
			var a := Vector3(-560 + i * 26.0, 0, -60 + j * 40.0)
			if pylon["ok"]:
				Kit.add(pylon, Transform3D(tf.basis, tf * a))
			else:
				_steel.append(_seg(tf * a, tf * (a + Vector3(0, 22, 0)), 1.2))
	# the forest round it
	var kinds := ["fir", "pine", "pine", "noble", "birch1", "birch3", "maple", "oak"]
	var line_a := Vector2(115, 128)
	var line_b := Vector2(n.position.x, n.position.z)
	var planted := 0
	var x := -1000.0
	while x < 1000.0:
		var z := -900.0
		while z < 800.0:
			var lp := Vector2(x + r.randf_range(-6, 6), z + r.randf_range(-6, 6))
			z += 11.0
			if site.grow(25.0).has_point(lp):
				continue
			var w3 := tf * Vector3(lp.x, 0, lp.y)
			var wp := Vector2(w3.x, w3.z)
			if maxf(absf(wp.x), absf(wp.y)) < 335.0:          # the district's forest is already there
				continue
			# thinner far out, patchy all through
			if r.randf() < 0.25 + 0.4 * smoothstep(400.0, 1000.0, lp.length()) or sin(wp.x * 0.013 + 1.0) * cos(wp.y * 0.011) > 0.55:
				continue
			var bog := Geometry2D.get_closest_point_to_segment(wp, line_a, line_b).distance_to(wp) < 70.0
			var sc := r.randf_range(0.8, 1.3)
			if bog:
				if r.randf() < 0.75:
					continue
				sc *= 0.45          # stunted birch and pine in the wet ground
			var k: String = kinds[r.randi() % kinds.size()] if not bog else ["birch1", "pine"][r.randi() % 2]
			Trees.plant(k, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w3.x, -0.6, w3.z)), false)
			planted += 1
		x += 11.0
	print("[world] trees round the plant: ", planted)

## The plant's ventilation stack: a pipe, its top third in red and white bands, inside a square
## lattice truss that narrows as it rises (corner legs, rings, crossed braces on every face, a
## platform at the top), with red lamps for aircraft.
func _vent_stack(n: Node3D, at: Vector3, h: float) -> void:
	var tf := n.transform
	var pipe_r := 3.2
	var bands := 9
	var white := Game.mat("Concrete035", 6.0, Color(0.78, 0.76, 0.72))
	var red: StandardMaterial3D = Game.mat("Concrete035", 6.0, Color(0.55, 0.12, 0.08)).duplicate()
	var low_h := h * 0.62
	var parts := [[0.0, low_h, white]]
	for i in bands:
		var a := low_h + (h - low_h) * float(i) / bands
		parts.append([a, (h - low_h) / bands, red if i % 2 == 0 else white])
	for p in parts:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = pipe_r
		cm.bottom_radius = pipe_r
		cm.height = p[1]
		cm.radial_segments = 20
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = p[2]
		mi.visibility_range_end = 4000.0
		mi.position = at + Vector3(0, float(p[0]) + float(p[1]) * 0.5, 0)
		n.add_child(mi)
	# the truss: half-width w(y) from 13 m at the foot to 5 m at the top
	var w := func(y: float) -> float: return lerpf(13.0, 5.0, y / h)
	var levels := 14
	var corner := func(c: int, y: float) -> Vector3:
		var s: float = w.call(y)
		return at + Vector3(s * (1 if c == 0 or c == 3 else -1), y, s * (1 if c < 2 else -1))
	for c in 4:
		_steel.append(_seg(tf * corner.call(c, 0.0), tf * corner.call(c, h), 0.9))
	for l in levels:
		var y0 := h * float(l) / levels
		var y1 := h * float(l + 1) / levels
		for c in 4:
			var d := (c + 1) % 4
			_steel.append(_seg(tf * corner.call(c, y1), tf * corner.call(d, y1), 0.5))          # a ring
			_steel.append(_seg(tf * corner.call(c, y0), tf * corner.call(d, y1), 0.3))          # crossed braces
			_steel.append(_seg(tf * corner.call(d, y0), tf * corner.call(c, y1), 0.3))
			if l % 3 == 2:          # struts in to the pipe
				_steel.append(_seg(tf * corner.call(c, y1), tf * (at + Vector3(0, y1, 0)), 0.25))
	var lamp := StandardMaterial3D.new()
	lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color = Color(1.0, 0.12, 0.06)
	var bulb := SphereMesh.new()
	bulb.radius = 0.9
	bulb.height = 1.8
	for y in [h + 0.8, h * 0.66]:
		for c in 4:
			var b := MeshInstance3D.new()
			b.mesh = bulb
			b.material_override = lamp
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b.visibility_range_end = 4000.0
			b.position = corner.call(c, y)
			n.add_child(b)

## A cooling tower: a hyperboloid shell (wide at the foot, narrowest about three quarters up, flared
## at the lip), in stained concrete with rain streaks down it. `cut` is how much of the top is missing,
## ragged and uneven, as at the unfinished units 5 and 6.
func _cooling_tower(parent: Node3D, at: Vector3, h: float, r: float, cut: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 64
	var rings := 28
	var waist := 0.76
	var radius := func(k: float) -> float:
		# a hyperbola: r(k) = waist radius * sqrt(1 + ((k - waist) / a)^2)
		var rw := r * 0.58
		var a := waist / sqrt(pow(r / rw, 2.0) - 1.0)
		return rw * sqrt(1.0 + pow((k - waist) / a, 2.0))
	var top_k := func(i: int) -> float:
		if cut <= 0.0:
			return 1.0
		var ang := float(i) / seg * TAU
		var ragged := 0.5 + 0.3 * sin(ang * 3.0 + 1.3) + 0.2 * sin(ang * 11.0 + 0.4) + 0.12 * sin(ang * 23.0)
		return 1.0 - cut * (0.65 + 0.35 * ragged)
	for side in 2:            # outside, then the inside facing in
		for i in seg:
			for j in rings:
				var quad := []
				for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var top: float = top_k.call(c[0] % seg)
					var k: float = float(c[1]) / rings * top
					var ang := float(c[0]) / seg * TAU
					var rr: float = radius.call(k) * (1.0 if side == 0 else 0.985)
					var p := at + Vector3(cos(ang) * rr, k * h, sin(ang) * rr)
					# darker at the foot and in streaks under the lip where the rain runs
					var streak := 0.5 + 0.5 * sin(ang * 37.0) * sin(ang * 13.0 + 2.0)
					var shade := lerpf(0.55, 1.0, smoothstep(0.0, 0.35, k)) * lerpf(1.0, 0.72, streak * smoothstep(0.4, 1.0, k))
					if side == 1:
						shade *= 0.5
					quad.append([p, Color(shade, shade, shade * 0.97), Vector2(ang * r / 8.0, k * h / 8.0)])
				var order := [0, 1, 2, 0, 2, 3] if side == 0 else [0, 2, 1, 0, 3, 2]
				for o in order:
					st.set_color(quad[o][1])
					st.set_uv(quad[o][2])
					st.add_vertex(quad[o][0])
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: StandardMaterial3D = Game.mat("Concrete035", 8.0, Color(0.78, 0.76, 0.72)).duplicate()
	m.uv1_triplanar = false
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	mi.visibility_range_end = 4000.0
	parent.add_child(mi)
	# red obstruction lamps round the rim: what you see of the plant at night
	var lamp := StandardMaterial3D.new()
	lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color = Color(1.0, 0.12, 0.06)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.1, 0.04)
	lamp.emission_energy_multiplier = 6.0
	var bulb := SphereMesh.new()
	bulb.radius = 1.1
	bulb.height = 2.2
	for i in 4:
		var ang := (float(i) / 4.0 + 0.125) * TAU
		var k: float = top_k.call(int(float(i) / 4.0 * seg + seg / 8.0) % seg)
		var b := MeshInstance3D.new()
		b.mesh = bulb
		b.material_override = lamp
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visibility_range_end = 4000.0
		b.position = at + Vector3(cos(ang) * float(radius.call(k)), k * h + 1.0, sin(ang) * float(radius.call(k)))
		parent.add_child(b)

func _pripyat(c: Vector3) -> void:
	var mats := [m_wall, m_wall2, m_wall3]
	var spots := [[Vector3(-230, 0, -20), 60.0, 50.5, 0.0], [Vector3(-130, 0, 40), 18.0, 49.5, 10.0], [Vector3(90, 0, 30), 18.0, 49.5, -5.0],
		[Vector3(170, 0, -10), 70.0, 28.5, 0.0], [Vector3(-60, 0, 90), 50.0, 28.5, 0.0], [Vector3(260, 0, 70), 18.0, 49.5, 0.0],
		[Vector3(-330, 0, 60), 18.0, 49.5, 20.0], [Vector3(170, 0, 150), 60.0, 37.5, 0.0]]
	for i in spots.size():
		var s: Array = spots[i]
		var b := _node(c + s[0], s[3], "PripyatBlock")
		box(b, Vector3(0, s[2] / 2.0, 0), Vector3(s[1], s[2], 16), mats[i % 3], false)
		_windows(b, s[1], 16, s[2], 0.0, false)
	var wheel := Kit.item("ferris_src", {"size": 36.0, "range": 1000.0, "dirt": 0.3})
	if wheel["ok"]:
		Kit.add(wheel, Transform3D(Basis(Vector3.UP, 0.26), c + Vector3(20, 0, -40)))

func _duga(c: Vector3) -> void:
	var yaw := atan2(-c.x, -c.z)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var length := 480.0
	for i in 41:
		var p := c + right * (-length / 2 + i * length / 40.0)
		_steel.append(_seg(p, p + Vector3(0, 140 if i % 4 != 0 else 150, 0), 1.6))
	for k in 11:
		var y := 12.0 + k * 12.5
		_steel.append(_seg(c - right * length / 2 + Vector3(0, y, 0), c + right * length / 2 + Vector3(0, y, 0), 0.9))
	for i in 20:   # rear bracing
		var p := c + right * (-length / 2 + (i + 0.5) * length / 20.0)
		_steel.append(_seg(p - fwd * 60.0, p + Vector3(0, 120, 0), 0.7))

func _power_line() -> void:
	var z := 150.0
	var prev_tips: Array = []
	var x := -680.0
	while x <= 720.0:
		var base := Vector3(x, 0, z + 4.0 * sin(x * 0.01))
		var tips := _pylon(base)
		if not prev_tips.is_empty():
			for k in tips.size():
				_wire(prev_tips[k], tips[k])
		prev_tips = tips
		if absf(base.x) < HALF and absf(base.z) < HALF:
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(7, 30, 7)
			cs.shape = sh
			cs.position = base + Vector3(0, 15, 0)
			_body.add_child(cs)
		x += 70.0

func _pylon(b: Vector3) -> Array:
	var h := 34.0
	var p := ground.on(b) if absf(b.x) < HALF and absf(b.z) < HALF else b + Vector3(0, -0.5, 0)
	var it := Kit.item("pylon", {"size": h, "yaw": 90.0, "range": 1000.0, "dirt": 0.5, "moss": 0.0})
	if it["ok"]:
		Kit.add(it, Transform3D(Basis(), p))
	return [p + Vector3(0, 14.6, -11.8), p + Vector3(0, 14.6, 11.8), p + Vector3(0, 23.4, -8.4), p + Vector3(0, 23.4, 8.4)]

func _wire(a: Vector3, b: Vector3) -> void:
	var n := 6
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, 4.0 * 4.0 * t * (1.0 - t), 0)   # sag
		_wires.append(_seg(prev, p, 0.05))
		prev = p

func _heating_pipes() -> void:
	var lo := 1.0
	var hi := 6.0
	# east: from the boiler house, over the highway, into the forest
	_pipe_run([Vector3(89.5, lo, 30), Vector3(ROAD_X - 8, lo, 30), Vector3(ROAD_X - 8, hi, 30), Vector3(ROAD_X + 8, hi, 30), Vector3(ROAD_X + 8, lo, 30), Vector3(185, lo, 30), Vector3(720, lo, 30)], Vector3(0, 0, 1))
	# west: to Block 10, over the east lane
	_pipe_run([Vector3(76.5, lo, 37), Vector3(74, lo, 37), Vector3(74, hi, 37), Vector3(64, hi, 37), Vector3(64, lo, 37), Vector3(52, lo, 37)], Vector3(0, 0, 1))

func _pipe_run(pts: Array, side: Vector3) -> void:
	for off in [-0.6, 0.6]:
		for i in pts.size() - 1:
			_pipes.append(_seg(pts[i] + side * off, pts[i + 1] + side * off, 0.42))
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := a.distance_to(b)
		var flat := absf(a.y - b.y) < 0.01
		var steps := int(d / 7.0)
		for k in steps + 1:
			var p := a.lerp(b, float(k) / maxf(1, steps))
			if flat:
				_pipe_supports.append(Transform3D(Basis().scaled(Vector3(0.6, p.y - 0.35, 2.2)), Vector3(p.x, (p.y - 0.35) / 2.0, p.z)))
			elif k == 0:
				_pipe_supports.append(Transform3D(Basis().scaled(Vector3(0.6, maxf(a.y, b.y), 0.6)), Vector3(p.x, maxf(a.y, b.y) / 2.0, p.z) - side * 1.6))
		# collision for low runs inside the play area (raised runs are overhead)
		if flat and a.y < 2.0:
			var mid := (a + b) * 0.5
			if absf(mid.x) < HALF + 40:
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				var along_x := absf(b.x - a.x) > absf(b.z - a.z)
				sh.size = Vector3(absf(b.x - a.x) + 0.9 if along_x else 2.2, a.y + 0.45, absf(b.z - a.z) + 0.9 if not along_x else 2.2)
				cs.shape = sh
				cs.position = Vector3(mid.x, (a.y + 0.45) / 2.0, mid.z)
				_body.add_child(cs)

func _flush_segments() -> void:
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	_mm(_steel, unit, Game.flat(Color(0.32, 0.33, 0.33), 0.6))
	_mm(_wires, unit, Game.flat(Color(0.08, 0.08, 0.08), 0.5))
	var pipe_mesh := _cyl_mesh(1.0, 1.0, 1.0)
	pipe_mesh.radial_segments = 10
	_mm(_pipes, pipe_mesh, Game.flat(Color(0.62, 0.6, 0.55), 0.7))
	_mm(_pipe_supports, unit, m_concrete)

func _free(p: Vector2, margin := 0.0) -> bool:
	for r in _blocked:
		if r.grow(margin).has_point(p):
			return false
	for e in _ragged:
		var r: Rect2 = e[0]
		if r.grow(margin).has_point(p):
			var depth := minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.y - r.position.y, r.end.y - p.y)) + margin
			if depth > float(e[1]) * ragged_edge(p):
				return false
	return true

## 0..1, slowly over the ground: how far the forest reaches into a clearing here (see _ragged).
static func ragged_edge(p: Vector2) -> float:
	return clampf(0.5 + 0.32 * sin(p.x * 0.23 + p.y * 0.07) * cos(p.y * 0.19 - p.x * 0.05) + 0.2 * sin((p.x - p.y) * 0.11), 0.0, 1.0)

func _cyl_mesh(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 8
	m.rings = 1
	return m

func _mm(xf: Array[Transform3D], mesh: Mesh, m: Material, cell := 0.0) -> void:
	var groups := {}
	for x in xf:
		var k := Vector2i(int(floorf(x.origin.x / cell)), int(floorf(x.origin.z / cell))) if cell > 0.0 else Vector2i.ZERO
		if not groups.has(k):
			groups[k] = []
		groups[k].append(x)
	for k in groups:
		var g: Array = groups[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = g.size()
		for i in g.size():
			mm.set_instance_transform(i, g[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		add_child(mi)

func _bounds() -> void:
	for s in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(2, 40, HALF * 2) if s.x != 0 else Vector3(HALF * 2, 40, 2)
		cs.shape = sh
		cs.position = s * (HALF + 1) + Vector3(0, 20, 0)
		_body.add_child(cs)



# ------------------------------------------------------------ the campaign: places and changes
func _process(delta: float) -> void:
	_time += delta
	for sign_ in _signs:
		var gust := sin(_time * 1.3 + sign_.position.x * 0.35 + sign_.position.z * 0.27)
		sign_.rotation.x = 0.05 + Game.wind * (0.25 * gust + 0.05 * sin(_time * 4.1))
	for e in _lenses:          # the searchlight glass follows its lamp (switched, boosted)
		var sl: SpotLight3D = e[0]
		var m: StandardMaterial3D = e[1]
		var on: bool = sl.is_visible_in_tree() and sl.light_energy > 0.05
		if m.emission_enabled != on:
			m.emission_enabled = on
		if on:
			m.emission_energy_multiplier = sl.light_energy * 0.3
	for e in _flicker:         # the lab's bad lamps
		var l: Light3D = e[0]
		var k := clampf(0.8 + 0.3 * sin(_time * 21.0 + float(e[2])) * sin(_time * 6.3 + float(e[2]) * 1.7), 0.1, 1.0)
		if fmod(_time * 0.31 + float(e[2]), 1.0) > 0.94:
			k = 0.05
		l.light_energy = float(e[1]) * k
	_poll -= delta
	if _poll <= 0.0:           # a loaded game sets the day and the barricades after the map is built
		_poll = 1.0
		if _time >= _next_flight:
			_next_flight = _time + 83.0
			_scatter()
		if Game.day > _camp_built:
			grow_camp(Game.day)
		if int(Game.upg["fence"]) != _boards_level:
			board_windows(int(Game.upg["fence"]))

func _place(id: String, pos: Vector3, label: String, r: float, rad := 0.0) -> void:
	var d := {"pos": pos, "label": label, "r": r}
	if rad > 0.0:
		d["rad"] = rad
	Game.places[id] = d
	if not _mine.has(id):
		_mine.append(id)

## A path with no cap on the polygons searched (the default 4096 doesn't reach the outlands), for the tests.
func far_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = get_world_3d().navigation_map
	q.start_position = from
	q.target_position = to
	q.path_search_max_polygons = 0
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	return res.path

## One line for each of these places: where it is and whether the navmesh leads there from the camp.
func check_places() -> Array[String]:
	var out: Array[String] = []
	var map := get_world_3d().navigation_map
	var from := Game.camp if Game.camp != Vector3.ZERO else CAMP
	for id in _mine:
		var p: Vector3 = Game.places[id]["pos"]
		var q := NavigationPathQueryParameters3D.new()     # (no cap on the polygons searched: the far places are more than the default 4096 away)
		q.map = map
		q.start_position = from
		q.target_position = p
		q.path_search_max_polygons = 0
		var res := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(q, res)
		var path := res.path
		var off := 999.0
		if not path.is_empty():
			var e: Vector3 = path[-1]
			off = Vector2(e.x - p.x, e.z - p.z).length() if absf(e.y - p.y) < 1.6 else 998.0       # (a floor above or below is not "there")
		out.append("%s %s r=%.0f: %s" % [id, p, Game.places[id]["r"], "reachable" if off <= 2.0 else "NOT reachable (path ends %.1f m away at %s, %d points)" % [off, (path[-1] as Vector3).snapped(Vector3.ONE * 0.1) if not path.is_empty() else Vector3.INF, path.size()]])
	return out

## A soft-edged stain on the ground (it follows the land).
func _patch(c: Vector3, r: float, col: Color, glow := 0.0, up := 0.07) -> void:
	var rings := 6
	var segs := 24
	var jag: Array[float] = []
	for j in segs:
		jag.append(rh.randf_range(0.8, 1.15))
	var pts: Array[Vector3] = []
	for k in rings + 1:
		for j in segs:
			var a := TAU * j / segs
			var rr := r * float(k) / rings * (jag[j] if k > 0 else 1.0)
			var x := c.x + cos(a) * rr
			var z := c.z + sin(a) * rr
			pts.append(Vector3(x, ground.at(x, z) + up, z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in rings:
		for j in segs:
			var j2 := (j + 1) % segs
			var i00 := k * segs + j
			var i01 := k * segs + j2
			var i10 := (k + 1) * segs + j
			var i11 := (k + 1) * segs + j2
			for i in [i00, i10, i11, i00, i11, i01]:
				var f := float(i) / segs
				st.set_color(Color(col.r, col.g, col.b, col.a * (1.0 - pow(floorf(f) / rings, 2.0))))
				st.add_vertex(pts[i])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(col.r, col.g, col.b)
		m.emission_energy_multiplier = glow
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## A plate to look at, and to stand on if `solid`.
func _slab(c: Vector3, size: Vector3, bs: Basis, m: Material, solid := true, show := true) -> void:
	if show:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = m
		mi.transform = Transform3D(bs, c)
		add_child(mi)
	if solid:
		_solid(c, size, bs)

## A sloped walkway from a to b (its top edge runs through them), `w` wide, with treads. Walk up it.
## `solid`: concrete steps you see instead of the ramp (it stays, hidden, to walk on);
## otherwise thin treads on it, as on steel stairs.
func _ramp(a: Vector3, b: Vector3, w: float, m: Material, steps: int, rails := true, solid := false) -> void:
	var d := b - a
	var len := d.length()
	var dir := d / len
	var bs := Basis.looking_at(-dir, Vector3.UP)
	var side := bs.x
	var yaw := Basis.looking_at(-Vector3(dir.x, 0, dir.z).normalized(), Vector3.UP)
	_slab((a + b) / 2.0 - bs.y * 0.15, Vector3(w, 0.3, len + 0.3), bs, m, true, false)     # walked on, never seen
	var treads: Array[Transform3D] = []
	var run := Vector2(d.x, d.z).length() / steps
	var rise := absf(d.y) / steps
	for i in steps:
		var hi := maxf(a.y, b.y) - rise * (i if d.y < 0.0 else steps - 1 - i)      # each step's top: the ramp at its upper edge
		var p := a + d * ((i + 0.5) / steps)
		if solid:                    # deep enough to hide what is under it
			p.y = hi - (rise + 0.4) / 2.0
			treads.append(Transform3D(yaw * Basis.from_scale(Vector3(w, rise + 0.4, run + 0.01)), p))
		else:                        # open steel treads: a flat plate with a lip, air between them
			p.y = hi - 0.025
			treads.append(Transform3D(yaw * Basis.from_scale(Vector3(w - 0.14, 0.05, run + 0.04)), p))
	_mm(treads, BoxMesh.new(), m)
	if not solid:                    # the two stringers the treads sit between
		for s in [-1.0, 1.0]:
			_slab((a + b) / 2.0 + side * s * (w / 2.0 - 0.04) - bs.y * 0.12, Vector3(0.06, 0.26, len + 0.2), bs, m, false)
	if rails:
		for s in [-1.0, 1.0]:
			var top: Vector3 = (a + b) / 2.0 + side * s * (w / 2.0 - 0.04) + Vector3(0, 0.95, 0)
			_slab(top, Vector3(0.04, 0.04, len), bs, m_metal, false)
			for t in [0.02, 0.5, 0.98]:
				_slab(a + d * t + side * s * (w / 2.0 - 0.04) + Vector3(0, 0.47, 0), Vector3(0.04, 0.95, 0.04), Basis(), m_metal, false)

## Take a hole out of the land, in whole metres: what you walk on and what you see.
func _cut_land(hole: Rect2) -> void:
	var inside := func(a: Vector3, b: Vector3, c: Vector3) -> bool:
		return hole.has_point(Vector2((a.x + b.x + c.x) / 3.0, (a.z + b.z + c.z) / 3.0))
	for body in get_children():
		if not (body is StaticBody3D) or body == _body or body.get_child_count() == 0 or not (body.get_child(0) is CollisionShape3D):
			continue
		var sh := (body.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D
		if sh == null:
			continue
		var faces := sh.get_faces()
		var row := (Ground.N - 1) * 6
		var lo := maxi(0, (int(hole.position.y) + Ground.HALF) * row - 60)      # (the bunker's hole shifts it a little)
		var hi := mini(faces.size(), (int(hole.end.y) + Ground.HALF) * row)
		var out := faces.slice(0, lo)
		for i in range(lo, hi, 3):
			if not inside.call(faces[i], faces[i + 1], faces[i + 2]):
				out.append_array(faces.slice(i, i + 3))
		out.append_array(faces.slice(hi))
		sh.set_faces(out)
	for mi in ground.get_children():
		if not (mi is MeshInstance3D) or not ((mi as MeshInstance3D).mesh is ArrayMesh):
			continue
		var m := (mi as MeshInstance3D).mesh as ArrayMesh
		var bb := m.get_aabb()
		if not Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).intersects(hole):
			continue
		var arr := m.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for i in range(0, idx.size(), 3):
			if not inside.call(v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]):
				keep.append_array(idx.slice(i, i + 3))
		arr[Mesh.ARRAY_INDEX] = keep
		var nm := ArrayMesh.new()
		nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		nm.surface_set_material(0, m.surface_get_material(0))
		(mi as MeshInstance3D).mesh = nm

# ---- the helicopter crash in the western forest
func _heli() -> void:
	var yaw := 20.0
	var along := Vector3(cos(deg_to_rad(yaw)), 0, -sin(deg_to_rad(yaw)))
	var perp := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
	var c := ground.on(HELI)
	_blocked.append(Rect2(HELI.x - 15, HELI.z - 15, 30, 30))
	var burnt := {"tint": Color(0.42, 0.38, 0.35), "bright": 0.65, "moss": 0.0}
	_patch(c, 12.0, Color(0.02, 0.016, 0.012, 0.9))
	_patch(c, 7.0, Color(0.0, 0.0, 0.0, 0.85), 0.0, 0.09)
	var sz := put("heli_crash", _o(16.0, "z", {"bright": 8.0, "dirt": 0.2, "moss": 0.0, "sat": 1.0, "range": 300.0, "cells": 15, "cap": 2.4}), HELI, yaw + 90.0, true, Vector3(0.03, 0, 0.08))
	put_any([["debris", _o(2.6, "x", {"dirt": 1.0, "bright": 0.6})], ["rubble1", _o(2.2, "x", {"dirt": 1.0, "bright": 0.6})]], (c + along * 6.0 + perp * 1.5) * FLAT, rh.randf() * 360.0, false)
	# burnt trees round the clearing
	for k in 9:
		var a := TAU * (k + rh.randf_range(-0.3, 0.3)) / 9.0
		var q := c + Vector3(cos(a), 0, sin(a)) * rh.randf_range(12.5, 16.0)
		var _t := dead_tree(rh)
		put(_t, tree_o(_t, rh.randf_range(5.0, 8.5), burnt), q * FLAT, rh.randf() * 360.0, false)
		if k % 2 == 0:
			_trunk_shape(Vector2(q.x, q.z), 0.28, 6.0)
	for k in 2:
		put("fallentree", _o(5.5, "z", burnt.merged({"sink": 0.12})), (c + along * (8.0 - 16.0 * k) + perp * 9.5 * (1.0 if k == 0 else -1.0)) * FLAT, rh.randf() * 360.0, false)
	# the pilot, a little way from the wreck
	var body := c + perp * -6.4 + along * 2.0
	put("dead_stalker", _o(1.8, "x", {"dirt": 0.8, "bright": 0.9, "moss": 0.0}), body * FLAT, yaw + 105.0, false)
	var note := ground.on(body, 0.25)
	_place("heli", ground.on(c + perp * 4.2 + along * 1.0), "the helicopter crash", 15.0)
	_place("heli_note", note, "the dead pilot", 2.0)
	Game.places["heli"]["spots"] = [ground.on(c + perp * 8.0 + along * -2.0), ground.on(c + perp * 8.0 + along * 7.0)]       # for the burners: 6-10 m from the wreck, kept free
	for sp in Game.places["heli"]["spots"]:
		_patch(sp, 2.2, Color(0.02, 0.016, 0.012, 0.7), 0.0, 0.08)

# ---- the dead wood in the south-west
func _deadwood() -> void:
	var c := ground.on(DEADWOOD)
	_blocked.append(Rect2(DEADWOOD.x - 16, DEADWOOD.z - 16, 32, 32))
	var grey := {"tint": Color(0.62, 0.58, 0.52), "bright": 0.85, "moss": 0.0}
	_patch(c, 17.0, Color(0.34, 0.31, 0.24, 0.5), 0.0, 0.05)
	for k in 26:
		var a := rh.randf() * TAU
		var q := c + Vector3(cos(a), 0, sin(a)) * sqrt(rh.randf()) * 15.0
		var _t := dead_tree(rh)
		put(_t, tree_o(_t, rh.randf_range(4.5, 8.5), grey), q * FLAT, rh.randf() * 360.0, false)
		if k % 3 == 0:
			_trunk_shape(Vector2(q.x, q.z), 0.25, 6.0)
	for k in 5:
		var a := rh.randf() * TAU
		put_any([["fallentree", _o(5.0, "z", grey.merged({"sink": 0.12}))], ["stump", _o(1.5, "x", grey)]], (c + Vector3(cos(a), 0, sin(a)) * rh.randf_range(3.0, 13.0)) * FLAT, rh.randf() * 360.0, false)
	put("radsign2", _o(2.0, "y"), (c + Vector3(-15.5, 0, -2.0)) * FLAT, 70.0, false)
	_place("deadwood", c, "the dead wood", 20.0, 0.8)

# ---- the dog den between two garage rows
func _garage_den() -> void:
	var c := ground.on(Vector3(-29.6, 0, -86.5))
	_patch(c, 3.4, Color(0.06, 0.045, 0.03, 0.95), 0.0, 0.06)
	var earth := Game.flat(Color(0.14, 0.11, 0.08), 1.0)
	for k in 9:           # the heaps of what they dug up
		var a := TAU * k / 9.0 + rh.randf_range(-0.2, 0.2)
		var q := c + Vector3(cos(a), 0, sin(a)) * rh.randf_range(2.6, 3.4)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 8
		sm.rings = 4
		mi.mesh = sm
		mi.material_override = earth
		mi.scale = Vector3(rh.randf_range(0.8, 1.4), rh.randf_range(0.25, 0.4), rh.randf_range(0.7, 1.2))
		mi.position = ground.on(q, 0.03)
		add_child(mi)
	var bone := Game.flat(Color(0.78, 0.74, 0.64), 0.85)
	var bones: Array[Transform3D] = []
	for k in 26:
		var a := rh.randf() * TAU
		var q := c + Vector3(cos(a), 0, sin(a)) * sqrt(rh.randf()) * 2.8
		var bs := Basis(Vector3.UP, rh.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2.0 + rh.randf_range(-0.2, 0.2))
		bones.append(Transform3D(bs.scaled(Vector3(1, rh.randf_range(0.6, 1.4), 1)), ground.on(q, 0.04)))
	_mm(bones, _cyl_mesh(0.022, 0.022, 0.32), bone)
	for k in 3:
		var sk := MeshInstance3D.new()
		var sm2 := SphereMesh.new()
		sm2.radius = 0.5
		sm2.height = 1.0
		sm2.radial_segments = 8
		sm2.rings = 4
		sk.mesh = sm2
		sk.material_override = bone
		sk.scale = Vector3(0.14, 0.11, 0.2)
		var a := rh.randf() * TAU
		sk.position = ground.on(c + Vector3(cos(a), 0, sin(a)) * rh.randf_range(0.5, 2.4), 0.08)
		sk.rotation.y = rh.randf() * TAU
		add_child(sk)
	put("mattress", _o(1.9, "x", {"dirt": 1.0, "sat": 0.5}), (c + Vector3(0.4, 0, 0.5)) * FLAT, 30.0, false)
	put("tires", _o(1.5, "x", {"dirt": 1.0}), (c + Vector3(-2.2, 0, 1.6)) * FLAT, 80.0, false)
	put("pallets", _o(2.0, "x", {"dirt": 1.0}), (c + Vector3(1.8, 0, -1.8)) * FLAT, 15.0, false)
	put("debris", _o(2.4, "x", {"dirt": 1.0}), (c + Vector3(-1.0, 0, -2.2)) * FLAT, 100.0, false)
	put("barrels", _o(0.9, "y", {"rust": 0.6, "dirt": 1.0, "pick": "barrel_OLD"}), (c + Vector3(2.6, 0, 1.2)) * FLAT, 10.0, false)
	_place("garages", c, "the dog den by the garages", 12.0)

# ---- the leaking tanker at the bus depot
func _depot() -> void:
	var c := ground.on(Vector3(79.5, 0, 92.0))
	truck(Vector3(76.5, 0, 86.0), 4.0, 0)
	truck(Vector3(79.0, 0, 81.0), 90.0, 4)               # a bus
	var tank := ground.on(Vector3(76.5, 0, 93.8))
	var rust := Game.mat("Rust009", 1.5, Color(0.42, 0.40, 0.36))
	var t := cyl(self, tank + Vector3(0, 1.45, 0), 1.0, 5.2, rust, false)
	t.rotation_degrees = Vector3(90, 0, 0)
	_solid(tank + Vector3(0, 1.4, 0), Vector3(2.0, 2.0, 5.2))
	box(self, tank + Vector3(0, 2.5, 0.8), Vector3(0.6, 0.3, 0.6), m_metal, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.7, 0.4]:
			var w := cyl(self, tank + Vector3(sx * 1.05, 0.5, sz), 0.5, 0.35, Game.flat(Color(0.05, 0.05, 0.05), 0.9), false)
			w.rotation_degrees = Vector3(0, 0, 90)
	_patch(c + Vector3(-1.0, 0, 0.6), 3.4, Color(0.22, 0.6, 0.1, 0.8), 1.4, 0.06)
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 1.0, 0.25)
	l.light_energy = 0.8
	l.omni_range = 7.0
	l.position = c + Vector3(-1.0, 0.5, 0.6)
	add_child(l)
	put("radsign2", _o(2.0, "y"), c + Vector3(2.5, 0, 3.0), 20.0, false)
	_place("depot", c, "the bus depot's leaking tanker", 8.0, 1.4)

# ---- the boiler house roof: stairs, a weapons crate and a hot container
func _roof() -> void:
	var g := ground.at(87.75, 22.4)
	var top := 9.0
	var steel := m_metal
	_ramp(Vector3(87.75, g + 0.02, 22.4), Vector3(87.75, 4.5, 28.6), 1.5, steel, 12)         # up the east wall,
	_slab(Vector3(86.925, 4.35, 29.8), Vector3(3.15, 0.3, 2.4), Basis(), steel)             # a landing,
	_ramp(Vector3(86.1, 4.5, 30.6), Vector3(86.1, top, 24.0), 1.5, steel, 13)               # and back along it
	_slab(Vector3(85.85, top - 0.15, 23.0), Vector3(1.8, 0.3, 2.0), Basis(), steel)         # onto the roof
	# what is up there
	var crate := Vector3(82.2, top, 27.5)
	var sz := put("weaponbox", _o(1.3, "x", {"dirt": 0.4, "moss": 0.0}), crate, 20.0, false)
	var cr := StaticBody3D.new()
	cr.set_script(CrateScript)
	cr.collision_layer = Game.LAYER_WORLD
	add_child(cr)
	cr.position = crate + Vector3(0, maxf(sz.y, 0.4) / 2.0, 0)
	cr.rotation.y = deg_to_rad(20.0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(maxf(sz.x, 1.0), maxf(sz.y, 0.4), maxf(sz.z, 0.5))
	cs.shape = sh
	cr.add_child(cs)
	cr.where = "Boiler house roof"
	cr.what = "weapons crate"
	cr.refill(true)
	cr.contents = [{"kind": "gun", "id": "svd"}, {"kind": "rounds", "cal": "7.62x54R", "n": 20}]       # (see the hook for guns and the morning refill)
	cr.set_meta("fixed", true)
	crates.append(cr)
	var rust := Game.mat("Rust009", 2.0, Color(0.36, 0.40, 0.34))
	box(self, Vector3(79.0, top + 1.3, 36.0), Vector3(2.5, 2.6, 6.2), rust, true)          # the container
	box(self, Vector3(79.0, top + 2.65, 36.0), Vector3(2.3, 0.1, 6.0), m_metal, false)
	put("radsign2", _o(1.7, "y"), Vector3(80.7, top, 33.3), 90.0, false)
	put("barrels", _o(0.9, "y", {"rust": 0.6, "pick": "barrel_OLD"}), Vector3(80.8, top, 38.6), 10.0, false)
	put("canister", _o(0.47, "y"), Vector3(81.6, top, 37.3), 60.0, false)
	_place("roof", Vector3(80.6, top, 31.5), "the boiler house roof", 6.0, 1.1)

# ---- the radio table in the camp, under a tarp
func _radio_table() -> void:
	var at := Vector3(13.5, 0, 5.5)
	var c := ground.on(at)
	# A level table keeps the equipment seated even on a sloping patch.
	var table := Kit.item("sovtable", _o(0.86, "y", {"dirt": 0.45, "moss": 0.0}))
	var scale_ := Vector3(0.94, 0.86, 1.94) / (table["size"] as Vector3)
	Kit.add(table, Transform3D(Basis.from_scale(scale_), c))
	_solid(c + Vector3.UP * 0.43, Vector3(0.91, 0.86, 1.9))
	var rp := c + Vector3(0, 0.86, 0.34)
	put("radio_set", _o(0.62, "x", {"dirt": 0.3, "moss": 0.0}), rp, -90.0, false)
	put("lantern", _o(0.30, "y", {"moss": 0.0}), c + Vector3(0.19, 0.86, -0.65), 0.0, false)
	put("mug", _o(0.11, "y"), c + Vector3(-0.25, 0.86, -0.48), 25.0, false)
	var ash := c + Vector3(-0.21, 0.86, -0.18)
	put("ashtray", _o(0.14, "x"), ash, 14.0, false)
	var wisp := Fx.wisps(true)
	wisp.position = ash + Vector3.UP * 0.03
	add_child(wisp)
	# four poles and a canvas tied to their tops, sagging between them
	var tops: Array[Vector3] = []
	for sx in [-1.3, 1.3]:
		for sz in [-1.7, 1.7]:
			var foot := ground.on(c + Vector3(sx, 0, sz))
			var hgt := 2.4 if sx < 0.0 else 2.2          # one side lower, for the rain
			cyl(self, foot + Vector3(0, hgt * 0.5, 0), 0.04, hgt, m_wood, false)
			tops.append(foot + Vector3(0, hgt, 0))
	_tarp(tops[0], tops[2], tops[1], tops[3], Color(0.30, 0.33, 0.22))
	_place("radio", rp + Vector3.UP * 0.2, "the radio", 4.0)

func _tarp(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	var at := func(u: float, w: float) -> Vector3:
		var p := a.lerp(b, u).lerp(c.lerp(d, u), w)
		return p - Vector3(0, 0.28 * sin(u * PI) * sin(w * PI) + 0.03 * sin(u * 23.0 + w * 17.0), 0)
	for i in n:
		for j in n:
			var q := [at.call(float(i) / n, float(j) / n), at.call(float(i + 1) / n, float(j) / n), at.call(float(i + 1) / n, float(j + 1) / n), at.call(float(i) / n, float(j + 1) / n)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2(float(i + (1 if k in [1, 2] else 0)) / n, float(j + (1 if k in [2, 3] else 0)) / n))
				st.add_vertex(q[k])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Kit.cloth(col, 0.14, true)
	add_child(mi)

# ---- the lab under the school
## From the library's floor (cut open, in front of its door) a stair runs west and down to a corridor
## along the school's west wall; the two rooms are east of that, under the classrooms. Floor y = -2.5.
func _lab() -> void:
	var b := _node(Vector3.ZERO, 0, "Lab")
	b.set_meta("label", "Lab")
	var wall := Game.mat("Concrete042C", 2.4, Color(0.55, 0.55, 0.52))
	var fl := -2.5
	var sz := 42.0                       # the stairs' middle (z)
	box(b, Vector3(-83.5, fl - 0.15, 44.0), Vector3(10.2, 0.3, 20.6), m_floor)
	var shaft: Array[Rect2] = [Rect2(-86.8, sz - 1.25, 4.4, 2.5)]       # no ceiling over the stairs: the library's floor is there
	for q in _around(shaft, Rect2(-88.6, 33.7, 10.2, 20.6)):
		if q.size.x > 0.01 and q.size.y > 0.01:
			box(b, Vector3(q.get_center().x, -0.15, q.get_center().y), Vector3(q.size.x, 0.3, q.size.y), m_concrete)
	var wy := -1.325                      # the walls stand from the floor to the ceiling
	var wh := 2.65
	var door_z := [37.0, 47.0]
	# the corridor's east wall (x = -85.65): doorways to the rooms, and the way the stairs come in
	for e in [[33.7, 36.3], [37.7, sz - 1.25], [sz + 1.25, 46.3], [47.7, 54.3]]:
		box(b, Vector3(-85.65, wy, (e[0] + e[1]) / 2.0), Vector3(0.3, wh, e[1] - e[0]), wall)
	for dz in door_z:
		box(b, Vector3(-85.65, -0.2, dz), Vector3(0.3, 0.4, 1.4), wall, false)                # over the doors
	box(b, Vector3(-88.45, wy, 44.0), Vector3(0.3, wh, 20.6), wall)                          # west wall
	box(b, Vector3(-83.5, wy, 33.85), Vector3(10.2, wh, 0.3), wall)                           # north
	box(b, Vector3(-83.5, wy, 54.15), Vector3(10.2, wh, 0.3), wall)                           # south
	box(b, Vector3(-78.55, wy, 44.0), Vector3(0.3, wh, 20.6), wall)                          # east
	box(b, Vector3(-81.95, wy, sz - 1.4), Vector3(7.1, wh, 0.3), wall)                       # between the lab and the stairs
	box(b, Vector3(-81.95, wy, sz + 1.4), Vector3(7.1, wh, 0.3), wall)                       # between the stairs and the lair
	box(b, Vector3(-82.25, wy, sz), Vector3(0.3, wh, 2.5), wall)                              # the stairs' end
	# the stairs: their top edge is flush with the library's floor
	_ramp(Vector3(-82.4, 0.03, sz), Vector3(-86.4, fl - 0.45, sz), 2.44, m_floor, 12, false, true)     # (a hair narrower than the shaft: no face on the walls')
	# the dark: two lamps that don't quite work, and no daylight
	for e in [[Vector3(-87.05, -0.75, 47.5), 1.4], [Vector3(-82.0, -0.75, 37.0), 1.2]]:
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		bulb.mesh = sm
		bulb.material_override = Game.flat(Color(0.8, 1.0, 0.8), 0.5, 4.0)
		bulb.position = e[0]
		b.add_child(bulb)
		var l := OmniLight3D.new()
		l.light_color = Color(0.75, 1.0, 0.8)
		l.light_energy = e[1]
		l.omni_range = 7.0
		l.shadow_enabled = true
		l.position = (e[0] as Vector3) - Vector3(0, 0.1, 0)
		b.add_child(l)
		_flicker.append([l, float(e[1]), rh.randf() * 6.0])
	var probe := ReflectionProbe.new()
	probe.position = Vector3(-83.5, -1.4, 44.0)
	probe.size = Vector3(10.4, 2.4, 21.0)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.6, 0.75, 0.7)
	probe.ambient_color_energy = 0.05
	b.add_child(probe)
	var area := Area3D.new()
	area.name = "Shelter"
	area.collision_layer = 0
	area.collision_mask = Game.LAYER_PLAYER | Game.LAYER_NPC
	var acs := CollisionShape3D.new()
	var ash := BoxShape3D.new()
	ash.size = Vector3(10.2, 2.2, 20.6)
	acs.shape = ash
	area.add_child(acs)
	area.position = Vector3(-83.5, -1.4, 44.0)
	b.add_child(area)
	area.body_entered.connect(_shelter_in)
	area.body_exited.connect(_shelter_out)
	var marks := interiors.lab(b, Rect2(-88.3, 34.0, 2.5, 20.0), Rect2(-85.5, 34.0, 6.8, 6.45), Rect2(-85.5, 43.55, 6.8, 10.45), door_z, sz)
	_place("lab", Vector3(-87.05, fl, sz), "the lab under the school", 12.0)
	_place("lab_corridor", Vector3(-87.05, fl, 38.4), "the lab's corridor", 3.0)
	var notes: Vector3 = marks.get("notes", Vector3(-82.0, fl + 0.8, 34.8))
	_place("lab_notes", notes, "Sasha's desk", 2.0)
	var lair: Vector3 = marks.get("lair", Vector3(-82.0, fl, 49.0))
	_place("lab_lair", lair, "the lair in the lab", 5.0)
	var bone := Game.flat(Color(0.78, 0.74, 0.64), 0.85)           # bones in the lair
	var bones: Array[Transform3D] = []
	for k in 30:
		var q := Vector3(lair.x + rh.randf_range(-3.0, 3.0), fl + 0.06, lair.z + rh.randf_range(-4.5, 4.5))
		bones.append(Transform3D(Basis(Vector3.UP, rh.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2.0), q))
	_mm(bones, _cyl_mesh(0.022, 0.022, 0.32), bone)

# ---- the camp grows
## Each day up to the seventh brings a few more things. Safe to call again with any day.
func grow_camp(day: int) -> void:
	var to := mini(day, 7)
	if to <= _camp_built:
		return
	if _camp_root == null:
		_camp_root = _node(Vector3.ZERO, 0, "CampGrowth")
	for d in range(_camp_built + 1, to + 1):
		_camp_day(d)
	_camp_built = to
	Kit.flush(self)

func _camp_day(day: int) -> void:
	var n := _camp_root
	match day:
		2:            # a washing line between the tents
			var a := ground.on(Vector3(-0.5, 0, 24.0))
			var z := ground.on(Vector3(9.0, 0, 24.4))
			for p in [a, z]:
				cyl(n, p + Vector3(0, 1.1, 0), 0.04, 2.2, m_wood, false)
			var mid := (a + z) / 2.0 + Vector3(0, 2.0, 0)
			var yaw := rad_to_deg(atan2(z.x - a.x, z.z - a.z))
			box(n, mid, Vector3(0.012, 0.012, a.distance_to(z)), Game.flat(Color(0.5, 0.45, 0.35), 0.9), false, Vector3(0, yaw, 0))
			for k in 4:
				var q := a.lerp(z, 0.18 + 0.2 * k) + Vector3(0, 1.62, 0)
				var towel := MeshInstance3D.new()
				var cloth := QuadMesh.new()
				cloth.size = Vector2(0.50, 0.75)
				cloth.subdivide_width = 5
				cloth.subdivide_depth = 5
				towel.mesh = cloth
				towel.position = q
				towel.rotation_degrees.y = yaw + 90.0 + rh.randf_range(-6, 6)
				towel.material_override = Kit.cloth([Color("81786b"), Color("535c42"), Color("afa495"), Color("725244")][k], 0.34)
				towel.visibility_range_end = 48
				n.add_child(towel)
			put("bucket", _o(0.32, "y"), a + Vector3(0.31, 0, 0.14), 13, false)
		3:            # ammunition
			var at := Vector3(14.0, 0, 25.5)
			var y := 0.0
			for k in 3:
				var s := put("ammocrate", _o(0.95, "x", {"dirt": 0.4, "moss": 0.0}), at + Vector3(0, y, 0), 10.0 + 20.0 * k, k == 0)
				y += s.y
			put("ammocrate", _o(0.95, "x", {"dirt": 0.4, "moss": 0.0}), at + Vector3(1.2, 0, 0.3), -15.0, true)
			put("backpack", _o(0.49, "y"), at + Vector3(-0.67, 0, 0.22), -12, false)
		4:            # more sandbags at the gates
			for e in [[Vector3(-9.6, 0, -15.8), 3.0], [Vector3(9.6, 0, -15.8), -3.0], [Vector3(36.5, 0, -9.6), 90.0], [Vector3(36.5, 0, 9.6), 88.0]]:
				put("sandbags", _o(5.0, "x", {"cells": true}), e[0], e[1])
			put("canister", _o(0.47, "y"), Vector3(-10.2, 0, -15.0), -32, false)
		5:            # what the mutants left of themselves
			for p in [Vector3(-6.5, 0, -13.2), Vector3(6.5, 0, -13.2), Vector3(34.4, 0, 7.5)]:
				_skull(p, rh.randf_range(-30, 30))
			put("bucket", _o(0.32, "y"), Vector3(6.78, 0, -13.1), 0, false)
		6:            # a second table, with a lantern
			var at := Vector3(11.0, 0, 21.0)
			var s := put("sovtable", _o(0.8, "y"), at, 15.0)
			put("lantern", _o(0.3, "y", {"moss": 0.0}), ground.on(at, s.y) + Vector3(0.1, 0, 0.0), 0.0, false)
			put("mug", _o(0.11, "y"), ground.on(at, s.y) + Vector3(-0.18, 0, 0.25), 0.0, false)
			for item in [["stbread", 0.34, "z", -0.24, -0.16], ["conserve", 0.10, "y", -0.06, 0.04], ["stwater", 0.24, "y", 0.25, -0.19]]:
				put(item[0], _o(item[1], item[2]), ground.on(at, s.y) + Vector3(item[3], 0, item[4]), 25, false)
			put("stool", _o(0.45, "y"), at + Vector3(1.0, 0, 0.5), 30.0, false)
		7:            # firewood for the winter
			var at := ground.on(Vector3(4.0, 0, 26.0))
			put("pallets", _o(1.15, "x"), Vector3(5.42, 0, 26.0), 8, false)
			var logs: Array[Transform3D] = []
			for row in 3:
				for k in 4 - row:
					var p := at + Vector3((k - (3 - row) / 2.0) * 0.21, 0.1 + row * 0.19, 0)
					logs.append(Transform3D(Basis(Vector3.UP, rh.randf_range(-0.05, 0.05)) * Basis(Vector3.BACK, PI / 2.0), p))
			_mm(logs, _cyl_mesh(0.09, 0.09, 1.3), m_wood)
			_solid(at + Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 0.8))

## A dog's skull on a pole.
func _skull(p: Vector3, yaw: float) -> void:
	var g := ground.on(p)
	cyl(_camp_root, g + Vector3(0, 1.0, 0), 0.035, 2.0, m_wood, false)
	var bone := Game.flat(Color(0.76, 0.72, 0.62), 0.85)
	var sk := Node3D.new()
	sk.position = g + Vector3(0, 2.06, 0)
	sk.rotation_degrees.y = yaw
	_camp_root.add_child(sk)
	var parts := [[Vector3(0.2, 0.17, 0.28), Vector3(0, 0, 0), bone], [Vector3(0.1, 0.07, 0.2), Vector3(0, -0.07, 0.17), bone],
		[Vector3(0.05, 0.05, 0.05), Vector3(-0.065, 0.03, 0.11), Game.flat(Color(0.03, 0.03, 0.03))], [Vector3(0.05, 0.05, 0.05), Vector3(0.065, 0.03, 0.11), Game.flat(Color(0.03, 0.03, 0.03))]]
	for e in parts:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 8
		sm.rings = 4
		mi.mesh = sm
		mi.material_override = e[2]
		mi.scale = e[0]
		mi.position = e[1]
		sk.add_child(mi)

# ---- boarded windows round the yard
## Remember the sunken ground-floor window frames of a facade (in the building's own space), on the side that faces the yard.
func _note_frames(label: String, mi: MeshInstance3D, clip: Vector4, recess: Vector2, front: float) -> void:
	var pts: PackedVector3Array = _frames.get(label, PackedVector3Array())
	for si in mi.mesh.get_surface_count():
		var v := mi.transform * (mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		for q in v:
			if q.y > 1.0 and q.y < 4.3 and q.z < front - recess.x and q.z > front - recess.y and q.x >= clip.x and q.x <= clip.y and q.y >= clip.z and q.y <= clip.w:
				pts.append(q)
	_frames[label] = pts

## The windows of a building: [centre, width, height], found from the frames.
func _windows_of(label: String) -> Array:
	if _wins.has(label):
		return _wins[label]
	var pts: Array = Array(_frames.get(label, PackedVector3Array()))
	pts.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var groups := []
	for q in pts:
		var p: Vector3 = q
		if groups.is_empty() or p.x - groups[-1][1] > 0.85:
			groups.append([p.x, p.x, p.y, p.y, p.z])
		else:
			groups[-1][1] = p.x
			groups[-1][2] = minf(groups[-1][2], p.y)
			groups[-1][3] = maxf(groups[-1][3], p.y)
			groups[-1][4] = maxf(groups[-1][4], p.z)
	var out := []
	for g in groups:
		var wd: float = g[1] - g[0]
		if wd < 1.0 or wd > 3.4 or g[2] < 1.45:         # (a doorway starts lower)
			continue
		out.append([Vector3((g[0] + g[1]) / 2.0, (g[2] + g[3]) / 2.0, g[4]), wd + 0.35, g[3] - g[2] + 0.25])
	_wins[label] = out
	print("[world] windows to board on %s: %d" % [label, out.size()])
	return out

## Boards over the ground-floor windows round the yard: level 1 a third of them, 2 two thirds, 3 all.
func board_windows(level: int) -> void:
	_boards_level = level
	if _boards != null:
		_boards.queue_free()
		_boards = null
	if level <= 0:
		return
	var xf: Array[Transform3D] = []
	var n := 0
	for label in BOARDED:
		if not _bldgs.has(label):
			continue
		var bld: Node3D = _bldgs[label]
		for e in _windows_of(label):
			n += 1
			if level < 3 and (n % 3 == 0 or (level == 1 and n % 3 == 2)):
				continue
			var c: Vector3 = e[0]
			var w: float = e[1]
			var h: float = e[2]
			for k in 4:
				var ph := h / 4.0
				var p := Vector3(c.x + rh.randf_range(-0.07, 0.07), c.y - h / 2.0 + ph * (k + 0.5), c.z + 0.05 + 0.015 * (k % 2))
				var bs := Basis.from_euler(Vector3(0, 0, rh.randf_range(-0.08, 0.08))).scaled(Vector3(w + rh.randf_range(-0.12, 0.12), ph * 0.93, 0.05))
				xf.append(bld.global_transform * Transform3D(bs, p))
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	_boards = MultiMeshInstance3D.new()
	_boards.multimesh = mm
	_boards.material_override = m_wood
	_boards.visibility_range_end = 140.0
	add_child(_boards)

var _patinas := {}

func patina(tint: Color, paper := false, drawing := "") -> ShaderMaterial:
	var key := str([tint, paper, drawing])
	if not _patinas.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/patina.gdshader")
		mat.set_shader_parameter("wear", Kit.noise())
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("paper", paper)
		if drawing != "":
			mat.set_shader_parameter("print_tex", load(drawing))
		_patinas[key] = mat
	return _patinas[key]

# Fit the widest line to the painted surface, including variable shop prices.
func _letter(parent: Node3D, at: Vector3, words: String, height: float, ink: Color, handwritten := false, max_width := 0.0) -> Label3D:
	var text := Label3D.new()
	text.font = PropUi.font("script" if handwritten else "sign")
	text.font_size = 64
	text.pixel_size = height / text.font_size
	if max_width > 0.0:
		for line in words.split("\n"):
			var pixels := text.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, text.font_size).x
			text.pixel_size = minf(text.pixel_size, max_width / maxf(pixels, 1.0))
	text.text = words
	# Faded paint lets the masonry and rust show through. Keep thin pen strokes legible.
	text.modulate = Color(ink, 0.92) if ink.v < 0.5 else Color(ink * 0.78, 0.83 if handwritten else 0.72)
	text.outline_size = 0
	text.shaded = true
	text.position = at
	text.visibility_range_end = clampf(height * 230, 14, 85)
	text.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(text)
	return text

const PLATE_OUT := {"khrush2": 1.62, "panelapt": 1.62, "panelka": 0.3}        # how far out of the box the wall over the door is (the front of the vestibule, or the wall itself)

func _entrance(b: Node3D, label: String, front: float, x: float, index: int, tower: bool, look := "") -> void:
	var number := label.get_slice(" ", 1)
	if tower:
		number = "17" if label.begins_with("Tower 2") else "5"
		# The model's lobby is asymmetric. Bridge its recess right up to the
		# rendered room shell, leaving the full 2.6 m collision opening clear.
		for side in [-1, 1]:
			var width := 6.25 if side < 0 else 0.32
			var mid: float = side * (1.3 + width * 0.5)
			box(b, Vector3(mid, 1.53, front + 0.035), Vector3(width, 3.14, 0.18), m_wall3, false)
			box(b, Vector3(mid, 0.22, front + 0.15), Vector3(width, 0.5, 0.10), m_concrete, false)
		box(b, Vector3(-2.95, 2.95, front + 0.04), Vector3(9.2, 0.90, 0.23), m_concrete, false)
		box(b, Vector3(-4.4, 3.30, front + 0.14), Vector3(6.4, 0.12, 0.42), m_metal, false)
		_letter(b, Vector3(-4, 1.65, front + 0.15), number, 1.65, Color("84513c"))
	var enamel: Color = [Color("354c4c"), Color("3b515e"), Color("664433")][int(number) % 3]
	if not tower:
		# The outer door is folded back against the jamb, outside the clear passage.
		var steel := (int(number) / 2 + index) % 2 == 0
		var leaf := interiors._item("steeldoor" if steel else "wooddoor")
		var side := 1.0 if steel else -1.0
		var hinge := Vector3(x + 1.24 * side, 0.04, front - 0.46)
		Kit.add(leaf, b.transform * Transform3D(Basis(Vector3.UP, -side * 1.56), hinge))
	# Over the door, on the wall or the vestibule's front (out at the canopy's edge it hung in the air).
	# Towers: the canopy hides the wall over the door, so beside it on the brick wall, by the number.
	var plate := Vector3(x - 2.05, 2.3, front + 0.16) if tower else Vector3(x, 2.745, front + PLATE_OUT.get(look, 0.05))
	box(b, plate, Vector3(1.38, 0.32, 0.055), patina(enamel), false).visibility_range_end = 70
	_letter(b, plate + Vector3.BACK * 0.033, "ДОМ %s  •  ПОД. %d" % [number, index + 1], 0.16, Color("c4bea7"), false, 1.26)

func _shop_signs(xf: Transform3D) -> void:
	var wall := _node(xf.origin, 90, "Price board")
	var dark := patina(Color("253733"))
	box(wall, Vector3(0, 2.02, -2.32), Vector3(3.28, 0.50, 0.08), dark, false)
	_letter(wall, Vector3(0, 2.02, -2.26), "ЛАВКА КУЗЬМИЧА", 0.32, Color("b8a47f"), false, 3.04)
	# Rust breaking through the wide lettering. Only one small overlay in the shop.
	var chips := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = Vector2(3.28, 0.50)
	var rust := dark.duplicate() as ShaderMaterial
	rust.set_shader_parameter("flakes_only", true)
	face.material = rust
	chips.mesh = face
	chips.position = Vector3(0, 2.02, -2.257)
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chips.visibility_range_end = 15
	wall.add_child(chips)
	for i in [-1, 1]:
		var here := Vector3(i * 1.22, 1.26, -2.30)
		box(wall, here, Vector3(0.82, 0.84, 0.06), dark, false)
		var goods := "Тушёнка  %d\nВодка  %d" % [ceili(Items.price("canned food", false)), ceili(Items.price("vodka", false))]
		var meds := "Аптечка  %d\nАнтирад  %d" % [ceili(Items.price("medkit", false)), ceili(Items.price("anti-rad", false))]
		_letter(wall, here + Vector3.BACK * 0.04, goods if i < 0 else meds, 0.166, Color("ded6ba"), true, 0.76)
	# Goods standing on the shelf's boards (the model's are at 0.72, 1.24 and 1.68 m, a cupboard below); the ammo boxes have the 0.72 one.
	for row in [["conserve", 0.10, 1.247, 8], ["condmilk", 0.085, 1.687, 5]]:
		for i in row[3]:
			var at := Vector3(-3.04 + i * 0.124, row[2], -2.01)
			put(row[0], _o(row[1], "y", {"range": 16.0, "shadow": false}), xf * at, 21.0 * i, false)

# Panelka is cropped in the middle. Measure bays from the surviving outer edges.
func _rail_gap(w: float, id: int) -> Vector2:
	return Vector2(w * 0.5 - (18.7 if id in [6, 16] else 14.08), 7.67 if id in [6, 18] else 4.7)

func _panel_details(b: Node3D, w: float, h: float, id: int) -> void:
	var gap := _rail_gap(w, id)
	var sapling := Kit.item("birches", {"pick": "birch-3", "size": 2.65, "range": 55.0, "sway": true, "gi": false, "shadow": false, "sat": 0.67})
	var stem := Vector3(gap.x + 0.15, gap.y - 0.09, 6.82)
	Kit.add(sapling, b.transform * Transform3D(Basis(Vector3.RIGHT, 0.28), stem))
	# Reuse the game's strip of reclaimed windows, with shallow returns at each end.
	var x := 14.08 - w * 0.5
	var y := 5.57 if id in [6, 14] else 8.54
	var frame := Kit.item("windows", {"size": 2.93, "axis": "x", "range": 76.0, "dirt": 0.85, "moss": 0.0})
	if frame["ok"]:
		var bs := Basis().scaled(Vector3(1, 1.91 / frame["size"].y, 1))
		Kit.add(frame, b.transform * Transform3D(bs, Vector3(x, y, 7.02)))
		for side in [-1, 1]:
			box(b, Vector3(x + side * 1.44, y + 0.95, 6.53), Vector3(0.07, 1.92, 1.08), m_wood, false).visibility_range_end = 76
		box(b, Vector3(x, y + 1.94, 6.56), Vector3(3.06, 0.075, 1.27), m_metal, false).visibility_range_end = 76
	if id not in [6, 16]:
		return
	for side in [-1, 1]:
		var art := ShaderMaterial.new()
		art.shader = load("res://shaders/mural.gdshader")
		art.set_shader_parameter("artwork", load("res://assets/art/orbit.svg" if side == 1 else "res://assets/art/harvest.svg"))
		art.set_shader_parameter("wear", Kit.noise())
		var panel := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.62, 13.1)
		panel.mesh = quad
		panel.material_override = art
		panel.rotation.y = PI * 0.5 if id == 6 else -PI * 0.5
		panel.position = Vector3((w * 0.5 + 0.094) * (1 if id == 6 else -1), h * 0.48, side * 4.34)
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(panel)

## Rainpipes down both ends of the front and a cable by the entrance. (No satellite dishes: not in 1986.)
func _pipes_and_cables(b: Node3D, w: float, d: float, h: float, label: String) -> void:
	var id := int(label.get_slice(" ", 1))
	var pipe := Kit.item("wall_fittings", {"pick": "RAINPIPE", "size": 4.0, "axis": "y", "rust": 0.6, "range": 55.0})
	var cable := Kit.item("wall_fittings", {"pick": "CABLE_", "size": 4.0, "axis": "y", "yaw": -90.0, "range": 42.0})
	for side in [-1, 1]:
		var at := b.transform * Transform3D(Basis(), Vector3(side * (w * 0.5 - 0.54), 0.0, d * 0.5 + 0.09))
		var count := ceili(h / 4.0)
		var length := h / count
		for i in range(1 if (id + side) % 4 == 0 else 0, count):
			Kit.add(pipe, at * Transform3D(Basis.from_scale(Vector3(1, length / 4.0, 1)), Vector3.UP * (i * length)))
		if side > 0:
			Kit.add(cable, at * Transform3D(Basis(), Vector3(-0.74, 0.4, -0.035)))

func _noticeboard() -> void:
	# Facing the yard, mounted on the existing south blast wall.
	var board := _node(Vector3(-8.74, 0.79, 3.56), 0, "Camp notices")
	box(board, Vector3.ZERO, Vector3(1.42, 0.78, 0.07), m_wood, false)
	var notes := ["ПРОПАЛ\nСемён\nУшёл к школе", "Работа\nНужен медик\nСпросить Веру", "Дежурство\n21:00 — 05:30\nСеверные ворота"]
	for i in 3:
		var paper := Node3D.new()
		board.add_child(paper)
		paper.position = Vector3((i - 1) * 0.45, 0.05 * sin(i * 5.0), 0.045)
		paper.rotation.z = [0.07, -0.11, 0.03][i]
		box(paper, Vector3.ZERO, Vector3(0.39, 0.54, 0.006), patina(Color("89795f"), true), false)
		_letter(paper, Vector3(0, -0.12 if i == 0 else 0, 0.009), notes[i], 0.053, Color("432e25"), true, 0.36)
		if i == 0:
			var photo := Sprite3D.new()
			photo.texture = Game.tex("res://assets/ui/photo1.jpg")
			photo.pixel_size = 0.29 / photo.texture.get_width()
			photo.position = Vector3(0, 0.12, 0.012)
			photo.modulate = Color("ac9b79")
			photo.shaded = true
			photo.visibility_range_end = 15
			paper.add_child(photo)

var _next_flight := 12.0

func _scatter() -> void:
	if Game.is_night() or not is_instance_valid(Game.player) or Game.indoors > 0.4:
		return
	var eye: Vector3 = Game.player.global_position
	for building_ in _bldgs.values():
		var b: Node3D = building_
		if not b.has_meta("roof") or b.position.distance_to(eye) > 54:
			continue
		var start := b.position + Vector3.UP * (float(b.get_meta("roof")) + 1.6)
		var flock := _node(start, 0, "Crows")
		for i in 4:
			var bird := (load("res://assets/m/crow_flight.glb") as PackedScene).instantiate() as Node3D
			flock.add_child(bird)
			bird.scale = Vector3.ONE * 0.27
			bird.position = Vector3(-i * 1.1, 0.18 * i, sin(i * 8.0) * 2.7)
			var players := bird.find_children("*", "AnimationPlayer", true, false)
			if not players.is_empty():
				var anim: AnimationPlayer = players[0]
				for clip in anim.get_animation_list():
					if clip != "RESET":
						anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
						anim.play(clip, -1, 0.87 + i * 0.08)
						break
			var flight := create_tween().bind_node(bird)
			flight.tween_interval(i * 0.24)
			flight.tween_property(bird, "position", Vector3(68, 23 + i * 4, i * 5 - 8), 8.5)
			flight.tween_property(bird, "scale", Vector3.ZERO, 1.5)
		get_tree().create_timer(11.0).timeout.connect(flock.queue_free)
		return

var _signs: Array[Node3D] = []

func _direction_signs() -> void:
	for i in [1, 3]:
		var place: Vector3 = POSTS[i]
		var yaw := 0.0 if i == 1 else -90.0
		# A steel post on the far side from the gateway, with an arm the sign swings from.
		var mount := _node(ground.on(place, 2.85), yaw, "Gate sign post")
		cyl(mount, Vector3(0.74, -1.42, 0.19), 0.045, 3.1, m_metal).visibility_range_end = 60
		cyl(mount, Vector3(0.74, 0.15, 0.19), 0.055, 0.04, m_metal, false)          # the cap
		box(mount, Vector3(0.08, 0.015, 0.19), Vector3(1.38, 0.035, 0.035), m_metal, false).visibility_range_end = 60
		box(mount, Vector3(0.57, -0.16, 0.19), Vector3(0.035, 0.48, 0.03), m_metal, false, Vector3(0, 0, 45))   # brace
		var hinge := _node(ground.on(place, 2.85), yaw, "Gate sign")
		for x in [-0.42, 0.42]:              # the rings it hangs from
			box(hinge, Vector3(x, -0.003, 0.19), Vector3(0.02, 0.03, 0.05), m_metal, false).visibility_range_end = 30
		box(hinge, Vector3(0, -0.19, 0.19), Vector3(1.09, 0.36, 0.025), m_rust, false).visibility_range_end = 48
		_letter(hinge, Vector3(0, -0.19, 0.21), "СЕВЕР" if i == 1 else "ШОССЕ", 0.19, Color("c5b495"))
		_signs.append(hinge)
