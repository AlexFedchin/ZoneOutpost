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
var gun_rest := Vector3(0.2, -0.25, -0.42)
var shot_player: AudioStreamPlayer
var _bob := 0.0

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
	muzzle.position = Vector3(0.22, -0.15, -1.1)
	cam.add_child(muzzle)

	shot_player = AudioStreamPlayer.new()
	shot_player.stream = Game.gunshot()
	shot_player.volume_db = -4.0
	shot_player.max_polyphony = 4
	add_child(shot_player)
	mag = mag_size()

func _make_gun() -> void:
	gun = Node3D.new()
	gun.position = gun_rest
	cam.add_child(gun)
	var ak := Game.load_glb("res://assets/models/ak74.glb")
	if ak:
		gun.add_child(ak)
		var bb := Game.local_aabb(ak)
		var longest := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		var s := 0.8 / longest if longest > 0.0 else 1.0
		ak.scale = Vector3.ONE * s
		# point the longest axis along -Z (forward)
		ak.rotation_degrees.y = -90.0 if bb.size.x == longest else 180.0
		ak.position = -bb.get_center() * s
		ak.position = Basis.from_euler(ak.rotation) * ak.position
		for mi in ak.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.1, 0.8)
		mi.mesh = bm
		mi.material_override = Game.flat(Color(0.1, 0.1, 0.1), 0.5)
		gun.add_child(mi)

func _unhandled_input(e: InputEvent) -> void:
	if dead or frozen:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-e.relative.x * SENS * Settings.mouse)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * SENS * Settings.mouse, -1.45, 1.45)
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and get_parent().started:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
	elif e.is_action_pressed("reload"):
		_reload()
	elif e.is_action_pressed("medkit"):
		if Game.medkits > 0 and health < 100.0:
			Game.medkits -= 1
			health = minf(100.0, health + 55.0)
			Game.notify.emit("Medkit used")
	elif e.is_action_pressed("interact"):
		var hit := _ray(3.2, Game.LAYER_WORLD | Game.LAYER_NPC)
		if hit and hit.collider.has_method("interact"):
			hit.collider.interact(self)

func focus_target() -> Object:
	var hit := _ray(3.2, Game.LAYER_WORLD | Game.LAYER_NPC)
	if hit and hit.collider.has_method("prompt"):
		return hit.collider
	return null

func _ray(dist: float, mask: int) -> Dictionary:
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * dist
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func _reload() -> void:
	if reloading > 0.0 or mag >= mag_size() or Game.ammo <= 0:
		return
	reloading = 2.0

func _physics_process(delta: float) -> void:
	if dead:
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta)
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
	move_and_slide()

	# weapon sway / bob / recoil
	var moving := Vector2(velocity.x, velocity.z).length()
	_bob += delta * moving * 1.6
	recoil = lerpf(recoil, 0.0, delta * 12.0)
	var target := gun_rest + Vector3(sin(_bob) * 0.012, absf(cos(_bob)) * 0.012, recoil * 0.06)
	if reloading > 0.0:
		target += Vector3(0, -0.18, 0.05)
	gun.position = gun.position.lerp(target, delta * 14.0)
	gun.rotation.x = lerpf(gun.rotation.x, recoil * 0.12, delta * 20.0)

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
		_reload()
		return
	mag -= 1
	fire_cd = 0.1
	recoil = 1.0
	cam.rotation.x = clampf(cam.rotation.x + 0.012, -1.45, 1.45)
	rotate_y(randf_range(-0.004, 0.004))
	muzzle.light_energy = 6.0
	shot_player.pitch_scale = randf_range(0.92, 1.08)
	shot_player.play()
	var spread := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.008
	var from := cam.global_position
	var dirv := (-cam.global_transform.basis.z + cam.global_transform.basis * spread).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + dirv * 200.0,
		Game.LAYER_WORLD | Game.LAYER_NPC | Game.LAYER_MONSTER, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		get_parent().spawn_impact(hit.position, hit.normal, hit.collider.is_in_group("monster"))
		if hit.collider.has_method("hit") and hit.collider.is_in_group("monster"):
			hit.collider.hit(damage_per_shot(), self)
	get_tree().call_group("monster", "hear_shot", global_position)

func hurt(amount: float, by: String) -> void:
	if dead:
		return
	amount *= 1.0 - 0.15 * int(Game.upg["armor"])
	health -= amount
	hurt_flash = 0.35
	if health <= 0.0:
		health = 0.0
		dead = true
		Game.log_event("Newbie was killed by %s and dragged back to the bunker by the others." % by)
		died.emit()

func respawn(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	health = 60.0
	dead = false
	mag = mag_size()
