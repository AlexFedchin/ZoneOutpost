extends Node
## What Kuzmich's men build at the outpost, bought as "def:" items: barbed wire
## across the gates, the DShK at the north gate, tripwire flares on the
## approaches, and a generator with a searchlight. Built at once when bought
## (and again from the save when you load).

signal tripped(where: Vector3)         # a mutant lit a flare (for the radio chatter)

const TurretScript := preload("res://scripts/turret.gd")
const WorldScript := preload("res://scripts/world.gd")
const SLOW := 0.45                     # speed inside the wire
const WIRE_DPS := 4.0
const BURN := 25.0                     # seconds a flare burns
# the wire, outside each gate (x, z, width, depth). A 1.2 m walkway is left open at each gate:
# north x 1.8 to 3.0, east z 1.8 to 3.0.
const WIRE := [Rect2(-9.5, -24.5, 11.3, 5.0), Rect2(3.0, -24.5, 6.5, 5.0), Rect2(40.2, -9.5, 5.0, 11.3), Rect2(40.2, 3.0, 5.0, 6.5)]
const GUN_AT := Vector3(-1.2, 0.0, -16.6)             # the DShK, just inside the north gate, facing out
const FLARES := [[Vector2(-10, -46), 0.0], [Vector2(11, -54), 0.0], [Vector2(66, -10), 90.0], [Vector2(74, 10), 90.0], [Vector2(62, 64), 45.0], [Vector2(28, 74), 0.0]]   # 25 to 45 m out
const GENERATOR := Vector3(-8.2, 0.0, -6.5)
const SEARCH_AT := Vector3(8.0, 0.0, -16.4)
const SAYS := {"wire": "Kuzmich's men put up the barbed wire", "mg": "Kuzmich's men set the DShK on its tripod at the north gate",
	"flares": "Kuzmich's men set tripwire flares on the approaches", "lights": "Kuzmich's men started the generator"}

# the models and how they are drawn; loaded with the world, because measuring a model reads it back
# from the GPU, and doing that in play (when something is bought) stalled and crashed it
const PROPS := {
	"wire_coil": {"size": 3.2, "axis": "z", "dirt": 0.3, "moss": 0.0},
	"hedgehog": {"size": 1.1, "axis": "y", "dirt": 0.3, "moss": 0.0},
	"flare": {"size": 0.34, "axis": "y", "rot": Vector3(-90, 0, 0)},
	"genset": {"size": 1.2, "axis": "z", "dirt": 0.35, "moss": 0.0},
	"searchlight": {"size": 0.9, "axis": "y", "dirt": 0.3, "moss": 0.0},
}

var main: Node
var turret                             # the DShK (turret.gd)
var flares: Array = []                 # [{"at": Vector3, "area", "node", "stub", "light", "t": seconds left (0 = not lit), "spent": bool}]
var search: SpotLight3D
var generator: Node3D
var _built := {}
var _wire_areas: Array[Area3D] = []
var _root: Node3D
var _boosted := false
var _wire_t := 0.0
var _sweep := 0.0
var _flicker := 0.0

func ready_world() -> void:
	_root = Node3D.new()
	_root.name = "DefenceNodes"
	add_child(_root)
	for k in PROPS:
		Kit.item(k, PROPS[k])
	Kit.item("dshk", TurretScript.MODEL)
	Game.gained.connect(_on_gained)
	_sync(false)

func _on_gained(id: String, n: int) -> void:
	if n <= 0 or not id.begins_with("def:"):
		return
	if id == "def:flares" and _built.has("flares"):
		rearm()
		Game.notify.emit("Kuzmich's men rearm the flares")
		return
	_sync(true)

## Build whatever Game.defences has and isn't up yet.
func _sync(say: bool) -> void:
	for k in ["wire", "mg", "flares", "lights"]:
		if Game.defences.has(k) and not _built.has(k) and main != null and main.world != null:
			_built[k] = true
			call("_build_" + k)
			if say:
				Game.notify.emit(SAYS[k])
				Game.log_event(SAYS[k] + ".")

func save_state() -> Dictionary:
	var spent: Array = []
	for i in flares.size():
		if flares[i]["spent"] or flares[i]["t"] > 0.0:
			spent.append(i)
	return {"spent": spent}

func load_state(d: Dictionary) -> void:
	_sync(false)
	for i in d.get("spent", []):
		if int(i) < flares.size():
			_spend(int(i))

# ------------------------------------------------------------ helpers
func _ground(x: float, z: float) -> Vector3:
	return main.world.ground.on(Vector3(x, 0, z))

## A model from the Kit as plain nodes (the world's batches are long since drawn).
func _prop(model: String, pos: Vector3, yaw := 0.0, parent: Node3D = null) -> Node3D:
	var it := Kit.item(model, PROPS[model])
	if not it["ok"]:
		return null
	var n := Node3D.new()
	for p in it["parts"]:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.transform = p[1]
		n.add_child(mi)
	(parent if parent else _root).add_child(n)
	n.position = pos
	n.rotation_degrees.y = yaw
	return n

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos
	return mi

# ------------------------------------------------------------ wire
func _build_wire() -> void:
	var b := Node3D.new()
	b.name = "Wire"
	_root.add_child(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for r: Rect2 in WIRE:
		var along_x := r.size.x >= r.size.y
		var length := r.size.x if along_x else r.size.y
		var depth := r.size.y if along_x else r.size.x
		var n := maxi(1, int(length / 3.0))
		var step := length / n
		for row in 3:
			var off: float = depth * [0.25, 0.7, 0.475][row]
			for i in n:
				var s := (i + (0.5 if row < 2 else 1.0)) * step
				if row == 2 and i == n - 1:
					continue
				var at := r.position + (Vector2(s, off) if along_x else Vector2(off, s))
				var p := _ground(at.x, at.y)
				if row == 2:
					p.y += 0.6                      # one on top of the two below
				if _prop("wire_coil", p, (90.0 if along_x else 0.0) + rng.randf_range(-4, 4), b) == null:
					_box(b, p + Vector3(0, 0.3, 0), Vector3(3.0, 0.6, 0.6) if along_x else Vector3(0.6, 0.6, 3.0), Game.flat(Color(0.22, 0.2, 0.18), 0.8))
		for i in maxi(1, int(length / 4.5)):
			var at := r.position + (Vector2((i + 0.5) * length / maxi(1, int(length / 4.5)), depth * 0.93) if along_x else Vector2(depth * 0.93, (i + 0.5) * length / maxi(1, int(length / 4.5))))
			var p := _ground(at.x, at.y)
			if _prop("hedgehog", p, rng.randf() * 360.0, b) == null:
				_box(b, p + Vector3(0, 0.5, 0), Vector3(1.2, 0.12, 0.12), Game.flat(Color(0.3, 0.27, 0.22), 0.8))
		var area := Area3D.new()
		area.collision_layer = 0
		area.collision_mask = Game.LAYER_MONSTER
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(r.size.x, 2.6, r.size.y)
		cs.shape = sh
		area.add_child(cs)
		b.add_child(area)
		var c := r.get_center()
		area.position = _ground(c.x, c.y) + Vector3(0, 1.3, 0)
		_wire_areas.append(area)

## 1.0 out in the open, less inside the wire. The monsters ask this each step.
func slow_at(pos: Vector3) -> float:
	if not Game.defences.has("wire"):
		return 1.0
	var p := Vector2(pos.x, pos.z)
	for r: Rect2 in WIRE:
		if r.has_point(p):
			return SLOW
	return 1.0

# ------------------------------------------------------------ the machine gun
func _build_mg() -> void:
	turret = TurretScript.new()
	turret.name = "DShK"
	turret.main = main
	_root.add_child(turret)
	turret.position = _ground(GUN_AT.x, GUN_AT.z)

## Where Tolik stands at night (behind and beside the gun), or INF without one.
func tolik_post() -> Vector3:
	if turret == null:
		return Vector3.INF
	return turret.global_position + Vector3(1.3, 0, 1.0)

# ------------------------------------------------------------ flares
func _open(p: Vector2) -> bool:
	if WorldScript.YARD.grow(6.0).has_point(p):
		return false
	for f in main.world.footprints:
		var c: Vector3 = f[0]
		var half: Vector2 = f[1]
		var l := Basis(Vector3.UP, float(f[2])).inverse() * Vector3(p.x - c.x, 0, p.y - c.z)
		if absf(l.x) < half.x + 3.5 and absf(l.z) < half.y + 3.5:
			return false
	return main.world.ground.kind(p.x, p.y) != "building"

func _build_flares() -> void:
	var b := Node3D.new()
	b.name = "Flares"
	_root.add_child(b)
	var steel := Game.flat(Color(0.2, 0.19, 0.16), 0.8)
	for e in FLARES:
		var at: Vector2 = e[0]
		var dir := at.normalized() if at != Vector2.ZERO else Vector2.RIGHT
		var tries := 0
		while not _open(at) and tries < 10:             # a bit further out if something stands there
			at += dir * 3.0
			tries += 1
		var p := _ground(at.x, at.y)
		var set_ := Node3D.new()
		b.add_child(set_)
		set_.position = p
		set_.rotation_degrees.y = float(e[1])
		for x in [-1.5, 1.5]:
			_box(set_, Vector3(x, 0.25, 0), Vector3(0.05, 0.5, 0.05), steel)
		_box(set_, Vector3(0, 0.28, 0), Vector3(3.0, 0.012, 0.012), Game.flat(Color(0.5, 0.5, 0.5), 0.5))
		var tube := _prop("flare", Vector3(-1.4, 0.0, 0.1), 0.0, set_)
		if tube == null:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.025
			cm.bottom_radius = 0.025
			cm.height = 0.3
			cm.radial_segments = 6
			tube = Node3D.new()
			set_.add_child(tube)
			tube.position = Vector3(-1.4, 0.15, 0.1)
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = Game.flat(Color(0.7, 0.1, 0.08), 0.6)
			tube.add_child(mi)
		var stub := _box(set_, Vector3(-1.4, 0.07, 0.1), Vector3(0.05, 0.14, 0.05), Game.flat(Color(0.05, 0.045, 0.04), 1.0))
		stub.visible = false
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.18, 0.1)
		light.light_energy = 9.0
		light.omni_range = 24.0
		light.shadow_enabled = true             # (or it shines through walls)
		light.visible = false
		set_.add_child(light)
		light.position = Vector3(-1.4, 0.5, 0.1)
		var flame := GPUParticles3D.new()               # what burns: sparks and a hot point (a child of the light, so it shows with it)
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3.UP
		pm.spread = 35.0
		pm.initial_velocity_min = 0.8
		pm.initial_velocity_max = 2.2
		pm.gravity = Vector3(0, -3.0, 0)
		pm.scale_min = 0.4
		flame.process_material = pm
		flame.amount = 40
		flame.lifetime = 0.5
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.12)
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		fm.albedo_texture = Anomaly._soft_tex()
		fm.albedo_color = Color(4.0, 0.9, 0.5)
		q.material = fm
		flame.draw_pass_1 = q
		flame.position = Vector3(0, -0.15, 0)
		light.add_child(flame)
		var area := Area3D.new()
		area.collision_layer = 0
		area.collision_mask = Game.LAYER_MONSTER
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(3.6, 1.4, 1.6)
		cs.shape = sh
		area.add_child(cs)
		set_.add_child(area)
		area.position = Vector3(0, 0.7, 0)
		flares.append({"at": p, "area": area, "node": tube, "stub": stub, "light": light, "t": 0.0, "spent": false, "hiss": null})
		area.body_entered.connect(_on_flare_touched.bind(flares.size() - 1))

func _on_flare_touched(body: Node3D, i: int) -> void:
	if i >= flares.size() or not body.is_in_group("monster"):
		return
	var f: Dictionary = flares[i]
	if f["spent"] or f["t"] > 0.0:
		return
	f["t"] = BURN
	f["light"].visible = true
	var pos: Vector3 = f["at"]
	f["hiss"] = Sfx.source(f["node"], "flare_hiss", -10.0, 8.0)
	Game.log_event("A tripwire flare went up %d metres from the outpost." % int(pos.length()))
	tripped.emit(pos)

## Burned out: a black stick stays.
func _spend(i: int) -> void:
	var f: Dictionary = flares[i]
	f["t"] = 0.0
	f["spent"] = true
	f["light"].visible = false
	f["node"].visible = false
	f["stub"].visible = true
	if f["hiss"] != null and is_instance_valid(f["hiss"]):
		f["hiss"].queue_free()
		f["hiss"] = null

## Buy flares again: all six are as new.
func rearm() -> void:
	for f in flares:
		f["t"] = 0.0
		f["spent"] = false
		f["light"].visible = false
		f["node"].visible = true
		f["stub"].visible = false
		if f["hiss"] != null and is_instance_valid(f["hiss"]):
			f["hiss"].queue_free()
			f["hiss"] = null

# ------------------------------------------------------------ lights
func _build_lights() -> void:
	var b := Node3D.new()
	b.name = "Generator"
	_root.add_child(b)
	generator = b
	var paint := Game.flat(Color(0.17, 0.2, 0.14), 0.7)
	var dark := Game.flat(Color(0.08, 0.08, 0.07), 0.6)
	b.position = _ground(GENERATOR.x, GENERATOR.z)
	b.rotation_degrees.y = 8.0
	var gen := _prop("genset", Vector3.ZERO, 90.0, b)
	if gen == null:
		_box(b, Vector3(0, 0.45, 0), Vector3(1.2, 0.7, 0.7), paint)           # the engine and its frame
		_box(b, Vector3(0.35, 0.95, 0), Vector3(0.45, 0.3, 0.55), paint)      # the fuel tank
		_box(b, Vector3(-0.3, 0.9, 0), Vector3(0.4, 0.2, 0.5), dark)          # the alternator
		var pipe := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.035
		cm.height = 1.0
		cm.radial_segments = 6
		pipe.mesh = cm
		pipe.material_override = dark
		b.add_child(pipe)
		pipe.position = Vector3(-0.5, 1.2, 0.2)
		var lamp := _box(b, Vector3(0.62, 0.5, 0.36), Vector3(0.04, 0.06, 0.06), Game.flat(Color(1.0, 0.45, 0.1), 0.5, 4.0))
		lamp.name = "Lamp"
	var body := StaticBody3D.new()
	body.collision_layer = Game.LAYER_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.2, 1.0, 0.7)
	cs.shape = sh
	body.add_child(cs)
	b.add_child(body)
	body.position = Vector3(0, 0.5, 0)
	Sfx.source(b, "lp_fridge", -12.0, 3.0, Vector3(0, 0.6, 0))
	# a searchlight on a post by the north gate
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.06
	pm.bottom_radius = 0.09
	pm.height = 5.5
	pm.radial_segments = 6
	post.mesh = pm
	post.material_override = dark
	_root.add_child(post)
	var base := _ground(SEARCH_AT.x, SEARCH_AT.z)
	post.global_position = base + Vector3(0, 2.75, 0)
	# Feed the light from the generator. Keep the whole run with the upgrade.
	var wire := ImmediateMesh.new()
	wire.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, dark)
	var top := base + Vector3.UP * 5.2
	for i in 13:
		var t := i / 12.0
		wire.surface_add_vertex((b.position + Vector3.UP * 0.8).lerp(top, t) - Vector3.UP * (2.8 * t * (1.0 - t)))
	wire.surface_end()
	var run := MeshInstance3D.new()
	run.mesh = wire
	run.visibility_range_end = 40
	run.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(run)
	var head := Node3D.new()
	_root.add_child(head)
	head.global_position = base + Vector3(0, 5.6, 0)
	if _prop("searchlight", Vector3(0, -0.1, 0), 180.0, head) == null:
		_box(head, Vector3(0, 0, -0.1), Vector3(0.5, 0.45, 0.6), paint)
	search = SpotLight3D.new()
	search.light_color = Color(1.0, 0.96, 0.85)
	search.light_energy = 14.0
	search.spot_range = 110.0
	search.spot_angle = 11.0
	search.spot_attenuation = 0.5
	search.shadow_enabled = true
	search.visible = false
	head.add_child(search)
	search.position = Vector3(0, 0.38, -0.3)
	if not _boosted:                                       # the floodlights get 60 % more, once
		_boosted = true
		for f in main.world.floodlights:
			f.light_energy *= 1.6

func _process(delta: float) -> void:
	if search != null:
		var on := Game.is_night()
		search.visible = on
		if on:
			_sweep += delta
			search.get_parent().rotation = Vector3(deg_to_rad(-7.0), sin(_sweep * 0.32) * deg_to_rad(38.0), 0)
	_flicker -= delta
	for f in flares:
		if f["t"] <= 0.0:
			continue
		f["t"] -= delta
		if f["t"] <= 0.0:
			_spend(flares.find(f))
		elif _flicker <= 0.0:
			f["light"].light_energy = 9.0 * randf_range(0.7, 1.25)
	if _flicker <= 0.0:
		_flicker = 0.06

func _physics_process(delta: float) -> void:
	if _wire_areas.is_empty():
		return
	_wire_t += delta
	if _wire_t < 0.5:
		return
	_wire_t = 0.0
	for a in _wire_areas:
		for m in a.get_overlapping_bodies():
			if is_instance_valid(m) and m.is_in_group("monster") and not m.dead:
				m.hit(WIRE_DPS * 0.5, null)

# ------------------------------------------------------------ test
func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _mob(kind: String, pos: Vector3) -> Node3D:
	var m: Node3D = main._spawn_monster(kind, pos)
	m.set_physics_process(false)             # it stays where it is
	return m

func _clear() -> void:
	for c in _root.get_children():
		c.queue_free()
	_built.clear()
	flares.clear()
	_wire_areas.clear()
	turret = null
	search = null
	generator = null

func selftest() -> void:
	var player = Game.player
	Game.defences = {}
	_clear()
	await _frames(2)
	print("[test] defences: nothing built yet; slow_at the gate = %.2f" % slow_at(Vector3(0, 0, -21)))
	var seen := []
	tripped.connect(func(at: Vector3) -> void: seen.append(at))
	# --- wire
	Items.give("def:wire")
	var parts := 0
	for c in _root.get_node("Wire").find_children("*", "MeshInstance3D", true, false):
		parts += 1
	print("[test] wire built: %d runs, %d pieces; slow in the wire %.2f, on the walkway %.2f, at the north walkway %.2f" % [_wire_areas.size(), parts, slow_at(Vector3(0, 0, -21)), slow_at(Vector3(2.4, 0, -21)), slow_at(Vector3(42, 0, 2.4))])
	var husk := _mob("husk", Vector3(0, 0, -21))
	var hp0: float = husk.hp
	await _frames(45)
	print("[test] a husk in the wire: hp %d -> %d (damaged: %s)" % [hp0, husk.hp, husk.hp < hp0])
	husk.hit(9999.0, null)
	# --- the gun
	Items.give("def:mg")
	print("[test] DShK at %s, muzzle %s, facing %s" % [turret.global_position, turret.muzzle_pos(), turret.barrel_dir()])
	var foe := _mob("husk", turret.global_position + Vector3(0.5, 0, -25))
	await _frames(3)
	var n := 0
	while not foe.dead and n < 12:
		turret.shoot(player, (foe.global_position + Vector3(0, 0.8, 0) - turret.muzzle_pos()).normalized())
		n += 1
		await _frames(1)
	print("[test] the DShK killed a husk in %d rounds: %s (heat %.2f)" % [n, foe.dead, turret.heat])
	for i in 40:
		turret.shoot(player, Vector3(0, 0.1, -1))
	var was_hot: bool = turret.hot
	for i in 40:
		turret._physics_process(0.1)
	print("[test] overheats after a long burst: %s; cooled again: %s (heat %.2f)" % [was_hot, not turret.hot, turret.heat])
	turret.mount(player)
	print("[test] mounted: %s, frozen %s, stands %.1f m behind the gun" % [turret.mounted, player.frozen, player.global_position.distance_to(turret.global_position)])
	turret.dismount()
	print("[test] left it: mounted %s, frozen %s, prompt '%s'" % [turret.mounted, player.frozen, turret.prompt()])
	# --- Tolik at night
	var minutes := Game.minutes
	Game.minutes = 60.0
	var tolik = main._npc(turret.TOLIK)
	var tolik_at: Vector3 = tolik.global_position
	tolik.set_physics_process(false)
	tolik.global_position = tolik_post()
	var target := _mob("husk", turret.global_position + Vector3(4, 0, -30))
	var shots0: int = turret.shots
	var t := 0.0
	while not target.dead and t < 12.0:
		await _frames(6)
		t += 0.1
	print("[test] Tolik at the gun at night: %s, %d rounds, target dead: %s after %.1f s" % [turret.manned_by_tolik() or target.dead, turret.shots - shots0, target.dead, t])
	Game.minutes = 12.0 * 60.0
	print("[test] by day he leaves it alone: %s" % (not turret.manned_by_tolik()))
	tolik.global_position = tolik_at
	tolik.set_physics_process(true)
	# --- flares
	Items.give("def:flares")
	for f in flares:
		var q := Vector2(f["at"].x, f["at"].z)
		var out := Vector2(maxf(maxf(WorldScript.YARD.position.x - q.x, 0.0), q.x - WorldScript.YARD.end.x), maxf(maxf(WorldScript.YARD.position.y - q.y, 0.0), q.y - WorldScript.YARD.end.y))
		print("[test]   flare set at %s: %d m outside the yard, open ground %s" % [f["at"], int(out.length()), _open(q)])
	var runner := _mob("dog", flares[0]["at"] + Vector3(0, 0, 8))
	await _frames(2)
	runner.global_position = flares[0]["at"] + Vector3(0.3, 0.2, 0)
	await _frames(4)
	print("[test] a dog trips flare 0: lit %s (%.0f s left, light %s), signals %d" % [flares[0]["t"] > 0.0, flares[0]["t"], flares[0]["light"].visible, seen.size()])
	var st := save_state()
	_spend(0)
	print("[test] flare 0 burnt out: spent %s, light %s; saved as %s" % [flares[0]["spent"], flares[0]["light"].visible, str(save_state())])
	runner.hit(9999.0, null)
	_clear()
	load_state(st)
	await _frames(1)
	print("[test] loaded again: %d flare sets, flare 0 spent %s, others fresh %s" % [flares.size(), flares[0]["spent"], not flares[1]["spent"]])
	Items.give("def:flares")
	print("[test] bought again: all rearmed %s (defences %s)" % [not flares[0]["spent"], Game.defences])
	# --- lights
	var lamp: float = main.world.floodlights[0].light_energy
	Items.give("def:lights")
	print("[test] generator at %s, searchlight %s; floodlight %.1f -> %.1f" % [generator.global_position, search != null, lamp, main.world.floodlights[0].light_energy])
	Game.minutes = 60.0
	await _frames(3)
	print("[test] searchlight on at night: %s; turns to %.1f deg" % [search.visible, rad_to_deg(search.get_parent().rotation.y)])
	Game.minutes = minutes
	# --- the save
	var built := _built.keys()
	var spent_keys := save_state()
	_clear()
	load_state(spent_keys)
	await _frames(1)
	print("[test] built from a save: %s -> %s; wire areas %d, turret %s, flares %d, searchlight %s" % [built, _built.keys(), _wire_areas.size(), turret != null, flares.size(), search != null])
