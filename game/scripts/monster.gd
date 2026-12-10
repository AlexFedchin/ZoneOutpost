extends CharacterBody3D
## Night mutant. Follows the navmesh to the outpost, attacks whoever is near.

const KINDS := {
	"dog":   {"hp": 60.0,  "speed": 7.5, "dmg": 9.0,  "reward": 40,  "label": "a mutant dog", "size": 0.8},
	"husk":  {"hp": 150.0, "speed": 3.4, "dmg": 16.0, "reward": 90,  "label": "a husk", "size": 1.0},
	"snork": {"hp": 110.0, "speed": 5.6, "dmg": 18.0, "reward": 120, "label": "a snork", "size": 1.0},
	"tushkano": {"hp": 22.0, "speed": 6.4, "dmg": 5.0, "reward": 20, "label": "a tushkano", "size": 0.45},
	"brute": {"hp": 520.0, "speed": 2.7, "dmg": 34.0, "reward": 300, "label": "a brute", "size": 1.6},
}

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
	cs.scale = Vector3.ONE * s
	add_child(cs)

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
	var k := 0.62 / maxf(0.01, head.y - foot.y)
	var turn := Basis(Quaternion(fwd, Vector3.FORWARD))
	n.transform = Transform3D(turn.scaled(Vector3.ONE * k), -(turn * foot) * k + Vector3(0, 0.05, 0))
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func hear_shot(_at: Vector3) -> void:
	pass

func hit(amount: float, by: Node) -> void:
	if dead:
		return
	hp -= amount
	_flash = 0.12
	if hp > 0.0 and _hit_snd <= 0.0:
		_hit_snd = 0.5
		_voice("pain", 0.0)
	if by == Game.player:
		Sfx.fight()
	if by == Game.player:
		target = by
	if hp <= 0.0:
		_die(by)

## This kind's growl, shout, yelp or last breath.
func _voice(what: String, db: float, size := 9.0) -> void:
	var who := "rat" if kind == "tushkano" else kind
	if kind == "tushkano" and what in ["attack", "pain"]:
		what = "idle"
	Sfx.at("%s_%s" % [who, what], global_position + Vector3(0, 1.0, 0), db - 5.0, size, 0.1)

func _die(by: Node) -> void:
	dead = true
	_voice("die", 1.0)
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
	if p and not p.dead:
		var d := global_position.distance_to(p.global_position)
		if d < best_d:
			best = p
			best_d = d
	for n in Game.npcs:
		if is_instance_valid(n) and n.alive and not n.is_trader:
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
	_flash = maxf(0.0, _flash - delta)
	_hit_snd = maxf(0.0, _hit_snd - delta)
	_leap -= delta
	_mat.emission_enabled = _flash > 0.0
	_mat.emission = Color(0.8, 0.1, 0.05)
	if _growl_cd <= 0.0:
		_growl_cd = randf_range(6.0, 14.0)
		if kind == "dog" and target == null and randf() < 0.3:
			Sfx.at("dog_howl", global_position, -4.0, 16.0)
		else:
			_voice("idle", -2.0, 11.0)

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
		if target and is_instance_valid(target) and not ("dead" in target and target.dead) and not ("alive" in target and not target.alive):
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

	var reach: float = 1.6 * float(KINDS[kind]["size"])
	if not fleeing and target and dist_goal < reach:
		velocity.x = 0.0
		velocity.z = 0.0
		if _attack_cd <= 0.0:
			_attack_cd = 1.1
			_voice("attack", 1.0)
			if person:
				person.strike = 1.0
				create_tween().tween_property(person, "strike", 0.0, 0.6)
			body.position.z = -0.3
			create_tween().tween_property(body, "position:z", 0.0, 0.25)
			if target.has_method("hurt"):
				target.hurt(dmg, label)
	elif not fleeing and target == null and dist_goal < 4.0:
		velocity.x = 0.0
		velocity.z = 0.0
		if _attack_cd <= 0.0:
			_attack_cd = 1.4
			_voice("attack", 0.0)
			Sfx.at(["barricade", "imp_wood", "imp_metal"][randi() % 3], global_position, 0.0, 12.0)
			get_parent().damage_base(dmg, label)
	else:
		var v := to.normalized() * speed * (1.25 if fleeing else 1.0)
		velocity.x = v.x
		velocity.z = v.z
	if not is_on_floor():
		velocity.y -= 12.0 * delta
	else:
		velocity.y = 0.0
		# snorks and tushkanos spring at you
		if kind in ["snork", "tushkano"] and target and _leap <= 0.0 and dist_goal < 8.0 and dist_goal > 3.0:
			_leap = randf_range(2.5, 5.0)
			velocity = to.normalized() * speed * 1.9 + Vector3(0, 4.2, 0)
			_voice("attack", 0.0)
	move_and_slide()

	var flat := Vector2(velocity.x, velocity.z)
	if flat.length() > 0.2:
		var yaw := atan2(-velocity.x, -velocity.z)
		rotation.y = lerp_angle(rotation.y, yaw, delta * 8.0)
		_stride += delta * flat.length()
		if _stride > (2.2 if kind in ["dog", "snork", "tushkano"] else 1.4):
			_stride = 0.0
			if kind == "brute":
				Sfx.at("thump", global_position, -6.0, 7.0, 0.1, 0.8)
			else:
				Sfx.at(Sfx.surface(global_position, false), global_position, -16.0 if kind == "tushkano" else -8.0, 2.6, 0.1, 0.9)
		if person == null:
			_phase += delta * flat.length() * 2.2
			body.position.y = absf(sin(_phase)) * (0.08 if kind != "tushkano" else 0.3)
			body.rotation.x = sin(_phase * 0.5) * 0.06
	if person:
		person.walk = flat.length()
