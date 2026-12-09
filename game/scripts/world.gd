extends NavigationRegion3D
## Block-out of the map: a small Soviet panel microdistrict (~200 x 220 m) with
## the outpost in a central yard, a highway with abandoned trucks along the east
## side and forest all around. The world ends inside the forest. Ways out: the
## highway north and south, and a dirt track west.
## Everything static lives under this node so the navmesh can be baked from it.

signal baked

const CrateScript := preload("res://scripts/crate.gd")
const HALF := 172.0         # playable area (walls at ±HALF, deep in the forest)
const ROAD_X := 110.0       # the highway runs north-south here
const BASE := 14.0          # rough radius of the camp around the fire
const CAMP := Vector3(6, 0, 12)                  # the campfire
const YARD := Rect2(-31.5, -18, 70, 64)          # the barricaded yard (x, z)
const BUNKER := Vector3(-12, 0, 2)               # heating substation used as the shelter
const BUNKER_DOOR := Vector3(-6.8, 0, 2)         # just outside its door (faces east)
const BUNKER_ALONG := Vector3(0, 0, 1)
const BUNKER_INWARD := Vector3(-1, 0, 0)
const TRADER := Vector3(10, 0, -11.4)            # behind the kiosk counter
const POSTS := [Vector3(-3, 0, -14.5), Vector3(3, 0, -14.5), Vector3(35, 0, -3), Vector3(35, 0, 3)]

var rng := RandomNumberGenerator.new()
var floodlights: Array[SpotLight3D] = []
var fire_light: OmniLight3D
var crates: Array = []
var _body: StaticBody3D    # shared static body for loose props
var _blocked: Array[Rect2] = []   # footprints where trees must not grow

var m_wall: Material
var m_wall2: Material
var m_wall3: Material
var m_concrete: Material
var m_floor: Material
var m_rust: Material
var m_wood: Material
var m_window: Material
var m_metal: Material

func build() -> void:
	rng.seed = 1986
	m_wall = Game.mat("Plaster007", 4.0, Color(0.82, 0.8, 0.76))
	m_wall2 = Game.mat("PaintedPlaster016", 4.0, Color(0.75, 0.72, 0.66))
	m_wall3 = Game.mat("Concrete035", 4.0, Color(0.78, 0.78, 0.8))
	m_concrete = Game.mat("Concrete035", 3.0)
	m_floor = Game.mat("Concrete044D", 3.0, Color(0.7, 0.7, 0.7))
	m_rust = Game.mat("Rust009", 2.0)
	m_wood = Game.mat("Planks037A", 1.5)
	m_window = Game.flat(Color(0.035, 0.04, 0.045), 0.25)
	m_metal = Game.flat(Color(0.28, 0.3, 0.3), 0.6)
	_body = StaticBody3D.new()
	_body.name = "Props"
	add_child(_body)

	_ground()
	_base()
	_district()
	_road()
	_distant()
	_forest()
	_bounds()

func bake_async() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = 0.3
	nm.cell_height = 0.25
	nm.agent_radius = 0.45
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 40.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Game.LAYER_WORLD
	nm.filter_baking_aabb = AABB(Vector3(-HALF, -2, -HALF), Vector3(HALF * 2, 6, HALF * 2))
	navigation_mesh = nm
	bake_finished.connect(_on_baked, CONNECT_ONE_SHOT)
	bake_navigation_mesh(true)

## Where mutants come from at night: the forest edge or the highway ends.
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
	baked.emit()

func _shelter_in(body: Node) -> void:
	if "shelter" in body:
		body.shelter += 1

func _shelter_out(body: Node) -> void:
	if "shelter" in body:
		body.shelter -= 1

# ------------------------------------------------------------ primitives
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

func _fire_particles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.9
	p.position = Vector3(0, 0.25, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 2.5, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.45, 0.12, 0.8)
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.8, 0.4, 1))
	g.set_color(1, Color(0.8, 0.15, 0.05, 0))
	p.color_ramp = g
	return p

func _crate(parent: Node3D, pos: Vector3, where: String) -> void:
	var c := StaticBody3D.new()
	c.set_script(CrateScript)
	c.collision_layer = Game.LAYER_WORLD
	parent.add_child(c)
	c.position = pos
	c.rotation_degrees.y = rng.randf_range(-20, 20)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.8, 0.7)
	mi.mesh = bm
	mi.material_override = m_wood
	c.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = bm.size
	cs.shape = sh
	c.add_child(cs)
	c.where = where
	c.refill(true)
	crates.append(c)


# ------------------------------------------------------------ the outpost
## The stalkers took over an ordinary yard between Blocks 6, 8, 10 and 12:
## barricades of junk close the gaps between the buildings, the yard kiosk is
## the trader's, the brick heating substation is the shelter, floodlights sit
## on the yard lamp posts, and the campfire burns by the playground.
func _base() -> void:
	var b := _node(Vector3.ZERO, 0, "Outpost")

	# campfire on the open ground of the yard
	var c := CAMP
	var log_m := Game.flat(Color(0.18, 0.12, 0.08))
	for a in 5:
		var l := cyl(b, c + Vector3(0, 0.15, 0), 0.09, 1.2, log_m, false)
		l.rotation_degrees = Vector3(70, a * 72, 0)
	var stones := Game.flat(Color(0.3, 0.3, 0.3))
	for a in 10:
		var ang := a * TAU / 10.0
		box(b, c + Vector3(cos(ang) * 0.9, 0.12, sin(ang) * 0.9), Vector3(0.35, 0.25, 0.3), stones, false, Vector3(0, a * 40, 0))
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.55, 0.22)
	fire_light.light_energy = 3.0
	fire_light.omni_range = 14.0
	fire_light.shadow_enabled = true
	fire_light.position = c + Vector3(0, 0.9, 0)
	b.add_child(fire_light)
	var fp := _fire_particles()
	fp.position = c + Vector3(0, 0.25, 0)
	b.add_child(fp)
	# ordinary yard benches dragged around the fire
	for a in [0.5, 2.2, 4.1]:
		var p := c + Vector3(cos(a) * 3.4, 0, sin(a) * 3.4)
		var bn := _node(p, -rad_to_deg(a) - 90.0, "Bench")
		box(bn, Vector3(0, 0.45, 0), Vector3(1.9, 0.08, 0.45), m_wood, false)
		box(bn, Vector3(0, 0.8, -0.25), Vector3(1.9, 0.45, 0.06), m_wood, false)
		for x in [-0.8, 0.8]:
			box(bn, Vector3(x, 0.22, 0), Vector3(0.08, 0.44, 0.4), m_metal, false)
	# a tarp over a table with the radio and supplies
	var tbl := _node(c + Vector3(-6, 0, -3), 20, "Table")
	box(tbl, Vector3(0, 0.75, 0), Vector3(1.8, 0.06, 0.9), m_wood)
	box(tbl, Vector3(0, 0.37, 0), Vector3(1.6, 0.74, 0.7), m_wood, false)
	box(tbl, Vector3(0.4, 0.95, 0), Vector3(0.5, 0.35, 0.3), m_metal, false)        # radio
	box(tbl, Vector3(0, 2.4, 0.2), Vector3(3.6, 0.04, 3.0), Game.flat(Color(0.25, 0.3, 0.32), 0.9), false, Vector3(-12, 0, 0))   # tarp
	for x in [-1.7, 1.7]:
		cyl(tbl, Vector3(x, 1.2, 1.3), 0.04, 2.4, m_metal, false)

	# tents between the playground and the laundry poles
	var canvas := Game.flat(Color(0.28, 0.32, 0.22), 1.0)
	for p in [c + Vector3(9, 0, 7), c + Vector3(-8, 0, 8), c + Vector3(11, 0, -5)]:
		var t := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(2.6, 1.7, 3.6)
		t.mesh = pm
		t.material_override = canvas
		t.position = p + Vector3(0, 0.85, 0)
		t.rotation_degrees.y = rng.randf_range(-40, 40)
		b.add_child(t)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(2.0, 1.7, 3.6)
		cs.shape = sh
		_body_for(b).add_child(cs)
		cs.global_transform = t.global_transform
	for p in [c + Vector3(-9, 0, -6), c + Vector3(-8.4, 0, -7), c + Vector3(14, 0, 2)]:
		cyl(b, p + Vector3(0, 0.45, 0), 0.3, 0.9, m_rust)

	# the trader's kiosk (door faces the camp) and the shelter in the heating substation
	building(Vector3(10, 0, -10.5), 6, 4, 3.2, 0, m_wall3, "Kuzmich's kiosk", 0, false)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 1.0
	lamp.omni_range = 5.0
	lamp.position = Vector3(10, 2.6, -11)
	b.add_child(lamp)
	building(BUNKER, 10, 7, 4.0, 90, Game.mat("Planks037A", 2.0, Color(0.55, 0.4, 0.35)), "Heating substation (shelter)", 0, false)

	# floodlights bolted onto the yard lamp posts by the gates
	var pole := Game.mat("Concrete035", 2.0)
	for spec in [[Vector3(-5, 0, -15.5), Vector3(-8, 0, -45)], [Vector3(5, 0, -15.5), Vector3(8, 0, -45)],
			[Vector3(35.5, 0, -5), Vector3(65, 0, -8)], [Vector3(35.5, 0, 5), Vector3(65, 0, 8)]]:
		var p: Vector3 = spec[0]
		cyl(b, p + Vector3(0, 4.5, 0), 0.14, 9.0, pole, true, 0.1)
		box(b, p + Vector3(0, 8.7, 0), Vector3(0.7, 0.35, 0.45), Game.flat(Color(0.9, 0.9, 0.8), 0.3), false)
		var sl := SpotLight3D.new()
		sl.light_color = Color(0.85, 0.9, 1.0)
		sl.light_energy = 12.0
		sl.spot_range = 60.0
		sl.spot_angle = 40.0
		sl.shadow_enabled = true
		b.add_child(sl)
		sl.position = p + Vector3(0, 8.5, 0)
		sl.look_at(spec[1], Vector3.UP)
		floodlights.append(sl)

	# barricades closing the gaps between the blocks; gates where the yard roads come in
	_barricade(Vector2(-31.5, -18), Vector2(26, -18), [Vector2(28.2, 34.8)])     # north, gate at x = 0
	_barricade(Vector2(38.5, -16), Vector2(38.5, 14), [Vector2(12.7, 19.3)])     # east, gate at z = 0
	_barricade(Vector2(31, 47), Vector2(38.5, 47), [])                           # south-east corner
	_barricade(Vector2(-31.5, 28), Vector2(-31.5, 46), [])                       # south-west corner
	_barricade(Vector2(-31.5, 46), Vector2(-15, 46), [])
	var bag := Game.flat(Color(0.42, 0.38, 0.28), 1.0)
	for p in [Vector3(-4.2, 0.5, -15.8), Vector3(4.2, 0.5, -15.8)]:
		box(b, p, Vector3(1.8, 1.0, 0.8), bag)
	for p in [Vector3(36.5, 0.5, -4.2), Vector3(36.5, 0.5, 4.2)]:
		box(b, p, Vector3(0.8, 1.0, 1.8), bag)
	_blocked.append(Rect2(c.x - 13, c.z - 12, 28, 24))

## A wall of junk from a to b (x, z), leaving the given gaps (distances along it).
func _barricade(a: Vector2, b: Vector2, gaps: Array) -> void:
	var d := b - a
	var length := d.length()
	var dir := d / length
	var yaw := rad_to_deg(atan2(dir.x, dir.y))
	var slab_m := m_concrete
	var bin_m := Game.flat(Color(0.25, 0.32, 0.26), 0.8)
	var tyre_m := Game.flat(Color(0.07, 0.07, 0.07), 0.9)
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
		var piece := 3.0
		if r < 0.38:                         # toppled fence slab
			piece = 3.0
			var p := a + dir * (t + piece / 2)
			box(self, Vector3(p.x, 1.15, p.y), Vector3(0.3, 2.3, piece + 0.3), slab_m, true, Vector3(rng.randf_range(-7, 7), yaw + rng.randf_range(-4, 4), 0))
		elif r < 0.55 and length - t > 4.6:  # wrecked car on its side or wheels
			piece = 4.4
			var p := a + dir * (t + piece / 2)
			_car(Vector3(p.x, 0, p.y), yaw + rng.randf_range(-6, 6), Color(0.3, 0.27, 0.24).lerp(Color(0.45, 0.25, 0.18), rng.randf()))
		elif r < 0.7:                        # rubbish containers
			piece = 1.6
			var p := a + dir * (t + piece / 2)
			box(self, Vector3(p.x, 0.65, p.y), Vector3(1.3, 1.3, 1.6), bin_m, true, Vector3(0, yaw + rng.randf_range(-8, 8), 0))
		elif r < 0.85:                       # tyre stacks
			piece = 1.0
			var p := a + dir * (t + piece / 2)
			for k in 4:
				cyl(self, Vector3(p.x, 0.15 + k * 0.28, p.y), 0.45, 0.26, tyre_m, k == 0)
			box(self, Vector3(p.x, 0.6, p.y), Vector3(0.8, 1.2, 0.8), tyre_m, true)
		else:                                # sheet metal and pallets
			piece = 2.6
			var p := a + dir * (t + piece / 2)
			box(self, Vector3(p.x, 1.0, p.y), Vector3(0.1, 2.0, piece + 0.2), m_rust, true, Vector3(rng.randf_range(-10, 10), yaw, 0))
			box(self, Vector3(p.x, 0.6, p.y) + Vector3(dir.y, 0, -dir.x) * 0.4, Vector3(0.15, 1.2, 1.2), m_wood, false, Vector3(15, yaw, 0))
		t += piece - 0.15

## A building with an enterable ground floor (a shelter with loot) and solid
## upper floors. Entrances (`doors`, x offsets) are on the local +Z side.
func building(pos: Vector3, w: float, d: float, h: float, rot_y: float, wall: Material, label: String,
		n_crates := 2, windows := true, doors: Array = [0.0]) -> Node3D:
	var b := _node(pos, rot_y, label)
	b.set_meta("label", label)
	var t := 0.35
	var ih := 3.3 if h > 4.0 else h - 0.3
	var dw := 2.6
	var dh := 2.5
	var a: Vector3 = b.transform * Vector3(-w / 2, 0, -d / 2)
	var c: Vector3 = b.transform * Vector3(w / 2, 0, d / 2)
	_blocked.append(Rect2(Vector2(minf(a.x, c.x), minf(a.z, c.z)) - Vector2(3, 3), Vector2(absf(a.x - c.x), absf(a.z - c.z)) + Vector2(6, 6)))

	box(b, Vector3(0, 0.02, 0), Vector3(w, 0.04, d), m_floor)
	box(b, Vector3(0, ih / 2, -d / 2 + t / 2), Vector3(w, ih, t), wall)
	box(b, Vector3(-w / 2 + t / 2, ih / 2, 0), Vector3(t, ih, d - 2 * t), wall)
	box(b, Vector3(w / 2 - t / 2, ih / 2, 0), Vector3(t, ih, d - 2 * t), wall)
	# front wall, split around each entrance
	var ds: Array = doors.duplicate()
	ds.sort()
	var x0 := -w / 2
	for dx in ds:
		var seg: float = (dx - dw / 2) - x0
		if seg > 0.05:
			box(b, Vector3(x0 + seg / 2, ih / 2, d / 2 - t / 2), Vector3(seg, ih, t), wall)
		box(b, Vector3(dx, (dh + ih) / 2, d / 2 - t / 2), Vector3(dw, ih - dh, t), wall)
		box(b, Vector3(dx, dh + 0.25, d / 2 + 0.8), Vector3(dw + 1.6, 0.2, 1.6), m_concrete, false)   # canopy
		x0 = dx + dw / 2
	if w / 2 - x0 > 0.05:
		box(b, Vector3((x0 + w / 2) / 2, ih / 2, d / 2 - t / 2), Vector3(w / 2 - x0, ih, t), wall)
	if h > ih + 0.2:
		box(b, Vector3(0, ih + (h - ih) / 2, 0), Vector3(w, h - ih, d), wall)       # upper floors (solid)
	else:
		box(b, Vector3(0, ih + 0.15, 0), Vector3(w, 0.3, d), wall)
	box(b, Vector3(0, h + 0.4, 0), Vector3(w + 0.1, 0.8, d + 0.1), m_concrete, false)  # parapet band

	# inner partitions every ~12 m, each with a doorway in the middle
	var rooms := maxi(1, int(round(w / 12.0)))
	for i in range(1, rooms):
		var x := -w / 2 + w * i / rooms
		var half := (d - 2 * t - 2.2) / 2.0
		if half > 0.3:
			box(b, Vector3(x, ih / 2, -d / 2 + t + half / 2), Vector3(0.2, ih, half), wall)
			box(b, Vector3(x, ih / 2, d / 2 - t - half / 2), Vector3(0.2, ih, half), wall)

	if windows:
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

	for i in n_crates:
		var x := rng.randf_range(-w / 2 + 1.5, w / 2 - 1.5)
		var z := -d / 2 + t + 0.6 if rng.randf() < 0.6 else rng.randf_range(-d / 2 + 1.5, d / 2 - 2.5)
		_crate(b, Vector3(x, 0.42, z), label)
	return b

## Window grid on all four faces; balconies on the +Z face of tall blocks.
func _windows(b: Node3D, w: float, d: float, h: float, ih: float, balconies := false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var wm := BoxMesh.new()
	wm.size = Vector3(1.4, 1.5, 0.12)
	mm.mesh = wm
	var bal := MultiMesh.new()
	bal.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(2.8, 1.1, 1.2)
	bal.mesh = bm
	var xforms: Array[Transform3D] = []
	var bx: Array[Transform3D] = []
	var floor_h := 3.0
	var f := 0
	while true:
		var y := ih + 1.4 + f * floor_h
		if y > h - 0.8:
			break
		var n := int(w / 3.2)
		for i in n:
			var x := -w / 2 + (i + 0.5) * w / n
			xforms.append(Transform3D(Basis(), Vector3(x, y, d / 2 + 0.03)))
			xforms.append(Transform3D(Basis(), Vector3(x, y, -d / 2 - 0.03)))
			if balconies and i % 3 == 1 and y > 4.0:
				bx.append(Transform3D(Basis(), Vector3(x, y - 1.0, d / 2 + 0.6)))
		var m := int(d / 3.2)
		for i in m:
			var z := -d / 2 + (i + 0.5) * d / m
			xforms.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(w / 2 + 0.03, y, z)))
			xforms.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-w / 2 - 0.03, y, z)))
		f += 1
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m_window
	b.add_child(mmi)
	if not bx.is_empty():
		bal.instance_count = bx.size()
		for i in bx.size():
			bal.set_instance_transform(i, bx[i])
		var bmi := MultiMeshInstance3D.new()
		bmi.multimesh = bal
		bmi.material_override = m_concrete
		b.add_child(bmi)

# ------------------------------------------------------------ ground & streets
func _street(a: Vector2, b: Vector2, width: float, m: Material, y := 0.03) -> void:
	var mid := (a + b) / 2.0
	var length := a.distance_to(b)
	var yaw := rad_to_deg(atan2(b.x - a.x, b.y - a.y))
	box(self, Vector3(mid.x, y, mid.y), Vector3(width, 0.04, length), m, false, Vector3(0, yaw, 0))
	# keep trees off it (axis-aligned bounds of the strip)
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(width, width) * 0.5 - Vector2(2, 2)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(width, width) * 0.5 + Vector2(2, 2)
	_blocked.append(Rect2(lo, hi - lo))

func _ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(5000, 5000)
	mi.mesh = pm
	mi.material_override = Game.mat("Grass001", 5.0, Color(0.5, 0.56, 0.4))
	add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(900, 2, 900)
	cs.shape = sh
	cs.position = Vector3(0, -1, 0)
	_body.add_child(cs)
	# trampled earth in the yards
	var dm := Game.mat("Ground037", 6.0, Color(0.8, 0.8, 0.74))
	for i in 26:
		var p := Vector3(rng.randf_range(-90, 88), 0.012 + i * 0.0003, rng.randf_range(-84, 100))
		box(self, p, Vector3(rng.randf_range(18, 40), 0.02, rng.randf_range(14, 30)), dm, false, Vector3(0, rng.randf_range(0, 90), 0))
	var ym := Game.mat("Grass001", 4.0, Color(0.6, 0.62, 0.48))
	for p in [Vector3(-30, 0, 32), Vector3(30, 0, 32), Vector3(-75, 0, -10), Vector3(-10, 0, -62), Vector3(25, 0, 85),
			Vector3(-45, 0, 90), Vector3(70, 0, -10), Vector3(-80, 0, 50)]:
		box(self, p + Vector3(0, 0.02, 0), Vector3(rng.randf_range(16, 26), 0.02, rng.randf_range(12, 20)), ym, false, Vector3(0, rng.randf_range(-20, 20), 0))

	var am := Game.mat("Asphalt025C", 5.0, Color(0.8, 0.8, 0.8))
	var am2 := Game.mat("Asphalt025C", 4.0, Color(0.62, 0.62, 0.6))
	_street(Vector2(ROAD_X, -460), Vector2(ROAD_X, 460), 13.0, am, 0.035)      # the highway
	_street(Vector2(-104, -35), Vector2(ROAD_X - 6, -35), 7.0, am2)            # main street from the highway
	_street(Vector2(-52, -35), Vector2(-52, 101), 7.0, am2)                    # west street
	_street(Vector2(-52, 101), Vector2(ROAD_X - 6, 101), 7.0, am2)             # south street to the highway
	_street(Vector2(69, -35), Vector2(69, 101), 6.0, am2)                      # east lane
	# the yard's driveway: in at the north gate, along the entrances, out at the east gate
	_street(Vector2(0, -35), Vector2(0, -13), 5.0, am2, 0.031)
	_street(Vector2(2.5, -13), Vector2(-26, -13), 5.0, am2, 0.032)
	_street(Vector2(-26, -15.5), Vector2(-26, 40), 5.0, am2, 0.033)
	_street(Vector2(-28.5, 40), Vector2(33, 40), 5.0, am2, 0.032)
	_street(Vector2(33, 42.5), Vector2(33, 0), 5.0, am2, 0.033)
	_street(Vector2(30.5, 0), Vector2(69, 0), 5.0, am2, 0.031)
	_street(Vector2(-52, 66), Vector2(69, 66), 5.0, am2, 0.031)
	# dirt track west into the forest
	var dirt := Game.mat("Ground023", 4.0, Color(0.7, 0.62, 0.5))
	_street(Vector2(-104, -35), Vector2(-150, -52), 5.0, dirt, 0.025)
	_street(Vector2(-150, -52), Vector2(-200, -48), 5.0, dirt, 0.025)

# ------------------------------------------------------------ the microdistrict
func _district() -> void:
	#        centre                  w   d    h     rot   wall     label                     crates  balconies doors
	building(Vector3(-55, 0, -61), 58, 13, 28.5, 0, m_wall, "Block 2 (9 floors)", 3, true, [-18.0, 0.0, 18.0])
	building(Vector3(4, 0, -66), 46, 13, 37.5, 4, m_wall3, "Block 4 (12 floors)", 3, true, [-14.0, 0.0, 14.0])
	building(Vector3(59, 0, -66), 18, 18, 49.5, -18, m_wall2, "Tower (16 floors)", 3)
	building(Vector3(-90, 0, -2), 40, 12, 16.0, 90, m_wall2, "Khrushchyovka (5 floors)", 3, true, [-10.0, 10.0])
	building(Vector3(-38, 0, 6), 44, 13, 28.5, 90, m_wall, "Block 6 (9 floors)", 3, true, [-12.0, 12.0])
	building(Vector3(44, 0, -22), 36, 12, 16.0, 0, m_wall3, "Block 8 (5 floors)", 2, true, [-9.0, 9.0])
	building(Vector3(45, 0, 33), 38, 13, 37.5, -90, m_wall2, "Block 10 (12 floors)", 3, true, [-10.0, 10.0])
	building(Vector3(8, 0, 52), 46, 13, 28.5, 180, m_wall, "Block 12 (9 floors)", 3, true, [-14.0, 0.0, 14.0])
	building(Vector3(-79, 0, 73), 40, 12, 16.0, 165, m_wall3, "Block 14 (5 floors)", 2, true, [-10.0, 10.0])
	building(Vector3(-10, 0, 84), 50, 13, 28.5, 178, m_wall2, "Block 16 (9 floors)", 3, true, [-15.0, 0.0, 15.0])
	building(Vector3(49, 0, 82), 18, 18, 49.5, 12, m_wall, "Tower 2 (16 floors)", 2)
	# public buildings
	building(Vector3(-81, 0, 40), 34, 16, 10.0, 90, m_wall3, "School No. 2", 4, false, [-8.0, 8.0])
	building(Vector3(-71, 0, 32), 12, 12, 7.0, 180, m_wall3, "School gym", 1, false)
	building(Vector3(-70, 0, -17), 20, 12, 7.0, 30, m_wall2, "Kindergarten", 3)
	building(Vector3(82, 0, -53), 24, 14, 5.0, -90, m_wall3, "Grocery store", 3, false)
	building(Vector3(83, 0, 32), 18, 12, 9.0, -90, Game.mat("Planks037A", 2.5, Color(0.5, 0.36, 0.3)), "Boiler house", 2, false)
	cyl(self, Vector3(92, 23, 41), 1.6, 46.0, Game.mat("Planks037A", 1.5, Color(0.55, 0.38, 0.32)), true, 1.0)   # chimney
	building(Vector3(-10, 0, -86), 36, 6, 3.0, 0, m_concrete, "Garages (north)", 3, false, [-12.0, 0.0, 12.0])
	building(Vector3(23, 0, -6), 6, 5, 4.2, 0, Game.mat("Planks037A", 2.0, Color(0.55, 0.4, 0.35)), "Transformer substation", 1, false)
	building(Vector3(80, 0, -26), 8, 6, 3.4, -90, m_wall3, "Kiosk", 1, false)
	building(Vector3(90, 0, 88), 14, 10, 4.0, -90, m_concrete, "Bus depot office", 2, false)
	# infill: more blocks so the district is dense
	building(Vector3(-95, 0, -63), 30, 12, 16.0, 90, m_wall3, "Block 1 (5 floors)", 2, true, [-8.0, 8.0])
	building(Vector3(37, 0, -53), 20, 12, 16.0, 90, m_wall2, "Block 3 (5 floors)", 2, true, [0.0])
	building(Vector3(84, 0, 0), 30, 12, 28.5, -90, m_wall, "Block 11 (9 floors)", 3, true, [-8.0, 8.0])
	building(Vector3(84, 0, 62), 30, 12, 16.0, -90, m_wall3, "Block 13 (5 floors)", 2, true, [-8.0, 8.0])
	building(Vector3(-34, 0, 112), 34, 12, 16.0, 0, m_wall, "Block 18 (5 floors)", 2, true, [-9.0, 9.0])
	building(Vector3(-41, 0, -86), 22, 6, 3.0, 0, m_concrete, "Garages (west)", 2, false, [-7.0, 7.0])

	# playgrounds
	_playground(Vector3(-13, 0, 26), 5)
	_playground(Vector3(26, 0, 79), -10)
	# laundry poles, bins and benches
	for z in [30.0, 34.0]:
		for x in [12.0, 24.0]:
			cyl(self, Vector3(x, 1.2, z), 0.05, 2.4, m_metal, true)
		box(self, Vector3(18, 2.3, z), Vector3(12, 0.02, 0.02), m_metal, false)
	for p in [Vector3(18, 0.6, -53), Vector3(19.6, 0.6, -53), Vector3(-36, 0.6, 46), Vector3(60, 0.6, 10), Vector3(-57.5, 0.6, 54), Vector3(73, 0.6, -58)]:
		box(self, p, Vector3(1.4, 1.2, 1.0), Game.flat(Color(0.25, 0.32, 0.26), 0.8))
	for i in 14:
		var p := Vector3(rng.randf_range(-85, 85), 0.25, rng.randf_range(-80, 98))
		if absf(p.x) < BASE + 10 and absf(p.z) < BASE + 10:
			continue
		if _free(Vector2(p.x, p.z), 1.0):
			box(self, p, Vector3(1.8, 0.5, 0.5), m_wood, true, Vector3(0, rng.randf_range(0, 180), 0))

	# parked and burnt-out cars
	var paint := [Color(0.35, 0.4, 0.3), Color(0.45, 0.25, 0.2), Color(0.5, 0.48, 0.4), Color(0.25, 0.3, 0.38), Color(0.15, 0.13, 0.12)]
	for spot in [[Vector3(-19, 0, -24.5), 90.0], [Vector3(-12, 0, -24.5), 92.0], [Vector3(14, 0, 24.5), 88.0],
			[Vector3(24.5, 0, -12), 3.0], [Vector3(-30, 0, -37.5), 88.0], [Vector3(40, 0, -32.5), 95.0], [Vector3(-49.5, 0, 30), 4.0],
			[Vector3(-54.5, 0, 88), 176.0], [Vector3(60, 0, 103), 92.0], [Vector3(71, 0, 50), -3.0], [Vector3(-88, 0, -32.5), 80.0]]:
		_car(spot[0], spot[1], paint[rng.randi() % paint.size()])

	# rubble and debris
	for i in 30:
		var p := Vector3(rng.randf_range(-98, 94), 0.25, rng.randf_range(-88, 104))
		if absf(p.x) < BASE + 3 and absf(p.z) < BASE + 3:
			continue
		var s := rng.randf_range(0.4, 1.2)
		box(self, p, Vector3(s * 1.6, s * 0.6, s), m_concrete, true, Vector3(rng.randf_range(-15, 15), rng.randf_range(0, 180), rng.randf_range(-10, 10)))


func _playground(at: Vector3, yaw: float) -> void:
	var pg := _node(at, yaw, "Playground")
	for x in [-2.0, 2.0]:
		box(pg, Vector3(x, 1.25, -1.0), Vector3(0.1, 2.5, 0.1), m_metal, false)
		box(pg, Vector3(x, 1.25, 1.0), Vector3(0.1, 2.5, 0.1), m_metal, false)
	box(pg, Vector3(0, 2.5, -1.0), Vector3(4.2, 0.1, 0.1), m_metal)
	box(pg, Vector3(0, 2.5, 1.0), Vector3(4.2, 0.1, 0.1), m_metal)
	box(pg, Vector3(-1, 0.5, 0), Vector3(0.5, 0.05, 0.25), m_wood, false)
	box(pg, Vector3(5, 0.9, 4), Vector3(0.8, 0.1, 3.4), m_metal, true, Vector3(28, 0, 0))
	box(pg, Vector3(5, 0.85, 5.9), Vector3(0.8, 1.7, 0.8), m_metal)
	for i in 4:
		var a := i * PI / 2
		box(pg, Vector3(-5 + cos(a) * 1.5, 0.15, 5 + sin(a) * 1.5), Vector3(3.2 if i % 2 == 0 else 0.2, 0.3, 0.2 if i % 2 == 0 else 3.2), m_wood)
	_blocked.append(Rect2(at.x - 9, at.z - 9, 18, 18))

func _car(p: Vector3, yaw: float, col: Color) -> void:
	var car := _node(p, yaw, "Car")
	var m := Game.flat(col, 0.8)
	box(car, Vector3(0, 0.75, 0), Vector3(1.7, 0.8, 4.1), m)
	box(car, Vector3(0, 1.45, -0.2), Vector3(1.5, 0.6, 2.0), m, false)
	box(car, Vector3(0, 1.45, -0.2), Vector3(1.52, 0.45, 1.6), m_window, false)
	for wpos in [Vector3(-0.8, 0.35, 1.3), Vector3(0.8, 0.35, 1.3), Vector3(-0.8, 0.35, -1.3), Vector3(0.8, 0.35, -1.3)]:
		var wheel := cyl(car, wpos, 0.33, 0.2, Game.flat(Color(0.08, 0.08, 0.08)), false)
		wheel.rotation_degrees.z = 90

func _truck(p: Vector3, yaw: float, col: Color, tilt := 0.0) -> void:
	var t := _node(p, yaw, "Truck")
	t.rotation_degrees.z = tilt
	var cab := Game.flat(col, 0.7)
	var cargo := Game.flat(col.lerp(Color(0.4, 0.4, 0.38), 0.6), 0.85)
	box(t, Vector3(0, 1.7, -4.6), Vector3(2.5, 2.4, 2.2), cab)                # cab
	box(t, Vector3(0, 2.1, -4.0), Vector3(2.3, 0.9, 0.05), m_window, false)   # windscreen-ish band
	box(t, Vector3(0, 2.0, 1.2), Vector3(2.5, 2.9, 8.0), cargo)               # box body
	box(t, Vector3(0, 0.55, -1.5), Vector3(1.0, 0.4, 11.0), m_metal, false)   # chassis
	for z in [-4.6, -0.4, 3.4]:
		for x in [-1.1, 1.1]:
			var wheel := cyl(t, Vector3(x, 0.5, z), 0.5, 0.35, Game.flat(Color(0.08, 0.08, 0.08)), false)
			wheel.rotation_degrees.z = 90

# ------------------------------------------------------------ the highway
func _road() -> void:
	var cols := [Color(0.35, 0.42, 0.3), Color(0.5, 0.25, 0.18), Color(0.3, 0.33, 0.4), Color(0.55, 0.5, 0.35)]
	var trucks := [[Vector3(ROAD_X - 3, 0, -150), 2.0, 0.0], [Vector3(ROAD_X + 3, 0, -118), 178.0, 0.0],
		[Vector3(ROAD_X - 2, 0, -70), 25.0, 0.0], [Vector3(ROAD_X + 9, 0, -20), 160.0, 7.0],
		[Vector3(ROAD_X + 3, 0, 40), 181.0, 0.0], [Vector3(ROAD_X - 3, 0, 72), -4.0, 0.0],
		[Vector3(ROAD_X - 1, 0, 140), 70.0, 0.0], [Vector3(ROAD_X + 3, 0, 160), 180.0, 0.0]]
	for i in trucks.size():
		var tr: Array = trucks[i]
		_truck(tr[0], tr[1], cols[i % cols.size()], tr[2])
	for p in [Vector3(ROAD_X + 3, 0, -35), Vector3(ROAD_X - 3, 0, 100), Vector3(ROAD_X + 2, 0, 128)]:
		_car(p, rng.randf_range(-30, 30) + 180.0 * float(rng.randi() % 2), Color(0.3, 0.28, 0.25))
	# a bus stop shelter where the main street meets the highway
	var bs := _node(Vector3(ROAD_X - 9, 0, -43), 90, "Bus stop")
	box(bs, Vector3(0, 1.2, -0.9), Vector3(4.0, 2.4, 0.1), m_concrete)
	box(bs, Vector3(0, 2.45, 0), Vector3(4.2, 0.12, 2.0), m_concrete, false)
	box(bs, Vector3(0, 0.45, -0.5), Vector3(3.6, 0.1, 0.5), m_wood)
	# concrete road barriers left from an old checkpoint
	for z in [-20.0, -16.0]:
		box(self, Vector3(ROAD_X + rng.randf_range(-4, 4), 0.45, z), Vector3(2.0, 0.9, 0.6), m_concrete, true, Vector3(0, rng.randf_range(-30, 30), 0))

# ------------------------------------------------------------ the world beyond
# Segments (pylon steel, wires, pipes) are collected into a few MultiMeshes.
var _steel: Array[Transform3D] = []
var _wires: Array[Transform3D] = []
var _pipes: Array[Transform3D] = []
var _pipe_supports: Array[Transform3D] = []

## Transform that stretches a unit box/cylinder (along its Y axis) from a to b.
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
	_blocked.append(Rect2(ROAD_X + 4, 24, 600, 12))           # heating main heading east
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
	_street_poles()
	_flush_segments()

## Chernobyl NPP silhouette, ~700 m south-east of the district.
func _npp(c: Vector3) -> void:
	var n := _node(c, rad_to_deg(atan2(-c.x, -c.z)), "ChernobylNPP")
	var white := Game.flat(Color(0.78, 0.8, 0.82), 0.8)
	var grey := Game.flat(Color(0.6, 0.62, 0.64), 0.9)
	var silver := Game.flat(Color(0.82, 0.84, 0.86), 0.35)
	box(n, Vector3(0, 22, 40), Vector3(430, 44, 52), white, false)                 # turbine hall
	box(n, Vector3(0, 46, 40), Vector3(430, 4, 46), grey, false)
	for x in [-170.0, -80.0, 20.0]:                                                # reactor units 1-3
		box(n, Vector3(x, 36, -28), Vector3(72, 72, 70), grey, false)
		box(n, Vector3(x, 76, -28), Vector3(40, 10, 40), white, false)
	# unit 4 under the New Safe Confinement arch
	var arch := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 105.0
	am.bottom_radius = 105.0
	am.height = 165.0
	am.radial_segments = 48
	arch.mesh = am
	arch.material_override = silver
	arch.rotation_degrees = Vector3(90, 0, 0)
	arch.position = Vector3(150, -12, -30)
	n.add_child(arch)
	box(n, Vector3(150, 30, 52), Vector3(150, 60, 4), grey, false)                 # end wall facing us
	# ventilation stack: red and white bands inside a steel lattice
	var sx := 75.0
	var sz := -30.0
	var red := Game.flat(Color(0.7, 0.12, 0.1), 0.7)
	for i in 10:
		var y0 := 70.0 + i * 9.0
		var r0 := lerpf(7.5, 4.5, i / 10.0)
		var mi := cyl(n, Vector3(sx, y0 + 4.5, sz), r0, 9.0, red if i % 2 == 0 else white, false, r0 - 0.3)
		mi.name = "Stack"
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var base := n.transform * Vector3(sx + corner.x * 11, 70, sz + corner.y * 11)
		var top := n.transform * Vector3(sx + corner.x * 6, 160, sz + corner.y * 6)
		_steel.append(_seg(base, top, 0.9))
	for k in 7:
		var y := 70.0 + k * 15.0
		var hw := lerpf(11.0, 6.0, (y - 70.0) / 90.0)
		for e in 4:
			var a2 := Vector2(-1, -1).rotated(e * PI / 2) * hw
			var b2 := Vector2(-1, -1).rotated((e + 1) * PI / 2) * hw
			_steel.append(_seg(n.transform * Vector3(sx + a2.x, y, sz + a2.y), n.transform * Vector3(sx + b2.x, y, sz + b2.y), 0.6))
	var lamp := Game.flat(Color(1.0, 0.1, 0.05), 0.4, 12.0)
	for y in [118.0, 160.0]:
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.6
		sm.height = 3.2
		s.mesh = sm
		s.material_override = lamp
		s.position = Vector3(sx, y + 1.0, sz + 6.5)
		n.add_child(s)
	# unfinished cooling towers of units 5 and 6
	var conc := Game.flat(Color(0.66, 0.66, 0.64), 0.95)
	for x in [330.0, 450.0]:
		cyl(n, Vector3(x, 45, -170), 58.0, 90.0, conc, false, 44.0)
		cyl(n, Vector3(x, 112, -170), 44.0, 44.0, conc, false, 48.0)
	# cranes over the unfinished units
	for x in [300.0, 380.0]:
		_steel.append(_seg(n.transform * Vector3(x, 0, -110), n.transform * Vector3(x, 110, -110), 2.0))
		_steel.append(_seg(n.transform * Vector3(x - 15, 108, -110), n.transform * Vector3(x + 55, 108, -110), 1.4))

## The ferris wheel and a row of Pripyat high-rises far to the north.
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
	var f := Game.load_glb("res://assets/models/ferris.glb")
	if f:
		add_child(f)
		f.position = c + Vector3(20, 0, -40)
		var bb := Game.local_aabb(f)
		if bb.size.y > 0.01:
			var sc := 36.0 / bb.size.y
			f.scale = Vector3.ONE * sc
			f.position -= Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) * sc
		f.rotation_degrees.y = 15

## The Duga over-the-horizon radar: a wall of masts, faint in the haze.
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

## Steel pylons marching through a cleared corridor south of the district.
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
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for c in corners:
		_steel.append(_seg(b + Vector3(c.x * 3.5, 0, c.y * 3.5), b + Vector3(c.x * 0.8, h, c.y * 0.8), 0.25))
	for k in 6:
		var y := 4.0 + k * 5.0
		var hw := lerpf(3.5, 0.8, y / h)
		for e in 4:
			var a2: Vector2 = corners[e] * hw
			var b2: Vector2 = corners[(e + 1) % 4] * hw
			_steel.append(_seg(b + Vector3(a2.x, y, a2.y), b + Vector3(b2.x, y, b2.y), 0.15))
			_steel.append(_seg(b + Vector3(a2.x, y, a2.y), b + Vector3(b2.x, y + 5.0, b2.y), 0.1))
	_steel.append(_seg(b + Vector3(0, 24, -9), b + Vector3(0, 24, 9), 0.35))   # lower arm
	_steel.append(_seg(b + Vector3(0, 31, -6), b + Vector3(0, 31, 6), 0.35))   # upper arm
	return [b + Vector3(0, 22.5, -8.5), b + Vector3(0, 22.5, 8.5), b + Vector3(0, 29.5, -5.5), b + Vector3(0, 29.5, 5.5)]

func _wire(a: Vector3, b: Vector3) -> void:
	var n := 6
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, 4.0 * 4.0 * t * (1.0 - t), 0)   # sag
		_wires.append(_seg(prev, p, 0.05))
		prev = p

## Twin insulated heating pipes on low supports, arching over roads.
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

## Concrete street poles with a sagging wire along the main street.
func _street_poles() -> void:
	var prev := Vector3.ZERO
	var x := -100.0
	var first := true
	while x <= ROAD_X - 8.0:
		var p := Vector3(x, 0, -40.5)
		_steel.append(_seg(p, p + Vector3(0, 9, 0), 0.3))
		_steel.append(_seg(p + Vector3(-0.8, 8.6, 0), p + Vector3(0.8, 8.6, 0), 0.12))
		var top := p + Vector3(0, 8.6, 0)
		if not first:
			_wire(prev, top)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.35, 9, 0.35)
		cs.shape = sh
		cs.position = p + Vector3(0, 4.5, 0)
		_body.add_child(cs)
		prev = top
		first = false
		x += 32.0

func _flush_segments() -> void:
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	_mm(_steel, unit, Game.flat(Color(0.32, 0.33, 0.33), 0.6))
	_mm(_wires, unit, Game.flat(Color(0.08, 0.08, 0.08), 0.5))
	var pipe_mesh := _cyl_mesh(1.0, 1.0, 1.0)
	pipe_mesh.radial_segments = 10
	_mm(_pipes, pipe_mesh, Game.flat(Color(0.62, 0.6, 0.55), 0.7))
	_mm(_pipe_supports, unit, m_concrete)

# ------------------------------------------------------------ trees and bounds
func _free(p: Vector2, margin := 0.0) -> bool:
	for r in _blocked:
		if r.grow(margin).has_point(p):
			return false
	return true

## Birches in the yards; a dense mixed forest from the district edge to the
## end of the world (and well beyond, so the horizon is forest).
func _forest() -> void:
	var b_trunk: Array[Transform3D] = []
	var b_crown: Array[Transform3D] = []
	var p_trunk: Array[Transform3D] = []
	var p_crown: Array[Transform3D] = []
	var district := Rect2(-104, -97, 200, 219)
	# yard trees
	var tries := 0
	while b_trunk.size() < 170 and tries < 6000:
		tries += 1
		var p := Vector2(rng.randf_range(district.position.x, district.end.x), rng.randf_range(district.position.y, district.end.y))
		if _free(p):
			_birch(p, rng.randf_range(0.8, 1.3), b_trunk, b_crown, true)
	# forest on a jittered grid
	var step := 6.5
	var x := -330.0
	while x < 330.0:
		var z := -330.0
		while z < 330.0:
			var p := Vector2(x + rng.randf_range(-2.5, 2.5), z + rng.randf_range(-2.5, 2.5))
			z += step
			# a ragged forest edge that creeps into the outer yards
			var wobble := 6.0 + 9.0 * (0.5 + 0.5 * sin(p.x * 0.045 + 1.3) * cos(p.y * 0.06 - 0.4))
			if district.grow(-wobble).has_point(p) or not _free(p):
				continue
			# thin the very edge of the forest so it starts gradually
			var edge := maxf(maxf(district.position.x - p.x, p.x - district.end.x), maxf(district.position.y - p.y, p.y - district.end.y))
			if edge < 12.0 and rng.randf() < 0.55:
				continue
			var inside := absf(p.x) < HALF + 4 and absf(p.y) < HALF + 4
			if rng.randf() < 0.62:
				_pine(p, rng.randf_range(0.8, 1.35), p_trunk, p_crown, inside)
			else:
				_birch(p, rng.randf_range(0.8, 1.3), b_trunk, b_crown, inside)
		x += step
	_mm(b_trunk, _cyl_mesh(0.1, 0.2, 7.0), Game.flat(Color(0.78, 0.76, 0.7), 0.9))
	_mm(b_crown, _sphere_mesh(), Game.flat(Color(0.28, 0.33, 0.17), 1.0))
	_mm(p_trunk, _cyl_mesh(0.12, 0.25, 10.0), Game.flat(Color(0.3, 0.22, 0.16), 0.9))
	_mm(p_crown, _cyl_mesh(0.0, 1.0, 1.0), Game.flat(Color(0.13, 0.2, 0.12), 1.0))
	print("[world] trees: %d birches, %d pines" % [b_trunk.size(), p_trunk.size()])

func _birch(p: Vector2, s: float, trunks: Array[Transform3D], crowns: Array[Transform3D], collide: bool) -> void:
	var lean := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0, 0.08))
	trunks.append(Transform3D(lean.scaled(Vector3(s, s, s)), Vector3(p.x, 3.5 * s, p.y)))
	for k in 2:
		var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(4.8, 7.2), rng.randf_range(-1, 1)) * s
		var cs := Vector3(rng.randf_range(1.5, 2.4), rng.randf_range(1.8, 2.6), rng.randf_range(1.5, 2.4)) * s
		crowns.append(Transform3D(Basis().scaled(cs), Vector3(p.x, 0, p.y) + off))
	if collide:
		_trunk_shape(p, 0.25 * s, 7.0 * s)

func _pine(p: Vector2, s: float, trunks: Array[Transform3D], crowns: Array[Transform3D], collide: bool) -> void:
	trunks.append(Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(p.x, 5.0 * s, p.y)))
	crowns.append(Transform3D(Basis().scaled(Vector3(2.6, 7.0, 2.6) * s), Vector3(p.x, 7.5 * s, p.y)))
	crowns.append(Transform3D(Basis().scaled(Vector3(1.8, 5.0, 1.8) * s), Vector3(p.x, 11.0 * s, p.y)))
	if collide:
		_trunk_shape(p, 0.3 * s, 10.0 * s)

func _trunk_shape(p: Vector2, r: float, h: float) -> void:
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	col.shape = sh
	col.position = Vector3(p.x, h / 2.0, p.y)
	_body.add_child(col)

func _cyl_mesh(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 8
	m.rings = 1
	return m

func _sphere_mesh() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 10
	m.rings = 6
	return m

func _mm(xf: Array[Transform3D], mesh: Mesh, m: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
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
