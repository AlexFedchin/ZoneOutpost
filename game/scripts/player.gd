extends CharacterBody3D
## First-person player: move, shoot, reload, flashlight, interact, medkits.

signal died

const WALK := 4.2
const SPRINT := 7.2
const JUMP := 4.6
const SENS := 0.0022

var health := 100.0
var shelter := 0
var safe := 0                # inside the bunker: friendly ground, the gun stays down
var frozen := false          # true while a dialogue/trade panel is open
var cinema := false          # the intro (intro.gd) has you: it walks you with `drive`, aims and fires
var drive := Vector3.ZERO    # (cinema) which way to walk, world space, as metres per second
var drive_aim := false       # (cinema) down the sights
var drive_low := false       # (cinema) the gun carried low, muzzle at the ground
var eye_h := 1.65            # (cinema) how high your eyes are: lower when you're down on the ground
var cine_bob := 1.0          # (cinema) how much the head moves with each step
var cine_head := Vector3.ZERO      # (cinema) the head's own lean: x, y in metres, z a roll in radians
var reloading := 0.0
var fire_cd := 0.0
var recoil := 0.0
var dead := false
var hurt_flash := 0.0
var last_outside_base := 0.0

var cam: Camera3D
var flashlight: SpotLight3D
var gun: ViewModel
var weapon := "ak"           # a gun (see guns.gd), or "knife"
var healing := false         # the needle is in your hand
var rush := 0.0              # 1 as it hits you
var _heal_step := 0
var skinning: Node3D         # the dead mutant you are cutting up
var legs: Person
var _shake := 0.0
var _empty := false          # the magazine was empty when you began to reload
var _stride := 0.0
var _air := 0.0
var _hurt_snd := 0.0
var _bloom := 0.0            # error added by firing, radians
var _since := 9.0            # seconds since the last shot
var _kick := Vector2.ZERO    # how fast recoil is turning the view: yaw, pitch
var _jolt := Vector2.ZERO    # the muzzle's jump that springs back: yaw, pitch, radians
var _jolt_v := Vector2.ZERO
var _pull := 0.0             # to which side the gun climbs just now
var last_dir := Vector3.ZERO # where the last bullet went
var rad_rate := 0.0          # radiation dose you are taking in, per second
var _extra_rad := 0.0
var _geiger := 0.0
var _crazy: AudioStreamPlayer
var _alarm_cd := 0.0
var _was_rate := 0.0
var _bolt_cd := 0.0
var _drift := Vector3.ZERO   # a pull (a vortex) for this frame
const BLOOM_MAX := 0.04
const AIM_WALK := 2.1
const SNEAK := 1.9
const EYE := 1.65            # how high your eyes are, standing...
const EYE_LOW := 1.02        # ...and crouching

var low := 0.0               # how far down you are: 0 standing, 1 crouching
var crouched := false        # you want to be down (or there is no room to stand up)
var _cap: CapsuleShape3D
var _cap_at: CollisionShape3D

var _kg := 0.0                   # what you carry (Items.carried), rechecked now and then
# the head as you walk (see _head): a few centimetres, under a degree, separate from the gun's bob
var head := Vector3.ZERO         # this frame's offset: x right, y up (metres), z roll (radians)
var _foot := false               # the foot that came down last: true the right
var _bob_amt := 0.0              # how much of the stride shows: 0 standing, 1 on the move
var _dip := 0.0                  # the knees taking a landing, metres (negative: down)
var _dip_v := 0.0
var _fall_v := 0.0               # how fast you were coming down, m/s (negative)
var _airborne := false
var _breath := 0.0
var _puff := 0.0                 # out of breath after a run: 0...1
var _settle: Tween               # the eye going back to its place after kneeling
var _kg_t := 0.0

func _ready() -> void:
	Game.gained.connect(func(_i, _n): _kg_t = 0.0)
	collision_layer = Game.LAYER_PLAYER
	collision_mask = Game.LAYER_WORLD | Game.LAYER_NPC
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_cap = cap
	_cap_at = cs

	cam = Camera3D.new()
	cam.position.y = 1.65
	cam.fov = 75.0
	cam.near = 0.05
	cam.far = 3500.0
	add_child(cam)
	cam.current = true

	flashlight = make_flashlight()
	cam.add_child(flashlight)

	gun = ViewModel.new()
	cam.add_child(gun)
	dress()

	take(first_gun())

## The torch, as a real one throws it: a bright hot spot with a fairly sharp edge, inside a
## wide dim spill that sits a touch off-centre (a cheap reflector is never quite true),
## and a beam you can see in fog, mist and dust. The spill is a second light, without
## shadows, under the first: hide the torch and both go. (dev/realism.gd calls this too.)
static func make_flashlight() -> SpotLight3D:
	var f := SpotLight3D.new()
	f.light_color = Color(1.0, 0.93, 0.8)
	f.light_energy = 2.4
	f.spot_range = 36.0
	f.spot_attenuation = 0.8         # with distance, as before
	f.spot_angle = 15.0              # the hot spot: flat in the middle, a defined edge
	f.spot_angle_attenuation = 2.0
	f.light_volumetric_fog_energy = 2.5
	f.shadow_enabled = true
	f.position = Vector3(0.15, -0.1, 0)
	f.visible = false
	var spill := SpotLight3D.new()
	spill.name = "Spill"
	spill.light_color = Color(1.0, 0.9, 0.74)     # the edge of the beam is warmer
	spill.light_energy = 1.0
	spill.spot_range = 30.0
	spill.spot_attenuation = 0.8
	spill.spot_angle = 32.0
	spill.spot_angle_attenuation = 0.7           # a soft fall to the rim
	spill.light_volumetric_fog_energy = 0.8
	spill.light_specular = 0.3
	spill.shadow_enabled = false
	spill.rotation = Vector3(deg_to_rad(-1.2), deg_to_rad(0.9), 0.0)
	f.add_child(spill)
	return f

## Shift can stick (its release lost while a window or a menu had it): every
## other key or click says whether Shift is really down, so trust them.
## (Not mouse motion: what it says about Shift is only a copy.)
func _input(e: InputEvent) -> void:
	if (e is InputEventKey or e is InputEventMouseButton) and not e.shift_pressed and Input.is_action_pressed("sprint") \
			and not (e is InputEventKey and e.physical_keycode == KEY_SHIFT) and not Game.test_mode and not Settings.keys.has("sprint"):
		Input.action_release("sprint")
		Blackbox.note("sprint_stuck", {"by": e.get_class()})

func _unhandled_input(e: InputEvent) -> void:
	if dead or frozen or skinning:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var turn: float = SENS * Settings.mouse * cam.fov / Settings.fov
		rotate_y(-e.relative.x * turn)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * turn * (-1.0 if Settings.invert else 1.0), -1.45, 1.45)
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and get_parent().started:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e.is_action_pressed("crouch") and Settings.crouch_toggle:
		crouched = not crouched
	elif e.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
		Sfx.play("torch", -8.0)
	elif e.is_action_pressed("reload"):
		_reload()
	elif e.is_action_pressed("medkit"):
		use_medkit()
	elif e.is_action_pressed("bolt"):
		throw_bolt()
	elif e.is_action_pressed("antirad"):
		use_antirad()
	elif e.is_action_pressed("weapon1"):
		take(Game.slots[0])
	elif e.is_action_pressed("weapon2"):
		take(Game.slots[1])
	elif e.is_action_pressed("weapon3"):
		take(Game.slots[2])
	elif e.is_action_pressed("weapon4"):
		take("knife")
	elif e.is_action_pressed("weapon_other"):
		var back: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_WHEEL_UP
		take(next_gun(-1 if back else 1))
	elif e.is_action_pressed("interact") and not healing:
		var hit := _ray(3.2, Game.LAYER_WORLD | Game.LAYER_NPC | Game.LAYER_BODY)
		if hit and hit.collider.has_method("interact"):
			hit.collider.interact(self)

## A steel bolt, to find the anomalies with.
func throw_bolt() -> bool:
	if dead or healing or skinning or frozen or _bolt_cd > 0.0:
		return false
	if reloading > 0.0 or gun.busy():
		return false
	var wait: float = gun.toss()
	if wait < 0.0:
		return false
	_bolt_cd = wait + 0.5
	Sfx.play("cloth", -14.0)
	await get_tree().create_timer(wait, false).timeout
	if dead:
		return true
	Sfx.play("cloth", -18.0)
	Bolt.throw(cam, get_parent(), -cam.global_transform.basis.z, velocity)
	return true

## The first gun you have a place for, else the knife.
func first_gun() -> String:
	for s in Game.slots:
		if s != "":
			return s
	return "knife"

## The next of your three guns and the knife, round and round (Q and the wheel).
func next_gun(step := 1) -> String:
	var all: Array = Game.slots.filter(func(s): return s != "")
	all.append("knife")
	var i := all.find(weapon)
	return all[posmod(i + step, all.size())] if i >= 0 else all[0]

## Friendly ground: the gun is lowered and won't fire.
## (Unless something has got in after you: then it comes up.)
func lowered() -> bool:
	if safe <= 0:
		return false
	for m in Game.monsters:
		if is_instance_valid(m) and not m.get("dead") and m.global_position.distance_squared_to(global_position) < 225.0:
			return false
	return true

## Something against the radiation: the one you chose for X (anti-rad or vodka), else the other.
func use_antirad() -> bool:
	if dead or healing or skinning:
		return false
	var id := Items.pick(Items.RADS, Game.rad_pick)
	if id == "anti-rad":
		Items.give("anti-rad", -1)
		Game.rad = maxf(0.0, Game.rad - 60.0)
		Sfx.play("medkit_pills", -6.0)
		Game.notify.emit("Anti-rad: the dose goes down")
	elif id == "vodka":
		Items.give("vodka", -1)
		Game.rad = maxf(0.0, Game.rad - 15.0)
		Sfx.play("bottle_open", -8.0)           # the cap, then a long pull from the bottle
		Sfx.later(0.55, "drink_bottle", -6.0)
		Game.notify.emit("Vodka: a little less radiation")
	else:
		Game.notify.emit("Nothing against radiation")
		return false
	return true

## Take in radiation this frame: `rate` is dose per second (call it every frame).
func irradiate(rate: float) -> void:
	_extra_rad += rate

## Thrown: an impulse in m/s.
func push(v: Vector3) -> void:
	velocity += v

## Pulled along for this frame only, in m/s.
func pull(v: Vector3) -> void:
	_drift = v

## H: the one you chose (a medkit or a can of food), else the other.
func use_medkit() -> bool:
	if dead or healing or skinning or health >= 100.0:
		return false
	var id := Items.pick(Items.HEALS, Game.heal_pick)
	if id == "canned food":
		return eat()
	if id != "medkit":
		return false
	healing = true
	_heal_step = 0
	reloading = 0.0
	gun.begin_jab()
	Sfx.play("cloth", -10.0)
	return true

## A can of food: no needle, the health comes back slowly while you chew, and the gun stays in your hand.
var eating := 0.0                # seconds of chewing left
func eat() -> bool:
	if dead or eating > 0.0 or Items.count("canned food") <= 0:
		return false
	Items.give("canned food", -1)
	eating = EAT_TIME
	Sfx.play("cloth", -12.0)
	Sfx.later(0.25, "eat", -6.0)
	Game.notify.emit("A can of food: the health comes back slowly")
	Blackbox.note("eat", {"hp": int(health), "left": Items.count("canned food")})
	return true
const EAT_TIME := 4.0

## How hurt you are, as it feels: 0 well, 1 dying. A scratch doesn't show.
func hurting() -> float:
	return clampf((88.0 - health) / 80.0, 0.0, 1.0)

## A syringe out of the medkit and into your arm. The times are viewmodel.gd's.
func _healing(delta: float) -> void:
	var t := gun.jab
	var j := ViewModel.JAB
	rush = move_toward(rush, 1.0 if t > j["press"] + 0.15 and t < j["out"] else 0.0, delta * (2.6 if t > 0.0 and t < j["out"] else 0.75))
	if not healing:
		return
	var at: Array = [0.0, j["cap"], j["in"], j["press"], j["pressed"], j["out"], j["done"]]
	while _heal_step < at.size() and t >= float(at[_heal_step]):
		match _heal_step:
			0: Sfx.play("medkit_open", -8.0)
			1:
				Sfx.play("syr_cap", -7.0)
				Sfx.later(0.22, "syr_gasp", -13.0)
			2:
				Sfx.play("stab", -10.0)
				_shake = 1.1
				_kick += Vector2(0.15, -0.5)
				_take_medkit()
			3: Sfx.play("syr_press", -4.0)
			4: Sfx.play("syr_sigh", -9.0)
			5:
				Sfx.play("cloth", -10.0)
				_shake = 0.5
			6:
				healing = false
				fire_cd = maxf(fire_cd, 0.45)
				gun.swap(weapon)
				if weapon != "knife":
					Sfx.later(0.25, "ak_handle" if g().get("long", false) else "gun_up", -12.0)
		_heal_step += 1
	if t >= j["press"] and t < j["pressed"]:
		health = minf(100.0, health + 55.0 * delta / float(j["pressed"] - j["press"]))

func _take_medkit() -> void:
	Game.medkits -= 1
	Blackbox.note("medkit", {"hp": int(health), "left": Game.medkits})

## The guns you own or carry, or the suit you wear, may have changed.
func recheck() -> void:
	dress()
	reloading = 0.0
	if weapon != "knife" and not weapon in Game.slots:
		weapon = ""
		take(first_gun())

## Look down and you have legs, in the suit you wear (Items.SUITS).
func dress() -> void:
	var m := Items.body()
	if legs and legs.get_meta("model", "") == m:
		return
	var was_visible := legs.visible if legs else false
	if legs:
		legs.queue_free()
	legs = Person.make(m, "stand", false)
	legs.set_meta("model", m)
	legs.legs_only = true
	legs.position.z = 0.30        # the belly stays below and behind the eyes, clear of the gun
	legs.visible = was_visible
	add_child(legs)

var _hint_cd := 0.0
func _friendly_hint() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now > _hint_cd:
		_hint_cd = now + 4.0
		Game.notify.emit("Friendly ground. Your gun stays down in here")

func take(w: String) -> void:
	if w == weapon or w == "" or dead:
		return
	weapon = w
	_cycle = 0.0
	reloading = 0.0
	fire_cd = 0.45
	if healing:                  # when the needle is out
		return
	gun.swap(w)
	Sfx.play("cloth", -10.0)
	if w == "knife":
		Sfx.later(0.15, "knife_out", -12.0)
	else:
		Sfx.later(0.2, "ak_handle" if g().get("long", false) else "pistol_rack", -10.0)
	Blackbox.note("weapon", {"to": w})

## Rounds in the gun you hold, how many fit, and how many you have for it.
func rounds() -> int:
	return int(Game.guns.get(weapon, 0))
func rounds_max() -> int:
	return Guns.mag(weapon) if weapon != "knife" else 0
func spare() -> int:
	return int(Game.rounds.get(g().get("cal", ""), 0))
## What you hold, as guns.gd describes it.
func g() -> Dictionary:
	return Guns.of(weapon)

func focus_target() -> Object:
	if skinning:
		return null
	var hit := _ray(3.2, Game.LAYER_WORLD | Game.LAYER_NPC | Game.LAYER_BODY)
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
	if weapon == "knife" or healing or reloading > 0.0 or rounds() >= rounds_max():
		return
	if spare() <= 0:
		if rounds() <= 0:
			_out_of_ammo()
		return
	_empty = rounds() <= 0
	reload_for = float(g()["time"])
	reloading = reload_for
	Blackbox.note("reload", {"weapon": weapon, "left": rounds(), "spare": spare()})
	Sfx.play("cloth", -12.0)
	_reload_sounds()

var reload_for := 1.0            # how long this one takes

func _reload_sounds() -> void:
	var t := reload_for
	if g().get("shells", false):
		Sfx.later(t * 0.35, "shell", -9.0)
	elif g().get("reload", "") == "break":
		Sfx.later(t * 0.12, "rev_open", -7.0)
		Sfx.later(t * 0.25, "casing", -14.0)
		Sfx.later(t * 0.45, "shell", -8.0)
		Sfx.later(t * 0.65, "shell", -8.0)
		Sfx.later(t * 0.85, "steel_out", -6.0)
	elif not g().get("long", false):
		Sfx.later(t * 0.2, "pm_mag_out", -6.0)
		Sfx.later(t * 0.56, "pm_mag_in" if weapon == "pm" else "pistol_in", -6.0)
		if _empty:
			Sfx.later(t * 0.8, "pistol_rack", -8.0)
	elif weapon == "mosin":
		Sfx.later(t * 0.1, "boltact", -7.0)
		Sfx.later(t * 0.5, "steel_in", -6.0)
		Sfx.later(t * 0.75, "steel_rack", -6.0)
	else:
		var steel := weapon in ["akm", "svd", "saiga"]
		Sfx.later(t * 0.19, "steel_out" if steel else "mag_out", -4.0)
		Sfx.later(t * 0.52, "steel_in" if steel else "mag_in", -4.0)
		Sfx.later(t * 0.78, "bolt" if _empty else "ak_handle", -4.0 if _empty else -8.0)

## The rounds go in.
func _loaded() -> void:
	var cal: String = g()["cal"]
	var n := 1 if g().get("shells", false) else mini(rounds_max() - rounds(), spare())
	Game.guns[weapon] = rounds() + n
	Items.give("ammo:" + cal, -n)
	if g().get("shells", false) and rounds() < rounds_max() and spare() > 0:
		reloading = reload_for          # and the next one
		_reload_sounds()
	elif weapon == "pump" and _empty:
		Sfx.play("pump", -6.0)
		fire_cd = 0.4
		gun.work(0.4)

## The gun is empty and so are your pockets: take the other one, or the knife.
func _out_of_ammo() -> void:
	var other := ""
	var has := 0
	for s in Game.slots:
		if s != "" and s != weapon and Game.guns.has(s):
			has = int(Game.guns[s]) + int(Game.rounds.get(Guns.of(s)["cal"], 0))
			if has > 0:
				other = s
				break
	Blackbox.note("no_ammo", {"weapon": weapon, "other": has})
	if has > 0:
		Game.notify.emit(tr("No more %s. The %s!") % [g()["cal"], Guns.title(other)])
		take(other)
	else:
		Game.notify.emit("Nothing left to fire. The knife!")
		take("knife")

## The intro pulls the trigger (intro.gd): a shot as your own, with a full magazine.
func fire_now() -> void:
	fire_cd = 0.0
	reloading = 0.0
	if rounds() <= 0:
		Game.guns[weapon] = rounds_max()
	_fire()

## Recoil turns the view.
func _process(delta: float) -> void:
	_since += delta
	# the jump: a stiff, slightly bouncy spring that brings the sights back near where they were
	var was := _jolt
	var step := minf(delta, 0.033)
	_jolt_v += (-_jolt * 210.0 - _jolt_v * 19.0) * step
	_jolt += _jolt_v * step
	if not dead and skinning == null:
		var dj := _jolt - was
		rotate_y((_kick.x * delta) + dj.x)
		cam.rotation.x = clampf(cam.rotation.x + _kick.y * delta + dj.y, -1.45, 1.45)
	_kick *= exp(-14.0 * delta)

## How far off a bullet can go, radians. Nothing when you look down the sights.
func error() -> float:
	if gun.ads >= 1.0 or weapon == "knife":
		return 0.0
	var e: float = g()["hip"]
	e += 0.011 * minf(Vector2(velocity.x, velocity.z).length() / WALK, 2.0)
	if not is_on_floor():
		e += 0.025
	return (e * lerpf(1.0, 0.65, low) + _bloom) * (1.0 - gun.ads)

var _climb := 0.0                # seconds left of climbing over something
var _climb_for := 1.0
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO

## Walk up onto something low (a pallet, a kerb, a fallen board) instead of stopping at it.
const STEP := 0.36
var _jumped := 0.0                       # seconds since a jump during which running into something climbs it
func _step_up(dir: Vector3, delta: float) -> void:
	var fwd := dir * maxf(0.12, WALK * delta * 1.5)
	var up := PhysicsTestMotionParameters3D.new()
	up.from = global_transform
	up.motion = Vector3(0, STEP, 0)
	if PhysicsServer3D.body_test_motion(get_rid(), up):
		return                          # no room above
	var over := PhysicsTestMotionParameters3D.new()
	over.from = global_transform.translated(Vector3(0, STEP, 0))
	over.motion = fwd
	if PhysicsServer3D.body_test_motion(get_rid(), over):
		return                          # too high: still a wall up there
	var down := PhysicsTestMotionParameters3D.new()
	down.from = over.from.translated(fwd)
	down.motion = Vector3(0, -STEP - 0.05, 0)
	var res := PhysicsTestMotionResult3D.new()
	if not PhysicsServer3D.body_test_motion(get_rid(), down, res) or res.get_collision_normal().y < 0.7:
		return                          # nothing to stand on, or too steep
	global_position = down.from.origin + res.get_travel()

## Is there something in front too high to jump on, but low enough to climb (a car, a
## rubbish container, tyres)? Then pull yourself up.
func _vault(dir: Vector3) -> bool:
	var ahead := dir if dir.length() > 0.1 else -transform.basis.z
	var space := get_world_3d().direct_space_state
	var feet := global_position
	for reach in [0.6, 0.8, 1.0]:
		var over: Vector3 = feet + ahead * reach + Vector3(0, 1.75, 0)
		var q := PhysicsRayQueryParameters3D.create(over, over - Vector3(0, 1.4, 0), Game.LAYER_WORLD)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit["normal"].y < 0.7:
			continue
		var to: Vector3 = hit["position"] + ahead * 0.15 + Vector3(0, 0.06, 0)
		if not _room_at(to) or not _room_at(Vector3(feet.x, to.y, feet.z)):
			continue
		_climb_from = feet
		_climb_to = to
		_climb_for = 0.32 + 0.22 * (to.y - feet.y)
		_climb = _climb_for
		velocity = Vector3.ZERO
		return true
	return false

## Down on your haunches or up again: slower, lower, quieter, steadier.
func _crouch(delta: float) -> void:
	if cinema or skinning or dead:
		crouched = false
	elif not Settings.crouch_toggle and not frozen:
		crouched = Input.is_action_pressed("crouch")
	var want := 1.0 if crouched else 0.0
	if want < low and low > 0.9 and not _head_room():
		want = 1.0                      # something over your head
	low = move_toward(low, want, delta * 5.0)
	var h := lerpf(1.8, 1.15, low)
	if not is_equal_approx(_cap.height, h):
		_cap.height = h
		_cap_at.position.y = h * 0.5

func _head_room() -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = global_position + Vector3(0, 1.48, 0)
	q.collision_mask = Game.LAYER_WORLD
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## How easily you are noticed: 1 walking upright, less crouched, still, or in the dark with the torch out; more when you run
## or light yourself up at night.
func visible_k() -> float:
	var v := Vector2(velocity.x, velocity.z).length()
	var k := lerpf(1.0, 0.5, low)
	k *= 0.85 if v < 0.4 else (1.3 if v > 5.4 else 1.0)
	if Game.is_night() or Game.indoors > 0.5:
		k *= 1.35 if flashlight.visible else 0.75
	k *= 1.0 - 0.25 * Game.mist
	if Game.suit == "merc_hood":            # quiet cloth, dark colours
		k *= 0.75
	return k * (1.0 - Items.worn("brain") * 0.2)

## How far off your steps are heard, metres.
func noise() -> float:
	var v := Vector2(velocity.x, velocity.z).length()
	if v < 0.5:
		return 0.0
	return (13.0 if v > 5.4 else 7.0) * lerpf(1.0, 0.3, low) * (0.7 if Game.suit == "merc_hood" else 1.0) * (1.0 - 0.4 * Game.rain)

## Could you stand here?
func _room_at(p: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform.origin = p + Vector3(0, 0.88, 0)
	q.collision_mask = Game.LAYER_WORLD
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _climbing(delta: float) -> void:
	_climb = maxf(0.0, _climb - delta)
	var k := 1.0 - _climb / _climb_for
	var up := smoothstep(0.0, 0.75, k)          # up first, then over
	var on := smoothstep(0.4, 1.0, k)
	var p := _climb_from.lerp(_climb_to, on)
	p.y = lerpf(_climb_from.y, _climb_to.y, up)
	global_position = p
	if _climb <= 0.0:
		velocity = (_climb_to - _climb_from) * Vector3(1, 0, 1) * 2.0

func _physics_process(delta: float) -> void:
	hurt_flash = maxf(0.0, hurt_flash - delta)
	_kg_t -= delta
	if _kg_t <= 0.0:
		_kg_t = 0.5
		_kg = Items.carried()
	var heavy := _kg > Items.CARRY_HEAVY + Items.belt_kg()
	if dead:
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	if _since > 0.15:
		_bloom = move_toward(_bloom, 0.0, delta * 0.07)
	_crouch(delta)
	_healing(delta)
	if Items.worn("thorns") > 0 and health < 100.0:
		health = minf(100.0, health + 0.35 * Items.worn("thorns") * delta)
	if eating > 0.0:
		eating -= delta
		health = minf(100.0, health + float(Items.HEALS["canned food"]) * minf(delta, eating + delta) / EAT_TIME)
	gun.relaxed = lowered() or (cinema and drive_low)
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			_loaded()

	var input := Vector2.ZERO
	if skinning == null and not frozen:
		input = Input.get_vector("left", "right", "fwd", "back")
	if _cycle > 0.0:
		_cycle -= delta
		if _cycle <= 0.0 and g().has("cycle"):
			Sfx.play(g()["cycle"][0], g()["cycle"][2])
			gun.work(0.45 if weapon != "mosin" else 0.95)
	gun.aim = Input.is_action_pressed("aim") and not frozen and not healing and not lowered() and weapon != "knife" and not (weapon == "mosin" and fire_cd > 0.1)
	if cinema:
		gun.aim = drive_aim
	# no running with the gun at your eye. While you reload it is not there
	var aiming := reloading <= 0.0 and gun.aim
	var sprint := Input.is_action_pressed("sprint") and input.y < 0.0 and not aiming and not heavy
	if sprint and low > 0.0 and _head_room():      # up and away
		crouched = false
	sprint = sprint and low < 0.5
	var speed := SPRINT if sprint else (AIM_WALK if aiming else WALK)
	speed = lerpf(speed, minf(speed, SNEAK), low)
	speed *= 1.0 - 0.4 * clampf((_kg - Items.CARRY_EASY - Items.belt_kg()) / (Items.CARRY_SLOW - Items.CARRY_EASY), 0.0, 1.0)
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	if cinema:
		dir = Vector3(drive.x, 0, drive.z).normalized()
		speed = drive.length()
	var accel := 10.0 if is_on_floor() else 2.0
	if _climb > 0.0:
		_climbing(delta)
		return
	velocity.x = lerpf(velocity.x, dir.x * speed, accel * delta)
	velocity.z = lerpf(velocity.z, dir.z * speed, accel * delta)
	velocity += _drift
	if not is_on_floor():
		velocity.y -= 12.0 * delta
	elif Input.is_action_just_pressed("jump") and not frozen and not heavy:
		Sfx.play("cloth", -10.0)
		crouched = false
		if low > 0.5 and not _head_room():
			return
		if _vault(dir):
			return
		velocity.y = JUMP
		_jumped = 0.7
	_jumped -= delta
	var was_floor := is_on_floor()
	if not was_floor:
		_fall_v = velocity.y
	move_and_slide()
	if not was_floor and _jumped > 0.0 and is_on_wall() and dir.length() > 0.1 and _vault(dir):
		_jumped = 0.0                   # jumped at something from a run: pull yourself up onto it
		return
	if was_floor and is_on_wall() and dir.length() > 0.1:
		_step_up(dir, delta)
	velocity -= _drift
	_drift = Vector3.ZERO
	_steps(delta)

	# weapon sway / bob / recoil
	var moving := Vector2(velocity.x, velocity.z).length()
	gun.animate(delta, moving, is_on_floor(), reloading > 0.0, reload_for, _empty if reloading > 0.0 else rounds() <= 0)
	legs.walk = moving
	legs.pose = "sneak" if low > 0.5 else "stand"
	var through: bool = g().get("zoom", false) and gun.ads > 0.85
	if through != _scoped:           # what you see is the scope, not the gun
		_scoped = through
		gun.visible = not through
	var lv := transform.basis.inverse() * velocity
	legs.heading = atan2(-lv.x, -lv.z) if moving > 0.15 else 0.0
	legs.visible = cam.rotation.x < -0.35 and (not frozen or cinema) and skinning == null      # only worth drawing when you look down
	_shake = lerpf(_shake, 0.0, clampf(delta * 14.0, 0.0, 1.0))
	var shake := _shake if Settings.motion else 0.0
	_head(delta)
	cam.rotation.z = sin(Time.get_ticks_msec() * 0.07) * shake * (0.012 + 0.008 * gun.ads) + gun.knife_lean() + head.z + (cine_head.z if cinema else 0.0)
	cam.fov = lerpf(Settings.fov, minf(Settings.fov, float(g().get("fov", 75.0))), smoothstep(0.0, 1.0, gun.ads)) + shake * 0.9 * (1.0 - 0.6 * gun.ads) + (rush * 5.0 if Settings.motion else 0.0)

	if not frozen and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if skinning or healing:
			pass
		elif lowered():
			if Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("aim"):
				_friendly_hint()
		elif weapon == "knife":
			if Input.is_action_just_pressed("fire"):
				_stab(false)
			elif Input.is_action_just_pressed("aim"):
				_stab(true)
		elif Input.is_action_pressed("fire") if g().get("auto", false) else Input.is_action_just_pressed("fire"):
			_fire()

	if flashlight.visible:           # the beam in the air: dust shows it indoors, thick mist needs less
		flashlight.light_volumetric_fog_energy = 2.5 * (1.0 + Game.indoors) * (1.0 - 0.4 * Game.mist)
	_bolt_cd = maxf(0.0, _bolt_cd - delta)
	_radiation(delta)

	# emission damage outside shelters
	if Game.emission == 2 and shelter <= 0:
		hurt(9.0 * delta, "the emission")

	if global_position.length() > 32.0:
		last_outside_base = Time.get_ticks_msec() / 1000.0

## The dose: hot places, the artifacts in your pockets, and whatever else calls irradiate().
func _radiation(delta: float) -> void:
	var rate := _extra_rad
	_extra_rad = 0.0
	for k in Game.places:
		var pl: Dictionary = Game.places[k]
		if pl.has("rad"):
			rate += float(pl["rad"]) * rad_falloff(global_position.distance_to(pl["pos"]), float(pl.get("r", 5.0)))
	rate += Items.art_rad() * Game.MIN_PER_SEC * Game.time_scale
	rate *= 1.0 - Items.rad_guard()
	rad_rate = rate
	Game.rad = clampf(Game.rad + rate * delta, 0.0, 100.0)
	if Game.rad > 80.0:
		hurt(2.0 * delta, "radiation sickness", Vector3.INF, true)
	elif Game.rad > 50.0:
		hurt(0.5 * delta, "radiation sickness", Vector3.INF, true)
	# the counter
	# the counter: clicks come faster and louder the hotter it is (it was easy to miss)
	if rate > 0.02 and randf() < (2.0 + rate * 9.0) * delta:
		Sfx.ui("geiger_tick", minf(-11.0 + rate * 2.5, -3.0), 0.12)
	if rate > 3.0 and (_crazy == null or not is_instance_valid(_crazy)):
		_crazy = Sfx.play("geiger_crazy", -14.0, 0.0)
	# the dosimeter's alarm: three beeps when the rate goes over the line
	_alarm_cd = maxf(0.0, _alarm_cd - delta)
	if rate > 1.0 and _was_rate <= 1.0 and _alarm_cd <= 0.0:
		_alarm_cd = 8.0
		for i in 3:
			Sfx.later(0.16 * i, "pda_beep", -6.0)
	_was_rate = rate

## How much of a hot place's dose reaches you at `d` metres from its middle: all of it
## inside its radius, and a tail outside it so the counter starts to click as you come near.
func rad_falloff(d: float, radius: float) -> float:
	if d < radius:
		return 1.0
	return 0.3 * pow(1.0 - smoothstep(radius, radius * 1.8, d), 2.0)

var _scoped := false
var _cycle := 0.0                # seconds until you work the pump or the bolt

func _fire() -> void:
	if reloading > 0.0 and g().get("shells", false) and rounds() > 0:
		reloading = 0.0              # that's enough of them
		fire_cd = maxf(fire_cd, 0.2)
	if fire_cd > 0.0 or reloading > 0.0 or gun.busy():
		return
	var d := g()
	if rounds() <= 0:
		if Input.is_action_just_pressed("fire"):
			Sfx.play("dry_fire", -5.0)
			_reload()
		elif d.get("auto", false) and spare() > 0:
			_reload()
		return
	if gun.ads > 0.5:
		Blackbox.count("aimed_shots")
	Game.guns[weapon] = rounds() - 1
	fire_cd = d["cd"]
	recoil = 1.0
	_shake = minf(1.6, _shake + clampf(float(d["kick"]) * 28.0, 0.35, 1.5))
	gun.shot(rounds() <= 0)
	Sfx.gun(d["snd"][0], d["snd"][1], float(d.get("boom", 0.0)), d["cal"] == "12 gauge")
	if d.has("cycle"):
		_cycle = d["cycle"][1]
	if d.get("reload", "") != "break" and weapon != "nagant":
		Sfx.later((0.6 if d.has("cycle") else 0.0) + randf_range(0.35, 0.5), "casing", -18.0)
	Blackbox.count("shots")
	Game.tally("shots")
	# anywhere inside the crosshair, or exactly where the sights point
	var off := Vector2.from_angle(randf() * TAU) * tan(error()) * sqrt(randf())
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	if gun.ads > 0.0 and not d.get("zoom", false):
		fwd = fwd.slerp(gun.sight_dir(), gun.ads)
	var dirv := (fwd + cam.global_transform.basis * Vector3(off.x, off.y, 0)).normalized()
	last_dir = dirv
	# the gun jumps up and wanders to the sides, more the longer you fire
	var long := 1.0 + 0.7 * _bloom / BLOOM_MAX
	_pull = clampf(_pull * 0.8 + randf_range(-0.6, 0.6), -1.0, 1.0)
	var k: float = d["kick"]
	var push := Vector2((_pull * 0.005 + randf_range(-0.003, 0.003)) * float(d["side"]), k * randf_range(0.8, 1.2)) * long * (0.7 + 0.3 * gun.ads)
	# most of it is a sharp jump that comes back; a little stays, more on full auto
	var stays := 0.45 if d.get("auto", false) else 0.2
	_kick += push * stays * 14.0
	_jolt_v += push * Vector2(1.0, 1.0) * (1.0 - stays) * 34.0 * (1.25 if d.get("zoom", false) else 1.0)
	_bloom = minf(BLOOM_MAX, _bloom + float(d["bloom"]))
	_since = 0.0
	var n: int = d.get("pellets", 1)
	var hurt_ := {}                 # whom -> [damage, where]: a mutant feels the whole load of shot at once
	for i in n:
		var dv := dirv
		if n > 1:
			var s := Vector2.from_angle(randf() * TAU) * tan(float(d["spread"])) * sqrt(randf())
			dv = (dirv + cam.global_transform.basis * Vector3(s.x, s.y, 0)).normalized()
		_bullet(from, dv, d, i, hurt_)
	for m in hurt_:
		Blackbox.count("hits")
		Game.tally("hits")
		m.hit(hurt_[m][0], self, hurt_[m][1], hurt_[m][2], hurt_[m][3])
	if not d.get("quiet", false):
		get_tree().call_group("monster", "hear_shot", global_position, Guns.loud(weapon))
	else:
		get_tree().call_group("monster", "hear_shot", global_position, 9.0)

func _bullet(from: Vector3, dirv: Vector3, d: Dictionary, i: int, hurt_: Dictionary) -> void:
	var skip: Array[RID] = [get_rid()]
	var dmg: float = d["dmg"]
	var shove: float = float(d.get("shove", 20.0)) / float(d.get("pellets", 1))
	for through in 1 + int(d.get("pierce", 0)):
		var q := PhysicsRayQueryParameters3D.create(from, from + dirv * 200.0, Game.LAYER_WORLD | Game.LAYER_NPC | Game.LAYER_MONSTER, skip)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if through == 0 and (i == 0 or i % 4 == 0):
			Fx.now.tracer(gun.muzzle.global_position, hit.position if hit else from + dirv * 200.0, 1.0 if randf() < 0.45 else 0.55)
		if not hit:
			return
		get_parent().bullet_hit(hit, dirv)
		if not hit.collider.is_in_group("monster"):
			return
		# shot loses its force with distance
		var far := from.distance_to(hit.position)
		var f := clampf(1.25 - far / 40.0, 0.25, 1.0) if d.has("pellets") else 1.0
		if hurt_.has(hit.collider):
			hurt_[hit.collider][0] += dmg * f
			hurt_[hit.collider][3] += shove * f
			if hit.position.y > hurt_[hit.collider][1].y:      # a pellet in the head makes it a head shot
				hurt_[hit.collider][1] = hit.position
		else:
			hurt_[hit.collider] = [dmg * f, hit.position, dirv, shove * f]
		skip.append(hit.collider.get_rid())
		dmg *= 0.6
		shove *= 0.6

# ------------------------------------------------------------ the knife
func _stab(deep: bool) -> void:
	if fire_cd > 0.0 or gun.busy():
		return
	var m: Array = gun.slash(deep)          # [how long it takes, when the blade bites]
	fire_cd = float(m[0]) * (0.92 if deep else 0.78)
	Sfx.later(maxf(0.02, float(m[1]) - 0.1), "knife", -5.0)
	Blackbox.count("slashes")
	await get_tree().create_timer(float(m[1]), false).timeout
	if dead or weapon != "knife":
		return
	_shake = 0.5
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	# a blade is wider than a bullet: feel to both sides
	for a in [0.0, 0.16, -0.16, 0.34, -0.34]:
		var dirv := fwd.rotated(cam.global_transform.basis.y, a)
		for low in [0.0, -0.45]:
			var dv := dirv.rotated(cam.global_transform.basis.x, low)
			var q := PhysicsRayQueryParameters3D.create(from, from + dv * 2.5, Game.LAYER_WORLD | Game.LAYER_MONSTER, [get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit and hit.collider.is_in_group("monster"):
				Sfx.at("stab", hit.position, 2.0, 6.0, 0.08)
				var blow := 95.0 if deep else 45.0
				if hit.collider.has_method("unaware") and hit.collider.unaware():      # it never saw you: a throat, not a hide
					blow *= 5.0 if deep else 3.0
					Game.tally("sneaked")
				hit.collider.hit(blow, self, hit.position, dv, 30.0 if deep else 15.0)
				return
	var w := _ray(1.7, Game.LAYER_WORLD)
	if w:
		get_parent().bullet_hit(w, fwd)

var _skin_back := ""             # the gun you put away for it

## Kneel by a dead mutant and cut off what is worth something (see butcher.gd).
func skin(body: Node3D) -> void:
	if skinning or healing or dead or frozen or not is_on_floor():
		return
	skinning = body
	_skin_back = weapon
	reloading = 0.0
	velocity = Vector3.ZERO
	take("knife")
	flashlight.visible = flashlight.visible or Game.is_night() or global_position.y < -1.5
	Butcher.start(self, body)

## Done, or something is at you: on your feet.
func _skin_over() -> void:
	if skinning == null:
		return
	skinning = null
	if dead:
		return
	var here := cam.global_transform
	rotation.y = atan2(here.basis.z.x, here.basis.z.z)
	cam.global_transform = here
	cam.rotation = Vector3(clampf(cam.rotation.x, -1.2, 1.2), 0, 0)
	_settle = create_tween()
	_settle.tween_property(cam, "position", Vector3(0, EYE, 0), 0.3).set_trans(Tween.TRANS_SINE)
	take(_skin_back)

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
	if v > 0.8 and _stride > (2.35 if run else lerpf(1.75, 1.2, low)):
		_stride = 0.0
		_foot = not _foot
		_footprint()
		what = Sfx.surface(global_position, shelter > 0)
		Sfx.play(what, (-4.0 if run else -8.0) - (3.0 if what == "step_concrete" else 0.0) - 9.0 * low, 0.08)
		if what != "step_mud" and Game.wet > 0.5 and shelter <= 0:
			Sfx.play("step_mud", -24.0, 0.15)      # the water in it
		if run and randf() < 0.5:
			Sfx.play("cloth", -24.0, 0.1)

## The head as you move, on top of where the eye is: down as each foot comes down (the step's
## sound plays at the lowest point), a little to the side of the foot you stand on, a dip
## when you land, and slow breathing standing still. Small, and smaller down the sights.
const HEAD_WALK := [0.022, 0.011, 0.0035]    # height travel, sideways, roll: walking
const HEAD_RUN := [0.036, 0.016, 0.0060]     # sprinting
func _head(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var v := Vector2(velocity.x, velocity.z).length()
	var floor_ := is_on_floor()
	var run := v > 5.4
	# landing: the harder you come down, the deeper the knees give (a jump ~3.5 cm, 3 m drop ~8)
	if floor_ and _airborne:
		var hit := clampf((-_fall_v - 2.0) * 0.012, 0.0, 0.1)
		_dip_v -= hit * 13.0 * 2.718 * 0.8
	_airborne = not floor_
	_dip_v += (-_dip * 170.0 - _dip_v * 19.0) * dt   # ω 13/s, a little under critical: one soft rebound
	_dip += _dip_v * dt
	_puff = move_toward(_puff, 1.0 if run else 0.0, dt * (0.1 if run else 0.05))
	var want := clampf(v / WALK, 0.0, 1.0) if floor_ and v > 0.8 else 0.0
	_bob_amt = move_toward(_bob_amt, want, dt * 4.0)
	var k := smoothstep(WALK, SPRINT, v)
	var ph := clampf(_stride / (2.35 if run else lerpf(1.75, 1.2, low)), 0.0, 1.0)
	var calm := lerpf(1.0, 0.2, gun.ads)
	var amt := _bob_amt * calm * (cine_bob if cinema else 1.0)
	var side := sin(PI * ph) * (1.0 if _foot else -1.0)
	var y := -0.5 * lerpf(HEAD_WALK[0], HEAD_RUN[0], k) * cos(TAU * ph) * amt
	var x := lerpf(HEAD_WALK[1], HEAD_RUN[1], k) * side * amt
	var roll := -lerpf(HEAD_WALK[2], HEAD_RUN[2], k) * side * amt
	# breathing: slow, deeper and quicker after a run
	_breath += dt * TAU / lerpf(4.2, 2.0, _puff)
	y += sin(_breath) * (0.0022 + 0.0045 * _puff) * lerpf(1.0, 0.35, gun.ads) * (1.0 - 0.7 * _bob_amt)
	var to := Vector3(x, y + _dip, roll)
	if not Settings.head_bob or (frozen and not cinema):
		to = Vector3.ZERO
		_dip = 0.0
		_dip_v = 0.0
	head = head.lerp(to, clampf(dt * 30.0, 0.0, 1.0))
	if skinning == null and not (_settle and _settle.is_running()):
		cam.position = Vector3(head.x, (eye_h if cinema else lerpf(EYE, EYE_LOW, smoothstep(0.0, 1.0, low))) + head.y, 0.0) + (Vector3(cine_head.x, cine_head.y, 0.0) if cinema else Vector3.ZERO)

## A boot print where the foot came down: in mud and soft earth, and on asphalt when wet.
## Not indoors, and not on what stands on the ground (a board, a kerb, a car).
func _footprint() -> void:
	if shelter > 0 or Fx.now == null:
		return
	var w = get_parent().get("world")
	if w == null or w.get("ground") == null:
		return
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() < 0.5:
		return
	var dir := flat.normalized()
	var right := dir.cross(Vector3.UP)
	var at := global_position + right * (0.1 if _foot else -0.1) + dir * 0.12
	var kind: String = w.ground.kind(at.x, at.z)
	var strength := 0.0
	match kind:
		"dirt": strength = 0.7 + 0.25 * Game.wet
		"soil": strength = 0.3 + 0.45 * Game.wet         # the grass hides most of it, unless it's mud
		"road", "pave": strength = 0.65 * smoothstep(0.3, 0.8, Game.wet)
	if strength < 0.02:
		return
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.4, 0), at - Vector3(0, 0.5, 0), Game.LAYER_WORLD, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit["normal"].y < 0.75 or hit["position"].y - w.ground.at(at.x, at.z) > 0.2:
		return
	Fx.now.footprint(hit["position"], hit["normal"], dir, _foot, strength, kind)

## `from` is where it came from, if from anywhere.
func hurt(amount: float, by: String, from := Vector3.INF, quiet := false) -> void:
	if dead:
		return
	if from != Vector3.INF:
		Game.hurt_from.emit(from)
		_shake = 1.6
	if not quiet and _hurt_snd <= (1.1 if amount > 3.0 else 0.0):
		_hurt_snd = 1.6
		Sfx.play("hurt" if randf() < 0.5 else "hurtb", -6.0)
		if amount > 3.0:
			Sfx.play("claw", -8.0)
	amount *= (1.0 - Items.guard()) * Settings.hurt_k()
	if by in Anomaly.NAMES.values():
		amount *= 1.0 - Items.worn("cyan") * 0.25
	health -= amount
	hurt_flash = 0.35
	if skinning and from != Vector3.INF:
		_skin_over()              # something is at you: leave it
	if from != Vector3.INF:
		Blackbox.note("hurt", {"by": by, "n": snappedf(amount, 0.1), "hp": int(health), "dist": snappedf(global_position.distance_to(from), 0.1)})
	else:
		Blackbox.count("slow_damage", amount)
	if health <= 0.0:
		health = 0.0
		dead = true
		Game.tally("deaths")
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
	healing = false
	rush = 0.0
	gun.swap(weapon)
	low = 0.0
	crouched = false
	cam.position = Vector3(0, EYE, 0)
	cam.rotation = Vector3.ZERO
	gun.visible = true
	reloading = 0.0
	# the others never let you go out with nothing
	skinning = null
	for s in Game.slots:
		if s != "":
			var cal: String = Guns.of(s)["cal"]
			Game.guns[s] = Guns.mag(s)
			Game.rounds[cal] = maxi(int(Game.rounds.get(cal, 0)), int(Items.AMMO[cal][0]))
	Blackbox.note("respawn", Blackbox.state())
