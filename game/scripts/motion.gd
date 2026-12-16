class_name Motion
extends RefCounted
## Plays the clips baked by dev/anim/bake.py on any skeleton, and never jumps:
## whenever the source of the movement changes, what was on screen glides into
## the new movement, keeping its speed (inertial blending).
##
## Each frame: choose with idle() / go() / feed(), then step(), then read `x`
## (joint -> rigid move from the model's rest pose, in the body's own space).

static var _sets := {}

var kit: Dictionary            # joints, parents, rest, clips, q, hip
var x := {}                    # joint -> Transform3D
var height := 1.0              # of the hips, standing
var ease_time := 0.13          # how fast one movement turns into another (half-life)
var twist := {}                # joint -> extra Quaternion this frame (looking around)
var lift := 0.0                # raises the whole body
var clip := ""                 # what plays now
var t := 0.0                   # and where it is, in seconds
var rate := 1.0

var _rest := {}                # joint -> position in the model's rest pose
var _fix: Array[Quaternion] = []       # the model's rest pose -> the clips' rest pose
var _unfix: Array[Quaternion] = []
var _cur: Array[Quaternion] = []
var _hip := Vector3.ZERO       # shift from standing, in metres
var _shown: Array[Quaternion] = []
var _before: Array[Quaternion] = []
var _shown_hip := Vector3.ZERO
var _before_hip := Vector3.ZERO
var _dt := 0.016
var _off: PackedVector3Array = []      # what is left of the old movement: turns, and their speed
var _vel: PackedVector3Array = []
var _off_hip := Vector3.ZERO
var _vel_hip := Vector3.ZERO
var _glide := 0.0              # seconds of blending left
var _key := ""
var _switch := true
var _cycle := randf()          # place in the stride
var _gaits: Array = []
var _speed := 0.0
var _fed := false
var _act := {}                 # the one-off playing over everything
var _fresh := false

static func load_set(kind: String) -> Dictionary:
	if _sets.has(kind):
		return _sets[kind]
	var raw := FileAccess.get_file_as_bytes("res://assets/anim/%s.bin" % kind)
	var n := raw.decode_u32(0)
	var k: Dictionary = JSON.parse_string(raw.slice(4, 4 + n).get_string_from_utf8())
	var js: Array = k["joints"]
	var w := js.size() * 4 + 3
	var q: Array[Quaternion] = []
	var hip := PackedVector3Array()
	var total := (raw.size() - 4 - n) / 2 / w
	q.resize(total * js.size())
	for f in total:
		var o := 4 + n + f * w * 2
		for j in js.size():
			var p := o + j * 8
			q[f * js.size() + j] = Quaternion(raw.decode_s16(p), raw.decode_s16(p + 2), raw.decode_s16(p + 4), raw.decode_s16(p + 6)).normalized()
		var h := o + js.size() * 8
		hip.append(Vector3(raw.decode_s16(h), raw.decode_s16(h + 2), raw.decode_s16(h + 4)) * (4.0 / 32767.0))
	k["q"] = q
	k["hip"] = hip
	var rest: Array[Vector3] = []
	for v in k["rest"]:
		rest.append(Vector3(v[0], v[1], v[2]))
	k["rest"] = rest
	var ids := {}
	for j in js.size():
		ids[js[j]] = j
	k["ids"] = ids
	for c in k["clips"].values():
		c["n"] = int(c["n"])
		c["at"] = int(c["at"])
	_sets[kind] = k
	return k

## `aims`: joint -> [from, to], the part of the body that shows which way the
## joint points. The model's is turned to match the clips'. `turns`: joint ->
## a Quaternion to use instead.
func setup(kind: String, rest: Dictionary, aims: Dictionary, stand: float, turns := {}) -> void:
	kit = load_set(kind)
	_rest = rest
	height = stand
	var n: int = kit["joints"].size()
	var src: Array[Vector3] = kit["rest"]
	for j in n:
		var name: String = kit["joints"][j]
		var f := Quaternion.IDENTITY
		if turns.has(name):
			f = turns[name]
		elif aims.has(name):
			var a: Array = aims[name]
			if rest.has(a[0]) and rest.has(a[1]):
				var mine: Vector3 = rest[a[1]] - rest[a[0]]
				var theirs: Vector3 = src[kit["ids"][a[1]]] - src[kit["ids"][a[0]]]
				if a.size() > 2:            # feet: only the direction over the ground
					mine.y = 0.0
					theirs.y = 0.0
				if mine.length() > 0.001 and theirs.length() > 0.001:
					f = Quaternion(mine.normalized(), theirs.normalized())
		_fix.append(f)
		_unfix.append(f.inverse())
		_cur.append(Quaternion.IDENTITY)
		_shown.append(Quaternion.IDENTITY)
		_before.append(Quaternion.IDENTITY)
	_off.resize(n)
	_vel.resize(n)
	if _rest.has("hips"):
		for name in kit["joints"]:         # a joint the model lacks follows its parent
			if not _rest.has(name):
				_rest[name] = _rest[kit["joints"][kit["parents"][kit["ids"][name]]]]

func has(c: String) -> bool:
	return kit["clips"].has(c)

func length(c: String) -> float:
	return kit["clips"][c]["dur"]

# --------------------------------------------------------- what to do
## Play this clip from now on.
func idle(c: String, speed := 1.0) -> void:
	rate = speed
	if _key != c:
		_key = c
		clip = c
		t = randf() * length(c) if kit["clips"][c]["loop"] else 0.0
		_switch = true
	_fed = false
	_gaits = []

## Walk or run at `speed` metres a second (negative: backwards), mixing these
## clips. They share one stride, so a walk grows into a run.
func go(clips: Array, speed: float) -> void:
	var k: String = clips[0] + "+"
	if _key != k:
		if not _key.ends_with("+"):
			_cycle = 0.0 if randf() < 0.5 else 0.5
		_key = k
		_switch = true
	_gaits = clips
	_speed = speed
	_fed = false

## Use a pose worked out elsewhere: joint -> Transform3D, like `x`.
func feed(key: String, pose: Dictionary, jump := true) -> void:
	if _key != key:
		_key = key
		_switch = _switch or jump
	_fed = true
	_gaits = []
	var g: Array[Quaternion] = []
	var js: Array = kit["joints"]
	var ps: Array = kit["parents"]
	for j in js.size():
		var p: int = ps[j]
		var q: Quaternion = (pose[js[j]] as Transform3D).basis.get_rotation_quaternion() * _unfix[j] if pose.has(js[j]) else g[p]
		g.append(q)
		_cur[j] = q if p < 0 else g[p].inverse() * q
	_hip = (pose["hips"] as Transform3D) * (_rest["hips"] as Vector3) - _home()

## Once, over whatever else is going on. `only`: the joints it moves (all if
## empty). `hold`: stay in the last frame. `hop`: how high it jumps, 1 as recorded.
## `back`: played backwards, from `to` down to `from` (getting up out of a kneel).
func act(c: String, o := {}) -> void:
	if not has(c):
		return
	if not _act.is_empty():
		_switch = true
	_act = {"clip": c, "t": o.get("from", 0.0), "to": o.get("to", length(c)), "rate": o.get("rate", 1.0), "in": o.get("in", 0.14), "out": o.get("out", 0.28),
		"only": o.get("only", []), "hold": o.get("hold", false), "age": 0.0, "w": o.get("weight", 1.0), "flat": o.get("flat", false), "hop": o.get("hop", 1.0),
		"back": o.get("back", false), "from0": o.get("from", 0.0)}

func acting() -> String:
	return _act.get("clip", "")

func stop_act() -> void:
	if not _act.is_empty():
		_act = {}
		_switch = true

func blend_now() -> void:
	_switch = true

## A cut in a film: the next frame starts clean, with nothing carried over from before.
func cut() -> void:
	_fresh = true
	_glide = 0.0

# --------------------------------------------------------- doing it
func _home() -> Vector3:
	return Vector3((_rest["hips"] as Vector3).x, height, (_rest["hips"] as Vector3).z)

func _sample(c: String, at: float, out: Array[Quaternion]) -> Vector3:
	var d: Dictionary = kit["clips"][c]
	var n: int = d["n"]
	var f := at / float(d["dur"]) * (n - 1)
	f = fposmod(f, n - 1) if d["loop"] else clampf(f, 0.0, n - 1.001)
	var i := int(f)
	var u := f - i
	var w := _cur.size()
	var a: int = (d["at"] + i) * w
	var q: Array[Quaternion] = kit["q"]
	for j in w:
		out[j] = q[a + j].slerp(q[a + w + j], u)
	var h: PackedVector3Array = kit["hip"]
	return h[d["at"] + i].lerp(h[d["at"] + i + 1], u) * height

var _tmp: Array[Quaternion] = []

func _move(dt: float) -> void:
	if _tmp.is_empty():
		_tmp = _cur.duplicate()
	if not _gaits.is_empty():
		var v := absf(_speed)
		var i := 0
		while i < _gaits.size() - 2 and v > pace(_gaits[i + 1]):
			i += 1
		var a: String = _gaits[i]
		var b: String = _gaits[mini(i + 1, _gaits.size() - 1)]
		var w := clampf(inverse_lerp(pace(a), pace(b), v), 0.0, 1.0) if a != b else 0.0
		var per := lerpf(length(a), length(b), w)
		_cycle = fposmod(_cycle + dt / per * clampf(v / lerpf(pace(a), pace(b), w), 0.45, 2.2) * signf(_speed), 1.0)
		clip = a if w < 0.5 else b
		t = _cycle * length(clip)
		_hip = _sample(a, _cycle * length(a), _cur)
		if w > 0.0:
			_hip = _hip.lerp(_sample(b, _cycle * length(b), _tmp), w)
			for j in _cur.size():
				_cur[j] = _cur[j].slerp(_tmp[j], w)
	elif not _fed:
		t += dt * rate
		_hip = _sample(clip, t, _cur)
	if not _act.is_empty():
		_act["t"] += dt * float(_act["rate"])
		_act["age"] += dt
		var left: float = (float(_act["to"]) - float(_act["t"])) / maxf(0.01, _act["rate"])
		if left <= 0.0 and not _act["hold"]:
			_act = {}
		else:
			var w2 := smoothstep(0.0, _act["in"], _act["age"]) if _act["in"] > 0.0 else 1.0
			if not _act["hold"]:
				w2 = minf(w2, smoothstep(0.0, _act["out"], left))
			w2 *= float(_act["w"])
			var at: float = minf(_act["t"], _act["to"])
			if _act["back"]:
				at = float(_act["to"]) + float(_act["from0"]) - at
			var h := _sample(_act["clip"], at, _tmp)
			if h.y > 0.0:
				h.y *= float(_act["hop"])
			if (_act["only"] as Array).is_empty():
				if not _act["flat"]:       # flat: something else moves the body through the air
					_hip = _hip.lerp(h, w2)
				for j in _cur.size():
					_cur[j] = _cur[j].slerp(_tmp[j], w2)
			else:
				for n in _act["only"]:
					var j: int = kit["ids"][n]
					_cur[j] = _cur[j].slerp(_tmp[j], w2)

## The speed, in metres a second, at which this walk doesn't slide.
func pace(c: String) -> float:
	return float(kit["clips"][c].get("speed", 1.0)) * height

static func _turn(q: Quaternion) -> Vector3:       # a turn as axis * angle
	if q.w < 0.0:
		q = -q
	var s := Vector3(q.x, q.y, q.z)
	var l := s.length()
	return s * 2.0 if l < 0.0001 else s * (2.0 * atan2(l, q.w) / l)

static func _quat(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 0.00001 else Quaternion.IDENTITY

func step(dt: float) -> void:
	var first := x.is_empty() or _fresh
	_fresh = false
	var n := _cur.size()
	_move(dt)
	if _switch and not first:
		# how the new movement goes on from here, to find the difference in speed
		_glide = ease_time * 8.0
		for j in n:
			_off[j] = _turn((_shown[j] * _cur[j].inverse()).normalized())
			_vel[j] = (_turn((_shown[j] * _before[j].inverse()).normalized()) / maxf(_dt, 0.004)).limit_length(5.0)
		_off_hip = _shown_hip - _hip
		_vel_hip = ((_shown_hip - _before_hip) / maxf(_dt, 0.004)).limit_length(2.0)
	_switch = false
	if _glide > 0.0:
		_glide -= dt
		var y := 0.6931 * 2.0 / ease_time
		var e := exp(-y * dt)
		for j in n:
			var k := _vel[j] + _off[j] * y
			_off[j] = (_off[j] + k * dt) * e
			_vel[j] = (_vel[j] - k * y * dt) * e
			_cur[j] = _quat(_off[j]) * _cur[j]
		var kh := _vel_hip + _off_hip * y
		_off_hip = (_off_hip + kh * dt) * e
		_vel_hip = (_vel_hip - kh * y * dt) * e
		_hip += _off_hip
	if dt > 0.0:
		_dt = dt
		_before = _shown.duplicate()
		_before_hip = _shown_hip
		_shown = _cur.duplicate()
		_shown_hip = _hip
	if first:
		_before = _cur.duplicate()
		_shown = _cur.duplicate()
		_before_hip = _hip
		_shown_hip = _hip
	_place()

## A body that falls must end up lying on the ground, whatever its size: call
## this each frame after step(). `thick`: from the spine to the skin.
func settle(dt: float, thick: float) -> void:
	var low := INF
	for j in kit["joints"]:
		var trunk: bool = j in ["hips", "spine", "chest", "neck", "head"]
		low = minf(low, ((x[j] as Transform3D) * (_rest[j] as Vector3)).y - thick * (1.0 if trunk else 0.35))
	# up at once if it sinks in; down only when the fall is over
	var over: bool = _act.is_empty() or float(_act["t"]) > float(_act["to"]) * 0.6
	if low < 0.0 or over:
		lift -= low * clampf(dt * (14.0 if low < 0.0 else 7.0), 0.0, 1.0)

func _place() -> void:
	var js: Array = kit["joints"]
	var ps: Array = kit["parents"]
	var g: Array[Quaternion] = []
	for j in js.size():
		var name: String = js[j]
		var p: int = ps[j]
		var q := _cur[j]
		if twist.has(name):
			q = (twist[name] as Quaternion) * q
		if p >= 0:
			q = g[p] * q
		g.append(q)
		var b := Basis(q * _fix[j])
		var r: Vector3 = _rest[name]
		var at: Vector3 = (x[js[p]] as Transform3D) * r if p >= 0 else _home() + _hip + Vector3(0, lift, 0)
		x[name] = Transform3D(b, at - b * r)
