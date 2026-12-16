extends Node3D
## The bunker's steel double door. It swings open for people and shuts behind
## them. Not part of the navigation mesh: the way through is always there.

const OPEN := 1.9              # radians
var _leaves: Array = []
var _k := 0.0
var _was_open := false

func _ready() -> void:
	for side in [-1.0, 1.0]:
		var hinge := AnimatableBody3D.new()
		hinge.sync_to_physics = false
		hinge.collision_layer = Game.LAYER_WORLD
		hinge.collision_mask = 0
		hinge.position = Vector3(0, 0, side * 1.0)
		add_child(hinge)
		var it := Kit.item("bunkerdoor", {"size": 2.26, "axis": "y", "dirt": 0.9, "sat": 0.3, "bright": 0.5, "rust": 0.5, "moss": 0.1, "stuck": true})
		var sz: Vector3 = it["size"] if it["ok"] else Vector3(1, 2.26, 0.3)
		var thin_x := sz.x < sz.z           # which way the model is flat
		var wide := maxf(sz.x, sz.z)
		for p in it["parts"]:
			var mi := MeshInstance3D.new()
			mi.mesh = p[0]
			# flat side towards the yard (+X), as wide as half the doorway
			mi.transform = Transform3D(Basis.from_scale(Vector3(0.55, 1, 1.0 / wide)) * Basis(Vector3.UP, (0.0 if thin_x else PI * 0.5)), Vector3(0, 0, -side * 0.5)) * (p[1] as Transform3D)
			hinge.add_child(mi)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(0.16, 2.26, 1.0)
		cs.shape = b
		cs.position = Vector3(0, 1.13, -side * 0.5)
		hinge.add_child(cs)
		_leaves.append([hinge, side])

func _physics_process(delta: float) -> void:
	var broken := Game.base_hp <= 0.0          # torn open by the mutants: it hangs open until mended
	for l in _leaves:
		l[0].collision_layer = 0 if broken else Game.LAYER_WORLD
	var want := broken
	var here := global_position + Vector3(-0.6, 0, 0)
	for p in [Game.player] + Game.npcs:
		if p and is_instance_valid(p) and p.global_position.distance_to(here) < 3.0:
			want = true
			break
	if want != _was_open:
		_was_open = want
		Sfx.at("door_heavy_open" if want else "door_metal", global_position + Vector3(0, 1.2, 0), -3.0 if want else -2.0, 6.0, 0.06)
	_k = move_toward(_k, 1.0 if want else 0.0, delta * (1.6 if want else 1.0))
	var a := smoothstep(0.0, 1.0, _k) * OPEN
	for l in _leaves:
		l[0].rotation.y = -float(l[1]) * a
