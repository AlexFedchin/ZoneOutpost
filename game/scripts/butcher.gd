class_name Butcher
extends Node3D
## Cutting up a dead mutant, as you see it: you kneel, take hold of a limb, drive
## the knife in, saw through the joint, tear the piece off and look at it. The
## piece is the mutant's own: the triangles of its mesh that hang on those bones;
## the body keeps a stump. A brute has its heart taken out instead, and a
## tushkano is so small that you take all of it.

# which bones come off (beginnings of their names, for either side), and the joint
const CUTS := {
	"husk": [["bip01_l_hand", "bip01_l_finger"], ["bip01_r_hand", "bip01_r_finger"]],
	"snork": [["leftfoot", "bip01_l_toe"], ["rightfoot", "bip01_r_toe"]],
	"dog": [["handL", "pawL"], ["handR", "pawR"]],
	"tushkano": [["bip01_neck"]],
	"brute": [["Spine1"]],
}
const SIZE := 0.68             # the hands are drawn larger and further off than they are: here they are life-size
# the scene, in seconds
const GRAB := 0.75
const PLUNGE := 1.05
const SAW := 1.25
const TEAR := 3.0
const SHOW := 3.35
const AWAY := 4.75
const DONE := 5.2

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
var _stroke := 0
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
	player.gun.begin_cut()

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
	var k := 1.0
	var p := at + way * 0.40 * k + Vector3(0, 0.50 * k, 0)
	_eye = Transform3D(Basis(), p).looking_at(at + Vector3(0, 0.09, 0), Vector3.UP)

static func flesh() -> StandardMaterial3D:
	if _flesh == null:
		_flesh = StandardMaterial3D.new()
		var n := FastNoiseLite.new()
		n.frequency = 0.03
		n.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(0.10, 0.004, 0.004), Color(0.32, 0.02, 0.015), Color(0.55, 0.16, 0.12)])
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
		c.height = r * 1.15
		c.radial_segments = 9
		b.basis = Basis(Quaternion(Vector3.UP, way if way.y > -0.99 else Vector3(0.1, -0.99, 0).normalized()))
		b.position = way * r * 0.3
		b.mesh = c
		b.material_override = Game.flat(Color(0.50, 0.36, 0.27), 0.45)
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
		var it := Kit.item("p_heart", {"size": 0.21, "axis": "y", "moss": 0.0, "dirt": 0.25, "bright": 0.6, "sat": 0.9})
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
	_t += delta
	_events()
	if is_queued_for_deletion():
		return
	RenderingServer.global_shader_parameter_set("zone_clear", Vector4(at.x, at.y, at.z, 1.25 * smoothstep(0.0, 0.7, _t) * (1.0 - smoothstep(AWAY, DONE, _t)) + 0.001))
	_look(delta)
	_hands()
	_jolt = lerpf(_jolt, 0.0, clampf(delta * 9.0, 0.0, 1.0))
	if is_instance_valid(body):
		body.body.position = _rest + Vector3(sin(_t * 61.0), absf(sin(_t * 47.0)), sin(_t * 53.0)) * 0.012 * _jolt

func _events() -> void:
	if _step == 0 and _t > GRAB:
		_step = 1
		_jolt = 0.8
		Sfx.play("cloth", -12.0)
		Sfx.play("hit_body", -14.0)
	if _step == 1 and _t > PLUNGE:
		_step = 2
		_jolt = 2.0
		player._shake = 0.7
		Sfx.play("stab", 0.0)
		_wound.visible = true
		_spurt(true)
		player.gun.bloody(0.35)
	if _step == 2 and _t > SAW:
		var n := int((_t - SAW) / 0.36)
		if n >= _stroke and _t < TEAR - 0.15:
			_stroke = n + 1
			_jolt = 1.1
			Sfx.play("cut", -5.0 + randf() * 2.0)
			_spurt(false)
			player.gun.bloody(0.35 + 0.1 * _stroke)
		if _t > TEAR:
			_step = 3
			_tear()
	if _step == 3 and _t > AWAY - 0.35 and not _given:
		_given = true
		body.skinned()
	if _t > DONE:
		player._skin_over()
		end()
		return
	# how far the cut has gone
	var k := clampf((_t - PLUNGE) / (TEAR - PLUNGE), 0.0, 1.0)
	var flat := Vector3(1.0, 0.35, 0.7) if body.kind == "brute" else Vector3.ONE
	if not _torn:
		_wound.scale = flat * _radius * lerpf(0.5, 1.15, k)

func _tear() -> void:
	_torn = true
	_jolt = 2.5
	player._shake = 1.2
	Sfx.play("rip", -3.0)
	Sfx.later(0.1, "gore", -7.0)
	piece.visible = true
	_spurt(true)
	Fx.now.pool(at, 0.5)
	if body.kind == "tushkano":
		body.body.visible = false
		_wound.visible = false
	elif body.kind != "brute" and _joint >= 0:
		skel.set_bone_pose_scale(_joint, Vector3.ONE * 0.001)
	if body.kind != "tushkano":          # it stays with the body
		_wound.reparent(body.body)
	player.gun.bloody(1.0)

func _spurt(hard: bool) -> void:
	var up := (Vector3.UP + _eye.basis.z * 0.3 + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))).normalized()
	Fx.now.burst("squirt", at + Vector3(0, _radius * 0.5, 0), up)
	if hard:
		Fx.now.burst("squirt", at, (up + _eye.basis.x * 0.5).normalized())
		Fx.now.burst("mist", at, up)
		Fx.now.drip(at + Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1)))

func _look(delta: float) -> void:
	var k := smoothstep(0.0, 0.75, _t)
	var gone := smoothstep(AWAY - 0.1, DONE, _t)
	var back := _stand()
	var eye := _from.interpolate_with(_eye, k).interpolate_with(back, gone)
	# you breathe, lean into each stroke and look up at what you have got
	var saw := 1.0 if _t > SAW and _t < TEAR else 0.0
	var lift := smoothstep(SHOW - 0.2, SHOW + 0.5, _t) * (1.0 - gone)
	var b := Basis.from_euler(Vector3(sin(_t * 1.7) * 0.006 + lift * 0.14 + sin(_saw_phase()) * 0.004 * saw, sin(_t * 1.1) * 0.005, 0.02 * lift + sin(_saw_phase()) * 0.005 * saw))
	var sh: float = player._shake
	eye.basis = eye.basis * b * Basis.from_euler(Vector3(sin(_t * 71.0), sin(_t * 83.0), 0) * 0.006 * sh)
	eye.origin += eye.basis.y * -0.02 * saw
	player.cam.global_transform = eye

## Where the eyes will be when you are on your feet again.
func _stand() -> Transform3D:
	var f := -_eye.basis.z
	var yaw := atan2(-f.x, -f.z)
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.45), player.global_position + Vector3(0, 1.65, 0))

func _saw_phase() -> float:
	return (_t - SAW) * TAU / 0.36 * 0.5 * 2.0

## Both hands. Places are as seen from the kneeling eyes, with the joint as the origin.
func _hands() -> void:
	var e := _eye
	var joint := e.affine_inverse() * at
	var place := func(off: Vector3, rot: Vector3) -> Transform3D:
		return e * Transform3D(Basis.from_euler(rot), joint + off)
	var r := _radius
	# the knife: the middle of the blade, which points left across the joint
	var up := Vector3(0.05, 0.17, 0.10)
	var rot := Vector3.ZERO
	var pos := up
	if _t < GRAB:
		pos = up + Vector3(0.10, -0.10, 0.12) * (1.0 - smoothstep(0.3, GRAB, _t))
	elif _t < PLUNGE:          # back, and down
		var w := smoothstep(GRAB, PLUNGE - 0.12, _t)
		var d := smoothstep(PLUNGE - 0.12, PLUNGE, _t)
		pos = (up + Vector3(0.02, 0.05, 0.04) * w).lerp(Vector3(0.0, r * 0.7, 0.0), d)
		rot += Vector3(0.25, 0, -0.35) * w * (1.0 - d)
	elif _t < TEAR:            # to and fro along the blade, deeper all the time
		var p := clampf((_t - SAW) / (TEAR - SAW), 0.0, 1.0)
		var s := sin(_saw_phase()) * smoothstep(SAW - 0.1, SAW + 0.2, _t)
		pos = Vector3(0.075 * s, lerpf(r * 0.7, -r * 0.6, p) + 0.008 * absf(s), 0.012 * s)
		rot += Vector3(0.06 * s, 0.05 * s, 0.10 * sin(_t * 3.1) + 0.16 * p)
	else:                      # out, and down to your side, with a flick to shake the blood off
		var o := smoothstep(TEAR, TEAR + 0.35, _t)
		var f := smoothstep(SHOW + 0.35, SHOW + 0.5, _t) * (1.0 - smoothstep(SHOW + 0.5, SHOW + 0.8, _t))
		pos = Vector3(0.0, -r * 0.6, 0.0).lerp(Vector3(0.20, -0.02, 0.22), o) + Vector3(0.03, -0.05, 0) * f
		rot = Vector3(0.1, -0.35, -0.75) * o + Vector3(-0.35, 0, -0.3) * f
	var gone := smoothstep(AWAY - 0.1, DONE - 0.1, _t)
	pos += Vector3(0.25, -0.95, 0.20) * gone
	# the left hand, on the limb's end nearer to you
	var hold := Vector3(-0.055, 0.015, 0.085)
	if body.kind == "brute":
		hold = Vector3(-0.12, 0.03, 0.05)
	var lp := hold
	var lr := Vector3(-0.3, -0.2, 0.45)
	if _t < GRAB:
		lp = hold + Vector3(-0.35, -0.45, 0.35) * (1.0 - smoothstep(0.25, GRAB, _t))
	elif _t < TEAR:
		var p := clampf((_t - SAW) / (TEAR - SAW), 0.0, 1.0)
		var s := sin(_saw_phase() + 0.7) * smoothstep(SAW - 0.1, SAW + 0.2, _t)
		lp = hold + Vector3(0.008 * s, 0.012 * p + 0.004 * s, 0.02 * p)
		lr += Vector3(0.05 * s, 0.0, 0.10 * p)
	else:
		# a jerk, and up before your eyes, turned about
		var j := smoothstep(TEAR, TEAR + 0.12, _t)
		var u := smoothstep(TEAR + 0.1, SHOW + 0.45, _t)
		var seen := smoothstep(SHOW, AWAY, _t)
		lp = hold + Vector3(-0.01, 0.03, 0.05) * j
		lp = lp.lerp(Vector3(-0.075, 0.185, 0.12 if body.kind == "tushkano" else 0.30), u)
		lr += Vector3(0.1 * j + 0.10 * u, 0.15 * seen, 0.15 * u + 0.06 * sin(_t * 2.3))
	lp += Vector3(-0.25, -0.95, 0.20) * gone
	var tk: Transform3D = place.call(pos, Vector3.ZERO)
	tk.basis = e.basis * Basis.from_euler(rot) * BLADE
	var tl: Transform3D = place.call(lp, lr)
	# while your head comes up again, the hands go with it
	if gone > 0.0:
		var m: Transform3D = player.cam.global_transform * e.affine_inverse()
		tk = m * tk
		tl = m * tl
	player.gun.cut(tk, tl, smoothstep(0.25, 0.6, _t))
	# what is in it
	if piece.visible:
		var turn := Basis.from_euler(lr - Vector3(-0.3, -0.2, 0.45) + Vector3(0.5, 1.5, 0.0) * smoothstep(SHOW, AWAY, _t))
		var b: Basis = e.basis * turn * e.basis.inverse()
		if gone > 0.0:
			b = (player.cam.global_transform * e.affine_inverse()).basis * b
		# held by the end that was nearer to you: so the joint is away from the palm
		var grip: Vector3 = (e.basis * (-hold * 0.85)) if body.kind != "brute" else e.basis * Vector3(0.05, 0.02, -0.05)
		var beat := 1.0
		if body.kind == "brute":        # it hasn't understood yet
			var q := fposmod(_t * 1.35, 1.0)
			beat = 1.0 + 0.07 * (exp(-pow((q - 0.1) * 14.0, 2.0)) + 0.6 * exp(-pow((q - 0.32) * 14.0, 2.0))) * (1.0 - 0.5 * smoothstep(SHOW, DONE, _t))
		piece.global_transform = Transform3D(b.scaled(Vector3.ONE * beat), tl.origin + b * grip)
		_drip -= get_process_delta_time()
		if _drip <= 0.0 and gone < 0.3:
			_drip = randf_range(0.10, 0.28)
			Fx.now.burst("drop", piece.global_position, Vector3.DOWN)

## Over, or broken off.
func end() -> void:
	if is_instance_valid(player):
		player.gun.end_cut()
	RenderingServer.global_shader_parameter_set("zone_clear", Vector4(0, -1000, 0, 0))
	if is_instance_valid(body):
		body.body.position = _rest
	queue_free()
