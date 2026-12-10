extends CharacterBody3D
## First-person player: move, shoot, reload, flashlight, interact, medkits.

signal died

const WALK := 4.2
const SPRINT := 7.2
const JUMP := 4.6
const SENS := 0.0022

var health := 100.0
var shelter := 0
var frozen := false          # true while a dialogue/trade panel is open
var mag := 30
var reloading := 0.0
var fire_cd := 0.0
var recoil := 0.0
var dead := false
var hurt_flash := 0.0
var last_outside_base := 0.0

var cam: Camera3D
var flashlight: SpotLight3D
var gun: ViewModel
var weapon := "ak"           # or "pm"
var pm_mag := 8
var legs: Person
const PM_MAG := 8
const RELOAD := {"ak": 2.4, "pm": 1.7}
var _shake := 0.0
var _empty := false          # the magazine was empty when you began to reload
var _stride := 0.0
var _air := 0.0
var _hurt_snd := 0.0
var _bloom := 0.0            # error added by firing, radians
var _since := 9.0            # seconds since the last shot
var _kick := Vector2.ZERO    # how fast recoil is turning the view: yaw, pitch
var _pull := 0.0             # to which side the gun climbs just now
var last_dir := Vector3.ZERO # where the last bullet went
const BLOOM := {"ak": 0.0045, "pm": 0.008}
const BLOOM_MAX := 0.04
var aim_at: Node3D           # the mutant the aim is on
var _aim_lost := 0.0
const AIM_WALK := 2.1
const AIM_FOV := 48.0
const AIM_FAR := 80.0
const AIM_CONE := 0.9        # radians from where you look, when you are only shooting
const AIM_NEAR := 8.0        # closer than this, any direction

func mag_size() -> int:
	return 30 + 10 * int(Game.upg["mag"])

func damage_per_shot() -> float:
	return 34.0 * (1.0 + 0.3 * int(Game.upg["damage"]))

func _ready() -> void:
	collision_layer = Game.LAYER_PLAYER
	collision_mask = Game.LAYER_WORLD | Game.LAYER_NPC
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)

	cam = Camera3D.new()
	cam.position.y = 1.65
	cam.fov = 75.0
	cam.near = 0.05
	cam.far = 3500.0
	add_child(cam)
	cam.current = true

	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.93, 0.8)
	flashlight.light_energy = 3.0
	flashlight.spot_range = 35.0
	flashlight.spot_angle = 24.0
	flashlight.spot_attenuation = 0.8
	flashlight.shadow_enabled = true
	flashlight.position = Vector3(0.15, -0.1, 0)
	flashlight.visible = false
	cam.add_child(flashlight)

	gun = ViewModel.new()
	cam.add_child(gun)
	# look down and you have legs
	legs = Person.make("mercst", "stand", false)
	legs.legs_only = true
	legs.position.z = 0.04
	add_child(legs)

	mag = mag_size()

func _unhandled_input(e: InputEvent) -> void:
	if dead or frozen:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var turn: float = SENS * Settings.mouse * cam.fov / 75.0
		rotate_y(-e.relative.x * turn)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * turn, -1.45, 1.45)
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and get_parent().started:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
		Sfx.play("torch", -8.0)
	elif e.is_action_pressed("reload"):
		_reload()
	elif e.is_action_pressed("medkit"):
		use_medkit()
	elif e.is_action_pressed("weapon1"):
		take("ak")
	elif e.is_action_pressed("weapon2"):
		take("pm")
	elif e.is_action_pressed("weapon_other"):
		take("pm" if weapon == "ak" else "ak")
	elif e.is_action_pressed("interact"):
		var hit := _ray(3.2, Game.LAYER_WORLD | Game.LAYER_NPC)
		if hit and hit.collider.has_method("interact"):
			hit.collider.interact(self)

func use_medkit() -> bool:
	if dead or Game.medkits <= 0 or health >= 100.0:
		return false
	Game.medkits -= 1
	health = minf(100.0, health + 55.0)
	Blackbox.note("medkit", {"hp": int(health), "left": Game.medkits})
	Game.notify.emit("Medkit used")
	Sfx.play("medkit_open", -6.0)
	Sfx.later(0.5, "medkit_tear", -7.0)
	Sfx.later(1.1, "medkit_rip", -8.0)
	Sfx.later(1.5, "medkit_pills", -10.0)
	return true

func take(w: String) -> void:
	if w == weapon or dead:
		return
	weapon = w
	reloading = 0.0
	fire_cd = 0.45
	gun.swap(w)
	Sfx.play("cloth", -10.0)
	Sfx.later(0.2, "ak_handle", -10.0)
	Blackbox.note("weapon", {"to": w})

## Rounds in the gun you hold, how many fit, and how many you have for it.
func rounds() -> int:
	return mag if weapon == "ak" else pm_mag
func rounds_max() -> int:
	return mag_size() if weapon == "ak" else PM_MAG
func spare() -> int:
	return Game.ammo if weapon == "ak" else Game.pm_ammo

func focus_target() -> Object:
	var hit := _ray(3.2, Game.LAYER_WORLD | Game.LAYER_NPC)
	if hit and hit.collider.has_method("prompt"):
		return hit.collider
	return null

## The stalker you are looking at, if they are close.
func person_ahead() -> Node3D:
	var hit := _ray(4.2, Game.LAYER_WORLD | Game.LAYER_NPC)
	if hit and hit.collider.is_in_group("npc") and hit.collider.alive:
		return hit.collider
	return null

## Shot: the knees go, you pitch forward and end up on your side on the ground.
func fall(from: Vector3) -> void:
	hurt_flash = 0.35
	Sfx.play("death", -5.0)
	Sfx.later(0.6, "bodyfall", 0.0)
	gun.visible = false
	var tw := create_tween().set_parallel()
	tw.tween_property(cam, "position:y", 1.15, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(cam, "rotation:x", -0.45, 0.28)
	tw.tween_property(cam, "rotation:z", 0.16, 0.28)
	tw.chain().tween_property(cam, "position:y", 0.22, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(cam, "rotation:x", 0.06, 0.5)
	tw.tween_property(cam, "rotation:z", 1.32, 0.46).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_property(cam, "position:y", 0.27, 0.1)
	tw.chain().tween_property(cam, "position:y", 0.22, 0.16)
	await tw.finished

func _ray(dist: float, mask: int) -> Dictionary:
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * dist
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func _reload() -> void:
	if reloading > 0.0 or rounds() >= rounds_max():
		return
	if spare() <= 0:
		if rounds() <= 0:
			_out_of_ammo()
		return
	reloading = RELOAD[weapon]
	_empty = rounds() <= 0
	Blackbox.note("reload", {"weapon": weapon, "left": rounds(), "spare": spare()})
	Sfx.play("cloth", -12.0)
	if weapon == "pm":
		Sfx.later(0.35, "pm_mag_out", -6.0)
		Sfx.later(0.95, "pm_mag_in", -5.0)
		if _empty:
			Sfx.later(1.35, "bolt", -10.0)
		return
	Sfx.later(0.45, "mag_out", -4.0)
	Sfx.later(1.25, "mag_in", -4.0)
	if _empty:
		Sfx.later(1.85, "bolt", -4.0)
	else:
		Sfx.later(1.95, "ak_handle", -8.0)

## The gun is empty and so are your pockets: take the other one.
func _out_of_ammo() -> void:
	var other := "pm" if weapon == "ak" else "ak"
	var has := Game.pm_ammo + pm_mag if other == "pm" else Game.ammo + mag
	Blackbox.note("no_ammo", {"weapon": weapon, "other": has})
	if has > 0:
		Game.notify.emit("No more rifle rounds. Pistol!" if other == "pm" else "No more pistol rounds. Rifle!")
		take(other)
	else:
		Game.notify.emit("Out of ammunition. Get to Kuzmich in the bunker.")

## "Aim for me": turns you towards a mutant and stays on it until it is dead.
func _process(delta: float) -> void:
	_since += delta
	if not dead:
		rotate_y(_kick.x * delta)
		cam.rotation.x = clampf(cam.rotation.x + _kick.y * delta, -1.45, 1.45)
	_kick *= exp(-14.0 * delta)
	var on := Settings.aim > 0 and not dead and not frozen and (Input.is_action_pressed("aim")
		or (Settings.aim == 2 and Input.is_action_pressed("fire")))
	if not on:
		aim_at = null
		return
	if not _aimable(aim_at):
		aim_at = _find_target()
		_aim_lost = 0.0
	elif _clear_to(aim_at):
		_aim_lost = 0.0
	else:
		_aim_lost += delta
		if _aim_lost > 0.3:
			aim_at = _find_target()
			_aim_lost = 0.0
	if aim_at == null:
		return
	var at := _aim_point(aim_at)
	if at == Vector3.INF:
		at = aim_at.chest()
	var d: Vector3 = at - cam.global_position
	# it does not hold the gun down for you
	var k := 1.0 - exp(-(5.0 if _since < 0.25 else 16.0) * delta)
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), k)
	cam.rotation.x = clampf(lerpf(cam.rotation.x, atan2(d.y, Vector2(d.x, d.z).length()), k), -1.45, 1.45)

## How far off a bullet can go, radians. Nothing when you look down the sights.
func error() -> float:
	if gun.ads >= 1.0:
		return 0.0
	var e := 0.012 if weapon == "ak" else 0.010
	e += 0.011 * minf(Vector2(velocity.x, velocity.z).length() / WALK, 2.0)
	if not is_on_floor():
		e += 0.025
	return (e + _bloom) * (1.0 - gun.ads)

func _aimable(m) -> bool:
	return is_instance_valid(m) and not m.dead and not m.fleeing and cam.global_position.distance_to(m.chest()) < AIM_FAR

## Nothing in the way, a friend included.
func _clear_to(m: Node3D) -> bool:
	return _aim_point(m) != Vector3.INF

## The chest, or above it if that is behind something.
func _aim_point(m: Node3D) -> Vector3:
	for k in [1.0, 1.5]:
		var at: Vector3 = m.chest(k)
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, at, Game.LAYER_WORLD | Game.LAYER_NPC, [get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return at
	return Vector3.INF

## The one nearest to where you look, close ones first.
func _find_target() -> Node3D:
	var best: Node3D = null
	var best_s := INF
	var wide := Input.is_action_pressed("aim")      # asked for: look all round
	for m in Game.monsters:
		if not _aimable(m):
			continue
		var to: Vector3 = m.chest() - cam.global_position
		var d := to.length()
		var a := (-cam.global_transform.basis.z).angle_to(to)
		var s := a + d * 0.03 - (2.5 if d < AIM_NEAR else 0.0)
		if (wide or a < AIM_CONE or d < AIM_NEAR) and s < best_s and _clear_to(m):
			best = m
			best_s = s
	return best

func _physics_process(delta: float) -> void:
	hurt_flash = maxf(0.0, hurt_flash - delta)
	if dead:
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	if _since > 0.15:
		_bloom = move_toward(_bloom, 0.0, delta * 0.07)
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			var n := mini(rounds_max() - rounds(), spare())
			if weapon == "ak":
				mag += n
				Game.ammo -= n
			else:
				pm_mag += n
				Game.pm_ammo -= n

	var input := Vector2.ZERO
	if not frozen:
		input = Input.get_vector("left", "right", "fwd", "back")
	gun.aim = Input.is_action_pressed("aim") and not frozen
	# no running with the gun at your eye. While you reload it is not there
	var aiming := reloading <= 0.0 and (gun.aim or is_instance_valid(aim_at))
	var sprint := Input.is_action_pressed("sprint") and input.y < 0.0 and not aiming
	var speed := SPRINT if sprint else (AIM_WALK if aiming else WALK)
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var accel := 10.0 if is_on_floor() else 2.0
	velocity.x = lerpf(velocity.x, dir.x * speed, accel * delta)
	velocity.z = lerpf(velocity.z, dir.z * speed, accel * delta)
	if not is_on_floor():
		velocity.y -= 12.0 * delta
	elif Input.is_action_just_pressed("jump") and not frozen:
		velocity.y = JUMP
		Sfx.play("cloth", -10.0)
	move_and_slide()
	_steps(delta)

	# weapon sway / bob / recoil
	var moving := Vector2(velocity.x, velocity.z).length()
	gun.animate(delta, moving, is_on_floor(), reloading > 0.0, RELOAD[weapon], _empty if reloading > 0.0 else rounds() <= 0)
	legs.walk = moving
	legs.visible = cam.rotation.x < -0.35 and not frozen      # only worth drawing when you look down
	_shake = lerpf(_shake, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	cam.rotation.z = sin(Time.get_ticks_msec() * 0.07) * _shake * (0.012 + 0.008 * gun.ads)
	cam.fov = lerpf(75.0, AIM_FOV, smoothstep(0.0, 1.0, gun.ads)) + _shake * 0.9 * (1.0 - 0.6 * gun.ads)

	if not frozen and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Input.is_action_pressed("fire") if weapon == "ak" else Input.is_action_just_pressed("fire"):
			_fire()

	# emission damage outside shelters
	if Game.emission == 2 and shelter <= 0:
		hurt(9.0 * delta, "the emission")

	if global_position.length() > 32.0:
		last_outside_base = Time.get_ticks_msec() / 1000.0

func _fire() -> void:
	if fire_cd > 0.0 or reloading > 0.0 or gun.busy():
		return
	if rounds() <= 0:
		if Input.is_action_just_pressed("fire"):
			Sfx.play("dry_fire", -5.0)
			_reload()
		elif weapon == "ak" and spare() > 0:
			_reload()
		return
	if is_instance_valid(aim_at):
		Blackbox.count("aimed_shots")
	var ak := weapon == "ak"
	if ak:
		mag -= 1
	else:
		pm_mag -= 1
	fire_cd = 0.1 if ak else 0.14
	recoil = 1.0
	_shake = minf(1.6, _shake + (0.55 if ak else 0.8))
	gun.shot(rounds() <= 0)
	Sfx.play("ak" if ak else "pm", -5.0 if ak else -6.0, 0.04)
	Sfx.later(randf_range(0.35, 0.5), "casing", -18.0)
	Blackbox.count("shots" if ak else "pm_shots")
	# anywhere inside the crosshair, or exactly where the sights point
	var off := Vector2.from_angle(randf() * TAU) * tan(error()) * sqrt(randf())
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	if gun.ads > 0.0:
		fwd = fwd.slerp(gun.sight_dir(), gun.ads)
	var dirv := (fwd + cam.global_transform.basis * Vector3(off.x, off.y, 0)).normalized()
	last_dir = dirv
	# the gun jumps up and wanders to the sides, more the longer you fire
	var long := 1.0 + 0.7 * _bloom / BLOOM_MAX
	_pull = clampf(_pull * 0.8 + randf_range(-0.6, 0.6), -1.0, 1.0)
	_kick += Vector2(_pull * 0.005 + randf_range(-0.003, 0.003), randf_range(0.010, 0.016) if ak else randf_range(0.026, 0.036)) * long * (0.7 + 0.3 * gun.ads) * 14.0
	_bloom = minf(BLOOM_MAX, _bloom + float(BLOOM[weapon]))
	_since = 0.0
	var q := PhysicsRayQueryParameters3D.create(from, from + dirv * 200.0,
		Game.LAYER_WORLD | Game.LAYER_NPC | Game.LAYER_MONSTER, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	Fx.now.tracer(gun.muzzle.global_position, hit.position if hit else from + dirv * 200.0, 1.0 if randf() < 0.45 else 0.55)
	if hit:
		get_parent().bullet_hit(hit, dirv)
		if hit.collider.is_in_group("monster"):
			Blackbox.count("hits")
			hit.collider.hit(damage_per_shot() if ak else 26.0, self, hit.position, dirv)
	get_tree().call_group("monster", "hear_shot", global_position)

## Feet: a step for every stride, and a thud when you land.
func _steps(delta: float) -> void:
	_hurt_snd = maxf(0.0, _hurt_snd - delta)
	if not is_on_floor():
		_air += delta
		return
	var what := ""
	if _air > 0.3:
		Sfx.play("land", -11.0 + minf(_air, 1.2) * 6.0)
		_stride = 10.0
	_air = 0.0
	var v := Vector2(velocity.x, velocity.z).length()
	_stride += v * delta
	var run := v > 5.4
	if v > 0.8 and _stride > (2.35 if run else 1.75):
		_stride = 0.0
		what = Sfx.surface(global_position, shelter > 0)
		Sfx.play(what, (-4.0 if run else -8.0) - (3.0 if what == "step_concrete" else 0.0), 0.08)
		if what != "step_mud" and Game.wet > 0.5 and shelter <= 0:
			Sfx.play("step_mud", -24.0, 0.15)      # the water in it
		if run and randf() < 0.5:
			Sfx.play("cloth", -24.0, 0.1)

## `from` is where it came from, if from anywhere.
func hurt(amount: float, by: String, from := Vector3.INF) -> void:
	if dead:
		return
	if from != Vector3.INF:
		Game.hurt_from.emit(from)
		_shake = 1.6
	if _hurt_snd <= (1.1 if amount > 3.0 else 0.0):
		_hurt_snd = 1.6
		Sfx.play("hurt" if randf() < 0.5 else "hurtb", -6.0)
		if amount > 3.0:
			Sfx.play("claw", -8.0)
	amount *= 1.0 - 0.15 * int(Game.upg["armor"])
	health -= amount
	hurt_flash = 0.35
	if from != Vector3.INF:
		Blackbox.note("hurt", {"by": by, "n": snappedf(amount, 0.1), "hp": int(health), "dist": snappedf(global_position.distance_to(from), 0.1)})
	else:
		Blackbox.count("slow_damage", amount)
	if health <= 0.0:
		health = 0.0
		dead = true
		var d := Blackbox.state()
		d["by"] = by
		Blackbox.note("death", d)
		Sfx.play("death", -5.0)
		Sfx.later(0.5, "bodyfall", 0.0)
		Sfx.ui("sting_death", -6.0)
		Game.log_event("Newbie was killed by %s and dragged back to the bunker by the others." % by)
		died.emit()

func respawn(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	health = 60.0
	dead = false
	cam.position = Vector3(0, 1.65, 0)
	cam.rotation = Vector3.ZERO
	gun.visible = true
	reloading = 0.0
	# the others never let you go out with nothing
	mag = mag_size()
	pm_mag = PM_MAG
	Game.ammo = maxi(Game.ammo, 30)
	Game.pm_ammo = maxi(Game.pm_ammo, 24)
	Blackbox.note("respawn", Blackbox.state())
