extends "res://scripts/world.gd"
## The way to the plant (docs/campaign.md, step 5): about 380 m from the forest edge, down a
## power-line corridor, through boggy clearings and an army checkpoint, in at a breach in the
## plant's fence, to the unfinished cooling tower of Unit 5, where the Heart hangs.
## main.gd builds this instead of world.gd when the trip starts (Game.launch == "expedition"),
## so it has the same interface. Everything lives inside |x|, |z| < 165.

const START := Vector3(-150, 0, -140)
const START_YAW := -2.356                       # facing south-east, down the corridor
const WAY := [Vector2(-150, -140), Vector2(-100, -96), Vector2(-60, -58), Vector2(-22, -26), Vector2(12, 2), Vector2(38, 26),
	Vector2(66, 38), Vector2(92, 52), Vector2(114, 68), Vector2(115, 82), Vector2(115, 114)]
const CHECKPOINTS := [Vector3(-60, 0, -58), Vector3(38, 0, 26), Vector3(92, 0, 52), Vector3(115, 0, 76)]
const CP_NAMES := ["the dogs' corridor", "the bog", "the army checkpoint", "the plant"]
const TOWER := Vector3(115, 0, 122)
const TOWER_R := 40.0                           # inside, at the foot
const TOWER_H := 70.0
const WALL := 1.0
const GAP_COLS := [89, 90, 91]                  # the doorway, six metres wide, in the north
const COLS := 120
const FENCE_Z := 68.0
const BREACH := Vector2(108, 120)               # x from, x to
const HEART_UP := 2.8                           # the Heart floats this high over the pedestal
const HOLD := 3.0                               # seconds of holding E to take the Heart
const CollapsedAt := Vector2(-13.5, 2.0)        # (the bunker stairs' hole in the ground (ground.gd) is under this)

var _cum: Array[float] = []
var _pools: Array = []                  # [centre Vector2, radius, water level]
var _fields: Array = []                 # for anomalies.gd
var _floor := 0.0                       # the tower's floor
var _build_ms := 0
var _reached := 0                       # checkpoints passed
var _best_t := 0.0
var _spawned := false
var _mobs: Array = []
var _story_d := {}
var _water: Material
var _mist_mat: ShaderMaterial
var _cat_proto: MeshInstance3D
var _grass_clears := [1.0, 4.0, 12.0]

# the Heart
var _heart: Node3D
var _heart_model: Node3D
var _heart_light: OmniLight3D
var _heart_haze: MeshInstance3D
var _heart_mat: Array[StandardMaterial3D] = []
var _heart_sm: Array[ShaderMaterial] = []
var _heart_orbit: Array = []         # [Node3D, turns per second]
var _heart_pos := Vector3.ZERO
var _heart_spot: Spot
var _state := "idle"                    # idle, holding, quiet, greed
var _hold := 0.0
var _pulse := 0.0
var _beat := 0.0
var _flare := 0.0                       # 0 normal, up to 1 white flash (the Heart cracks)
var _dying := 1.0                       # 1 -> 0 as the light dies
var _calling := 0.0                     # seconds left of calling the mutants
var _pda_spot: Spot
var _pda_taken := false
var _arrived := false

## Something to look at and press E on.
class Spot extends StaticBody3D:
	var ask: Callable
	var act: Callable
	func prompt() -> String:
		return ask.call()
	func interact(who) -> void:
		act.call(who)

func _init() -> void:
	_cum = [0.0]
	for i in range(1, WAY.size()):
		_cum.append(_cum[i - 1] + (WAY[i] as Vector2).distance_to(WAY[i - 1]))

# ------------------------------------------------------------ the way
func _wt(i: int) -> float:
	return _cum[i]

func _seg_of(t: float) -> int:
	for i in range(1, _cum.size()):
		if t <= _cum[i]:
			return i - 1
	return _cum.size() - 2

func _heading(i: int) -> Vector2:
	return ((WAY[i + 1] as Vector2) - (WAY[i] as Vector2)).normalized()

## A point `t` metres along the way and `side` metres to the left of it (looking the way it goes).
func _on_way(t: float, side := 0.0) -> Vector3:
	t = clampf(t, 0.0, _cum[-1])
	var i := _seg_of(t)
	var d := _heading(i)
	var p: Vector2 = (WAY[i] as Vector2) + d * (t - _cum[i]) + Vector2(d.y, -d.x) * side
	return Vector3(p.x, 0, p.y)

func _yaw_at(t: float) -> float:
	var d := _heading(_seg_of(t))
	return rad_to_deg(atan2(-d.x, -d.y))        # a model that faces -z, turned to face along the way

## [distance along the way, distance from it] of the nearest point on it.
func _way_at(p: Vector2) -> Vector2:
	var best := Vector2(0, 1e9)
	for i in WAY.size() - 1:
		var a: Vector2 = WAY[i]
		var b: Vector2 = WAY[i + 1]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := p.distance_to(q)
		if d < best.y:
			best = Vector2(_cum[i] + a.distance_to(q), d)
	return best

func checkpoint(pos: Vector3) -> Vector3:
	var t := maxf(_best_t, _way_at(Vector2(pos.x, pos.z)).x)
	var n := 0
	for i in CHECKPOINTS.size():
		if t >= _way_at(Vector2(CHECKPOINTS[i].x, CHECKPOINTS[i].z)).x - 1.0:
			n = i + 1
	return START if n == 0 else ground.on(CHECKPOINTS[n - 1])

func trip_fields() -> Array:
	return _fields

# ------------------------------------------------------------ build
func build() -> void:
	var t0 := Time.get_ticks_msec()
	rng.seed = 2026
	rh.seed = 77
	m_concrete = Game.mat("Concrete035", 3.0, Color(0.72, 0.71, 0.68))
	m_floor = Game.mat("Concrete044D", 3.0, Color(0.6, 0.6, 0.58))
	m_rust = Game.mat("Rust009", 2.0)
	m_wood = Game.mat("Planks037A", 1.5, Color(0.6, 0.56, 0.5))
	m_metal = Game.mat("Rust009", 1.5, Color(0.6, 0.58, 0.56))
	_water = _water_material()
	_body = StaticBody3D.new()
	_body.name = "Props"
	add_child(_body)
	Kit.reset()
	_story_d = _load_story()

	await _stage(0.05, "Asking the way to the plant")
	_streets_of_the_way()
	ground = Ground.new()
	ground.district = Rect2(1200, 1200, 10, 10)          # all of it is forest and bog
	ground.prepare([], streets, [])
	_shape_land()
	add_child(ground)
	ground.build(_body)
	await _stage(0.3, "Reading the old map")
	_corridor()
	_bog()
	await _stage(0.45, "Crossing the bog")
	_army()
	_fence()
	_far_plant()
	await _stage(0.6, "Climbing the tower")
	_cooling()
	_heart_build()
	_pda_build()
	await _vegetation()
	_mark_places()
	ground.finish()
	_bounds()
	_flush_segments()
	Kit.flush(self)
	await _stage(0.9, "Almost there")
	_build_ms = Time.get_ticks_msec() - t0

func _load_story() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	return (d as Dictionary).get("trip", {}) if d is Dictionary else {}

func _streets_of_the_way() -> void:
	# a faint dirt track the whole way (not through _street(): that would block a whole rectangle of forest)
	for i in WAY.size() - 1:
		streets.append([WAY[i], WAY[i + 1], 2.8, "dirt"])
	streets.append([Vector2(75, 122), Vector2(155, 122), 80.0, "dirt"])      # bare earth in the tower
	streets.append([Vector2(30, 112), Vector2(165, 112), 78.0, "dirt"])      # and over the plant's yard
	# keep the forest off the way
	var t := 0.0
	while t < _cum[-1]:
		var p := _on_way(t)
		var w := 30.0 if t < _wt(2) else (18.0 if t < _wt(5) else 12.0)      # the power-line corridor is wide
		_clear(Vector2(p.x, p.z), w * 0.5)
		t += 4.0
	_clear(Vector2(115, 150), 60.0)                  # the tower
	_blocked.append(Rect2(20, FENCE_Z + 1.0, 400, 400))   # the plant: bare ground
	_blocked.append(Rect2(160, 150, 300, 300))

func _clear(c: Vector2, half: float) -> void:
	_blocked.append(Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0))

# ------------------------------------------------------------ the land
func _cells(c: Vector2, reach: float, f: Callable) -> void:
	for iz in range(maxi(0, int(floorf(c.y - reach)) + Ground.HALF), mini(Ground.N, int(ceilf(c.y + reach)) + Ground.HALF + 1)):
		for ix in range(maxi(0, int(floorf(c.x - reach)) + Ground.HALF), mini(Ground.N, int(ceilf(c.x + reach)) + Ground.HALF + 1)):
			f.call(iz * Ground.N + ix, Vector2(ix - Ground.HALF, iz - Ground.HALF))

## Level the ground to height `y` (the height at the middle if not given) inside r_in, blended out to r_out.
func _level(c: Vector2, r_in: float, r_out: float, y := INF) -> float:
	var to := ground.at(c.x, c.y) if y == INF else y
	_cells(c, r_out, func(i: int, p: Vector2) -> void:
		var w := 1.0 - smoothstep(r_in, r_out, p.distance_to(c))
		ground.h[i] = lerpf(ground.h[i], to, w))
	return to

## A bowl in the ground.
func _dent(c: Vector2, r: float, depth: float) -> void:
	_cells(c, r * 1.2, func(i: int, p: Vector2) -> void:
		ground.h[i] -= depth * (1.0 - smoothstep(r * 0.3, r * 1.15, p.distance_to(c))))

## A long bank across the way, with a cutting `gap_w` wide at `gap_at` metres from its start.
func _bank(a: Vector2, b: Vector2, height: float, flat_w: float, slope_w: float, gap_at: float, gap_w: float) -> void:
	var dir := (b - a).normalized()
	var length := a.distance_to(b)
	var reach := flat_w + slope_w + 2.0
	_cells((a + b) * 0.5, length * 0.5 + reach, func(i: int, p: Vector2) -> void:
		var t := (p - a).dot(dir)
		var across := 1.0 - smoothstep(flat_w, flat_w + slope_w, absf((p - a).cross(dir)))
		var ends := smoothstep(0.0, 8.0, minf(t, length - t))
		var cut := smoothstep(gap_w * 0.5, gap_w * 0.5 + 7.0, absf(t - gap_at))
		ground.h[i] += height * across * ends * cut)

func _shape_land() -> void:
	_level(Vector2(START.x, START.z), 9.0, 18.0, 0.0)                     # the player starts at y = 0
	var tc := Vector2(TOWER.x, TOWER.z)
	_floor = _level(tc, TOWER_R + 5.0, TOWER_R + 22.0)
	_level(Vector2(115, 80), 10.0, 20.0, _floor)                        # the breach and the doorway: one level
	var army := _on_way(_wt(6) + 6.0)
	_level(Vector2(army.x, army.z), 12.0, 24.0)
	# pools: levelled first so that the water lies flat, then a bowl
	var specs := [[140.0, 6.0, 6.0], [153.0, -10.0, 8.0], [182.0, 7.0, 7.0], [194.0, -7.0, 5.0], [226.0, -8.0, 6.0], [236.0, 9.0, 5.0], [206.0, 12.0, 6.0]]
	for s in specs:
		var p := _on_way(s[0], s[1])
		var c := Vector2(p.x, p.z)
		var hc := _level(c, s[2] * 1.5, s[2] * 1.5 + 5.0)
		_dent(c, s[2], 0.55)
		_pools.append([c, s[2], hc - 0.12])
		_clear(c, s[2] * 1.2)
	# the bank by the army checkpoint, across the way, with a cutting for the track
	var dir := _heading(_seg_of(_wt(6)))
	var across := Vector2(-dir.y, dir.x)
	var mid := Vector2(army.x, army.z)
	_bank(mid - across * 22.0, mid + across * 22.0, 3.0, 3.0, 8.0, 22.0, 9.0)

# ------------------------------------------------------------ small things
func _pool_mesh(c: Vector2, r: float, y: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var n := 28
	var jag: Array[float] = []
	for j in n:
		jag.append(r * rh.randf_range(0.88, 1.08))
	for j in n:
		var a0 := TAU * j / n
		var a1 := TAU * (j + 1) / n
		var j1 := (j + 1) % n
		st.add_vertex(Vector3(c.x, y, c.y))
		st.add_vertex(Vector3(c.x + sin(a1) * jag[j1], y, c.y + cos(a1) * jag[j1]))
		st.add_vertex(Vector3(c.x + sin(a0) * jag[j], y, c.y + cos(a0) * jag[j]))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _pool_material(c, r)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _pool_material(c: Vector2, r: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bog.gdshader")
	m.set_shader_parameter("noise_tex", Kit.noise())
	m.set_shader_parameter("centre", c)
	m.set_shader_parameter("radius", r)
	return m

## A low mist lying over a pool: a few flat discs of drifting noise, soft where they meet the ground.
func _pool_mist(c: Vector2, r: float, y: float) -> void:
	if _mist_mat == null:
		_mist_mat = ShaderMaterial.new()
		_mist_mat.shader = load("res://shaders/mist.gdshader")
		_mist_mat.set_shader_parameter("noise_tex", Kit.noise())
	for k in 3:
		var mi := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2.ONE * r * (3.6 - 0.5 * k)
		mi.mesh = q
		mi.material_override = _mist_mat
		mi.position = Vector3(c.x, y + 0.25 + 0.4 * k, c.y)
		mi.rotation.y = k * 1.3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## The cattail model without its row of straight blades: just the three plants, as one mesh standing on its own foot.
func _cattail() -> MeshInstance3D:
	if _cat_proto != null:
		return _cat_proto
	var root: Node = (load("res://assets/m/cattail.glb") as PackedScene).instantiate()
	var mis := root.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		root.free()
		return null
	var src := mis[0] as MeshInstance3D
	var xf := src.transform
	var arr := src.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := Vector3(-1e9, -1e9, -1e9)
	for t in idx.size() / 3:
		var ok := true
		for k in 3:
			if (xf * vs[idx[t * 3 + k]]).x < -120.0:          # the row of blades stands out to one side
				ok = false
		if ok:
			for k in 3:
				keep.append(idx[t * 3 + k])
				var w := xf * vs[idx[t * 3 + k]]
				lo = lo.min(w)
				hi = hi.max(w)
	var tall := maxf(hi.y - lo.y, hi.z - lo.z)
	var sc := 1.7 / maxf(0.001, hi.y - lo.y)
	var nv := PackedVector3Array()
	var ctr := Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
	for v in vs:
		nv.append(((xf * v) - ctr) * sc)
	arr[Mesh.ARRAY_VERTEX] = nv
	arr[Mesh.ARRAY_INDEX] = keep
	arr[Mesh.ARRAY_NORMAL] = null
	arr[Mesh.ARRAY_TANGENT] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sm := src.mesh.surface_get_material(0)
	if sm is BaseMaterial3D:
		var bm := sm.duplicate() as BaseMaterial3D
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		bm.alpha_scissor_threshold = 0.5
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		bm.albedo_color = Color(0.8, 0.82, 0.7)
		am.surface_set_material(0, bm)
	root.free()
	print("[expedition] cattail: %d triangles kept, box %s (tall %.1f)" % [keep.size() / 3, (hi - lo), tall])
	_cat_proto = MeshInstance3D.new()
	_cat_proto.mesh = am
	return _cat_proto

func _cattail_at(proto: MeshInstance3D, pos: Vector3, s: float) -> void:
	if proto == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = proto.mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	mi.position = pos
	mi.rotation.y = rng.randf() * TAU
	mi.scale = Vector3.ONE * s
	add_child(mi)

## Nothing grows in the water: shrink the small plants (grass, ferns) standing in the pools. After the world's grass is planted.
func _clear_pool_grass() -> void:
	for n in get_tree().get_nodes_in_group("kit"):
		var mi := n as MultiMeshInstance3D
		if mi == null or mi.multimesh == null or not mi.get_meta("low", false):
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		var mm := mi.multimesh
		for pl in _pools:
			var c: Vector2 = pl[0]
			var reach: float = float(pl[1]) * 1.0 + 0.2
			if c.x < box.position.x - reach or c.x > box.end.x + reach or c.y < box.position.z - reach or c.y > box.end.z + reach:
				continue
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				var o := mi.global_transform * t.origin
				if Vector2(o.x, o.z).distance_to(c) < reach and t.basis.get_scale().x > 0.001:
					t.basis = Basis.from_scale(Vector3.ONE * 0.0001)
					mm.set_instance_transform(i, t)

func _water_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.035, 0.03, 0.88)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic = 0.35
	m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _put_sign(pos: Vector3, yaw: float, _text := "") -> void:
	put("radsign2", _o(2.0, "y"), pos, yaw, false)

func _campfire(pos: Vector3) -> void:
	var c := ground.on(pos)
	put("campfire", _o(1.5, "x", {"pick": "rock_015", "moss": 0.05, "dirt": 0.35}), c, rng.randf() * 360.0, false)
	put("campfire", _o(0.85, "x", {"pick": "burnt", "moss": 0.0}), c, rng.randf() * 360.0, false)
	_patch(c, 1.6, Color(0.02, 0.016, 0.012, 0.8), 0.0, 0.05)

func _crate(at: Vector3, yaw: float, contents: Array, what: String, where: String) -> void:
	var p := ground.on(at)
	var sz := put("weaponbox", _o(1.3, "x", {"dirt": 0.4, "moss": 0.0}), p, yaw, false)
	var cr := StaticBody3D.new()
	cr.set_script(CrateScript)
	cr.collision_layer = Game.LAYER_WORLD
	add_child(cr)
	cr.position = p + Vector3(0, maxf(sz.y, 0.4) / 2.0, 0)
	cr.rotation.y = deg_to_rad(yaw)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(maxf(sz.x, 1.0), maxf(sz.y, 0.4), maxf(sz.z, 0.5))
	cs.shape = sh
	cr.add_child(cs)
	cr.where = where
	cr.what = what
	cr.refill(true)
	cr.contents = contents
	cr.set_meta("fixed", true)
	crates.append(cr)

func _spot(pos: Vector3, radius: float, ask: Callable, act: Callable) -> Spot:
	var s := Spot.new()
	s.ask = ask
	s.act = act
	s.collision_layer = Game.LAYER_BODY
	s.collision_mask = 0
	add_child(s)
	s.global_position = pos
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	cs.shape = sh
	s.add_child(cs)
	return s

## Mark footprints on the map (bright on the minimap, and no litter there).
func _mark(a: Vector2, b: Vector2, half_w: float) -> void:
	var d := (b - a).normalized()
	var length := a.distance_to(b)
	for iz in range(maxi(0, int((minf(a.y, b.y) - half_w + Ground.HALF) * 2)), mini(Ground.M, int((maxf(a.y, b.y) + half_w + Ground.HALF) * 2) + 1)):
		for ix in range(maxi(0, int((minf(a.x, b.x) - half_w + Ground.HALF) * 2)), mini(Ground.M, int((maxf(a.x, b.x) + half_w + Ground.HALF) * 2) + 1)):
			var p := Vector2(ix * 0.5 - Ground.HALF, iz * 0.5 - Ground.HALF)
			var t := (p - a).dot(d)
			if t >= 0.0 and t <= length and absf((p - a).cross(d)) <= half_w:
				ground.blocked[iz * Ground.M + ix] = 1

func _mark_ring(c: Vector2, r_in: float, r_out: float) -> void:
	for iz in range(maxi(0, int((c.y - r_out + Ground.HALF) * 2)), mini(Ground.M, int((c.y + r_out + Ground.HALF) * 2) + 1)):
		for ix in range(maxi(0, int((c.x - r_out + Ground.HALF) * 2)), mini(Ground.M, int((c.x + r_out + Ground.HALF) * 2) + 1)):
			var d := Vector2(ix * 0.5 - Ground.HALF, iz * 0.5 - Ground.HALF).distance_to(c)
			if d >= r_in and d <= r_out:
				ground.blocked[iz * Ground.M + ix] = 1

func _mark_places() -> void:
	_mark_ring(Vector2(TOWER.x, TOWER.z), TOWER_R - 0.5, TOWER_R + 1.8)
	_mark(Vector2(20, FENCE_Z), Vector2(BREACH.x, FENCE_Z), 0.8)
	_mark(Vector2(BREACH.y, FENCE_Z), Vector2(165, FENCE_Z), 0.8)

# ------------------------------------------------------------ 1-2: the power-line corridor
func _corridor() -> void:
	# the line of pylons, a little to the left of the track, with its wires; one has fallen
	var w0: Vector2 = WAY[0]
	var w2: Vector2 = WAY[2]
	var d := (w2 - w0).normalized()
	var line_yaw := atan2(-d.y, d.x)
	var left := Vector2(d.y, -d.x)
	var origin: Vector2 = w0 + left * 18.0
	var prev: Array = []
	var s := -250.0
	while s <= 280.0:
		var q := origin + d * s
		var base := Vector3(q.x, 0, q.y)
		var fallen := absf(s - 100.0) < 1.0
		var tips := _line_pylon(base, line_yaw, fallen)
		if fallen:
			prev = []
			# the wires hang down from the next one and the one before
			var before := origin + d * (s - 50.0)
			var after := origin + d * (s + 50.0)
			_wire_drop(before, line_yaw, ground.on(Vector3(q.x - d.x * 8.0, 0, q.y - d.y * 8.0)))
			_wire_drop(after, line_yaw, ground.on(Vector3(q.x + d.x * 34.0, 0, q.y + d.y * 34.0)))
			s += 50.0
			continue
		if not prev.is_empty():
			for k in tips.size():
				_wire(prev[k], tips[k])
		prev = tips
		s += 50.0
	# a field of anomalies round the fallen one
	var fa := _on_way(_wt(1) + 14.0, 15.0)
	_fields.append({"pos": ground.on(fa), "label": "the fallen pylon", "kinds": ["burner", "burner", "electro", "electro"], "r": 9.0})
	# a burnt-out car, junk, a sign
	var cp := _on_way(_wt(1) - 18.0, -5.0)
	car(cp, _yaw_at(_wt(1)) + 80.0, true)
	_patch(ground.on(cp), 3.5, Color(0.02, 0.016, 0.012, 0.85), 0.0, 0.05)
	for k in 26:
		var t := rng.randf_range(10.0, _wt(2) - 6.0)
		var p := _on_way(t, rng.randf_range(-13.0, 13.0))
		if absf(p.x - cp.x) + absf(p.z - cp.z) < 4.0:
			continue
		if rng.randf() < 0.35:
			_big_junk(p)
		else:
			_junk(p)
	_put_sign(_on_way(_wt(1) + 4.0, 5.0), _yaw_at(_wt(1)) + 200.0)
	_campfire(_on_way(_wt(2) - 2.0, 4.0))
	_put_sign(_on_way(_wt(2) - 6.0, -5.0), _yaw_at(_wt(2)) + 180.0)
	# tall grass all down the corridor
	var g := {"shadow": false, "gi": false, "grass": true, "bright": 1.0, "sway": true, "moss": 0.0, "dirt": 0.25, "sat": 0.75}
	var tall := []
	for k in ["Grass tall high/", "Grass tall high_001/", "Grass tall high_002/", "Grass tall low/"]:
		tall.append(Kit.item("grasspack", {"pick": k, "size": 0.95 if "high" in k else 0.6, "range": 60.0}.merged(g)))
	for k in ["tall_bush_2", "tall_bush_4"]:
		tall.append(Kit.item("tallgrass", {"pick": k, "size": 1.25, "range": 60.0}.merged(g)))
	for k in 4200:
		var p := _on_way(rng.randf_range(0.0, _wt(2) + 20.0), rng.randf_range(-16.0, 16.0))
		if ground.kind(p.x, p.z) == "dirt" and rng.randf() < 0.7:
			continue
		var it: Dictionary = tall[rng.randi() % tall.size()]
		if it["ok"]:
			Kit.add(it, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.6)), Vector3(p.x, ground.at(p.x, p.z) - 0.03, p.z)))

## A pylon in the line, turned along it. Returns where its wires are hung. A fallen one lies along the line.
func _line_pylon(b: Vector3, yaw: float, fallen := false) -> Array:
	var out := absf(b.x) >= HALF or absf(b.z) >= HALF
	var p := b + Vector3(0, -0.5, 0) if out else ground.on(b)
	var it := Kit.item("pylon", {"size": 34.0, "yaw": 90.0, "range": 1000.0, "dirt": 0.7, "moss": 0.0, "rust": 0.45, "bright": 0.45})
	var bs := Basis(Vector3.UP, yaw)
	var tips := [Vector3(0, 14.6, -11.8), Vector3(0, 14.6, 11.8), Vector3(0, 23.4, -8.4), Vector3(0, 23.4, 8.4)]
	if fallen:
		var along := bs * Vector3.RIGHT
		var lie := Basis(Quaternion(Vector3.UP, along))          # its top points along the line
		if it["ok"]:
			Kit.add(it, Transform3D(lie * bs, p + Vector3(0, 2.6, 0)))
		var mid := p + along * 17.0
		_solid(ground.on(mid) + Vector3(0, 2.2, 0), Vector3(2.0, 3.6, 31.0), Basis(Vector3.UP, atan2(along.x, along.z)))
		return []
	if it["ok"]:
		Kit.add(it, Transform3D(bs, p))
	if not out:
		_solid(p + Vector3(0, 15, 0), Vector3(5, 30, 5))
	return tips.map(func(v: Vector3) -> Vector3: return p + bs * v)

## Wires from a standing pylon that end on the ground (the line is down).
func _wire_drop(at: Vector2, yaw: float, to: Vector3) -> void:
	var p := ground.on(Vector3(at.x, 0, at.y)) if absf(at.x) < HALF and absf(at.y) < HALF else Vector3(at.x, -0.5, at.y)
	var bs := Basis(Vector3.UP, yaw)
	for v in [Vector3(0, 14.6, -11.8), Vector3(0, 14.6, 11.8), Vector3(0, 23.4, -8.4), Vector3(0, 23.4, 8.4)]:
		var tip: Vector3 = p + bs * v
		var end := to + bs * Vector3(0, 0.05, v.z * 0.6)
		var prev := tip
		for i in range(1, 7):
			var t := float(i) / 6.0
			var q := tip.lerp(end, t) - Vector3(0, 2.0 * 4.0 * t * (1.0 - t), 0)
			q.y = maxf(q.y, ground.at(q.x, q.z) + 0.1) if absf(q.x) < HALF and absf(q.z) < HALF else q.y
			_wires.append(_seg(prev, q, 0.05))
			prev = q

# ------------------------------------------------------------ 3: boggy clearings
func _bog() -> void:
	for pl in _pools:
		_pool_mesh(pl[0], pl[1], pl[2])
		_pool_mist(pl[0], pl[1], pl[2])
		# a muddy rim: wet dark earth round the water
		var mc: Vector3 = Vector3(pl[0].x, 0, pl[0].y)
		_patch(mc, pl[1] * 1.45, Color(0.035, 0.03, 0.02, 0.8), 0.0, 0.04)
	# the roof of an old shelter has fallen in over the hole of the bunker stairs
	var hc := ground.on(Vector3(CollapsedAt.x, 0, CollapsedAt.y))
	_solid(hc + Vector3(0, 0.5, 0), Vector3(9.0, 2.6, 6.0))
	box(self, hc + Vector3(0, 0.9, 0), Vector3(8.6, 1.4, 5.6), m_concrete, false)
	box(self, hc + Vector3(1.0, 1.9, 0.6), Vector3(5.0, 0.35, 3.6), m_concrete, false, Vector3(6, 14, -9))
	for k in 5:
		put_any([["rubble1", _o(2.4, "x", {"dirt": 0.8, "bright": 0.7})], ["debris", _o(2.8, "x", {"dirt": 0.9, "bright": 0.7})]], hc + Vector3(rng.randf_range(-5.5, 5.5), 0, rng.randf_range(-4.5, 4.5)), rng.randf() * 360.0, false)
	_put_sign(hc + Vector3(-5.5, 0, 4.2), 30.0)
	# dead and leaning trees, reeds, round every pool
	var reed := []
	var g := {"shadow": false, "gi": false, "grass": true, "bright": 0.9, "sway": true, "moss": 0.0, "dirt": 0.35, "sat": 0.6}
	for k in ["Grass tall high/", "Grass tall high_001/", "Grass tall high_002/"]:
		reed.append(Kit.item("grasspack", {"pick": k, "size": 1.25, "range": 70.0}.merged(g)))
	reed.append(Kit.item("tallgrass", {"pick": "tall_bush_4", "size": 1.5, "range": 70.0}.merged(g)))
	var cat := _cattail()
	var grey := {"tint": Color(0.6, 0.57, 0.5), "bright": 0.85, "moss": 0.0}
	for pl in _pools:
		var c: Vector2 = pl[0]
		var r: float = pl[1]
		for k in int(r * 9.0):
			var a := rng.randf() * TAU
			var q := c + Vector2.from_angle(a) * r * rng.randf_range(0.55, 1.35)
			var it: Dictionary = reed[rng.randi() % reed.size()]
			if it["ok"]:
				Kit.add(it, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.5)), Vector3(q.x, ground.at(q.x, q.y) - 0.03, q.y)))
		for k in int(r * 5.0):          # cattails in clumps on the shore and in the shallows
			var a := rng.randf() * TAU
			var q := c + Vector2.from_angle(a) * r * rng.randf_range(0.7, 1.3)
			for j in 3:
				var qq := q + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
				_cattail_at(cat, Vector3(qq.x, ground.at(qq.x, qq.y) - 0.04, qq.y), rng.randf_range(0.8, 1.35))
		for k in 3:
			var a := rng.randf() * TAU
			var q := c + Vector2.from_angle(a) * r * rng.randf_range(1.15, 1.7)
			if _way_at(q).y < 3.0 or ground.kind(q.x, q.y) == "dirt":
				continue
			var tilt := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
			var _t := dead_tree(rng)
			put(_t, tree_o(_t, rng.randf_range(4.5, 8.0), grey), Vector3(q.x, 0, q.y), rng.randf() * 360.0, false, tilt)
	# two hot spots, and an acid field to one side
	_place("trip_bog1", _on_way(_wt(3) + 4.0), "the bog", 12.0, 1.0)
	_place("trip_bog2", _on_way(_wt(4) - 6.0), "the deep bog", 14.0, 1.8)
	var fa := _on_way(_wt(4) + 4.0, 20.0)
	_fields.append({"pos": ground.on(fa), "label": "the acid pits", "kinds": ["acid", "acid", "acid"], "r": 12.0})
	_put_sign(_on_way(_wt(3) - 2.0, 5.0), _yaw_at(_wt(3)) + 190.0)
	_put_sign(_on_way(_wt(4) + 8.0, -4.5), _yaw_at(_wt(4)) + 170.0)
	_campfire(_on_way(_wt(5) - 2.0, 4.0))
	var sdir := _yaw_at(_wt(5))
	put("wreck4", _o(5.0, "x", {"dirt": 0.4, "rust": 0.7}), _on_way(_wt(5) + 8.0, -9.0), sdir + 30.0)

# ------------------------------------------------------------ 4: the army checkpoint
func _army() -> void:
	var t0 := _wt(6) + 6.0
	var yaw := _yaw_at(t0)
	# the barrier across half of the cutting, concrete blocks funnelling the way
	put("barrier", _o(4.4, "x", {"rust": 0.4, "dirt": 0.5}), _on_way(t0 + 4.0, 3.6), yaw + 90.0)
	for e in [[-3.0, 5.6], [-1.0, 6.4], [1.5, 5.8], [3.5, 6.6], [-2.0, -5.8], [1.0, -6.4], [4.0, -5.6]]:
		put("jersey", _o(2.4, "z", {"moss": 0.7}), _on_way(t0 + e[0], e[1]), yaw + rng.randf_range(-12, 12))
	put("hedgehog", _o(1.4, "y", {"rust": 0.7}), _on_way(t0 + 9.0, -2.0), rng.randf() * 360.0)
	put("hedgehog", _o(1.4, "y", {"rust": 0.7}), _on_way(t0 + 10.5, 2.5), rng.randf() * 360.0)
	# the watchtower
	var tw := _on_way(t0 - 3.0, 13.0)
	_watchtower(tw, yaw + 20.0)
	# sandbags round its foot and at the gate
	for e in [[-3.0, 9.0, 80.0], [-3.0, 17.0, 80.0], [-8.0, 13.0, 10.0], [2.0, 9.5, 100.0], [6.0, -7.5, 95.0], [8.0, -7.0, 70.0]]:
		put("sandbags", _o(4.2, "x"), _on_way(t0 + e[0], e[1]), yaw + e[2])
	# a crate of what the soldiers left
	_crate(_on_way(t0 - 6.0, 11.0), yaw + 35.0, [{"kind": "item", "name": "anti-rad"}, {"kind": "rounds", "cal": "5.45x39", "n": 60}, {"kind": "medkit", "n": 1}], "army crate", "the army checkpoint")
	# a dead APC and a truck at the side
	put("btr70", _o(7.5, "z", {"rust": 0.5, "dirt": 0.9, "moss": 0.8}), _on_way(t0 - 16.0, -13.0), yaw + 25.0)
	truck(_on_way(t0 + 15.0, 12.0), yaw - 70.0, 1)
	_campfire(_on_way(t0 + 3.0, 8.5))
	_put_sign(_on_way(t0 - 8.0, -4.5), yaw + 180.0)
	_place("trip_army", _on_way(t0), "the army checkpoint", 10.0)

func _watchtower(at: Vector3, yaw: float) -> void:
	var c := ground.on(at)
	var n := _node(c, yaw, "Watchtower")
	var h := 7.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(n, Vector3(sx * 1.7, h / 2.0, sz * 1.7), Vector3(0.3, h, 0.3), m_wood)
	for lv in [2.2, 4.4]:        # cross braces
		for sgn in [-1.0, 1.0]:
			box(n, Vector3(sgn * 1.7, lv + 1.1, 0), Vector3(0.14, 0.14, 4.1), m_wood, false, Vector3(sgn * 0.0, 0, 0))
			box(n, Vector3(0, lv + 1.1, sgn * 1.7), Vector3(4.1, 0.14, 0.14), m_wood, false)
	box(n, Vector3(0, h + 0.1, 0), Vector3(4.2, 0.2, 4.2), m_wood, false)             # the platform
	for e in [[Vector3(0, h + 0.75, 2.0), Vector3(4.2, 1.1, 0.1)], [Vector3(0, h + 0.75, -2.0), Vector3(4.2, 1.1, 0.1)], [Vector3(2.0, h + 0.75, 0), Vector3(0.1, 1.1, 4.2)]]:
		box(n, e[0], e[1], m_wood, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(n, Vector3(sx * 1.95, h + 1.8, sz * 1.95), Vector3(0.12, 2.0, 0.12), m_wood, false)
	box(n, Vector3(0, h + 2.9, 0), Vector3(4.8, 0.14, 4.8), m_rust, false, Vector3(4, 0, 0))       # the roof
	box(n, Vector3(-2.0, h / 2.0, 0), Vector3(0.9, h, 0.08), m_wood, false, Vector3(0, 0, 14))      # a ladder (leaning)
	# (rungs)
	for k in 12:
		box(n, Vector3(-2.7 + k * 0.02, 0.5 + k * 0.55, 0), Vector3(0.05, 0.05, 0.8), m_wood, false)

# ------------------------------------------------------------ 5: the plant's fence and the NPP
func _fence() -> void:
	var gx := 20.0
	var posts: Array[float] = []
	while gx < 165.0:
		posts.append(gx)
		gx += 4.0
	for x in posts:
		if x + 4.0 > BREACH.x and x < BREACH.y:
			continue
		var g0 := ground.at(x, FENCE_Z)
		var g1 := ground.at(x + 4.0, FENCE_Z)
		var lo := minf(g0, g1)
		var top := maxf(g0, g1) + 3.0
		box(self, Vector3(x + 2.0, (lo - 0.4 + top) / 2.0, FENCE_Z), Vector3(4.0, top - lo + 0.4, 0.3), m_concrete)
		var a := Vector3(x, top + 0.9, FENCE_Z)
		_steel.append(_seg(Vector3(x, lo, FENCE_Z), Vector3(x, top + 0.2, FENCE_Z), 0.4))            # a post
		_steel.append(_seg(Vector3(x, top, FENCE_Z), Vector3(x, top + 0.95, FENCE_Z - 0.7), 0.1))      # an arm leaning out
		for k in 3:
			var y := top + 0.35 + 0.28 * k
			var off := -0.7 * float(k) / 2.0
			_wires.append(_seg(Vector3(x, y, FENCE_Z + off), Vector3(x + 4.0, y + (g1 - g0) * 0.0, FENCE_Z + off), 0.03))
	# the breach: slabs thrown down, rebar, a way through
	var by := ground.at(BREACH.x, FENCE_Z)
	for e in [[BREACH.x - 1.0, 0.7, 8.0], [BREACH.x + 4.0, -1.6, -14.0], [BREACH.y + 2.0, 0.6, 20.0], [BREACH.y - 2.5, -2.2, 6.0]]:
		var q := Vector3(e[0], ground.at(e[0], FENCE_Z + e[1]) + 0.22, FENCE_Z + e[1])
		box(self, q, Vector3(3.2, 0.35, 1.8), m_concrete, false, Vector3(rng.randf_range(-10, 10), rng.randf() * 80.0, rng.randf_range(-8, 8)))
	for k in 10:
		var x := BREACH.x - 0.3 if k % 2 == 0 else BREACH.y + 0.3
		var y0 := ground.at(x, FENCE_Z) + 2.2
		_steel.append(_seg(Vector3(x, y0, FENCE_Z + rng.randf_range(-0.1, 0.1)), Vector3(x + rng.randf_range(-0.9, 0.9), y0 + rng.randf_range(0.6, 1.6), FENCE_Z + rng.randf_range(-0.6, 0.6)), 0.07))
	put_any([["rubble1", _o(2.4, "x", {"dirt": 0.8})], ["debris", _o(2.6, "x", {"dirt": 0.9})]], Vector3(BREACH.x + 2.0, 0, FENCE_Z + 3.0), rng.randf() * 360.0, false)
	for x in [40.0, 80.0, 140.0]:
		_put_sign(Vector3(x, 0, FENCE_Z - 1.6), 180.0)
	_place("trip_plant", Vector3(115, 0, 76), "the plant's fence", 13.0, 2.5)
	_campfire(Vector3(112, 0, 61))
	_campfire(Vector3(118, 0, 76))                     # (somebody turned back here)

## The plant and its other towers on the skyline, behind the one you are walking to.
func _far_plant() -> void:
	var c := Vector3(250, 0, 235)
	var it := Kit.item("npp", {"size": 500.0, "axis": "x", "yaw": 90.0, "range": 1500.0, "dirt": 0.5, "moss": 0.0, "sat": 0.7, "bright": 2.2})
	var yaw := atan2(-c.x, -c.z)
	if it["ok"]:
		Kit.add(it, Transform3D(Basis(Vector3.UP, yaw), c + Vector3(0, -4, 0)))
	print("[expedition] NPP model size: ", it["size"], " at ", c)

# ------------------------------------------------------------ 6: the cooling tower
## The inner radius at height h: a hyperboloid (wide at the foot, narrow at the waist, a little wider at the rim).
func _tr(h: float) -> float:
	var waist := TOWER_H * 0.68
	var rw := 31.0
	var c := waist / sqrt(TOWER_R * TOWER_R - rw * rw)
	return sqrt(rw * rw + pow((h - waist) / c, 2.0))

## The concrete of the tower, its legs and the broken pieces at the door (tower.gdshader).
func _tower_material(c: Vector3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tower.gdshader")
	m.set_shader_parameter("c1", Game.tex("res://assets/tex/Concrete035_Color.jpg"))
	m.set_shader_parameter("c2", Game.tex("res://assets/tex/Concrete044C_Color.jpg"))
	m.set_shader_parameter("n1", Game.tex("res://assets/tex/Concrete035_NormalGL.jpg"))
	m.set_shader_parameter("r1", Game.tex("res://assets/tex/Concrete035_Roughness.jpg"))
	var f := FastNoiseLite.new()
	f.seed = 12
	f.frequency = 0.045
	f.fractal_octaves = 3
	var img := f.get_seamless_image(256, 256)
	img.generate_mipmaps()
	m.set_shader_parameter("streak_tex", ImageTexture.create_from_image(img))
	m.set_shader_parameter("blotch_tex", Kit.noise())
	m.set_shader_parameter("centre", c)
	m.set_shader_parameter("top", TOWER_H)
	return m

## Append an oriented box from a to b (a leg, a slab) to a surface tool, and to the collision faces.
func _beam(st: SurfaceTool, a: Vector3, b: Vector3, w: float, d: float, side: Vector3) -> void:
	var y := (b - a).normalized()
	var x := side.slide(y).normalized()
	var z := x.cross(y).normalized()
	var pts := []
	for ky in [a, b]:
		for sx in [-0.5, 0.5]:
			for sz in [-0.5, 0.5]:
				pts.append(ky + x * w * sx + z * d * sz)
	# corner index = ky * 4 + (sx > 0) * 2 + (sz > 0)
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		var p0: Vector3 = pts[f[0]]
		var p1: Vector3 = pts[f[1]]
		var p2: Vector3 = pts[f[2]]
		var p3: Vector3 = pts[f[3]]
		var n := (p1 - p0).cross(p3 - p0).normalized()
		var mid := (a + b) * 0.5
		if n.dot((p0 + p2) * 0.5 - mid) < 0.0:
			n = -n
			var t := p1
			p1 = p3
			p3 = t
		for q in [p0, p2, p1, p0, p3, p2]:
			st.set_normal(n)
			st.add_vertex(q)

## The ring of slanted legs the shell stands on: square columns, in pairs that meet under the shell like a row of As.
func _tower_legs(c: Vector3, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.name = "TowerLegs"
	body.collision_layer = Game.LAYER_WORLD
	add_child(body)
	var legs_h := 7.0
	var pairs := 24
	var step := TAU / pairs
	var door_a := TAU * 90.0 / COLS
	for j in pairs:
		var top_a := step * (j + 0.5)
		if absf(angle_difference(top_a, door_a)) < 0.5:
			continue
		for sgn in [-1.0, 1.0]:
			var r0 := _tr(0.0) + WALL + 3.0
			var r1 := _tr(legs_h) + WALL + 0.3
			var a0: float = top_a + sgn * step * 0.36
			var p0 := c + Vector3(cos(a0) * r0, -0.4, sin(a0) * r0)
			var p1 := c + Vector3(cos(top_a) * r1, legs_h, sin(top_a) * r1)
			var side := Vector3(-sin(top_a), 0, cos(top_a))
			_beam(st, p0, p1, 0.8, 0.8, side)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.75, p0.distance_to(p1), 0.75)
			cs.shape = bs
			var yv := (p1 - p0).normalized()
			var xv := side.slide(yv).normalized()
			cs.transform = Transform3D(Basis(xv, yv, xv.cross(yv).normalized()), (p0 + p1) * 0.5)
			body.add_child(cs)
	var ring := MeshInstance3D.new()
	ring.mesh = st.commit()
	ring.material_override = m
	ring.name = "TowerLegsMesh"
	add_child(ring)

## Broken concrete round the doorway: rubble lying on the ground, rebar out of the broken edges.
func _tower_breach(c: Vector3, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var br := RandomNumberGenerator.new()
	br.seed = 404
	var a_l := TAU * (GAP_COLS[0] - 0.5) / COLS
	var a_r := TAU * (GAP_COLS[-1] + 1.5) / COLS
	# rebar sticking out of the jambs and the lintel into the opening, bent
	for e in 7:
		var kind := e % 3
		var a := a_l if kind == 0 else (a_r if kind == 1 else lerpf(a_l, a_r, br.randf()))
		var h := br.randf_range(0.6, 4.4) if kind < 2 else 4.95
		var rr := _tr(h) + WALL * 0.5
		var q := c + Vector3(cos(a) * rr, h, sin(a) * rr)
		var sd := Vector3(-sin(a), 0, cos(a))
		var into := (sd * (1.0 if kind == 0 else -1.0)) if kind < 2 else Vector3(0, -1, 0)
		var b1 := q + into * br.randf_range(0.4, 0.9) + Vector3(0, br.randf_range(-0.3, 0.3), 0)
		_steel.append(_seg(q, b1, 0.035))
		_steel.append(_seg(b1, b1 + Vector3(0, -br.randf_range(0.2, 0.6), 0) + Vector3(cos(a), 0, sin(a)) * 0.25, 0.035))
	# rubble: irregular lumps half sunk into the ground, tipped, in front of the doorway
	var mid := (a_l + a_r) * 0.5
	var front := c + Vector3(cos(mid), 0, sin(mid)) * (_tr(0.0) + 3.0)
	for k in 10:
		var q := front + Vector3(br.randf_range(-5.5, 5.5), 0, br.randf_range(-3.5, 4.5))
		var p := ground.on(q)
		var sz := Vector3(br.randf_range(0.4, 1.5), br.randf_range(0.25, 0.8), br.randf_range(0.4, 1.1))
		var yaw := br.randf() * TAU
		var tip := Vector3(br.randf_range(-0.3, 0.3), 0, br.randf_range(-0.3, 0.3))
		var ctr := p + Vector3(0, sz.y * 0.1, 0)
		var dir := (Basis(Vector3.UP, yaw) * Basis.from_euler(tip)) * Vector3(1, 0, 0)
		var dir2 := Vector3(dir.x, dir.y + br.randf_range(-0.4, 0.4), dir.z).normalized()
		_beam(st, ctr - dir2 * sz.x * 0.5, ctr + dir2 * sz.x * 0.5, sz.z, sz.y, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.name = "TowerBreach"
	add_child(mi)
	_slabs(m, front, 5, 6.0, 2.4)

## Slabs of broken concrete with rebar (the model is white: give it the tower's concrete), scattered round a point.
func _slabs(m: Material, at: Vector3, n: int, spread: float, size: float) -> void:
	var it := Kit.item("broken_slab", {"size": size, "axis": "x", "cell": 64.0})
	if not it["ok"]:
		return
	if not it.has("tower_mat"):
		it["tower_mat"] = true
		for part in it["parts"]:
			var mesh: Mesh = part[0]
			for si in mesh.get_surface_count():
				mesh.surface_set_material(si, m)
	for k in n:
		var q := at + Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread) * 0.7)
		var p := ground.on(q)
		var tilt := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		Kit.add(it, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_euler(tilt), p + Vector3(0, -0.05, 0)))

func _cooling() -> void:
	var c := Vector3(TOWER.x, _floor, TOWER.z)
	var m := _tower_material(c)
	var levels: Array[float] = []
	for k in 15:
		levels.append(5.0 * k)
	var drop: Array[float] = []                  # how far the unfinished rim falls short, by column
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.05
	for i in COLS + 1:
		var a := TAU * i / COLS
		var ragged := smoothstep(0.1, 0.7, sin(a - 0.4) * 0.5 + 0.5)
		drop.append(ragged * (7.0 + noise.get_noise_1d(i * 3.0) * 6.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var tri := func(p: Array, n: Array, uv: Array) -> void:
		for k in 3:
			st.set_normal(n[k])
			st.set_uv(uv[k])
			st.add_vertex(p[k])
			faces.append(p[k])
	# vertex of the surface (0 outer, 1 inner) at column v and ring k
	var vert := func(v: int, k: int, outer: bool) -> Vector3:
		var a := TAU * (v - 0.5) / COLS
		var h: float = levels[k]
		if k == levels.size() - 1:
			h -= drop[v % COLS]
		var r := _tr(h) + (WALL if outer else 0.0)
		return c + Vector3(cos(a) * r, h, sin(a) * r)
	var norm := func(v: int, k: int, outer: bool) -> Vector3:
		var a := TAU * (v - 0.5) / COLS
		var h: float = levels[k]
		var dr := (_tr(h + 0.5) - _tr(h - 0.5))
		var n := Vector3(cos(a), -dr, sin(a)).normalized()
		return n if outer else -n
	for k in levels.size() - 1:
		for i in COLS:
			if i in GAP_COLS and k < 1:
				continue
			for outer in [true, false]:
				var p00: Vector3 = vert.call(i, k, outer)
				var p10: Vector3 = vert.call(i + 1, k, outer)
				var p01: Vector3 = vert.call(i, k + 1, outer)
				var p11: Vector3 = vert.call(i + 1, k + 1, outer)
				var n00: Vector3 = norm.call(i, k, outer)
				var n10: Vector3 = norm.call(i + 1, k, outer)
				var n01: Vector3 = norm.call(i, k + 1, outer)
				var n11: Vector3 = norm.call(i + 1, k + 1, outer)
				var u0 := float(i) * 6.0
				var uvs := [Vector2(u0, levels[k]), Vector2(u0 + 6.0, levels[k]), Vector2(u0, levels[k + 1]), Vector2(u0 + 6.0, levels[k + 1])]
				if outer:
					tri.call([p00, p10, p01], [n00, n10, n01], [uvs[0], uvs[1], uvs[2]])
					tri.call([p10, p11, p01], [n10, n11, n01], [uvs[1], uvs[3], uvs[2]])
				else:
					tri.call([p00, p01, p10], [n00, n01, n10], [uvs[0], uvs[2], uvs[1]])
					tri.call([p10, p01, p11], [n10, n01, n11], [uvs[1], uvs[2], uvs[3]])
	# the rim, and the doorway's jambs and lintel
	var top := levels.size() - 1
	for i in COLS:
		var o0: Vector3 = vert.call(i, top, true)
		var o1: Vector3 = vert.call(i + 1, top, true)
		var i0: Vector3 = vert.call(i, top, false)
		var i1: Vector3 = vert.call(i + 1, top, false)
		tri.call([o0, o1, i0], [Vector3.UP, Vector3.UP, Vector3.UP], [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)])
		tri.call([o1, i1, i0], [Vector3.UP, Vector3.UP, Vector3.UP], [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var g0: int = GAP_COLS[0]
	var g1: int = GAP_COLS[-1] + 1
	for e in [[g0, -1.0], [g1, 1.0]]:         # the two jambs
		var col: int = e[0]
		var o0: Vector3 = vert.call(col, 0, true)
		var o1: Vector3 = vert.call(col, 1, true)
		var i0: Vector3 = vert.call(col, 0, false)
		var i1: Vector3 = vert.call(col, 1, false)
		var nn := -Vector3(-sin(TAU * (col - 0.5) / COLS), 0, cos(TAU * (col - 0.5) / COLS))     # towards the doorway
		tri.call([o0, o1, i0], [nn, nn, nn], [Vector2(0, 0), Vector2(0, 5), Vector2(1, 0)])
		tri.call([i0, o1, i1], [nn, nn, nn], [Vector2(1, 0), Vector2(0, 5), Vector2(1, 5)])
	for i in range(g0, g1):                  # the lintel's underside
		var o0: Vector3 = vert.call(i, 1, true)
		var o1: Vector3 = vert.call(i + 1, 1, true)
		var i0: Vector3 = vert.call(i, 1, false)
		var i1: Vector3 = vert.call(i + 1, 1, false)
		tri.call([o0, i0, o1], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], [Vector2(0, 0), Vector2(0, 1), Vector2(1, 0)])
		tri.call([o1, i0, i1], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.name = "CoolingTower"
	add_child(mi)
	# its collision: the same faces, solid from both sides
	var wall := StaticBody3D.new()
	wall.name = "TowerWall"
	wall.collision_layer = Game.LAYER_WORLD
	add_child(wall)
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	sh.backface_collision = true
	cs.shape = sh
	wall.add_child(cs)
	print("[expedition] tower wall: %d triangles, rim %.0f m, inner radius %.1f m at the foot, %.1f at the waist, %.1f at the rim" % [faces.size() / 3, TOWER_H, _tr(0.0), _tr(TOWER_H * 0.68), _tr(TOWER_H)])
	_tower_legs(c, m)
	_tower_breach(c, m)
	_tower_outside(c)
	_tower_inside(c)

func _tower_outside(c: Vector3) -> void:
	# rebar standing out of the unfinished rim and the foot
	for i in COLS:
		if i % 2 == 0 or rng.randf() < 0.4:
			var a := TAU * i / COLS
			var h := TOWER_H - 5.0 * 0.0
			var rr := _tr(TOWER_H) + WALL * 0.5
			var q := c + Vector3(cos(a) * rr + rng.randf_range(-0.3, 0.3), 0, sin(a) * rr + rng.randf_range(-0.3, 0.3))
			var drop_y := smoothstep(0.1, 0.7, sin(a - 0.4) * 0.5 + 0.5) * 8.0
			var y0 := c.y + h - drop_y - 0.5
			_steel.append(_seg(Vector3(q.x, y0, q.z), Vector3(q.x + rng.randf_range(-0.4, 0.4), y0 + rng.randf_range(1.5, 4.5), q.z + rng.randf_range(-0.4, 0.4)), 0.08))
	# a tower crane beside it, still holding a bucket
	_crane(Vector3(TOWER.x - 56.0, _floor, TOWER.z - 18.0), 78.0, Vector3(1, 0, 0.4).normalized(), 52.0)
	# the way in: signs, a barrier, a campfire
	_put_sign(Vector3(108, 0, 78), 200.0)
	put("jersey", _o(2.4, "z", {"moss": 0.7}), Vector3(109.0, 0, 79.0), 90.0)
	put("jersey", _o(2.4, "z", {"moss": 0.7}), Vector3(122.0, 0, 80.0), 100.0)
	# stacks of formwork and pipes at the foot
	for k in 12:
		var a := rng.randf_range(0.0, TAU)
		var q := c + Vector3(cos(a), 0, sin(a)) * (TOWER_R + rng.randf_range(4.0, 12.0))
		if q.z < c.z - 30.0 and absf(q.x - c.x) < 12.0:
			continue
		put_any([["pallets", _o(2.6, "x")], ["debris", _o(3.0, "x", {"dirt": 0.8})], ["tires", _o(1.5, "x")], ["rubble1", _o(2.6, "x", {"dirt": 0.8})]], q, rng.randf() * 360.0, false)

## A lattice mast with a jib, in thin steel members.
func _crane(c: Vector3, h: float, jib_dir: Vector3, jib_len: float) -> void:
	var w := 1.5
	var corners := [Vector3(-w, 0, -w), Vector3(w, 0, -w), Vector3(w, 0, w), Vector3(-w, 0, w)]
	for k in 4:
		_steel.append(_seg(c + corners[k], c + corners[k] + Vector3(0, h, 0), 0.3))
	var y := 0.0
	while y < h - 0.1:
		for k in 4:
			var a: Vector3 = corners[k]
			var b: Vector3 = corners[(k + 1) % 4]
			_steel.append(_seg(c + a + Vector3(0, y + 4.0, 0), c + b + Vector3(0, y + 4.0, 0), 0.14))
			_steel.append(_seg(c + a + Vector3(0, y, 0), c + b + Vector3(0, y + 4.0, 0), 0.1))
		y += 4.0
	var top := c + Vector3(0, h, 0)
	var right := jib_dir.cross(Vector3.UP).normalized()
	var tip := top + jib_dir * jib_len
	for s in [-1.0, 1.0]:
		_steel.append(_seg(top + right * s * 0.9 + Vector3(0, 0.4, 0), tip + Vector3(0, 0.3, 0), 0.18))
	_steel.append(_seg(top + Vector3(0, 0.4, 0) - right * 0.9, top + Vector3(0, 0.4, 0) + right * 0.9, 0.18))
	var k := 0.0
	while k < jib_len - 4.0:
		var p := top + jib_dir * k
		_steel.append(_seg(p + right * 0.9 + Vector3(0, 0.4, 0), p + jib_dir * 4.0 + right * -0.9 + Vector3(0, 0.4, 0), 0.08))
		_steel.append(_seg(p + Vector3(0, 0.4, 0) - right * 0.9, p + jib_dir * 4.0 + Vector3(0, 0.4, 0) + right * 0.9, 0.08))
		k += 4.0
	_steel.append(_seg(top - jib_dir * 18.0 + Vector3(0, 0.4, 0), top + Vector3(0, 0.4, 0), 0.4))      # the counter-jib
	_steel.append(_seg(top + Vector3(0, 9.0, 0), top, 0.2))                                              # the tip of the mast
	_steel.append(_seg(top + Vector3(0, 9.0, 0), tip + Vector3(0, 0.3, 0), 0.07))
	_steel.append(_seg(top + Vector3(0, 9.0, 0), top - jib_dir * 18.0 + Vector3(0, 0.4, 0), 0.07))
	_steel.append(_seg(tip - Vector3(0, 0.0, 0), tip - Vector3(0, 24.0, 0), 0.04))                      # the hook's cable
	_solid(c + Vector3(0, h / 2.0, 0), Vector3(w * 2.4, h, w * 2.4))

func _tower_inside(c: Vector3) -> void:
	# the pedestal the Heart hangs over
	var ped := cyl(self, c + Vector3(0, 0.15, 0), 3.4, 0.3, m_floor, true, 3.0)
	ped.name = "Pedestal"
	ped.visible = false               # (its step stays; a round pool of dark water lies over it)
	_patch(c, 8.0, Color(0.035, 0.03, 0.02, 0.8), 0.0, 0.04)
	_pool_mesh(Vector2(c.x, c.z), 4.6, c.y + 0.32)
	_pools.append([Vector2(c.x, c.z), 4.6, c.y + 0.32])
	_slabs(_tower_material(c), c + Vector3(0, 0, 12), 8, 22.0, 2.8)
	# scaffolding up the inside of the wall, in four places
	for k in 4:
		var a := deg_to_rad(40.0 + 85.0 * k + rng.randf_range(-10, 10))
		var sc := c + Vector3(cos(a), 0, sin(a)) * (_tr(0.0) - 5.0)
		_scaffold(sc, 4.0 + rng.randf() * 2.0, 3.0 + rng.randf() * 1.5, 9.0 + 4.0 * float(k % 2), Vector3(c.x - sc.x, 0, c.z - sc.z).normalized())
	# concrete debris to fight behind, and puddles
	var spots := []
	for k in 16:
		var a := rng.randf() * TAU
		var q := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(9.0, 33.0)
		if q.z < c.z - 24.0 and absf(q.x - c.x) < 9.0:
			continue                 # the way in stays clear
		spots.append(q)
		var sz := Vector3(rng.randf_range(1.6, 4.0), rng.randf_range(0.7, 1.8), rng.randf_range(1.2, 3.0))
		var p := ground.on(q)
		box(self, p + Vector3(0, sz.y * 0.4, 0), sz, m_concrete, true, Vector3(rng.randf_range(-6, 6), rng.randf() * 180.0, rng.randf_range(-6, 6)))
		if k % 3 == 0:
			put("barrels", _o(0.9, "y", {"rust": 0.6, "pick": "barrel_OLD"}), p + Vector3(2.2, 0, 1.0), rng.randf() * 360.0, false)
		put_any([["rubble1", _o(2.4, "x", {"dirt": 0.8, "bright": 0.7})], ["debris", _o(3.0, "x", {"dirt": 0.9, "bright": 0.7})], ["pallets", _o(2.6, "x")]], p + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), rng.randf() * 360.0, false)
	for k in 7:
		var a := rng.randf() * TAU
		var q := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(7.0, 34.0)
		var r := rng.randf_range(1.2, 3.6)
		_pool_mesh(Vector2(q.x, q.z), r, ground.at(q.x, q.z) + 0.03)
		_pools.append([Vector2(q.x, q.z), r, ground.at(q.x, q.z) + 0.03])
	# young birches, saplings and cattails grown up through the rubble, round the walls
	var leaf := {"sway": true, "gi": false, "moss": 0.0, "dirt": 0.25, "sat": 0.75}
	var scrub := []
	for e in [["ConiferousShrub", 2.6], ["DeciduousShrub_", 2.4], ["RaspberryShrub", 1.7], ["HollyShrub", 1.6]]:
		scrub.append(Kit.item("forestpack", {"pick": e[0], "size": e[1], "fade": 70.0, "shadow": true, "cell": 16.0}.merged(leaf)))
	var ir := RandomNumberGenerator.new()
	ir.seed = 71
	var birch := ["yard1", "yard2", "yard4"]
	for k in 26:
		var a := ir.randf() * TAU
		var q := c + Vector3(cos(a), 0, sin(a)) * ir.randf_range(11.0, 35.0)
		if q.z < c.z - 22.0 and absf(q.x - c.x) < 9.0:
			continue
		var qv := Vector2(q.x, q.z)
		if k % 3 == 0:
			_grow_tree(birch[ir.randi() % 3], qv, ir.randf_range(0.45, 0.8))
		elif scrub[k % scrub.size()]["ok"]:
			_grow(scrub[k % scrub.size()], qv, ir.randf_range(0.6, 1.1))
	var cat := _cattail()
	for pl in _pools:
		if Vector2(pl[0].x - c.x, pl[0].y - c.z).length() < TOWER_R and cat != null:
			for k in 8:
				var q: Vector2 = pl[0] + Vector2.from_angle(ir.randf() * TAU) * pl[1] * ir.randf_range(0.7, 1.2)
				_cattail_at(cat, Vector3(q.x, ground.at(q.x, q.y) - 0.04, q.y), ir.randf_range(0.8, 1.3))
	# light from the open top: a shaft and a cold spot, and a few lamps lit by somebody
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = _tr(TOWER_H) - 1.0
	cm.bottom_radius = 16.0
	cm.height = TOWER_H
	cm.radial_segments = 24
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	shaft.mesh = cm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/tower_shaft.gdshader")
	sm.set_shader_parameter("noise_tex", Kit.noise())
	shaft.material_override = sm
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position = c + Vector3(0, TOWER_H / 2.0, 0)
	add_child(shaft)
	var sp := SpotLight3D.new()
	sp.light_color = Color(0.72, 0.82, 1.0)
	sp.light_energy = 3.0
	sp.spot_range = TOWER_H + 12.0
	sp.spot_angle = 24.0
	sp.spot_angle_attenuation = 0.6
	sp.position = c + Vector3(0, TOWER_H - 2.0, 0)
	sp.rotation_degrees = Vector3(-90, 0, 0)
	add_child(sp)
	for e in [[0.9, 0.0], [2.8, 0.0], [4.4, 0.0]]:
		var l := OmniLight3D.new()
		l.shadow_enabled = true
		l.light_color = Color(1.0, 0.72, 0.4)
		l.light_energy = 0.9
		l.omni_range = 9.0
		var q := c + Vector3(cos(e[0]), 0, sin(e[0])) * 28.0
		l.position = ground.on(q, 1.4)
		add_child(l)
	_place("trip_tower", c, "the cooling tower", TOWER_R, 0.0)

## A scaffold standing against the wall: poles, rails and planks.
func _scaffold(at: Vector3, w: float, d: float, h: float, face: Vector3) -> void:
	var bs := Basis.looking_at(-face, Vector3.UP)
	var base := ground.on(at)
	var lv := 0.0
	while lv <= h:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a: Vector3 = base + bs * Vector3(sx * w * 0.5, 0, sz * d * 0.5)
				if lv == 0.0:
					_steel.append(_seg(a, a + Vector3(0, h, 0), 0.1))
		for s in [-1.0, 1.0]:
			_steel.append(_seg(base + bs * Vector3(-w * 0.5, lv, s * d * 0.5), base + bs * Vector3(w * 0.5, lv, s * d * 0.5), 0.07))
			_steel.append(_seg(base + bs * Vector3(s * w * 0.5, lv, -d * 0.5), base + bs * Vector3(s * w * 0.5, lv, d * 0.5), 0.07))
		if lv > 0.0:
			_steel.append(_seg(base + bs * Vector3(-w * 0.5, lv - 3.0, d * 0.5), base + bs * Vector3(w * 0.5, lv, d * 0.5), 0.05))
			var mi := box(self, base + bs * Vector3(0, lv + 0.04, 0), Vector3(w, 0.08, d), m_wood, false)
			mi.basis = bs
		lv += 3.0
	_solid(base + Vector3(0, 1.0, 0), Vector3(0.5, 2.0, 0.5))

# ------------------------------------------------------------ the Heart
func _heart_build() -> void:
	var c := Vector3(TOWER.x, _floor, TOWER.z)
	_heart_pos = c + Vector3(0, 0.3 + HEART_UP, 0)
	_heart = Node3D.new()
	_heart.name = "Heart"
	_heart.position = _heart_pos
	add_child(_heart)
	# a churning core (heart.gdshader), a shell of crackling arcs, and shards that orbit it
	var m := MeshInstance3D.new()
	var core := SphereMesh.new()
	core.radius = 0.8
	core.height = 1.6
	core.radial_segments = 64
	core.rings = 32
	m.mesh = core
	var cmat := ShaderMaterial.new()
	cmat.shader = load("res://shaders/heart.gdshader")
	m.material_override = cmat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heart.add_child(m)
	_heart_model = m
	_heart_sm.append(cmat)
	var arcs := MeshInstance3D.new()
	var shell := SphereMesh.new()
	shell.radius = 1.12
	shell.height = 2.24
	shell.radial_segments = 48
	shell.rings = 24
	arcs.mesh = shell
	var amat := ShaderMaterial.new()
	amat.shader = load("res://shaders/heart_arcs.gdshader")
	arcs.material_override = amat
	arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(arcs)
	_heart_sm.append(amat)
	var shard := StandardMaterial3D.new()
	shard.albedo_color = Color(0.06, 0.07, 0.08)
	shard.roughness = 0.6
	shard.emission_enabled = true
	shard.emission = Color(0.2, 0.7, 1.0)
	shard.emission_energy_multiplier = 0.8
	var orng := RandomNumberGenerator.new()
	orng.seed = 19
	for o in 4:
		var orbit := Node3D.new()
		orbit.rotation = Vector3(orng.randf() * TAU, orng.randf() * TAU, 0)
		m.add_child(orbit)
		_heart_orbit.append([orbit, orng.randf_range(0.35, 0.9) * (1.0 if o % 2 == 0 else -1.0)])
		for k in 4:
			var piece := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(orng.randf_range(0.05, 0.22), orng.randf_range(0.04, 0.14), orng.randf_range(0.05, 0.2))
			piece.mesh = bm
			piece.material_override = shard
			var ang := orng.randf() * TAU
			var rad := orng.randf_range(1.3, 2.7)
			piece.position = Vector3(cos(ang) * rad, orng.randf_range(-0.25, 0.25), sin(ang) * rad)
			piece.rotation = Vector3(orng.randf() * TAU, orng.randf() * TAU, orng.randf() * TAU)
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			orbit.add_child(piece)
	_heart_light = OmniLight3D.new()
	_heart_light.shadow_enabled = true
	_heart_light.light_color = Color(0.3, 0.8, 1.0)
	_heart_light.light_energy = 6.0
	_heart_light.omni_range = 52.0
	_heart_light.omni_attenuation = 1.0
	_heart.add_child(_heart_light)
	var hz := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 2.7
	sph.height = 5.4
	sph.radial_segments = 24
	sph.rings = 12
	hz.mesh = sph
	var shm := ShaderMaterial.new()
	shm.shader = load("res://assets/shaders/distort.gdshader")
	shm.set_shader_parameter("noise_tex", Kit.noise())
	shm.set_shader_parameter("strength", 0.04)
	shm.set_shader_parameter("swirl", 1.0)
	shm.set_shader_parameter("scale", 1.6)
	shm.set_shader_parameter("ball", 1.0)
	shm.set_shader_parameter("tint", Color(0.3, 0.85, 1.0, 0.12))
	shm.render_priority = -1          # under the shaft of light
	hz.material_override = shm
	hz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heart.add_child(hz)
	_heart_haze = hz
	_heart_spot = _spot(_heart_pos, 1.9, heart_prompt, func(_who) -> void: heart_press())
	_place("trip_heart", _heart_pos, "the Heart", 12.0, 3.0)
	# Sasha, a little way off
	var body := ground.on(c + Vector3(6.3, 0, 4.4))
	put("dead_stalker", _o(1.8, "x", {"dirt": 0.8, "bright": 0.9, "moss": 0.0}), body, 160.0, false)
	_patch(body, 2.4, Color(0.05, 0.03, 0.025, 0.8), 0.0, 0.06)
	var by := ground.on(c + Vector3(7.5, 0, 5.6))          # his lantern, still burning
	put("lantern", _o(0.3, "y", {"moss": 0.0}), by, 0.0, false)
	var ll := OmniLight3D.new()
	ll.light_color = Color(1.0, 0.7, 0.36)
	ll.light_energy = 1.6
	ll.omni_range = 6.0
	ll.position = by + Vector3(0, 0.7, 0)
	add_child(ll)

func _pda_prompt() -> String:
	return tr("Take Sasha's PDA")

func _pda_build() -> void:
	var c := Vector3(TOWER.x, _floor, TOWER.z)
	var at := ground.on(c + Vector3(5.6, 0, 5.2))
	# (a plain box: the Kit's own "pda" would change the model the pause menu shows)
	var pda := box(self, at + Vector3(0, 0.02, 0), Vector3(0.1, 0.03, 0.17), Game.flat(Color(0.05, 0.05, 0.05), 0.5), false, Vector3(0, 40, 0))
	var screen := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.09)
	screen.mesh = qm
	screen.material_override = Game.flat(Color(0.3, 0.9, 0.5), 0.4, 1.2)
	screen.rotation_degrees = Vector3(-90, 0, 0)
	screen.position = Vector3(0, 0.017, 0)
	pda.add_child(screen)
	_pda_spot = _spot(at + Vector3(0, 0.25, 0), 0.5, _pda_prompt, _take_pda)

## The way to the Heart as a mission, for the HUD and the minimap (Minimap.missions_of).
func missions() -> Array:
	if _state in ["quiet", "greed"]:
		return []
	var steps: Array = []
	for i in CHECKPOINTS.size() - 1:                 # (the last one is the plant's gate)
		steps.append([tr("Get through %s") % tr(CP_NAMES[i]), _reached > i])
	steps.append(["Reach the cooling tower", _arrived])
	steps.append(["Find the Heart: use the dampener on it, or take it", false])
	var pos: Vector3 = _heart_pos if _arrived else (CHECKPOINTS[_reached] if _reached < CHECKPOINTS.size() else TOWER)
	var step := ""
	for st in steps:
		if not st[1]:
			step = st[0]
			break
	var out: Array = [{"id": "heart", "title": "End it", "steps": steps, "step": step, "pos": pos, "who": ""}]
	if _arrived and not _pda_taken and is_instance_valid(_pda_spot):
		var s := "Find Sasha, and his PDA"
		out.append({"id": "sasha", "title": "Sasha", "steps": [[s, false]], "step": s, "pos": _pda_spot.global_position, "who": ""})
	return out

func heart_prompt() -> String:
	var a := tr(str(_story_d.get("heart_use", "use the dampener"))) if int(Game.loot.get("q:dampener", 0)) > 0 else tr(str(_story_d.get("heart_none", "no dampener")))
	return "%s  ·  %s" % [a, tr(str(_story_d.get("heart_take", "hold E: take the Heart")))]

func _scale() -> float:
	return 0.05 if Game.test_mode else 1.0

func _take_pda(_who = null) -> void:
	if _pda_taken:
		return
	_pda_taken = true
	if is_instance_valid(_pda_spot):
		_pda_spot.queue_free()
	Items.give("q:pda")
	Game.notify.emit("Took Sasha's PDA")
	Game.log_event("Newbie took Sasha's PDA from his body in the cooling tower.")
	if Sfx.has("pda_on"):
		Sfx.ui("pda_on", -6.0)
	for line in _story_d.get("pda", []):
		var s := str(line)
		var reveal := func() -> void: Game.say.emit("Sasha (PDA)", s, true)
		if Voice.recorded("sasha", s) != "" and not Game.test_mode:
			var over := [false]
			Voice.say(Game.player, "sasha", s, true, reveal, true, func() -> void: over[0] = true)
			var t := 0.0
			while not over[0] and t < 15.0:
				if not get_tree().paused:
					t += get_process_delta_time()
				await get_tree().process_frame
			await get_tree().create_timer(0.5, false).timeout
		else:
			reveal.call()
			await get_tree().create_timer(clampf(1.0 + s.length() * 0.03, 2.0, 4.2) * _scale(), false).timeout

# ------------------------------------------------------------ the choice
## E was pressed on the Heart: let go in time and it is the dampener, hold it and you take the Heart.
func heart_press() -> void:
	if _state != "idle":
		return
	_state = "holding"
	_hold = 0.0

func _tick_hold(delta: float) -> void:
	if _state != "holding":
		return
	var p = Game.player
	if p == null or p.dead or Vector2(p.global_position.x - _heart_pos.x, p.global_position.z - _heart_pos.z).length() > 7.0:
		_let_go()                            # knocked out, or dragged away from it: that is no answer
		return
	if Input.is_action_pressed("interact"):
		_hold += delta
		_flare = clampf(_hold / HOLD, 0.0, 1.0) * 0.5
		if _hold >= HOLD:
			_flare = 0.0
			_take_heart()
		return
	_flare = 0.0
	if int(Game.loot.get("q:dampener", 0)) > 0:
		_use_dampener()
	else:
		_state = "idle"
		Game.notify.emit("You have no dampener. Hold E to take the Heart.")

func _let_go() -> void:
	if _state == "holding":
		_state = "idle"
		_flare = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:           # letting go of E in the menu is no choice either
		_let_go()

func _beat_sound(near_player: bool) -> void:
	var name := "heart_pulse"
	var pitch := 1.0
	if near_player and is_instance_valid(Game.player):
		var p := AudioStreamPlayer.new()
		p.stream = Sfx.pick(name)
		p.pitch_scale = pitch
		p.volume_db = -3.0
		p.bus = "World"
		add_child(p)
		p.finished.connect(p.queue_free)
		if p.stream:
			p.play()
		else:
			p.queue_free()
	else:
		Sfx.at(name, _heart_pos, 3.0, 28.0, 0.0, pitch)

func _use_dampener() -> void:
	_state = "quiet"
	Items.give("q:dampener", -1)
	Game.log_event("Newbie used the dampener on the Heart.")
	Game.notify.emit("The dampener hums.")
	var k := _scale()
	_flare = 0.0
	_dying = 1.0
	var tw := create_tween()
	tw.tween_property(self, "_flare", 1.0, 0.4 * k)
	tw.tween_property(self, "_dying", 0.0, 3.0 * k)
	var boom := "em_boom" if Sfx.has("em_boom") else "em_hit"
	Sfx.at(boom, _heart_pos, 6.0, 90.0, 0.0, 0.5)
	Sfx.play(boom, 2.0, 0.0)
	Game.places.erase("trip_heart")
	for m in Game.monsters:
		if is_instance_valid(m) and not m.dead:
			m.lair = false
			m._provoke()
			m.fleeing = true
	await get_tree().create_timer(3.4 * k, false).timeout
	_heart.visible = false
	await get_tree().create_timer(0.6 * k, false).timeout
	get_parent().end_game("quiet")

func _take_heart() -> void:
	_state = "greed"
	Game.log_event("Newbie took the Heart out of the tower.")
	Game.notify.emit("The Heart is in your pack. It is still beating.")
	_heart_model.visible = false
	_heart_haze.visible = false
	_heart_light.visible = false
	_heart_spot.process_mode = Node.PROCESS_MODE_DISABLED
	_heart_spot.collision_layer = 0
	_calling = 8.0 * _scale()
	_call_mutants()
	await get_tree().create_timer(8.0 * _scale(), false).timeout
	get_parent().end_game("greed")

## Everything left on the map comes for the player.
func _call_mutants() -> void:
	var p = Game.player
	for m in Game.monsters:
		if not is_instance_valid(m) or m.dead:
			continue
		m.lair = false
		m._provoke()
		m.fleeing = false
		m.target = p

# ------------------------------------------------------------ mutants
func _spawn_mutants() -> void:
	if _spawned:
		return
	_spawned = true
	var main := get_parent()
	var heart_g := Vector3(_heart_pos.x, _floor, _heart_pos.z)
	var groups := [
		["dog", 3, _on_way(_wt(2) - 20.0, -1.0), 7.0],
		["snork", 2, _on_way(_wt(5) - 14.0, 5.0), 9.0],
		["husk", 3, _on_way(_wt(6) + 12.0, -7.0), 8.0],
		["brute", 1, Vector3(113, 0, 62), 5.0],
		["bloodsucker", 1, heart_g + Vector3(-6, 0, 9), 12.0],
	]
	for g in groups:
		var c: Vector3 = ground.on(g[2])
		for i in int(g[1]):
			var a := TAU * i / float(g[1]) + rng.randf()
			var at := ground.on(c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.0, 3.0))
			var m = main._spawn_monster(str(g[0]), at)
			m.guard(c if g[0] != "bloodsucker" else heart_g, float(g[3]))
			_mobs.append(m)

# ------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	_time += delta
	if not _grass_clears.is_empty() and is_inside_tree() and _time > float(_grass_clears[0]):
		_grass_clears.pop_front()
		_clear_pool_grass()
	var p = Game.player
	if not _spawned and p != null and get_parent().started:
		_spawn_mutants()
	# the Heart: turning, pulsing (1.4 s), flaring white and dying
	if _heart != null:
		var ph := fposmod(_time, 1.4) / 1.4
		var beat := exp(-ph * 7.0) + 0.6 * exp(-pow(ph - 0.24, 2.0) * 170.0)
		if _state == "quiet":
			beat = 0.0
		_heart_model.rotation.y += delta * 0.4
		_heart_model.rotation.x = sin(_time * 0.3) * 0.15
		for o in _heart_orbit:
			(o[0] as Node3D).rotate_object_local(Vector3.UP, delta * float(o[1]))
		var flick := 1.0 + 0.25 * sin(_time * 23.0) * sin(_time * 7.3 + 1.0) + 0.15 * sin(_time * 51.0)
		_heart.position.y = _heart_pos.y + sin(_time * 0.8) * 0.08
		var lit := _heart_light.visible and (_state != "quiet" or _dying > 0.0)
		if _state == "quiet":
			var white := _flare
			_heart_light.light_color = Color(0.3, 0.8, 1.0).lerp(Color.WHITE, white)
			_heart_light.light_energy = (5.0 + 40.0 * white) * _dying
			for sm in _heart_sm:
				sm.set_shader_parameter("energy", (3.5 + 8.0 * white) * _dying)
				sm.set_shader_parameter("white", white)
			(_heart_haze.material_override as ShaderMaterial).set_shader_parameter("strength", 0.04 * _dying)
		elif lit:
			_heart_light.light_energy = (4.0 + 9.0 * beat + _flare * 14.0) * flick
			for sm in _heart_sm:
				sm.set_shader_parameter("energy", 2.6 + 2.4 * beat + _flare * 3.0)
		_beat -= delta
		if _beat <= 0.0 and _state != "quiet" and p != null and is_instance_valid(p):
			_beat = 1.4 if _state != "holding" else 1.4 - 0.7 * clampf(_hold / HOLD, 0.0, 1.0)
			if _state == "greed":
				_beat_sound(true)
			elif p.global_position.distance_to(_heart_pos) < 120.0:
				_beat_sound(false)
	_tick_hold(delta)
	if _state == "greed" and _calling > 0.0:
		_calling -= delta
		_call_mutants()
	if p != null and is_instance_valid(p):
		var q := Vector2(p.global_position.x, p.global_position.z)
		var wt := _way_at(q)
		_best_t = maxf(_best_t, wt.x if wt.y < 40.0 else 0.0)
		while _reached < CHECKPOINTS.size() and _best_t >= _way_at(Vector2(CHECKPOINTS[_reached].x, CHECKPOINTS[_reached].z)).x - 1.0:
			_reached += 1
			Game.notify.emit(tr("You got through %s.") % tr(CP_NAMES[_reached - 1]))
		if not _arrived and q.distance_to(Vector2(TOWER.x, TOWER.z)) < TOWER_R + 6.0:
			_arrived = true
			Game.notify.emit(str(_story_d.get("arrive", "")))

# ------------------------------------------------------------ the forest
func _vegetation() -> void:
	var leaf := {"sway": true, "gi": false, "moss": 0.0, "dirt": 0.25, "sat": 0.75}
	var birch := ["yard1", "yard2", "yard4"]
	var shrubs := [_atlas_tree("_009", 3.2, 90.0), _atlas_tree("_010", 1.6, 90.0), _atlas_tree("_011", 1.4, 90.0), _atlas_tree("_012", 1.7, 90.0)]
	var bush := Kit.item("bush", {"size": 1.5, "range": 90.0}.merged(leaf))
	if bush["ok"]:
		shrubs.append(bush)
	var near_opts := {"cell": 16.0, "tint": Color(0.95, 1.0, 0.85), "bright": 0.85}.merged(leaf, false)
	var pairs := ["fir", "fir", "pine", "noble", "pine"]
	var leafy := ["birch1", "birch3", "maple", "oak"]
	var scrub := []
	for e in [["ConiferousShrub", 2.6], ["DeciduousShrub_", 2.4], ["Coniferous Sapling", 2.6], ["RaspberryShrub", 1.7], ["HollyShrub", 1.6]]:
		scrub.append(Kit.item("forestpack", {"pick": e[0], "size": e[1], "fade": 70.0, "shadow": true}.merged(near_opts)))
	var rocks := []
	for e in [["BoulderMossyLarge", 1.5], ["BoulderOutcropMossyMedium", 1.6]]:
		rocks.append(Kit.item("forestpack", {"pick": e[0], "size": e[1], "range": 90.0, "moss": 1.0, "bright": 0.7}))
	var grey := {"tint": Color(0.62, 0.58, 0.52), "bright": 0.85, "moss": 0.0}
	var n := 0
	var step := 5.0
	var x := -330.0
	while x < 330.0:
		var z := -330.0
		while z < 330.0:
			var p := Vector2(x + rng.randf_range(-2.3, 2.3), z + rng.randf_range(-2.3, 2.3))
			var out := maxf(absf(p.x), absf(p.y))
			z += step if out < 220.0 else step * 1.35
			if not _free(p):
				continue
			var wa := _way_at(p)
			var edge := maxf(0.0, wa.y - 14.0)
			# the boggy part: few live trees, dead ones leaning over the water
			var bog := 0.0
			if wa.x > _wt(2) - 10.0 and wa.x < _wt(5) + 10.0:
				bog = clampf(1.0 - wa.y / 48.0, 0.0, 1.0)
			var r := rng.randf()
			if bog > 0.0 and rng.randf() < bog * 0.85:
				if out < HALF and r < 0.5:
					var tilt := Vector3(rng.randf_range(-0.28, 0.28), 0, rng.randf_range(-0.28, 0.28))
					var _t := dead_tree(rng)
					put(_t, tree_o(_t, rng.randf_range(4.5, 8.5), grey), Vector3(p.x, 0, p.y), rng.randf() * 360.0, false, tilt)
				continue
			n += 1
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
	# dead trees along the way, and up against the plant
	for k in 30:
		var p := _on_way(rng.randf_range(0.0, _cum[-1]), (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(9.0, 26.0))
		if _way_at(Vector2(p.x, p.z)).y > 5.0 and Vector2(p.x - TOWER.x, p.z - TOWER.z).length() > TOWER_R + 6.0:
			var _t := dead_tree(rng)
			put(_t, tree_o(_t, rng.randi_range(5, 8) * 1.0, grey), p, rng.randf() * 360.0, false, Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)))
	print("[expedition] trees: ", n)
	await _stage(0.75, "Walking through the forest")
	_grass(leaf)

# ------------------------------------------------------------ test
func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _path_to(from: Vector3, to: Vector3) -> Array:
	var map := get_world_3d().navigation_map
	var a := NavigationServer3D.map_get_closest_point(map, from)
	var b := NavigationServer3D.map_get_closest_point(map, to)
	var qp := NavigationPathQueryParameters3D.new()          # (a long way needs more than the usual 4096 polygons searched)
	qp.map = map
	qp.start_position = a
	qp.target_position = b
	qp.path_search_max_polygons = 100000
	var qr := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(qp, qr)
	var path := qr.path
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i].distance_to(path[i - 1])
	var off := 999.0
	if not path.is_empty():
		off = Vector2(path[-1].x - to.x, path[-1].z - to.z).length()
	return [off <= 2.5, length, off, path.size()]

## One line for each of this trip's places: whether the navmesh leads there from the start.
func check_places() -> Array[String]:
	var out: Array[String] = []
	for id in _mine:
		var pl: Dictionary = Game.places[id]
		var r := _path_to(ground.on(START), pl["pos"])
		out.append("%s %s r=%.0f: %s" % [id, pl["pos"], pl["r"], "reachable" if r[0] or r[2] <= pl["r"] else "NOT reachable (path ends %.1f m away)" % r[2]])
	return out

func selftest() -> void:
	var main := get_parent()
	var p = Game.player
	var titles = main.features.get("Titles")
	var over := [false]
	if titles:
		if titles.finished.is_connected(main._to_main_menu):
			titles.finished.disconnect(main._to_main_menu)         # (it would reload the scene)
		titles.finished.connect(func() -> void: over[0] = true)
	for i in 600:
		await get_tree().physics_frame
		if not NavigationServer3D.map_get_path(get_world_3d().navigation_map, START, _on_way(40.0), true).is_empty():
			break
	var nmap := get_world_3d().navigation_map
	print("[test] navmesh: %d polygons, %d regions on the map, iteration %d, active %s, closest to START %s" % [nav_polygons(), NavigationServer3D.map_get_regions(nmap).size(), NavigationServer3D.map_get_iteration_id(nmap), NavigationServer3D.map_is_active(nmap), NavigationServer3D.map_get_closest_point(nmap, START)])
	print("[test] built in %d ms; the land is %d m wide, trees: see above" % [_build_ms, int(HALF * 2)])
	print("[test] START %s, yaw %.2f; way %.0f m long; tower at %s (floor y %.2f), Heart at %s" % [START, START_YAW, _cum[-1], TOWER, _floor, _heart_pos])
	var shell := (get_node("CoolingTower") as MeshInstance3D).get_aabb()
	print("[test] cooling tower: size %s (height %.0f m, %.0f m across), doorway %.1f m wide; the Heart is %.2f m across, %.1f m over the floor" % [shell.size.snapped(Vector3.ONE * 0.1), shell.size.y, shell.size.x, 2.0 * _tr(0.0) * sin(deg_to_rad(3.0 * 3.0) / 2.0), (Game.local_aabb(_heart_model).size * _heart_model.scale).x, _heart_pos.y - _floor])
	for i in CHECKPOINTS.size():
		print("[test] checkpoint %d %s: %s" % [i + 1, CHECKPOINTS[i], CP_NAMES[i]])
	# is it all walkable: every 4 m of the way must be on the navmesh
	var off_mesh := []
	var tt := 0.0
	while tt <= _cum[-1]:
		var q := ground.on(_on_way(tt))
		var cl := NavigationServer3D.map_get_closest_point(nmap, q)
		if Vector2(cl.x - q.x, cl.z - q.z).length() > 1.0 or absf(cl.y - q.y) > 1.5:
			off_mesh.append("t=%d (%.0f, %.0f) %.1f m" % [tt, q.x, q.z, cl.distance_to(q)])
		tt += 4.0
	print("[test] the way is on the navmesh except at: %s" % [off_mesh])
	var cuts := []
	tt = 0.0
	while tt + 3.0 <= _cum[-1]:
		var r := _path_to(ground.on(_on_way(tt)), ground.on(_on_way(tt + 3.0)))
		if not r[0] or r[1] > 6.0:
			cuts.append("t=%d %s -> %s (%.1f m, ends %.1f off)" % [tt, ground.on(_on_way(tt)).snapped(Vector3.ONE * 0.1), ground.on(_on_way(tt + 3.0)).snapped(Vector3.ONE * 0.1), r[1], r[2]])
		tt += 3.0
	print("[test] places on the way where the navmesh does not join up: %s" % [cuts])
	var targets := [["checkpoint 1", CHECKPOINTS[0]], ["checkpoint 2", CHECKPOINTS[1]], ["checkpoint 3", CHECKPOINTS[2]], ["checkpoint 4", CHECKPOINTS[3]],
		["the doorway", Vector3(115, _floor, 83)], ["the Heart", Vector3(TOWER.x, _floor, TOWER.z - 3.0)], ["Sasha", Vector3(TOWER.x + 3.6, _floor, TOWER.z + 3.9)]]
	for t in targets:
		var from: Vector3 = START
		var r := _path_to(ground.on(from), ground.on(t[1]))
		print("[test] path START -> %s: %s (%.0f m, ends %.1f m off, %d points)" % [t[0], "reachable" if r[0] else "NOT reachable", r[1], r[2], r[3]])
	var inside := _path_to(Vector3(115, _floor, 70), Vector3(TOWER.x, _floor, TOWER.z - 3.0))
	print("[test] path from the breach to the Heart: %s (%.0f m)" % ["reachable" if inside[0] else "NOT reachable", inside[1]])
	for l in check_places():
		print("[test] place ", l)
	# the mutants
	_spawn_mutants()
	await _wait(3)
	var kinds := {}
	var guarding := 0
	for m in _mobs:
		kinds[m.kind] = int(kinds.get(m.kind, 0)) + 1
		if m.guarding():
			guarding += 1
	print("[test] mutants: %d %s, guarding: %d, bloodsucker at %s" % [_mobs.size(), kinds, guarding, _mobs[-1].global_position.snapped(Vector3.ONE * 0.1)])
	# the anomalies
	var an = main.features.get("Anomalies")
	if an:
		var per: Array = an.fields.map(func(f) -> String: return "%s %s" % [f["label"], f["list"].map(func(a) -> String: return a.kind)])
		print("[test] anomaly fields: %d %s, anomalies %d, artifacts %d in fields %s, places %s" % [an.fields.size(), per, an.anomalies.size(), an.arts.size(), an.arts.map(func(a) -> int: return a.field), Game.places.keys().filter(func(k) -> bool: return str(k).begins_with("field"))])
	print("[test] crates: %d, the army crate holds %s" % [crates.size(), crates[0].contents])
	# the checkpoints
	var cp: Array = []
	for pos in [Vector3(-140, 0, -130), Vector3(-30, 0, -30), Vector3(60, 0, 36), Vector3(100, 0, 58), Vector3(115, 0, 100)]:
		cp.append(str(checkpoint(pos).snapped(Vector3.ONE * 0.1)))
	_best_t = 0.0
	print("[test] checkpoint() at five points along the way: %s" % [cp])
	# death after the army checkpoint
	p.global_position = ground.on(Vector3(80, 0.5, 45))
	await _wait(5)
	_best_t = _way_at(Vector2(80, 45)).x
	p.health = 0.0
	p.hurt(10.0, "a test")
	await main._on_player_died()
	var cp3 := ground.on(CHECKPOINTS[1])
	print("[test] killed after the second checkpoint, woke at %s (checkpoint 2 is %s): %s" % [p.global_position.snapped(Vector3.ONE * 0.1), cp3.snapped(Vector3.ONE * 0.1), p.global_position.distance_to(cp3) < 1.5])
	p.health = 100.0
	p.frozen = false
	# the PDA
	var heard: Array = []
	var on_say := func(who: String, text: String, _radio: bool) -> void: heard.append("%s: %s" % [who, text])
	Game.say.connect(on_say)
	p.global_position = _pda_spot.global_position + Vector3(1.0, 0, 0)
	print("[test] PDA prompt: '%s'" % _pda_spot.prompt())
	_pda_spot.interact(p)
	await get_tree().create_timer(2.5).timeout
	Game.say.disconnect(on_say)
	print("[test] PDA: q:pda %d, %d lines spoken: %s" % [int(Game.loot.get("q:pda", 0)), heard.size(), heard.slice(0, 2)])
	# the choice: the dampener
	Game.loot.erase("q:dampener")
	print("[test] Heart prompt without a dampener: '%s'" % heart_prompt())
	Game.loot["q:dampener"] = 1
	print("[test] Heart prompt with one: '%s'; radiation place: %s" % [heart_prompt(), Game.places.get("trip_heart", {}).get("rad", 0.0)])
	p.global_position = Vector3(_heart_pos.x + 3.2, _floor + 0.1, _heart_pos.z)
	var flee0 := _mobs.filter(func(m) -> bool: return is_instance_valid(m) and m.fleeing).size()
	heart_press()
	await _wait(3)
	await get_tree().create_timer(5.0).timeout
	var fled := _mobs.filter(func(m) -> bool: return is_instance_valid(m) and m.fleeing).size()
	print("[test] dampener: ending '%s', chapter %s, q:dampener left %d, fleeing %d -> %d, Heart visible %s" % [Game.story.get("ending", ""), Game.story.get("chapter", 0), int(Game.loot.get("q:dampener", 0)), flee0, fled, _heart.visible])
	while not over[0]:
		await get_tree().process_frame
	over[0] = false
	# the choice: take it (held 3 s)
	_state = "idle"
	_heart.visible = true
	Game.story.erase("ending")
	p.frozen = false
	for m in _mobs:
		if is_instance_valid(m):
			m.fleeing = false
	p.global_position = Vector3(_heart_pos.x + 3.2, _floor + 0.1, _heart_pos.z)
	p.health = 100.0
	Input.action_press("interact")
	heart_press()
	while _state != "greed":
		await get_tree().process_frame
	await _wait(5)
	var called := _mobs.filter(func(m) -> bool: return is_instance_valid(m) and not m.dead and m.target == p).size()
	print("[test] held E: state %s, Heart model visible %s, mutants coming for the player: %d of %d" % [_state, _heart_model.visible, called, _mobs.filter(func(m) -> bool: return is_instance_valid(m)).size()])
	await get_tree().create_timer(8.0 * _scale() + 1.0).timeout
	Input.action_release("interact")
	print("[test] greed: ending '%s', chapter %s" % [Game.story.get("ending", ""), Game.story.get("chapter", 0)])
	while not over[0]:
		await get_tree().process_frame
