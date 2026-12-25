extends CharacterBody3D
## Night mutant. Follows the navmesh to the outpost, attacks whoever is near.

const WorldScript := preload("res://scripts/world.gd")

# push: how far a bullet throws it; wind: how long it draws back before a blow
const KINDS := {
	"dog":   {"hp": 60.0,  "speed": 6.2, "dmg": 9.0,   "label": "a mutant dog", "size": 0.8, "reach": 1.9, "push": 4.5, "wind": 0.32},
	"husk":  {"hp": 150.0, "speed": 3.4, "dmg": 16.0,  "label": "a husk", "size": 1.0, "reach": 1.8, "push": 2.8, "wind": 0.5},
	"snork": {"hp": 110.0, "speed": 5.0, "dmg": 18.0, "label": "a snork", "size": 1.0, "reach": 2.0, "push": 3.2, "wind": 0.42},
	"tushkano": {"hp": 26.0, "speed": 4.6, "dmg": 5.0, "label": "a tushkano", "size": 1.0, "reach": 1.6, "push": 6.0, "wind": 0.38},
	"brute": {"hp": 520.0, "speed": 2.7, "dmg": 34.0, "label": "a brute", "size": 1.6, "reach": 2.7, "push": 0.6, "wind": 0.75},
	"bloodsucker": {"hp": 900.0, "speed": 5.5, "dmg": 28.0, "label": "a bloodsucker", "size": 1.0, "reach": 2.1, "push": 0.8, "wind": 0.4},
}
const HEAD := {"husk": 1.42, "brute": 2.2, "snork": 0.95, "bloodsucker": 1.75}      # shots above this count double
# its attacks: the clip, where in it to start, when the blow lands, where to stop; and how far it lunges
const BITES := [["wolf:Attack", 0.05, 0.42, 1.33, 0.4], ["infernal:Attack(2)", 0.12, 0.5, 0.85, 0.35], ["infernal:Attack(3)_1", 0.08, 0.62, 1.17, 0.5]]
const BLOW := {"dog": BITES, "tushkano": BITES,
	"snork": [["man:zombie-scratch", 0.2, 0.66, 1.3, 0.75], ["man:two-handed-overhead-slam", 0.1, 0.55, 1.0, 0.75], ["infernal:Attack(3)_1", 0.08, 0.62, 1.17, 0.5]],
	"husk": [["zombie-scratch", 0.0, 0.5, 1.75, 0.0]], "brute": [["two-handed-overhead-slam", 0.0, 0.55, 9.0, 0.0]],
	"bloodsucker": [["zombie-scratch", 0.0, 0.5, 1.75, 0.0], ["two-handed-overhead-slam", 0.0, 0.55, 9.0, 0.0]]}
const CLOAK_NEAR := 4.0          # the bloodsucker shows itself this close to its prey
const GUARD_WAKE := 28.0         # a guard sees you this far off, if you walk upright in front of it (player.gd visible_k)
const GAP := 0.95                # nothing stands closer to you than this

var kind := "husk"
var hp := 100.0
var speed := 3.0
var dmg := 10.0
var label := ""
var target: Node3D = null
var fleeing := false
var dead := false
var shelter := 0
var lair := false              # a daytime guard: never retreats at dawn
var cloak := 0.0               # the bloodsucker: 1 when it shimmers unseen, 0 when it shows

var agent: NavigationAgent3D
var body: Node3D
var rig: Node3D                # a Person or a Beast
var _stride := 0.0
var _leap := 3.0
var _hit_snd := 0.0
var _bled := Vector3.INF          # where it last dripped
var _blow := ""                 # the attack it is making, or made last
var _lunge: Tween
var _flank := randf_range(0.5, 1.15) * (1.0 if randf() < 0.5 else -1.0)      # a dog's side of approach, radians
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
var _guard_at := Vector3.INF     # a guard stays near here until something comes
var _guard_r := 8.0
var _home := Vector3.INF         # where it kept guard: it goes back there when it has lost you
var _guard_goal := Vector3.INF
var _guard_t := 0.0
var _reveal := 0.0               # seconds the bloodsucker stays visible after a hit
var _drain := 0                  # ticks of blood left to drink
var _drain_t := 0.0
var _eyes: Node3D
var _eye_mat: StandardMaterial3D
var _eye_cd := randf() * 0.1
var _shimmer: ShaderMaterial
var _skin: Array[MeshInstance3D] = []

func setup(k: String) -> void:
	kind = k
	var d: Dictionary = KINDS[k]
	hp = d["hp"] * (1.0 + 0.12 * mini(Game.day - 1, 25)) * Settings.tough_k()
	_whole = hp
	speed = d["speed"]
	dmg = d["dmg"]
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
		"bloodsucker": rig = Person.make("bloodsucker", "stalk", false)
		_: rig = Beast.make(kind)
	body.add_child(rig)
	var cs := CollisionShape3D.new()
	if kind in ["dog", "tushkano"]:
		# The whole body, back and raised head included: the dog's hips stand 0.94 m
		# (0.75 m scaled) and its head reaches 0.7 m forward of the middle.
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.6, 1.15, 1.8) if kind == "dog" else Vector3(0.6, 1.1, 1.6)
		cs.shape = sh
		cs.position.y = 0.06 + sh.size.y * 0.5 * (s if kind != "tushkano" else 0.62)     # just off the ground (it steps over kerbs), as scaled below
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
	_make_eyes()
	if kind == "bloodsucker":
		_make_cloak()

var alert := 0.0                 # a guard's suspicion: 0 nothing, 1 it has seen you (radar.gd shows it)
var _heard := Vector3.INF        # a shot rang out there: go and see
var _heard_t := 0.0
var _sees := false
var _look_t := randf() * 0.25

## A shot at `at` that carries `loud` metres. A guard goes for whoever fired; one that hunts for nobody goes to look.
func hear_shot(at: Vector3, loud := 60.0) -> void:
	if dead or fleeing:
		return
	var d := global_position.distance_to(at)
	if d > loud or absf(at.y - global_position.y) > 9.0 and d > 15.0:
		return
	if _guard_at != Vector3.INF:
		_provoke()
	if target == null:
		_heard = at
		_heard_t = 14.0

## On guard and not yet on to you.
func unaware() -> bool:
	return _guard_at != Vector3.INF and alert < 0.75

## `shove`: how hard the shot pushes, in newton-seconds (guns.gd); if not given, it goes by the damage.
func hit(amount: float, by: Node, at := Vector3.INF, dir := Vector3.ZERO, shove := -1.0) -> void:
	if dead:
		return
	if shove < 0.0:
		shove = clampf(amount * 0.8, 0.0, 60.0) if at != Vector3.INF else 0.0
	_provoke()
	if by == Game.player or (by and "npc_name" in by):      # an anomaly's sting doesn't unmask it
		_reveal = 1.5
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
			Game.tally("heads")
	if hp <= 0.0:
		_die(by, dir, at, shove)

## This kind's growl, shout, yelp or last breath.
func _voice(what: String, db: float, size := 9.0) -> void:
	var who: String = {"tushkano": "rat"}.get(kind, kind)
	if kind == "tushkano" and what == "pain":
		what = "idle"
	Sfx.at("%s_%s" % [who, what], global_position + Vector3(0, 1.0, 0), db - 5.0, size, 0.1)

func _die(by: Node, dir := Vector3.ZERO, at := Vector3.INF, shove := 0.0) -> void:
	dead = true
	_voice("die", 6.0)
	if _eyes:
		_eyes.queue_free()
		_eyes = null
	cloak = 0.0
	_show(0.0)
	remove_from_group("monster")
	Game.monsters.erase(self)
	collision_layer = 0
	if by == Game.player:
		Game.kills_tonight += 1
		Game.tally("kills")
		Game.tally("kill_" + kind)
		Game.total_kills += 1
		get_parent().on_player_kill(self)
	elif by and "npc_name" in by:
		Game.npc_kills_tonight += 1
	Game.killed.emit(self, by == Game.player)
	Blackbox.note("kill", {"kind": kind, "by": "player" if by == Game.player else (by.npc_name if by and "npc_name" in by else "?"), "dist": int(global_position.distance_to(Game.player.global_position)) if Game.player else 0})
	# it falls as a body: thrown by the shot, the way it was going
	if _lunge:
		_lunge.kill()
	rig.walk = 0.0
	rig.look = Vector3.INF
	_drop(velocity * Vector3(1, 0.6, 1), at, dir, shove)
	# only some have anything worth cutting off; the rest rot away before long
	left = Game.test_mode or randf() < float(Items.CUT_CHANCE.get(kind, 0.3))
	if not left:
		_rot(randf_range(45.0, 75.0))
		return
	_to_point_at()
	Game.bodies.append(self)
	if Game.bodies.size() > 45:          # too many: the oldest one rots away
		Game.bodies[0].vanish()

# ------------------------------------------------------------ dead
var left := true                 # there is still something to cut off
var pose := {}                   # how it lies, once it lies still (Ragdoll.pack)
var _fallen: Ragdoll

func _drop(moving: Vector3, at: Vector3, dir: Vector3, shove: float) -> void:
	var floor_y := global_position.y - 3.0
	if "world" in get_parent() and global_position.y > -1.0:
		floor_y = get_parent().world.ground.at(global_position.x, global_position.z) - 1.5
	for c in get_children():          # nothing to bump into while it falls
		if c is CollisionShape3D:
			c.disabled = true
	_fallen = Ragdoll.drop(rig, kind, moving, at, dir, shove, floor_y)
	_fallen.settled.connect(_landed)

## It lies still: the body is where the parts came to rest, and the pose is kept.
func _landed() -> void:
	var t := _fallen.lying()
	global_transform = t
	var box := _fallen.extent(t)
	_fallen._write()                  # the pose, from where it now stands
	_fallen = null
	Fx.now.pool(t.origin + Vector3.UP * 0.02, {"brute": 2.0, "tushkano": 0.6}.get(kind, 1.2))
	_lie()
	pose = Ragdoll.pack(rig)
	if is_inside_tree() and collision_layer == Game.LAYER_BODY:
		_to_point_at(box)

## Dead and still: it costs nothing more.
func _lie() -> void:
	set_physics_process(false)
	set_process(false)
	agent.process_mode = Node.PROCESS_MODE_DISABLED
	rig.process_mode = Node.PROCESS_MODE_DISABLED

## Nothing bumps into it any more, but you can point at it. `box`: what it
## covers lying (its own space); until then a box round where it stands.
func _to_point_at(box := AABB()) -> void:
	for c in get_children():
		if c is CollisionShape3D:
			c.queue_free()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	var s: float = {"brute": 1.5, "tushkano": 0.6}.get(kind, 1.0)
	sh.size = Vector3(1.5, 0.8, 1.5) * s
	cs.position = Vector3(0, 0.35 * s, 0.0)
	if box.size != Vector3.ZERO:
		sh.size = Vector3(maxf(box.size.x, 0.5), clampf(box.size.y, 0.4, 0.9), maxf(box.size.z, 0.5))
		cs.position = Vector3(box.get_center().x, sh.size.y * 0.5, box.get_center().z)
	cs.shape = sh
	add_child(cs)
	collision_layer = Game.LAYER_BODY
	collision_mask = 0

func middle() -> Vector3:
	return global_position + Vector3(0, 0.25, 0)

func prompt() -> String:
	return (tr("Cut up %s") % tr(label)) if left and _fallen == null else ""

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
	Game.notify.emit(tr("Cut off: %s") % ", ".join(got.map(func(g: String) -> String: return tr(g))))
	Blackbox.note("skinned", {"kind": kind, "got": got})
	Game.bodies.erase(self)
	var tw := create_tween()          # what is left sinks into the grass
	tw.tween_interval(20.0)
	tw.tween_property(body, "position:y", -0.6, 4.0)
	tw.tween_callback(queue_free)

## Nothing worth taking: it lies a while, then sinks into the grass and is gone.
func _rot(after: float) -> void:
	for c in get_children():
		if c is CollisionShape3D:
			c.queue_free()
	collision_layer = 0
	var tw := create_tween()
	tw.tween_interval(after)
	tw.tween_property(body, "position:y", -0.7, 6.0)
	tw.tween_callback(queue_free)

## Gone, uncollected.
func vanish() -> void:
	Game.bodies.erase(self)
	if Game.player and Game.player.skinning == self:
		Game.player._skin_over()
	left = false
	queue_free()

## One that was dead when the game was saved, lying as it lay (`how`: its
## pose; a save from before ragdolls has none, and it falls where it stands).
func lie_dead(yaw: float, how := {}) -> void:
	dead = true
	rotation.y = yaw
	remove_from_group("monster")
	Game.monsters.erase(self)
	if _eyes:
		_eyes.queue_free()
		_eyes = null
	rig.walk = 0.0
	collision_layer = Game.LAYER_BODY
	collision_mask = 0
	Game.bodies.append(self)
	if how.is_empty():
		_to_point_at()
		_drop(Vector3.ZERO, Vector3.INF, Vector3.ZERO, 0.0)
		return
	rig.set_process(false)
	Ragdoll.unpack(rig, how)
	pose = how
	_lie()
	_to_point_at()

var _cut_off := 0.0             # seconds its goal has been out of reach of the navmesh

## Bunker door broken: the people down there (Kuzmich too) are in reach.
static func door_down() -> bool:
	return Game.base_hp <= 0.0 and Game.camp == WorldScript.CAMP

## People first; with nobody about, the bunker door (and once it is down, whoever is inside).
func _pick_target() -> void:
	var best: Node3D = null
	var best_d := 45.0
	var inside := door_down()
	var p := Game.player
	if p and not p.dead and (p.global_position.y > -1.5 or inside):      # in the bunker only once the door is down
		var d := global_position.distance_to(p.global_position)
		if d < best_d:
			best = p
			best_d = d
	for n in Game.npcs:
		if is_instance_valid(n) and n.alive and not n.downed and (not n.is_trader or inside) and (n.global_position.y > -1.5 or inside):
			var d := global_position.distance_to(n.global_position)
			if d < best_d * 0.7:
				best = n
				best_d = d
	target = best

## Where it goes with nobody to hunt: the bunker door (on the trip, where the expedition started).
func _door() -> Vector3:
	return WorldScript.BUNKER_DOOR if Game.camp == WorldScript.CAMP else Game.camp

## Barbed wire (defences.gd) holds them back.
func _slow() -> float:
	var f = get_parent().features.get("Defences") if "features" in get_parent() else null
	return f.slow_at(global_position) if f else 1.0

## Stuck for good: on along its way, past whatever holds it.
func _skip_ahead(next: Vector3) -> void:
	_stuck_n = 0
	var way := agent.get_current_navigation_path()
	var k := agent.get_current_navigation_path_index()
	while k < way.size() - 1 and way[k].distance_to(global_position) < 3.0:
		k += 1
	global_position = (way[k] if k < way.size() else next) + Vector3(0, 0.3, 0)

var _slog := 0.0                        # how long it has been walking since it was at _slog_at
var _slog_at := Vector3.INF
static var _routed := -1               # the tick a mutant last worked out a route in

func _physics_process(delta: float) -> void:
	if dead:
		return
	if lair:
		fleeing = false
	_attack_cd -= delta
	_retarget -= delta
	_growl_cd -= delta
	_hit_snd = maxf(0.0, _hit_snd - delta)
	if hp < _whole * 0.65 and is_on_floor() and (_bled == Vector3.INF or _bled.distance_to(global_position) > 1.1):
		_bled = global_position
		Fx.now.drip(global_position)
	_leap -= delta
	if _drain > 0:
		_drink(delta)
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
	elif _guard_at != Vector3.INF:
		_guard_think()
		target = null
		goal = _guard_goal
	else:
		if _retarget <= 0.0:
			_retarget = 0.6
			_pick_target()
		if target and is_instance_valid(target) and not ("dead" in target and target.dead) and not ("alive" in target and not target.alive) and (target.global_position.y > -1.5 or door_down()):
			goal = target.global_position
			if kind == "dog":                        # a pack doesn't come down one line: each from its own side
				var d2 := global_position.distance_to(goal)
				if d2 > 8.0 and d2 < 40.0:
					var side := (global_position - goal) * Vector3(1, 0, 1)
					goal += side.normalized().rotated(Vector3.UP, _flank) * minf(d2 * 0.45, 9.0)
		else:
			target = null
			goal = _door() + _spot * 0.6
			if _heard_t > 0.0:                       # towards the shot
				_heard_t -= delta
				goal = _heard
				if global_position.distance_to(_heard) < 4.0:
					_heard_t = 0.0
			elif lair and _home != Vector3.INF:      # nothing to do with the outpost: home again
				goal = _home + _spot
				if global_position.distance_to(_home) < maxf(_guard_r, 4.0):
					guard(_home, _guard_r)
	_repath -= delta
	var off := goal.distance_to(_goal)
	# a route costs ~2 ms: far off a step or two aside changes nothing, and only one mutant works its own out in a tick
	if _goal == Vector3.INF or _repath <= 0.0 and off > maxf(0.7, goal.distance_to(global_position) * 0.12) and _routed != Engine.get_physics_frames():
		_routed = Engine.get_physics_frames()
		_goal = goal
		agent.target_position = goal
		_repath = clampf(goal.distance_to(global_position) * 0.04, 0.35, 2.0) * randf_range(0.85, 1.15)
	var next := agent.get_next_path_position()
	# shut in where no path leads to it (a flat of the Khrushchyovka is cut off from the street): back to the edge of the district, to come again
	_cut_off = _cut_off + delta if not _leaping and not agent.is_target_reachable() and global_position.distance_to(goal) > 6.0 else 0.0
	if _cut_off > 6.0:
		_cut_off = 0.0
		var w = get_parent().get("world")
		if w and w.has_method("street_point"):
			global_position = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, w.street_point()) + Vector3(0, 0.3, 0)
			return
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
	elif _guard_at != Vector3.INF and dist_goal < 1.0:
		velocity = still
	elif not fleeing and target == null and _guard_at != Vector3.INF and dist_goal < 4.0:
		velocity = still               # a guard idling by its post
	elif not fleeing and target == null and not lair and dist_goal < 2.2 and not door_down():
		velocity = still                # at the bunker door, with nobody to go for: tear at it
		if _attack_cd <= 0.0:
			_attack_cd = 1.4
			_voice("attack", 0.0)
			_swing(0.35)
			Sfx.at(["imp_metal", "imp_metal", "barricade"][randi() % 3], global_position, 0.0, 12.0)
			get_parent().damage_base(dmg * 0.6, label)
	else:
		var v := to.normalized() * speed * (1.25 if fleeing else (0.3 if _guard_at != Vector3.INF else 1.0)) * _slow()
		velocity.x = v.x
		velocity.z = v.z
		# caught on something: go round it for a moment, and over it
		_stuck_t += delta
		if _stuck_t > 1.5:
			if global_position.distance_to(_stuck_at) < 0.7:
				_detour = 0.9
				_detour_dir = v.rotated(Vector3.UP, 1.3 if randf() < 0.5 else -1.3)
				_stuck_n += 1
				if _stuck_n > 4:             # hopeless: put it on the path ahead, past whatever holds it
					_skip_ahead(next)
			else:
				_stuck_n = 0
			_stuck_t = 0.0
			_stuck_at = global_position
		# sidestepping back and forth before the same thing for seconds is stuck too
		_slog += delta
		if _slog > 7.0:
			if global_position.distance_to(_slog_at) < 2.5 and dist_goal > 5.0:
				_skip_ahead(next)
			_slog = 0.0
			_slog_at = global_position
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
	if kind == "bloodsucker":
		_cloak_tick(delta, dist_goal)
	_eyes_tick(delta)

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
		if kind == "bloodsucker":       # it holds on and drinks
			_drain = 4
			_drain_t = 0.55
	else:
		target.hurt(dmg * 0.4, label)       # they wear armour, and fight back
		Fx.now.blood(target.global_position + Vector3(0, 1.1, 0), (target.global_position - global_position).normalized())
		Sfx.at("claw", target.global_position + Vector3(0, 1, 0), 0.0, 8.0)

# ------------------------------------------------------------ guarding a lair
## Stay within `r` of `at` (idle, wander slowly) and ignore the camp, until the
## player or a stalker comes within 25 m or somebody shoots it. Then fight as usual.
func guard(at: Vector3, r: float) -> void:
	_guard_at = at
	_home = at
	_guard_r = r
	_guard_goal = at
	_guard_t = randf_range(1.0, 4.0)
	lair = true
	fleeing = false
	alert = 0.0

func guarding() -> bool:
	return _guard_at != Vector3.INF

## Woken: from now on it hunts like the rest.
func _provoke() -> void:
	if _guard_at != Vector3.INF:
		_guard_at = Vector3.INF
		alert = 1.0
		_retarget = 0.0
		_growl_cd = 0.0

func _guard_think() -> void:
	if _suspect(get_physics_process_delta_time()):
		return
	if _retarget <= 0.0:                 # (counted down in _physics_process)
		_retarget = 0.5
		var p := Game.player
		if p and not p.dead and not p.has_method("visible_k") and global_position.distance_to(p.global_position) < GUARD_WAKE:
			_provoke()
			return
		for n in Game.npcs:
			if is_instance_valid(n) and n.alive and not n.is_trader and global_position.distance_to(n.global_position) < GUARD_WAKE:
				_provoke()
				return
	_guard_t -= get_physics_process_delta_time()
	if _guard_t <= 0.0:
		_guard_t = randf_range(5.0, 12.0)
		var a := randf() * TAU
		_guard_goal = _guard_at + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, _guard_r)

## Does it notice you? It sees well ahead and badly behind, not through walls, and hears your steps. The closer you
## are the quicker; while it makes up its mind it stands and looks your way. True once it is after you.
func _suspect(delta: float) -> bool:
	var p := Game.player
	if p == null or p.dead or not p.has_method("visible_k"):
		return false
	var to: Vector3 = p.global_position - global_position
	var d := to.length()
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.25
		_sees = false
		if d < GUARD_WAKE * 1.4:
			var eye := global_position + Vector3(0, 0.8 if rig is Beast else 1.5, 0)
			var q := PhysicsRayQueryParameters3D.create(eye, p.cam.global_position - Vector3(0, 0.15, 0), Game.LAYER_WORLD)
			_sees = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	var ahead := smoothstep(-0.3, 0.5, (-global_basis.z).dot(to / maxf(d, 0.01)))
	var sight: float = GUARD_WAKE * p.visible_k() * lerpf(0.1, 1.0, ahead) if _sees else 0.0
	var reach := maxf(sight, p.noise())
	if d < reach:
		alert += delta * lerpf(0.55, 3.5, clampf(1.0 - d / reach, 0.0, 1.0))
	else:
		alert = maxf(0.0, alert - delta * 0.25)
	if alert >= 1.0:
		_voice("attack", 4.0)
		_provoke()
		return true
	if alert > 0.3:                          # something over there...
		_guard_goal = global_position
		_guard_t = maxf(_guard_t, 2.0)
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), clampf(delta * 2.5, 0.0, 1.0))
	return false

# ------------------------------------------------------------ the bloodsucker
## A refracting shimmer over the whole body, shown when it is stalking.
func _make_cloak() -> void:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.0;
void fragment() {
	vec3 n = normalize(NORMAL);
	float f = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.0);
	vec2 off = n.xy * (0.03 + 0.03 * sin(TIME * 3.0 + n.y * 9.0)) * strength;
	ALBEDO = textureLod(screen, SCREEN_UV + off, 0.0).rgb + vec3(0.05) * f;
	ALPHA = strength;
}"""
	_shimmer = ShaderMaterial.new()
	_shimmer.shader = sh
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		_skin.append(mi)

var _shown_c := 0.0

## 0: as it is, 1: all but gone.
func _show(c: float) -> void:
	if _skin.is_empty() or (absf(c - _shown_c) < 0.01 and c != 0.0):
		return
	_shown_c = c
	_shimmer.set_shader_parameter("strength", c)
	for mi in _skin:
		if is_instance_valid(mi):
			mi.transparency = c * 0.96
			mi.material_overlay = _shimmer if c > 0.02 else null

func _cloak_tick(delta: float, dist_goal: float) -> void:
	_reveal -= delta
	var want := 1.0 if _reveal <= 0.0 and dist_goal > CLOAK_NEAR and _wind <= 0.0 and not fleeing else 0.0
	cloak = move_toward(cloak, want, delta * (3.0 if want < cloak else 0.8))
	_show(cloak)

## Its grip: a few more bites, while you stay in its hands.
func _drink(delta: float) -> void:
	_drain_t -= delta
	if _drain_t > 0.0:
		return
	_drain_t = 0.55
	_drain -= 1
	var p := Game.player
	if p == null or p.dead or global_position.distance_to(p.global_position) > 3.2:
		_drain = 0
		return
	p.hurt(dmg * 0.18, label, global_position)
	hp = minf(_whole, hp + 15.0)
	Sfx.at("bloodsucker_drink", p.global_position + Vector3(0, 1.4, 0), 0.0, 6.0)
	Fx.now.blood(p.global_position + Vector3(0, 1.2, 0), (p.global_position - global_position).normalized())

# ------------------------------------------------------------ eyes in the torchlight
func _make_eyes() -> void:
	_eyes = Node3D.new()
	_eyes.top_level = true
	_eyes.visible = false
	add_child(_eyes)
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eye_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_eye_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_eye_mat.albedo_texture = Anomaly._soft_tex()
	_eye_mat.albedo_color = Color(1.0, 0.6, 0.25, 0.0)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * {"tushkano": 0.03, "dog": 0.045}.get(kind, 0.05)
	q.material = _eye_mat
	var gap: float = {"tushkano": 0.02, "dog": 0.035}.get(kind, 0.034)
	for s in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.position = Vector3(gap * s, 0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_eyes.add_child(mi)

## They glint when the flashlight is on them and they look at you; not by day.
func _eyes_tick(delta: float) -> void:
	_eye_cd -= delta
	if _eye_cd > 0.0 or _eyes == null:
		return
	_eye_cd = 0.12
	var pl := Game.player
	var torch = pl.get("flashlight") if pl != null else null
	var lit: bool = torch != null and torch.visible and (Game.is_night() or Game.indoors > 0.5)
	if not lit or not (rig._out.has("head") if rig is Beast else rig._x.has("head")):
		_eyes.visible = false
		return
	var light: SpotLight3D = torch
	var head: Vector3 = rig.joint("head")
	var to := head - light.global_position
	var d := to.length()
	var k := 0.0
	if d < 45.0 and d > 0.5:
		var cone := (-light.global_basis.z).dot(to / d)
		var face := (-global_basis.z).dot(-to / d)
		k = smoothstep(0.91, 0.98, cone) * clampf(1.0 - d / 45.0, 0.0, 1.0) * smoothstep(0.0, 0.5, face)
	_eyes.visible = k > 0.02
	if _eyes.visible:
		var s: float = KINDS[kind]["size"]
		_eyes.global_basis = global_basis
		_eyes.global_position = head + (-global_basis.z) * (0.1 if rig is Beast else 0.21) * s + Vector3(0, 0.03 if rig is Beast else -0.02, 0)
		_eye_mat.albedo_color.a = clampf(k * 1.8, 0.0, 1.0)
