class_name ViewModel
extends Node3D
## Your hands and what is in them: how they move, and the fire, smoke and hot
## air at the barrel. There are two pairs of hands: one animated with a rifle
## ("ak"), one with a pistol ("pm"). Every other gun is put in place of those,
## its trigger where theirs is; the knife goes into the pistol's hand.

# How the other guns look. fwd, up: which way the model points. len: metres. trig, rear, front:
# the trigger and the sights, as shares of the length: from the butt, and up from the middle of
# the model (measure them with dev/guns.gd).
const LOOK := {
	"akm": {"m": "g_akm", "fwd": Vector3.BACK, "len": 0.89, "trig": Vector2(0.368, 0.026), "rear": Vector2(0.54, 0.148), "front": Vector2(0.954, 0.144), "eye": 0.34, "x": 0.0083},
	"aksu": {"m": "g_aksu", "fwd": Vector3.FORWARD, "len": 0.73, "trig": Vector2(0.46, 0.035), "rear": Vector2(0.548, 0.172), "front": Vector2(0.872, 0.18), "x": 0.009},
	"lr": {"m": "g_lr", "fwd": Vector3.FORWARD, "len": 0.9, "trig": Vector2(0.438, 0.0), "rear": Vector2(0.562, 0.145), "front": Vector2(0.863, 0.145)},
	"val": {"m": "g_val", "fwd": Vector3.RIGHT, "len": 0.875, "trig": Vector2(0.415, 0.012), "rear": Vector2(0.688, 0.128), "front": Vector2(0.983, 0.12), "eye": 0.3, "x": 0.009, "skip": ["bullet", "M_internals", "M_springs"]},
	"smg": {"m": "g_smg", "fwd": Vector3.LEFT, "len": 0.84, "trig": Vector2(0.407, 0.009), "rear": Vector2(0.474, 0.101), "front": Vector2(0.914, 0.117)},
	"svd": {"m": "g_svd", "fwd": Vector3.FORWARD, "len": 1.22, "trig": Vector2(0.273, -0.034), "rear": Vector2(0.5, 0.05), "front": Vector2(0.92, 0.05), "x": -0.0095, "off": Vector3(0.03, -0.115, -0.1)},
	"toz": {"m": "g_toz", "fwd": Vector3.RIGHT, "len": 1.05, "trig": Vector2(0.379, 0.02), "rear": Vector2(0.49, 0.095), "front": Vector2(0.99, 0.099)},
	"obrez": {"m": "g_obrez", "fwd": Vector3.DOWN, "up": Vector3.FORWARD, "len": 0.5, "trig": Vector2(0.356, -0.023), "rear": Vector2(0.45, 0.158), "front": Vector2(0.99, 0.15)},
	"pump": {"m": "g_pump", "fwd": Vector3.FORWARD, "len": 1.0, "trig": Vector2(0.412, 0.011), "rear": Vector2(0.49, 0.114), "front": Vector2(0.985, 0.108)},
	"saiga": {"m": "g_saiga", "fwd": Vector3.RIGHT, "len": 1.05, "trig": Vector2(0.357, 0.042), "rear": Vector2(0.522, 0.150), "front": Vector2(0.755, 0.151), "eye": 0.3, "x": 0.012},
	"mosin": {"m": "g_mosin", "fwd": Vector3.BACK, "len": 1.30, "trig": Vector2(0.25, 0.007), "rear": Vector2(0.464, 0.0745), "front": Vector2(0.972, 0.0745), "eye": 0.16, "x": 0.008, "skip": ["LP_Clip", "LP_Bullet"], "off": Vector3(0.01, -0.04, -0.07)},
	"nagant": {"m": "g_nagant", "fwd": Vector3.BACK, "len": 0.235, "trig": Vector2(0.41, -0.04), "rear": Vector2(0.28, 0.258), "front": Vector2(0.94, 0.271), "skip": ["patron"]},
	"tt": {"m": "g_tt", "fwd": Vector3.BACK, "len": 0.195, "trig": Vector2(0.43, 0.05), "rear": Vector2(0.05, 0.305), "front": Vector2(0.97, 0.305), "skip": ["cartridge", "bullet"]},
	"aps": {"m": "g_aps", "fwd": Vector3.RIGHT, "len": 0.225, "trig": Vector2(0.42, 0.045), "rear": Vector2(0.04, 0.335), "front": Vector2(0.97, 0.335)},
}
const SMALL := ["pm", "nagant", "tt", "aps", "knife", "syringe", "bolt"]     # held like a pistol
const AK_TRIG := Vector3(0, 0.047, 0.068)                 # on the rifle's mesh
const PM_TRIG := Vector3(0, -0.066, -0.10)                # in the pistol's space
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
var relaxed := false               # friendly ground: carried low, the muzzle at the floor
var inspect := 0.0                 # (the film) 0..1: lifted and turned over to look at it, "why won't it fire?"
var cine_off := Vector3.ZERO       # (the film) where the hands point apart from the head (pitch, yaw, roll), turned about the chest
var _relax := 0.0
# how it is carried on friendly ground: [turn about the hand (pitch, yaw, roll), shift (m)]
const RELAX := {"long": [Vector3(-0.38, 0.45, 0.3), Vector3(-0.02, -0.075, 0.02)],      # across the body, the muzzle down and left
	"small": [Vector3(-0.4, 0.3, 0.12), Vector3(-0.03, -0.09, 0.03)],                     # low, the finger off the trigger
	"knife": [Vector3(-0.45, 0.1, 0.2), Vector3(0.02, -0.12, 0.03)]}                      # down by the thigh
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
var _ak_bind := Transform3D()      # the rifle's mesh -> that bone
var _ak_mesh: Array = []
var _guns := {}                    # gun -> the node it is drawn by
var _mags := {}                    # rifle -> its magazine, drawn apart so a reload can pull it out
var _ak_mag := -1                  # the bone the reload animation moves the magazine with
var _mag_rel := Transform3D()      # the rifle's bone seen from the magazine's, when it sits in the gun
var _reloading := false
var _tips := {}                    # gun -> the end of its barrel, in that node
var _hide_arm: Array = []          # the left arm's bones
var _hands_right := -1
var _work := 0.0                   # working the pump or the bolt: seconds left
var _work_for := 1.0
var _slash := 0.0                  # seconds left of a cut
var _slash_for := 1.0
var _deep := false
var _open := 0.0                   # 1 = turned over to put shells in
# how far the rear sight is from the eye
const EYE := {"ak": 0.42, "pm": 0.46}

static func rig_of(id: String) -> String:
	return "pm" if id in SMALL else "ak"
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
	for id in LOOK:
		_make_gun(id)
	_make_knife()
	_make_syringe()
	muzzle = Node3D.new()
	add_child(muzzle)
	_flash = Fx.make_flash()
	muzzle.add_child(_flash)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.8, 0.52)
	_light.light_energy = 0.0
	_light.omni_range = 9.0
	_light.shadow_enabled = Settings.graphics >= 2      # your own flash throws shadows on High and Ultra
	_light.shadow_bias = 0.15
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
	if Fx.now:   # dev scenes (hands.tscn) have no Fx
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

## Ready a model for the hands. `grime`: how worn and dirty a gun is (the hands themselves stay as they are).
func _dress(m: Node3D, grime := 1.0) -> void:
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.extra_cull_margin = 2.0
		g.layers = 2                  # no bullet marks on it
		var hands := "arm" in str(g.name).to_lower() or "arm" in str(g.mesh.resource_name).to_lower()
		for si in g.mesh.get_surface_count():
			var mt := g.mesh.surface_get_material(si).duplicate() as BaseMaterial3D
			mt.metallic_specular = 0.35
			if grime > 0.0 and not hands:
				_grime(mt, grime)
			g.set_surface_override_material(si, mt)

const GRIME := {"mosin": 1.9, "svd": 1.5, "toz": 1.4, "obrez": 1.4}     # how much more worn than the rest

## Years in the Zone: handled with dirty gloves, oiled and never polished. Duller and
## rougher, darker, with real grime (an ambientCG overlay) over it in object space.
func _grime(mt: BaseMaterial3D, k: float) -> void:
	var c := mt.albedo_color
	if mt.albedo_texture == null and (c.r + c.g + c.b) / 3.0 > 0.55:     # bare white steel: blued and worn dark
		mt.albedo_color = Color(0.27, 0.27, 0.26)
		mt.metallic = maxf(mt.metallic, 0.6)
	mt.albedo_color = mt.albedo_color * Color(1.0, 1.0, 1.0).lerp(Color(0.78, 0.75, 0.70), k)
	mt.metallic = mt.metallic * lerpf(1.0, 0.55, k)
	mt.roughness = clampf(lerpf(mt.roughness, maxf(mt.roughness, 0.62) + 0.12, k), 0.0, 1.0)
	mt.metallic_specular = lerpf(0.35, 0.22, k)
	mt.detail_enabled = true
	mt.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mt.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	mt.uv2_triplanar = true
	mt.uv2_world_triplanar = false
	mt.uv2_scale = Vector3.ONE * 6.0
	mt.detail_albedo = Game.tex("res://assets/tex/SurfaceImperfections017_Color.jpg")
	mt.detail_mask = Game.tex("res://assets/tex/SurfaceImperfections017_Opacity.jpg")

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
	for i in _ak_sk.get_bone_count():
		if _ak_sk.get_bone_name(i).begins_with("Pmag_0"):
			_ak_mag = i
	_open_sights()
	_dress(_ak)
	_ak_anim = _ak.find_children("*", "AnimationPlayer", true, false)[0]
	_ak_anim.playback_default_blend_time = 0.18
	for n in ["Idle", "Walk", "Run"]:
		_ak_anim.get_animation("Rig|AK_" + n).loop_mode = Animation.LOOP_LINEAR
	# the end of the barrel: the foremost corner of the rifle's mesh, on the rifle's bone
	for mi in _ak.find_children("*", "MeshInstance3D", true, false):
		if mi.get_aabb().size.x < 0.5:
			_ak_mesh.append(mi)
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
				_ak_bind = bind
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
	_dress(_pm_gun, 1.35)            # it was the shiniest of them all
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
	if weapon == "syringe":
		_inject()
	elif weapon == "knife" and _cutting and _cut_w > 0.0:
		_reach()
	elif weapon == "knife" or weapon == "bolt":      # one hand will do: the other one is behind your back
		for i in _hide_arm:
			_arms.set_bone_global_pose(i, Transform3D(Basis().scaled(Vector3.ONE * 0.01), Vector3(0.6, 1.5, -2.0)))
		_grip_turn()
	var sk := _arms.global_transform
	_pm_gun.global_transform = sk * _bone(_bones["Body"][0]) * (_bones["Body"][1] as Transform3D)
	if _parts.has("slide"):
		_parts["slide"].position.z = _slide * 0.042
	if _parts.has("mag"):
		_parts["mag"].global_transform = sk * _bone(_bones["Mag"][0]) * (_bones["Mag"][1] as Transform3D)

## Another gun, for the rifle's hands or the pistol's.
func _make_gun(id: String) -> void:
	var d: Dictionary = LOOK[id]
	if not Kit.has(d["m"]):
		return
	var small := id in SMALL
	var found := []
	var root: Node3D = (load("res://assets/m/%s.glb" % d["m"]) as PackedScene).instantiate()
	Kit._collect(root, Transform3D(), "", {"skip": d.get("skip", [])}, found)
	var f: Vector3 = d["fwd"]
	var u: Vector3 = d.get("up", Vector3.UP)
	# gun space: the muzzle towards +Z for a rifle, as its mesh is, and -Z for a pistol
	var z := -f if small else f
	var turn := Basis(u.cross(z), u, z).transposed()
	var bb := AABB()
	for i in found.size():
		var b := Kit.bounds(found[i][0], Transform3D(turn, Vector3.ZERO) * (found[i][1] as Transform3D))
		bb = b if i == 0 else bb.merge(b)
	var k: float = d["len"] * 1.47 / bb.size.z
	var sgn := -1.0 if small else 1.0
	var at := func(p: Vector2) -> Vector3:          # a measured point, in the turned model
		var c := bb.get_center()
		return Vector3(c.x + float(d.get("x", 0.0)) * bb.size.z, c.y + p.y * bb.size.z, c.z + sgn * (p.x - 0.5) * bb.size.z)
	var home: Vector3 = PM_TRIG if small else AK_TRIG
	var norm := Transform3D(turn.scaled(Vector3.ONE * k), home - (at.call(d["trig"]) as Vector3) * k)
	var node := Node3D.new()
	add_child(node)
	var mag := Node3D.new()
	for e in found:
		var mi := MeshInstance3D.new()
		mi.mesh = e[0]
		mi.transform = norm * (e[1] as Transform3D)
		var is_mag := not small and _ak_mag >= 0 and str(e[2].name).to_lower().begins_with("mag")
		(mag if is_mag else node).add_child(mi)
	_dress(node, GRIME.get(id, 1.0))
	node.visible = false
	_guns[id] = node
	if mag.get_child_count() > 0:
		add_child(mag)
		_dress(mag)
		mag.visible = false
		_mags[id] = mag
	else:
		mag.free()
	var fix := func(p: Vector2) -> Vector3: return home + ((at.call(p) as Vector3) - (at.call(d["trig"]) as Vector3)) * k
	_sights[id] = [fix.call(d["rear"]), fix.call(d["front"]), Vector3.UP]
	_tips[id] = fix.call(Vector2(1.0, d["front"].y - 0.02))
	root.free()

func _make_knife() -> void:
	var node := Node3D.new()
	add_child(node)
	if Kit.has("g_knife"):
		var found := []
		var root: Node3D = (load("res://assets/m/g_knife.glb") as PackedScene).instantiate()
		Kit._collect(root, Transform3D(), "", {"pick": "Knife_001"}, found)
		# it lies on the ground at an angle: which way does it point?
		var pts: PackedVector3Array = (found[0][1] as Transform3D) * (found[0][0].surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var mid := Vector3.ZERO
		for p in pts:
			mid += p / pts.size()
		var xx := 0.0
		var zz := 0.0
		var xz := 0.0
		for p in pts:
			var o := p - mid
			xx += o.x * o.x
			zz += o.z * o.z
			xz += o.x * o.z
		var ang := 0.5 * atan2(2.0 * xz, xx - zz)
		var f := Vector3(cos(ang), 0, sin(ang))
		if f.x < 0.0:
			f = -f
		var turn := Basis((-f).cross(Vector3.UP) * -1.0, Vector3.UP, -f).transposed()      # the blade towards -Z
		var mi := MeshInstance3D.new()
		mi.mesh = found[0][0]
		var b := Kit.bounds(mi.mesh, Transform3D(turn, Vector3.ZERO) * (found[0][1] as Transform3D))
		var k := 0.27 * 1.47 / b.size.z
		# the origin in the middle of the handle
		var grip := Vector3(b.get_center().x, b.get_center().y, b.end.z - b.size.z * 0.2)
		mi.transform = Transform3D(turn.scaled(Vector3.ONE * k), -grip * k) * (found[0][1] as Transform3D)
		node.add_child(mi)
		root.free()
	_dress(node)
	node.visible = false
	_guns["knife"] = node
	var bolt := Bolt.model()
	bolt.scale = Vector3.ONE * 1.47
	for mi in bolt.get_children():
		mi.layers = 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new()
	holder.add_child(bolt)
	bolt.rotation = Vector3(PI / 2, 0, 0)
	bolt.position = Vector3(0, 0, -0.06)          # it sticks out of the fist, the way the knife does
	add_child(holder)
	holder.visible = false
	_guns["bolt"] = holder
	for i in _arms.get_bone_count():
		var n := _arms.get_bone_name(i)
		if n.begins_with("Arm_L") or n.begins_with("UpArm_L") or n.begins_with("Forearm_L") or ".L" in n or "_L" in n:
			_hide_arm.append(i)
		if n.begins_with("Hand_R"):
			_hands_right = i

# where the knife sits on the right hand's bone
var knife_at := Transform3D(Basis.from_euler(Vector3(0, 0, 0)), Vector3(0, 0.10, 0.0))
var blade := Vector3.ZERO          # how the knife is turned in the hand now (euler, about the grip)
var blade_test := Vector3.INF      # dev/hands.gd: hold it so, to find the hand's axes

# cutting up a body: where the knife and the left hand should be, in the world
var _cutting := false
var _cut_k := Transform3D()
var _cut_l := Transform3D()
var _cut_w := 0.0
var _cut_turn := INF               # how the knife is turned in the hand
var _rights: Array = []
var _left_turn := Quaternion()
var _lefts: Array = []
var _hand_l := -1
var _blood := 0.0
var _blood_mat: ShaderMaterial
const BLADE_MID := 0.25            # from the middle of the handle

func begin_cut() -> void:
	_cutting = true
	_cut_turn = INF
	_left_turn = Quaternion()
	weapon = "knife"                # at once: there's no time to lose
	_want = "knife"
	_lower = 0.0
	show_gun()
	_cut_w = 0.0
	_sides()

## Which bones are the left arm's and which the right one's.
func _sides() -> void:
	if not _rights.is_empty():
		return
	for p in _pairs:
		var n := _arms.get_bone_name(p[0])
		if ".L" in n or "_L" in n:
			_lefts.append(p[0])
			if n.begins_with("Hand_L"):
				_hand_l = p[0]
			elif n.begins_with("Forearm_L"):
				_elbow_l = p[0]
		elif ".R" in n or "_R" in n:
			_rights.append(p[0])
			if n.begins_with("Forearm_R"):
				_elbow_r = p[0]

## The knife never turns in the fist: it sits there as it does in the guard, and the arm turns
## instead, so that the blade points where the move (`blade`) wants it. Most of the turn is the
## forearm's, pivoting at the wrist, so the blade stays where the move put it; the wrist bends for
## the rest. (Turning the knife about its grip pushed the handle through the palm and out of the
## back of the hand.)
const FOREARM_SHARE := 0.6
const ARM_MAX := 1.15
var reverse_grip := false
## How the knife sits in the fist (about its grip): as in the guard, or turned over, point down.
func grip(rev: bool) -> Basis:
	var g := Basis.from_euler(GUARD[2])
	return g * Basis(Vector3.RIGHT, PI) if rev else g
var _hand_tree: Array = []         # the right hand and its fingers
var _forearm_tree: Array = []      # the right forearm, the hand and the fingers
func _grip_turn() -> void:
	_sides()
	if _hand_tree.is_empty():
		for i in _arms.get_bone_count():
			if _under(i, _hands_right):
				_hand_tree.append(i)
			if _elbow_r >= 0 and _under(i, _elbow_r):
				_forearm_tree.append(i)
	# two grips: the point out of the thumb side, or (for stabbing down) out of the little finger's;
	# take the one that asks less of the arm
	var kb := knife_at.basis
	var want := kb * Basis.from_euler(blade)
	var q_fwd := Quaternion((want * grip(false).inverse() * kb.inverse()).orthonormalized())
	var q_rev := Quaternion((want * grip(true).inverse() * kb.inverse()).orthonormalized())
	reverse_grip = q_rev.get_angle() < q_fwd.get_angle() - 0.2
	var qd: Quaternion = q_rev if reverse_grip else q_fwd
	if qd.get_angle() > ARM_MAX:           # no further than an arm goes: the knife lags a little instead
		qd = Quaternion.IDENTITY.slerp(qd, ARM_MAX / qd.get_angle())
	var d := Basis(qd)                     # in the hand's own space
	var hand := _arms.get_bone_global_pose(_hands_right)
	var q := Quaternion((hand.basis.orthonormalized() * d * hand.basis.orthonormalized().inverse()).orthonormalized())
	if q.is_equal_approx(Quaternion.IDENTITY):
		return
	var wrist := hand.origin
	var arm_q := Quaternion.IDENTITY.slerp(q, FOREARM_SHARE if not _forearm_tree.is_empty() else 0.0)
	var fa := Basis(arm_q)
	var hb := Basis(q * arm_q.inverse())
	var tf := Transform3D(fa, wrist - fa * wrist)          # (the wrist stays where it is in both)
	var th := Transform3D(hb, wrist - hb * wrist) * tf
	var was := {}                      # all from one look: the poses read back are not fresh until the next update
	for i in _forearm_tree + _hand_tree:
		was[i] = _arms.get_bone_global_pose(i)
	for i in _forearm_tree:
		if not i in _hand_tree:
			_arms.set_bone_global_pose(i, tf * was[i])
	for i in _hand_tree:
		_arms.set_bone_global_pose(i, th * was[i])

func _under(i: int, root: int) -> bool:
	while i >= 0:
		if i == root:
			return true
		i = _arms.get_bone_parent(i)
	return false

# ------------------------------------------------------------ the medkit: a syringe into your left arm
# when, in seconds: the cap comes off, the needle goes in, you press, it's empty, it comes out, all done
const JAB := {"cap": 0.55, "in": 0.96, "press": 1.10, "pressed": 1.65, "out": 1.85, "done": 2.35}
const BARREL := 1.75               # how large the syringe is drawn (the hands are 1.47)
const TIP := 0.232                 # from the middle of the fist to the point of the needle
# [when, where, turned how], as the eye sees it: the point of the needle (from where it goes in), and the left wrist
const NEEDLE := [
	[0.00, Vector3(0.34, -0.50, 0.10), Vector3(0.3, 0.2, 0.5)], [0.36, Vector3(0.13, 0.15, -0.02), Vector3(0.1, 0.25, 0.75)], [0.60, Vector3(0.14, 0.17, -0.02), Vector3(0.05, 0.2, 0.65)],
	[0.84, Vector3(0.17, 0.24, 0.03), Vector3(0.25, 0.0, 0.1)], [0.96, Vector3(-0.012, -0.035, -0.008), Vector3.ZERO], [1.06, Vector3(-0.006, -0.026, -0.004), Vector3(0.0, 0.0, 0.03)], [1.40, Vector3(-0.010, -0.032, -0.006), Vector3(0.02, 0.0, -0.02)],
	[1.70, Vector3(-0.008, -0.028, -0.004), Vector3.ZERO], [1.90, Vector3(0.10, 0.14, 0.02), Vector3(0.1, 0.1, 0.25)], [2.05, Vector3(0.20, 0.10, 0.05), Vector3(0.2, 0.1, 0.5)], [2.35, Vector3(0.45, -0.55, 0.15), Vector3(0.3, 0.2, 0.9)]]
const WRIST := [
	[0.00, Vector3(-0.22, -0.42, 0.12), Vector3(-0.3, 0.0, -0.3)], [0.38, Vector3(0.0, 0.0, 0.0), Vector3.ZERO], [0.80, Vector3(0.0, 0.012, 0.01), Vector3(0.0, 0.05, 0.06)], [0.95, Vector3(0.0, 0.0, 0.0), Vector3.ZERO],
	[1.01, Vector3(0.012, -0.04, -0.012), Vector3(0.0, -0.06, -0.10)], [1.22, Vector3(0.0, -0.006, 0.0), Vector3(0.0, 0.0, -0.02)], [1.66, Vector3(0.0, -0.010, 0.0), Vector3(0.0, 0.0, -0.03)], [1.90, Vector3(-0.01, 0.014, 0.01), Vector3(0.0, 0.0, 0.06)],
	[2.08, Vector3(-0.03, -0.02, 0.02), Vector3(0.0, 0.0, 0.0)], [2.35, Vector3(-0.26, -0.48, 0.12), Vector3(-0.3, 0.0, -0.3)]]
const WRIST_AT := Vector3(0.10, -0.15, -0.60)
const ELBOW_TO := Vector3(-0.80, -0.50, 0.32)        # which way the elbow is from it
const VEIN := Vector3(-0.055, -0.185, -0.55)           # where the needle goes in
const NEEDLE_TO := Vector3(-0.80, -0.55, -0.18)       # which way it points
var jab := -1.0
var _elbow_l := -1
var _elbow_r := -1
var _jab_turn := INF
var _plunger: Node3D
var _lamp: OmniLight3D
var _liquid: Node3D

func begin_jab() -> void:
	_sides()
	jab = -1.0
	_want = "syringe"

## The syringe, taken apart so that its plunger can be pressed. Its needle points to +Z, the fist is round the origin.
func _make_syringe() -> void:
	var node := Node3D.new()
	add_child(node)
	_guns["syringe"] = node
	node.visible = false
	var lamp := OmniLight3D.new()      # enough to see your own hands by
	lamp.light_energy = 0.55
	lamp.light_color = Color(1.0, 0.92, 0.8)
	lamp.omni_range = 1.6
	lamp.light_cull_mask = 2
	lamp.shadow_enabled = false
	_lamp = lamp
	lamp.visible = false
	lamp.position = Vector3(-0.15, 0.35, 0.1)
	add_child(lamp)
	if not Kit.has("syringe"):
		return
	var found := []
	var root: Node3D = (load("res://assets/m/syringe.glb") as PackedScene).instantiate()
	Kit._collect(root, Transform3D(), "", {}, found)
	var norm := Transform3D(Basis(Vector3.UP, -PI * 0.5).scaled(Vector3.ONE * BARREL), Vector3.ZERO) * Transform3D(Basis(), Vector3(0.058, 0, 0))
	for f in found:
		var xf: Transform3D = norm * (f[1] as Transform3D)
		if not "Base" in f[2].name:
			var glass := MeshInstance3D.new()
			glass.mesh = f[0]
			glass.transform = xf
			node.add_child(glass)
			continue
		var a: Array = f[0].surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var parts := [PackedInt32Array(), PackedInt32Array()]
		for t in range(0, ix.size(), 3):
			var moves := true
			var ring := true            # for the fingers: it would stick out of the fist
			for k in 3:
				var p := v[ix[t + k]]
				ring = ring and p.x > 11.67 and p.x < 14.06 and absf(p.y - 14.76) > 0.26 and absf(p.z - 22.79) < 0.14
				moves = moves and (p.x > 14.19 or p.x > 13.68 and absf(p.y - 14.77) < 0.27)
			if ring:
				continue
			for k in 3:
				parts[1 if moves else 0].append(ix[t + k])
		for i in 2:
			a[Mesh.ARRAY_INDEX] = parts[i]
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mesh.surface_set_material(0, f[0].surface_get_material(0))
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.transform = xf
			var holder := Node3D.new()
			holder.add_child(mi)
			node.add_child(holder)
			if i == 1:
				_plunger = holder
				mi.add_child(_rod(0.22, 3.4, 12.4, Color(0.35, 0.33, 0.30), 0.8))
			else:
				_liquid = Node3D.new()
				_liquid.position.x = 5.45          # grows from the needle's end
				mi.add_child(_liquid)
				_liquid.add_child(_rod(0.81, 4.8, 2.4, Color(0.95, 0.48, 0.06, 0.8), 0.0))
	root.free()
	_dress(node, 0.0)

func _rod(r: float, length: float, x: float, c: Color, metal: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = length
	mesh.radial_segments = 20
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.35
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = Color(c, 1.0)
		m.emission_energy_multiplier = 0.25
	mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation.z = PI * 0.5
	mi.position = Vector3(x, 14.77, 22.79)
	return mi

## The left forearm across your eyes, the right fist with the needle over it.
func _inject() -> void:
	var t := maxf(jab, 0.0)
	var to: Transform3D = _arms.global_transform.affine_inverse() * get_parent().global_transform      # from what the eye sees to the arms
	var turn: Basis = to.basis.orthonormalized()
	var hold := smoothstep(JAB["in"], JAB["press"], t) * (1.0 - smoothstep(JAB["pressed"], JAB["out"], t))
	var ms := Time.get_ticks_msec() * 0.001
	var tremble := Vector3(sin(ms * 31.0), sin(ms * 37.0 + 1.0), 0.0) * 0.0016 * (0.4 + hold)
	var was := {}
	for i in _rights + _lefts:
		was[i] = _arms.get_bone_global_pose(i)
	# the left arm
	var lr := Basis.from_euler(Butcher.along(WRIST, t, 2))
	var wrist: Vector3 = was[_hand_l].origin
	var arm: Vector3 = (was[_elbow_l].origin - wrist).normalized()
	var across := (lr * ELBOW_TO).normalized()
	var rot: Basis = turn * Basis(Quaternion(turn.inverse() * arm, across)) * turn.inverse()
	rot = Basis((turn * across).normalized(), LEFT_ROLL) * rot
	var dl := Transform3D(rot, to * (WRIST_AT + Butcher.along(WRIST, t, 1) + tremble) - rot * wrist)
	for i in _lefts:
		_arms.set_bone_global_pose(i, dl * was[i])
	# the right one
	var kn: Transform3D = (was[_hands_right] * knife_at).orthonormalized()
	var way := Basis.from_euler(Butcher.along(NEEDLE, t, 2)) * NEEDLE_TO.normalized()
	var x := Vector3.RIGHT.slide(way).normalized()
	var b: Basis = turn * Basis(x, way.cross(x), way)
	if _jab_turn == INF:               # turn the fist about the needle until the arm comes from the lower right
		var best := -INF
		for a in 36:
			var out: Vector3 = (b * Basis(Vector3.BACK, a * TAU / 36.0) * kn.basis.inverse() * (was[_elbow_r].origin - kn.origin)).normalized()
			var score := out.dot(turn * Vector3(0.50, -0.70, 0.50).normalized())
			if score > best:
				best = score
				_jab_turn = a * TAU / 36.0
	b = b * Basis(Vector3.BACK, _jab_turn)
	var dr := Transform3D(b, to * (VEIN + Butcher.along(NEEDLE, t, 1) + tremble - way * TIP)) * kn.affine_inverse()
	for i in _rights:
		_arms.set_bone_global_pose(i, dr * was[i])
	if _plunger:
		var left := 1.0 - smoothstep(JAB["press"], JAB["pressed"], t)
		_plunger.position.z = -0.026 * BARREL * left
		_liquid.scale.x = maxf(0.02, left)
const LEFT_ROLL := 0.0

func cut(knife: Transform3D, left: Transform3D, w: float) -> void:
	_cut_k = knife
	_cut_l = left
	_cut_w = w

func end_cut() -> void:
	_cutting = false

## Blood on the hands and the knife, 0 to 1. It dries and wears off.
func bloody(k: float) -> void:
	_blood = maxf(_blood, minf(k, 1.0))
	if _blood_mat == null:
		_blood_mat = ShaderMaterial.new()
		_blood_mat.shader = load("res://shaders/bloody.gdshader")
		_blood_mat.set_shader_parameter("noise_tex", Kit.noise())
		for n in [_pm, _ak, _guns["knife"]]:
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				if n == _guns["knife"] or mi.get_aabb().size.x > 0.5:      # hands, not guns
					mi.material_overlay = _blood_mat

## Both arms, moved stiffly so that the blade and the palm are where they should be.
func _reach() -> void:
	var s := _arms.global_transform
	var inv := s.affine_inverse()
	var kn := (_arms.get_bone_global_pose(_hands_right) * knife_at).orthonormalized()
	var to := inv * _cut_k
	to.basis = to.basis.orthonormalized()
	if _cut_turn == INF:
		# turn the knife about its own length until the arm comes in from the lower right
		var best := -INF
		var elbow := _arms.find_bone(_arms.get_bone_name(_rights[0]))
		for i in _rights:
			if _arms.get_bone_name(i).begins_with("Forearm_R"):
				elbow = i
		var cam_in: Basis = inv.basis * get_parent().global_transform.basis
		var want: Vector3 = (cam_in * Vector3(0.12, -0.68, 0.72)).normalized()
		for a in 24:
			var turn := a * TAU / 24.0
			var b := to.basis * Basis(Vector3.BACK, turn)
			var arm := (b * kn.basis.inverse() * (_arms.get_bone_global_pose(elbow).origin - kn.origin)).normalized()
			var off := minf(absf(wrapf(turn, -PI, PI)), absf(wrapf(turn - PI, -PI, PI)))      # the edge should be underneath
			var score := arm.dot(want) - 0.12 * off
			if score > best:
				best = score
				_cut_turn = turn
	to.basis = to.basis * Basis(Vector3.BACK, _cut_turn)
	to.origin += to.basis.z * BLADE_MID
	var d := kn.interpolate_with(to, _cut_w) * kn.affine_inverse()
	var was := {}                  # (moving one bone moves those on it: so first see where they all are)
	for i in _rights + _lefts:
		was[i] = _arms.get_bone_global_pose(i)
	for i in _rights:
		_arms.set_bone_global_pose(i, d * was[i])
	var palm: Vector3 = was[_hand_l] * Vector3(0, 0.10, 0)
	if _left_turn == Quaternion():      # and the left one from the lower left
		for i in _lefts:
			if _arms.get_bone_name(i).begins_with("Forearm_L"):
				var arm: Vector3 = (was[i].origin - palm).normalized()
				var want: Vector3 = (inv.basis * get_parent().global_transform.basis * Vector3(-0.42, -0.45, 0.79)).normalized()
				_left_turn = Quaternion(arm, want)
	var rot: Basis = (inv.basis * _cut_l.basis * get_parent().global_transform.basis.inverse() * s.basis).orthonormalized() * Basis(_left_turn)
	var dl := Transform3D(rot, inv * _cut_l.origin - rot * palm)
	for i in _lefts:
		_arms.set_bone_global_pose(i, dl * was[i])

## Where the right arm leaves the screen (its shoulder), in our own space.
func _shoulder() -> Vector3:
	if _shoulder_bone < 0:
		for i in _arms.get_bone_count():
			var n := _arms.get_bone_name(i)
			if n.begins_with("UpArm_R") or (_shoulder_bone < 0 and n.begins_with("Arm_R")):
				_shoulder_bone = i
		if _shoulder_bone < 0:
			return Vector3(0.25, -0.35, 0.35)
	return global_transform.affine_inverse() * _arms.global_transform * _arms.get_bone_global_pose(_shoulder_bone).origin
var _shoulder_bone := -1

# The knife's moves, keyed: [share of the move, where the hand goes (m), how the arm turns about
# the shoulder (pitch, yaw, roll), how the knife turns in the hand (tip forward, tip to the
# right, roll of the edge)]. "len": seconds; "hit": the share at which it bites.
# Every move starts and ends in the guard: knife up and forward, the point towards the enemy.
const GUARD := [Vector3(0.0, -0.01, -0.02), Vector3(0.05, 0.06, 0.0), Vector3(0.75, -0.25, 0.0)]
const KNIFE := {
	# forehand: cocked back over the right shoulder, then flat across to the left hip, the point leading
	"slash_r": {"len": 0.5, "hit": 0.42, "keys": [
		[0.0, GUARD[0], GUARD[1], GUARD[2]],
		[0.22, Vector3(0.05, 0.05, 0.05), Vector3(0.25, -0.38, -0.35), Vector3(0.3, 0.9, 0.4)],
		[0.42, Vector3(-0.02, -0.02, -0.06), Vector3(-0.05, 0.2, 0.22), Vector3(0.55, -1.25, 1.45)],
		[0.58, Vector3(-0.05, -0.08, -0.02), Vector3(-0.25, 0.46, 0.38), Vector3(0.5, -1.0, 1.5)],
		[1.0, GUARD[0], GUARD[1], GUARD[2]]]},
	# backhand: back across from the left to the right, the edge turned the other way
	"slash_l": {"len": 0.48, "hit": 0.42, "keys": [
		[0.0, GUARD[0], GUARD[1], GUARD[2]],
		[0.22, Vector3(-0.06, 0.03, 0.03), Vector3(0.12, 0.42, 0.35), Vector3(0.4, -1.1, -1.3)],
		[0.42, Vector3(0.0, -0.01, -0.06), Vector3(0.0, -0.06, -0.12), Vector3(0.55, 1.2, -1.5)],
		[0.6, Vector3(0.05, -0.05, -0.03), Vector3(-0.15, -0.42, -0.3), Vector3(0.5, 1.0, -1.5)],
		[1.0, GUARD[0], GUARD[1], GUARD[2]]]},
	# from high on the right down across the body to low on the left
	"slash_d": {"len": 0.55, "hit": 0.45, "keys": [
		[0.0, GUARD[0], GUARD[1], GUARD[2]],
		[0.25, Vector3(0.05, 0.1, 0.05), Vector3(0.45, -0.3, -0.25), Vector3(-0.1, 0.75, 0.5)],
		[0.45, Vector3(-0.02, 0.0, -0.06), Vector3(-0.15, 0.18, 0.3), Vector3(0.5, -1.1, 1.2)],
		[0.62, Vector3(-0.06, -0.09, -0.02), Vector3(-0.42, 0.42, 0.42), Vector3(0.4, -0.9, 1.3)],
		[1.0, GUARD[0], GUARD[1], GUARD[2]]]},
	# drawn back to the hip, the blade flat, then driven in at the crosshair, a twist, and out
	"thrust": {"len": 0.7, "hit": 0.4, "keys": [
		[0.0, GUARD[0], GUARD[1], GUARD[2]],
		[0.25, Vector3(0.05, -0.04, 0.06), Vector3(-0.1, -0.12, -0.2), Vector3(0.45, -0.5, 1.57)],
		[0.4, Vector3(-0.03, 0.01, -0.12), Vector3(0.06, 0.24, 0.1), Vector3(0.55, -0.85, 1.57)],
		[0.55, Vector3(-0.03, 0.01, -0.11), Vector3(0.06, 0.24, 0.14), Vector3(0.55, -0.85, 2.3)],
		[0.75, Vector3(0.02, -0.03, 0.02), Vector3(-0.05, 0.0, -0.05), Vector3(0.6, -0.4, 0.8)],
		[1.0, GUARD[0], GUARD[1], GUARD[2]]]},
	# low and to the middle, then a steep stab up under the ribs, and ripped out
	"gut": {"len": 0.7, "hit": 0.45, "keys": [
		[0.0, GUARD[0], GUARD[1], GUARD[2]],
		[0.25, Vector3(-0.02, -0.07, 0.03), Vector3(-0.28, 0.12, 0.15), Vector3(0.15, -0.3, 0.3)],
		[0.45, Vector3(-0.05, 0.03, -0.1), Vector3(0.22, 0.32, 0.2), Vector3(-0.15, -0.45, 0.4)],
		[0.58, Vector3(-0.05, 0.05, -0.09), Vector3(0.3, 0.32, 0.25), Vector3(-0.2, -0.45, 1.2)],
		[0.78, Vector3(0.0, -0.04, 0.02), Vector3(-0.1, 0.05, 0.0), Vector3(0.5, -0.3, 0.3)],
		[1.0, GUARD[0], GUARD[1], GUARD[2]]]},
	# the knife flipped point-down in the fist, raised high, and brought down into the neck
	"hammer": {"len": 0.85, "hit": 0.5, "keys": [
		[0.0, GUARD[0], GUARD[1], GUARD[2]],
		[0.18, Vector3(0.0, 0.03, 0.02), Vector3(0.12, 0.02, 0.0), Vector3(2.4, 0.3, 0.0)],
		[0.34, Vector3(0.0, 0.1, 0.0), Vector3(0.48, -0.06, -0.12), Vector3(3.6, 0.6, 0.0)],
		[0.5, Vector3(-0.05, 0.0, -0.1), Vector3(-0.06, 0.2, 0.1), Vector3(3.75, 0.45, 0.0)],
		[0.64, Vector3(-0.05, -0.02, -0.08), Vector3(-0.13, 0.22, 0.1), Vector3(3.7, 0.45, 0.0)],
		[0.84, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.05, 0.0), Vector3(1.7, 0.1, 0.0)],
		[1.0, GUARD[0], GUARD[1], GUARD[2]]]},
	# a bolt: drawn back and up beside the head, thrown overhand, the arm follows through down
	"toss": {"len": 0.62, "hit": 0.5, "keys": [
		[0.0, Vector3(0.0, -0.04, 0.0), Vector3(0.0, 0.0, 0.0), GUARD[2]],
		[0.3, Vector3(0.06, 0.03, -0.02), Vector3(0.26, -0.12, -0.15), Vector3(0.2, -0.2, 0.0)],
		[0.5, Vector3(-0.01, 0.03, -0.1), Vector3(0.05, 0.12, 0.05), Vector3(0.9, -0.2, 0.0)],
		[0.72, Vector3(-0.03, -0.08, -0.05), Vector3(-0.4, 0.22, 0.12), Vector3(1.0, -0.2, 0.0)],
		[1.0, Vector3(-0.02, -0.2, 0.0), Vector3(-0.6, 0.18, 0.1), Vector3(1.0, -0.2, 0.0)]]},
}
const LIGHT := ["slash_r", "slash_l", "slash_d"]
const HEAVY := ["thrust", "gut", "hammer"]
var _move := "slash_r"
var _last_cut := -10.0             # when the last light cut ended: quick ones chain into a combination

## A slash across (they chain: right, back left, down) or a heavy stab. Returns [seconds, when it bites].
func slash(deep: bool) -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	var m := ""
	if deep:
		m = HEAVY[randi() % HEAVY.size()]
		if m == _move:
			m = HEAVY[(HEAVY.find(m) + 1 + randi() % 2) % HEAVY.size()]
	elif now - _last_cut < 0.45 and _move in LIGHT:
		m = LIGHT[(LIGHT.find(_move) + 1) % LIGHT.size()]
	else:
		m = ["slash_r", "slash_d"][randi() % 2]
	var length := knife_move(m)
	if not deep:
		_last_cut = now + length
	return [length, length * float(KNIFE[m]["hit"])]

## Play one move by name. Returns its length in seconds.
func knife_move(m: String) -> float:
	_move = m
	_deep = m in HEAVY
	_slash_for = float(KNIFE[m]["len"])
	_slash = _slash_for
	return _slash_for

## The hand, the arm and the knife at share s of the move: smooth through every key.
func _knife_pose() -> Array:
	if _slash <= 0.0 or not KNIFE.has(_move):
		return GUARD
	var keys: Array = KNIFE[_move]["keys"]
	var s := clampf(1.0 - _slash / _slash_for, 0.0, 1.0)
	var i := 0
	while i < keys.size() - 2 and s > float(keys[i + 1][0]):
		i += 1
	var t0: float = keys[i][0]
	var t1: float = keys[i + 1][0]
	var u := clampf((s - t0) / maxf(t1 - t0, 0.001), 0.0, 1.0)
	var out := []
	for c in [1, 2, 3]:
		var p0: Vector3 = keys[maxi(i - 1, 0)][c]
		var p1: Vector3 = keys[i][c]
		var p2: Vector3 = keys[i + 1][c]
		var p3: Vector3 = keys[mini(i + 2, keys.size() - 1)][c]
		out.append(p1.cubic_interpolate(p2, p0, p3, u))
	return out

## How the arm's turn tips your head with it: a little lean into the cut.
func knife_lean() -> float:
	if weapon != "knife" or _slash <= 0.0:
		return 0.0
	var k := _knife_pose()
	return (k[1] as Vector3).z * 0.05 + (k[1] as Vector3).y * -0.03

## Work the pump or the bolt.
func work(sec: float) -> void:
	_work = sec
	_work_for = sec

func swap(to: String) -> void:
	_want = to

func busy() -> bool:
	return _want != weapon or _lower > 0.35 or weapon == "bolt"

## Throw a bolt: the gun dips, the free hand comes up with it and throws overhand.
## Returns the seconds until it leaves the hand, or -1 if a throw is already going.
func toss() -> float:
	if weapon == "bolt" or _want == "bolt" or not _guns.has("bolt"):
		return -1.0
	_toss_back = _want
	_want = "bolt"
	_tossed = false
	return (1.0 - _lower) / 8.0 + 1.0 / 8.0 + float(KNIFE["toss"]["len"]) * float(KNIFE["toss"]["hit"])
var _toss_back := ""
var _tossed := false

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
	heat = minf(1.0, heat + clampf(float(Guns.of(weapon)["kick"]) * 3.0, 0.04, 0.14))
	_slide = 1.0
	var loud := clampf(0.7 + float(Guns.of(weapon)["kick"]) * 9.0, 0.7, 1.5) * (1.0 if rig_of(weapon) == "ak" else 0.7)
	if Guns.of(weapon).get("quiet", false):
		loud = 0.12
	_light.light_energy = 4.8 * loud * (1.0 - 0.5 * ads)
	_light.shadow_enabled = Settings.graphics >= 2        # (the setting may have changed since)
	# down the sights the barrel is right in front of your eye: keep it small
	_light.light_cull_mask = 0xFFFFF if ads < 0.5 else 0xFFFFD      # and the sights dark
	Fx.fire_flash(_flash, 0.75 * loud * lerpf(1.0, 0.55, ads))
	_lag_v += Vector2(randf_range(-0.3, 0.3), randf_range(-0.2, 0.3))
	var b := global_transform.basis
	if ads < 0.5 or randf() < 0.2:
		Fx.now.burst("muzzle", muzzle.global_position, -b.z + b.y * 0.1)
	# the empty case goes out to the right
	if weapon in ["toz", "obrez", "nagant", "pump", "mosin"]:
		pass                       # it stays inside for now
	elif ads > 0.5:
		var eye: Transform3D = get_parent().global_transform
		Fx.now.burst("shell", eye * Vector3(0.09, -0.09, -0.5), eye.basis * Vector3(1.0, 0.15, -0.2))
	else:
		Fx.now.burst("shell", global_transform * (Vector3(0.12, -0.13, -0.42) if rig_of(weapon) == "ak" else Vector3(0.08, -0.07, -0.42)), b.x + b.y * 0.7 + b.z * 0.25)
	if rig_of(weapon) == "ak":
		_ak_anim.play("Rig|AK_Shot", 0.02, 1.6)
		_ak_anim.seek(0.0)
	else:
		_pm_anim.play("Rig|MK_Shot", 0.0, 1.3)
		_pm_anim.seek(0.0)
	if last:
		heat = minf(1.0, heat + 0.1)

func reload_length(empty: bool) -> float:
	if rig_of(weapon) == "ak":
		return _ak_anim.get_animation("Rig|AK_Reload" + ("_full" if empty else "")).length
	return _pm_anim.get_animation("Rig|MK_Reload" + ("Full" if empty else "Fast")).length

func animate(delta: float, moving: float, floor: bool, reloading: bool, reload_time: float, empty: bool) -> void:
	_reloading = reloading and not Guns.of(weapon).get("shells", false)
	heat = maxf(0.0, heat - delta * 0.11)
	if _blood_mat:
		_blood = maxf(0.0, _blood - delta * 0.012)
		_blood_mat.set_shader_parameter("amount", _blood)
	if weapon == "syringe":
		jab = maxf(jab, 0.0) + delta
	else:
		jab = -1.0
	_work = maxf(0.0, _work - delta)
	_slash = maxf(0.0, _slash - delta)
	var shells: bool = Guns.of(weapon).get("shells", false) or Guns.of(weapon).get("reload", "") == "break"
	_open = move_toward(_open, 1.0 if reloading and shells else 0.0, delta * 4.0)
	recoil = lerpf(recoil, 0.0, clampf(delta * 15.0, 0.0, 1.0))
	_slide = maxf(0.0, _slide - delta * 14.0) if not (weapon == "pm" and empty and not reloading) else 0.9
	_light.light_energy = maxf(0.0, _light.light_energy - delta * 130.0)
	_lower = move_toward(_lower, 1.0 if _want != weapon else 0.0, delta * (8.0 if "bolt" in [_want, weapon] else 5.0))
	if _lower >= 1.0 and _want != weapon:
		weapon = _want
		show_gun()
		heat *= 0.3
		if rig_of(weapon) == "ak":
			_ak_anim.play("Rig|AK_Draw", 0.0)
	if weapon == "bolt" and _want == "bolt" and _lower <= 0.0:
		if not _tossed:                 # the hand is up: throw
			_tossed = true
			knife_move("toss")
		elif _slash <= 0.0:             # thrown: back to the gun
			_want = _toss_back
	_bob += delta * moving
	_walk = lerpf(_walk, clampf(moving / 4.2, 0.0, 1.6) if floor and moving > 0.4 else 0.0, clampf(delta * 7.0, 0.0, 1.0))
	var run := moving > 5.2 and floor
	if rig_of(weapon) == "ak":
		_animate_ak(moving, floor, reloading, reload_time, empty)
	else:
		_animate_pm(moving, reloading, reload_time, empty)
		_follow()
	var small := rig_of(weapon) == "pm"
	var heavy := clampf(float(Guns.of(weapon).get("kick", 0.0)) / (0.031 if small else 0.013), 0.6, 3.0)
	var kick := recoil * (0.03 if not small else 0.045) * minf(heavy, 2.2)
	var pos := Vector3(0, -_lower * 0.35, kick) + (LOOK.get(weapon, {}).get("off", Vector3.ZERO) as Vector3)
	var rot := Vector3(recoil * (0.025 if not small else 0.07) * heavy - _lower * 0.5, 0, 0)
	if _open > 0.0:                       # turned over, its belly towards you, to put shells in
		var o := smoothstep(0.0, 1.0, _open)
		if Guns.of(weapon).get("reload", "") == "break":
			pos += Vector3(-0.02, 0.05, 0.02) * o
			rot += Vector3(-0.08, 0.22, -0.2) * o
		else:
			pos += Vector3(-0.02, -0.05 + 0.012 * sin(Time.get_ticks_msec() * 0.012), 0.04) * o
			rot += Vector3(0.22, 0.28, -0.4) * o
	if _work > 0.0:
		var w := sin((1.0 - _work / _work_for) * PI)
		pos += Vector3(0.01, -0.015, 0.05) * w
		rot += Vector3(-0.06, 0.03, -0.14) * w
	# the knife swings from the shoulder, not from the eye: the arm's open end stays out of sight
	var swing := Transform3D()
	if (weapon == "knife" and not _cutting) or weapon == "bolt":
		var kp := _knife_pose()
		var sh := _shoulder()
		swing = Transform3D(Basis(), sh + (kp[0] as Vector3)) * Transform3D(Basis.from_euler(kp[1]), -sh)
		blade = kp[2] if blade_test == Vector3.INF else blade_test
	var was_relaxed := _relax > 0.5
	_relax = move_toward(_relax, 1.0 if relaxed else 0.0, delta * 2.2)
	if (_relax > 0.5) != was_relaxed:
		Sfx.play("gun_down" if _relax > 0.5 else "gun_up", -18.0, 0.05)
		Sfx.play("cloth", -22.0, 0.1)
	if small and run:
		pos += Vector3(sin(_bob * 1.4) * 0.02, -0.06 + absf(cos(_bob * 1.4)) * 0.02, 0.02)
		rot.x -= 0.25
	_hip = Transform3D(Basis.from_euler(rot), pos) * swing
	if _relax > 0.0:                         # turned about the hand, not the eye, or it leaves the screen
		var r := smoothstep(0.0, 1.0, _relax)
		var turn: Vector3 = RELAX["knife" if weapon == "knife" else ("small" if small else "long")][0]
		var move: Vector3 = RELAX["knife" if weapon == "knife" else ("small" if small else "long")][1]
		var grip := Vector3(0.1, -0.16, -0.32)
		_hip = Transform3D(Basis(), grip + move * r + Vector3(0, sin(_bob * 0.7) * 0.004 * r, 0)) * Transform3D(Basis.from_euler(turn * r), Vector3.ZERO) * Transform3D(Basis(), -grip) * _hip
	if inspect > 0.0:                        # lifted towards the eye and rolled onto its side, about the hand
		var ins := smoothstep(0.0, 1.0, inspect)
		var grip := Vector3(0.1, -0.16, -0.32)
		_hip = Transform3D(Basis(), grip + Vector3(-0.03, 0.035, 0.03) * ins) * Transform3D(Basis.from_euler(Vector3(0.1, 0.16, -0.62) * ins), Vector3.ZERO) * Transform3D(Basis(), -grip) * _hip
	if cine_off != Vector3.ZERO:
		var chest := Vector3(0.0, -0.32, 0.12)
		_hip = Transform3D(Basis(), chest) * Transform3D(Basis.from_euler(cine_off), Vector3.ZERO) * Transform3D(Basis(), -chest) * _hip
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
	if _guns.has(weapon):
		t = t * (_guns[weapon] as Node3D).global_transform
	elif weapon == "ak":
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

## Show the gun you hold and no other.
func show_gun() -> void:
	var r := rig_of(weapon)
	_ak.visible = r == "ak"
	_pm.visible = r == "pm"
	for m in _ak_mesh:
		m.visible = weapon == "ak"
	_pm_gun.visible = weapon == "pm"
	for id in _guns:
		_guns[id].visible = id == weapon
	for id in _mags:
		_mags[id].visible = id == weapon
	_light.visible = weapon != "knife" and weapon != "bolt"
	if _lamp:
		_lamp.visible = weapon == "syringe"
		_lamp.light_energy = 0.16 if Game.is_night() else 0.55

## Put it where the hands are.
func _carry() -> void:
	if weapon == "bolt":             # gone from the hand once thrown
		_guns[weapon].visible = not _tossed or _slash > _slash_for * (1.0 - float(KNIFE["toss"]["hit"]))
	if (weapon == "knife" and not _cutting) or weapon == "bolt":      # (the arm has turned for it: _grip_turn)
		_guns[weapon].global_transform = _arms.global_transform * (_arms.get_bone_global_pose(_hands_right) * knife_at).orthonormalized() * Transform3D(grip(reverse_grip), Vector3.ZERO)
	elif weapon == "knife" or weapon == "syringe":
		_guns[weapon].global_transform = _arms.global_transform * (_arms.get_bone_global_pose(_hands_right) * knife_at).orthonormalized()
	elif _guns.has(weapon):
		if rig_of(weapon) == "ak":
			var body := _ak_sk.get_bone_global_pose(_ak_body)
			_guns[weapon].global_transform = _ak_sk.global_transform * body * _ak_bind
			if _mags.has(weapon):
				var mp := _ak_sk.get_bone_global_pose(_ak_mag)
				if not _reloading:          # it sits in the gun: learn where, the reload takes it from there
					_mag_rel = mp.affine_inverse() * body
				_mags[weapon].global_transform = _ak_sk.global_transform * mp * _mag_rel * _ak_bind
		else:
			_guns[weapon].global_transform = _pm_gun.global_transform

func _process(delta: float) -> void:
	_trail(delta)
	if rig_of(weapon) == "pm":
		_follow()
	_carry()
	# a sway to each side with each foot, and a dip with every step
	var step := _bob * PI / 1.75
	var side := sin(step) * _walk
	var dip := cos(step * 2.0) * _walk
	var free := Transform3D(Basis.from_euler(Vector3(lag.y + dip * 0.006, lag.x + side * 0.011, lag.x * 0.7 - side * 0.016)),
		Vector3(lag.x * -0.12 + side * 0.006, lag.y * 0.1 + dip * 0.005, 0))
	transform = free * _hip
	if _cutting and weapon == "knife":
		transform = Transform3D(Basis().scaled(Vector3.ONE * lerpf(1.0, Butcher.SIZE, _cut_w)), _hip.origin * (1.0 - _cut_w))
		_follow()
	if weapon == "syringe":
		transform = Transform3D(Basis.from_euler(Vector3(dip * 0.006, side * 0.011, -side * 0.016)), Vector3(side * 0.006, dip * 0.005, 0))
		_follow()
	if ads > 0.0 and _sights.has(weapon) and not Guns.of(weapon).get("zoom", false):
		# the eye goes behind the sights. What moves now is the whole picture,
		# turning about the eye, so that the sights stay in line
		var still := Transform3D(Basis(), Vector3(0, 0, -float(LOOK.get(weapon, {}).get("eye", EYE[rig_of(weapon)])))) * _sight_line().affine_inverse()
		var t := Time.get_ticks_msec() * 0.001
		var wave := Vector3(sin(t * 1.3) * 0.0006 + dip * 0.005, sin(t * 0.9) * 0.0006 + side * 0.008, lag.x * 0.35 - side * 0.02)
		wave.x += recoil * (0.006 if rig_of(weapon) == "ak" else 0.022) + lag.y * 0.45
		wave.y += lag.x * 0.45
		var kicked := Transform3D(Basis.from_euler(wave), Vector3(0, 0, recoil * 0.025))
		transform = transform.interpolate_with(kicked * still, smoothstep(0.0, 1.0, ads))
	# the end of the barrel
	_carry()
	if _tips.has(weapon):
		muzzle.global_position = (_guns[weapon] as Node3D).global_transform * (_tips[weapon] as Vector3)
	elif weapon == "ak" and _ak_bone >= 0:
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
	if reloading and Guns.of(weapon).get("shells", false):
		_play(_ak_anim, "Rig|AK_Idle", 1.0, 0.3)
	elif reloading:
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
	if reloading and Guns.of(weapon).get("shells", false):
		_play(_pm_anim, "Rig|MK_Idle", 1.0, 0.25)
	elif reloading:
		_play(_pm_anim, "Rig|MK_Reload" + ("Full" if empty else "Fast"), reload_length(empty) / time, 0.12)
	elif _pm_anim.current_animation == "Rig|MK_Shot" and _pm_anim.is_playing():
		pass
	elif moving > 0.6:
		_play(_pm_anim, "Rig|MK_walk", clampf(moving / 4.2, 0.6, 1.5), 0.2)
	else:
		_play(_pm_anim, "Rig|MK_Idle", 1.0, 0.25)
