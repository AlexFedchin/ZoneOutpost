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
# its attacks: the clip, where in it to start, when the blow lands, where to stop; and how far it lunges
const BITES := [["wolf:Attack", 0.05, 0.42, 1.33, 0.4], ["infernal:Attack(2)", 0.12, 0.5, 0.85, 0.35], ["infernal:Attack(3)_1", 0.08, 0.62, 1.17, 0.5]]
const BLOW := {"dog": BITES, "tushkano": BITES,
	"snork": [["man:zombie-scratch", 0.2, 0.66, 1.3, 0.75], ["man:two-handed-overhead-slam", 0.1, 0.55, 1.0, 0.75], ["infernal:Attack(3)_1", 0.08, 0.62, 1.17, 0.5]],
	"husk": [["zombie-scratch", 0.0, 0.5, 1.75, 0.0]], "brute": [["two-handed-overhead-slam", 0.0, 0.55, 9.0, 0.0]]}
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
var rig: Node3D                # a Person or a Beast
var _stride := 0.0
var _leap := 3.0
var _hit_snd := 0.0
var _bled := Vector3.INF          # where it last dripped
var _blow := ""                 # the attack it is making, or made last
var _lunge: Tween
var _whole := 1.0               # its health when unhurt
var _retarget := randf() * 0.6
var _repath := randf() * 0.5     # seconds until the route is worked out again (it is expensive)
var _goal := Vector3.INF         # where the present route leads
var _spot := Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))      # its own place at the camp
var _attack_cd := 0.0
var _phase := randf() * TAU
var _growl_cd := randf_range(3.0, 10.0)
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

func setup(k: String) -> void:
	kind = k
	var d: Dictionary = KINDS[k]
	hp = d["hp"] * (1.0 + 0.12 * (Game.day - 1))
	_whole = hp
	speed = d["speed"]
	dmg = d["dmg"]
	reward = d["reward"]
	label = d["label"]

func _ready() -> void:
	add_to_group("monster")
	collision_layer = Game.LAYER_MONSTER
	collision_mask = Game.LAYER_WORLD
	var s: float = KINDS[kind]["size"]
	body = Node3D.new()
	add_child(body)
	match kind:
		"husk": rig = Person.make("stzombie", "shamble", false)
		"brute": rig = Person.make("brute", "brute", false)
		_: rig = Beast.make(kind)
	body.add_child(rig)
	var cs := CollisionShape3D.new()
	if kind in ["dog", "tushkano"]:
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.6, 0.9, 1.6)
		cs.shape = sh
		cs.position.y = 0.45
	else:
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		cs.shape = cap
		cs.position.y = 0.9
	body.scale = Vector3.ONE * s
	cs.scale = Vector3.ONE * (s if kind != "tushkano" else 0.62)
	add_child(cs)

	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 1.0
	agent.target_desired_distance = 1.2
	agent.radius = 0.5
	add_child(agent)

func hear_shot(_at: Vector3) -> void:
	pass

func hit(amount: float, by: Node, at := Vector3.INF, dir := Vector3.ZERO) -> void:
	if dead:
		return
	var head: bool = at != Vector3.INF and at.y - global_position.y > HEAD.get(kind, 99.0)
	if head:
		amount *= 2.0
	hp -= amount
	var d: Dictionary = KINDS[kind]
	if at != Vector3.INF:
		var mine := by == Game.player
		Fx.now.blood(at, dir, head or hp <= 0.0)
		Sfx.at("hit_body" if randf() < 0.6 else "imp_flesh", at, 2.0 if mine else -4.0, 9.0, 0.1)
		if head:
			Sfx.at("head_gore", at, 3.0 if mine else -3.0, 12.0, 0.05)
		dir.y = 0.0
		_push = dir.normalized() * float(d["push"]) * clampf(amount / 34.0, 0.4, 2.0)
		if kind != "brute":
			_stagger = maxf(_stagger, 0.2 if amount < 50.0 else 0.4)
			_wind = 0.0            # a hit spoils its blow
		var tw := create_tween()
		tw.tween_property(body, "rotation:z", randf_range(0.12, 0.3) * (1.0 if randf() < 0.5 else -1.0) * minf(1.0, float(d["push"]) / 3.0), 0.05)
		tw.tween_property(body, "rotation:z", 0.0, 0.22)
		if hp > 0.0 and rig is Person:
			rig.flinch(head, 0.5 if kind == "brute" else 1.0)
		elif hp > 0.0 and not _leaping:
			rig.flinch(dir.dot(global_basis.x) > 0.0)
			if _lunge:
				_lunge.kill()
				_lunge = create_tween()
				_lunge.tween_property(rig, "position:z", 0.0, 0.2)
	if hp > 0.0 and _hit_snd <= 0.0:
		_hit_snd = 0.4
		_voice("pain", 5.0)
	if by == Game.player:
		Sfx.fight()
		target = by
		Game.hit_marked.emit(hp <= 0.0, head)
		if head:
			Sfx.ui("hit_head", -9.0)
		else:
			Sfx.ui("hit_mark", -15.0 if hp > 0.0 else -10.0)
		if head:
			Blackbox.count("headshots")
	if hp <= 0.0:
		_die(by, dir)

## This kind's growl, shout, yelp or last breath.
func _voice(what: String, db: float, size := 9.0) -> void:
	var who := "rat" if kind == "tushkano" else kind
	if kind == "tushkano" and what == "pain":
		what = "idle"
	Sfx.at("%s_%s" % [who, what], global_position + Vector3(0, 1.0, 0), db - 5.0, size, 0.1)

func _die(by: Node, dir := Vector3.ZERO) -> void:
	dead = true
	_voice("die", 6.0)
	Sfx.at("bodyfall", global_position, 0.0 if kind != "tushkano" else -12.0, 6.0, 0.1, 0.8 if kind == "brute" else 1.0)
	remove_from_group("monster")
	Game.monsters.erase(self)
	collision_layer = 0
	if by == Game.player:
		Game.kills_tonight += 1
		Game.total_kills += 1
		get_parent().on_player_kill(self)
	elif by and "npc_name" in by:
		Game.npc_kills_tonight += 1
	Blackbox.note("kill", {"kind": kind, "by": "player" if by == Game.player else (by.npc_name if by and "npc_name" in by else "?"), "dist": int(global_position.distance_to(Game.player.global_position)) if Game.player else 0})
	# thrown back, and down to the ground if it was in the air
	var fall := global_position + dir.normalized() * minf(1.2, float(KINDS[kind]["push"]) * 0.22)
	if fall.y > -1.0 and "world" in get_parent():
		fall.y = minf(fall.y, get_parent().world.ground.at(fall.x, fall.z) + 0.02) if fall.y < 3.0 else fall.y
	Fx.now.pool(fall, {"brute": 2.0, "tushkano": 0.6}.get(kind, 1.2))
	create_tween().tween_property(self, "global_position", fall, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var tw := create_tween()
	rig.walk = 0.0
	rig.look = Vector3.INF
	if rig is Person:
		rig.pose = "dead"
	else:
		rig.die()
	tw.tween_interval(5.0)
	tw.tween_callback(_lie)
	_to_point_at()
	Game.bodies.append(self)
	if Game.bodies.size() > 45:          # too many: the oldest one rots away
		Game.bodies[0].vanish()

# ------------------------------------------------------------ dead
var left := true                 # there is still something to cut off

## Dead and still: it costs nothing more.
func _lie() -> void:
	set_physics_process(false)
	set_process(false)
	agent.process_mode = Node.PROCESS_MODE_DISABLED
	rig.process_mode = Node.PROCESS_MODE_DISABLED

## Nothing bumps into it any more, but you can point at it.
func _to_point_at() -> void:
	for c in get_children():
		if c is CollisionShape3D:
			c.queue_free()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	var s: float = {"brute": 1.5, "tushkano": 0.6}.get(kind, 1.0)
	sh.size = Vector3(1.5, 0.8, 1.5) * s
	cs.shape = sh
	cs.position = Vector3(0, 0.35 * s, 0.3 * s if rig is Person else 0.0)
	add_child(cs)
	collision_layer = Game.LAYER_BODY
	collision_mask = 0

func middle() -> Vector3:
	return global_position + Vector3(0, 0.25, 0)

func prompt() -> String:
	return ("Cut up " + label) if left else ""

func interact(who: Node) -> void:
	if left and who.has_method("skin"):
		who.skin(self)

## You have cut it up.
func skinned() -> void:
	if not left:
		return
	left = false
	var got: Array[String] = [Items.DROPS[kind]]
	if randf() < (0.16 if kind in ["dog", "tushkano"] else 0.3):
		got.append("mutant eye" if randf() < 0.6 else "mutant gland")
	for g in got:
		Items.give(g)
	Sfx.later(0.25, "get_item", -5.0)
	Game.notify.emit("Cut off: " + ", ".join(got))
	Blackbox.note("skinned", {"kind": kind, "got": got})
	Game.bodies.erase(self)
	var tw := create_tween()          # what is left sinks into the grass
	tw.tween_interval(20.0)
	tw.tween_property(body, "position:y", -0.6, 4.0)
	tw.tween_callback(queue_free)

## Gone, uncollected.
func vanish() -> void:
	Game.bodies.erase(self)
	if Game.player and Game.player.skinning == self:
		Game.player._skin_over()
	left = false
	queue_free()

## One that was dead when the game was saved.
func lie_dead(yaw: float) -> void:
	dead = true
	rotation.y = yaw
	remove_from_group("monster")
	Game.monsters.erase(self)
	rig.walk = 0.0
	if rig is Person:
		rig.pose = "dead"
	else:
		rig.die()
	_to_point_at()
	Game.bodies.append(self)
	await get_tree().create_timer(5.0).timeout
	_lie()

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
	_hit_snd = maxf(0.0, _hit_snd - delta)
	if hp < _whole * 0.65 and is_on_floor() and (_bled == Vector3.INF or _bled.distance_to(global_position) > 1.1):
		_bled = global_position
		Fx.now.drip(global_position)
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
			_swing(_wind)
	elif not fleeing and target == null and dist_goal < 4.0:
		velocity = still
		if _attack_cd <= 0.0:
			_attack_cd = 1.4
			_voice("attack", 0.0)
			_swing(0.35)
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
			# airborne for 0.7 s: the middle of the clip
			rig.act("jump", {"from": 0.32, "to": 1.9, "rate": 1.45, "in": 0.1, "flat": true})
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
	rig.walk = 0.0 if _leaping else flat.length()
	if rig.walk > 0.6 and _blow != "" and _doing() == _blow:
		_stop()           # off after its prey
	rig.look = target.global_position + Vector3(0, 1.3, 0) if at_you else Vector3.INF

## Strike, so that the blow lands after `wind` seconds.
func _swing(wind: float) -> void:
	var all: Array = BLOW[kind]
	var b: Array = all[randi() % all.size()]
	if b[0] == _blow:                       # seldom the same one twice
		b = all[randi() % all.size()]
	_blow = b[0]
	var o := {"from": b[1], "rate": (float(b[2]) - float(b[1])) / wind, "in": minf(0.15, wind * 0.4) if not _blow.begins_with("man:") else wind * 0.4, "hop": 0.45 if kind == "snork" else 1.0}
	if b[3] < 9.0:
		o["to"] = b[3]
	rig.act(_blow, o)
	if rig is Beast:                        # crouch back, and lunge
		if _lunge:
			_lunge.kill()
		var tw := create_tween()
		_lunge = tw
		tw.tween_property(rig, "position:z", 0.12, wind * 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tw.tween_property(rig, "position:z", -float(b[4]), wind * 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(rig, "position:z", 0.0, 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

func _doing() -> String:
	return rig.acting() if rig is Beast else rig.motion.acting()

func _stop() -> void:
	if rig is Beast:
		rig.stop_act()
	else:
		rig.motion.stop_act()

func _bite() -> void:
	if target == null or not is_instance_valid(target) or not target.has_method("hurt"):
		return
	if target == Game.player:
		target.hurt(dmg, label, global_position)
	else:
		target.hurt(dmg * 0.4, label)       # they wear armour, and fight back
		Fx.now.blood(target.global_position + Vector3(0, 1.1, 0), (target.global_position - global_position).normalized())
		Sfx.at("claw", target.global_position + Vector3(0, 1, 0), 0.0, 8.0)
