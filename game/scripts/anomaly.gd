class_name Anomaly
extends Area3D
## One anomaly: a patch of ground that hurts what steps on it. Kinds: burner, vortex,
## electro, acid (docs/campaign.md). The player, mutants, stalkers and bolts all set it off.

signal triggered(by: Node)

const RADIUS := {"burner": 1.6, "vortex": 4.0, "electro": 2.5, "acid": 3.0}
const DAMAGE := {"burner": 35.0, "vortex": 60.0, "electro": 30.0, "acid": 12.0}
const REARM := {"burner": 3.0, "vortex": 5.0, "electro": 2.5, "acid": 0.0}
const LASTS := {"burner": 1.2, "electro": 0.3}        # how long it burns or flashes
const NAMES := {"burner": "a burner", "vortex": "a vortex", "electro": "an electric anomaly", "acid": "an acid pool"}
const DISABLED_FOR := 8.0        # s a bolt switches it off for
const PULL := 3.0                # m/s, vortex
const SNAP := 0.8                # m from the centre where the vortex snaps shut

var kind := "burner"
var label := ""
var r := 1.6
static var ground: Ground          # set by anomalies.gd: pools follow the terrain
var near := true                 # drawn and simulated (anomalies.gd turns far ones off)
var fired := 0                   # how many times it has gone off
var _cd := 0.0
var _fire := 0.0
var _hit: Array = []
var _tick := 0.0
var _cough := 0.0
var _hum := 0.0
var _idle := 2.0
var _crackle := 0.5               # (electro) to the next small crackle of lightning
var _arc_t := 0.0                 # how long it shows
var _jet: GPUParticles3D
var _burst: GPUParticles3D
var _sparks: GPUParticles3D
var _light: OmniLight3D
var _arcs: MeshInstance3D
var _quiet: Array[GPUParticles3D] = []     # the ones that run all the time
var _flash_t := 0.0
var _off_t := 0.0                # >0: a bolt has set it off and it sleeps
var _splash: GPUParticles3D

static var _soft: Texture2D
static var _haze: Shader

static func make(k: String, at: Vector3, lab := "") -> Anomaly:
	var a := Anomaly.new()
	a.kind = k
	a.r = RADIUS[k]
	a.label = lab
	a.position = at
	return a

func _ready() -> void:
	add_to_group("anomaly")
	collision_layer = 0
	collision_mask = Game.LAYER_PLAYER | Game.LAYER_NPC | Game.LAYER_MONSTER 
	monitorable = false
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = 2.2                  # one storey: whoever is on the floor above or below is not in it
	cs.shape = sh
	cs.position.y = 1.0
	add_child(cs)
	match kind:
		"burner": _build_burner()
		"vortex": _build_vortex()
		"electro": _build_electro()
		"acid": _build_acid()

## Far from everyone: nothing to draw.
func set_near(on: bool) -> void:
	if on == near:
		return
	near = on
	visible = on
	for p in _quiet:
		p.emitting = on

# ------------------------------------------------------------ what it does
func _physics_process(delta: float) -> void:
	_cd = maxf(0.0, _cd - delta)
	var inside := _inside()
	if _off_t > 0.0:
		_off_t -= delta
		inside = []                  # asleep: nothing is hurt
		if _off_t <= 0.0:
			_wake()
	match kind:
		"burner", "electro": _flare(delta, inside)
		"vortex": _drag(delta, inside)
		"acid": _soak(delta, inside)

## Everything that stands in it and can feel it.
func _inside() -> Array:
	var out := []
	for b in get_overlapping_bodies():
		if not is_instance_valid(b):
			continue
		if b is Bolt:
			continue                 # bolts go through poke()
		if ("dead" in b and b.dead) or ("alive" in b and not b.alive):
			continue
		out.append(b)
	return out

func _flare(delta: float, inside: Array) -> void:
	if _fire > 0.0:
		_fire -= delta
		for b in inside:
			if not _hit.has(b):
				_hurt(b, DAMAGE[kind])
		if _fire <= 0.0:
			_off()
	elif _cd <= 0.0 and not inside.is_empty():
		_fire = LASTS[kind]
		_cd = _fire + REARM[kind]
		_hit.clear()
		fired += 1
		triggered.emit(inside[0])
		_on()
		for b in inside:
			_hurt(b, DAMAGE[kind])

func _drag(delta: float, inside: Array) -> void:
	if _cd > 0.0 or inside.is_empty():
		return
	_hum -= delta
	if _hum <= 0.0:
		_hum = 2.5
		Sfx.at("anom_vortex", global_position, -4.0, 14.0)
	for b in inside:
		var to: Vector3 = global_position - b.global_position
		to.y = 0.0
		var d := to.length()
		if d < SNAP:
			_snap(inside)
			return
		var pull := to / d
		if b == Game.player:
			b.pull(pull * PULL)
		elif b is Bolt:
			b.linear_velocity += pull * 6.0 * delta
		else:
			b.global_position += pull * PULL * delta

func _snap(inside: Array) -> void:
	_cd = REARM["vortex"]
	fired += 1
	_hit.clear()
	triggered.emit(inside[0])
	Sfx.at("anom_snap", global_position, 2.0, 18.0)
	_burst.restart()
	_burst.emitting = true
	for b in inside:
		_hurt(b, DAMAGE["vortex"])

func _soak(delta: float, inside: Array) -> void:
	_tick -= delta
	_cough = maxf(0.0, _cough - delta)
	if inside.is_empty() or _tick > 0.0:
		return
	_tick = 0.25
	var amount: float = DAMAGE["acid"] * 0.25
	for b in inside:
		if b is Bolt:
			continue
		if b == Game.player:
			b.hurt(amount, NAMES[kind], Vector3.INF, true)
			if _cough <= 0.0:
				_cough = 1.8
				Sfx.play("hurt", -9.0)
		elif b.is_in_group("monster"):
			b.hit(amount, self)
		elif b.is_in_group("npc"):
			b.hurt(amount, NAMES[kind])
	if fired == 0:
		fired = 1
		triggered.emit(inside[0])

func _hurt(b: Node3D, amount: float) -> void:
	_hit.append(b)
	var away: Vector3 = b.global_position - global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else Vector3(cos(randf() * TAU), 0, sin(randf() * TAU))
	var throw := kind == "vortex"
	if b is Bolt:
		b.linear_velocity = away * 3.0 + Vector3(0, 5.0 if throw else 2.5, 0)
	elif b == Game.player:
		b.hurt(amount, NAMES[kind], global_position)
		if throw:
			b.push(away * 7.0 + Vector3(0, 6.0, 0))
	elif b.is_in_group("monster"):
		b.hit(amount, self, b.global_position + Vector3(0, 1.0, 0), away)
		if throw:
			b.global_position += away * 1.5
	elif b.is_in_group("npc"):
		b.hurt(amount, NAMES[kind])

## A thrown bolt sets it off once, then it sleeps for DISABLED_FOR seconds.
## Returns false if it was asleep already (the bolt flies on).
func poke(by: Node3D) -> bool:
	if _off_t > 0.0 or _fire > 0.0:
		return false
	_off_t = DISABLED_FOR
	_cd = maxf(_cd, DISABLED_FOR)
	fired += 1
	triggered.emit(by)
	match kind:
		"burner", "electro":
			_fire = LASTS[kind]
			_on()
		"vortex":
			Sfx.at("anom_snap", global_position, 2.0, 18.0)
			_burst.restart()
			_burst.emitting = true
			_hurt(by, 0.0)           # the bolt is thrown out again
		"acid":
			Sfx.at("flare_hiss", global_position, -6.0, 10.0)
			_splash.restart()
			_splash.emitting = true
	for p in _quiet:
		p.emitting = false
	return true

func _wake() -> void:
	_off_t = 0.0
	for p in _quiet:
		p.emitting = near

# ------------------------------------------------------------ looks
func _process(delta: float) -> void:
	if not near:
		return
	if _flash_t > 0.0:
		_flash_t -= delta
		if _light and kind == "burner":
			_light.light_energy = 5.0 * randf_range(0.7, 1.2)
		elif _light and kind == "electro":
			_light.light_energy = 9.0 * clampf(_flash_t / 0.3, 0.0, 1.0) * randf_range(0.6, 1.0)
			if _arcs and int(_flash_t * 40.0) != int((_flash_t + delta) * 40.0):
				_draw_arcs()
		if _flash_t <= 0.0 and _light:
			_light.visible = false
	if kind == "electro" and _fire <= 0.0 and _off_t <= 0.0:
		_crackle -= delta
		if _crackle <= 0.0:           # small lightning along the ground, all the time
			_crackle = randf_range(0.1, 0.45)
			_arc_t = randf_range(0.08, 0.16)
			_draw_arcs(false)
			_arcs.visible = true
			_light.visible = true
			_light.light_energy = randf_range(0.8, 1.6)
		if _arc_t > 0.0:
			_arc_t -= delta
			if _arc_t <= 0.0:
				_arcs.visible = false
				_light.visible = false
		_idle -= delta
		if _idle <= 0.0:
			_idle = randf_range(1.0, 2.6)
			_sparks.restart()
			_sparks.emitting = true
			if randf() < 0.5:
				Sfx.at("anom_electro", global_position, -16.0, 6.0, 0.1, 1.25)

func _on() -> void:
	match kind:
		"burner":
			_jet.emitting = true
			_light.visible = true
			_flash_t = LASTS["burner"]
			Sfx.at("anom_fire", global_position, -3.0, 16.0)
		"electro":
			_light.visible = true
			_arcs.visible = true
			_draw_arcs()
			_flash_t = LASTS["electro"]
			Sfx.at("anom_electro", global_position, 3.0, 18.0)

func _off() -> void:
	if kind == "burner":
		_jet.emitting = false
	elif kind == "electro":
		_arcs.visible = false
		_light.visible = false

## Lightning: from the middle down to the ground when it fires (`big`), or a crackle
## or two along the ground while it waits. Ribbons that face you, a white core in a blue glow.
func _draw_arcs(big := true) -> void:
	var m := _arcs.mesh as ImmediateMesh
	m.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	var eye := to_local(cam.global_position) if cam else Vector3(0, 1.6, 4)
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (7 if big else randi_range(1, 3)):
		var a: Vector3
		var b: Vector3
		if big:
			a = Vector3(randf_range(-0.2, 0.2), 1.5, randf_range(-0.2, 0.2))
			var t := randf() * TAU
			b = Vector3(cos(t), 0.05, sin(t)) * r * randf_range(0.6, 1.0)
		else:
			var t := randf() * TAU
			a = Vector3(cos(t), 0.0, sin(t)) * r * randf_range(0.0, 0.8) + Vector3(0, randf_range(0.2, 0.6), 0)
			var u := randf() * TAU
			b = a + Vector3(cos(u), 0.0, sin(u)) * randf_range(0.6, 1.6) + Vector3(0, randf_range(-0.2, 0.7), 0)
		var n := 8
		var jag := 0.22 if big else 0.16
		var p := a
		for k in n:
			var nx := a.lerp(b, float(k + 1) / n)
			if k < n - 1:
				nx += Vector3(randf_range(-1, 1), randf_range(-0.7, 0.7), randf_range(-1, 1)) * jag
			_ribbon(m, p, nx, eye, 0.025 if big else 0.02)
			if big and k == 3 and randf() < 0.6:        # a branch
				var q := nx
				for j in 3:
					var qn := q + Vector3(randf_range(-0.35, 0.35), randf_range(-0.35, 0.05), randf_range(-0.35, 0.35))
					_ribbon(m, q, qn, eye, 0.015)
					q = qn
			p = nx
	m.surface_end()

## One straight piece of an arc, turned to the eye: a wide faint glow and a thin hot core.
func _ribbon(m: ImmediateMesh, a: Vector3, b: Vector3, eye: Vector3, w: float) -> void:
	var side := (b - a).cross(eye - (a + b) * 0.5).normalized()
	for e in [[w * 5.0, Color(0.25, 0.45, 1.0, 0.22)], [w, Color(0.85, 0.95, 1.0, 1.0)]]:
		var o: Vector3 = side * float(e[0])
		m.surface_set_color(e[1])
		for v in [a - o, a + o, b + o, a - o, b + o, b - o]:
			m.surface_add_vertex(v)

static func _soft_tex() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 64
		t.height = 64
		_soft = t
	return _soft

## A material for particles that always face you.
func _glow(add: bool, tex := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if tex:
		m.albedo_texture = _soft_tex()
	return m

func _ramp(colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	var cols := PackedColorArray()
	var offs := PackedFloat32Array()
	for i in colors.size():
		cols.append(colors[i])
		offs.append(float(i) / (colors.size() - 1))
	g.colors = cols
	g.offsets = offs
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

## Particles with the usual settings; `quiet` ones run all the time.
func _parts(count: int, life: float, size: float, mat: Material, pm: ParticleProcessMaterial, quiet := true) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-r - 1, -1, -r - 1), Vector3(r * 2 + 2, 6, r * 2 + 2))
	p.emitting = quiet
	p.position.y = 0.1
	add_child(p)
	if quiet:
		_quiet.append(p)
	return p

func _pmat(vel: Vector2, dir := Vector3.UP, spread := 20.0) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = spread
	pm.initial_velocity_min = vel.x
	pm.initial_velocity_max = vel.y
	pm.gravity = Vector3.ZERO
	return pm

func _disc(radius: float, c: Color, rough := 0.95, emit := Color.BLACK) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = 24
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit != Color.BLACK:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = 0.8
	mi.material_override = m
	mi.position.y = 0.04
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## The bent air: a quad that shows the screen behind it, distorted.
func _bend(width: float, height: float, strength: float, swirl := 0.0) -> void:
	if _haze == null:
		_haze = load("res://assets/shaders/haze.gdshader")
	var sm := ShaderMaterial.new()
	sm.shader = _haze
	sm.set_shader_parameter("strength", strength)
	sm.set_shader_parameter("swirl", swirl)
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = sm
	mi.position.y = height * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_burner() -> void:
	_disc(r * 1.25, Color(0.03, 0.025, 0.02))
	_bend(r * 2.6, 2.6, 0.005)
	var em := _pmat(Vector2(0.4, 0.9), Vector3.UP, 25.0)
	em.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = r * 0.6
	em.color_ramp = _ramp([Color(1, 0.7, 0.2, 0.9), Color(1, 0.3, 0.05, 0.6), Color(0.3, 0.05, 0, 0)])
	_parts(7, 1.6, 0.07, _glow(true), em)
	var jp := _pmat(Vector2(4.0, 6.0), Vector3.UP, 10.0)
	jp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	jp.emission_sphere_radius = r * 0.4
	jp.scale_min = 0.6
	jp.scale_max = 1.3
	jp.color_ramp = _ramp([Color(1, 0.95, 0.6, 1), Color(1, 0.5, 0.1, 0.9), Color(0.25, 0.04, 0.0, 0)])
	_jet = _parts(36, 0.65, 0.7, _glow(true), jp, false)
	_light = OmniLight3D.new()
	_light.shadow_enabled = true
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 9.0
	_light.position.y = 1.2
	_light.visible = false
	add_child(_light)

func _build_vortex() -> void:
	_disc(r * 0.55, Color(0.2, 0.17, 0.13, 0.5), 1.0)
	_bend(r * 2.2, 3.4, 0.004, 0.9)
	var pm := _pmat(Vector2(0.2, 0.6), Vector3.UP, 8.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 0.1
	pm.emission_ring_radius = r
	pm.emission_ring_inner_radius = r * 0.5
	pm.radial_accel_min = -1.6
	pm.radial_accel_max = -1.0
	pm.tangential_accel_min = 2.5
	pm.tangential_accel_max = 3.5
	pm.gravity = Vector3(0, 0.3, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.2
	pm.color_ramp = _ramp([Color(0.55, 0.48, 0.36, 0), Color(0.55, 0.48, 0.36, 0.5), Color(0.4, 0.33, 0.2, 0)])
	_parts(60, 2.6, 0.5, _glow(false), pm)
	var lv := _pmat(Vector2(0.2, 0.5), Vector3.UP, 8.0)
	lv.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	lv.emission_ring_axis = Vector3.UP
	lv.emission_ring_height = 0.1
	lv.emission_ring_radius = r
	lv.emission_ring_inner_radius = r * 0.6
	lv.radial_accel_min = -1.5
	lv.radial_accel_max = -0.8
	lv.tangential_accel_min = 3.0
	lv.tangential_accel_max = 4.0
	lv.gravity = Vector3(0, 0.6, 0)
	lv.color_ramp = _ramp([Color(0.5, 0.4, 0.15, 1), Color(0.4, 0.3, 0.1, 1), Color(0.3, 0.2, 0.05, 0)])
	_parts(24, 2.4, 0.07, _glow(false), lv)
	var bp := _pmat(Vector2(4.0, 7.0), Vector3.UP, 70.0)
	bp.gravity = Vector3(0, -6.0, 0)
	bp.color_ramp = _ramp([Color(0.6, 0.5, 0.35, 0.8), Color(0.5, 0.4, 0.25, 0)])
	_burst = _parts(60, 1.2, 0.45, _glow(false), bp, false)
	_burst.one_shot = true
	_burst.explosiveness = 1.0

func _build_electro() -> void:
	_disc(r * 0.6, Color(0.03, 0.03, 0.035, 0.55), 0.9)
	var sp := _pmat(Vector2(1.5, 3.5), Vector3.UP, 70.0)
	sp.gravity = Vector3(0, -9.0, 0)
	sp.color_ramp = _ramp([Color(0.8, 0.95, 1, 1), Color(0.3, 0.6, 1, 0.8), Color(0.1, 0.2, 1, 0)])
	_sparks = _parts(22, 0.55, 0.09, _glow(true), sp, false)
	_sparks.one_shot = true
	_sparks.explosiveness = 0.9
	_light = OmniLight3D.new()
	_light.shadow_enabled = true
	_light.light_color = Color(0.6, 0.8, 1.0)
	_light.omni_range = 12.0
	_light.position.y = 1.2
	_light.visible = false
	add_child(_light)
	_arcs = MeshInstance3D.new()
	_arcs.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arcs.material_override = m
	_arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arcs.visible = false
	add_child(_arcs)

## Nothing grows through the acid: hide the small plants (grass, ferns, weeds) standing in the pool.
func _clear_grass() -> void:
	if not is_inside_tree():
		return
	var c := Vector2(global_position.x, global_position.z)
	var reach := r * 1.05 + 0.3
	for n in get_tree().get_nodes_in_group("kit"):
		var mi := n as MultiMeshInstance3D
		if mi == null or mi.multimesh == null or not mi.get_meta("low", false):
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		if c.x < box.position.x - reach or c.x > box.end.x + reach or c.y < box.position.z - reach or c.y > box.end.z + reach:
			continue
		var mm := mi.multimesh
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var o := mi.global_transform * t.origin
			if Vector2(o.x, o.z).distance_to(c) < reach and t.basis.get_scale().x > 0.001:
				t.basis = Basis.from_scale(Vector3.ONE * 0.0001)
				mm.set_instance_transform(i, t)

## A square of ground under the pool that follows the terrain (a flat plane cut straight
## lines where it met sloping ground). UVs run 0..1 across it like a PlaneMesh's.
func _pool_mesh(size: float, lift: float) -> Mesh:
	var n := 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := global_position
	for j in n + 1:
		for i in n + 1:
			var u := float(i) / n
			var v := float(j) / n
			var x := (u - 0.5) * size
			var z := (v - 0.5) * size
			var y := lift
			if ground:
				y = ground.at(base.x + x, base.z + z) - base.y + lift
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(x, y, z))
	for j in n:
		for i in n:
			var k := j * (n + 1) + i
			for t in [k, k + 1, k + n + 1, k + 1, k + n + 2, k + n + 1]:
				st.add_index(t)
	return st.commit()

func _build_acid() -> void:
	Sfx.source(self, "anom_acid", -12.0, 3.0, Vector3(0, 0.2, 0))
	var pm := MeshInstance3D.new()
	pm.mesh = _pool_mesh(r * 3.6, 0.03)
	var am := ShaderMaterial.new()
	am.shader = load("res://shaders/acid.gdshader")
	am.set_shader_parameter("pool", 1.0 / 1.8)
	am.set_shader_parameter("seed", randf() * 50.0)
	pm.material_override = am
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pm)
	for secs in [1.5, 6.0, 20.0]:      # the world's grass is planted after us: clear the pool, again as it loads
		get_tree().create_timer(secs).timeout.connect(_clear_grass)
	var bp := _pmat(Vector2(0.25, 0.6), Vector3.UP, 15.0)
	bp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	bp.emission_ring_axis = Vector3.UP
	bp.emission_ring_height = 0.02
	bp.emission_ring_radius = r * 0.85
	bp.emission_ring_inner_radius = 0.0
	bp.color_ramp = _ramp([Color(0.5, 1, 0.3, 0.9), Color(0.5, 1, 0.3, 0.6), Color(0.5, 1, 0.3, 0)])
	_parts(14, 1.1, 0.12, _glow(false), bp)
	var mp := _pmat(Vector2(0.05, 0.2), Vector3.UP, 30.0)
	mp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	mp.emission_ring_axis = Vector3.UP
	mp.emission_ring_height = 0.1
	mp.emission_ring_radius = r
	mp.emission_ring_inner_radius = 0.0
	mp.scale_min = 0.8
	mp.scale_max = 1.5
	mp.color_ramp = _ramp([Color(0.4, 0.8, 0.25, 0), Color(0.5, 0.8, 0.15, 0.09), Color(0.5, 0.8, 0.15, 0)])
	_parts(10, 5.0, 2.4, _glow(false), mp)
	var sp := _pmat(Vector2(1.5, 3.0), Vector3.UP, 60.0)
	sp.gravity = Vector3(0, -8.0, 0)
	sp.color_ramp = _ramp([Color(0.6, 1, 0.35, 0.9), Color(0.5, 0.9, 0.3, 0)])
	_splash = _parts(30, 0.8, 0.14, _glow(false), sp, false)
	_splash.one_shot = true
	_splash.explosiveness = 1.0
