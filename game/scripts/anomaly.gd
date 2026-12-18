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
var lens := 1.0                  # (vortex) how wide and strong the bent light is: less where a building stands close behind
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
var _t := randf() * 50.0
var _ground_mat: ShaderMaterial  # the marked ground (scorch.gdshader, or acid.gdshader for a pool)
var _heat := 0.0                 # how hot that ground glows now
# burner
var _flames: Node3D
var _flame_mats: Array[ShaderMaterial] = []
var _lick: MeshInstance3D        # a small tongue of flame now and then
var _lick_t := 2.0
var _lick_len := 0.7
var _lick_amp := 0.0
var _smoke: GPUParticles3D
var _ember_light: OmniLight3D    # the smouldering ground
var _power := 0.0
# electro
var _arc_mat: ShaderMaterial
var _flare_mat: ShaderMaterial
var _redraw := 0.0
# vortex
var _lens: ShaderMaterial
var _orbit: Array[ShaderMaterial] = []
var _phase := 0                  # 0 calm, 1 drawing in, 2 blown apart and gathering again
var _vt := 0.0
var _grab: Node3D                # the bolt it is pulling in
var _grab_from := Vector3.ZERO
var _ring: GPUParticles3D
const COLLAPSE := 0.9            # s it takes to draw a bolt in
# acid
var _hit_t := 99.0
var _steam: GPUParticles3D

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
	_blast()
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
		"vortex":                    # it draws the bolt in, round and up, then snaps and throws it out
			_phase = 1
			_vt = 0.0
			_grab = by
			_grab_from = by.global_position
			if by is RigidBody3D:
				by.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
				by.freeze = true
			Sfx.at("anom_vortex", global_position, -2.0, 14.0)
		"acid":
			Sfx.at("flare_hiss", global_position, -6.0, 10.0)
			var at := to_local(by.global_position)
			_splash.position = Vector3(at.x, 0.05, at.z)
			_splash.restart()
			_splash.emitting = true
			_steam.position = _splash.position + Vector3(0, 0.2, 0)
			_steam.restart()
			_steam.emitting = true
			_hit_t = 0.0
			_ground_mat.set_shader_parameter("hit", Vector2(by.global_position.x, by.global_position.z))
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
	_t += delta
	match kind:
		"burner": _burner_look(delta)
		"electro": _electro_look(delta)
		"vortex": _vortex_look(delta)
		"acid": _acid_look(delta)

func _on() -> void:
	match kind:
		"burner":
			_jet.emitting = true
			Sfx.at("anom_fire", global_position, -3.0, 16.0)
		"electro":
			_flash_t = LASTS["electro"]
			_redraw = 0.0
			_sparks.restart()
			_sparks.emitting = true
			Sfx.at("anom_electro", global_position, 3.0, 18.0)

func _off() -> void:
	if kind == "burner":
		_jet.emitting = false
		_smoke.restart()
		_smoke.emitting = true

## The burner: it smoulders, licks a small flame now and then, and roars up in a column.
func _burner_look(delta: float) -> void:
	var want := 1.0 if _fire > 0.0 else 0.0
	_power = move_toward(_power, want, delta * (6.0 if want > _power else 3.0))
	_flames.visible = _power > 0.005
	if _flames.visible:
		_flames.scale = Vector3(1.0, lerpf(0.3, 1.0, ease(_power, 0.35)), 1.0)
		for i in _flame_mats.size():
			_flame_mats[i].set_shader_parameter("power", _power * 0.6 * (1.0 + 0.2 * sin(_t * 11.0 + i * 1.7)))
		_light.visible = true
		_light.light_energy = 7.0 * _power * randf_range(0.75, 1.15)
	else:
		_light.visible = false
	_heat = maxf(_power, _heat - delta * 0.3)
	_ground_mat.set_shader_parameter("heat", _heat)
	_lick_t -= delta
	if _lick_t <= 0.0 and _off_t <= 0.0 and _fire <= 0.0:
		_lick_t = randf_range(1.2, 4.0)
		_lick_len = randf_range(0.5, 1.0)
		_lick_amp = randf_range(0.5, 1.1)
		var a := randf() * TAU
		_lick.position = Vector3(cos(a), 0.0, sin(a)) * r * randf_range(0.0, 0.5) + Vector3(0, 0.03, 0)
		_lick.scale = Vector3(randf_range(0.3, 0.5), randf_range(0.45, 0.9), 1.0)
	# the lick burns through the last _lick_len seconds of the wait
	var lk := 0.0
	if _lick_t > 0.0 and _lick_t < _lick_len:
		lk = sin(PI * (1.0 - _lick_t / _lick_len)) * _lick_amp
	(_lick.material_override as ShaderMaterial).set_shader_parameter("power", lk)
	_lick.visible = lk > 0.01
	_ember_light.light_energy = (0.2 + 0.12 * sin(_t * 1.7) * sin(_t * 2.9)) * (1.0 - _power) + lk * 0.9 + _heat * 1.2

## Electro: little sparks crawl along the ground all the time; when it goes off, lightning
## flickers from a white-hot point above it down to the ground, many times a second.
func _electro_look(delta: float) -> void:
	_heat = maxf(_heat - delta * 2.5, 0.0)
	if _flash_t > 0.0:
		_flash_t -= delta
		_heat = 1.0
		_redraw -= delta
		if _redraw <= 0.0:
			_redraw = 1.0 / 30.0
			_draw_arcs(true)
			_arcs.visible = true
		_light.visible = true
		_light.light_energy = 10.0 * randf_range(0.5, 1.0)
		if _flash_t <= 0.0:
			_arcs.visible = false
			_light.visible = false
	elif _off_t <= 0.0:
		_crackle -= delta
		if _crackle <= 0.0:           # small lightning along the ground, all the time
			_crackle = randf_range(0.12, 0.6)
			_arc_t = randf_range(0.06, 0.15)
			_draw_arcs(false)
			_arcs.visible = true
			_light.visible = true
			_light.light_energy = randf_range(0.6, 1.4)
			_heat = maxf(_heat, 0.05)
		if _arc_t > 0.0:
			_arc_t -= delta
			_redraw -= delta
			if _redraw <= 0.0:        # it jitters while it lasts
				_redraw = 1.0 / 25.0
				_draw_arcs(false)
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
	_ground_mat.set_shader_parameter("heat", _heat)

## The vortex: calm, it turns what it holds; a bolt is drawn in and up, then it snaps.
func _vortex_look(delta: float) -> void:
	if _phase == 1:
		_vt += delta
		var c := clampf(_vt / COLLAPSE, 0.0, 1.0)
		var e := c * c
		for m in _orbit:
			m.set_shader_parameter("collapse", e)
		_lens.set_shader_parameter("pinch", 0.22 + 0.65 * e)
		_lens.set_shader_parameter("twist", 0.9 + 2.5 * e)
		if is_instance_valid(_grab):
			var rel := _grab_from - global_position
			var a0 := atan2(rel.z, rel.x)
			var rad := Vector2(rel.x, rel.z).length() * (1.0 - e * 0.97)
			var a := a0 + e * 9.0
			_grab.global_position = global_position + Vector3(cos(a) * rad, lerpf(rel.y, 1.1, ease(c, 0.5)), sin(a) * rad)
		if c >= 1.0:
			_blast()
	elif _phase == 2:
		_vt += delta
		for m in _orbit:
			m.set_shader_parameter("blast_t", _vt)
			m.set_shader_parameter("gather", smoothstep(3.0, 5.5, _vt))
		var rr := _vt * 1.5
		_lens.set_shader_parameter("ring", rr if rr < 1.1 else -1.0)
		_lens.set_shader_parameter("ring_power", 1.0 - rr / 1.1)
		var calm := smoothstep(0.3, 5.5, _vt)
		_lens.set_shader_parameter("pinch", lerpf(-0.25, 0.22, calm))
		_lens.set_shader_parameter("twist", lerpf(0.0, 0.9, calm))
		_lens.set_shader_parameter("dust", lerpf(0.0, 0.25, calm))
		_heat = maxf(0.0, 1.0 - _vt * 0.5)
		_ground_mat.set_shader_parameter("heat", _heat)
		if _vt > 5.5:
			_phase = 0
			for m in _orbit:
				m.set_shader_parameter("blast_t", -1.0)
				m.set_shader_parameter("gather", 1.0)

## It snaps: a shock runs out over the ground, dust is blown out in a ring, everything it held flies.
func _blast() -> void:
	_phase = 2
	_vt = 0.0
	for m in _orbit:
		m.set_shader_parameter("collapse", 0.0)
		m.set_shader_parameter("blast_t", 0.0)
		m.set_shader_parameter("gather", 0.0)
	Sfx.at("anom_snap", global_position, 2.0, 18.0)
	_burst.restart()
	_burst.emitting = true
	_ring.restart()
	_ring.emitting = true
	if is_instance_valid(_grab):
		if _grab is RigidBody3D:
			_grab.freeze = false
		_hurt(_grab, 0.0)            # the bolt is thrown out again
		if _grab is RigidBody3D:
			_grab.linear_velocity *= 2.2
	_grab = null

func _acid_look(delta: float) -> void:
	if _hit_t < 20.0:
		_hit_t += delta
		_ground_mat.set_shader_parameter("hit_t", _hit_t)

## Lightning: from a point above down to the ground when it fires (`big`), or a crackle
## or two along the ground while it waits. Each bolt is cut in half again and again, every
## middle pushed aside, with branches; ribbons that face you, a white core in a blue glow.
func _draw_arcs(big := true) -> void:
	var m := _arcs.mesh as ImmediateMesh
	m.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	var eye := to_local(cam.global_position) if cam else Vector3(0, 1.6, 4)
	var flares: Array = []
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _arc_mat)
	if big:
		var top := Vector3(randf_range(-0.15, 0.15), 1.45 + randf_range(-0.1, 0.1), randf_range(-0.15, 0.15))
		flares.append([top, randf_range(1.4, 2.0)])
		for i in randi_range(5, 8):
			var t := randf() * TAU
			var b := Vector3(cos(t), 0.03, sin(t)) * r * randf_range(0.35, 1.0)
			var pts := _zigzag(top, b, 5, 0.17)
			_strip(m, pts, eye, 0.07, 0.045, 1.0, 0.8)
			_branches(m, pts, eye, 3, 0.04)
			flares.append([b, randf_range(0.35, 0.6)])
		for i in 2:                   # and along the ground
			var t := randf() * TAU
			var a := Vector3(cos(t), 0.05, sin(t)) * r * randf_range(0.2, 0.9)
			var u := t + randf_range(1.0, 2.5)
			var b := Vector3(cos(u), 0.05, sin(u)) * r * randf_range(0.2, 0.9)
			var pts := _zigzag(a, b, 4, 0.2)
			_strip(m, pts, eye, 0.04, 0.04, 0.7, 0.7)
	else:
		for i in randi_range(1, 2):
			var t := randf() * TAU
			var a := Vector3(cos(t), 0.0, sin(t)) * r * randf_range(0.0, 0.8) + Vector3(0, randf_range(0.02, 0.15), 0)
			var u := randf() * TAU
			var b := a + Vector3(cos(u), 0.0, sin(u)) * randf_range(0.5, 1.4) + Vector3(0, randf_range(0.0, 0.5), 0)
			var pts := _zigzag(a, b, 4, 0.22)
			_strip(m, pts, eye, 0.035, 0.025, 0.85, 0.6)
			_branches(m, pts, eye, 1, 0.02)
			flares.append([a, 0.22])
			flares.append([b, 0.16])
	m.surface_end()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _flare_mat)
	for f in flares:
		_spot(m, f[0], eye, f[1])
	m.surface_end()

## A jagged line from a to b: halved `depth` times, each middle pushed aside.
func _zigzag(a: Vector3, b: Vector3, depth: int, jag: float) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	var amp := a.distance_to(b) * jag
	for k in depth:
		var nx := PackedVector3Array()
		for i in pts.size() - 1:
			nx.append(pts[i])
			nx.append((pts[i] + pts[i + 1]) * 0.5 + Vector3(randf_range(-1, 1), randf_range(-0.8, 0.8), randf_range(-1, 1)) * amp)
		nx.append(pts[pts.size() - 1])
		pts = nx
		amp *= 0.55
	return pts

## Side branches off a bolt, shorter, thinner and fading out.
func _branches(m: ImmediateMesh, pts: PackedVector3Array, eye: Vector3, n: int, w: float) -> void:
	for j in n:
		if randf() < 0.3:
			continue
		var i := randi_range(2, pts.size() - 3)
		var dir := (pts[i + 1] - pts[i - 1]).normalized()
		dir = (dir + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.3), randf_range(-1, 1)) * 0.9).normalized()
		var sub := _zigzag(pts[i], pts[i] + dir * randf_range(0.3, 0.8), 3, 0.25)
		_strip(m, sub, eye, w, w * 0.4, 0.6, 0.0)

## A ribbon along the points, turned to the eye, w0..w1 wide (glow included), a0..a1 strong.
func _strip(m: ImmediateMesh, pts: PackedVector3Array, eye: Vector3, w0: float, w1: float, a0: float, a1: float) -> void:
	var n := pts.size()
	var pl := Vector3.ZERO
	var pr := Vector3.ZERO
	var pc := Color.WHITE
	for i in n:
		var t := float(i) / (n - 1)
		var tan := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var side := tan.cross(eye - pts[i]).normalized() * lerpf(w0, w1, t)
		var c := Color(1, 1, 1, lerpf(a0, a1, t))
		var l := pts[i] - side
		var rt := pts[i] + side
		if i > 0:
			for v in [[pl, 0.0, pc], [pr, 1.0, pc], [rt, 1.0, c], [pl, 0.0, pc], [rt, 1.0, c], [l, 0.0, c]]:
				m.surface_set_color(v[2])
				m.surface_set_uv(Vector2(v[1], t))
				m.surface_add_vertex(v[0])
		pl = l
		pr = rt
		pc = c

## A point of light that faces the eye.
func _spot(m: ImmediateMesh, at: Vector3, eye: Vector3, size: float) -> void:
	var to := (eye - at).normalized()
	var right := to.cross(Vector3.UP).normalized() * size * 0.5
	var up := right.cross(to).normalized() * size * 0.5
	var c := Color(randf(), 1, 1, 1)
	for v in [[-right - up, Vector2(0, 1)], [right - up, Vector2(1, 1)], [right + up, Vector2(1, 0)], [-right - up, Vector2(0, 1)], [right + up, Vector2(1, 0)], [-right + up, Vector2(0, 0)]]:
		m.surface_set_color(c)
		m.surface_set_uv(v[1])
		m.surface_add_vertex(at + v[0])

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
	m.albedo_texture = _soft_tex() if tex else Fx.streak_tex()     # (the ones without a round dot are spark streaks)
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
func _parts(count: int, life: float, size: Variant, mat: Material, pm: ParticleProcessMaterial, quiet := true) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = size if size is Vector2 else Vector2(size, size)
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

## The bent air: a quad that shows the screen behind it, distorted.
func _bend(width: float, height: float, strength: float, swirl := 0.0) -> void:
	if _haze == null:
		_haze = load("res://assets/shaders/haze.gdshader")
	var sm := ShaderMaterial.new()
	sm.shader = _haze
	sm.set_shader_parameter("strength", strength)
	sm.set_shader_parameter("swirl", swirl)
	sm.render_priority = -10
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = sm
	mi.position.y = height * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## A soft, ragged round cloud, for smoke, dust and fumes that the light falls on.
static var _cloud: Texture2D
static func _puff_tex() -> Texture2D:
	if _cloud == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.035
		n.fractal_octaves = 4
		var img := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d := Vector2(x - 63.5, y - 63.5).length() / 63.5
				var v := 0.5 + 0.5 * n.get_noise_2d(x, y)
				img.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.1, d + (v - 0.5) * 0.7) * (0.45 + v * 0.6)))
		img.generate_mipmaps()
		_cloud = ImageTexture.create_from_image(img)
	return _cloud

## Smoke, dust or fumes: soft, lit by the scene, fading into what they touch.
func _cloud_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _puff_tex()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.roughness = 1.0
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.5
	return m

## Grows from `a` to `b` times its size over its life (it swells, then slowly).
func _grow(a: float, b: float, pop := false) -> CurveTexture:
	var c := Curve.new()
	c.max_value = maxf(a, b) + 0.1
	c.add_point(Vector2(0, a))
	if pop:                           # a bubble: swells, then is gone at once
		c.add_point(Vector2(0.85, b))
		c.add_point(Vector2(1.0, 0.0))
	else:
		c.add_point(Vector2(0.3, a + (b - a) * 0.6))
		c.add_point(Vector2(1, b))
	var t := CurveTexture.new()
	t.curve = c
	return t

## A flame sheet (the campfire's own shader), its foot at `at`.
func _flame(parent: Node3D, at: Vector3, w: float, h: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.center_offset = Vector3(0, 0.5, 0)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flame.gdshader")
	m.set_shader_parameter("noise_tex", Kit.noise())
	m.set_shader_parameter("seed", randf() * 3.0)
	m.set_shader_parameter("power", 0.0)
	mi.material_override = m
	mi.position = at
	mi.scale = Vector3(w, h, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## The marked ground round it, following the terrain (scorch.gdshader).
func _scorch(mode: int, size: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _pool_mesh(size, 0.025)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/scorch.gdshader")
	_ground_mat.set_shader_parameter("soil", Game.tex("res://assets/tex/Ground037_Color.jpg"))
	_ground_mat.set_shader_parameter("soil_n", Game.tex("res://assets/tex/Ground037_NormalGL.jpg"))
	_ground_mat.set_shader_parameter("mode", mode)
	_ground_mat.set_shader_parameter("pool", 0.8)
	_ground_mat.set_shader_parameter("seed", randf() * 50.0)
	mi.material_override = _ground_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_burner() -> void:
	_scorch(0, r * 2.6)
	_bend(r * 2.2, 2.4, 0.004)
	# embers drifting up from the cracks
	var em := _pmat(Vector2(0.3, 0.8), Vector3.UP, 25.0)
	em.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = r * 0.6
	em.turbulence_enabled = true
	em.turbulence_noise_strength = 1.2
	em.turbulence_influence_min = 0.05
	em.turbulence_influence_max = 0.2
	em.scale_min = 0.4
	em.scale_max = 1.0
	em.color_ramp = _ramp([Color(1, 0.75, 0.3, 1), Color(1, 0.35, 0.06, 0.8), Color(0.3, 0.05, 0, 0)])
	_parts(14, 2.2, 0.05, _glow(true), em)
	# the column: the campfire's flames, tall, round the middle
	_flames = Node3D.new()
	_flames.visible = false
	add_child(_flames)
	for e in [[Vector3(0, 0, 0), 2.0, 4.0], [Vector3(0.35, 0, 0.12), 1.4, 3.0], [Vector3(-0.32, 0, 0.18), 1.3, 2.7], [Vector3(0.0, 0, 0.3), 1.8, 1.6],
			[Vector3(0.05, 0, -0.38), 1.1, 3.2], [Vector3(-0.25, 0, -0.25), 0.8, 2.2], [Vector3(0.3, 0, -0.28), 0.7, 1.9],
			[Vector3(0.6, 0, 0.45), 0.5, 1.2], [Vector3(-0.6, 0, -0.1), 0.55, 1.3], [Vector3(0.1, 0, 0.62), 0.5, 1.1]]:
		_flame_mats.append(_flame(_flames, e[0], e[1], e[2]).material_override)
	_lick = _flame(self, Vector3.ZERO, 0.4, 0.7)
	_lick.visible = false
	# sparks flung up with the flames
	var jp := _pmat(Vector2(4.0, 9.0), Vector3.UP, 14.0)
	jp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	jp.emission_sphere_radius = r * 0.35
	jp.gravity = Vector3(0, -2.0, 0)
	jp.damping_min = 0.5
	jp.damping_max = 1.5
	jp.turbulence_enabled = true
	jp.turbulence_noise_strength = 2.0
	jp.turbulence_influence_min = 0.05
	jp.turbulence_influence_max = 0.25
	jp.color_ramp = _ramp([Color(1, 0.9, 0.55, 1), Color(1, 0.5, 0.1, 1), Color(0.6, 0.1, 0.0, 0)])
	_jet = _parts(60, 1.1, Vector2(0.025, 0.22), _glow(true, false), jp, false)
	_jet.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	# black smoke rolling up after it
	var sm := _pmat(Vector2(0.8, 2.0), Vector3.UP, 20.0)
	sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sm.emission_sphere_radius = r * 0.4
	sm.gravity = Vector3(0.2, 0.5, 0.1)
	sm.damping_min = 0.3
	sm.damping_max = 0.6
	sm.angle_min = -180.0
	sm.angle_max = 180.0
	sm.angular_velocity_min = -20.0
	sm.angular_velocity_max = 20.0
	sm.scale_curve = _grow(0.6, 2.6)
	sm.color_ramp = _ramp([Color(0.08, 0.07, 0.06, 0.0), Color(0.09, 0.08, 0.07, 0.55), Color(0.2, 0.19, 0.18, 0.3), Color(0.3, 0.3, 0.3, 0.0)])
	_smoke = _parts(18, 4.0, 1.0, _cloud_mat(), sm, false)
	_smoke.one_shot = true
	_smoke.explosiveness = 0.6
	_smoke.position.y = 1.5
	_light = OmniLight3D.new()
	_light.shadow_enabled = true
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 11.0
	_light.position.y = 1.4
	_light.visible = false
	add_child(_light)
	_ember_light = OmniLight3D.new()
	_ember_light.light_color = Color(1.0, 0.36, 0.1)
	_ember_light.omni_range = r * 1.8
	_ember_light.position.y = 0.3
	add_child(_ember_light)

func _build_vortex() -> void:
	_scorch(2, r * 2.4)
	# the bent light
	var q := QuadMesh.new()
	q.size = Vector2(r * 1.6, r * 1.6) * lens
	var lm := MeshInstance3D.new()
	lm.mesh = q
	_lens = ShaderMaterial.new()
	_lens.shader = load("res://shaders/lensing.gdshader")
	_lens.set_shader_parameter("noise_tex", Kit.noise())
	_lens.set_shader_parameter("amount", lens)
	_lens.render_priority = -10            # before smoke and dust: they are drawn over it, not wiped out
	lm.material_override = _lens
	lm.position.y = 1.2 * minf(1.0, lens + 0.2)
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lm)
	# what it carries round: leaves, and bits of stone and twig
	var leaf := QuadMesh.new()
	leaf.size = Vector2.ONE
	_orbiters(leaf, 60, true, Vector2(0.12, 0.22), Color(1, 1, 1))
	_orbiters(Fx._rock(11), 26, false, Vector2(0.03, 0.08), Color(0.32, 0.28, 0.22))
	_orbiters(Fx._rock(12, Vector3(0.12, 1.0, 0.12)), 10, false, Vector2(0.12, 0.3), Color(0.26, 0.2, 0.14))
	# dust lifted off the ground and drawn round
	var pm := _pmat(Vector2(0.2, 0.5), Vector3.UP, 8.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 0.1
	pm.emission_ring_radius = r
	pm.emission_ring_inner_radius = r * 0.5
	pm.radial_accel_min = -1.6
	pm.radial_accel_max = -1.0
	pm.tangential_accel_min = 2.5
	pm.tangential_accel_max = 3.5
	pm.gravity = Vector3(0, 0.25, 0)
	pm.scale_curve = _grow(0.5, 1.5)
	pm.color_ramp = _ramp([Color(0.5, 0.45, 0.36, 0), Color(0.5, 0.45, 0.36, 0.22), Color(0.45, 0.4, 0.3, 0)])
	_parts(24, 3.0, 0.9, _cloud_mat(), pm)
	# the snap: a ring of dust thrown out along the ground, and a cloud kicked up
	var rp := _pmat(Vector2(9.0, 14.0), Vector3.RIGHT, 180.0)
	rp.flatness = 1.0
	rp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	rp.emission_ring_axis = Vector3.UP
	rp.emission_ring_height = 0.1
	rp.emission_ring_radius = 0.4
	rp.emission_ring_inner_radius = 0.2
	rp.damping_min = 7.0
	rp.damping_max = 9.0
	rp.angle_min = -180.0
	rp.angle_max = 180.0
	rp.scale_curve = _grow(0.6, 3.0)
	rp.color_ramp = _ramp([Color(0.5, 0.45, 0.35, 0.75), Color(0.5, 0.45, 0.36, 0.4), Color(0.5, 0.45, 0.36, 0)])
	_ring = _parts(70, 2.2, 1.0, _cloud_mat(), rp, false)
	_ring.one_shot = true
	_ring.explosiveness = 1.0
	_ring.position.y = 0.3
	var bp := _pmat(Vector2(2.0, 6.0), Vector3.UP, 50.0)
	bp.gravity = Vector3(0, -1.5, 0)
	bp.damping_min = 2.0
	bp.damping_max = 3.0
	bp.angle_min = -180.0
	bp.angle_max = 180.0
	bp.scale_curve = _grow(0.5, 2.6)
	bp.color_ramp = _ramp([Color(0.55, 0.5, 0.4, 0.7), Color(0.5, 0.45, 0.36, 0.35), Color(0.5, 0.45, 0.36, 0)])
	_burst = _parts(30, 2.5, 1.0, _cloud_mat(), bp, false)
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.position.y = 0.8
	_burst.visibility_aabb = AABB(Vector3(-15, -2, -15), Vector3(30, 10, 30))
	_ring.visibility_aabb = _burst.visibility_aabb

## Pieces that circle (orbit.gdshader): a mesh, how many, leaves or not, their size range.
func _orbiters(mesh: Mesh, count: int, leaf: bool, size: Vector2, tint: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * randf_range(size.x, size.y)), Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(sqrt(randf()), randf() * TAU, randf_range(0.05, 2.4) if leaf else randf_range(0.05, 1.4), randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/orbit.gdshader")
	m.set_shader_parameter("leaf", leaf)
	m.set_shader_parameter("R", r * 0.8)
	m.set_shader_parameter("tint", tint)
	if leaf:
		m.set_shader_parameter("atlas", load("res://assets/tex/flying_leaves.png"))
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-16, -1, -16), Vector3(32, 10, 32))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if leaf else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	_orbit.append(m)

func _build_electro() -> void:
	_scorch(1, r * 2.4)
	# a few blue motes hang in the charged air
	var mo := _pmat(Vector2(0.02, 0.12), Vector3.UP, 60.0)
	mo.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mo.emission_sphere_radius = r * 0.8
	mo.turbulence_enabled = true
	mo.turbulence_noise_strength = 0.6
	mo.turbulence_influence_min = 0.02
	mo.turbulence_influence_max = 0.08
	mo.scale_min = 0.4
	mo.scale_max = 1.0
	mo.color_ramp = _ramp([Color(0.5, 0.7, 1, 0), Color(0.6, 0.8, 1, 0.9), Color(0.4, 0.6, 1, 0)])
	var mp := _parts(16, 3.0, 0.035, _glow(true), mo)
	mp.position.y = 0.8
	# sparks that spit out and bounce off
	var sp := _pmat(Vector2(2.0, 6.0), Vector3.UP, 75.0)
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	sp.emission_ring_axis = Vector3.UP
	sp.emission_ring_height = 0.05
	sp.emission_ring_radius = r * 0.8
	sp.emission_ring_inner_radius = 0.0
	sp.gravity = Vector3(0, -9.8, 0)
	sp.color_ramp = _ramp([Color(0.9, 0.97, 1, 1), Color(0.45, 0.7, 1, 1), Color(0.15, 0.3, 1, 0)])
	_sparks = _parts(40, 0.6, Vector2(0.015, 0.16), _glow(true, false), sp, false)
	_sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	_sparks.one_shot = true
	_sparks.explosiveness = 0.85
	_light = OmniLight3D.new()
	_light.shadow_enabled = true
	_light.light_color = Color(0.6, 0.78, 1.0)
	_light.omni_range = 13.0
	_light.position.y = 1.2
	_light.visible = false
	add_child(_light)
	_arcs = MeshInstance3D.new()
	_arcs.mesh = ImmediateMesh.new()
	_arc_mat = ShaderMaterial.new()
	_arc_mat.shader = load("res://shaders/arc.gdshader")
	_flare_mat = ShaderMaterial.new()
	_flare_mat.shader = load("res://shaders/flare.gdshader")
	_arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arcs.custom_aabb = AABB(Vector3(-r - 2, -1, -r - 2), Vector3(r * 2 + 4, 5, r * 2 + 4))
	_arcs.visible = false
	add_child(_arcs)

## Once, after Kit.flush. Push stems outwards in a vortex, singe the
## burner fringe and clear acid. Underground fields leave the surface alone.
func dress_grass() -> void:
	if not is_inside_tree() or kind == "electro":
		return
	var c := Vector2(global_position.x, global_position.z)
	var reach := r * (1.35 if kind == "vortex" else 1.05) + 0.3
	for n in get_tree().get_nodes_in_group("kit"):
		var mi := n as MultiMeshInstance3D
		if mi == null or mi.multimesh == null or not mi.get_meta("grass", false):
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		if c.x < box.position.x - reach or c.x > box.end.x + reach or c.y < box.position.z - reach or c.y > box.end.z + reach:
			continue
		var mm := mi.multimesh
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var o := mi.global_transform * t.origin
			var offset := Vector2(o.x, o.z) - c
			if absf(o.y - global_position.y) > 1.5 or offset.length_squared() >= reach * reach:
				continue
			if kind == "vortex" and offset.length_squared() > 0.1:
				var axis := Vector3(offset.y, 0, -offset.x).normalized()
				t.basis = Basis(axis, 1.26 * (1.0 - smoothstep(r * 0.65, reach, offset.length()))) * t.basis
			elif kind == "burner":
				t.basis = t.basis.scaled(Vector3(1, 0.04 + 0.22 * offset.length() / reach, 1))
			else:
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
	st.generate_tangents()
	return st.commit()

func _build_acid() -> void:
	Sfx.source(self, "anom_acid", -12.0, 3.0, Vector3(0, 0.2, 0))
	var pm := MeshInstance3D.new()
	pm.mesh = _pool_mesh(r * 3.6, 0.03)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/acid.gdshader")
	_ground_mat.set_shader_parameter("pool", 1.0 / 1.8)
	_ground_mat.set_shader_parameter("seed", randf() * 50.0)
	_ground_mat.set_shader_parameter("soil", Game.tex("res://assets/tex/Ground037_Color.jpg"))
	_ground_mat.set_shader_parameter("soil_n", Game.tex("res://assets/tex/Ground037_NormalGL.jpg"))
	var look: Dictionary = get_meta("look", {})      # a place's own colours for it (acid.gdshader's uniforms; "fume": the haze)
	for k in look:
		if k != "fume":
			_ground_mat.set_shader_parameter(k, look[k])
	pm.material_override = _ground_mat
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pm)
	var wet := StandardMaterial3D.new()  # bubbles and drops of it: glossy, a little see-through
	wet.albedo_color = Color(0.32, 0.36, 0.07, 0.75)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.04
	wet.metallic_specular = 0.9
	wet.rim_enabled = true
	wet.rim = 0.4
	wet.emission_enabled = true
	wet.emission = Color(0.05, 0.07, 0.0)
	var dome := SphereMesh.new()
	dome.radius = 0.5
	dome.height = 0.5
	dome.is_hemisphere = true
	dome.radial_segments = 10
	dome.rings = 4
	dome.material = wet
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = wet
	# bubbles swell on the surface and burst
	var bp := _pmat(Vector2(0.0, 0.0), Vector3.UP, 0.0)
	bp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	bp.emission_ring_axis = Vector3.UP
	bp.emission_ring_height = 0.0
	bp.emission_ring_radius = r * 0.8
	bp.emission_ring_inner_radius = 0.0
	bp.scale_min = 0.02
	bp.scale_max = 0.09
	bp.scale_curve = _grow(0.1, 1.0, true)
	var bubbles := _mesh_parts(18, 1.6, dome, bp, true)
	bubbles.position.y = 0.035
	# fumes: a pale, sour haze that creeps low over it
	var fp := _pmat(Vector2(0.03, 0.12), Vector3.UP, 40.0)
	fp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	fp.emission_ring_axis = Vector3.UP
	fp.emission_ring_height = 0.05
	fp.emission_ring_radius = r * 0.95
	fp.emission_ring_inner_radius = 0.0
	fp.gravity = Vector3(0.05, 0.02, 0.0)
	fp.angle_min = -180.0
	fp.angle_max = 180.0
	fp.angular_velocity_min = -6.0
	fp.angular_velocity_max = 6.0
	fp.scale_curve = _grow(0.6, 1.6)
	var fc: Color = look.get("fume", Color(0.62, 0.64, 0.46, 0.16))
	fp.color_ramp = _ramp([Color(fc.r * 0.97, fc.g * 0.97, fc.b * 0.98, 0), fc, Color(fc.r * 0.97, fc.g * 0.97, fc.b * 1.04, 0)])
	var fumes := _parts(12, 7.0, 1.6, _cloud_mat(), fp)
	fumes.position.y = 0.3
	# what a bolt throws up: drops of it, and a sour cloud with a hiss
	var sp := _pmat(Vector2(1.2, 3.2), Vector3.UP, 35.0)
	sp.gravity = Vector3(0, -9.8, 0)
	sp.scale_min = 0.015
	sp.scale_max = 0.04
	_splash = _mesh_parts(26, 0.75, ball, sp, false)
	_splash.one_shot = true
	_splash.explosiveness = 1.0
	var st := _pmat(Vector2(0.4, 1.2), Vector3.UP, 30.0)
	st.damping_min = 1.0
	st.damping_max = 2.0
	st.angle_min = -180.0
	st.angle_max = 180.0
	st.scale_curve = _grow(0.4, 2.2)
	st.color_ramp = _ramp([Color(0.8, 0.82, 0.65, 0.45), Color(0.75, 0.78, 0.6, 0.25), Color(0.7, 0.72, 0.58, 0)])
	_steam = _parts(10, 2.2, 0.7, _cloud_mat(), st, false)
	_steam.one_shot = true
	_steam.explosiveness = 0.8

## Particles that are small solid things (drops, bubbles), lit like the rest of the world.
func _mesh_parts(count: int, life: float, mesh: Mesh, pm: ParticleProcessMaterial, quiet: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-r - 1, -1, -r - 1), Vector3(r * 2 + 2, 6, r * 2 + 2))
	p.emitting = quiet
	add_child(p)
	if quiet:
		_quiet.append(p)
	return p
