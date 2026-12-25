extends CharacterBody3D
## A stalker living at the outpost. Works about the camp in the day (cleans a rifle,
## fixes things, goes through the crates, keeps watch, eats, chats by the fire), guards
## a post at night, hides in the bunker during an emission, talks with the player.

const MonsterScript := preload("res://scripts/monster.gd")

var npc_name := "Stalker"
var persona := ""
var is_trader := false
var home := Vector3.ZERO
var post := Vector3.ZERO
var bunker := Vector3.ZERO
var bunker_door := Vector3(11.4, 0, -11.4)   # just outside the bunker door
var voice_id := ""

var alive := true
var downed := false             # fallen, not dead: Vera (or a medkit) can get them up
var hp := 150.0
var shelter := 0
var talking := false
var talking_cd := 0.0
var asked := {}                 # dialogue topics the player already asked about

var agent: NavigationAgent3D
var model: Person
var flash: OmniLight3D
var _goal := Vector3.ZERO
var _wander := randf_range(10.0, 30.0)
var _shoot_cd := 0.0
var _aim_t := 0.0
var idle := "stand"         # what they do by the fire in the daytime
var role := ""              # shown under the name
var _hurt_cd := 0.0
var _calm := 0.0            # seconds since they were last hurt
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _stride := 0.0
var _route := Vector3.INF       # where the present route leads
var _foe: Node3D = null
var _look_cd := randf() * 0.3
var _sidestep := 0.0
var _side_dir := Vector3.ZERO
var _shots := 0             # fired since it last reloaded
var _burst := 0             # rounds left in this burst
var _barrel: Node3D
var _groan := 0.0
var _saw_day := false           # the downed one has lived through a day (and dies at the next dusk)
var _patient: Node3D            # Vera: the fallen one she is walking to
var _kneel := 0.0               # and the seconds she has knelt
var _medic_t := 0.0
# the day's jobs about the camp: [pose, where to be, what to face]. "fire": a spot by the fire
# (any of RING), "mate": next to another stalker. Weights say how often each comes up.
const C := Vector3(6, 0, 12)                    # (WorldScript.CAMP, the campfire)
const RING := [Vector3(2.3, 0, 0.9), Vector3(-1.2, 0, 2.2), Vector3(-2.2, 0, -1.1), Vector3(0.9, 0, -2.4), Vector3(2.0, 0, -1.5)]
const JOBS := [
	["clean", "fire", C, 3.0],
	["rest", "fire", C, 2.0],
	["repair", Vector3(6.2, 0, -8.9), Vector3(6.2, 0, -10), 2.0],          # the weapon crate by the north gate
	["pick", Vector3(12.35, 0, -9.25), Vector3(13.8, 0, -9.5), 1.5],         # the other crate
	["use", Vector3(12.6, 0, -6.6), Vector3(13.6, 0, -7.6), 1.5],          # the gas bottles
	["hammer", Vector3(-6.5, 0, -17.0), Vector3(-6.5, 0, -19), 1.5],       # the barricade beside the north gate (z = -18; the gap is x -3.3..3.3)
	["hammer", Vector3(37.5, 0, -6.5), Vector3(39.5, 0, -6.5), 1.0],       # and beside the east one (x = 38.5; the gap z -3.3..3.3)
	["kneel", Vector3(1.3, 0, 9.6), Vector3(0, 0, 9), 1.5],                # the crates and barrels by the fire
	["kneel", Vector3(-4.6, 0, 6.8), Vector3(-5.5, 0, 6), 1.0],            # the weapon crate by the bunker
	["lean", Vector3(12.45, 0, 5.4), Vector3(14.5, 0, 5.4), 2.0],          # the radio table: listening in
	["use", Vector3(12.45, 0, 4.4), Vector3(13.5, 0, 4.9), 1.0],           # tuning the radio
	["pushup", Vector3(0.5, 0, 17.0), C, 1.0],                             # by the tents
	["crouch", Vector3(-2.5, 0, 17.5), C, 1.0],                            # a breather
	["chop", Vector3(4.6, 0, 24.9), Vector3(5.0, 0, 26.2), 1.0],           # at the firewood
	["watch", Vector3(3, 0, -13.4), Vector3(3, 0, -22), 1.5],              # looking out of the north gate
	["watch", Vector3(34, 0, 3), Vector3(42, 0, 3), 1.0],                  # and the east one
	["chat", "mate", Vector3.ZERO, 2.0],
	["", "home", C, 1.5],                                                  # by the fire as always
]
static var _taken := {}             # job index -> who has it
var _job := -1
var _job_at := Vector3.ZERO
var _job_face := Vector3.ZERO
var _job_t := 0.0                   # seconds left at it
var _job_walk := 0.0                # seconds spent getting there
var _at_job := false
var _mate: Node3D
var _bite := 0.0
var _breath: GPUParticles3D
var _exhale := 0.0
const UP := "Up you get."
const KNEEL_TIME := 8.0

func setup(n: String, p: String, h: Vector3, gp: Vector3, bk: Vector3, body: String, voice := "", trader := false) -> void:
	npc_name = n
	persona = p
	home = h
	post = gp
	bunker = bk
	voice_id = voice
	is_trader = trader
	position = h
	_goal = h
	model = Person.make(body, "counter" if trader else "stand", not trader)

func _ready() -> void:
	add_to_group("npc")
	collision_layer = Game.LAYER_NPC
	collision_mask = Game.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	add_child(model)

	flash = OmniLight3D.new()
	flash.light_color = Color(1.0, 0.75, 0.4)
	flash.light_energy = 0.0
	flash.omni_range = 6.0
	flash.position = Vector3(0, 1.4, -0.7)
	add_child(flash)

	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.8
	agent.target_desired_distance = 0.6
	add_child(agent)

func prompt() -> String:
	if not alive:
		return ""
	if downed:
		return tr("Get Vera up (medkit)") if npc_name == "Vera" else ""
	return (tr("Talk to %s / trade") if is_trader else tr("Talk to %s")) % tr(npc_name)

func interact(_player) -> void:
	if downed:
		if npc_name == "Vera":
			if Game.medkits > 0:
				Game.medkits -= 1
				get_up(0.4)
				Game.notify.emit("Vera is up again")
			else:
				Game.notify.emit("You need a medkit to get Vera up")
		return
	if alive:
		get_tree().current_scene.open_dialogue(self)

## Say a line out loud (Chatterbox voice if available); the subtitle appears
## when the audio starts.
func speak(text: String, radio := false, priority := false) -> void:
	if not alive or text.is_empty():
		return
	var shown := Voice.strip_tags(text)
	var reveal := func() -> void:
		Game.say.emit(npc_name, shown, radio)
	Voice.say(self, voice_id, text, radio, reveal, priority)

func hurt(amount: float, by: String) -> void:
	if not alive or downed or (is_trader and not MonsterScript.door_down()) or Game.test_mode:
		return
	hp -= amount
	if is_trader and hp <= 0.0:          # the bunker door is down and they got to him
		alive = false
		model.flinch()
		get_tree().current_scene.kuzmich_killed(by)
		return
	_calm = 0.0
	Blackbox.count("stalker_damage", amount)
	if hp <= 0.0:
		_fall(by)
	else:
		model.flinch()
	if alive and not downed and _hurt_cd <= 0.0:
		_hurt_cd = 6.0
		speak(["Argh! It got me!", "Get it off me!", "I'm hit!"][randi() % 3])

## At 0 hp a stalker goes down, not out.
func _fall(by: String) -> void:
	downed = true
	_saw_day = not Game.is_night()
	_patient = null
	_kneel = 0.0
	_groan = randf_range(3.0, 7.0)
	talking = false
	velocity = Vector3.ZERO
	hp = 0.0
	Blackbox.note("stalker_down", {"who": npc_name, "by": by})
	Game.log_event("%s went down, hurt by %s. Someone has to get them up before night." % [npc_name, by])
	Game.notify.emit(tr("%s is down!") % tr(npc_name))
	Sfx.at("death", global_position + Vector3(0, 1.4, 0), -6.0, 8.0)
	Sfx.at("bodyfall", global_position, 0.0, 5.0)
	model.death = ["death-a", "death-b", "death-d"][randi() % 3]
	model.pose = "dead"
	model.walk = 0.0
	model.look = Vector3.INF
	Game.stalker_down.emit(self)

## For a loaded game: lying or standing.
func set_downed(on: bool) -> void:
	if on == downed:
		return
	if on:
		downed = true
		_saw_day = not Game.is_night()
		hp = 0.0
		model.pose = "dead"
		model.walk = 0.0
		model.look = Vector3.INF
	else:
		get_up(maxf(hp / 150.0, 0.4))

## Up on their feet again, with a share of their health.
func get_up(frac := 0.4) -> void:
	if not downed or not alive:
		return
	downed = false
	hp = 150.0 * frac
	_calm = 0.0
	_barrel = null
	model.revive()
	Blackbox.note("stalker_up", {"who": npc_name})
	Game.log_event("%s is on their feet again." % npc_name)
	Game.notify.emit(tr("%s is up") % tr(npc_name))

## Not got up before night: gone for good.
func _die_for_good() -> void:
	downed = false
	alive = false
	collision_layer = 0
	Blackbox.note("stalker_died", {"who": npc_name, "by": "their wounds"})
	Game.log_event("%s died of their wounds: nobody got them up in time. The outpost lost a friend." % npc_name)
	Game.notify.emit(tr("%s is dead") % tr(npc_name))
	var jobs = get_tree().current_scene.features.get("Jobs")
	if jobs:
		jobs.reassign()

## The fallen: groan now and then, and die if the day went by without help.
func _lie(delta: float) -> void:
	if not Game.is_night():
		_saw_day = true
	elif _saw_day:
		_die_for_good()
		return
	_groan -= delta
	if _groan <= 0.0:
		_groan = randf_range(6.0, 14.0)
		Sfx.at("groan", global_position + Vector3(0, 0.3, 0), -4.0, 6.0, 0.1)
	model.walk = 0.0
	model.look = Vector3.INF

## Vera, by day: to the nearest fallen stalker, kneel by them for a while, get them up.
## Returns the place she should walk to, or INF when she has no patient.
func _medic(delta: float) -> Vector3:
	if _patient and (not is_instance_valid(_patient) or not _patient.downed or not _patient.alive or Game.is_night() or Game.emission >= 1):
		_stop_kneeling()
		_patient = null
	if _patient == null:
		_medic_t -= delta
		if _medic_t > 0.0 or Game.is_night() or Game.emission >= 1:
			return Vector3.INF
		_medic_t = 1.0
		var best := 1e9
		for n in Game.npcs:
			if n != self and is_instance_valid(n) and n.alive and n.downed:
				var d := global_position.distance_to(n.global_position)
				if d < best:
					best = d
					_patient = n
		if _patient == null:
			return Vector3.INF
		_kneel = 0.0
	var at: Vector3 = _patient.global_position + (global_position - _patient.global_position).normalized() * 0.9
	if global_position.distance_to(_patient.global_position) < 2.2:
		if _kneel == 0.0:
			model.act("fixing-kneeling", {"hold": true, "in": 0.25})
		_kneel += delta
		if _kneel >= KNEEL_TIME:
			var p := _patient
			_stop_kneeling()
			_patient = null
			p.get_up(0.4)
			speak(UP)
		return global_position
	_stop_kneeling()
	return at

func _stop_kneeling() -> void:
	if _kneel > 0.0:
		model.motion.stop_act()
	_kneel = 0.0

# ------------------------------------------------------------ the day's work
## Where to be for the job in hand (taking a new one when it's done).
func _day_job(delta: float) -> Vector3:
	if _job < 0:
		_pick_job()
	if not _at_job:
		_job_walk += delta
		var d := global_position.distance_to(_job_at)
		if d < 1.0 or (d < 2.5 and _job_walk > 3.0 and agent.is_navigation_finished()):
			_at_job = true
		elif _job_walk > 45.0:              # can't get there: something else, then
			_end_job()
			return global_position
		return _job_at
	if talking:
		return global_position
	_job_t -= delta
	if JOBS[_job][0] == "rest":             # a bite to eat now and then
		_bite -= delta
		if _bite <= 0.0:
			_bite = randf_range(9.0, 18.0)
			model.act("consume", {"only": Person.UPPER, "in": 0.5, "out": 0.6})
	if _job_t <= 0.0 or (_where(_job) == "mate" and not (is_instance_valid(_mate) and _mate.alive and _mate.global_position.distance_to(global_position) < 3.0)):
		_end_job()
	return global_position

func _pick_job() -> void:
	var total := 0.0
	var free: Array = []
	for i in JOBS.size():
		if _taken.has(i) and is_instance_valid(_taken[i]) and _taken[i] != self:
			continue
		if _where(i) == "mate" and _mates().is_empty():
			continue
		free.append(i)
		total += float(JOBS[i][3]) * (0.25 if i == _last_job else 1.0)
	var r := randf() * total
	_job = free[-1]
	for i in free:
		r -= float(JOBS[i][3]) * (0.25 if i == _last_job else 1.0)
		if r <= 0.0:
			_job = i
			break
	_taken[_job] = self
	var j: Array = JOBS[_job]
	match _where(_job):
		"fire":                         # a free spot by the fire, facing it
			var spots: Array = RING.duplicate()
			spots.shuffle()
			_job_at = C + spots[0]
			for o in Game.npcs:
				if o != self and is_instance_valid(o) and o._at_job and o._job_at.distance_to(_job_at) < 1.2:
					_job_at = C + spots[1]
			_job_face = C
		"mate":                         # beside somebody, to talk
			_mate = _mates().pick_random()
			var side := (global_position - _mate.global_position)
			side.y = 0.0
			_job_at = _mate.global_position + (side.normalized() if side.length() > 0.1 else Vector3.RIGHT) * 1.3
			_job_face = _mate.global_position
		"home":
			_job_at = home
			_job_face = C
		_:
			_job_at = j[1]
			_job_face = j[2]
	var stand := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, _job_at)
	if stand != Vector3.ZERO and Vector2(stand.x - _job_at.x, stand.z - _job_at.z).length() < 2.5:
		_job_at = stand                 # (right up against a crate there may be no room to stand)
	_job_t = randf_range(25.0, 70.0)
	_job_walk = 0.0
	_at_job = false
	_bite = randf_range(3.0, 8.0)

var _last_job := -1
## "fire", "mate" or "home" for the jobs with no fixed place, else "".
static func _where(i: int) -> String:
	return JOBS[i][1] if JOBS[i][1] is String else ""

func _end_job() -> void:
	if _job >= 0 and _taken.get(_job) == self:
		_taken.erase(_job)
	_last_job = _job
	_job = -1
	_at_job = false
	_mate = null

## The others in the camp, up and about in the daytime.
func _mates() -> Array:
	return Game.npcs.filter(func(o): return o != self and is_instance_valid(o) and o.alive and not o.downed and not o.is_trader)

## What they look like doing it.
func _job_pose() -> String:
	if _at_job and _job >= 0 and JOBS[_job][0] != "" and not Game.is_night():
		return JOBS[_job][0]
	return idle

func _choose_goal() -> Vector3:
	if is_trader:
		return home
	if Game.emission >= 1:
		return bunker
	if Game.is_night():
		var d = get_parent().features.get("Defences") if "features" in get_parent() else null
		if d and npc_name == "Tolik 'Mute'":
			var spot: Vector3 = d.tolik_post()
			if spot != Vector3.INF:
				return spot
		return post
	return home

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if downed:
		_lie(delta)
		return
	talking_cd = maxf(0.0, talking_cd - delta)
	_hurt_cd = maxf(0.0, _hurt_cd - delta)
	_calm += delta
	if _calm > 8.0:
		hp = minf(150.0, hp + delta * 3.0)      # patched up
	flash.light_energy = maxf(0.0, flash.light_energy - delta * 50.0)
	var p: Node3D = Game.player
	var dp := global_position.distance_to(p.global_position) if p else 999.0

	_exhale -= delta
	if _exhale <= 0.0 and dp < 9.0 and not is_trader and Settings.graphics > 0 and Game.minutes < 540.0 and Game.minutes > 300.0 and shelter == 0 and model._x.has("head"):
		if not _breath:
			_breath = Fx.wisps(false)
			add_child(_breath)
		_breath.global_position = model.joint("head") - global_basis.z * 0.135
		_breath.restart()
		_exhale = 2.8 + (npc_name.hash() % 15) * 0.1
	var base_goal := _choose_goal()
	var tending := Vector3.INF
	if npc_name == "Vera":
		tending = _medic(delta)
		if tending != Vector3.INF:
			base_goal = tending
	if base_goal != _goal and (base_goal.distance_to(_goal) > 3.0 or Game.emission >= 1):
		_goal = base_goal
	if not Game.is_night() and Game.emission == 0 and not is_trader and tending == Vector3.INF and not downed:
		_goal = _day_job(delta)
	elif _job >= 0:
		_end_job()

	var run := Game.emission >= 1
	var speed := 3.6 if run else 1.35
	if tending != Vector3.INF and _kneel == 0.0 and not run:
		speed = 2.6 if global_position.distance_to(tending) > 12.0 else 1.6
	var face_dir := Vector3.ZERO
	if talking and p:
		face_dir = p.global_position - global_position
		velocity.x = 0
		velocity.z = 0
	else:
		if _goal.distance_to(_route) > 0.2:      # working out a route is expensive
			_route = _goal
			agent.target_position = _goal
		var next := agent.get_next_path_position()
		var to := next - global_position
		to.y = 0
		if global_position.distance_to(_goal) > 0.8 and to.length() > 0.05:
			var v := to.normalized() * speed
			# stuck against a bench or a corner: sidestep for a moment
			_stuck_t += delta
			if _stuck_t > 1.2:
				if global_position.distance_to(_last_pos) < 0.3:
					_sidestep = 0.7
					_side_dir = to.normalized().cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
				_stuck_t = 0.0
				_last_pos = global_position
			if _sidestep > 0.0:
				_sidestep -= delta
				v = (_side_dir * 0.8 + to.normalized() * 0.2).normalized() * speed
			velocity.x = v.x
			velocity.z = v.z
			face_dir = to
		else:
			velocity.x = 0
			velocity.z = 0
			if _at_job and _job >= 0:
				face_dir = (_mate.global_position if is_instance_valid(_mate) and _where(_job) == "mate" else _job_face) - global_position
			elif p and dp < 5.0 and not Game.is_night():
				face_dir = p.global_position - global_position
			elif is_trader:
				face_dir = Vector3.RIGHT
	if _kneel > 0.0 and is_instance_valid(_patient):        # kneeling by the fallen
		velocity.x = 0
		velocity.z = 0
		face_dir = _patient.global_position - global_position
	if not is_on_floor():
		velocity.y -= 12.0 * delta
	else:
		velocity.y = 0
	move_and_slide()

	# night guard duty: shoot the closest visible mutant
	_shoot_cd -= delta
	if not Game.monsters.is_empty() and not is_trader and Game.emission == 0:
		_look_cd -= delta
		if _look_cd <= 0.0:
			_look_cd = 0.25
			_foe = _closest_monster(38.0)
		var m = _foe if is_instance_valid(_foe) and not _foe.dead else null
		if m:
			face_dir = m.global_position - global_position
			model.aim_pitch = clampf(atan2(face_dir.y - 0.6, Vector2(face_dir.x, face_dir.z).length()), -0.7, 0.7)
			_aim_t = 1.6
			if _shoot_cd <= 0.0:
				if _burst <= 0:
					_burst = randi_range(2, 4)
				_burst -= 1
				_shoot_cd = 0.11 if _burst > 0 else randf_range(1.1, 2.1)
				_shoot(m)

	face_dir.y = 0
	if face_dir.length() > 0.1:
		var yaw := atan2(-face_dir.x, -face_dir.z)
		rotation.y = lerp_angle(rotation.y, yaw, delta * 6.0)
	model.walk = Vector2(velocity.x, velocity.z).length()
	var lv := global_transform.basis.inverse() * velocity
	model.heading = atan2(-lv.x, -lv.z) if model.walk > 0.15 else 0.0
	model.talking = talking
	_stride += model.walk * delta
	if _stride > (2.0 if run else 1.3) and dp < 26.0:
		_stride = 0.0
		Sfx.at(Sfx.surface(global_position, shelter > 0), global_position, -10.0, 2.2, 0.1)
	if _aim_t > 0.0 and _aim_t <= delta and _shots > 0:      # it's over: a fresh magazine
		_shots = 0
		model.act("rifle-reload", {"only": Person.UPPER})
	_aim_t = maxf(0.0, _aim_t - delta)
	if not is_trader:
		model.pose = "aim" if _aim_t > 0.0 else ("stand" if run or model.walk > 0.2 or talking else _job_pose())
	# people look at you when you come close
	model.look = p.global_position + Vector3(0, 1.6, 0) if p and dp < 6.0 and _aim_t <= 0.0 else Vector3.INF

	# emission damage if caught outside
	if Game.emission == 2 and shelter <= 0:
		hurt(6.0 * delta, "the emission")

func _closest_monster(r: float) -> Node3D:
	var best: Node3D = null
	var bd := r
	for m in Game.monsters:
		if not is_instance_valid(m) or m.dead:
			continue
		var d := global_position.distance_to(m.global_position)
		if d < bd:
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), m.global_position + Vector3(0, 0.8, 0), Game.LAYER_WORLD)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				best = m
				bd = d
	return best

func _shoot(m: Node3D) -> void:
	if _barrel == null and model.gun:
		_barrel = Fx.make_flash(1.3)
		_barrel.position = Vector3(0, 0.06, -0.62)
		model.gun.add_child(_barrel)
	# not with you in the way
	if Game.player and not Game.player.dead:
		var you: Vector3 = Game.player.global_position + Vector3(0, 1.0, 0)
		if Geometry3D.get_closest_point_to_segment(you, global_position + Vector3(0, 1.45, 0), m.global_position + Vector3(0, 0.75, 0)).distance_to(you) < 0.8:
			return
	flash.light_energy = 6.0
	_shots += 1
	model.kick()
	var from := global_position + Vector3(0, 1.45, 0)
	if _barrel and model.gun.visible:
		Fx.fire_flash(_barrel, 1.3)
		from = _barrel.global_position
	Sfx.at("npc_shot", from, -1.0, 24.0, 0.06)
	var at: Vector3 = m.global_position + Vector3(0, 0.75, 0)
	var good := randf() < (0.5 if global_position.distance_to(at) < 9.0 else 0.22)
	if not good:
		at += Vector3(randf_range(-1, 1), randf_range(-0.6, 0.8), randf_range(-1, 1)) * 1.2
	var dir := (at - from).normalized()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 90.0, Game.LAYER_WORLD | (Game.LAYER_MONSTER if good else 0)))
	var end: Vector3 = hit.position if hit else from + dir * 90.0
	Fx.now.tracer(from, at if good else end)
	if good:
		m.hit(14.0, self, at, dir)
	elif hit:
		get_tree().current_scene.bullet_hit(hit, dir)
	# close to your ear
	var p := Game.player
	if p and not p.dead:
		var ear := p.global_position + Vector3(0, 1.6, 0)
		var c := Geometry3D.get_closest_point_to_segment(ear, from, end)
		if c.distance_to(ear) < 2.2 and from.distance_to(ear) > 5.0:
			Sfx.at("whiz", c, 0.0, 4.0)
