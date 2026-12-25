class_name Person
extends Node3D
## A stalker's body: any of the rigged models. It moves with recorded clips
## (Motion), or with poses worked out in code for things the clips don't have,
## like sitting with a guitar; either one melts into the other. All poses are
## written for a 1.8 m person who stands on the origin and faces -Z, so every
## model can use every pose, whatever its skeleton looks like.

const MODELS := {
	"viktor": ["res://assets/m/viktor.glb", "cc", 1.80],
	"gray": ["res://assets/m/gray.glb", "cc", 1.84],
	"lukyanych": ["res://assets/m/lukyanych.glb", "cc", 1.74],
	"vera": ["res://assets/m/vera.glb", "cc", 1.70],
	"ozk": ["res://assets/m/ozk.glb", "ozk", 1.76],
	"degtyarov": ["res://assets/m/degtyarov.glb", "xr", 1.82],
	"sttrader": ["res://assets/m/sttrader.glb", "xr", 1.74],
	"csky": ["res://assets/m/csky.glb", "xr", 1.80],
	"stsuit": ["res://assets/m/stsuit.glb", "xr", 1.88],
	"ecolog": ["res://assets/m/ecolog.glb", "xr", 1.74],
	"lesnik": ["res://assets/m/lesnik.glb", "xr", 1.80],
	"bandit": ["res://assets/m/bandit.glb", "xr", 1.80],
	"shram": ["res://assets/m/shram.glb", "xr", 1.80],
	"zarya": ["res://assets/m/zarya.glb", "xr", 1.81],
	"mercst": ["res://assets/m/mercst.glb", "xr", 1.82],
	"dolg": ["res://assets/m/dolg.glb", "xr", 1.84],
	"freedom": ["res://assets/m/freedom.glb", "xr", 1.82],
	"soldier": ["res://assets/m/soldier.glb", "xr", 1.82],
	"exo": ["res://assets/m/exo.glb", "xr", 1.92],
	"seva": ["res://assets/m/seva.glb", "xr", 1.82],
	"merc_hood": ["res://assets/m/merc_hood.glb", "xr", 1.82],
	"stzombie": ["res://assets/m/stzombie.glb", "xr", 1.82],
	"brute": ["res://assets/m/brute.glb", "brute", 1.45],
	"bloodsucker": ["res://assets/m/bloodsucker.glb", "xr", 2.0],
	"merc": ["res://assets/models/stalker_clean.glb", "def", 1.82],
}
# our joints: hips spine chest neck head, then arm fore hand thigh shin foot toe per side (% = L/R)
const RIGS := {
	"cc": ["Hip", "Waist", "Spine02", "NeckTwist01", "Head", "%_Upperarm", "%_Forearm", "%_Hand", "%_Thigh", "%_Calf", "%_Foot", "%_ToeBase"],
	"def": ["DEF-spine", "DEF-spine.001", "DEF-spine.003", "DEF-spine.004", "DEF-spine.006", "DEF-upper_arm.%", "DEF-forearm.%", "DEF-hand.%", "DEF-thigh.%", "DEF-shin.%", "DEF-foot.%", "DEF-toe.%"],
	# the bones of S.T.A.L.K.E.R. models ($ = l/r)
	"xr": ["bip01_pelvis", "bip01_spine", "bip01_spine2|bip01_spine1", "bip01_neck", "bip01_head", "bip01_$_upperarm", "bip01_$_forearm", "bip01_$_hand", "bip01_$_thigh", "bip01_$_calf", "bip01_$_foot", "bip01_$_toe0|bip01_$_toe1"],
	"brute": ["Pelvis", "Spine1", "Spine3", "Neck1", "Head", "Arm1.%", "Arm2.%", "Hand.%", "Leg1.%", "Leg2.%", "Leg3.%", "Foot1.%"],
	"ozk": ["spine1", "spine2", "spine3", "neck", "head", "arm2.%", "arm3.%", "wrist.%", "leg1.%", "leg2.%", "leg3.%", "leg4.%"],
}
const HOLDING := ["stand", "aim", "guard", "wary", "flee", "advance"]      # poses with the rifle in both hands; in others it hangs on the back
const ANKLE := 0.10
const ORDER := ["hips", "spine", "chest", "neck", "head", "armL", "armR", "foreL", "foreR", "handL", "handR", "thighL", "thighR", "shinL", "shinR", "footL", "footR", "toeL", "toeR"]
const UPPER := ["spine", "chest", "neck", "head", "armL", "armR", "foreL", "foreR", "handL", "handR"]
# which way each joint points: from where to where
const AIMS := {"armL": ["armL", "foreL"], "armR": ["armR", "foreR"], "foreL": ["foreL", "handL"], "foreR": ["foreR", "handR"], "handL": ["foreL", "handL"], "handR": ["foreR", "handR"],
	"thighL": ["thighL", "shinL"], "thighR": ["thighR", "shinR"], "shinL": ["shinL", "footL"], "shinR": ["shinR", "footR"],
	"footL": ["footL", "toeL", "flat"], "footR": ["footR", "toeR", "flat"], "toeL": ["footL", "toeL", "flat"], "toeR": ["footR", "toeR", "flat"]}
# recorded movement for a pose: what to do standing still, and the walks to mix,
# slow to fast. Poses that aren't here are worked out by hand below.
const CLIPS := {
	"stand+": [["idle-subtle", "idle-a", "idle-listening"], ["walk-relaxed", "rifle-run"]],      # + with a rifle
	"stand": [["idle-subtle", "idle-a"], ["walk-relaxed", "jog", "sprint"]],
	"aim": ["rifle-idle", ["rifle-walk", "rifle-run"]],
	"guard": [["idle-foldarms", "idle-a", "idle-foldarms", "idle-listening"], ["walk-relaxed", "jog"]],
	"sneak": ["crouch-idle", ["crouch-walk"]],                    # your own legs, crouching (player.gd)
	"counter": ["idle-rail", []],
	"shamble": ["zombie-idle-2", ["zombie-walk", "zombie-run"]],
	"brute": ["idle-hurt", ["walk-large", "zombie-run"]],
	"stalk": ["zombie-idle-2", ["walk-cautious", "jog", "sprint"]],      # the bloodsucker
	"dead": ["idle-subtle", []],
	# the camp's day jobs (npc.gd): on the ground with the rifle across the knees, a rag along it
	"clean": ["sit-ground-idle", []],
	"repair": ["fixing-kneeling", []],             # down on one knee, hands at work
	"kneel": ["kneel", []],                        # going through a crate
	"hammer": ["hammering", []],                   # nailing up a barricade
	"pick": ["pickup-table", []],                  # lifting things off a crate
	"use": ["interact", []],                       # working a valve, a switch, the radio
	"pushup": ["pushup", []],                      # keeping fit by the tents
	"crouch": ["crouch-idle", []],                 # a breather, squatting
	"chop": ["chop-wood", []],                     # at the woodpile
	"rest": ["sit-ground-idle", []],               # sitting by the fire, eating now and then
	"chat": [["idle-talking", "idle-listening", "idle-talking", "idle-subtle"], []],
	"lean": ["idle-rail", []],                     # elbows on the radio table
	"watch": [["idle-listening", "idle-foldarms", "idle-subtle"], []],      # looking out over the fence
	# the opening film (intro.gd): Mixamo walks (dev/anim/clips.txt, "mx:")
	"wary": [["idle-listening", "idle-subtle"], ["mx:rifle_walk", "mx:rifle_run"]],      # rifle across the chest, walking carefully
	"flee": [["idle-subtle"], ["mx:rifle_walk", "mx:rifle_run"]],                         # running for it
	"easy": [["idle-subtle", "idle-a"], ["walk-relaxed", "jog"]],                         # unarmed, standing loose
	"advance": ["rifle-idle", ["mx:fire_walk", "mx:rifle_walk"]],                         # walking forward, firing from the shoulder
}
# recorded gestures for the poses worked out by hand
const GESTURES := {"sit": ["sitting-talking", "head-nod", "reject"], "drink": ["head-nod", "yes"], "guitar": ["head-nod"], "recline": ["yes", "head-nod"], "warm": ["idle-talking", "head-nod", "clapping"], "hands": ["head-nod"]}

var kind := ""
var pose := "stand"
const EASY_ARM := -0.32
const EASY_FORE := 0.1
const EASY_LEG := -0.06
var look_reach := 1.15        # how far round (radians) the head and back turn to look (the film: over the shoulder)
var legs_only := false       # your own body, seen from inside the head
var headless := false        # all of you but the head (the opening film looks out of it)
var armed := true            # carries a rifle
var walk := 0.0              # metres per second
var look := Vector3.INF      # world point to look at, or INF
var phase := randf() * 20.0
var heading := 0.0           # which way it walks, seen from where it faces (0 forward, + left)
var aim_pitch := 0.0         # how far up it aims
var talking := false
var death := ""              # the clip to die with
var held: Node3D             # what the right hand holds (bottle, stick…)
var lap: Node3D              # a guitar across the lap
var skel: Skeleton3D
var gun: Node3D
var _id := {}                # joint -> bone
var _rest := {}              # joint -> rest position, our space
var _to := Transform3D()     # skeleton space -> our space
var _back := Transform3D()
var _x := {}                 # joint -> rigid move from rest to pose
var _g := {}
var _t := 0.0
var _head_yaw := 0.0
var _head_pitch := 0.0
var _blend := {}             # smoothed hands and feet
var _skip := randi() % 3
var _owed := 0.0
var _dead := false
var _grip := -1.0            # 1: the rifle is in the hands, 0: slung across the back
var _run := 0.0              # how far it is held as when running
var _aim := 0.0              # as when shooting
var _mag := 0.0              # as when reloading
var _down := 0.0             # 1: the rifle laid on the ground beside them (kneeling at a job)
var _hands := {}             # side -> how the hand lies at rest (Basis: across the knuckles, palm, fingers)
var grip_error := 0.0        # how far a hand is from its place on the rifle
var _kick := 0.0             # recoil
var _turn_rate := 0.0
var _tire := 0.0             # until it stands some other way
var _way := 0
var _yaw := INF
var _fidget := randf_range(2.0, 9.0)
var _now: Array[Quaternion] = []
var _now_t := -1.0
var _fret := 0.0             # where the left hand is on the guitar's neck
var _hd := 0.0               # heading, smoothed
var motion: Motion
var _dropped: Node3D         # the rifle it let go of when it fell
var test_clip := ""          # dev/anim.gd: play just this
var touch := Vector3.INF     # (the film) a world point one hand reaches for and rests on, over whatever the body does
var touch_side := "R"
var _touch := 0.0
var _touch_at := Vector3.ZERO

static func make(k: String, p := "stand", with_gun := true) -> Person:
	var n := Person.new()
	n.kind = k
	n.pose = p
	n.armed = with_gun
	return n

func _ready() -> void:
	var spec: Array = MODELS[kind]
	var root: Node3D = (load(spec[0]) as PackedScene).instantiate()
	for a in root.find_children("*", "AnimationPlayer", true, false):
		a.get_parent().remove_child(a)
		a.free()
	# mesh names that end in "_col" make Godot's importer add a solid body
	for a in root.find_children("*", "CollisionObject3D", true, false):
		a.get_parent().remove_child(a)
		a.free()
	skel = root.find_children("*", "Skeleton3D", true, false)[0]
	skel.reset_bone_poses()
	var names := {}
	var rx := RegEx.create_from_string("_0*\\d+$")
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		if n.ends_with("scaleCompensation"):
			continue
		n = rx.sub(n.replace("Default_", "").replace("CC_Base_", ""), "")
		if not names.has(n):
			names[n] = i
	var keys := ["hips", "spine", "chest", "neck", "head", "arm%", "fore%", "hand%", "thigh%", "shin%", "foot%", "toe%"]
	for i in keys.size():
		for s in ["L", "R"]:
			var want := ""
			for alt in (RIGS[spec[1]][i] as String).split("|"):
				want = alt.replace("%", s).replace("$", s.to_lower()).replace("&", "left" if s == "L" else "right")
				if names.has(want):
					break
			if names.has(want):
				_id[(keys[i] as String).replace("%", s)] = names[want]
			else:
				push_warning("%s: no bone %s" % [kind, want])
	# which way is up and forward in this skeleton?
	var r := {}
	for j in _id:
		r[j] = skel.get_bone_global_rest(_id[j]).origin
	var feet: Vector3 = (r["footL"] + r["footR"]) * 0.5
	var up: Vector3 = r["head"] - feet
	var ax := up.abs().max_axis_index()
	var u := Vector3.ZERO
	u[ax] = signf(up[ax])
	var rt: Vector3 = (r["armR"] + r["thighR"] - r["armL"] - r["thighL"])
	rt = (rt - u * rt.dot(u)).normalized()
	var b := Basis(rt, u, rt.cross(u)).transposed()     # rows are our axes
	var s: float = (float(spec[2]) - 0.17 - ANKLE) / (r["head"] - feet).dot(u)
	_to.basis = b.scaled(Vector3.ONE * s)
	_to.origin = Vector3(0, ANKLE, 0) - _to.basis * (feet + (r["hips"] - feet).slide(u))
	_back = _to.affine_inverse()
	for j in r:
		_rest[j] = _to * (r[j] as Vector3)
	add_child(root)
	var rel := root.global_transform.affine_inverse() * skel.global_transform
	root.transform = _to * rel.affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		(mi as MeshInstance3D).visibility_range_end = 220.0
		mi.layers = 4                  # render layer 3: decals (fx.gd) only paint layer 1
		if legs_only:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = 2
		for si in mi.mesh.get_surface_count():
			_dress(mi, si)
	_fingers()
	_measure_bulk(root)
	if armed:
		gun = Person.rifle()
		add_child(gun)
	motion = Motion.new()
	var leg := (_rest["thighL"] as Vector3).distance_to(_rest["shinL"]) + (_rest["shinL"] as Vector3).distance_to(_rest["footL"])
	motion.setup("human", _rest.duplicate(), AIMS, ANKLE + leg + (_rest["hips"] as Vector3).y - (_rest["thighL"] as Vector3).y)
	animate(0.0)

## How far the body sticks out in front, where the rifle is held: bulky suits and
## coats are deeper than the rest, and the rifle (with the hands on it) must clear them.
static var _bulks := {}
var bulk := 0.0

func _measure_bulk(root: Node3D) -> void:
	if _bulks.has(kind):
		bulk = _bulks[kind]
		return
	var mid: Vector3 = (_rest["armL"] + _rest["armR"]) * 0.5
	var front := INF
	var me := global_transform.affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = me * (mi as MeshInstance3D).global_transform
		var m: Mesh = mi.mesh
		if mi.skin != null:            # as the skeleton poses it, not as it lies in the file
			m = mi.bake_mesh_from_current_skeleton_pose()
			if m == null:              # nothing is drawn (headless): no measure
				continue
		for si in m.get_surface_count():
			var v: PackedVector3Array = m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size(), 3):
				var p := xf * v[i]
				if absf(p.x - mid.x) < 0.2 and p.y > mid.y - 0.48 and p.y < mid.y - 0.12:
					front = minf(front, p.z)
	bulk = 0.0 if front == INF else maxf(0.0, mid.z - front)
	_bulks[kind] = bulk

func _dress(mi: MeshInstance3D, si: int) -> void:
	var m := mi.mesh.surface_get_material(si) as BaseMaterial3D
	if m == null:
		return
	m = m.duplicate()
	m.roughness = maxf(m.roughness, 0.8)
	m.metallic = minf(m.metallic, 0.2)
	m.metallic_specular = 0.3
	m.emission_enabled = false
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if legs_only:                  # never the inside of the folded jacket
		m.cull_mode = BaseMaterial3D.CULL_BACK
	if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
		var n := (mi.name + m.resource_name).to_lower()
		if "cornea" in n or "tear" in n or "occl" in n:
			m.roughness = 0.1
		else:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	mi.set_surface_override_material(si, m)

## The AK the stalkers carry: barrel along -Z, grip at the origin. It is the
## rifle from the first-person model, taken off its skeleton.
static func rifle() -> Node3D:
	var n := Node3D.new()
	var src: Node3D = (load("res://assets/m/fpsak.glb") as PackedScene).instantiate()
	var k := 0.94 / 1.384
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		if mi.get_aabb().size.z > 1.0:
			var m := MeshInstance3D.new()
			m.mesh = mi.mesh
			m.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * k), Vector3(0, 0.02, -0.02))
			m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			n.add_child(m)
	src.free()
	return n

## Curl the fingers once, they follow the hand: round a rifle, or just relaxed.
## Also find out which way the hand lies.
func _fingers() -> void:
	for s in ["L", "R"]:
		if not _id.has("hand" + s):
			continue
		var wrist: Vector3 = _rest["hand" + s]
		var found := []            # [bone, is it a thumb]
		for i in skel.get_bone_count():
			var n := skel.get_bone_name(i).to_lower()
			if n.contains("scalecomp") or n.contains("_end") or n.contains("nub") or not _under(i, s):
				continue
			if n.contains("thumb") or n.contains("finger0") or n.contains("big"):
				found.append([i, true])
			elif n.contains("finger") or n.contains("pointer") or n.contains("middle") or n.contains("noname") or n.contains("little") or n.contains("f_index") or n.contains("f_ring") or n.contains("f_pinky"):
				found.append([i, false])
		var roots := []            # where each finger starts, index first
		var thumb := Vector3.INF
		for e in found:
			var up := skel.get_bone_parent(e[0])
			var first := true
			for o in found:
				var q := up
				while q >= 0:
					first = first and q != o[0]
					q = skel.get_bone_parent(q)
			var at: Vector3 = _to * skel.get_bone_global_rest(e[0]).origin
			if first and e[1] and thumb == Vector3.INF:
				thumb = at
			elif first and not e[1]:
				roots.append(at)
		var fwd: Vector3 = (wrist - _rest["fore" + s]).normalized()
		var across := Vector3.FORWARD
		if not roots.is_empty():
			var mid := Vector3.ZERO
			for r in roots:
				mid += r / roots.size()
			fwd = (mid - wrist).normalized()
			if roots.size() > 1:
				across = (roots[0] as Vector3) - roots[-1]
			elif thumb != Vector3.INF:
				across = thumb - wrist
		across = (across - fwd * across.dot(fwd)).normalized()
		var palm := across.cross(fwd) if s == "R" else fwd.cross(across)
		_hands[s] = Basis(across, palm, fwd)
		var axis := (_back.basis * fwd.cross(palm)).normalized()
		for e in found:
			if e[1]:
				continue
			var at: Vector3 = _to * skel.get_bone_global_rest(e[0]).origin
			var index: bool = not roots.is_empty() and at.distance_to(roots[0]) < 0.012 or skel.get_bone_name(e[0]).to_lower().contains("index") or skel.get_bone_name(e[0]).to_lower().contains("pointer")
			var bend := 0.62
			if armed:
				bend = (0.45 if index else 0.95) if s == "R" else 1.0
			var gq := skel.get_bone_global_rest(e[0]).basis.orthonormalized()
			var local := (gq.inverse() * axis).normalized()
			skel.set_bone_pose_rotation(e[0], skel.get_bone_rest(e[0]).basis.get_rotation_quaternion() * Quaternion(local, bend))

func _under(i: int, s: String) -> bool:
	var stop := [_id["hand" + s], _id["fore" + s]]
	while i >= 0:
		if i in stop:
			return true
		i = skel.get_bone_parent(i)
	return false

# ------------------------------------------------------------ posing
static func _arc(a: Vector3, b: Vector3) -> Basis:
	a = a.normalized()
	b = b.normalized()
	if a.dot(b) > 0.9999:
		return Basis()
	if a.dot(b) < -0.9999:
		return Basis(Vector3.UP, PI)
	return Basis(Quaternion(a, b))

func _move(j: String, parent: String, basis_: Basis, at = null) -> void:
	var p: Vector3 = at if at != null else (_x[parent] as Transform3D) * (_rest[j] as Vector3)
	_x[j] = Transform3D(basis_, p - basis_ * (_rest[j] as Vector3))

## Put the bones where `_x` says.
func _write() -> void:
	for j in ORDER:
		if _id.has(j) and _x.has(j):
			skel.set_bone_global_pose(_id[j], _back * (_x[j] as Transform3D) * _to * skel.get_bone_global_rest(_id[j]))

## Bend a two-part limb so that its end reaches `goal`; the joint points to `pole`.
func _limb(a: String, b: String, c: String, parent: String, goal: Vector3, pole: Vector3) -> void:
	var from: Vector3 = (_x[parent] as Transform3D) * (_rest[a] as Vector3)
	var l1 := (_rest[b] as Vector3).distance_to(_rest[a])
	var l2 := (_rest[c] as Vector3).distance_to(_rest[b])
	var d := goal - from
	var len := clampf(d.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.004)
	var dir := d.normalized()
	var ca := clampf((l1 * l1 + len * len - l2 * l2) / (2.0 * l1 * len), -1.0, 1.0)
	var side := (pole - dir * pole.dot(dir)).normalized()
	var mid := from + dir * l1 * ca + side * l1 * sqrt(1.0 - ca * ca)
	var pb: Basis = (_x[parent] as Transform3D).basis
	var b1 := _arc(pb * ((_rest[b] as Vector3) - (_rest[a] as Vector3)), mid - from) * pb
	_move(a, parent, b1)
	var b2 := _arc(b1 * ((_rest[c] as Vector3) - (_rest[b] as Vector3)), from + dir * len - mid) * b1
	_move(b, a, b2)

func _ease(key: String, v: Vector3, k: float) -> Vector3:
	if not _blend.has(key) or k >= 1.0:
		_blend[key] = v
	_blend[key] = (_blend[key] as Vector3).lerp(v, k)
	return _blend[key]

func _process(delta: float) -> void:
	_owed += delta
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_to(global_position)
		_skip += 1
		if d > 160.0 or not is_visible_in_tree() or (d > 35.0 and _skip % 3 != 0) or (d > 18.0 and _skip % 2 != 0):
			return
	animate(_owed)
	_owed = 0.0

## Once, over whatever it is doing (see Motion.act).
func act(c: String, o := {}) -> void:
	if not _dead:
		motion.act(c, o)

## Up again after lying as dead: the rifle in the hands, the lying clip gone.
func revive() -> void:
	if not _dead:
		return
	_dead = false
	pose = "stand"
	death = ""
	motion.stop_act()
	motion.lift = 0.0
	if _dropped:
		_dropped.queue_free()
		_dropped = null
	if armed:
		gun = Person.rifle()
		add_child(gun)
		_grip = -1.0
	act("laytoidle", {"in": 0.1})

## Jerk back from a hit.
func flinch(head := false, strength := 1.0) -> void:
	# armed, both hands stay on the rifle
	act("hit-head" if head else "hit-chest", {"only": ["spine", "chest", "neck", "head"] if armed else (UPPER if walk > 0.3 else []), "in": 0.05, "out": 0.25, "weight": strength})

func kick() -> void:
	_kick = 1.0

func animate(delta: float) -> void:
	_t += delta
	motion.twist = {}
	if pose == "easy":          # the idle clips hold the arms out and the feet wide on these bodies: in, loose
		for side in [["L", 1.0], ["R", -1.0]]:
			motion.twist["arm" + side[0]] = Quaternion(Vector3.FORWARD, EASY_ARM * side[1])
			motion.twist["fore" + side[0]] = Quaternion(Vector3.FORWARD, EASY_FORE * side[1])
			motion.twist["thigh" + side[0]] = Quaternion(Vector3.FORWARD, EASY_LEG * side[1])
	var armed_now := armed and (pose in HOLDING or pose == "clean")
	var c: Array = CLIPS.get("stand+" if armed_now and pose in ["stand", "guard"] else pose, [])
	if pose == "dead" and not _dead:
		rotation.y += randf_range(-0.6, 0.6)
		# only clips that were baked (a missing one plays nothing, and the body stays standing)
		var falls := ["death-a", "death-b", "death-c", "death-d"].filter(func(c): return motion.has(c))
		var fall: String = death if death != "" and motion.has(death) else (falls[randi() % falls.size()] if not falls.is_empty() else "")
		if fall != "":
			motion.act(fall, {"hold": true, "in": 0.12, "rate": randf_range(0.9, 1.3)})
		_dead = true
		if gun:
			_drop()
	# how fast it turns on the spot: feet have to step for that
	var yaw := global_rotation.y if is_inside_tree() else 0.0
	if _yaw == INF:
		_yaw = yaw
	if delta > 0.0:
		_turn_rate = lerpf(_turn_rate, absf(wrapf(yaw - _yaw, -PI, PI)) / delta, clampf(delta * 8.0, 0.0, 1.0))
	_yaw = yaw
	if test_clip != "":
		motion.idle(test_clip)
		motion.t = fposmod(_t, motion.length(test_clip))
	elif c.is_empty():
		_gesture(delta)
		_by_hand(delta)
		motion.feed(pose, _x)
	else:
		var going := walk > 0.15
		var gaits: Array = c[1]
		var h := wrapf(heading, -PI, PI) if going else 0.0
		var back := absf(h) > 1.75
		if back:
			h = wrapf(h - PI, -PI, PI)
		_hd = lerp_angle(_hd, clampf(h, -1.2, 1.2), clampf(delta * 7.0, 0.0, 1.0))
		if going and not gaits.is_empty():
			motion.go(gaits, -walk if back else walk)
		elif _turn_rate > 1.2 and not gaits.is_empty() and not _dead:
			motion.go(gaits, minf(0.35 * _turn_rate, 0.9))
		else:
			motion.idle("idle-talking" if talking and not armed_now else _pick(c[0], delta))
		if absf(_hd) > 0.01:             # legs go sideways, shoulders stay
			motion.twist["hips"] = Quaternion(Vector3.UP, _hd)
			motion.twist["spine"] = Quaternion(Vector3.UP, -_hd)
		if not _dead:
			_gaze(delta)
	motion.step(delta)
	if _dead:
		motion.settle(delta, -0.13 if kind == "brute" else 0.12)
	for j in motion.x:
		_x[j] = motion.x[j]
	# the rifle: across the chest at ease, at the shoulder to shoot
	var k := clampf(delta * 7.0, 0.0, 1.0)
	var mag := motion.acting() == "rifle-reload"
	var w := 1.0 if armed_now else 0.0
	_grip = w if _grip < 0.0 or delta <= 0.0 else move_toward(_grip, w, delta * 2.2)
	_run = lerpf(_run, 1.0 if walk > 2.4 else 0.0, k)
	_aim = lerpf(_aim, 1.0 if pose in ["aim", "advance"] and not mag else 0.0, k)
	_mag = lerpf(_mag, 1.0 if mag else 0.0, k)
	_down = move_toward(_down, 1.0 if pose in LAID else 0.0, delta * 1.6)
	_kick = maxf(0.0, _kick - delta * 9.0)
	if gun and test_clip == "":
		_hold()
	_reach(delta)
	_finish()

## The hand out to `touch` and resting there, eased in and out, the elbow out and down.
func _reach(delta: float) -> void:
	_touch = move_toward(_touch, 1.0 if touch != Vector3.INF else 0.0, delta * 1.4)
	if touch != Vector3.INF:
		_touch_at = global_transform.affine_inverse() * touch
	var s := touch_side
	if _touch <= 0.0 or not _id.has("hand" + s):
		return
	var hand: Vector3 = (_x["hand" + s] as Transform3D) * (_rest["hand" + s] as Vector3)
	var goal := hand.lerp(_touch_at, smoothstep(0.0, 1.0, _touch))
	_limb("arm" + s, "fore" + s, "hand" + s, "chest", goal, Vector3(1.0 if s == "R" else -1.0, -1.0, 0.4))
	_move("hand" + s, "fore" + s, (_x["fore" + s] as Transform3D).basis, goal)          # straight on from the wrist

# on the rifle: the right wrist behind the pistol grip, the left one under the
# handguard. Bases: across the knuckles (to the forefinger), palm, fingers.
const GRIP_R := Vector3(0.022, 0.028, 0.085)
const GRIP_L := Vector3(-0.052, 0.045, -0.315)

static func _hand_basis(fwd: Vector3, across: Vector3, side: String) -> Basis:
	fwd = fwd.normalized()
	across = (across - fwd * across.dot(fwd)).normalized()
	return Basis(across, across.cross(fwd) if side == "R" else fwd.cross(across), fwd)

## The rifle lying at `at` with its barrel along `dir` and its top towards `up`.
static func _lay(at: Vector3, dir: Vector3, up := Vector3.UP) -> Transform3D:
	return Transform3D(Basis.looking_at(dir, up), at)

## Place the rifle, then bring both hands to it: always, whatever the body does.
func _hold() -> void:
	var chest: Transform3D = _x["chest"]
	var mid: Vector3 = (_rest["armL"] + _rest["armR"]) * 0.5         # between the shoulders
	var body := chest * mid
	var step := sin(motion._cycle * TAU) * clampf(walk / 4.0, 0.0, 1.0)
	var out := Vector3(0, 0, -maxf(0.0, bulk - 0.175))            # clear of a thick suit or coat
	var ease_ := chest * _lay(mid + out + Vector3(0.15, -0.30 + step * 0.008, -0.17), Vector3(-0.8, -0.30 + step * 0.03, -0.5))
	var port := chest * _lay(mid + out + Vector3(0.13, -0.33, -0.21 + step * 0.015), Vector3(-0.62, 0.42 + step * 0.06, -0.5))
	# at the shoulder: upright and level whatever the chest does
	var sh := (_x["armR"] as Transform3D) * (_rest["armR"] as Vector3)
	var level := Basis(Vector3.UP, 0.06) * Basis(Vector3.RIGHT, aim_pitch + _kick * 0.03)
	var aim := Transform3D(level, Vector3(lerpf(sh.x, body.x, 0.45), maxf(sh.y, body.y) - 0.015, sh.z) + level * Vector3(0, 0, -0.275 + _kick * 0.035))
	var swap := chest * _lay(mid + out + Vector3(0.12, -0.24, -0.23), Vector3(-0.25, 0.32, -0.9), Vector3(-0.35, 1, 0))
	var g := ease_.interpolate_with(port, _run).interpolate_with(aim, _aim).interpolate_with(swap, _mag)
	if pose == "clean":                # across the knees, the muzzle to the left
		var hips: Transform3D = _x["hips"]
		var yaw := Basis(Vector3.UP, hips.basis.get_euler().y)
		g = Transform3D(Basis.looking_at(yaw * CLEAN_DIR, Vector3.UP), hips * (_rest["hips"] as Vector3) + yaw * CLEAN_AT)
	if _grip < 0.999:            # slung across the back, muzzle up
		var slung := chest * _lay(mid + Vector3(-0.13, -0.40, 0.2), Vector3(0.45, 0.89, 0.06), Vector3(-0.89, 0.45, 0))
		if _down > 0.0:          # bent over at work, it would stick out of the back: put it down by the right knee
			var hips: Transform3D = _x["hips"]
			var yaw := Basis(Vector3.UP, hips.basis.get_euler().y)
			var at: Vector3 = hips * (_rest["hips"] as Vector3) + yaw * LAID_AT
			at.y = LAID_AT.y
			var laid := Transform3D(Basis.looking_at(yaw * LAID_DIR, yaw * Vector3.RIGHT), at)
			slung = slung.interpolate_with(laid, smoothstep(0.0, 1.0, _down))
		g = slung.interpolate_with(g, smoothstep(0.0, 1.0, _grip))
	gun.transform = g
	grip_error = 0.0
	var hold := smoothstep(0.35, 1.0, _grip)
	if hold <= 0.0:
		return
	for s in ["R", "L"]:
		var arm: Vector3 = (_x["arm" + s] as Transform3D) * (_rest["arm" + s] as Vector3)
		var reach := (_rest["fore" + s] as Vector3).distance_to(_rest["arm" + s]) + (_rest["hand" + s] as Vector3).distance_to(_rest["fore" + s]) - 0.012
		var at := GRIP_R
		var b := _hand_basis(Vector3(-0.12, -0.16, -1), Vector3.UP, "R")
		if s == "L":
			at = GRIP_L
			b = _hand_basis(Vector3(0.72, 0.28, -0.6), Vector3.FORWARD, "L")
			for i in 8:          # short arms hold it further back
				if (g * at).distance_to(arm) <= reach:
					break
				at.z += 0.02
		if pose == "clean":            # the left hand holds it by the handguard, the right works a rag along the barrel
			at = GRIP_L if s == "L" else Vector3(0.0, 0.03, -0.42 - 0.2 * (0.5 + 0.5 * sin((_t + phase) * 2.6)))
		var goal := g * at
		var turn := g.basis * b
		if s == "L" and mag_phase() >= 0.0:      # to the magazine, to the belt, back again
			var u := mag_phase()
			var to_mag := g * Vector3(-0.06, -0.07, -0.16)
			var belt := (_x["hips"] as Transform3D) * ((_rest["hips"] as Vector3) + Vector3(-0.2, 0.06, -0.14))
			goal = goal.lerp(to_mag, smoothstep(0.08, 0.2, u)).lerp(belt, smoothstep(0.27, 0.4, u)).lerp(to_mag, smoothstep(0.5, 0.62, u)).lerp(goal, smoothstep(0.72, 0.88, u))
		var pole := chest.basis * (Vector3(0.55, -0.85, 0.25) if s == "R" else Vector3(-0.6, -0.8, 0.0)).lerp(Vector3(0.75, -0.6, 0.1) if s == "R" else Vector3(-0.35, -1.0, 0.0), _aim)
		if hold < 1.0:
			goal = ((_x["hand" + s] as Transform3D) * (_rest["hand" + s] as Vector3)).lerp(goal, hold)
		_limb("arm" + s, "fore" + s, "hand" + s, "chest", goal, pole)
		var fore: Basis = (_x["fore" + s] as Transform3D).basis
		var hand := turn * (_hands[s] as Basis).inverse()
		if hold < 1.0:
			hand = Basis(fore.get_rotation_quaternion().slerp(hand.get_rotation_quaternion(), hold))
		# the forearm turns half as far as the wrist
		var q := (hand * fore.inverse()).get_rotation_quaternion()
		var axis := ((_x["fore" + s] as Transform3D) * (_rest["hand" + s] as Vector3) - (_x["fore" + s] as Transform3D) * (_rest["fore" + s] as Vector3)).normalized()
		var along := Vector3(q.x, q.y, q.z).dot(axis)
		var twist := Quaternion(axis.x * along, axis.y * along, axis.z * along, q.w)
		if twist.length_squared() > 0.0001:
			_move("fore" + s, "arm" + s, Basis(Quaternion.IDENTITY.slerp(twist.normalized(), 0.5)) * fore)
		_move("hand" + s, "fore" + s, hand)
		grip_error = maxf(grip_error, ((_x["hand" + s] as Transform3D) * (_rest["hand" + s] as Vector3)).distance_to(goal))

const CLEAN_AT := Vector3(0.18, 0.24, -0.2)      # from the hips, in the body's own turn
const LAID := ["repair", "kneel", "pushup"]
const LAID_AT := Vector3(0.5, 0.035, -0.15)      # beside the hips, on the ground (y is the height above it)
const LAID_DIR := Vector3(0.12, 0.0, -1.0)
const CLEAN_DIR := Vector3(-1.0, 0.32, -0.45)

## How far it is with reloading (0 to 1), or -1.
func mag_phase() -> float:
	return clampf(float(motion._act["t"]) / float(motion._act["to"]), 0.0, 1.0) if motion.acting() == "rifle-reload" else -1.0

## Look at something, or just about, with the head and a bit of the back.
func _gaze(delta: float) -> void:
	var t := _t + phase
	var g := Vector2(sin(t * 0.31) * 0.35 + sin(t * 0.13) * 0.3, sin(t * 0.23) * 0.08) if pose in ["stand", "guard", "counter"] else Vector2.ZERO
	if look != Vector3.INF:
		# from where the head is now (kneeling, sitting), not from a standing height
		var hy: float = ((_x["head"] as Transform3D) * (_rest["head"] as Vector3)).y if _x.has("head") else 1.55
		var l := global_transform.affine_inverse() * look - Vector3(0, hy, 0)
		g = Vector2(clampf(atan2(-l.x, -l.z), -1.15, 1.15), clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.5, 0.5))
	_head_yaw = lerpf(_head_yaw, g.x, clampf(delta * 3.5, 0.0, 1.0))
	_head_pitch = lerpf(_head_pitch, g.y, clampf(delta * 3.5, 0.0, 1.0))
	motion.twist["chest"] = Quaternion(Vector3.UP, _head_yaw * 0.2)
	motion.twist["neck"] = Quaternion.from_euler(Vector3(_head_pitch * 0.4, _head_yaw * 0.3, 0))
	motion.twist["head"] = Quaternion.from_euler(Vector3(_head_pitch * 0.6, _head_yaw * 0.4, 0))

## One of several ways to stand; another one every so often.
func _pick(from: Variant, delta: float) -> String:
	if from is String:
		return from
	_tire -= delta
	if _tire <= 0.0:
		_tire = randf_range(7.0, 16.0)
		_way = randi()
	return from[_way % from.size()]

## Let go of the rifle.
func _drop() -> void:
	var g := gun
	_dropped = g
	gun = null
	var tw := create_tween().set_parallel()
	tw.tween_property(g, "position", Vector3(g.position.x + 0.35, 0.06, g.position.z - 0.25), 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(g, "quaternion", Quaternion.from_euler(Vector3(0.05, 0.9, 1.5)), 0.45)

## Small recorded movements of the hands and head while sitting about.
func _gesture(delta: float) -> void:
	if not GESTURES.has(pose):
		return
	_fidget -= delta
	if _fidget > 0.0 or motion.acting() != "":
		return
	_fidget = randf_range(5.0, 12.0)
	var l: Array = GESTURES[pose]
	if not l.is_empty():
		gesture(l[randi() % l.size()])

## Once, with the upper body only. With something in the right hand, or both, those keep still.
func gesture(c: String) -> void:
	var js := ["neck", "head"]
	if pose in ["sit", "warm", "hands"]:
		js = ["chest", "neck", "head", "armL", "armR", "foreL", "foreR", "handL", "handR"]
	elif pose == "drink":
		js = ["neck", "head", "armL", "foreL", "handL"]
	act(c, {"only": js, "in": 0.7, "out": 0.9})
	_fidget = maxf(_fidget, motion.length(c) + 2.0)

## How far this joint has moved from its usual place in a recording: life for a still pose.
static var _usual := {}
func _life(j: String) -> Basis:
	var c := "idle-listening" if pose != "warm" else "idle-a"
	if not _usual.has(c):
		var n: int = motion.kit["clips"][c]["n"]
		var at: int = motion.kit["clips"][c]["at"]
		var w: int = motion.kit["joints"].size()
		var mean: Array[Quaternion] = []
		for i in w:
			var s := Vector4.ZERO
			var q0: Quaternion = motion.kit["q"][at * w + i]
			for f in n:
				var q: Quaternion = motion.kit["q"][(at + f) * w + i]
				if q.dot(q0) < 0.0:
					q = -q
				s += Vector4(q.x, q.y, q.z, q.w)
			mean.append(Quaternion(s.x, s.y, s.z, s.w).normalized().inverse())
		_usual[c] = mean
	if _now_t != _t:
		_now_t = _t
		_now.resize(motion.kit["joints"].size())
		motion._sample(c, _t + phase, _now)
	var i: int = motion.kit["ids"][j]
	return Basis(_now[i] * (_usual[c][i] as Quaternion))

## Poses worked out in code, into `_x`.
func _by_hand(delta: float) -> void:
	var t := _t + phase
	var breath := sin(t * 1.5)
	var sway := sin(t * 0.43) * 0.6 + sin(t * 0.71 + 2.0) * 0.4
	var k := 1.0 if delta <= 0.0 else clampf(delta * 9.0, 0.0, 1.0)
	# defaults: standing at ease
	var hip := Vector3(sway * 0.02, _rest["hips"].y - 0.02, 0)
	var hip_rot := Vector3(0, 0, sway * 0.02)           # x forward lean (positive), y turn, z roll
	var spine := Vector3(0.02 + breath * 0.008, 0, -sway * 0.02)
	var head := Vector3(0, 0, 0)
	var foot := {"L": Vector3(-0.13, ANKLE, 0.02), "R": Vector3(0.14, ANKLE, -0.04)}
	var foot_pitch := {"L": 0.0, "R": 0.0}
	var knee := {"L": Vector3(-0.25, 0, -1), "R": Vector3(0.25, 0, -1)}
	var hand := {"L": Vector3(-0.27, 0.86 + breath * 0.004, -0.05), "R": Vector3(0.27, 0.86 + breath * 0.004, -0.05)}
	var elbow := {"L": Vector3(-0.6, 0.0, 1), "R": Vector3(0.6, 0.0, 1)}
	var gaze := Vector2(sin(t * 0.31) * 0.35 + sin(t * 0.13) * 0.3, sin(t * 0.23) * 0.08)
	match pose:
		"warm":                        # on foot, hands to the fire
			var rub := sin(t * 5.0) * 0.02 * clampf(sin(t * 0.5) * 3.0, 0.0, 1.0)
			spine.x += 0.12
			hand = {"L": Vector3(-0.07 + rub, 1.06, -0.4 - rub), "R": Vector3(0.07 + rub, 1.06, -0.4 + rub)}
			elbow = {"L": Vector3(-0.6, -1, 0.3), "R": Vector3(0.6, -1, 0.3)}
			head.x = 0.25
		"sit", "drink", "guitar", "hands":
			hip = Vector3(0, 0.50, 0.12)
			hip_rot = Vector3(0.18, 0, sway * 0.02)
			spine = Vector3(0.2 + breath * 0.012, sway * 0.05, 0)
			foot = {"L": Vector3(-0.19, ANKLE, -0.36), "R": Vector3(0.2, ANKLE, -0.3)}
			knee = {"L": Vector3(-0.35, 1, -0.6), "R": Vector3(0.35, 1, -0.6)}
			elbow = {"L": Vector3(-0.8, -0.4, 0.4), "R": Vector3(0.8, -0.4, 0.4)}
			if pose == "sit":          # elbows on the knees, hands together
				hip_rot.x = 0.34
				spine.x = 0.36 + breath * 0.015
				var fid := sin(t * 2.3) * 0.015 * clampf(sin(t * 0.37) * 2.0, 0.0, 1.0)
				hand = {"L": Vector3(-0.045, 0.55 + fid, -0.47), "R": Vector3(0.045, 0.545 - fid, -0.485)}
				head.x = -0.35
			elif pose == "hands":      # palms out to the flames
				var rub2 := sin(t * 4.2) * 0.018 * clampf(sin(t * 0.43) * 3.0, 0.0, 1.0)
				spine.x = 0.3
				hand = {"L": Vector3(-0.1 + rub2, 0.8, -0.62), "R": Vector3(0.1 + rub2, 0.82, -0.6)}
				elbow = {"L": Vector3(-0.5, -1, 0), "R": Vector3(0.5, -1, 0)}
				head.x = -0.2
			elif pose == "drink":      # a swig now and then
				var c := fmod(t, 17.0)
				var up := smoothstep(0.0, 1.4, c) * (1.0 - smoothstep(3.4, 5.0, c))
				hand = {"L": Vector3(-0.2, 0.62, -0.32), "R": Vector3(0.23, 0.64, -0.38).lerp(Vector3(0.1, 1.12, -0.31), up)}
				elbow["R"] = Vector3(0.9, -0.7, 0.2)
				head.x = -0.12 - up * 0.5
				spine.x -= up * 0.14
			else:                      # guitar
				var beat := sin(t * 7.0) * (0.55 + 0.45 * sin(t * 1.75))
				hip_rot.x = 0.06
				spine.x = 0.2
				spine.y = sin(t * 0.9) * 0.05
				hand["R"] = Vector3(0.12, 0.79 + beat * 0.04, -0.375 - absf(beat) * 0.01)     # in front of the strings, over the sound hole
				# the left hand slides to another chord, then rests on it
				var chord := fmod(floorf(t / 1.8) * 1.7, 3.0) - 1.5
				_fret = lerpf(_fret, chord, clampf(delta * 6.0, 0.0, 1.0))
				var lift := absf(chord - _fret)
				hand["L"] = Vector3(-0.34 + 0.04 * _fret, 0.86 + 0.013 * _fret, -0.19 - 0.015 * minf(lift, 1.0))     # around the neck from behind, by the low frets
				elbow = {"L": Vector3(-0.6, -1, 0.2), "R": Vector3(0.8, 0.75, -0.1)}      # the forearm over the top of the body, not through it
				head = Vector3(0.28 + sin(t * 1.75) * 0.05, -0.2, 0.06)
				gaze *= 0.3
				foot["R"] = Vector3(0.2, ANKLE + 0.02 * maxf(0.0, sin(t * 3.5)), -0.3)
		"ground":                      # cross-legged, poking the fire with a stick
			var poke := sin(t * 0.9) * 0.05 + sin(t * 2.7) * 0.015
			hip = Vector3(0, 0.15, 0.1)
			hip_rot = Vector3(0.1, 0, 0)
			spine = Vector3(0.34 + breath * 0.012, 0, 0)
			foot = {"L": Vector3(0.13, 0.08, -0.22), "R": Vector3(-0.13, 0.1, -0.3)}
			knee = {"L": Vector3(-1, 0.25, -0.35), "R": Vector3(1, 0.25, -0.35)}
			foot_pitch = {"L": 0.9, "R": 0.9}
			hand = {"L": Vector3(-0.26, 0.34, -0.24), "R": Vector3(0.22 + poke, 0.46 - poke * 0.5, -0.48)}
			elbow = {"L": Vector3(-1, -0.2, 0.2), "R": Vector3(0.9, -0.6, 0.3)}
			head.x = -0.1
		"recline":                     # leaning back against a log, hands behind the head
			hip = Vector3(0, 0.15, 0.0)
			hip_rot = Vector3(-0.85, 0, 0)
			spine = Vector3(0.22 + breath * 0.015, 0, 0)
			foot = {"L": Vector3(-0.1, ANKLE, -0.86), "R": Vector3(0.16, ANKLE, -0.5)}
			knee = {"L": Vector3(-0.1, 1, -0.2), "R": Vector3(0.15, 1, -0.4)}
			foot_pitch = {"L": -0.9, "R": 0.0}
			head.x = 0.45
			hand = {"L": Vector3(-0.1, 0.70, 0.52), "R": Vector3(0.1, 0.70, 0.52)}
			elbow = {"L": Vector3(-1, 0.3, 0.1), "R": Vector3(1, 0.3, 0.1)}
			gaze *= 0.5
		"propped":                     # knocked down: sitting on the ground, leaning back on both hands, legs out, panting
			var pant := sin(t * 5.2)
			hip = Vector3(0, 0.13, 0.02)
			hip_rot = Vector3(-0.38, 0, sway * 0.03)
			spine = Vector3(0.16 + pant * 0.03, 0, 0)
			foot = {"L": Vector3(-0.17, ANKLE, -0.92), "R": Vector3(0.2, ANKLE, -0.78)}
			knee = {"L": Vector3(-0.15, 1, -0.1), "R": Vector3(0.2, 1, -0.3)}
			foot_pitch = {"L": -1.0, "R": -0.7}
			hand = {"L": Vector3(-0.36, 0.04, 0.12), "R": Vector3(0.38, 0.04, 0.08)}      # flat on the ground beside the hips
			elbow = {"L": Vector3(-0.5, 0.0, 1), "R": Vector3(0.5, 0.0, 1)}
			head.x = -0.25
			gaze *= 0.2
		"sleep":                       # on the back, hands on the belly
			hip = Vector3(0, 0.16, 0)
			hip_rot = Vector3(-1.5, 0, 0)
			spine = Vector3(0.06 + breath * 0.01, 0, 0)
			foot = {"L": Vector3(-0.12, 0.12, -0.86), "R": Vector3(0.12, 0.12, -0.86)}
			knee = {"L": Vector3(0, 1, 0), "R": Vector3(0, 1, 0)}
			foot_pitch = {"L": -1.2, "R": -1.2}
			hand = {"L": Vector3(-0.07, 0.31 + breath * 0.008, 0.1), "R": Vector3(0.07, 0.31 + breath * 0.008, 0.16)}
			elbow = {"L": Vector3(-1, 0, 0.1), "R": Vector3(1, 0, 0.1)}
			head = Vector3(0.1, 0.35, 0)
			gaze = Vector2.ZERO
		"pinned":                      # flat on the back under a dog (the opening film): arms up, shoving at its head, a knee up
			var fight := sin(t * 11.0) + 0.6 * sin(t * 17.0 + 1.3)
			var fight2 := sin(t * 9.0 + 2.1) + 0.6 * sin(t * 15.0)
			hip = Vector3(0, 0.15, 0)
			hip_rot = Vector3(-1.5, 0, sin(t * 6.0) * 0.06)
			spine = Vector3(0.1 + fight * 0.03, sin(t * 7.0) * 0.08, 0)
			foot = {"L": Vector3(-0.2, ANKLE, -0.5 + fight2 * 0.08), "R": Vector3(0.16, 0.1, -0.86)}
			knee = {"L": Vector3(-0.2, 1, 0), "R": Vector3(0, 1, 0)}
			foot_pitch = {"L": -0.3, "R": -1.2}
			hand = {"L": Vector3(-0.2, 0.62 + fight * 0.07, 0.42 + fight2 * 0.05), "R": Vector3(0.17, 0.58 + fight2 * 0.08, 0.36 - fight * 0.05)}
			elbow = {"L": Vector3(-1, -0.4, 0.2), "R": Vector3(1, -0.4, 0.2)}
			head = Vector3(-0.3 + fight * 0.05, 0.25 * sin(t * 4.0), 0)
			gaze = Vector2.ZERO
	for s in ["L", "R"]:
		foot[s] = _ease("f" + s, foot[s], k)
		hand[s] = _ease("h" + s, hand[s], k if pose != "guitar" else 1.0)
	hip = _ease("hip", hip, k)
	hip_rot = _ease("hr", hip_rot, k)
	spine = _ease("sp", spine, k)
	head = _ease("hd", head, k)

	# look at something (the player, the fire) with the head and a bit of the back
	if look != Vector3.INF and pose not in ["sleep", "pinned"]:
		var l := global_transform.affine_inverse() * look - Vector3(0, hip.y + 0.6, hip.z)
		gaze = Vector2(clampf(atan2(-l.x, -l.z), -look_reach, look_reach), clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.5, 0.5))
	_head_yaw = lerpf(_head_yaw, gaze.x, clampf(delta * 3.5, 0.0, 1.0))
	_head_pitch = lerpf(_head_pitch, gaze.y, clampf(delta * 3.5, 0.0, 1.0))

	var hb := Basis.from_euler(Vector3(-hip_rot.x, hip_rot.y, hip_rot.z))
	_move("hips", "", hb, hip)
	var sb := hb * Basis.from_euler(Vector3(-spine.x * 0.5, spine.y * 0.5 + _head_yaw * 0.12, spine.z * 0.5))
	if pose in GESTURES:
		sb = sb * _life("spine")
	_move("spine", "hips", sb)
	var cb := sb * Basis.from_euler(Vector3(-spine.x * 0.5, spine.y * 0.5 + _head_yaw * 0.12, spine.z * 0.5))
	if pose in GESTURES:
		cb = cb * _life("chest")
	_move("chest", "spine", cb)
	var nb := cb * Basis.from_euler(Vector3((-head.x + _head_pitch) * 0.45, head.y * 0.4 + _head_yaw * 0.28, head.z * 0.4))
	if pose in GESTURES:
		nb = nb * _life("neck")
	_move("neck", "chest", nb)
	var hdb := nb * Basis.from_euler(Vector3((-head.x + _head_pitch) * 0.55, head.y * 0.6 + _head_yaw * 0.4, head.z * 0.6))
	if pose in GESTURES:
		hdb = hdb * _life("head")
	_move("head", "neck", hdb)
	for s in ["L", "R"]:
		_limb("thigh" + s, "shin" + s, "foot" + s, "hips", foot[s], knee[s])
		# the sole stays level: turn the foot with the hips only
		var yawb := Basis(Vector3.UP, hip_rot.y + (0.18 if s == "L" else -0.18))
		_move("foot" + s, "shin" + s, yawb * Basis(Vector3.RIGHT, -float(foot_pitch[s])))
		if _id.has("toe" + s):
			_move("toe" + s, "foot" + s, (_x["foot" + s] as Transform3D).basis)
		_limb("arm" + s, "fore" + s, "hand" + s, "chest", hand[s], elbow[s])
		var wrist: Basis = (_x["fore" + s] as Transform3D).basis
		if pose == "guitar" and s == "L" and _hands.has("L"):     # the fingers come up over the neck from behind it, the knuckles along it
			wrist = _hand_basis(Vector3(0.1, 0.3, -1), Vector3(-1, 0.35, 0), "L") * (_hands["L"] as Basis).inverse()
		_move("hand" + s, "fore" + s, wrist)

func _finish() -> void:
	_write()
	if legs_only:                  # the belly under you, closed at the top: the chest and up fold into one point
		var at := (_x["spine"] as Transform3D) * (_rest["chest"] as Vector3)
		var gone := Transform3D(Basis.from_scale(Vector3.ONE * 0.001), _back * (at + Vector3(0, 0.06, 0.04)))
		for j in ["chest", "neck", "head", "armL", "armR", "foreL", "foreR", "handL", "handR"]:
			skel.set_bone_global_pose(_id[j], gone)
	if headless:                   # the neck and head fold into the top of the neck
		var at := (_x["neck"] as Transform3D) * (_rest["neck"] as Vector3)
		var gone := Transform3D(Basis.from_scale(Vector3.ONE * 0.001), _back * at)
		for j in ["neck", "head"]:
			skel.set_bone_global_pose(_id[j], gone)
	if gun:
		gun.visible = not pose in ["recline", "sleep", "ground", "pinned", "easy"]          # easy: he has no rifle
	if held:
		held.transform = Transform3D((_x["handR"] as Transform3D).basis, (_x["handR"] as Transform3D) * (_rest["handR"] as Vector3) + (_x["foreR"] as Transform3D).basis * ((_rest["handR"] - _rest["foreR"]) as Vector3).normalized() * 0.08) * held.get_meta("grip", Transform3D())

## Where a joint is now, in world space.
func joint(j: String) -> Vector3:
	return global_transform * ((_x[j] as Transform3D) * (_rest[j] as Vector3))
