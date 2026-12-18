class_name Fx
extends Node3D
## Everything you see when something is shot: muzzle flashes, tracers, smoke,
## dust, chips, sparks, blood and the marks left behind. The particle systems
## are made once and used again in turn.

static var now: Fx
const MARKS := 170
const SPEED := 260.0               # of a tracer, m/s: slow enough to see
var wet_blood: StandardMaterial3D      # the blood's own material: the opening film turns its glow up at night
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
const PRINTS := 80                 # the player's boot prints: the oldest goes when a new one comes
const PRINT_LIFE := 150.0          # seconds a print lasts (rain washes them out faster)
var _prints: Array[Decal] = []
var _print_age: Array[float] = []
var _print_power: Array[float] = []
var _print_turn := 0
var _print_tex: Array[Texture2D] = []   # left, right
var _print_t := 0.0

func _ready() -> void:
	now = self
	var puff := _soft()
	var smoke := _mat(puff)
	var blood_mist := _mat(puff)
	var wet := _mat(null)
	wet.roughness = 0.25
	wet.emission_enabled = true          # so that it shows at night
	wet.emission = Color(0.032, 0.001, 0.0)
	wet_blood = wet
	var stone := _mat(null)
	var spark := StandardMaterial3D.new()
	spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark.vertex_color_use_as_albedo = true
	spark.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark.albedo_color = Color(5, 2.6, 0.9)
	spark.albedo_texture = streak_tex()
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
	var shell := CylinderMesh.new()
	shell.top_radius = 0.0055
	shell.bottom_radius = 0.0065
	shell.height = 0.045
	shell.radial_segments = 8
	shell.rings = 1
	# broken bits: lumpy, faceted stones, long shards for wood, thin flakes for paint
	var rocks := [_rock(1), _rock(2, Vector3(1.0, 0.55, 0.8)), _rock(3, Vector3(0.9, 0.7, 1.0)), _rock(4, Vector3(1.0, 0.4, 0.6))]
	var shards := [_rock(5, Vector3(0.22, 1.0, 0.12)), _rock(6, Vector3(0.16, 1.0, 0.1)), _rock(7, Vector3(0.3, 1.0, 0.14))]
	var flakes := [_rock(8, Vector3(1.0, 0.12, 0.8)), _rock(9, Vector3(0.8, 0.1, 1.0))]
	var concrete := _bits("res://assets/tex/Concrete035_Color.jpg", Color(1.5, 1.5, 1.45))     # broken stone is paler than its weathered face
	var soil := _bits("res://assets/tex/Ground037_Color.jpg")
	var wood := _bits("res://assets/tex/Concrete035_Color.jpg", Color(1.7, 1.45, 1.05))       # fresh pale wood under the grime: a fine grain, tinted
	var paint := _bits("res://assets/tex/Rust009_Color.jpg")
	paint.metallic = 0.6
	paint.roughness = 0.5
	var fine := _mat(null)
	var C := func(r, g, b, a = 1.0) -> Color: return Color(r, g, b, a)
	var grey := _ramp([C.call(1.0, 0.98, 0.94), C.call(0.85, 0.83, 0.8), C.call(0.7, 0.68, 0.65), C.call(0.9, 0.78, 0.68)])
	var brown := _ramp([C.call(0.32, 0.25, 0.17), C.call(0.2, 0.15, 0.1), C.call(0.4, 0.33, 0.24)])
	var pale := _ramp([C.call(1.0, 0.97, 0.9), C.call(0.92, 0.86, 0.76), C.call(0.75, 0.66, 0.55)])
	var rust := _ramp([C.call(0.5, 0.3, 0.18), C.call(0.3, 0.38, 0.3), C.call(0.7, 0.66, 0.6)])
	#        name  count  life  speed  spread  gravity  size  mesh  material  colour  grows  copies  damping
	_make("dust", 16, 2.4, Vector2(0.4, 2.6), 28.0, -0.25, Vector2(0.16, 0.42), q, smoke, C.call(0.62, 0.6, 0.56, 0.48), 3.8, 7, 2.4)
	_make("puff", 8, 0.5, Vector2(2.5, 7.0), 16.0, 0.0, Vector2(0.08, 0.2), q, smoke, C.call(0.8, 0.78, 0.74, 0.8), 3.2, 7, 9.0)
	_make("earth", 12, 1.8, Vector2(0.6, 4.0), 26.0, -2.0, Vector2(0.14, 0.4), q, smoke, C.call(0.3, 0.24, 0.17, 0.55), 3.0, 7, 2.8)
	_make("sawdust", 9, 1.4, Vector2(0.4, 2.4), 32.0, -0.6, Vector2(0.08, 0.22), q, smoke, C.call(0.62, 0.52, 0.38, 0.4), 2.6, 5, 3.0)
	_make("chips", 12, 1.2, Vector2(1.5, 5.5), 42.0, -9.8, Vector2(0.012, 0.045), rocks, concrete, C.call(1, 1, 1), 0.0, 8, 0.4, false, grey)
	_make("grit", 30, 0.7, Vector2(3.0, 9.0), 30.0, -9.8, Vector2(0.004, 0.011), rocks, fine, C.call(0.55, 0.53, 0.5), 0.0, 8, 1.0, false, grey)
	_make("clods", 12, 1.1, Vector2(1.5, 5.0), 32.0, -9.8, Vector2(0.014, 0.05), rocks, soil, C.call(0.75, 0.7, 0.62), 0.0, 7, 0.3, false, brown)
	_make("dirt", 28, 0.8, Vector2(2.0, 6.5), 26.0, -9.8, Vector2(0.004, 0.011), rocks, fine, C.call(0.2, 0.15, 0.1), 0.0, 7, 1.0, false, brown)
	_make("splinters", 10, 1.2, Vector2(1.2, 5.0), 40.0, -9.8, Vector2(0.03, 0.08), shards, wood, C.call(1, 1, 1), 0.0, 5, 0.6, false, pale)
	_make("flakes", 9, 1.4, Vector2(1.0, 3.5), 45.0, -4.0, Vector2(0.008, 0.02), flakes, paint, C.call(1, 1, 1), 0.0, 6, 2.5, false, rust)
	_make("sparks", 22, 0.45, Vector2(3.0, 13.0), 55.0, -9.0, Vector2(0.4, 1.4), line, spark, C.call(1, 1, 1), 0.0, 6, 1.2, true)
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

## A spark streak: a bright head (the +Y end, the way it flies) and a thin tail that fades, soft at the sides.
static var _streak: Texture2D
static func streak_tex() -> Texture2D:
	if _streak == null:
		var img := Image.create_empty(16, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			var t := y / 63.0                                   # 0 = head, 1 = tail
			var along := smoothstep(0.0, 0.12, t) * pow(1.0 - t, 1.4)
			var wid := lerpf(1.0, 0.35, t)                      # thinner toward the tail
			for x in 16:
				var d := absf((x + 0.5) / 8.0 - 1.0) / wid
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) * clampf(along * 1.6, 0.0, 1.0) * (1.0 if t > 0.0 else 0.0)))
		img.generate_mipmaps()
		_streak = ImageTexture.create_from_image(img)
	return _streak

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

## A broken bit of stone (or, stretched, a splinter or a flake): a lumpy faceted ball.
static func _rock(seed_: int, stretch := Vector3(1.0, 0.75, 0.9)) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 7
	sm.rings = 4
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 1.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)               # flat: sharp broken faces
	for i in idx:
		var p := v[i]
		var k := 1.0 + n.get_noise_3dv(p * 2.0) * 0.7
		k = maxf(k, 0.45)
		st.set_uv(Vector2(p.x, p.z) + Vector2(0.5, 0.5))
		st.add_vertex(p * k * stretch)
	st.generate_normals()
	return st.commit()

## The look of bits of something: its real texture, mapped on each bit by itself.
func _bits(tex: String, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Game.tex(tex)
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = true
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.6
	m.roughness = 0.95
	return m

func _ramp(cols: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = PackedColorArray(cols)
	var offs := PackedFloat32Array()
	for i in cols.size():
		offs.append(float(i) / maxf(1.0, cols.size() - 1))
	g.offsets = offs
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

func _make(name: String, n: int, life: float, speed: Vector2, spread: float, grav: float, size: Vector2, mesh: Variant, mat: Material, col: Color, grow: float, copies: int, damp := 0.0, along := false, tints: Texture2D = null) -> void:
	var meshes: Array = mesh if mesh is Array else [mesh]
	var solid: bool = meshes[0] is ArrayMesh or meshes[0] is SphereMesh or meshes[0] is CylinderMesh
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
	if tints:
		m.color_initial_ramp = tints          # every bit a little different
	if not along:
		m.angle_min = -180.0
		m.angle_max = 180.0
		m.particle_flag_rotate_y = solid
		m.angular_velocity_min = -400.0 if m.particle_flag_rotate_y else -30.0
		m.angular_velocity_max = 400.0 if m.particle_flag_rotate_y else 30.0
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	m.color_ramp = gt
	if grow > 0.0 or along or solid:
		var c := Curve.new()
		c.max_value = 4.0
		if solid:                         # solid bits can't fade: they shrink away at the end
			c.add_point(Vector2(0, 1.0))
			c.add_point(Vector2(0.75, 1.0))
			c.add_point(Vector2(1, 0.0))
		elif grow > 1.0:                  # a cloud swells fast, then slowly
			c.add_point(Vector2(0, 1.0))
			c.add_point(Vector2(0.25, 1.0 + (grow - 1.0) * 0.6))
			c.add_point(Vector2(1, grow))
		else:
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
		p.draw_pass_1 = meshes[i % meshes.size()]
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

# ------------------------------------------------------------ boot prints
## A boot print, toe along `dir`, on the ground at `at`. strength 0...1; kind as ground.kind():
## earth leaves dark brown mud, wet asphalt only a darker, wetter print.
func footprint(at: Vector3, normal: Vector3, dir: Vector3, right: bool, strength: float, kind: String) -> void:
	if _print_tex.is_empty():
		_print_tex = _boot_prints()
	var d: Decal
	var i := _prints.size()
	if i < PRINTS:
		d = Decal.new()
		d.cull_mask = 1               # the ground, not people or what you hold
		d.distance_fade_enabled = true
		d.distance_fade_begin = 22.0
		d.distance_fade_length = 8.0
		d.upper_fade = 0.3
		d.lower_fade = 0.3
		d.normal_fade = 0.5           # not up the grass blades and walls
		add_child(d)
		_prints.append(d)
		_print_age.append(0.0)
		_print_power.append(0.0)
	else:
		i = _print_turn
		_print_turn = (_print_turn + 1) % PRINTS
		d = _prints[i]
	d.texture_albedo = _print_tex[1 if right else 0]
	d.size = Vector3(0.13, 0.24, 0.32)
	var n := normal.normalized()
	var fwd := (dir - n * dir.dot(n)).normalized()
	d.global_transform = Transform3D(Basis.looking_at(fwd, n) * Basis(Vector3.UP, randf_range(-0.07, 0.07)), at + n * 0.02)
	var tint := Color(0.16, 0.15, 0.14) if kind in ["road", "pave"] else Color(1.0, 1.0, 1.0)
	tint.a = clampf(strength, 0.0, 1.0)
	d.modulate = tint
	d.visible = true
	_print_age[i] = 0.0
	_print_power[i] = tint.a

## The prints fade: slowly, and faster in the rain.
func _process(delta: float) -> void:
	if _prints.is_empty():
		return
	_print_t += delta
	if _print_t < 0.5:
		return
	var step := _print_t * (1.0 + 2.0 * Game.rain)
	_print_t = 0.0
	for i in _prints.size():
		var d := _prints[i]
		if not d.visible:
			continue
		_print_age[i] += step
		var k := 1.0 - smoothstep(PRINT_LIFE * 0.45, PRINT_LIFE, _print_age[i])
		if k <= 0.0:
			d.visible = false
		else:
			d.modulate.a = _print_power[i] * k

## The worn sole of an army boot (assets/tex/bootprint.png, the right foot; the left is it mirrored).
func _boot_prints() -> Array[Texture2D]:
	var path := "res://assets/tex/bootprint.png"
	var img: Image
	if ResourceLoader.exists(path):
		img = (load(path) as Texture2D).get_image()
	else:
		img = Image.load_from_file(ProjectSettings.globalize_path(path))     # not imported yet
	if img == null or img.is_empty():
		img = Image.create_empty(32, 80, false, Image.FORMAT_RGBA8)
		for y in 80:
			for x in 32:
				var e := Vector2((x - 15.5) / 15.0, (y - 39.5) / 39.0).length()
				img.set_pixel(x, y, Color(0.1, 0.08, 0.06, smoothstep(1.0, 0.8, e) * 0.8))
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var l := img.duplicate() as Image
	l.flip_x()
	img.generate_mipmaps()
	l.generate_mipmaps()
	return [ImageTexture.create_from_image(l), ImageTexture.create_from_image(img)]

## How many prints are on the ground now (for the self-test).
func prints_shown() -> int:
	return _prints.filter(func(d: Decal) -> bool: return d.visible).size()

# ------------------------------------------------------------ what others call
## A bullet hits the world. what: "soil", "concrete", "wood" or "metal".
func impact(what: String, at: Vector3, normal: Vector3) -> void:
	var out := at + normal * 0.03
	var up := normal + Vector3.UP * 0.25
	match what:
		"soil":
			burst("earth", out, normal + Vector3.UP * 0.6)
			burst("clods", out, normal + Vector3.UP * 0.4)
			burst("dirt", out, normal + Vector3.UP * 0.5)
			mark("crater", at, normal, randf_range(0.2, 0.3))
		"wood":
			burst("puff", out, normal)
			burst("sawdust", out, normal)
			burst("splinters", out, up)
			mark("hole", at, normal, randf_range(0.09, 0.13))
		"metal":
			burst("sparks", out, normal)
			burst("flakes", out, normal)
			burst("puff", out, normal)
			_flash(out, 0.6)
			mark("dent", at, normal, randf_range(0.10, 0.14))
		_:
			burst("puff", out, normal)
			burst("dust", out, normal)
			burst("chips", out, up)
			burst("grit", out, normal)
			if randf() < 0.3:
				burst("sparks", out, normal)
				_flash(out, 0.35)
			mark("hole", at, normal, randf_range(0.14, 0.22))

## A spark's light on the wall for a moment.
func _flash(at: Vector3, power: float) -> void:
	muzzle_light(at, power / 4.5, 2.5)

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
func muzzle_light(pos: Vector3, strength := 1.0, reach := 8.0) -> void:
	var l := _lights[0]
	_lights.remove_at(0)
	_lights.append(l)
	if l.has_meta("tw") and (l.get_meta("tw") as Tween).is_valid():
		(l.get_meta("tw") as Tween).kill()
	l.global_position = pos
	l.omni_range = reach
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

## Short, local wisps. Use one emitter per nearby person and one on the radio desk.
static func wisps(smoke: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 11 if smoke else 6
	p.lifetime = 2.4 if smoke else 0.88
	p.one_shot = not smoke
	p.emitting = smoke
	p.local_coords = false
	p.visibility_range_end = 12.0
	p.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 3, 4))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP if smoke else Vector3.FORWARD
	pm.gravity = Vector3(0.055, 0.13, 0.025)
	pm.initial_velocity_min = 0.09 if smoke else 0.34
	pm.initial_velocity_max = 0.18 if smoke else 0.57
	pm.spread = 12.0
	var ramp := GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	pm.color_ramp = ramp
	p.process_material = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = Anomaly._puff_tex()
	mat.albedo_color = Color(0.85, 0.86, 0.88, 0.19)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.21) if smoke else Vector2(0.21, 0.14)
	quad.material = mat
	p.draw_pass_1 = quad
	return p
