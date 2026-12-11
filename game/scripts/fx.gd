class_name Fx
extends Node3D
## Everything you see when something is shot: muzzle flashes, tracers, smoke,
## dust, chips, sparks, blood and the marks left behind. The particle systems
## are made once and used again in turn.

static var now: Fx
const MARKS := 170
const SPEED := 260.0               # of a tracer, m/s: slow enough to see
var _pools := {}
var _turn := {}
var _marks: Array[Decal] = []
var _mark_turn := 0
const STAINS := 300
const BLOOD := {"splat": 4, "spray": 4, "drip": 4, "pool": 2, "drops": 3}
var _stains: Array[Decal] = []
var _stain_turn := 0
var _blood := {}                  # kind -> [[colour, normal, orm], ...]
var _tex := {}
var _tracers: Array[MeshInstance3D] = []
var _tracer_mat: StandardMaterial3D
var _lights: Array[OmniLight3D] = []

func _ready() -> void:
	now = self
	var puff := _soft()
	var smoke := _mat(puff)
	var blood_mist := _mat(puff)
	var wet := _mat(null)
	wet.roughness = 0.25
	wet.emission_enabled = true          # so that it shows at night
	wet.emission = Color(0.032, 0.001, 0.0)
	var stone := _mat(null)
	var spark := StandardMaterial3D.new()
	spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark.vertex_color_use_as_albedo = true
	spark.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark.albedo_color = Color(5, 2.6, 0.9)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.72, 0.52, 0.22)
	brass.metallic = 0.8
	brass.roughness = 0.35
	var q := QuadMesh.new()
	var line := QuadMesh.new()
	line.size = Vector2(0.012, 0.16)
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.0
	drop.radial_segments = 6
	drop.rings = 3
	var chip := BoxMesh.new()
	chip.size = Vector3(1, 0.6, 0.8)
	var shell := CylinderMesh.new()
	shell.top_radius = 0.0055
	shell.bottom_radius = 0.0065
	shell.height = 0.045
	shell.radial_segments = 8
	shell.rings = 1
	var C := func(r, g, b, a = 1.0) -> Color: return Color(r, g, b, a)
	#        name  count  life  speed  spread  gravity  size  mesh  material  colour  grows  copies  damping
	_make("dust", 9, 1.1, Vector2(0.5, 3.0), 32.0, -0.4, Vector2(0.14, 0.4), q, smoke, C.call(0.52, 0.50, 0.46, 0.5), 2.6, 7, 4.0)
	_make("earth", 10, 1.0, Vector2(0.8, 4.0), 24.0, -2.5, Vector2(0.14, 0.4), q, smoke, C.call(0.26, 0.21, 0.15, 0.6), 2.4, 7, 3.0)
	_make("chips", 12, 0.9, Vector2(1.5, 5.5), 45.0, -9.8, Vector2(0.008, 0.028), chip, stone, C.call(0.45, 0.43, 0.40), 0.0, 7)
	_make("clods", 12, 0.9, Vector2(1.5, 5.0), 35.0, -9.8, Vector2(0.01, 0.035), chip, stone, C.call(0.15, 0.11, 0.07), 0.0, 7)
	_make("splinters", 12, 0.9, Vector2(1.2, 5.0), 40.0, -9.8, Vector2(0.008, 0.03), chip, stone, C.call(0.42, 0.31, 0.19), 0.0, 5)
	_make("sparks", 14, 0.35, Vector2(3.0, 11.0), 55.0, -8.0, Vector2(0.5, 1.2), line, spark, C.call(1, 1, 1), 0.0, 6, 2.0, true)
	_make("gore", 22, 0.75, Vector2(1.2, 5.5), 40.0, -9.8, Vector2(0.012, 0.05), drop, wet, C.call(0.17, 0.005, 0.004), 0.0, 8, 0.5)
	_make("squirt", 16, 0.7, Vector2(0.3, 1.7), 38.0, -9.8, Vector2(0.005, 0.02), drop, wet, C.call(0.17, 0.005, 0.004), 0.0, 8, 0.5)
	_make("drop", 3, 0.7, Vector2(0.02, 0.2), 30.0, -9.8, Vector2(0.006, 0.013), drop, wet, C.call(0.12, 0.004, 0.004), 0.0, 6)
	_make("mist", 7, 0.45, Vector2(0.4, 2.2), 45.0, -1.0, Vector2(0.16, 0.36), q, blood_mist, C.call(0.16, 0.006, 0.005, 0.6), 2.0, 8, 3.0)
	_make("muzzle", 5, 0.8, Vector2(1.0, 4.0), 14.0, 0.5, Vector2(0.05, 0.14), q, smoke, C.call(0.6, 0.6, 0.6, 0.16), 4.0, 8, 5.0)
	_make("shell", 1, 0.8, Vector2(2.4, 3.4), 10.0, -9.8, Vector2(0.6, 0.7), shell, brass, C.call(1, 1, 1), 0.0, 12)
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_mat.disable_fog = true
	_tracer_mat.albedo_color = Color(6.0, 2.9, 0.9)
	for i in 16:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.012, 0.012, 1.0)
		m.mesh = b
		m.material_override = _tracer_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_tracers.append(m)
	for i in 6:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.48)
		l.omni_range = 8.0
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		_lights.append(l)
	for k in BLOOD:
		_blood[k] = []
		for i in BLOOD[k]:
			var f := "res://assets/blood/%s_%d" % [k, i + 1]
			_blood[k].append([load(f + ".png"), load(f + "_n.png"), load(f + "_orm.png")])
	for k in ["hole", "dent", "crater"]:
		var l := []
		for i in 2:
			l.append(_paint(k, i))
		_tex[k] = l

## A soft, ragged round cloud.
func _soft() -> Texture2D:
	var n := FastNoiseLite.new()
	n.frequency = 0.035
	n.fractal_octaves = 4
	var img := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var r := Vector2(x - 63.5, y - 63.5).length() / 63.5
			var v := 0.5 + 0.5 * n.get_noise_2d(x, y)
			img.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.1, r + (v - 0.5) * 0.7) * (0.45 + v * 0.6)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.1
	if tex:
		m.albedo_texture = tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 0.15
	return m

func _make(name: String, n: int, life: float, speed: Vector2, spread: float, grav: float, size: Vector2, mesh: Mesh, mat: Material, col: Color, grow: float, copies: int, damp := 0.0, along := false) -> void:
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = spread
	m.initial_velocity_min = speed.x
	m.initial_velocity_max = speed.y
	m.gravity = Vector3(0, grav, 0)
	m.scale_min = size.x
	m.scale_max = size.y
	m.damping_min = damp
	m.damping_max = damp
	m.lifetime_randomness = 0.4
	m.color = col
	if not along:
		m.angle_min = -180.0
		m.angle_max = 180.0
		m.particle_flag_rotate_y = mesh is BoxMesh or mesh is CylinderMesh
		m.angular_velocity_min = -400.0 if m.particle_flag_rotate_y else -30.0
		m.angular_velocity_max = 400.0 if m.particle_flag_rotate_y else 30.0
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	m.color_ramp = gt
	if grow > 0.0 or along:
		var c := Curve.new()
		c.max_value = 4.0
		c.add_point(Vector2(0, 1.0))
		c.add_point(Vector2(1, grow if grow > 0.0 else 0.05))
		var ct := CurveTexture.new()
		ct.curve = c
		m.scale_curve = ct
	var list := []
	for i in copies:
		var p := GPUParticles3D.new()
		p.amount = n
		p.lifetime = life
		p.one_shot = true
		p.explosiveness = 1.0
		p.emitting = false
		p.process_material = m
		p.draw_pass_1 = mesh
		p.material_override = mat
		if along:
			p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
		add_child(p)
		list.append(p)
	_pools[name] = list
	_turn[name] = 0

## Let one go at a place, flying the way `dir` points.
func burst(name: String, at: Vector3, dir: Vector3) -> void:
	var l: Array = _pools[name]
	var p: GPUParticles3D = l[_turn[name]]
	_turn[name] = (_turn[name] + 1) % l.size()
	p.global_transform = Transform3D(_up_to(dir), at)
	p.restart()

static func _up_to(n: Vector3) -> Basis:
	n = n.normalized()
	if n.dot(Vector3.UP) < -0.999:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, n))

# ------------------------------------------------------------ marks
func _paint(kind: String, seed_: int) -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_ + 3
	n.frequency = 0.05
	n.fractal_octaves = 3
	var N := 128
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var p := Vector2(x + 0.5, y + 0.5) / N * 2.0 - Vector2.ONE
			var v := n.get_noise_2d(x, y)
			var fine := n.get_noise_2d(x * 3.0 + 400.0, y * 3.0)
			var c := Color(0, 0, 0, 0)
			var ang := sin(p.angle() * 5.0 + seed_ * 2.0) * 0.05 + sin(p.angle() * 11.0 + seed_) * 0.03
			var r := p.length() + v * 0.22 + ang
			var hole := smoothstep(0.24, 0.17, r)
			var rim := smoothstep({"hole": 0.72, "dent": 0.42, "crater": 0.85}[kind], 0.3, r)
			var rc: Color = {"hole": Color(0.46, 0.44, 0.41), "dent": Color(0.6, 0.58, 0.54), "crater": Color(0.09, 0.07, 0.05)}[kind]
			rc = rc.lightened(clampf(fine * 0.5, 0.0, 0.3)).darkened(clampf(-fine * 0.6, 0.0, 0.4))
			c = rc.lerp(Color(0.012, 0.011, 0.01), hole)
			c.a = maxf(hole, rim * 0.85)
			# soot round it
			var soot := smoothstep(1.0, 0.3, p.length()) * 0.28
			if soot > c.a:
				c = Color(0.02, 0.02, 0.02, soot)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func mark(kind: String, at: Vector3, normal: Vector3, size: float, depth := 0.25) -> void:
	var d: Decal
	if _marks.size() < MARKS:
		d = Decal.new()
		d.cull_mask = 1               # not on people, or on what you hold
		d.distance_fade_enabled = true
		d.distance_fade_begin = 38.0
		d.distance_fade_length = 10.0
		d.upper_fade = 0.1
		d.lower_fade = 0.1
		d.normal_fade = 0.25
		add_child(d)
		_marks.append(d)
	else:
		d = _marks[_mark_turn]
		_mark_turn = (_mark_turn + 1) % MARKS
	d.texture_albedo = _tex[kind][randi() % _tex[kind].size()]
	d.size = Vector3(size, depth, size)
	d.global_transform = Transform3D(_up_to(normal) * Basis(Vector3.UP, randf() * TAU), at)

# ------------------------------------------------------------ what others call
## A bullet hits the world. what: "soil", "concrete", "wood" or "metal".
func impact(what: String, at: Vector3, normal: Vector3) -> void:
	var out := at + normal * 0.03
	match what:
		"soil":
			burst("earth", out, normal + Vector3.UP * 0.6)
			burst("clods", out, normal + Vector3.UP * 0.4)
			mark("crater", at, normal, randf_range(0.2, 0.3))
		"wood":
			burst("dust", out, normal)
			burst("splinters", out, normal)
			mark("hole", at, normal, randf_range(0.09, 0.13))
		"metal":
			burst("sparks", out, normal)
			burst("dust", out, normal)
			mark("dent", at, normal, randf_range(0.10, 0.14))
		_:
			burst("dust", out, normal)
			burst("chips", out, normal)
			if randf() < 0.45:
				burst("sparks", out, normal)
			mark("hole", at, normal, randf_range(0.14, 0.22))

## A bullet (or a claw) hits flesh. `dir` is the way it was going.
func blood(at: Vector3, dir: Vector3, hard := false) -> void:
	burst("mist", at, -dir + Vector3.UP * 0.4)
	burst("gore", at, -dir * 0.4 + Vector3.UP * 0.5)
	if hard:
		burst("gore", at, dir + Vector3.UP * 0.25)
	# it ends up on whatever is behind, and all over the ground
	var sp := get_world_3d().direct_space_state
	dir = dir.normalized()
	for n in (13 if hard else 8):
		var way := dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.32
		if n > 0:
			way += Vector3.DOWN * randf_range(0.15, 1.6)
		way = way.normalized() * 5.5
		var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + way, Game.LAYER_WORLD))
		if hit:
			var d := at.distance_to(hit.position)
			var k := randf_range(1.15, 1.9) * (1.3 if hard else 1.0)
			get_tree().create_timer(d / 9.0, false).timeout.connect(_land.bind(hit.position, hit.normal, way.normalized(), k))

## Blood comes down on something.
func _land(at: Vector3, n: Vector3, way: Vector3, k: float) -> void:
	if n.y < 0.55 and n.y > -0.55:
		if randf() < 0.6:
			stain("drip", at, n, Vector2(0.9, 1.15) * k, Vector3.DOWN, 0.27)
		else:
			stain("splat", at, n, Vector2(0.9, 0.9) * k, Vector3.DOWN)
	elif absf(way.y) < 0.75 and randf() < 0.6:
		stain("spray", at, n, Vector2(0.75, 1.3) * k, way, 0.3)
	else:
		stain("splat" if randf() < 0.65 else "drops", at, n, Vector2(0.8, 0.8) * k, way)

## One stain, w by l metres. `flow` is which way it runs along the surface, and
## `from` how far down it its middle is. Where there is blood already, it spreads.
func stain(kind: String, at: Vector3, normal: Vector3, size: Vector2, flow: Vector3, from := 0.0) -> Decal:
	var ground := normal.y > 0.55
	for o in _stains:
		if o.global_position.distance_squared_to(at) < 0.05 and o.global_basis.y.dot(normal) > 0.7 and o.get_meta("grown", 0) < 4:
			o.set_meta("grown", o.get_meta("grown", 0) + 1)
			create_tween().tween_property(o, "size", o.size * Vector3(1.14, 1.0, 1.14), 0.25)
			return o
	var z := flow.slide(normal)
	z = z.normalized() if z.length() > 0.05 else normal.cross(Vector3.RIGHT if absf(normal.x) < 0.8 else Vector3.BACK).normalized()
	if kind != "drip":
		z = z.rotated(normal, randf_range(-0.25, 0.25) if kind == "spray" else randf() * TAU)
	var d: Decal
	if _stains.size() < STAINS:
		d = Decal.new()
		d.cull_mask = 1               # not on people, or on what you hold
		d.distance_fade_enabled = true
		d.distance_fade_begin = 50.0
		d.distance_fade_length = 12.0
		d.upper_fade = 0.3
		d.lower_fade = 0.3
		add_child(d)
		_stains.append(d)
	else:
		d = _stains[_stain_turn]
		_stain_turn = (_stain_turn + 1) % STAINS
	if d.has_meta("tw") and (d.get_meta("tw") as Tween).is_valid():
		(d.get_meta("tw") as Tween).kill()
	d.set_meta("grown", 0)
	var t: Array = _blood[kind].pick_random()
	d.texture_albedo = t[0]
	d.texture_normal = t[1]
	d.texture_orm = t[2]
	d.normal_fade = 0.0 if ground else 0.3          # the grass gets it too
	d.size = Vector3(size.x, 0.7 if ground else 0.4, size.y)
	d.modulate = Color(0.76, 0.52, 0.46)
	d.global_transform = Transform3D(Basis(normal.cross(z), normal, z), at + z * size.y * from)
	# it dries
	var tw := create_tween()
	d.set_meta("tw", tw)
	tw.tween_property(d, "modulate", Color(0.46, 0.33, 0.29), 60.0).set_delay(15.0)
	return d

func _down(at: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * 2.5, Game.LAYER_WORLD))

## Drops under something that bleeds as it goes.
func drip(at: Vector3) -> void:
	var hit := _down(at)
	if hit:
		stain("drops", hit.position, hit.normal, Vector2.ONE * randf_range(0.45, 0.75), Vector3.FORWARD)

## What spreads under a dead one, with more thrown about it.
func pool(at: Vector3, size: float) -> void:
	for i in 5:
		var h := _down(at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * size * randf_range(0.4, 0.9))
		if h:
			stain("splat", h.position, h.normal, Vector2.ONE * size * randf_range(0.35, 0.65), Vector3.FORWARD)
	await get_tree().create_timer(0.8, false).timeout
	var hit := _down(at)
	if hit:
		var d := stain("pool", hit.position, hit.normal, Vector2.ONE * size * 0.35, Vector3.FORWARD)
		d.set_meta("grown", 4)
		create_tween().tween_property(d, "size", Vector3(size * 1.5, 0.7, size * 1.5), 5.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

## A streak of light from the barrel to where the bullet ends.
func tracer(from: Vector3, to: Vector3, bright := 1.0) -> void:
	var way := to - from
	var d := way.length()
	if d < 3.0:
		return
	var m := _tracers[0]
	_tracers.remove_at(0)
	_tracers.append(m)
	if m.has_meta("tw") and (m.get_meta("tw") as Tween).is_valid():
		(m.get_meta("tw") as Tween).kill()
	var dir := way / d
	var basis_ := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	var len := minf(7.0, d * 0.6)
	var put := func(s: float) -> void:
		var a := clampf(s - len, 0.0, d)
		var b := clampf(s, 0.0, d)
		m.global_transform = Transform3D(basis_.scaled_local(Vector3(bright, bright, maxf(0.05, b - a))), from + dir * (a + b) * 0.5)
	put.call(minf(2.0, d))
	m.visible = true
	var tw := create_tween()
	m.set_meta("tw", tw)
	tw.tween_method(put, minf(2.0, d), d + len, (d + len) / SPEED)
	tw.tween_callback(func() -> void: m.visible = false)

## A short warm burst of light at a muzzle: for shots by anyone, so the dark shows what is there.
func muzzle_light(pos: Vector3, strength := 1.0) -> void:
	var l := _lights[0]
	_lights.remove_at(0)
	_lights.append(l)
	if l.has_meta("tw") and (l.get_meta("tw") as Tween).is_valid():
		(l.get_meta("tw") as Tween).kill()
	l.global_position = pos
	l.light_energy = 4.5 * strength
	l.visible = true
	var tw := create_tween()
	l.set_meta("tw", tw)
	tw.tween_property(l, "light_energy", 0.0, 0.05)
	tw.tween_callback(func() -> void: l.visible = false)

## A flash to fix on the end of a barrel (which points along -Z).
static func make_flash(size := 1.0) -> Node3D:
	var n := Node3D.new()
	for i in 3:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.34, 0.34) if i == 0 else Vector2(0.5, 0.2)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/flash.gdshader")
		m.set_shader_parameter("side", 0.0 if i == 0 else 1.0)
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i > 0:
			mi.position.z = -0.25
			mi.basis = Basis(Vector3(0, 0, -1), PI * 0.5 * i) * Basis(Vector3.UP, PI * 0.5)
		n.add_child(mi)
	n.scale = Vector3.ONE * size
	n.visible = false
	return n

static func fire_flash(n: Node3D, size := 1.0) -> void:
	n.visible = true
	n.scale = Vector3.ONE * size * randf_range(0.75, 1.2)
	n.rotation.z = randf() * TAU
	for mi in n.get_children():
		mi.material_override.set_shader_parameter("seed", randf() * 10.0)
	n.get_tree().create_timer(0.045, false).timeout.connect(func() -> void:
		if is_instance_valid(n):
			n.visible = false)
