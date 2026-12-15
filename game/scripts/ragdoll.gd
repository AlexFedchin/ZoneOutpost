class_name Ragdoll
extends Node3D
## A dead mutant as a body with weight: a dozen solid parts joined like bones,
## thrown by the shot that killed it, falling the way it was moving. Once it
## lies still it turns back into a plain pose and costs nothing more; nothing
## can move it after that.
##
## Works on a Person or a Beast through their joints: every joint rides on one
## part, and each frame the parts are written back as the rig's pose.

signal settled

# what each part is made of, per build: [the joints that ride on it, its parent, share of the weight]
const MAN := {
	"pelvis": [["hips"], "", 0.15],
	"spine": [["spine"], "pelvis", 0.14],
	"chest": [["chest"], "spine", 0.20],
	"head": [["neck", "head"], "chest", 0.08],
	"arm%": [["arm%"], "chest", 0.03],
	"fore%": [["fore%", "hand%", "paw%"], "arm%", 0.025],
	"thigh%": [["thigh%"], "pelvis", 0.10],
	"shin%": [["shin%", "foot%", "toe%", "hock%"], "thigh%", 0.06],
}
const BEAST := {
	"pelvis": [["hips"], "", 0.24],
	"tail1": [["tail1"], "pelvis", 0.02],
	"tail2": [["tail2", "tail3"], "tail1", 0.015],
	"chest": [["spine", "chest"], "pelvis", 0.32],
	"head": [["neck", "head"], "chest", 0.12],
	"arm%": [["arm%"], "chest", 0.04],
	"fore%": [["fore%", "hand%", "paw%"], "arm%", 0.025],
	"thigh%": [["thigh%"], "pelvis", 0.05],
	"shin%": [["shin%", "hock%", "foot%"], "thigh%", 0.025],
}
# how far each joint gives, in degrees: [bent back, bent forward (towards `bend`), to the side, twisted].
# `bend` is the way it folds, in the rig's space (-Z is forward, +Y up).
const MAN_JOINTS := {
	"spine": [[-20, 40, 18, 15], Vector3.FORWARD],
	"chest": [[-15, 30, 15, 15], Vector3.FORWARD],
	"head": [[-45, 55, 35, 45], Vector3.FORWARD],
	"arm%": [[-60, 90, 75, 40], Vector3.DOWN],         # measured from level: see _arm_lift
	"fore%": [[-4, 140, 4, 50], Vector3.FORWARD],      # the elbow
	"thigh%": [[-25, 105, 35, 25], Vector3.FORWARD],
	"shin%": [[-3, 140, 3, 8], Vector3.BACK],          # the knee
}
const BEAST_JOINTS := {
	"tail1": [[-60, 60, 60, 20], Vector3.UP],
	"tail2": [[-75, 75, 75, 20], Vector3.UP],
	"chest": [[-25, 25, 25, 15], Vector3.UP],
	"head": [[-55, 45, 45, 30], Vector3.UP],
	"arm%": [[-55, 65, 20, 12], Vector3.FORWARD],
	"fore%": [[-6, 120, 5, 10], Vector3.FORWARD],      # the elbow folds the paw forward
	"thigh%": [[-45, 75, 22, 12], Vector3.FORWARD],
	"shin%": [[-6, 110, 5, 10], Vector3.BACK],         # the knee
}
const MASS := {"dog": 35.0, "tushkano": 9.0, "snork": 65.0, "husk": 75.0, "brute": 240.0, "bloodsucker": 120.0}
const BULK := {"brute": 1.45, "bloodsucker": 1.1, "husk": 0.95, "snork": 0.9, "tushkano": 1.25}
const MAX_DV := 4.0              # m/s: the most a shot can throw the whole body
const GRAVITY := 1.35            # dead weight drops hard

var rig: Node3D
var kind := ""
var parts := {}                  # name -> RigidBody3D
var _riders := {}                # part -> joints on it
var _of := {}                    # joint -> part
var _mid := {}                   # part -> its middle at rest, rig space
var _bones := {}                 # part -> capsules [a, b, r] in its own space, for finding what a shot hit
var _rot := Basis()              # the rig's turn, without its scale
var _t := 0.0
var _still := 0.0
var _landed := false
var _floor := -INF               # how low anything may fall (a safety net)
var done := false
var _joints := []                # [joint, its drag, a leg's]

## Make the body fall from the pose it is in. `at`, `dir`, `shove`: where the
## killing shot hit, which way it flew and its push in newton-seconds.
static func drop(r: Node3D, k: String, moving: Vector3, at: Vector3, dir: Vector3, shove: float, floor_y := -INF) -> Ragdoll:
	var d := Ragdoll.new()
	d.rig = r
	d.kind = k
	d._floor = floor_y
	d.top_level = true
	r.get_parent().add_child(d)
	d._build()
	d._launch(moving, at, dir, shove)
	return d

func _pose() -> Dictionary:
	return rig._x if rig is Person else rig._out

func _build() -> void:
	var g := rig.global_transform
	_rot = g.basis.orthonormalized()
	var sc := g.basis.get_scale().x
	var rest: Dictionary = rig._rest
	var man: bool = rig is Person or Beast.KINDS[kind].has("upright")
	var plan: Dictionary = MAN if man else BEAST
	var limits: Dictionary = MAN_JOINTS if man else BEAST_JOINTS
	var pose := _pose()
	var total: float = MASS.get(kind, 70.0)
	var bulk: float = BULK.get(kind, 1.0)
	# metres per metre of a 1.8 m man, or of a 1 m long dog
	var k: float
	if man:
		k = ((rest["head"] as Vector3).y - minf(_low(rest, "L"), _low(rest, "R")) + 0.12) / 1.62 * bulk
	else:
		k = (rest["head"] as Vector3).distance_to(rest["hips"]) / 1.0 * bulk
	# every joint finds its part
	var names := []
	for p in plan:
		for s in (["L", "R"] if "%" in p else [""]):
			var n: String = (p as String).replace("%", s)
			var on := []
			for j in plan[p][0]:
				var jj: String = (j as String).replace("%", s)
				if rest.has(jj):
					on.append(jj)
					_of[jj] = n
			if on.is_empty():
				continue
			_riders[n] = on
			names.append([n, p, s])
	for j in pose:
		if not _of.has(j):
			_of[j] = _guess(j)
	# the parts, laid out as the rig stands at rest (the joints learn their straight from that)
	for e in names:
		var n: String = e[0]
		var caps := _caps(n, rest, man, k)
		var c := Vector3.ZERO
		for cp in caps:
			c += (cp[0] + cp[1]) * 0.5
		c /= caps.size()
		_mid[n] = c
		var b := RigidBody3D.new()
		b.name = n
		b.mass = maxf(0.4, total * float(plan[e[1]][2]))
		b.collision_layer = 0
		b.collision_mask = Game.LAYER_WORLD
		b.gravity_scale = GRAVITY
		b.linear_damp = 0.15
		b.angular_damp = 1.6
		b.continuous_cd = true
		b.can_sleep = true
		var pm := PhysicsMaterial.new()
		pm.friction = 0.95
		pm.bounce = 0.0
		pm.rough = true
		b.physics_material_override = pm
		var mine := []
		for cp in caps:
			var a: Vector3 = (cp[0] - c) * sc
			var z: Vector3 = (cp[1] - c) * sc
			var r: float = cp[2] * sc
			mine.append([a, z, r])
			var cs := CollisionShape3D.new()
			if a.distance_to(z) < 0.02:
				var sp := SphereShape3D.new()
				sp.radius = r
				cs.shape = sp
				cs.position = (a + z) * 0.5
			else:
				var cap := CapsuleShape3D.new()
				cap.radius = r
				cap.height = a.distance_to(z) + 2.0 * r
				cs.shape = cap
				cs.transform = Transform3D(Person._arc(Vector3.UP, z - a), (a + z) * 0.5)
			b.add_child(cs)
		_bones[n] = mine
		add_child(b)
		b.global_transform = Transform3D(_rot, g * c)
		parts[n] = b
	# the joints, at rest
	for e in names:
		var n: String = e[0]
		var parent: String = (plan[e[1]][1] as String).replace("%", e[2])
		if parent == "" or not parts.has(parent):
			continue
		var lim: Array = limits.get(e[1], [[-20, 20, 20, 20], Vector3.FORWARD])
		var anchor: Vector3 = rest[_riders[n][0]]
		var tip := _tip(n, rest)
		var d := (tip - anchor).normalized()
		var bend: Vector3 = lim[1]
		var a: Array = (lim[0] as Array).duplicate()
		if e[1] == "arm%" and man:
			a = _arm_lift(a, d)
		if absf(d.dot(bend)) > 0.97:
			bend = Vector3.BACK if absf(d.dot(Vector3.BACK)) < 0.9 else Vector3.UP
		var zx := d.cross(bend).normalized()
		var jb := Basis(d, zx.cross(d), zx)          # X along the bone, Z the hinge, +Y the way it folds
		var jt := Generic6DOFJoint3D.new()
		add_child(jt)
		jt.global_transform = Transform3D(_rot * jb, g * anchor)
		# Jolt counts these angles the other way round
		_limit(jt, "z", -float(a[1]), -float(a[0]))
		_limit(jt, "y", -float(a[2]), float(a[2]))
		_limit(jt, "x", -float(a[3]), float(a[3]))
		# a dead joint still drags a little, so it doesn't flop like rubber
		var drag: float = parts[n].mass * 9.8 * 0.04 * k
		for ax in ["x", "y", "z"]:
			jt.set("angular_motor_%s/enabled" % ax, true)
			jt.set("angular_motor_%s/target_velocity" % ax, 0.0)
		# the legs carry the whole body for that moment
		_joints.append([jt, drag, total * 9.8 * 0.1 * k if e[1] in ["thigh%", "shin%"] else drag])
		_stiff(0.0)
		jt.node_a = jt.get_path_to(parts[parent])
		jt.node_b = jt.get_path_to(parts[n])
	# now into the pose it died in
	for n in parts:
		var p: Transform3D = pose[_riders[n][0]]
		parts[n].global_transform = Transform3D(_rot * p.basis, g * (p * (_mid[n] as Vector3)))
	var torso: RigidBody3D = parts.get("chest", parts["pelvis"])
	torso.contact_monitor = true
	torso.max_contacts_reported = 2
	torso.body_entered.connect(_thud)
	rig.set_process(false)

## The legs lock for a moment as it dies, so it topples rather than sinks
## onto its knees; then everything goes slack.
func _stiff(t: float) -> void:
	var lock := 1.0 - smoothstep(0.3, 0.85, t)
	for e in _joints:
		var f: float = lerpf(e[1], e[2], lock)
		for ax in ["x", "y", "z"]:
			e[0].set("angular_motor_%s/force_limit" % ax, f)

func _limit(jt: Generic6DOFJoint3D, ax: String, lo: float, hi: float) -> void:
	jt.set("angular_limit_%s/enabled" % ax, true)
	jt.set("angular_limit_%s/lower_angle" % ax, deg_to_rad(lo))
	jt.set("angular_limit_%s/upper_angle" % ax, deg_to_rad(hi))

## A shoulder: its limits are from the arm held level; the model's rest pose may hold it lower.
func _arm_lift(a: Array, d: Vector3) -> Array:
	var down := rad_to_deg(asin(clampf(-d.y, -1.0, 1.0)))
	return [a[0] - down, a[1] - down, a[2], a[3]]

func _low(rest: Dictionary, s: String) -> float:
	for j in ["toe", "foot", "hock"]:
		if rest.has(j + s):
			return (rest[j + s] as Vector3).y
	return 0.0

## A joint no part claims rides with the nearest one that has its kind of name.
func _guess(j: String) -> String:
	var s := "L" if j.ends_with("L") else ("R" if j.ends_with("R") else "")
	for pair in [["tail", "tail1"], ["tail", "pelvis"], ["neck", "head"], ["head", "head"], ["hand", "fore"], ["paw", "fore"], ["toe", "shin"], ["foot", "shin"], ["hock", "shin"], ["chest", "chest"], ["spine", "spine"]]:
		if j.begins_with(pair[0]):
			var n: String = pair[1] + (s if pair[1] in ["fore", "shin"] else "")
			if parts.has(n) or _riders.has(n):
				return n
	return "chest" if _riders.has("chest") else "pelvis"

## Where a limb part ends, at rest.
func _tip(n: String, rest: Dictionary) -> Vector3:
	var s := n.right(1) if n.ends_with("L") or n.ends_with("R") else ""
	var base := n.trim_suffix(s)
	var want: Array = {"tail1": ["tail2"], "tail2": ["tail3"], "pelvis": ["spine", "chest"], "spine": ["chest"], "chest": ["neck", "head"], "head": ["head"], "arm": ["fore" + s], "fore": ["hand" + s, "paw" + s],
		"thigh": ["shin" + s], "shin": ["hock" + s, "foot" + s]}.get(base, [])
	var a: Vector3 = rest[_riders[n][0]]
	for w in want:
		if rest.has(w) and (rest[w] as Vector3).distance_to(a) > 0.02:
			return rest[w]
	if base == "head":
		return a + Vector3.UP * 0.2
	return a + Vector3.DOWN * 0.2

func _p(rest: Dictionary, j: String, fallback: Vector3) -> Vector3:
	return rest[j] if rest.has(j) else fallback

## The solid shapes of a part: capsules [from, to, radius], rig space at rest.
func _caps(n: String, rest: Dictionary, man: bool, k: float) -> Array:
	var s := n.right(1) if n.ends_with("L") or n.ends_with("R") else ""
	var base := n.trim_suffix(s)
	var a: Vector3 = rest[_riders[n][0]]
	var tip := _tip(n, rest)
	var along := (tip - a).normalized()
	if man:
		match base:
			"pelvis":
				var l: Vector3 = rest["thighL"]
				var r: Vector3 = rest["thighR"]
				return [[l.lerp(r, 0.2) + Vector3.UP * 0.05 * k, l.lerp(r, 0.8) + Vector3.UP * 0.05 * k, 0.11 * k]]
			"spine":
				return [[a, tip, 0.115 * k]]
			"chest":
				var sl: Vector3 = _p(rest, "armL", a + Vector3.LEFT * 0.18 * k)
				var sr: Vector3 = _p(rest, "armR", a + Vector3.RIGHT * 0.18 * k)
				var mid: Vector3 = (sl + sr) * 0.5
				var lo := Vector3.DOWN * 0.1 * k
				return [[mid.lerp(sl, 0.55) + lo, mid.lerp(sr, 0.55) + lo, 0.125 * k]]
			"head":
				var h: Vector3 = rest["head"]
				var neck: Vector3 = _p(rest, "neck", h + Vector3.DOWN * 0.08 * k)
				return [[h + Vector3.UP * 0.09 * k, h + Vector3.UP * 0.09 * k, 0.1 * k], [neck, h, 0.055 * k]]
			"arm":
				return [[a, tip, 0.05 * k]]
			"fore":
				return [[a, tip + along * 0.09 * k, 0.042 * k]]
			"thigh":
				return [[a, tip, 0.07 * k]]
			"shin":
				var foot := tip
				var toe: Vector3 = _p(rest, "toe" + s, _p(rest, "foot" + s, foot) if rest.has("hock" + s) else foot + Vector3.FORWARD * 0.13 * k)
				if toe.distance_to(foot) < 0.03 * k:
					toe = foot + Vector3.FORWARD * 0.13 * k
				return [[a, foot, 0.05 * k], [foot, toe + Vector3.UP * 0.02 * k, 0.04 * k]]
	else:
		match base:
			"pelvis":
				return [[a - along * 0.06 * k, tip, 0.12 * k]]
			"chest":
				var neck: Vector3 = _p(rest, "neck", a + Vector3.FORWARD * 0.45 * k)
				return [[a, neck.lerp(a, 0.1), 0.135 * k]]
			"head":
				var h: Vector3 = rest["head"]
				var neck: Vector3 = _p(rest, "neck", h + Vector3.BACK * 0.15 * k)
				var snout := (h - neck).normalized()
				return [[neck, h + snout * 0.16 * k, 0.075 * k]]
			"tail1":
				return [[a, tip, 0.03 * k]]
			"tail2":
				var end: Vector3 = _p(rest, "tail3", tip)
				return [[a, end, 0.025 * k], [end, end + (end - a).normalized() * maxf(0.12 * k, end.distance_to(a)), 0.018 * k]]
			"arm":
				return [[a, tip, 0.05 * k]]
			"fore":
				var paw: Vector3 = _p(rest, "paw" + s, tip + Vector3.DOWN * 0.05 * k)
				return [[a, tip, 0.035 * k], [tip, paw, 0.03 * k]]
			"thigh":
				return [[a, tip, 0.065 * k]]
			"shin":
				var foot: Vector3 = _p(rest, "foot" + s, tip + Vector3.DOWN * 0.1 * k)
				return [[a, tip, 0.04 * k], [tip, foot, 0.032 * k]]
	return [[a, tip, 0.05 * k]]

## Moving as it was, then the shot's push: part of it where the shot hit, the rest through the trunk.
func _launch(moving: Vector3, at: Vector3, dir: Vector3, shove: float) -> void:
	var total := 0.0
	for n in parts:
		total += parts[n].mass
		parts[n].linear_velocity = moving
	# nobody dies balanced: the trunk tips over, with the shot or the way it was going
	var way := Vector3(dir.x, 0, dir.z).normalized() * minf(1.0, shove / (total * 0.6)) + Vector3(moving.x, 0, moving.z) * 0.3
	way = (way + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 0.6).normalized()
	for n in ["chest", "head"]:
		if parts.has(n):
			parts[n].apply_central_impulse(way * parts[n].mass * randf_range(0.9, 1.4))
	if dir.length() < 0.01 or shove <= 0.0:
		return
	dir = dir.normalized()
	shove = minf(shove, total * MAX_DV)
	var hit := _nearest(at) if at != Vector3.INF else ("chest" if parts.has("chest") else "pelvis")
	var hb: RigidBody3D = parts[hit]
	var here := minf(shove * 0.45, hb.mass * 7.0)          # a limb can't take all of a shotgun
	var push := dir * here
	hb.apply_impulse(push, (at if at != Vector3.INF else hb.global_position) - hb.global_position)
	var rest := shove - here
	var trunk := 0.0
	for n in ["pelvis", "spine", "chest"]:
		if parts.has(n):
			trunk += parts[n].mass
	for n in ["pelvis", "spine", "chest"]:
		if parts.has(n):
			parts[n].apply_central_impulse(dir * rest * parts[n].mass / trunk)

func _nearest(at: Vector3) -> String:
	var best := "pelvis"
	var bd := INF
	for n in parts:
		var t: Transform3D = parts[n].global_transform
		for c in _bones[n]:
			var d := at.distance_to(Geometry3D.get_closest_point_to_segment(at, t * (c[0] as Vector3), t * (c[1] as Vector3))) - float(c[2])
			if d < bd:
				bd = d
				best = n
	return best

func _thud(_b: Node) -> void:
	if _landed:
		return
	var torso: RigidBody3D = parts.get("chest", parts["pelvis"])
	if torso.linear_velocity.length() < 0.6 and _t > 0.15:
		return
	_landed = true
	var big := torso.mass > 150.0
	Sfx.at("bodyfall", torso.global_position, -12.0 if kind == "tushkano" else (2.0 if big else 0.0), 6.0, 0.1, 0.8 if big else 1.0)

func _physics_process(delta: float) -> void:
	if done:
		return
	_t += delta
	var fast := 0.0
	for n in parts:
		var b: RigidBody3D = parts[n]
		fast = maxf(fast, b.linear_velocity.length() + b.angular_velocity.length() * 0.25)
		if b.global_position.y < _floor - 1.0 or not b.global_position.is_finite():
			_t = 99.0          # fell through something: stop as it is
	_still = _still + delta if fast < 0.12 else 0.0
	if _t < 0.9:
		_stiff(_t)
	_write()
	if (_t > 0.8 and _still > 0.35) or _t > 7.0:
		_stop()

## The parts, as the rig's pose.
func _write() -> void:
	var g := rig.global_transform
	var gi := g.affine_inverse()
	var inv := g.basis.orthonormalized().inverse()
	var pose := _pose()
	var of := {}
	for n in parts:
		var w: Transform3D = parts[n].global_transform
		var b := (inv * w.basis).orthonormalized()
		of[n] = Transform3D(b, gi * w.origin - b * (_mid[n] as Vector3))
	for j in pose:
		pose[j] = of[_of[j]]
	rig._write()

## Lies still now: keep the pose, drop the physics. Whoever listens to
## `settled` may move the rig meanwhile (to where the body lies).
func _stop() -> void:
	done = true
	for n in parts:
		parts[n].freeze = true
	settled.emit()
	_write()
	queue_free()

## Where the trunk lies and which way it points, for the body left behind.
func lying() -> Transform3D:
	var p: Vector3 = parts["pelvis"].global_position
	var top: Vector3 = parts.get("chest", parts.get("head", parts["pelvis"])).global_position
	var fwd := (top - p)
	fwd.y = 0.0
	if fwd.length() < 0.05:
		fwd = -parts["pelvis"].global_basis.z
		fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 3.0, Game.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		p.y = hit.position.y
	return Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), p)

## What it covers, lying, seen from `space` (a world transform).
func extent(space: Transform3D) -> AABB:
	var inv := space.affine_inverse()
	var box := AABB(inv * parts["pelvis"].global_position, Vector3.ZERO)
	for n in parts:
		box = box.expand(inv * parts[n].global_position)
	return box.grow(0.2)

## Every part, for the save: the pose as numbers.
static func pack(r: Node3D) -> Dictionary:
	var pose: Dictionary = r._x if r is Person else r._out
	var o := {}
	for j in pose:
		var t: Transform3D = pose[j]
		var q := t.basis.get_rotation_quaternion()
		o[j] = [snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001), snappedf(q.w, 0.0001),
			snappedf(t.origin.x, 0.001), snappedf(t.origin.y, 0.001), snappedf(t.origin.z, 0.001)]
	return o

static func unpack(r: Node3D, o: Dictionary) -> void:
	var pose: Dictionary = r._x if r is Person else r._out
	for j in o:
		var v: Array = o[j]
		pose[j] = Transform3D(Basis(Quaternion(v[0], v[1], v[2], v[3]).normalized()), Vector3(v[4], v[5], v[6]))
	r._write()
