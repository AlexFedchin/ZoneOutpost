extends CharacterBody3D
## Night mutant. Follows the navmesh to the outpost, attacks whoever is near.

# push: how far a bullet throws it; wind: how long it draws back before a blow
const KINDS := {
	"dog":   {"hp": 60.0,  "speed": 6.2, "dmg": 9.0,  "reward": 40,  "label": "a mutant dog", "size": 0.8, "reach": 1.9, "push": 4.5, "wind": 0.32},
	"husk":  {"hp": 150.0, "speed": 3.4, "dmg": 16.0, "reward": 90,  "label": "a husk", "size": 1.0, "reach": 1.8, "push": 2.8, "wind": 0.5},
	"snork": {"hp": 110.0, "speed": 5.0, "dmg": 18.0, "reward": 120, "label": "a snork", "size": 1.0, "reach": 2.0, "push": 3.2, "wind": 0.42},
	"tushkano": {"hp": 26.0, "speed": 4.6, "dmg": 5.0, "reward": 20, "label": "a tushkano", "size": 1.0, "reach": 1.6, "push": 6.0, "wind": 0.38},
	"brute": {"hp": 520.0, "speed": 2.7, "dmg": 34.0, "reward": 300, "label": "a brute", "size": 1.6, "reach": 2.7, "push": 0.6, "wind": 0.75},
}
const HEAD := {"husk": 1.42, "brute": 2.2, "snork": 0.95}      # shots above this count double
const CHEST := {"dog": 0.42, "husk": 1.1, "snork": 0.6, "tushkano": 0.28, "brute": 1.7}      # where the aim goes
const GAP := 0.95                # nothing stands closer to you than this

var kind := "husk"
var hp := 100.0
var speed := 3.0
var dmg := 10.0
var reward := 50
var label := ""
var target: Node3D = null
var fleeing := false
var dead := false
var shelter := 0

var agent: NavigationAgent3D
var body: Node3D
var person: Person             # the rigged ones
var _modelled := false
var _stride := 0.0
var _leap := 3.0
var _hit_snd := 0.0
var _retarget := randf() * 0.6
var _repath := randf() * 0.5     # seconds until the route is worked out again (it is expensive)
var _goal := Vector3.INF         # where the present route leads
var _spot := Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))      # its own place at the camp
var _attack_cd := 0.0
var _phase := randf() * TAU
var _growl_cd := randf_range(3.0, 10.0)
var _flash := 0.0
var _mat: StandardMaterial3D
var _push := Vector3.ZERO        # thrown back by a bullet
var _stagger := 0.0
var _wind := 0.0                 # drawing back for a blow
var _rest := 0.0                 # and getting its balance back after one
var _leaping := false
var _stuck_t := 0.0
var _stuck_at := Vector3.INF
var _stuck_n := 0
var _detour := 0.0
var _detour_dir := Vector3.ZERO
var _bitten := false             # this leap has already hurt somebody
var _apart := Vector3.ZERO       # away from the others
var _apart_cd := randf() * 0.2
var _meshes: Array = []
static var _red: StandardMaterial3D

func setup(k: String) -> void:
	kind = k
	var d: Dictionary = KINDS[k]
	hp = d["hp"] * (1.0 + 0.12 * (Game.day - 1))
	speed = d["speed"]
	dmg = d["dmg"]
	reward = d["reward"]
	label = d["label"]

func _ready() -> void:
	add_to_group("monster")
	collision_layer = Game.LAYER_MONSTER
	collision_mask = Game.LAYER_WORLD
	var s: float = KINDS[kind]["size"]
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.32, 0.24, 0.22) if kind != "dog" else Color(0.28, 0.22, 0.18)
	_mat.roughness = 0.75
	body = Node3D.new()
	add_child(body)
	# the Sketchfab model, at the size it has before `body` is scaled
	if kind in ["husk", "snork"]:
		person = Person.make("snork" if kind == "snork" else "stzombie", "crawl" if kind == "snork" else "shamble", false)
		_modelled = true
		body.add_child(person)
	elif kind == "tushkano":
		_modelled = true
		_tushkano()
	var spec: Array = {"tushkano": ["", "z", 1.0], "snork": ["", "y", 1.0], "dog": ["zombiedog", "z", 2.0], "husk": ["zombie", "y", 1.85], "brute": ["brute", "y", 1.45]}[kind]
	var it: Dictionary = {"ok": true, "parts": []} if _modelled else Kit.item(spec[0], {"size": spec[2], "axis": spec[1], "yaw": 180.0, "moss": 0.0, "dirt": 0.7, "sat": 0.75, "bright": 0.8})
	_modelled = it["ok"]
	for p in it["parts"]:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.transform = p[1]
		body.add_child(mi)
	var cs := CollisionShape3D.new()
	if kind in ["dog", "tushkano"]:
		_part(Vector3(0, 0.55, 0), Vector3(0.45, 0.45, 1.2))
		_part(Vector3(0, 0.75, -0.75), Vector3(0.35, 0.35, 0.5))
		for x in [-0.15, 0.15]:
			_part(Vector3(x, 0.25, -0.45), Vector3(0.1, 0.5, 0.1))
			_part(Vector3(x, 0.25, 0.45), Vector3(0.1, 0.5, 0.1))
		_eyes(Vector3(0, 0.8, -1.0), 0.09)
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.6, 0.9, 1.6)
		cs.shape = sh
		cs.position.y = 0.45
	else:
		_part(Vector3(0, 1.1, 0.1), Vector3(0.6, 0.9, 0.4), Vector3(25, 0, 0))      # hunched torso
		_part(Vector3(0, 1.55, -0.25), Vector3(0.32, 0.36, 0.34))                    # head
		_part(Vector3(-0.42, 1.0, -0.25), Vector3(0.14, 0.95, 0.14), Vector3(-30, 0, 8))   # long arms
		_part(Vector3(0.42, 1.0, -0.25), Vector3(0.14, 0.95, 0.14), Vector3(-30, 0, -8))
		_part(Vector3(-0.17, 0.4, 0.15), Vector3(0.18, 0.8, 0.18))
		_part(Vector3(0.17, 0.4, 0.15), Vector3(0.18, 0.8, 0.18))
		_eyes(Vector3(0, 1.58, -0.43), 0.1)
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		cs.shape = cap
		cs.position.y = 0.9
	body.scale = Vector3.ONE * s
	cs.scale = Vector3.ONE * (s if kind != "tushkano" else 0.62)
	add_child(cs)

	_meshes = body.find_children("*", "MeshInstance3D", true, false)
	if _red == null:
		_red = StandardMaterial3D.new()
		_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_red.albedo_color = Color(0.6, 0.06, 0.03, 0.26)
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 1.0
	agent.target_desired_distance = 1.2
	agent.radius = 0.5
	add_child(agent)

func _part(p: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	if _modelled:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat
	mi.position = p
	mi.rotation_degrees = rot
	body.add_child(mi)

func _eyes(p: Vector3, r: float) -> void:
	if _modelled:
		return
	var em := Game.flat(Color(1.0, 0.25, 0.1), 0.3, 6.0)
	for x in [-1, 1]:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r * 0.5
		sm.height = r
		mi.mesh = sm
		mi.material_override = em
		mi.position = p + Vector3(x * r * 1.1, 0, 0)
		body.add_child(mi)

## A jumping rat-thing, from a skinned model in its rest pose.
func _tushkano() -> void:
	var n: Node3D = (load("res://assets/m/tushkano.glb") as PackedScene).instantiate()
	for a in n.find_children("*", "AnimationPlayer", true, false):
		a.get_parent().remove_child(a)
		a.free()
	body.add_child(n)
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	# stand it up by its bones: pelvis to head is forwards, feet are down
	var bone := func(part: String) -> Vector3:
		for i in sk.get_bone_count():
			if sk.get_bone_name(i).contains(part):
				return n.transform.affine_inverse() * (body.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_rest(i).origin)
		return Vector3.ZERO
	var hips: Vector3 = bone.call("pelvis")
	var foot: Vector3 = (bone.call("l_foot") + bone.call("r_foot")) * 0.5
	var head: Vector3 = bone.call("head")
	var up := Vector3.UP
	var fwd := (head - hips).slide(up).normalized()
	if fwd.length() < 0.5:
		fwd = Vector3.FORWARD
	var k := 0.78 / maxf(0.01, head.y - foot.y)
	var turn := Basis(Quaternion(fwd, Vector3.FORWARD))
	n.transform = Transform3D(turn.scaled(Vector3.ONE * k), -(turn * foot) * k + Vector3(0, 0.05, 0))
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func chest(k := 1.0) -> Vector3:
	return global_position + Vector3(0, CHEST[kind] * k, 0)

func hear_shot(_at: Vector3) -> void:
	pass

func hit(amount: float, by: Node, at := Vector3.INF, dir := Vector3.ZERO) -> void:
	if dead:
		return
	var head: bool = at != Vector3.INF and at.y - global_position.y > HEAD.get(kind, 99.0)
	if head:
		amount *= 2.0
	hp -= amount
	_show_hit(true)
	var d: Dictionary = KINDS[kind]
	if at != Vector3.INF:
		var mine := by == Game.player
		Fx.now.blood(at, dir, head or hp <= 0.0)
		Sfx.at("hit_body" if randf() < 0.6 else "imp_flesh", at, 2.0 if mine else -4.0, 9.0, 0.1)
		dir.y = 0.0
		_push = dir.normalized() * float(d["push"]) * clampf(amount / 34.0, 0.4, 2.0)
		if kind != "brute":
			_stagger = maxf(_stagger, 0.2 if amount < 50.0 else 0.4)
			_wind = 0.0            # a hit spoils its blow
		var tw := create_tween()
		tw.tween_property(body, "rotation:z", randf_range(0.12, 0.3) * (1.0 if randf() < 0.5 else -1.0) * minf(1.0, float(d["push"]) / 3.0), 0.05)
		tw.tween_property(body, "rotation:z", 0.0, 0.22)
	if hp > 0.0 and _hit_snd <= 0.0:
		_hit_snd = 0.4
		_voice("pain", 5.0)
	if by == Game.player:
		Sfx.fight()
		target = by
		Game.hit_marked.emit(hp <= 0.0, head)
		Sfx.ui("hit_mark", -15.0 if hp > 0.0 else -10.0)
		if head:
			Blackbox.count("headshots")
	if hp <= 0.0:
		_die(by, dir)

func _show_hit(on: bool) -> void:
	_flash = 0.07 if on else 0.0
	for m in _meshes:
		m.material_overlay = _red if on else null

## This kind's growl, shout, yelp or last breath.
func _voice(what: String, db: float, size := 9.0) -> void:
	var who := "rat" if kind == "tushkano" else kind
	if kind == "tushkano" and what == "pain":
		what = "idle"
	Sfx.at("%s_%s" % [who, what], global_position + Vector3(0, 1.0, 0), db - 5.0, size, 0.1)

func _die(by: Node, dir := Vector3.ZERO) -> void:
	dead = true
	_show_hit(false)
	Fx.now.pool(global_position, 1.1 if kind != "brute" else 2.0)
	_voice("die", 6.0)
	Sfx.at("bodyfall", global_position, 0.0 if kind != "tushkano" else -12.0, 6.0, 0.1, 0.8 if kind == "brute" else 1.0)
	remove_from_group("monster")
	Game.monsters.erase(self)
	collision_layer = 0
	if by == Game.player:
		Game.kills_tonight += 1
		Game.total_kills += 1
		Game.add_money(reward, "for " + label)
		get_parent().on_player_kill(self)
	elif by and "npc_name" in by:
		Game.npc_kills_tonight += 1
	Blackbox.note("kill", {"kind": kind, "by": "player" if by == Game.player else (by.npc_name if by and "npc_name" in by else "?"), "dist": int(global_position.distance_to(Game.player.global_position)) if Game.player else 0})
	# thrown back, and down to the ground if it was in the air
	var fall := global_position + dir.normalized() * minf(1.2, float(KINDS[kind]["push"]) * 0.22)
	if fall.y > -1.0 and "world" in get_parent():
		fall.y = minf(fall.y, get_parent().world.ground.at(fall.x, fall.z) + 0.02) if fall.y < 3.0 else fall.y
	create_tween().tween_property(self, "global_position", fall, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var tw := create_tween()
	if person:
		person.walk = 0.0
		person.pose = "dead"
		tw.tween_interval(0.35)
	else:
		tw.tween_property(body, "rotation:z", PI / 2, 0.35)
	tw.tween_property(body, "position:y", -0.3, 1.5).set_delay(3.0)
	tw.tween_callback(queue_free)

func _pick_target() -> void:
	var best: Node3D = null
	var best_d := 22.0
	var p := Game.player
	if p and not p.dead and p.global_position.y > -1.5:      # not down in the bunker
		var d := global_position.distance_to(p.global_position)
		if d < best_d:
			best = p
			best_d = d
	for n in Game.npcs:
		if is_instance_valid(n) and n.alive and not n.is_trader and n.global_position.y > -1.5:
			var d := global_position.distance_to(n.global_position)
			if d < best_d * 0.7:
				best = n
				best_d = d
	target = best

func _physics_process(delta: float) -> void:
	if dead:
		return
	_attack_cd -= delta
	_retarget -= delta
	_growl_cd -= delta
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_show_hit(false)
	_hit_snd = maxf(0.0, _hit_snd - delta)
	_leap -= delta
	if _growl_cd <= 0.0:
		_growl_cd = randf_range(6.0, 14.0) if target == null else randf_range(2.0, 4.5)
		if kind == "dog" and target == null and randf() < 0.3:
			Sfx.at("dog_howl", global_position, -4.0, 16.0)
		else:
			_voice("idle", 3.0, 14.0)

	var goal := Vector3.ZERO
	if fleeing:
		goal = global_position.normalized() * 260.0
		if global_position.length() > 185.0:
			Game.monsters.erase(self)
			queue_free()
			return
	else:
		if _retarget <= 0.0:
			_retarget = 0.6
			_pick_target()
		if target and is_instance_valid(target) and not ("dead" in target and target.dead) and not ("alive" in target and not target.alive) and target.global_position.y > -1.5:
			goal = target.global_position
		else:
			target = null
			goal = Game.camp + _spot
	_repath -= delta
	var off := goal.distance_to(_goal)
	if _goal == Vector3.INF or _repath <= 0.0 and off > 0.7:
		_goal = goal
		agent.target_position = goal
		_repath = clampf(goal.distance_to(global_position) * 0.04, 0.35, 2.0) * randf_range(0.85, 1.15)
	var next := agent.get_next_path_position()
	if agent.is_navigation_finished() or next.distance_to(global_position) < 0.05:
		next = goal
	var to := next - global_position
	to.y = 0.0
	var dist_goal := Vector2(goal.x - global_position.x, goal.z - global_position.z).length()

	var d: Dictionary = KINDS[kind]
	var reach: float = d["reach"]
	var at_you := not fleeing and target != null
	var still := Vector3(0, velocity.y, 0)
	_stagger -= delta
	_push = _push.lerp(Vector3.ZERO, clampf(delta * 7.0, 0.0, 1.0))
	if _leaping:                       # in the air: nothing to steer with
		if at_you and not _bitten and dist_goal < 1.5 and absf(goal.y - global_position.y) < 1.8:
			_bitten = true
			_bite()
		if is_on_floor() and velocity.y <= 0.0:
			_leaping = false
			_rest = 0.6
	elif _stagger > 0.0:
		velocity = still
	elif _wind > 0.0:                  # drawing back: your chance to step away
		velocity = still
		_wind -= delta
		if _wind <= 0.0:
			_attack_cd = 0.5
			_rest = 0.55
			body.position.z = -0.35
			create_tween().tween_property(body, "position:z", 0.0, 0.25)
			if at_you and dist_goal < reach + 0.45:
				_bite()
	elif _rest > 0.0:
		_rest -= delta
		velocity = still
	elif at_you and dist_goal < reach:
		velocity = still
		if _attack_cd <= 0.0:
			_wind = d["wind"]
			_voice("attack", 4.0)
			if person:
				person.strike = 0.0
				var tw := create_tween()
				tw.tween_property(person, "strike", 1.0, _wind)
				tw.tween_property(person, "strike", 0.0, 0.5)
			else:
				create_tween().tween_property(body, "position:z", 0.25, _wind)
	elif not fleeing and target == null and dist_goal < 4.0:
		velocity = still
		if _attack_cd <= 0.0:
			_attack_cd = 1.4
			_voice("attack", 0.0)
			Sfx.at(["barricade", "imp_wood", "imp_metal"][randi() % 3], global_position, 0.0, 12.0)
			get_parent().damage_base(dmg * 0.6, label)
	else:
		var v := to.normalized() * speed * (1.25 if fleeing else 1.0)
		velocity.x = v.x
		velocity.z = v.z
		# caught on something: go round it for a moment, and over it
		_stuck_t += delta
		if _stuck_t > 1.5:
			if global_position.distance_to(_stuck_at) < 0.7:
				_detour = 0.9
				_detour_dir = v.rotated(Vector3.UP, 1.3 if randf() < 0.5 else -1.3)
				_stuck_n += 1
				if _stuck_n > 4:             # hopeless: put it on the path ahead
					_stuck_n = 0
					global_position = next + Vector3(0, 0.3, 0)
			else:
				_stuck_n = 0
			_stuck_t = 0.0
			_stuck_at = global_position
		if _detour > 0.0:
			_detour -= delta
			velocity.x = _detour_dir.x
			velocity.z = _detour_dir.z
	if not is_on_floor():
		velocity.y -= 12.0 * delta
	elif not _leaping:
		velocity.y = 0.0
		# snorks and tushkanos spring at where you are now
		if kind in ["snork", "tushkano"] and at_you and _leap <= 0.0 and _wind <= 0.0 and _rest <= 0.0 and _stagger <= 0.0 and dist_goal < 8.0 and dist_goal > 3.5:
			_leap = randf_range(4.0, 7.0)
			_leaping = true
			_bitten = false
			velocity = to.normalized() * minf(dist_goal * 1.5, 8.0) + Vector3(0, 4.2, 0)
			_voice("attack", 4.0)
	# keep clear of the player's feet, and of one another
	var shove := _push
	var pl := Game.player
	if pl and not _leaping:
		var away := global_position - pl.global_position
		away.y = 0.0
		var min_gap := GAP + (0.5 if kind == "brute" else 0.0)
		if away.length() < min_gap:
			shove += (away.normalized() if away.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, _phase)) * 5.0
	_apart_cd -= delta
	if _apart_cd <= 0.0:
		_apart_cd = 0.2
		_apart = Vector3.ZERO
		for m in Game.monsters:
			if m != self and is_instance_valid(m):
				var o: Vector3 = global_position - m.global_position
				o.y = 0.0
				if o.length() < 1.3 and o.length() > 0.01:
					_apart += o.normalized() * (1.3 - o.length()) * 2.0
	if not _leaping:
		shove += _apart
	var own := velocity
	velocity += shove
	move_and_slide()
	velocity.x = own.x
	velocity.z = own.z

	var flat := Vector2(velocity.x, velocity.z)
	if at_you and flat.length() <= 0.2:      # face whoever it is about to hit
		rotation.y = lerp_angle(rotation.y, atan2(global_position.x - goal.x, global_position.z - goal.z), clampf(delta * 6.0, 0.0, 1.0))
	if flat.length() > 0.2:
		var yaw := atan2(-velocity.x, -velocity.z)
		rotation.y = lerp_angle(rotation.y, yaw, delta * 8.0)
		_stride += delta * flat.length()
		if _stride > (2.2 if kind in ["dog", "snork", "tushkano"] else 1.4):
			_stride = 0.0
			if kind == "brute":
				Sfx.at("thump", global_position, -6.0, 7.0, 0.1, 0.8)
			else:
				Sfx.at(Sfx.surface(global_position, false), global_position, -5.0, 3.5, 0.1, 0.9)
		if person == null:
			_phase += delta * flat.length() * 2.2
			body.position.y = absf(sin(_phase)) * (0.08 if kind != "tushkano" else 0.3)
			body.rotation.x = sin(_phase * 0.5) * 0.06
	if person:
		person.walk = flat.length()

func _bite() -> void:
	if target == null or not is_instance_valid(target) or not target.has_method("hurt"):
		return
	if target == Game.player:
		target.hurt(dmg, label, global_position)
	else:
		target.hurt(dmg * 0.4, label)       # they wear armour, and fight back
		Fx.now.blood(target.global_position + Vector3(0, 1.1, 0), (target.global_position - global_position).normalized())
		Sfx.at("claw", target.global_position + Vector3(0, 1, 0), 0.0, 8.0)
