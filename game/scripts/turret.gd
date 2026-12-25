extends StaticBody3D
## The DShK on its tripod at the north gate. E to man it: the view is locked to
## the gun, the mouse turns it, the left button fires, it overheats after four
## seconds of fire. At night, when you are not on it, Tolik mans it himself.

signal fired(by: Node)

const SENS := 0.0022
const YAW_MAX := deg_to_rad(70.0)
const PITCH_MIN := deg_to_rad(-10.0)
const PITCH_MAX := deg_to_rad(25.0)
const DAMAGE := 110.0
const CD := 0.11
const HEAT_UP := 0.25                  # per second of fire: full after 4 s
const HEAT_DOWN := 1.0 / 3.0           # and cool again in 3 s
const REACH := 70.0
const GUN_AT := 1.27                   # height of the pivot over the ground
const BEHIND := 1.2                    # where you stand, behind the gun
const TOLIK := "Tolik 'Mute'"
const MODEL := {"dirt": 0.35, "moss": 0.0, "stuck": true}       # Kit options (defences.gd loads it with the world)

var main: Node
var yaw := 0.0                         # from straight out of the gate (north), radians
var pitch := 0.0
var heat := 0.0
var hot := false                       # overheated: locked until it has cooled
var mounted := false
var shots := 0
var _cd := 0.0
var _kick := 0.0
var _since := 0
var _pivot: Node3D
var _gun: Node3D
var _muzzle: Node3D
var _flash: Node3D
var _light: OmniLight3D
var _ui: CanvasLayer
var _readout: Control
var _burst := 0
var _pause := 0.0
var _look := 0.0
var _foe: Node3D

func _ready() -> void:
	collision_layer = Game.LAYER_WORLD
	collision_mask = 0
	add_to_group("turret")
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.9, 1.3, 1.0)
	cs.shape = sh
	cs.position.y = 0.65
	add_child(cs)
	_tripod()
	_pivot = Node3D.new()
	_pivot.position.y = GUN_AT
	add_child(_pivot)
	_gun = Node3D.new()
	_pivot.add_child(_gun)
	var it := Kit.item("dshk", MODEL)
	if it["ok"]:
		var m := Node3D.new()
		for p in it["parts"]:
			var mi := MeshInstance3D.new()
			mi.mesh = p[0]
			mi.transform = p[1]
			m.add_child(mi)
		m.rotation.y = PI                         # the model's barrel is its +Z
		m.position.y = -0.27
		_gun.add_child(m)
	else:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, 0.2, 1.6)
		b.mesh = bm
		b.material_override = Game.mat("Metal032", 0.5, Color(0.24, 0.24, 0.19))
		_gun.add_child(b)
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0.14, 0.067, -1.0)      # the barrel's end (measured: python dev/hidden.py engine:res://dev/measure_muzzle.tscn)
	_gun.add_child(_muzzle)
	_flash = Fx.make_flash(2.2)
	_flash.visible = false
	_muzzle.add_child(_flash)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.75, 0.4)
	_light.omni_range = 16.0
	_light.light_energy = 0.0
	_muzzle.add_child(_light)

## Three legs and a post, steel and a little rusty.
func _tripod() -> void:
	var steel := Game.mat("Metal032", 0.5, Color(0.33, 0.31, 0.24))
	var post := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.055
	cm.height = 1.05
	cm.radial_segments = 8
	post.mesh = cm
	post.material_override = steel
	post.position.y = 0.55
	add_child(post)
	var cap := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.26, 0.1, 0.26)
	cap.mesh = bm
	cap.material_override = steel
	cap.position.y = 1.08
	add_child(cap)
	for i in 3:
		var a := TAU * i / 3.0 + PI
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.03
		lm.bottom_radius = 0.03
		lm.height = 1.25
		lm.radial_segments = 6
		leg.mesh = lm
		leg.material_override = steel
		var dir := Vector3(sin(a), 0, cos(a))
		leg.position = dir * 0.36 + Vector3(0, 0.53, 0)
		leg.look_at_from_position(leg.position, leg.position + Vector3(0, 1, 0) - dir * 0.5, Vector3.UP)
		leg.rotate_object_local(Vector3.RIGHT, -PI / 2.0)
		add_child(leg)

# ------------------------------------------------------------ the gun
func prompt() -> String:
	return tr("Leave the DShK") if mounted else tr("Man the DShK")

func interact(player) -> void:
	if mounted:
		dismount()
	else:
		mount(player)

func muzzle_pos() -> Vector3:
	return _muzzle.global_position

## Where the gun's barrel is pointing.
func barrel_dir() -> Vector3:
	return -_gun.global_transform.basis.z

## Where you stand while you are on it.
func stand_pos() -> Vector3:
	return global_position + Basis(Vector3.UP, yaw) * Vector3(0, 0, BEHIND)

func mount(player) -> void:
	if mounted or player == null or player.dead or player.frozen:
		return
	mounted = true
	_since = Time.get_ticks_msec()
	player.frozen = true
	player.gun.visible = false
	player.velocity = Vector3.ZERO
	_burst = 0
	_aim(0.0, 0.0)
	_place(player)
	_make_ui()
	Sfx.at("door_metal", global_position, -6.0, 4.0)

func dismount() -> void:
	if not mounted:
		return
	mounted = false
	var p = Game.player
	if p:
		p.frozen = false
		p.gun.visible = true
		p.cam.rotation.x = 0.0
	if _ui:
		_ui.queue_free()
		_ui = null

func _place(p) -> void:
	p.global_position = stand_pos()
	p.rotation.y = yaw
	p.cam.rotation.x = pitch + _kick

func _aim(y: float, pt: float) -> void:
	yaw = clampf(y, -YAW_MAX, YAW_MAX)
	pitch = clampf(pt, PITCH_MIN, PITCH_MAX)
	_pivot.rotation.y = yaw
	_gun.rotation.x = pitch

func _unhandled_input(e: InputEvent) -> void:
	if not mounted:
		return
	var p = Game.player
	if p == null:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var turn: float = SENS * Settings.mouse
		_aim(yaw - e.relative.x * turn, pitch - e.relative.y * turn)
		get_viewport().set_input_as_handled()
	elif (e.is_action_pressed("interact") or e.is_action_pressed("jump")) and Time.get_ticks_msec() - _since > 300:
		dismount()
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	_cd = maxf(0.0, _cd - delta)
	_kick = lerpf(_kick, 0.0, clampf(delta * 9.0, 0.0, 1.0))
	_light.light_energy = maxf(0.0, _light.light_energy - delta * 120.0)
	if heat > 0.0 and _cd <= 0.0:
		heat = maxf(0.0, heat - HEAT_DOWN * delta)
		if heat <= 0.0:
			hot = false
	if mounted:
		_driven(delta)
	else:
		_auto(delta)

func _driven(delta: float) -> void:
	var p = Game.player
	if p == null or p.dead:
		dismount()
		return
	if main != null and main.hud.bag.is_open():
		return               # (the pack is open: wait)
	if not p.frozen:
		dismount()           # somebody else let go of you
		return
	_place(p)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_action_pressed("fire") and not hot and _cd <= 0.0:
		var from: Vector3 = p.cam.global_position
		var fwd: Vector3 = -p.cam.global_transform.basis.z
		var q := PhysicsRayQueryParameters3D.create(from, from + fwd * 220.0, Game.LAYER_WORLD | Game.LAYER_MONSTER, [p.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var aim: Vector3 = hit.position if hit else from + fwd * 220.0
		shoot(p, (aim - muzzle_pos()).normalized())
		_kick += 0.011
		if "_shake" in p:
			p._shake = minf(1.6, p._shake + 0.45)
	p.cam.rotation.x = pitch + _kick
	if _readout:
		_readout.queue_redraw()

## Tolik at night: the nearest mutant in the arc, in bursts.
func _auto(delta: float) -> void:
	if not manned_by_tolik():
		_burst = 0
		_foe = null
		return
	_look -= delta
	if _look <= 0.0 or _foe == null or not is_instance_valid(_foe) or _foe.dead:
		_look = 0.3
		_foe = _find_foe()
	if _foe == null:
		_burst = 0
		_aim(move_toward(yaw, 0.0, delta * 0.6), move_toward(pitch, 0.0, delta * 0.6))
		return
	var to: Vector3 = _foe.global_position + Vector3(0, 0.8, 0) - _pivot.global_position
	var want_yaw := atan2(-to.x, -to.z)
	var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
	var step := delta * 2.6
	_aim(move_toward(yaw, clampf(want_yaw, -YAW_MAX, YAW_MAX), step), move_toward(pitch, clampf(want_pitch, PITCH_MIN, PITCH_MAX), step))
	_pause -= delta
	var tolik = _tolik()
	if _burst <= 0:
		if _pause <= 0.0 and absf(yaw - want_yaw) < 0.06 and absf(pitch - want_pitch) < 0.08:
			_burst = randi_range(6, 10)
		return
	if _cd > 0.0 or hot:
		return
	var spread := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.012
	shoot(tolik, ((_foe.global_position + Vector3(0, 0.8, 0) - muzzle_pos()).normalized() + spread).normalized())
	_burst -= 1
	if _burst <= 0:
		_pause = randf_range(0.9, 1.7)

func _tolik():
	if main == null:
		return null
	return main._npc(TOLIK)

## Night, nobody on the gun, and Tolik alive and standing by it.
func manned_by_tolik() -> bool:
	if mounted or not Game.is_night():
		return false
	var t = _tolik()
	if t == null or not t.alive or ("downed" in t and t.downed):
		return false
	return t.global_position.distance_to(global_position) < 14.0

func _find_foe() -> Node3D:
	var best: Node3D = null
	var bd := REACH
	for m in Game.monsters:
		if not is_instance_valid(m) or m.dead:
			continue
		var to: Vector3 = m.global_position + Vector3(0, 0.8, 0) - _pivot.global_position
		var d := to.length()
		if d >= bd:
			continue
		if absf(atan2(-to.x, -to.z)) > YAW_MAX:
			continue
		var pt := atan2(to.y, Vector2(to.x, to.z).length())
		if pt < PITCH_MIN or pt > PITCH_MAX:
			continue
		var q := PhysicsRayQueryParameters3D.create(_pivot.global_position, m.global_position + Vector3(0, 0.8, 0), Game.LAYER_WORLD)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		best = m
		bd = d
	return best

## One round of 12.7 mm along `dir` from the muzzle. It goes through the first mutants.
func shoot(by: Node, dir: Vector3) -> void:
	_cd = CD
	heat = minf(1.0, heat + CD * HEAT_UP)
	if heat >= 1.0:
		hot = true
		Sfx.at("imp_metal", muzzle_pos(), -8.0, 6.0, 0.1, 0.6)
	shots += 1
	fired.emit(by)
	var from := muzzle_pos()
	Sfx.at("dshk", from, -2.0, 60.0, 0.04)
	if _flash:
		Fx.fire_flash(_flash, 2.2)
		_light.light_energy = 9.0
	var skip: Array[RID] = [get_rid()]
	if Game.player:
		skip.append(Game.player.get_rid())
	var dmg := DAMAGE
	var end := from + dir * 200.0
	for through in 3:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 200.0, Game.LAYER_WORLD | Game.LAYER_MONSTER, skip)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit:
			break
		end = hit.position
		if not hit.collider.is_in_group("monster"):
			if main:
				main.bullet_hit(hit, dir)
			break
		hit.collider.hit(dmg, by, hit.position, dir)
		skip.append(hit.collider.get_rid())
		dmg *= 0.6
		from = hit.position + dir * 0.05
	if shots % 2 == 0:
		Fx.now.tracer(muzzle_pos(), end, 1.0)
	get_tree().call_group("monster", "hear_shot", global_position, 90.0)

# ------------------------------------------------------------ what you see
func _make_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 6
	add_child(_ui)
	_readout = Readout.new()
	_readout.turret = self
	_readout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_readout)

class Readout extends Control:
	var turret
	func _draw() -> void:
		var f := PropUi.font("mono")
		var c := size * 0.5
		var col := Color(1.0, 0.76, 0.33, 0.85) if not turret.hot else Color(0.86, 0.33, 0.22, 0.9)
		draw_arc(c, 14.0, 0.0, TAU, 28, col, 2.0)
		draw_circle(c, 1.8, col)
		var w := 280.0
		var at := Vector2(c.x - w * 0.5, size.y - 96.0)
		draw_string(f, at + Vector2(0, -8), "DShK 12.7", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.86, 0.83, 0.73))
		draw_string(f, at + Vector2(0, -8), tr("OVERHEATED") if turret.hot else tr("HEAT"), HORIZONTAL_ALIGNMENT_RIGHT, w, 20, col)
		draw_rect(Rect2(at, Vector2(w, 12)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(at + Vector2.ONE, Vector2((w - 2.0) * turret.heat, 10)), col)
		draw_string(f, at + Vector2(0, 40), tr("Mouse turns it   Fire shoots   E leaves"), HORIZONTAL_ALIGNMENT_CENTER, w, 17, Color(0.86, 0.83, 0.73, 0.6))
