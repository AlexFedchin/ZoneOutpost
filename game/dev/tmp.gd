extends Node3D
func _ready():
	var out := "C:/Users/1/AppData/Local/Temp/claude/s/411794678023/scratchpad/"
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = 1; e.ambient_light_source = 2; e.ambient_light_color = Color.WHITE; we.environment = e; add_child(we)
	var cam := Camera3D.new(); cam.projection = 1; add_child(cam)
	var m: Node3D = load("res://assets/m/clipboard.glb").instantiate(); add_child(m)
	cam.size = 0.5; cam.position = Vector3(0, 1, 0); cam.rotation_degrees.x = -90
	for i in 8: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(out + "top_clip.jpg")
	m.free(); m = load("res://assets/m/pda.glb").instantiate(); add_child(m)
	cam.size = 2.2; cam.position = Vector3(0, 0.985, 3); cam.rotation = Vector3.ZERO
	for i in 8: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(out + "top_pda.jpg")
	# surface depth of the pda screen
	var mi: MeshInstance3D = m.find_children("*","MeshInstance3D",true,false)[0]
	var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[0]
	var zs := {}
	for p in v:
		var w := mi.global_transform * p
		if absf(w.x) < 0.5 and w.z > 0 and w.y > 0.4: zs[snappedf(w.z, 0.005)] = zs.get(snappedf(w.z, 0.005), 0) + 1
	print("zs ", zs)
	get_tree().quit()
