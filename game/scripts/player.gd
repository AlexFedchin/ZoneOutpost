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
var muzzle: OmniLight3D
var gun: Node3D
var anim: AnimationPlayer
const RELOAD := 2.4
var _stride := 0.0
var _air := 0.0
var _hurt_snd := 0.0
var _sway := Vector2.ZERO        # the rifle lags behind the view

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

	_make_gun()
	muzzle = OmniLight3D.new()
	muzzle.light_color = Color(1.0, 0.75, 0.4)
	muzzle.light_energy = 0.0
	muzzle.omni_range = 7.0
	muzzle.position = Vector3(0.1, -0.08, -1.15)
	cam.add_child(muzzle)

	mag = mag_size()

## Arms and rifle, animated. The model is drawn around a "head camera" bone,
## so that bone goes where our camera is.
func _make_gun() -> void:
	gun = Node3D.new()
	cam.add_child(gun)
	var m: Node3D = (load("res://assets/m/fpsak.glb") as PackedScene).instantiate()
	gun.add_child(m)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var rel := m.global_transform.affine_inverse() * sk.global_transform
	# the model looks along -Y with Z up
	m.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0.02, -0.25, -0.015)) * rel.affine_inverse()
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.extra_cull_margin = 2.0
		for si in g.mesh.get_surface_count():
			var mt := g.mesh.surface_get_material(si).duplicate() as BaseMaterial3D
			mt.metallic_specular = 0.35
			g.set_surface_override_material(si, mt)
	anim = m.find_children("*", "AnimationPlayer", true, false)[0]
	anim.playback_default_blend_time = 0.18
	for n in ["Idle", "Walk", "Run"]:
		anim.get_animation("Rig|AK_" + n).loop_mode = Animation.LOOP_LINEAR
	anim.play("Rig|AK_Draw")

func _play(n: String, speed := 1.0, blend := -1.0) -> void:
	if anim.current_animation != "Rig|AK_" + n or n == "Shot":
		anim.play("Rig|AK_" + n, blend, speed)

## Which way the hands should be moving now.
func _animate_hands(moving: float) -> void:
	var busy := anim.current_animation in ["Rig|AK_Draw", "Rig|AK_Shot"] and anim.is_playing()
	if reloading > 0.0:
		_play("Reload" if mag > 0 else "Reload_full", anim.get_animation("Rig|AK_Reload" + ("" if mag > 0 else "_full")).length / RELOAD, 0.15)
	elif busy:
		pass
	elif moving > 5.2 and is_on_floor():
		_play("Run", 1.0, 0.25)
	elif moving > 0.6 and is_on_floor():
		_play("Walk", clampf(moving / WALK, 0.6, 1.3), 0.25)
	else:
		_play("Idle", 1.0, 0.3)

func _unhandled_input(e: InputEvent) -> void:
	if dead or frozen:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-e.relative.x * SENS * Settings.mouse)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * SENS * Settings.mouse, -1.45, 1.45)
		_sway = (_sway + Vector2(e.relative.x, e.relative.y) * 0.00022).clamp(Vector2(-0.05, -0.05), Vector2(0.05, 0.05))
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and get_parent().started:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
		Sfx.play("torch", -8.0)
	elif e.is_action_pressed("reload"):
		_reload()
	elif e.is_action_pressed("medkit"):
		if Game.medkits > 0 and health < 100.0:
			Game.medkits -= 1
			health = minf(100.0, health + 55.0)
			Game.notify.emit("Medkit used")
			Sfx.play("medkit_open", -6.0)
			Sfx.later(0.5, "medkit_tear", -7.0)
			Sfx.later(1.1, "medkit_rip", -8.0)
			Sfx.later(1.5, "medkit_pills", -10.0)
	elif e.is_action_pressed("interact"):
		var hit := _ray(3.2, Game.LAYER_WORLD | Game.LAYER_NPC)
		if hit and hit.collider.has_method("interact"):
			hit.collider.interact(self)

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
	if reloading > 0.0 or mag >= mag_size() or Game.ammo <= 0:
		return
	reloading = RELOAD
	Sfx.play("cloth", -12.0)
	Sfx.later(0.45, "mag_out", -4.0)
	Sfx.later(1.25, "mag_in", -4.0)
	if mag <= 0:
		Sfx.later(1.85, "bolt", -4.0)
	else:
		Sfx.later(1.95, "ak_handle", -8.0)

func _physics_process(delta: float) -> void:
	hurt_flash = maxf(0.0, hurt_flash - delta)
	if dead:
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	muzzle.light_energy = maxf(0.0, muzzle.light_energy - delta * 60.0)
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			var need := mag_size() - mag
			var take := mini(need, Game.ammo)
			mag += take
			Game.ammo -= take

	var input := Vector2.ZERO
	if not frozen:
		input = Input.get_vector("left", "right", "fwd", "back")
	var sprint := Input.is_action_pressed("sprint") and input.y < 0.0
	var speed := SPRINT if sprint else WALK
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
	recoil = lerpf(recoil, 0.0, delta * 12.0)
	_animate_hands(moving)
	_sway = _sway.lerp(Vector2.ZERO, delta * 8.0)
	gun.position = Vector3(_sway.x * 0.5, _sway.y * 0.4, recoil * 0.025)
	gun.rotation = Vector3(_sway.y + recoil * 0.02, _sway.x, _sway.x * 0.6)

	if not frozen and Input.is_action_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_fire()

	# emission damage outside shelters
	if Game.emission == 2 and shelter <= 0:
		hurt(9.0 * delta, "the emission")

	if global_position.length() > 32.0:
		last_outside_base = Time.get_ticks_msec() / 1000.0

func _fire() -> void:
	if fire_cd > 0.0 or reloading > 0.0:
		return
	if mag <= 0:
		if Input.is_action_just_pressed("fire"):
			Sfx.play("dry_fire", -5.0)
		_reload()
		return
	mag -= 1
	fire_cd = 0.1
	recoil = 1.0
	cam.rotation.x = clampf(cam.rotation.x + 0.012, -1.45, 1.45)
	rotate_y(randf_range(-0.004, 0.004))
	muzzle.light_energy = 6.0
	_play("Shot", 1.6, 0.02)
	anim.seek(0.0)
	Sfx.play("ak", -10.0, 0.04)
	Sfx.later(randf_range(0.35, 0.5), "casing", -20.0)
	var spread := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.008
	var from := cam.global_position
	var dirv := (-cam.global_transform.basis.z + cam.global_transform.basis * spread).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + dirv * 200.0,
		Game.LAYER_WORLD | Game.LAYER_NPC | Game.LAYER_MONSTER, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		get_parent().spawn_impact(hit.position, hit.normal, hit.collider.is_in_group("monster"))
		_impact_sound(hit)
		if hit.collider.has_method("hit") and hit.collider.is_in_group("monster"):
			hit.collider.hit(damage_per_shot(), self)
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

func _impact_sound(hit: Dictionary) -> void:
	var at: Vector3 = hit.position
	if hit.collider.is_in_group("monster"):
		Sfx.at("imp_flesh", at, 0.0, 6.0)
		return
	var w = get_parent().world
	var low: bool = shelter <= 0 and at.y - w.ground.at(at.x, at.z) < 0.12
	var what := "imp_hard"
	if low and w.ground.kind(at.x, at.z) in ["soil", "dirt"]:
		what = "imp_dirt"
	elif hit.collider in w.crates:
		what = "imp_wood"
	elif not low and randf() < 0.3:
		what = "imp_metal"
	Sfx.at(what, at, -4.0, 6.0, 0.12)
	if what != "imp_dirt" and randf() < 0.14:
		Sfx.at("ricochet", at, -8.0, 8.0, 0.1)

func hurt(amount: float, by: String) -> void:
	if dead:
		return
	if _hurt_snd <= (1.1 if amount > 3.0 else 0.0):
		_hurt_snd = 1.6
		Sfx.play("hurt" if randf() < 0.5 else "hurtb", -6.0)
		if amount > 3.0:
			Sfx.play("claw", -8.0)
	amount *= 1.0 - 0.15 * int(Game.upg["armor"])
	health -= amount
	hurt_flash = 0.35
	if health <= 0.0:
		health = 0.0
		dead = true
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
	mag = mag_size()
