class_name Beast
extends Node3D
## A four-legged mutant: a rigged model that plays the fox clips, whatever its
## skeleton. Stands on the origin, faces -Z. Set `walk`; call `act()`.

# model, its bones ($ = l/r, % = L/R), length of the body from hips to head in metres
const KINDS := {
	# "Dog Mutant" (ricoshet415, mutdog.glb): its own skeleton, three bones a leg and no tail.
	# Its last leg bones (wrist, hock) run down to the ground: "tips" puts the fox's paw and foot
	# where they end (length in parts of the bone above, and how far forward), for them to point at.
	# (The old zombie dog, dog.glb from dev/anim/rig_dog.py, is no longer used.)
	"dog": {"file": "mutdog", "reach": 1.02, "bones": {"hips": "Hips", "spine": "Spine1", "chest": "Spine2", "neck": "Bone023", "head": "Bone025", "jaw": "Jaw",
		"armL": "Bone030", "foreL": "Bone031", "handL": "Bone032", "armR": "Bone020", "foreR": "Bone021", "handR": "Bone022",
		"thighL": "Bone016", "shinL": "Bone017", "hockL": "Bone018", "thighR": "Bedro", "shinR": "Bone011", "hockR": "Bone012"},
		"tips": {"paw": [0.62, 0.12], "foot": [1.55, 0.1]}, "idle": "idle-alert", "gaits": ["walk", "trot", "run"]},
	"tushkano": {"file": "tushkano", "reach": 0.42, "bones": {"hips": "bip01_pelvis", "spine": "bip01_spine", "chest": "bip01_spine1", "neck": "bip01_neck", "head": "bip01_head", "tail1": "bip01_tail", "tail2": "bip01_tail1", "tail3": "bip01_tail2",
		"arm%": "bip01_$_upperarm", "fore%": "bip01_$_forearm", "hand%": "bip01_$_hand", "thigh%": "bip01_$_thigh", "shin%": "bip01_$_calf", "hock%": "bip01_$_horselink", "foot%": "bip01_$_foot"},
		"idle": "idle-alert", "gaits": ["sneak", "run"]},
	# a man on all fours: the rest pose is upright, so `reach` is measured upwards
	"snork": {"file": "snork", "reach": 0.66, "upright": true, "bones": {"hips": "bip01_pelvis", "spine": "bip01_spine", "chest": "bip01_spine1", "neck": "bip01_neck", "head": "bip01_head",
		"arm%": "&arm", "fore%": "bip01_$_forearm", "hand%": "&hand", "paw%": "&handmiddle1", "thigh%": "&upleg", "shin%": "bip01_$_calf", "hock%": "&foot", "foot%": "bip01_$_toe0"},
		"idle": "idle-alert", "gaits": ["sneak", "run"]},
}
const AIMS := {"hips": ["hips", "spine"], "spine": ["spine", "chest"], "neck": ["neck", "head"], "tail1": ["tail1", "tail2"], "tail2": ["tail2", "tail3"], "tail3": ["tail2", "tail3"],
	"arm%": ["arm%", "fore%"], "fore%": ["fore%", "hand%"], "hand%": ["hand%", "paw%"],
	"thigh%": ["thigh%", "shin%"], "shin%": ["shin%", "hock%"], "hock%": ["hock%", "foot%"]}

var kind := "dog"
var walk := 0.0
var look := Vector3.INF
var dead := false
const DEATHS := [["death", 1.1], ["wolf:Death", 1.2], ["hound:hhound_death1", 1.8]]
# The snork is built like a man: for a moment it can move like one ("man:" clips).
# Its joints, and the man's: those that aren't here have the same name.
const MAN := {"paw%": "hand%", "hock%": "foot%", "foot%": "toe%"}
const FALLS := [["death-a", 2.8, 1.25], ["death-d", 0.8, 1.1]]
var man: Motion
var _man_of := {}
var _up := 0.0                 # how far it moves like a man
var _up_for := 0.0             # seconds until it drops back on all fours
var _in := 0.2
var _out := {}                 # joint -> where it ends up
var motion := Motion.new()
# Legs built unlike the fox's ("tips"): a fox of the same height plays the same clip unseen,
# and each leg of ours reaches for where its paw is (two-bone IK, the last bone turned as the fox's).
var ghost: Motion
var _ghost_rest := {}
var _legs: Array = []          # [upper, lower, last, tip, the fox's last joint, the fox's tip, which way the joint bends]
var test_clip := ""
var skel: Skeleton3D
var _id := {}
var _rest := {}
var _to := Transform3D()
var _back := Transform3D()
var _t := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _tilt := 0.0
var _floor := 0.0
var _owed := 0.0
var _skip := randi() % 4

static func make(k: String) -> Beast:
	var b := Beast.new()
	b.kind = k
	return b

func _ready() -> void:
	var spec: Dictionary = KINDS[kind]
	var root: Node3D = (load("res://assets/m/%s.glb" % spec["file"]) as PackedScene).instantiate()
	for a in root.find_children("*", "AnimationPlayer", true, false):
		a.get_parent().remove_child(a)
		a.free()
	skel = root.find_children("*", "Skeleton3D", true, false)[0]
	skel.reset_bone_poses()
	var names := {}
	var rx := RegEx.create_from_string("_0*\\d+$")
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		n = rx.sub(n, "") if not names.has(rx.sub(n, "")) else n
		names[n] = i
	for j in spec["bones"]:
		for s in (["L", "R"] if "%" in j else ["L"]):
			var b: String = (spec["bones"][j] as String).replace("%", s).replace("$", s.to_lower()).replace("&", "left" if s == "L" else "right")
			if names.has(b):
				_id[j.replace("%", s)] = names[b]
			else:
				push_warning("%s: no bone %s" % [kind, b])
	var r := {}
	for j in _id:
		r[j] = skel.get_bone_global_rest(_id[j]).origin
	# up, right and forward in this skeleton
	var fore: Vector3 = r["head"] - r["hips"]
	var rt: Vector3 = r["thighR"] - r["thighL"]
	var low_j := "footL" if r.has("footL") else "hockL"
	var up: Vector3 = (r["thighL"] + r["thighR"] - r[low_j] - r[low_j.replace("L", "R")]) * 0.5
	var au := up.abs().max_axis_index()
	var u := Vector3.ZERO
	u[au] = signf(up[au])
	rt = (rt - u * rt.dot(u)).normalized()
	if spec.has("tips"):           # where the last bones of the legs end, on the ground
		var ahead := fore.slide(u).normalized()
		for side in ["L", "R"]:
			for tip in spec["tips"]:
				var from: String = ("hand" if tip == "paw" else "hock") + side
				var above: String = ("fore" if tip == "paw" else "shin") + side
				var k: Array = spec["tips"][tip]
				var l: float = (r[from] - r[above]).length() * float(k[0])
				r[tip + side] = r[from] - u * l + ahead * l * float(k[1])
	var b := Basis(rt, u, rt.cross(u)).transposed()
	var s := float(spec["reach"]) / (fore.dot(u) if spec.has("upright") else fore.slide(u).length())
	_to.basis = b.scaled(Vector3.ONE * s)
	var low := INF
	for j in r:
		low = minf(low, (_to.basis * (r[j] as Vector3)).y)
	var mid: Vector3 = _to.basis * ((r["hips"] + r["chest"]) * 0.5)
	_to.origin = Vector3(-mid.x, -low + 0.03 * s, -mid.z)
	_back = _to.affine_inverse()
	for j in r:
		_rest[j] = _to * (r[j] as Vector3)
	add_child(root)
	root.transform = _to * (root.global_transform.affine_inverse() * skel.global_transform).affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = 220.0
		mi.extra_cull_margin = 1.0
		mi.layers = 4                  # as people (person.gd): no blood pools or bullet marks painted on
	_floor = minf(_rest["footL"].y, _rest["footR"].y)
	var aims := {}
	for j in AIMS:
		for side in ["L", "R"]:
			aims[j.replace("%", side)] = AIMS[j].map(func(x): return x.replace("%", side))
	if spec.has("upright"):
		aims["chest"] = ["chest", "neck"]
	var turns := {}
	for side in ["L", "R"]:          # feet keep their own shape
		for j in ["foot", "paw"]:
			turns[j + side] = Quaternion.IDENTITY
	var full := _rest.duplicate()
	motion.setup("fox", full, aims, _rest["hips"].y, turns)
	if spec.has("tips"):
		var kit := Motion.load_set("fox")
		for j in kit["joints"].size():
			_ghost_rest[kit["joints"][j]] = (kit["rest"][j] as Vector3) * float(_rest["hips"].y)
		ghost = Motion.new()
		ghost.setup("fox", _ghost_rest, {}, _rest["hips"].y)
		for side in ["L", "R"]:      # elbows bend back, knees forward
			_legs.append(["arm" + side, "fore" + side, "hand" + side, "paw" + side, "hand" + side, "paw" + side, -1.0])
			_legs.append(["thigh" + side, "shin" + side, "hock" + side, "foot" + side, "hock" + side, "foot" + side, 1.0])
	if spec.has("upright"):
		var mine := {}
		for j in _rest:
			_man_of[j] = j
		for j in MAN:
			for side in ["L", "R"]:
				_man_of[j.replace("%", side)] = MAN[j].replace("%", side)
		for j in _rest:
			if not j.begins_with("paw"):
				mine[_man_of[j]] = _rest[j]
		man = Motion.new()
		man.setup("human", mine, Person.AIMS, _rest["hips"].y)
	animate(0.0)
	_ground()

## Tip and raise the body so that hands and feet both touch the ground, standing.
func _ground() -> void:
	for i in (6 if KINDS[kind].has("upright") else 1):
		motion.lift = 0.0
		motion.twist = {"hips": Quaternion(Vector3.RIGHT, _tilt)}
		motion._place()
		var f := _low("foot")
		var h := _low("paw" if _rest.has("pawL") and _id.has("pawL") else "hand")
		if KINDS[kind].has("upright"):
			_tilt += atan2(f.y - h.y, absf(f.z - h.z) + 0.01) * 0.8
	motion.lift = 0.0 if ghost else _floor - _low("foot").y
	motion._place()
	_out = motion.x
	_write()

func _low(j: String) -> Vector3:
	var l: Vector3 = motion.x[j + "L"] * _rest[j + "L"]
	var r: Vector3 = motion.x[j + "R"] * _rest[j + "R"]
	return (l + r) * 0.5 - Vector3(0, absf(l.y - r.y) * 0.5, 0)

func act(c: String, o := {}) -> void:
	if dead:
		return
	if c.begins_with("man:"):
		_rear(c.substr(4), o)
	else:
		_up_for = 0.0
		motion.act(c, o)

func acting() -> String:
	return "man:" + man.acting() if _up_for > 0.0 else motion.acting()

func stop_act() -> void:
	_up_for = 0.0
	motion.stop_act()

## Jerk away from a hit on that side.
func flinch(left: bool) -> void:
	if not dead and acting() != "jump":
		act("wolf:Idle_HitReact_" + ("Left" if left else "Right"), {"rate": 1.4, "in": 0.06, "only": [] if walk < 0.5 else ["spine", "chest", "neck", "head"]})

func die() -> void:
	if man:
		var f: Array = FALLS[randi() % FALLS.size()]
		_rear(f[0], {"from": f[1], "rate": f[2], "hold": true, "in": 0.3})
	else:
		var d: Array = DEATHS[randi() % DEATHS.size()]
		motion.act(d[0], {"hold": true, "in": 0.12, "rate": d[1]})
	dead = true

func _rear(c: String, o: Dictionary) -> void:
	var from: float = o.get("from", 0.0)
	var rate: float = o.get("rate", 1.0)
	if _up < 0.01:               # nothing to go on from
		man.x = {}
		man._glide = 0.0
		man._act = {}
		man.lift = 0.0
	man.idle("zombie-idle")
	man.act(c, {"from": from, "to": o.get("to", man.length(c)), "rate": rate, "hold": true, "in": 0.0})
	_in = o.get("in", 0.2)
	_up_for = 1e9 if o.get("hold", false) else (float(o.get("to", man.length(c))) - from) / rate - 0.25

## Blend what it does as a beast with what it does as a man.
func _mix(delta: float) -> void:
	_out = motion.x
	if man == null:
		return
	_up_for = maxf(0.0, _up_for - delta)
	_up = move_toward(_up, 1.0 if _up_for > 0.0 else 0.0, delta / (_in if _up_for > 0.0 else 0.4))
	if _up <= 0.0:
		return
	man.step(delta)
	if dead:
		man.settle(delta, 0.1)
	var w := smoothstep(0.0, 1.0, _up)
	_out = {}
	var js: Array = motion.kit["joints"]
	for i in js.size():
		var j: String = js[i]
		var m: Transform3D = motion.x[j]
		var r: Vector3 = motion._rest[j]
		var p: int = motion.kit["parents"][i]
		var parent: String = js[p] if p >= 0 else ""
		var at: Vector3
		if p < 0:
			at = (m * r).lerp((man.x["hips"] as Transform3D) * r, w)
		else:
			at = (_out[parent] as Transform3D) * r
		var b := m.basis
		if _man_of.has(j) and man.x.has(_man_of[j]):
			b = Basis(m.basis.get_rotation_quaternion().slerp((man.x[_man_of[j]] as Transform3D).basis.get_rotation_quaternion(), w))
		elif p >= 0:
			b = (_out[parent] as Transform3D).basis
		_out[j] = Transform3D(b, at - b * r)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	_owed += delta
	if cam:
		var d := cam.global_position.distance_to(global_position)
		_skip += 1
		if d > 160.0 or not is_visible_in_tree() or (d > 45.0 and _skip % 3 != 0) or (d > 22.0 and _skip % 2 != 0):
			return
	animate(_owed)
	_owed = 0.0

func animate(delta: float) -> void:
	_t += delta
	var spec: Dictionary = KINDS[kind]
	if test_clip != "":
		motion.idle(test_clip)
		motion.t = fposmod(_t, motion.length(test_clip))
	elif walk > 0.15 and not dead:
		motion.go(spec["gaits"], walk)
	else:
		motion.idle(spec["idle"])
	var yaw := 0.0
	var pitch := 0.0
	if look != Vector3.INF and not dead:
		var l := global_transform.affine_inverse() * look - Vector3(0, _rest["head"].y, _rest["neck"].z)
		yaw = clampf(atan2(-l.x, -l.z), -0.9, 0.9)
		pitch = clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.5, 0.5)
	_yaw = lerpf(_yaw, yaw, clampf(delta * 5.0, 0.0, 1.0))
	_pitch = lerpf(_pitch, pitch, clampf(delta * 5.0, 0.0, 1.0))
	if dead:
		_tilt = lerpf(_tilt, 0.0, clampf(delta * 4.0, 0.0, 1.0))
	var q := Quaternion.from_euler(Vector3(_pitch * 0.5, _yaw * 0.5, 0))
	motion.twist = {"neck": q, "head": q, "hips": Quaternion(Vector3.RIGHT, _tilt)}
	if ghost:
		_sync()
		ghost.step(delta)
	motion.step(delta)
	if dead:
		motion.settle(delta, 0.17 * float(KINDS[kind]["reach"]))
	_mix(delta)
	if ghost:
		_reach()
	if _id.has("jaw"):
		_jaw()
	_write()

## The fox's mouth is open in its rest pose: what counts is how far it is from shut.
## A bark opens wider than the fox's yap.
func _jaw() -> void:
	var a := rad_to_deg((motion._cur[motion.kit["ids"]["jaw"]] as Quaternion).get_angle())
	var open := clampf(36.0 - a, 0.0, 38.0) * (1.6 if acting() == "bark" else 1.0)
	var head: Transform3D = _out["head"]
	var b := head.basis * Basis(Vector3.RIGHT, -deg_to_rad(minf(open, 40.0)))
	if _out == motion.x:
		_out = _out.duplicate()
	_out["jaw"] = Transform3D(b, head * (_rest["jaw"] as Vector3) - b * (_rest["jaw"] as Vector3))

## The unseen fox does exactly what the body does.
func _sync() -> void:
	for f in ["clip", "t", "rate", "_key", "_switch", "_cycle", "_speed", "_fed", "lift", "_fresh"]:
		ghost.set(f, motion.get(f))
	ghost._gaits = motion._gaits
	ghost._act = motion._act.duplicate()
	ghost.twist = motion.twist

static func _frame(along: Vector3, side: Vector3) -> Basis:
	var y := along.normalized()
	var x := (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))

## Each leg reaches for the fox's paw: where it is, and how its last bone is turned.
func _reach() -> void:
	_out = _out.duplicate()
	for leg in _legs:
		var a: String = leg[0]
		var b: String = leg[1]
		var c: String = leg[2]
		var tip: String = leg[3]
		var body: Transform3D = _out["chest" if a.begins_with("arm") else "hips"]
		var side := body.basis * Vector3.RIGHT
		var ahead := body.basis * Vector3.FORWARD
		var s: Vector3 = (_out[a] as Transform3D) * (_rest[a] as Vector3)
		var fox_tip: Vector3 = (ghost.x[leg[5]] as Transform3D) * (_ghost_rest[leg[5]] as Vector3)
		var to: Vector3 = _rest[tip] + fox_tip - (_ghost_rest[leg[5]] as Vector3)
		to.y = maxf(to.y, _floor) if not dead else to.y
		var last: Vector3 = _rest[tip] - _rest[c]
		var dir_c: Vector3 = (ghost.x[leg[4]] as Transform3D).basis * last
		var w := to - dir_c
		var la: float = (_rest[b] - _rest[a]).length()
		var lb: float = (_rest[c] - _rest[b]).length()
		var span := w - s
		var d := clampf(span.length(), absf(la - lb) + 0.01, la + lb - 0.005)
		var u := span.normalized()
		w = s + u * d
		var pole := ahead * float(leg[6])
		var v := (pole - u * pole.dot(u)).normalized()
		var ang := acos(clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0))
		var e := s + (u * cos(ang) + v * sin(ang)) * la
		for seg in [[a, b, s, e], [b, c, e, w], [c, tip, w, w + dir_c]]:
			var r0: Vector3 = _rest[seg[1]] - _rest[seg[0]]
			var rb := _frame(seg[3] - seg[2], side) * _frame(r0, Vector3.RIGHT).inverse()
			_out[seg[0]] = Transform3D(rb, (seg[2] as Vector3) - rb * (_rest[seg[0]] as Vector3))
		_out[tip] = _out[c]

func _write() -> void:
	for j in motion.kit["joints"]:
		if _id.has(j):
			skel.set_bone_global_pose(_id[j], _back * (_out[j] as Transform3D) * _to * skel.get_bone_global_rest(_id[j]))

func joint(j: String) -> Vector3:
	return global_transform * ((_out[j] as Transform3D) * (_rest[j] as Vector3))
