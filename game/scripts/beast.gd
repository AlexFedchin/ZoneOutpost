class_name Beast
extends Node3D
## A four-legged mutant: a rigged model that plays the fox clips, whatever its
## skeleton. Stands on the origin, faces -Z. Set `walk`; call `act()`.

# model, its bones ($ = l/r, % = L/R), length of the body from hips to head in metres
const KINDS := {
	# dog.glb is zombiedog.glb with the skeleton from dev/anim/rig_dog.py ("zombiedog" in CREDITS)
	"dog": {"file": "dog", "reach": 1.02, "bones": {"hips": "hips", "spine": "spine", "chest": "chest", "neck": "neck", "head": "head", "tail1": "tail1", "tail2": "tail2", "tail3": "tail3",
		"arm%": "arm%", "fore%": "fore%", "hand%": "hand%", "paw%": "paw%", "thigh%": "thigh%", "shin%": "shin%", "hock%": "hock%", "foot%": "foot%"},
		"idle": "idle-alert", "gaits": ["walk", "trot", "run"]},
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
var motion := Motion.new()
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
	var up: Vector3 = (r["thighL"] + r["thighR"] - r["footL"] - r["footR"]) * 0.5
	var au := up.abs().max_axis_index()
	var u := Vector3.ZERO
	u[au] = signf(up[au])
	rt = (rt - u * rt.dot(u)).normalized()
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
	motion.lift = _floor - _low("foot").y
	motion._place()
	_write()

func _low(j: String) -> Vector3:
	var l: Vector3 = motion.x[j + "L"] * _rest[j + "L"]
	var r: Vector3 = motion.x[j + "R"] * _rest[j + "R"]
	return (l + r) * 0.5 - Vector3(0, absf(l.y - r.y) * 0.5, 0)

func act(c: String, o := {}) -> void:
	if not dead:
		motion.act(c, o)

func die() -> void:
	motion.act("death", {"hold": true, "in": 0.1, "rate": 1.1})
	dead = true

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
	motion.step(delta)
	if dead:
		motion.settle(delta, 0.17 * float(KINDS[kind]["reach"]))
	_write()

func _write() -> void:
	for j in motion.kit["joints"]:
		if _id.has(j):
			skel.set_bone_global_pose(_id[j], _back * (motion.x[j] as Transform3D) * _to * skel.get_bone_global_rest(_id[j]))

func joint(j: String) -> Vector3:
	return global_transform * ((motion.x[j] as Transform3D) * (_rest[j] as Vector3))
