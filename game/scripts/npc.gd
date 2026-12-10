extends CharacterBody3D
## A stalker living at the outpost. Idles by the fire in the day, guards a post
## at night, hides in the bunker during an emission, talks with the player.

var npc_name := "Stalker"
var persona := ""
var is_trader := false
var home := Vector3.ZERO
var post := Vector3.ZERO
var bunker := Vector3.ZERO
var bunker_door := Vector3(11.4, 0, -11.4)   # just outside the bunker door
var voice_id := ""

var alive := true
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
	return "Talk to " + npc_name + (" / trade" if is_trader else "")

func interact(_player) -> void:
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
	if not alive or is_trader or Game.test_mode:
		return
	hp -= amount
	_calm = 0.0
	Blackbox.count("stalker_damage", amount)
	if hp <= 0.0:
		alive = false
		collision_layer = 0
		Blackbox.note("stalker_died", {"who": npc_name, "by": by})
		Game.log_event("%s was killed by %s. The outpost lost a friend." % [npc_name, by])
		Game.notify.emit("%s is dead" % npc_name)
		Sfx.at("death", global_position + Vector3(0, 1.4, 0), 0.0, 8.0)
		Sfx.at("bodyfall", global_position, 0.0, 5.0)
		model.death = ["death-a", "death-b", "death-d"][randi() % 3]
		model.pose = "dead"
		model.walk = 0.0
		model.look = Vector3.INF
	else:
		model.flinch()
	if alive and _hurt_cd <= 0.0:
		_hurt_cd = 6.0
		speak(["Argh! It got me!", "Get it off me!", "I'm hit!"][randi() % 3])

func _choose_goal() -> Vector3:
	if is_trader:
		return home
	if Game.emission >= 1:
		return bunker
	if Game.is_night():
		return post
	return home

func _physics_process(delta: float) -> void:
	if not alive:
		return
	talking_cd = maxf(0.0, talking_cd - delta)
	_hurt_cd = maxf(0.0, _hurt_cd - delta)
	_calm += delta
	if _calm > 8.0:
		hp = minf(150.0, hp + delta * 3.0)      # patched up
	flash.light_energy = maxf(0.0, flash.light_energy - delta * 50.0)
	var p: Node3D = Game.player
	var dp := global_position.distance_to(p.global_position) if p else 999.0

	var base_goal := _choose_goal()
	if base_goal != _goal and (base_goal.distance_to(_goal) > 3.0 or Game.emission >= 1):
		_goal = base_goal
	if not Game.is_night() and Game.emission == 0 and not is_trader:
		_wander -= delta
		if _wander <= 0.0:
			_wander = randf_range(15.0, 40.0)
			_goal = home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))

	var run := Game.emission >= 1 or Game.is_night()
	var speed := 4.2 if run else 1.6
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
			if p and dp < 5.0 and not Game.is_night():
				face_dir = p.global_position - global_position
			elif is_trader:
				face_dir = Vector3.RIGHT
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
		model.pose = "aim" if _aim_t > 0.0 else ("stand" if run or model.walk > 0.2 or talking else idle)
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
