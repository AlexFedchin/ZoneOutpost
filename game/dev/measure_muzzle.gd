extends Node
## Where the DShK's barrel ends, in the gun node's frame (turret.gd). Run hidden: it reads meshes back from the GPU.

func _ready() -> void:
	var opts: Dictionary = load("res://scripts/turret.gd").MODEL
	var it := Kit.item("dshk", opts)
	var xf := Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.27, 0))     # as turret.gd places the model
	var pts := PackedVector3Array()
	for p in it["parts"]:
		var mesh: Mesh = p[0]
		for s in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				pts.append(xf * ((p[1] as Transform3D) * v))
	var lo := INF
	for v in pts:
		lo = minf(lo, v.z)
	var sum := Vector3.ZERO
	var n := 0
	for v in pts:
		if v.z < lo + 0.03:
			sum += v
			n += 1
	print("[muzzle] tip z %.3f, centre of the last 3 cm: %s (%d vertices)" % [lo, sum / maxi(1, n), n])
	get_tree().quit()
