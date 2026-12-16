class_name Butcher
extends Node3D
## Cutting up a dead mutant, as you see it: you drop to a knee, grab a limb, bury
## the knife in the joint, then throw your weight on it and wrench: off it comes.
## Hands and head follow curves through a few places (no stops), by way of springs,
## so that everything has weight and swings a little past. The piece is the mutant's own: the triangles of its mesh that hang on those bones;
## the body keeps a stump. A brute has its heart taken out instead, and a
## tushkano is so small that you take all of it.

# which bones come off (beginnings of their names, for either side), and the joint
const CUTS := {
	"husk": [["bip01_l_hand", "bip01_l_finger"], ["bip01_r_hand", "bip01_r_finger"]],
	"snork": [["leftfoot", "bip01_l_toe"], ["rightfoot", "bip01_r_toe"]],
	"dog": [["handL", "pawL"], ["handR", "pawR"]],
	"tushkano": [["bip01_neck"]],
	"brute": [["Spine1"]],
	"bloodsucker": [["bip01_head"]],          # the tentacles are on its face
}
const SIZE := 0.68             # the hands are drawn larger and further off than they are: here they are life-size
# the scene, in seconds: the knife goes in, the limb comes off, you begin to rise, done
const STAB := 0.40
const TEAR := 0.96
const RISE := 1.50
const DONE := 2.05
# [when, where, turned how]: from the joint, as seen from the kneeling eyes
const KNIFE := [
	[0.00, Vector3(0.20, -0.24, 0.12), Vector3(0.2, -0.4, -0.5)], [0.20, Vector3(0.10, 0.10, 0.09), Vector3(0.35, -0.1, 0.4)],
	[0.31, Vector3(0.10, 0.16, 0.09), Vector3(0.45, -0.05, 0.6)], [0.40, Vector3(0.0, -0.005, 0.0), Vector3(0.0, 0.0, 0.55)],
	[0.52, Vector3(0.004, -0.014, 0.0), Vector3(0.04, 0.05, 0.62)], [0.76, Vector3(0.022, 0.004, 0.012), Vector3(0.10, -0.08, 0.42)],
	[0.96, Vector3(-0.02, -0.075, -0.02), Vector3(-0.10, 0.05, 0.02)], [1.06, Vector3(-0.07, -0.12, -0.05), Vector3(-0.3, 0.2, -0.1)],
	[1.36, Vector3(0.13, -0.05, 0.05), Vector3(0.1, -0.2, -0.5)], [1.62, Vector3(0.20, -0.16, 0.10), Vector3(0.2, -0.35, -0.6)], [2.05, Vector3(0.34, -0.75, 0.22), Vector3(0.2, -0.4, -0.6)]]
const LEFT := [       # added to where it holds on
	[0.00, Vector3(-0.22, -0.34, 0.14), Vector3(0.2, 0.0, 0.2)], [0.20, Vector3(-0.03, 0.05, 0.02), Vector3(0.05, 0.0, 0.1)], [0.32, Vector3.ZERO, Vector3.ZERO],
	[0.44, Vector3(0.004, -0.014, -0.006), Vector3(0.0, 0.05, -0.05)], [0.74, Vector3(-0.010, 0.012, 0.022), Vector3(0.05, -0.05, 0.12)], [0.94, Vector3(-0.016, 0.020, 0.036), Vector3(0.08, -0.1, 0.18)],
	[1.07, Vector3(-0.05, 0.12, 0.075), Vector3(0.35, -0.2, 0.35)], [1.30, Vector3(0.02, 0.105, 0.0), Vector3(0.15, 0.15, 0.1)], [1.56, Vector3(0.02, 0.07, 0.0), Vector3(0.1, 0.25, 0.05)], [2.05, Vector3(-0.30, -0.80, 0.22), Vector3(0.0, 0.2, 0.3)]]
const HEAD := [       # leaning and turning, from the kneeling eyes
	[0.00, Vector3.ZERO, Vector3.ZERO], [0.28, Vector3(0.012, 0.035, 0.03), Vector3(0.05, -0.05, -0.035)], [0.43, Vector3(0.0, -0.05, -0.045), Vector3(-0.05, 0.02, 0.03)],
	[0.60, Vector3(0.004, -0.03, -0.03), Vector3(-0.02, 0.0, 0.01)], [0.80, Vector3(-0.012, -0.005, 0.0), Vector3(0.02, 0.05, 0.075)], [0.95, Vector3(0.004, -0.055, -0.035), Vector3(-0.06, 0.0, 0.02)],
	[1.08, Vector3(0.02, 0.05, 0.085), Vector3(0.16, -0.04, -0.09)], [1.34, Vector3(0.0, 0.02, 0.03), Vector3(0.10, 0.05, -0.02)], [1.60, Vector3(0.0, 0.0, 0.02), Vector3(0.04, 0.0, 0.0)], [2.05, Vector3.ZERO, Vector3.ZERO]]

# the blade across the joint: it points left and a little away, its edge down (the columns are the knife's own axes)
static var BLADE := _blade()

var player
var body                         # the dead Monster
var skel: Skeleton3D
var at := Vector3.ZERO           # the joint
var piece: Node3D
var _joint := -1
var _t := 0.0
var _step := 0
var _from := Transform3D()       # where the eyes were
var _eye := Transform3D()        # and where they are for this
var _wound: MeshInstance3D
var _radius := 0.05
var _slow := 0.0                 # a blow landing: time all but stops for a moment
var _eye_at := Spring.new(230.0, 21.0)
var _eye_turn := Quaternion()
var _lean := Spring.new(120.0, 11.0)
var _tilt := Spring.new(110.0, 9.5)
var _knife := Spring.new(1500.0, 58.0)
var _knife_rot := Spring.new(700.0, 36.0)
var _palm := Spring.new(650.0, 33.0)
var _palm_rot := Spring.new(260.0, 19.0)
var _noise := FastNoiseLite.new()
var _drip := 0.0
var _jolt := 0.0
var _torn := false
var _given := false
var _rest := Vector3.ZERO        # where the body lies
static var _flesh: StandardMaterial3D

static func _blade() -> Basis:
	var z := -Vector3(-0.86, -0.10, -0.50).normalized()
	var x := Vector3.DOWN.slide(z).normalized()
	return Basis(x, z.cross(x), z)

static func start(p, b) -> Butcher:
	var c := Butcher.new()
	c.player = p
	c.body = b
	p.get_parent().add_child(c)
	return c

func _ready() -> void:
	process_priority = 90        # after the player, before the hands
	body._lie()
	_rest = body.body.position
	skel = body.find_children("*", "Skeleton3D", true, false)[0]
	_from = player.cam.global_transform
	_choose()
	_place_eye()
	_make_wound()
	_make_piece()
	_noise.seed = randi()
	_noise.frequency = 1.0
	_eye_at.x = _from.origin
	_eye_turn = _from.basis.get_rotation_quaternion()
	for e in [[_knife, _knife_rot, KNIFE], [_palm, _palm_rot, LEFT]]:
		e[0].x = e[2][0][1]
		e[1].x = e[2][0][2]
	Sfx.play("cloth", -8.0)
	player.gun.begin_cut()

## Something on a spring: it lags, and swings past.
class Spring:
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	var k := 100.0
	var c := 14.0
	func _init(k_: float, c_: float) -> void:
		k = k_
		c = c_
	func to(target: Vector3, delta: float) -> Vector3:
		var n := maxi(1, ceili(delta / 0.004))
		var d := delta / n
		for i in n:
			v += ((target - x) * k - v * c) * d
			x += v * d
		return x

## A smooth curve through the places in `keys` (column 1 or 2), at time t.
static func along(keys: Array, t: float, col: int) -> Vector3:
	var n := keys.size()
	if t <= float(keys[0][0]):
		return keys[0][col]
	for i in n - 1:
		var t0: float = keys[i][0]
		var t1: float = keys[i + 1][0]
		if t > t1:
			continue
		var p0: Vector3 = keys[i][col]
		var p1: Vector3 = keys[i + 1][col]
		var m0: Vector3 = Vector3.ZERO if i == 0 else (p1 - (keys[i - 1][col] as Vector3)) / (t1 - float(keys[i - 1][0]))
		var m1: Vector3 = Vector3.ZERO if i + 2 >= n else ((keys[i + 2][col] as Vector3) - p0) / (float(keys[i + 2][0]) - t0)
		return _hermite(p0, p1, m0 * (t1 - t0), m1 * (t1 - t0), (t - t0) / (t1 - t0))
	return keys[n - 1][col]

static func _hermite(p0: Vector3, p1: Vector3, m0: Vector3, m1: Vector3, u: float) -> Vector3:
	var u2 := u * u
	var u3 := u2 * u
	return p0 * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * (u3 - 2.0 * u2 + u) + p1 * (3.0 * u2 - 2.0 * u3) + m1 * (u3 - u2)

# ------------------------------------------------------------ what is cut, and where from
func _bones(starts: Array) -> Array:
	var out := []
	for i in skel.get_bone_count():
		for s in starts:
			if skel.get_bone_name(i).begins_with(s):
				out.append(i)
				break
	return out

func _choose() -> void:
	var best := -INF
	for c in CUTS[body.kind]:
		var bs := _bones(c)
		if bs.is_empty():
			continue
		var p: Vector3 = skel.global_transform * skel.get_bone_global_pose(bs[0]).origin
		# the one that lies higher and nearer
		var score: float = p.y * 1.5 - p.distance_to(player.global_position)
		if score > best:
			best = score
			_joint = bs[0]
			at = p
	if _joint < 0:
		at = body.middle()
	if body.kind == "brute":         # the skin over it
		var top := _surface(at + Vector3(0, 2, 0), Vector3.DOWN)
		if top != Vector3.INF:
			at = top
	var floor_: float = player.get_parent().world.ground.at(at.x, at.z) if at.y > -1.0 else at.y
	at.y = maxf(at.y, floor_ + 0.05)

## The first place of the body's skin on this ray.
func _surface(o: Vector3, d: Vector3) -> Vector3:
	var out := Vector3.INF
	for mi in skel.get_parent().find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		var baked: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
		var tm: TriangleMesh = baked.generate_triangle_mesh() if baked else null
		if tm == null:
			continue
		var inv: Transform3D = mi.global_transform.affine_inverse()
		var hit := tm.intersect_ray(inv * o, (inv.basis * d).normalized())
		if not hit.is_empty():
			var p: Vector3 = mi.global_transform * (hit["position"] as Vector3)
			if out == Vector3.INF or p.distance_to(o) < out.distance_to(o):
				out = p
	return out

func _place_eye() -> void:
	var me: Vector3 = player.global_position - at
	me.y = 0.0
	var out: Vector3 = at - body.middle()      # the limb should point at you
	out.y = 0.0
	var way := me.normalized() + (out.normalized() * 0.9 if out.length() > 0.15 and body.kind not in ["brute", "tushkano"] else Vector3.ZERO)
	if way.length() < 0.3:
		way = me
	way = way.normalized() if way.length() > 0.05 else Vector3.BACK
	var p := at + way * 0.27 + Vector3(0, 0.33, 0)
	_eye = Transform3D(Basis(), p).looking_at(at + Vector3(0, 0.055, 0), Vector3.UP)

static func flesh() -> StandardMaterial3D:
	if _flesh == null:
		_flesh = StandardMaterial3D.new()
		var n := FastNoiseLite.new()
		n.frequency = 0.03
		n.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(0.05, 0.003, 0.003), Color(0.22, 0.012, 0.010), Color(0.38, 0.09, 0.07)])
		ramp.offsets = PackedFloat32Array([0.25, 0.55, 0.85])
		var t := NoiseTexture2D.new()
		t.noise = n
		t.seamless = true
		t.color_ramp = ramp
		_flesh.albedo_texture = t
		var bump := NoiseTexture2D.new()
		bump.noise = n
		bump.seamless = true
		bump.as_normal_map = true
		bump.bump_strength = 12.0
		_flesh.normal_enabled = true
		_flesh.normal_texture = bump
		_flesh.roughness = 0.42
		_flesh.metallic_specular = 0.45
	return _flesh

## A lump of raw meat with a bit of bone in it.
static func stump(r: float, way := Vector3.ZERO) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 22
	sm.rings = 12
	var a := sm.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	n.seed = randi()
	n.frequency = 1.6
	for i in v.size():
		v[i] *= r * (1.0 + 0.5 * n.get_noise_3dv(v[i]))
		v[i] -= way * way.dot(v[i]) * 0.5          # flat across the limb
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = flesh()
	if way != Vector3.ZERO:
		var b := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = r * 0.20
		c.bottom_radius = r * 0.26
		c.height = r * 0.7
		c.radial_segments = 9
		b.basis = Basis(Quaternion(Vector3.UP, way if way.y > -0.99 else Vector3(0.1, -0.99, 0).normalized()))
		b.position = way * r * 0.22
		b.mesh = c
		b.material_override = Game.flat(Color(0.42, 0.22, 0.16), 0.4)
		mi.add_child(b)
	return mi

func _make_wound() -> void:
	_wound = stump(1.0, _limb() if body.kind != "brute" else Vector3.ZERO)
	add_child(_wound)
	_wound.global_position = at
	_wound.visible = false

## The triangles that hang on the bones to be cut, as a thing of its own with the joint at its origin.
func _make_piece() -> void:
	piece = Node3D.new()
	piece.visible = false
	add_child(piece)
	if body.kind == "brute":
		var it := Kit.item("p_heart", {"size": 0.21, "axis": "y", "moss": 0.0, "dirt": 0.35, "bright": 0.38, "sat": 0.85})
		for p in it["parts"]:
			var mi := MeshInstance3D.new()
			mi.mesh = p[0]
			mi.transform = Transform3D(Basis(), Vector3(0, -0.10, 0)) * (p[1] as Transform3D)
			piece.add_child(mi)
		_radius = 0.13
		return
	var mine := {}
	for b in _side():
		mine[b] = true
	var reach: Array[float] = []
	for mi in skel.get_parent().find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or not mi.is_visible_in_tree():
			continue
		var binds := {}
		for i in mi.skin.get_bind_count():
			var b: int = mi.skin.get_bind_bone(i)
			if b < 0:
				b = skel.find_bone(mi.skin.get_bind_name(i))
			if body.kind == "tushkano" or mine.has(b):
				binds[i] = true
		var baked: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
		if baked == null:            # nothing is drawn (headless)
			continue
		var xf: Transform3D = Transform3D(Basis(), -at) * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var src: Array = mi.mesh.surface_get_arrays(s)
			var now: Array = baked.surface_get_arrays(s)
			var v: PackedVector3Array = now[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = now[Mesh.ARRAY_NORMAL]
			var uv = src[Mesh.ARRAY_TEX_UV]
			var bn = src[Mesh.ARRAY_BONES]
			var w = src[Mesh.ARRAY_WEIGHTS]
			var ix = src[Mesh.ARRAY_INDEX]
			if bn == null or ix == null or v.is_empty():
				continue
			var per: int = bn.size() / v.size()
			var inside := PackedByteArray()
			inside.resize(v.size())
			for i in v.size():
				var sum := 0.0
				for k in per:
					if binds.has(bn[i * per + k]):
						sum += w[i * per + k]
				inside[i] = 1 if sum > 0.5 else 0
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var any := false
			for t in range(0, ix.size(), 3):
				if inside[ix[t]] + inside[ix[t + 1]] + inside[ix[t + 2]] < 2:
					continue
				any = true
				for k in 3:
					var i: int = ix[t + k]
					var p: Vector3 = xf * v[i]
					st.set_normal((xf.basis * nn[i]).normalized())
					if uv != null and uv.size() > i:
						st.set_uv(uv[i])
					st.add_vertex(p)
					reach.append(p.length())
			if not any:
				continue
			if uv != null:
				st.generate_tangents()
			var out := MeshInstance3D.new()
			out.mesh = st.commit()
			out.material_override = mi.get_active_material(s)
			piece.add_child(out)
	reach.sort()
	if reach.size() > 20:          # how thick it is at the joint
		_radius = clampf(reach[int(reach.size() * 0.08)], 0.025, 0.075)
	if body.kind == "tushkano":
		_radius = 0.035
	var cap := stump(_radius * 0.85, -_limb())
	piece.add_child(cap)

## Which way the limb runs on from the joint.
func _limb() -> Vector3:
	var up := skel.get_bone_parent(_joint) if _joint >= 0 else -1
	if up < 0:
		return Vector3.UP
	var d: Vector3 = skel.global_basis * (skel.get_bone_global_pose(_joint).origin - skel.get_bone_global_pose(up).origin)
	return d.normalized() if d.length() > 0.001 else Vector3.UP

func _side() -> Array:
	for c in CUTS[body.kind]:
		var bs := _bones(c)
		if not bs.is_empty() and bs[0] == _joint:
			return bs
	return []

# ------------------------------------------------------------ the scene
func _process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(body) or player.skinning != body:
		end()
		return
	delta = minf(delta, 0.05)
	_slow -= delta
	var d := delta * (0.12 if _slow > 0.0 else 1.0)
	_t += d
	_events()
	if is_queued_for_deletion():
		return
	RenderingServer.global_shader_parameter_set("zone_clear", Vector4(at.x, at.y, at.z, 1.1 * smoothstep(0.0, 0.35, _t) * (1.0 - smoothstep(RISE, DONE, _t)) + 0.001))
	_look(delta)
	_hands(d)
	_jolt = lerpf(_jolt, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	var strain := _effort()
	body.body.position = _rest + Vector3(sin(_t * 61.0), absf(sin(_t * 47.0)), sin(_t * 53.0)) * 0.014 * (_jolt + strain * 0.35)

## How hard you are pulling, 0 to 1: it grows until the thing gives way.
func _effort() -> float:
	return smoothstep(STAB + 0.12, TEAR - 0.06, _t) if _t < TEAR else 0.0

func _events() -> void:
	if _step == 0 and _t > STAB - 0.02:
		_step = 1
		_slow = 0.05
		_jolt = 2.2
		_hit(Vector3(0.0, -0.9, -0.7), Vector3(-1.6, 0.4, 0.9))
		Sfx.play("stab", 2.0)
		Sfx.play("head_gore", -5.0)
		Sfx.play("hit_body", -6.0)
		_wound.visible = true
		_spurt(3)
		_splash(3)
		player.gun.bloody(0.45)
	if _step == 1 and _t > STAB + 0.30:
		_step = 2
		Sfx.play("cut", -4.0)             # it begins to give
		_spurt(1)
	if _step == 2 and _t > TEAR:
		_step = 3
		_tear()
	if _step >= 3 and _step < 7 and _t > TEAR + 0.06 * (_step - 2):      # it still pumps
		_step += 1
		_spurt(1)
	if not _given and _t > RISE - 0.1:
		_given = true
		body.skinned()
	if _t > DONE:
		player._skin_over()
		end()
		return
	if not _torn:
		var flat := Vector3(1.0, 0.35, 0.7) if body.kind == "brute" else Vector3.ONE
		_wound.scale = flat * _radius * lerpf(0.55, 1.1, clampf((_t - STAB) / (TEAR - STAB), 0.0, 1.0))

## Knock the head about: how fast it moves, and turns.
func _hit(move: Vector3, turn: Vector3) -> void:
	_lean.v += move
	_tilt.v += turn

func _tear() -> void:
	_torn = true
	_slow = 0.07
	_jolt = 3.0
	_hit(Vector3(0.35, 0.9, 1.3), Vector3(2.6, -0.8, -2.2))
	Sfx.play("hit_head", 0.0)               # the bone
	Sfx.play("rip", 0.0)
	Sfx.play("gore", -3.0)
	piece.visible = true
	_spurt(4)
	_splash(5)
	Fx.now.pool(at, 0.6)
	if body.kind == "tushkano":
		body.body.visible = false
		_wound.visible = false
	elif body.kind != "brute" and _joint >= 0:
		skel.set_bone_pose_scale(_joint, Vector3.ONE * 0.001)
	if body.kind != "tushkano":          # it stays with the body
		_wound.reparent(body.body)
	player.gun.bloody(1.0)

func _spurt(n: int) -> void:
	for i in n:
		var way := (Vector3.UP * randf_range(0.5, 1.3) + _eye.basis.z * randf_range(-0.2, 0.6) + _eye.basis.x * randf_range(-0.9, 0.9)).normalized()
		Fx.now.burst("squirt", at + Vector3(0, _radius * 0.4, 0), way)
	if n > 1:
		Fx.now.burst("mist", at, Vector3.UP)
		for i in n:
			Fx.now.drip(at + Vector3(randf_range(-0.25, 0.25), 0.05, randf_range(-0.25, 0.25)))

## Some of it gets in your face.
func _splash(n: int) -> void:
	var cl := CanvasLayer.new()
	cl.layer = 4
	player.get_parent().add_child(cl)
	var win := get_viewport().get_visible_rect().size
	for i in n:
		var t := TextureRect.new()
		t.texture = load("res://assets/blood/%s_%d.png" % [["splat", "drops"].pick_random(), randi_range(1, 3)])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var w := win.y * randf_range(0.10, 0.30)
		t.size = Vector2(w, w)
		t.pivot_offset = t.size * 0.5
		t.rotation = randf() * TAU
		# mostly round the edges
		var a := randf() * TAU
		t.position = win * 0.5 + Vector2(cos(a) * win.x, sin(a) * win.y) * randf_range(0.28, 0.48) - t.size * 0.5
		t.modulate = Color(0.5, 0.36, 0.36, randf_range(0.65, 0.9))
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(t)
		var tw := t.create_tween().set_parallel()
		tw.tween_property(t, "modulate:a", 0.0, randf_range(1.6, 2.6)).set_delay(0.5)
		tw.tween_property(t, "position:y", t.position.y + randf_range(10.0, 50.0), 3.0)
	get_tree().create_timer(3.6).timeout.connect(cl.queue_free)

## A number that wanders between -1 and 1.
func _wander(i: int, speed: float) -> float:
	return clampf(_noise.get_noise_2d(_t * speed, i * 37.0) * 2.0, -1.0, 1.0)

## The eyes: down, and up again at the end, always a little late; leaning into what
## the hands do; and never quite still, the less so the harder you pull.
func _look(delta: float) -> void:
	var down := smoothstep(-0.06, 0.42, _t)
	var up := smoothstep(RISE, DONE + 0.12, _t)
	var goal := _from.interpolate_with(_eye, down).interpolate_with(_stand(), up)
	# dropping to a knee isn't a straight line
	goal.origin += _eye.basis.x * 0.05 * sin(down * PI) + Vector3(0, -0.04, 0) * sin(up * PI)
	var here := _eye_at.to(goal.origin, delta)
	_eye_turn = _eye_turn.slerp(goal.basis.get_rotation_quaternion(), 1.0 - exp(-delta * 15.0))
	var calm := 1.0 - up
	var lean := _lean.to(along(HEAD, _t, 1), delta) * calm
	var tilt := _tilt.to(along(HEAD, _t, 2), delta) * calm
	var e := _effort()
	var shake := Vector3(_wander(1, 1.6), _wander(2, 1.4), _wander(3, 1.1) * 0.7) * 0.016 + Vector3(_wander(4, 9.0), _wander(5, 8.0), _wander(6, 7.0)) * 0.011 * e
	var sway := Vector3(_wander(7, 1.3), _wander(8, 1.5), _wander(9, 1.0)) * 0.007 + Vector3(_wander(10, 9.0), _wander(11, 8.5), 0.0) * 0.004 * e
	var b := Basis(_eye_turn) * Basis.from_euler(tilt + shake)
	player.cam.global_transform = Transform3D(b, here + Basis(_eye_turn) * (lean + sway))
	player.cam.fov = lerpf(player.cam.fov, 66.0, down * calm)

## Where the eyes will be when you are on your feet again.
func _stand() -> Transform3D:
	var f := -_eye.basis.z
	var yaw := atan2(-f.x, -f.z)
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.45), player.global_position + Vector3(0, 1.65, 0))

## Both hands.
func _hands(delta: float) -> void:
	var e := _eye
	var joint := e.affine_inverse() * at
	var big := clampf(_radius / 0.05, 0.7, 1.6)
	var hold := Vector3(-0.022, 0.004, 0.072) if body.kind != "brute" else Vector3(-0.12, 0.03, 0.05)
	var strain := _effort()
	var tremble := Vector3(_wander(20, 11.0), _wander(21, 12.0), _wander(22, 10.0)) * 0.006 * strain
	var pos := _knife.to(along(KNIFE, _t, 1) * Vector3(1, big if _t > STAB and _t < TEAR else 1.0, 1), delta) + tremble
	var rot := _knife_rot.to(along(KNIFE, _t, 2), delta) + tremble * 4.0
	var lp := hold + _palm.to(along(LEFT, _t, 1), delta) - tremble * 0.8
	var lr := _palm_rot.to(along(LEFT, _t, 2), delta)
	if body.kind == "tushkano" and _torn:
		lp += Vector3(0.03, -0.03, -0.24) * smoothstep(TEAR, TEAR + 0.3, _t)
	var tk := Transform3D(e.basis * Basis.from_euler(rot) * BLADE, e * (joint + pos))
	var tl := Transform3D(e.basis * Basis.from_euler(lr), e * (joint + lp))
	# as your head goes down, and comes up again, the hands go with it
	var gone := maxf(smoothstep(RISE - 0.1, DONE, _t), smoothstep(0.04, 0.30, _eye_at.x.distance_to(_eye.origin)) if _t < STAB + 0.15 else 0.0)
	var m: Transform3D = Transform3D().interpolate_with(player.cam.global_transform * e.affine_inverse(), gone)
	tk = m * tk
	tl = m * tl
	player.gun.cut(tk, tl, smoothstep(0.0, 0.16, _t))
	# what is in it
	if piece.visible:
		var turn := Basis.from_euler(lr + Vector3(0.6, 1.3, 0.4) * (0.25 if body.kind == "tushkano" else 1.0) * smoothstep(TEAR, RISE + 0.1, _t))
		var b: Basis = e.basis * turn * e.basis.inverse()
		b = m.basis * b
		# held by the end that was nearer to you: so the joint is away from the palm
		var grip: Vector3 = (e.basis * (-hold * 0.85)) if body.kind != "brute" else e.basis * Vector3(0.05, 0.02, -0.05)
		grip += e.basis * (Vector3(0.045, 0.05, 0.02) if body.kind != "brute" else Vector3(-0.03, 0.0, 0.03)) * smoothstep(TEAR, TEAR + 0.25, _t)
		var beat := 1.0
		if body.kind == "brute":        # it hasn't understood yet
			var q := fposmod(_t * 1.35, 1.0)
			beat = 1.0 + 0.07 * (exp(-pow((q - 0.1) * 14.0, 2.0)) + 0.6 * exp(-pow((q - 0.32) * 14.0, 2.0))) * (1.0 - 0.5 * smoothstep(TEAR, DONE, _t))
		piece.global_transform = Transform3D(b.scaled(Vector3.ONE * beat), tl.origin + b * grip)
		_drip -= delta
		if _drip <= 0.0 and gone < 0.3:
			_drip = randf_range(0.05, 0.14)
			Fx.now.burst("drop", piece.global_position, Vector3.DOWN)

## Over, or broken off.
func end() -> void:
	if is_instance_valid(player):
		player.gun.end_cut()
	RenderingServer.global_shader_parameter_set("zone_clear", Vector4(0, -1000, 0, 0))
	if is_instance_valid(body):
		body.body.position = _rest
	queue_free()
