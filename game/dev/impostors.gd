extends Node
## Photographs every tree in trees.gd from eight sides, colour and surface
## direction (run by dev/models/impostors.py).
const PX := 1024
const CELL := 256
func _ready() -> void:
	_run()

func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(PX, PX)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 200.0
	vp.add_child(cam)
	cam.current = true
	for k in Trees.KINDS:
		var it := Trees.near(k)
		if not it["ok"]:
			print("[impostor] no model for ", k)
			continue
		var s := Trees.frame(it)
		cam.size = s
		for pass_ in ["a", "n"]:
			var holder := Node3D.new()
			vp.add_child(holder)
			for p in it["parts"]:
				var mi := MeshInstance3D.new()
				mi.mesh = p[0]
				mi.transform = p[1]
				mi.lod_bias = 100.0
				for si in (p[0] as Mesh).get_surface_count():
					mi.set_surface_override_material(si, _paint((p[0] as Mesh).surface_get_material(si), pass_))
				holder.add_child(mi)
			var atlas := Image.create(CELL * 4, CELL * 2, false, Image.FORMAT_RGBA8)
			for i in 8:
				var an := i * TAU / 8.0
				cam.position = Vector3(sin(an) * 60.0, s * 0.5, cos(an) * 60.0)
				cam.rotation = Vector3(0, an, 0)
				for f in 3:
					await RenderingServer.frame_post_draw
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				img.save_png(out.path_join("%s_%s_%d.png" % [k, pass_, i]))
			holder.queue_free()
			await get_tree().process_frame
		print("[impostor] ", k, " ", snappedf(s, 0.1), " m")
	get_tree().quit()

func _paint(src: Material, pass_: String) -> ShaderMaterial:
	var w := src as ShaderMaterial
	var cut := w.shader.code.contains("#define SCISSOR")
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float bright = 1.0;
uniform float sat = 0.8;
void fragment() {
	vec4 t = texture(albedo_tex, UV) * albedo;
	%s
	%s
}""" % ["if (t.a < 0.4) discard;" if cut else "", "vec3 c = t.rgb * bright; ALBEDO = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, sat);" if pass_ == "a" else "ALBEDO = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz * 0.5 + 0.5;"]
	for p in ["albedo_tex", "albedo", "bright", "sat"]:
		var v = w.get_shader_parameter(p)
		if v != null:
			m.set_shader_parameter(p, v)
	return m
