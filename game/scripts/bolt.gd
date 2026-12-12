class_name Bolt
extends RigidBody3D
## A steel bolt, thrown to see where the anomalies are. It bounces and clinks, sets off
## whatever it touches, and is gone after half a minute.

const LAYER := 32                # its own layer: only anomalies look for it
const LIFE := 30.0

var _clink := 0.0
var _poked := false              # it has set off an anomaly already

## Throw one from `from` (the camera) along `dir`.
static func throw(from: Node3D, parent: Node, dir: Vector3, carry := Vector3.ZERO) -> Bolt:
	var b := Bolt.new()
	parent.add_child(b)
	b.global_position = from.global_position + dir * 0.5
	b.linear_velocity = dir * 13.0 + Vector3(0, 1.6, 0) + carry * 0.5
	b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	return b

func _ready() -> void:
	add_to_group("bolt")
	collision_layer = LAYER
	collision_mask = Game.LAYER_WORLD
	mass = 0.08
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 3
	linear_damp = 0.05
	angular_damp = 0.6
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.5
	pm.friction = 0.6
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.025
	cs.shape = sh
	add_child(cs)
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.011
	shaft.bottom_radius = 0.011
	shaft.height = 0.05
	shaft.radial_segments = 8
	shaft.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = shaft
	mi.material_override = _steel()
	add_child(mi)
	var head := CylinderMesh.new()
	head.top_radius = 0.02
	head.bottom_radius = 0.02
	head.height = 0.014
	head.radial_segments = 6
	head.rings = 1
	var hi := MeshInstance3D.new()
	hi.mesh = head
	hi.material_override = _steel()
	hi.position.y = 0.03
	add_child(hi)
	body_entered.connect(_on_hit)
	get_tree().create_timer(LIFE, false).timeout.connect(queue_free)

static var _mat: StandardMaterial3D

static func _steel() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.5, 0.5, 0.52)
		_mat.metallic = 0.9
		_mat.roughness = 0.4
	return _mat

func _on_hit(_b: Node) -> void:
	if _clink > 0.0 or linear_velocity.length() < 1.0:
		return
	_clink = 0.12
	Sfx.at("bolt_hit", global_position, -6.0, 6.0, 0.15)

func _physics_process(delta: float) -> void:
	_clink = maxf(0.0, _clink - delta)
	if _poked:
		return
	for a in get_tree().get_nodes_in_group("anomaly"):
		var d: Vector3 = global_position - a.global_position
		if absf(d.y) < 2.5 and Vector2(d.x, d.z).length() < a.r and a.poke(self):
			_poked = true
			return
