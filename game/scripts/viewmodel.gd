class_name ViewModel
extends Node3D
## Your hands and what is in them: the rifle and the pistol, how they move, and
## the fire, smoke and hot air at the barrel.

const BIG := 1.257                 # the rifle's hands against the pistol's
var weapon := "ak"
var muzzle: Node3D                 # at the end of the barrel, looking along it
var heat := 0.0                    # 0…1, of the barrel
var recoil := 0.0
var _ak: Node3D
var _ak_anim: AnimationPlayer
var _ak_sk: Skeleton3D
var _ak_bone := -1
var _ak_tip := Vector3.ZERO
var _pm: Node3D
var _pm_anim: AnimationPlayer
var _pm_sk: Skeleton3D             # moves
var _arms: Skeleton3D              # follows it, with the rifle's hands
var _pairs := []
var _bones := {}                   # pistol part -> [bone, offset]
var _parts := {}
var _pm_gun: Node3D
var _pm_tip := Vector3.ZERO
var _slide := 0.0
var _lower := 0.0                  # 1 = out of sight, while you change weapons
var _want := "ak"
var _flash: Node3D
var _light: OmniLight3D
var _wisp: GPUParticles3D
var _haze: MeshInstance3D
var lag := Vector2.ZERO            # how far the gun is behind your eyes, radians: yaw, pitch
var _lag_v := Vector2.ZERO
var _look := Vector2.INF           # where you looked a frame ago
var _walk := 0.0                   # 0 standing, 1 walking, more when running
var _bob := 0.0
var aim := false                   # wants to look down the sights
var _raised := false
var ads := 0.0                     # 1 = looking down them
var _hip := Transform3D()          # where it is when you are not
var _sights := {}                  # weapon -> [rear, front, up], on its bone or gun
var _ak_body := -1
# how far the rear sight is from the eye
const EYE := {"ak": 0.42, "pm": 0.46}
# the rifle's sights on its mesh: the rim of the rear notch, the tip of the front post
const AK_REAR := Vector3(0, 0.2012, 0.288)
const AK_FRONT := Vector3(0, 0.198, 0.822)
# and the pistol's, on the mesh of its slide
const PM_REAR := Vector3(33.6, 106.35, 122.6)
const PM_FRONT := Vector3(-91.7, 106.35, 122.4)

func _ready() -> void:
	process_priority = 100          # after the animations: the sights line up with where they put the gun
	_make_ak()
	_make_pm()
	muzzle = Node3D.new()
	add_child(muzzle)
	_flash = Fx.make_flash()
	muzzle.add_child(_flash)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.8, 0.52)
	_light.light_energy = 0.0
	_light.omni_range = 9.0
	_light.shadow_enabled = false
	muzzle.add_child(_light)
	# what rises from a hot barrel
	_wisp = GPUParticles3D.new()
	_wisp.amount = 26
	_wisp.lifetime = 1.3
	_wisp.local_coords = false
	_wisp.emitting = false
	_wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.4
	pm.gravity = Vector3(0, 0.45, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.5
	pm.turbulence_noise_scale = 2.0
	pm.angle_max = 360.0
	pm.scale_min = 0.02
	pm.scale_max = 0.05
	var sc := Curve.new()
	sc.max_value = 4.0
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 4.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.75, 0.75, 0.75, 0.0), Color(0.75, 0.75, 0.75, 0.2), Color(0.7, 0.7, 0.7, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	_wisp.process_material = pm
	_wisp.draw_pass_1 = QuadMesh.new()
	_wisp.material_override = Fx.now._mat(Fx.now._soft())
	muzzle.add_child(_wisp)
	_haze = MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(0.16, 0.26)
	_haze.mesh = hq
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/haze.gdshader")
	hm.set_shader_parameter("noise_tex", Kit.noise())
	hm.render_priority = -1
	_haze.material_override = hm
	_haze.position = Vector3(0, 0.09, 0.05)
	_haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.add_child(_haze)
	_ak_anim.play("Rig|AK_Draw")
	_pm.visible = false

func _dress(m: Node3D) -> void:
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.extra_cull_margin = 2.0
		g.layers = 2                  # no bullet marks on it
		for si in g.mesh.get_surface_count():
			var mt := g.mesh.surface_get_material(si).duplicate() as BaseMaterial3D
			mt.metallic_specular = 0.35
			g.set_surface_override_material(si, mt)

## The models look along -Y with Z up, and are drawn round a "head camera"
## bone, which goes where our camera is.
func _stand(m: Node3D, sk: Skeleton3D, at: Vector3) -> void:
	var rel := m.global_transform.affine_inverse() * sk.global_transform
	m.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), at) * rel.affine_inverse()

## The rifle's own notch and post are a pixel or three wide: make them wider.
func _open_sights() -> void:
	for mi in _ak.find_children("*", "MeshInstance3D", true, false):
		if mi.get_aabb().size.z < 1.0:
			continue
		var old: Mesh = mi.mesh
		var made := ArrayMesh.new()
		for si in old.get_surface_count():
			var a := old.surface_get_arrays(si)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in v.size():
				var p := v[i]
				if absf(p.z - 0.2895) < 0.003 and absf(p.y - 0.2003) < 0.0025 and absf(p.x) < 0.005:
					p.x = signf(p.x) * 0.0038
					if p.y < 0.2:
						p.y = 0.1968
				elif absf(p.z - 0.822) < 0.002 and p.y > 0.194 and absf(p.x) < 0.0012:
					p.x *= 2.0
				v[i] = p
			a[Mesh.ARRAY_VERTEX] = v
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, old.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			made.surface_set_material(si, old.surface_get_material(si))
		mi.mesh = made

func _make_ak() -> void:
	_ak = (load("res://assets/m/fpsak.glb") as PackedScene).instantiate()
	add_child(_ak)
	_ak_sk = _ak.find_children("*", "Skeleton3D", true, false)[0]
	_stand(_ak, _ak_sk, Vector3(0.02, -0.25, -0.015))
	_open_sights()
	_dress(_ak)
	_ak_anim = _ak.find_children("*", "AnimationPlayer", true, false)[0]
	_ak_anim.playback_default_blend_time = 0.18
	for n in ["Idle", "Walk", "Run"]:
		_ak_anim.get_animation("Rig|AK_" + n).loop_mode = Animation.LOOP_LINEAR
	# the end of the barrel: the foremost corner of the rifle's mesh, on the rifle's bone
	for mi in _ak.find_children("*", "MeshInstance3D", true, false):
		if mi.get_aabb().size.z < 1.0:
			continue
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var far: float = mi.get_aabb().end.z - 0.01
		var sum := Vector3.ZERO
		var n := 0
		for p in v:
			if p.z > far:
				sum += p
				n += 1
		for i in mi.skin.get_bind_count():
			var b: int = mi.skin.get_bind_bone(i)
			if b < 0:
				b = _ak_sk.find_bone(mi.skin.get_bind_name(i))
			if b >= 0 and _ak_sk.get_bone_name(b).begins_with("Rif_0"):
				_ak_bone = b
			if b >= 0 and _ak_sk.get_bone_name(b).begins_with("PBody_0"):
				_ak_body = b
				var bind: Transform3D = mi.skin.get_bind_pose(i)
				_sights["ak"] = [bind * AK_REAR, bind * AK_FRONT, bind.basis * Vector3.UP]
				_ak_tip = mi.skin.get_bind_pose(i) * (sum / maxi(1, n))

## The pistol: somebody's animation of a pistol, our rifleman's hands moved by
## it, and a proper Makarov put into them.
func _make_pm() -> void:
	_pm = Node3D.new()
	add_child(_pm)
	var src: Node3D = (load("res://assets/m/fppm.glb") as PackedScene).instantiate()
	var arms: Node3D = (load("res://assets/m/fpsak.glb") as PackedScene).instantiate()
	_pm.add_child(src)
	_pm.add_child(arms)
	_pm_sk = src.find_children("*", "Skeleton3D", true, false)[0]
	_arms = arms.find_children("*", "Skeleton3D", true, false)[0]
	_pm_anim = src.find_children("*", "AnimationPlayer", true, false)[0]
	for a in arms.find_children("*", "AnimationPlayer", true, false):
		a.get_parent().remove_child(a)
		a.free()
	_stand(arms, _arms, Vector3(0.05, -0.315, 0.06))
	_dress(arms)
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		mi.visible = false
	for mi in arms.find_children("*", "MeshInstance3D", true, false):
		mi.visible = mi.get_aabb().size.x > 0.5
	for n in ["Idle", "walk"]:
		_pm_anim.get_animation("Rig|MK_" + n).loop_mode = Animation.LOOP_LINEAR
	_pm_anim.playback_default_blend_time = 0.15
	var of := {}
	for i in _pm_sk.get_bone_count():
		of[_pm_sk.get_bone_name(i).rsplit("_", true, 1)[0]] = i
	for i in _arms.get_bone_count():
		var n := _arms.get_bone_name(i).rsplit("_", true, 1)[0]
		if of.has(n):
			_pairs.append([i, of[n]])
	# the gun, taken apart
	var found := []
	var model: Node3D = (load("res://assets/m/pm.glb") as PackedScene).instantiate()
	Kit._collect(model, Transform3D(), "", {}, found)
	var mags := []
	var keep := []
	for f in found:
		var path := str(f[2].get_path()) if f[2].is_inside_tree() else str(model.get_path_to(f[2]))
		if "ammo" in path:
			continue
		f.append(path)
		f.append(Kit.bounds(f[0], f[1]))
		if "magazine" in path:
			mags.append(f)
		else:
			keep.append(f)
	mags.sort_custom(func(a, b): return a[4].size.y > b[4].size.y)      # the upright one is in the gun
	if not mags.is_empty():
		keep.append(mags[0])
	var bb: AABB = keep[0][4]
	var slide := bb
	var body := bb
	for f in keep:
		bb = bb.merge(f[4])
		if "bolt" in f[3]:
			slide = f[4]
		elif "Makarov_pistol/" in f[3]:
			body = f[4]
	var along := Vector3.RIGHT if bb.size.x > bb.size.z else Vector3.BACK
	var fwd := along * signf((slide.get_center() - body.get_center()).dot(along))
	var k := 0.161 * 1.47 / maxf(bb.size.x, bb.size.z)
	# gun space: muzzle along -Z, up +Y, origin at the top of the grip
	var turn := Basis(fwd.cross(Vector3.UP), Vector3.UP, -fwd).transposed().scaled(Vector3.ONE * k)
	var back := bb.get_center() - fwd * (bb.size.dot(along) * 0.5)
	var origin := Vector3(bb.get_center().x, bb.end.y, bb.get_center().z)
	origin = origin - along * along.dot(origin) + along * along.dot(back)
	var norm := Transform3D(turn, -(turn * origin))
	_pm_gun = Node3D.new()
	_pm.add_child(_pm_gun)
	for f in keep:
		var mi := MeshInstance3D.new()
		mi.mesh = f[0]
		mi.transform = norm * (f[1] as Transform3D)
		var holder := Node3D.new()
		holder.add_child(mi)
		_pm_gun.add_child(holder)
		if "bolt" in f[3]:
			_sights["pm"] = [mi.transform * PM_REAR, mi.transform * PM_FRONT, Vector3.UP]
		_parts["slide" if "bolt" in f[3] else ("mag" if "magazine" in f[3] else f[3])] = holder
	_dress(_pm_gun)
	_pm_tip = Vector3(0, -0.02, -0.161 * 1.47)
	model.free()
	# where it sits in the hand, by the way the hand stands at rest
	_pm_anim.play("Rig|MK_Idle")
	_pm_anim.seek(0.0, true)
	for part in ["Body", "Mag"]:          # the magazine only leaves the gun with the hand that pulls it
		var b := -1
		for i in _pm_sk.get_bone_count():
			if _pm_sk.get_bone_name(i).begins_with(part + "_0"):
				b = i
		_bones[part] = [b, _bone(b).affine_inverse() * _rest_gun()]
	_follow()

## The pistol's place in the skeleton's space (forward is -Y, up is Z) at rest.
func _rest_gun() -> Transform3D:
	return Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), REST)
const REST := Vector3(-0.052, -0.445, 0.262)

func _bone(i: int) -> Transform3D:
	var t := _pm_sk.get_bone_global_pose(i)
	t.origin *= BIG
	return t.orthonormalized()

## Copy the pistol animation onto our hands.
func _follow() -> void:
	for p in _pairs:
		_arms.set_bone_global_pose(p[0], _bone(p[1]))
	var sk := _arms.global_transform
	_pm_gun.global_transform = sk * _bone(_bones["Body"][0]) * (_bones["Body"][1] as Transform3D)
	if _parts.has("slide"):
		_parts["slide"].position.z = _slide * 0.042
	if _parts.has("mag"):
		_parts["mag"].global_transform = sk * _bone(_bones["Mag"][0]) * (_bones["Mag"][1] as Transform3D)

func swap(to: String) -> void:
	_want = to

func busy() -> bool:
	return _want != weapon or _lower > 0.35

## The gun has weight: it is late when you turn, swings past and settles.
func _trail(delta: float) -> void:
	var e: Vector3 = get_parent().global_transform.basis.get_euler()
	var now := Vector2(e.y, e.x)
	if _look != Vector2.INF:
		var turned := Vector2(wrapf(now.x - _look.x, -PI, PI), now.y - _look.y)
		if turned.length() < 0.6:       # more is not a turn but a new place
			lag -= turned * 0.4
	_look = now
	var dt := minf(delta, 0.033)
	_lag_v += (-lag * 150.0 - _lag_v * 12.5) * dt
	lag = (lag + _lag_v * dt).clamp(Vector2(-0.15, -0.1), Vector2(0.15, 0.1))

func shot(last: bool) -> void:
	recoil = 1.0
	heat = minf(1.0, heat + (0.055 if weapon == "ak" else 0.05))
	_slide = 1.0
	_light.light_energy = (4.5 if weapon == "ak" else 3.0) * (1.0 - 0.5 * ads)
	# down the sights the barrel is right in front of your eye: keep it small
	_light.light_cull_mask = 0xFFFFF if ads < 0.5 else 0xFFFFD      # and the sights dark
	Fx.fire_flash(_flash, (0.7 if weapon == "ak" else 0.5) * lerpf(1.0, 0.55, ads))
	_lag_v += Vector2(randf_range(-0.3, 0.3), randf_range(-0.2, 0.3))
	var b := global_transform.basis
	if ads < 0.5 or randf() < 0.2:
		Fx.now.burst("muzzle", muzzle.global_position, -b.z + b.y * 0.1)
	# the empty case goes out to the right
	if ads > 0.5:
		var eye: Transform3D = get_parent().global_transform
		Fx.now.burst("shell", eye * Vector3(0.09, -0.09, -0.5), eye.basis * Vector3(1.0, 0.15, -0.2))
	else:
		Fx.now.burst("shell", global_transform * (Vector3(0.12, -0.13, -0.42) if weapon == "ak" else Vector3(0.08, -0.07, -0.42)), b.x + b.y * 0.7 + b.z * 0.25)
	if weapon == "ak":
		_ak_anim.play("Rig|AK_Shot", 0.02, 1.6)
		_ak_anim.seek(0.0)
	else:
		_pm_anim.play("Rig|MK_Shot", 0.0, 1.3)
		_pm_anim.seek(0.0)
	if last:
		heat = minf(1.0, heat + 0.1)

func reload_length(empty: bool) -> float:
	if weapon == "ak":
		return _ak_anim.get_animation("Rig|AK_Reload" + ("_full" if empty else "")).length
	return _pm_anim.get_animation("Rig|MK_Reload" + ("Full" if empty else "Fast")).length

func animate(delta: float, moving: float, floor: bool, reloading: bool, reload_time: float, empty: bool) -> void:
	heat = maxf(0.0, heat - delta * 0.11)
	recoil = lerpf(recoil, 0.0, clampf(delta * 12.0, 0.0, 1.0))
	_slide = maxf(0.0, _slide - delta * 14.0) if not (weapon == "pm" and empty and not reloading) else 0.9
	_light.light_energy = maxf(0.0, _light.light_energy - delta * 130.0)
	_lower = move_toward(_lower, 1.0 if _want != weapon else 0.0, delta * 5.0)
	if _lower >= 1.0 and _want != weapon:
		weapon = _want
		_ak.visible = weapon == "ak"
		_pm.visible = weapon == "pm"
		heat *= 0.3
		if weapon == "ak":
			_ak_anim.play("Rig|AK_Draw", 0.0)
	_bob += delta * moving
	_walk = lerpf(_walk, clampf(moving / 4.2, 0.0, 1.6) if floor and moving > 0.4 else 0.0, clampf(delta * 7.0, 0.0, 1.0))
	var run := moving > 5.2 and floor
	if weapon == "ak":
		_animate_ak(moving, floor, reloading, reload_time, empty)
	else:
		_animate_pm(moving, reloading, reload_time, empty)
		_follow()
	var kick := recoil * (0.03 if weapon == "ak" else 0.045)
	var pos := Vector3(0, -_lower * 0.35, kick)
	var rot := Vector3(recoil * (0.025 if weapon == "ak" else 0.07) - _lower * 0.5, 0, 0)
	if weapon == "pm" and run:
		pos += Vector3(sin(_bob * 1.4) * 0.02, -0.06 + absf(cos(_bob * 1.4)) * 0.02, 0.02)
		rot.x -= 0.25
	_hip = Transform3D(Basis.from_euler(rot), pos)
	var up := aim and not reloading and _want == weapon and _lower < 0.2
	if up != _raised:
		_raised = up
		if not reloading and _want == weapon:      # those have sounds of their own
			Sfx.play("gun_up" if up else "gun_down", -17.0 if up else -19.0, 0.05)
			Sfx.play("cloth", -24.0, 0.1)
	ads = move_toward(ads, 1.0 if up else 0.0, delta * 5.5)

## The gun's sights seen from here: rear sight at the origin, front sight down -Z.
func _sight_line() -> Transform3D:
	var s: Array = _sights[weapon]
	var t := global_transform.affine_inverse()
	if weapon == "ak":
		t = t * _ak_sk.global_transform * _ak_sk.get_bone_global_pose(_ak_body)
	else:
		t = t * _pm_gun.global_transform
	var rear: Vector3 = t * (s[0] as Vector3)
	var z := (rear - t * (s[1] as Vector3)).normalized()
	var x := (t.basis * (s[2] as Vector3)).cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), rear)

## Where the sights point, in the world.
func sight_dir() -> Vector3:
	return -(global_transform.basis * _sight_line().basis.z).normalized()

func _process(delta: float) -> void:
	_trail(delta)
	if weapon == "pm":
		_follow()
	# a sway to each side with each foot, and a dip with every step
	var step := _bob * PI / 1.75
	var side := sin(step) * _walk
	var dip := cos(step * 2.0) * _walk
	var free := Transform3D(Basis.from_euler(Vector3(lag.y + dip * 0.006, lag.x + side * 0.011, lag.x * 0.7 - side * 0.016)),
		Vector3(lag.x * -0.12 + side * 0.006, lag.y * 0.1 + dip * 0.005, 0))
	transform = free * _hip
	if ads > 0.0 and _sights.has(weapon):
		# the eye goes behind the sights. What moves now is the whole picture,
		# turning about the eye, so that the sights stay in line
		var still := Transform3D(Basis(), Vector3(0, 0, -EYE[weapon])) * _sight_line().affine_inverse()
		var t := Time.get_ticks_msec() * 0.001
		var wave := Vector3(sin(t * 1.3) * 0.0006 + dip * 0.005, sin(t * 0.9) * 0.0006 + side * 0.008, lag.x * 0.35 - side * 0.02)
		wave.x += recoil * (0.006 if weapon == "ak" else 0.022) + lag.y * 0.45
		wave.y += lag.x * 0.45
		var kicked := Transform3D(Basis.from_euler(wave), Vector3(0, 0, recoil * 0.025))
		transform = transform.interpolate_with(kicked * still, smoothstep(0.0, 1.0, ads))
	# the end of the barrel
	if weapon == "ak" and _ak_bone >= 0:
		muzzle.global_position = _ak_sk.global_transform * _ak_sk.get_bone_global_pose(_ak_bone) * _ak_tip
	else:
		muzzle.global_position = _pm_gun.global_transform * _pm_tip
	muzzle.global_basis = global_basis
	_wisp.emitting = heat > 0.12 and visible
	_wisp.amount_ratio = clampf(heat * 1.3, 0.1, 1.0)
	_wisp.amount_ratio *= 1.0 - 0.7 * ads
	_haze.visible = heat > 0.15 and ads < 0.5      # it would swim over the sights
	(_haze.material_override as ShaderMaterial).set_shader_parameter("power", smoothstep(0.15, 0.6, heat))

func _play(a: AnimationPlayer, n: String, speed := 1.0, blend := -1.0) -> void:
	if a.current_animation != n:
		a.play(n, blend, speed)

func _animate_ak(moving: float, floor: bool, reloading: bool, time: float, empty: bool) -> void:
	var busy_ := _ak_anim.current_animation in ["Rig|AK_Draw", "Rig|AK_Shot"] and _ak_anim.is_playing()
	if reloading:
		_play(_ak_anim, "Rig|AK_Reload" + ("_full" if empty else ""), reload_length(empty) / time, 0.15)
	elif busy_:
		pass
	elif moving > 5.2 and floor:
		_play(_ak_anim, "Rig|AK_Run", 1.0, 0.25)
	elif moving > 0.6 and floor:
		_play(_ak_anim, "Rig|AK_Walk", clampf(moving / 4.2, 0.6, 1.3), 0.25)
	else:
		_play(_ak_anim, "Rig|AK_Idle", 1.0, 0.3)

func _animate_pm(moving: float, reloading: bool, time: float, empty: bool) -> void:
	if reloading:
		_play(_pm_anim, "Rig|MK_Reload" + ("Full" if empty else "Fast"), reload_length(empty) / time, 0.12)
	elif _pm_anim.current_animation == "Rig|MK_Shot" and _pm_anim.is_playing():
		pass
	elif moving > 0.6:
		_play(_pm_anim, "Rig|MK_walk", clampf(moving / 4.2, 0.6, 1.5), 0.2)
	else:
		_play(_pm_anim, "Rig|MK_Idle", 1.0, 0.25)
