class_name Kit
extends RefCounted
## Loads the Sketchfab models from assets/m and draws them in batches.
##   var it := Kit.item("bench", {"size": 2.1, "axis": "z"})
##   Kit.add(it, Transform3D(...)); ...; Kit.flush(parent)
## An item stands on its origin. Copies are drawn as MultiMeshes per 32 m cell,
## so far-off cells are culled, faded out and drawn with simpler meshes.

const CELL := 32.0
## Models that are a whole pack in one mesh: the triangles kept (between two x, the model's own). The cattail pack
## has a comb of bare straight stalks beside its cattails, which stood in the bog like fence stakes.
const TRIM := {"cattail": Vector2(-110.0, 200.0)}
static var _items := {}
static var _batches := {}
static var _mats := {}
static var _shaders := {}
static var _noise: Texture2D
static var low_shadows := true     # grass and small plants cast shadows too (High and Ultra)
static var detail := 1.0          # scales draw distances (graphics settings)

static var cuts := {}                # building label -> its wall materials that windows can be cut through (cut.gdshaderinc)

## A wall material that can be opened for the windows of `label`: `src` (a world-triplanar Game.mat) looks the same.
## `rooms` (from world.gd): to_local, floor_h, floor_y make the window holes show dim rooms (windows.gdshader).
static func cut_wall(label: String, src: Material, rooms := {}) -> Material:
	var sm := src as ShaderMaterial          # Game.mat's anti-tiling walls (shaders/triplanar.gdshader)
	var b := src as BaseMaterial3D
	if sm == null and (b == null or not b.uv1_world_triplanar):
		return src
	if sm != null and sm.shader.resource_path != "res://shaders/triplanar.gdshader":
		return src
	var m := ShaderMaterial.new()
	if rooms.is_empty():
		m.shader = load("res://shaders/wall_cut.gdshader")
	else:
		m.shader = load("res://shaders/windows.gdshader")
		m.set_shader_parameter("rooms", true)
		m.set_shader_parameter("noise_tex", noise())
		for k in rooms:
			m.set_shader_parameter(k, rooms[k])
	if sm != null:
		for k in ["albedo_tex", "normal_tex", "rough_tex", "tint", "turn"]:
			m.set_shader_parameter(k, sm.get_shader_parameter(k))
		m.set_shader_parameter("uv_scale", Vector3.ONE * float(sm.get_shader_parameter("scale")))
	else:
		m.set_shader_parameter("albedo_tex", b.albedo_texture)
		m.set_shader_parameter("normal_tex", b.normal_texture)
		m.set_shader_parameter("rough_tex", b.roughness_texture)
		m.set_shader_parameter("tint", b.albedo_color)
		m.set_shader_parameter("uv_scale", b.uv1_scale)
	cut_reg(label, m)
	return m

static func cut_reg(label: String, m: ShaderMaterial) -> void:
	if not cuts.has(label):
		cuts[label] = []
	cuts[label].append(m)

static func has(name: String) -> bool:
	return ResourceLoader.exists("res://assets/m/%s.glb" % name)

## opts: size (metres along axis), axis "x"/"y"/"z", yaw (degrees), pick (node
## name part), skip (array of name parts), rust/moss/dirt/sat/bright, glass (shiny, like a pane), sway, stuck (rust and dirt go with the model:
## for things that move),
## twosided, low (how much of the height is solid, for World.put),
## range (draw distance), shadow, rot (Euler degrees, to stand a model up)
static func item(name: String, opts := {}) -> Dictionary:
	var key := name + str(opts)
	if _items.has(key):
		return _items[key]
	var it := {"key": key, "parts": [], "size": Vector3.ONE, "opts": opts, "ok": false}
	_items[key] = it
	if not has(name):
		return it
	var root: Node3D = (load("res://assets/m/%s.glb" % name) as PackedScene).instantiate()
	var found := []
	_collect(root, Transform3D(), "", opts, found)
	if found.is_empty():
		root.free()
		return it
	if opts.has("cz"):             # several copies side by side in one model: those between two z
		var cut: Vector2 = opts["cz"]
		found = found.filter(func(e: Array) -> bool:
			var mid: float = ((e[1] as Transform3D) * (e[0] as Mesh).get_aabb()).get_center().z
			return mid > cut.x and mid < cut.y)
	var trim = opts.get("keep_x", TRIM.get(name))
	if trim != null:               # one mesh holding several plants: only the triangles between two x (the model's own)
		for f in found:
			f[0] = _keep_x(f[0], f[1], trim)
	var pre := Basis.from_euler(Vector3(opts.get("rot", Vector3.ZERO)) * PI / 180.0)
	pre = Basis(Vector3.UP, deg_to_rad(opts.get("yaw", 0.0))) * pre
	var bb := AABB()
	for i in found.size():
		var b := bounds(found[i][0], Transform3D(pre, Vector3.ZERO) * (found[i][1] as Transform3D))
		bb = b if i == 0 else bb.merge(b)
	var s := 1.0
	if opts.has("size"):
		var ax := {"x": 0, "y": 1, "z": 2}[opts.get("axis", "y")] as int
		s = float(opts["size"]) / maxf(0.0001, bb.size[ax])
	var norm := Transform3D(pre * s, -Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) * s)
	if opts.get("raw", false):
		norm = Transform3D(pre, Vector3.ZERO)
		# centre on the pole, not on its arms
		var f0: AABB = (found[0][1] as Transform3D) * (found[0][0] as Mesh).get_aabb()
		norm.origin = -_foot(found[0][0], found[0][1], f0.position.y)
	norm.origin.y -= float(opts.get("sink", 0.0))
	for f in found:
		var mesh: Mesh = f[0]
		for si in mesh.get_surface_count():
			var m: Material = f[2].get_surface_override_material(si)
			if m == null:
				m = mesh.surface_get_material(si)
			mesh.surface_set_material(si, weather(m, opts))
		it["parts"].append([mesh, norm * (f[1] as Transform3D)])
	it["size"] = bb.size * s
	it["ok"] = true
	root.free()
	return it

## A copy of a mesh with only the triangles whose middle lies between two x (in xf's space).
static func _keep_x(src: Mesh, xf: Transform3D, r: Vector2) -> Mesh:
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var a := src.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var used := {}
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var mx := (xf * v[idx[t]] + xf * v[idx[t + 1]] + xf * v[idx[t + 2]]).x / 3.0
			if mx > r.x and mx < r.y:
				for j in 3:
					keep.append(idx[t + j])
					used[idx[t + j]] = true
		if keep.is_empty():
			continue
		# squeeze out the vertices no triangle uses (the bounds are taken from the vertices)
		var remap := {}
		var order: Array = used.keys()
		order.sort()
		for i in order.size():
			remap[order[i]] = i
		for k in Mesh.ARRAY_MAX:
			if k == Mesh.ARRAY_INDEX or a[k] == null:
				continue
			var per: int = a[k].size() / v.size()          # (tangents: 4 numbers a vertex)
			var arr = a[k].duplicate()
			arr.resize(order.size() * per)
			for i in order.size():
				for j in per:
					arr[i * per + j] = a[k][int(order[i]) * per + j]
			a[k] = arr
		for i in keep.size():
			keep[i] = remap[keep[i]]
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(si))
	return out

## Middle of the lowest part of a mesh (where a post meets the ground).
static func _foot(mesh: Mesh, xf: Transform3D, low: float) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for v in (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		var w: Vector3 = xf * v
		if w.y < low + 0.3:
			sum += w
			n += 1
	return Vector3(sum.x / maxi(1, n), low, sum.z / maxi(1, n))

## Exact bounds of a transformed mesh (turning its box would inflate it).
static func bounds(mesh: Mesh, xf: Transform3D) -> AABB:
	var out := AABB()
	for s in mesh.get_surface_count():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = xf * (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, a)
		out = am.get_aabb() if s == 0 else out.merge(am.get_aabb())
	return out

static func _collect(n: Node, xf: Transform3D, path: String, opts: Dictionary, out: Array) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	var p := path + "/" + n.name
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var keep := true
		if opts.has("pick") and not p.contains(opts["pick"]):
			keep = false
		for s in opts.get("skip", []):
			if p.contains(s):
				keep = false
		if keep:
			out.append([(n as MeshInstance3D).mesh, t, n])
	for c in n.get_children():
		_collect(c, t, p, opts, out)

static func noise() -> Texture2D:
	if _noise == null:
		var f := FastNoiseLite.new()
		f.seed = 86
		f.frequency = 0.012
		f.fractal_octaves = 5
		var img := f.get_seamless_image(512, 512)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise

static func _shader(defs: Array, cull: String) -> Shader:
	var k := str(defs) + cull
	if not _shaders.has(k):
		var sh := Shader.new()
		var code := (load("res://shaders/weathered.gdshader") as Shader).code
		var d := ""
		for x in defs:
			d += "#define %s\n" % x
		sh.code = code.replace("CULL_MODE;", cull + ";").replace("//DEFINES", d)
		_shaders[k] = sh
	return _shaders[k]

## Glass by its look or its name: see-through and untextured, or called so.
static func _glassy(b: BaseMaterial3D) -> bool:
	var n := b.resource_name.to_lower()
	for w in ["glass", "window", "windshield", "windscreen", "lens", "стекл", "steklo", "okno"]:
		if w in n:
			return true
	return b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and b.albedo_texture == null

## The weathered version of an imported material.
static func weather(src: Material, opts := {}, facade := false) -> Material:
	if src is ShaderMaterial:
		return src
	var key := "%s|%s" % [src.get_instance_id() if src else 0, str(opts)]
	if not facade and _mats.has(key):
		return _mats[key]
	var b := src as BaseMaterial3D
	if b == null:
		b = StandardMaterial3D.new()
	var defs := []
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and b.albedo_texture:
		defs.append("SCISSOR")
	if facade:
		defs.append("FACADE")
	if opts.get("loose", false):
		defs.append("PAPER")
	if opts.get("sway", false):
		defs.append("SWAY")
	if opts.has("fade"):
		defs.append("FADE")
	if opts.get("grass", false):
		defs.append("GRASS")
	if opts.get("stuck", false):
		defs.append("OBJECT")
	var m := ShaderMaterial.new()
	m.shader = _shader(defs, "cull_disabled" if opts.get("twosided", false) or b.cull_mode == BaseMaterial3D.CULL_DISABLED or "SCISSOR" in defs else "cull_back")
	m.set_shader_parameter("albedo_tex", b.albedo_texture)
	var col := b.albedo_color
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		col.a = 1.0
	col *= opts.get("tint", Color.WHITE) as Color
	if facade and b.albedo_texture == null and col.get_luminance() > 0.5:
		col = Color(0.05, 0.055, 0.06)      # untextured white panes: dark, dirty glass
	m.set_shader_parameter("albedo", col)
	if b.normal_enabled and b.normal_texture and not opts.get("no_normal", false):
		m.set_shader_parameter("normal_tex", b.normal_texture)
	if b.roughness_texture:
		m.set_shader_parameter("rough_tex", b.roughness_texture)
	m.set_shader_parameter("rough", maxf(b.roughness, 0.75))
	m.set_shader_parameter("metal", minf(b.metallic, 0.4) if b.metallic_texture == null else 0.15)
	m.set_shader_parameter("noise_tex", noise())
	m.set_shader_parameter("rust_tex", Game.tex("res://assets/tex/Rust009_Color.jpg"))
	for k in ["rust", "moss", "dirt", "sat", "bright"]:
		if opts.has(k):
			m.set_shader_parameter(k, opts[k])
	if not facade and (_glassy(b) or opts.get("glass", false)):            # car windows, bottles and the like: no rust on glass
		m.set_shader_parameter("window_pane", true)
		m.set_shader_parameter("rust", 0.0)
	if opts.has("fade"):
		m.set_shader_parameter("fade_r", opts["fade"])
	_mats[key] = m
	return m

static func add(it: Dictionary, xf: Transform3D) -> void:
	if not it["ok"]:
		return
	var cell: float = it["opts"].get("cell", CELL)
	var c := Vector2i(floori(xf.origin.x / cell), floori(xf.origin.z / cell))
	var k := "%s@%s" % [it["key"], c]
	if not _batches.has(k):
		_batches[k] = {"it": it, "xf": [] as Array[Transform3D]}
	_batches[k]["xf"].append(xf)

static func place(it: Dictionary, pos: Vector3, yaw_deg := 0.0, scale := 1.0, tilt := Vector3.ZERO) -> Transform3D:
	var bs := Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis.from_euler(tilt)
	var xf := Transform3D(bs.scaled_local(Vector3.ONE * scale), pos)
	add(it, xf)
	return xf

static func flush(parent: Node3D) -> void:
	for k in _batches:
		var it: Dictionary = _batches[k]["it"]
		var xfs: Array = _batches[k]["xf"]
		var o: Dictionary = it["opts"]
		var origin := Vector3.ZERO
		for x in xfs:
			origin += x.origin
		origin /= xfs.size()
		var sz: float = (it["size"] as Vector3).length()
		var dist: float = o.get("range", clampf(sz * 40.0, 35.0, 600.0))
		for p in it["parts"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = o.has("fade")
			mm.mesh = p[0]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				var t: Transform3D = xfs[i] * p[1]
				t.origin -= origin
				mm.set_instance_transform(i, t)
				if mm.use_custom_data:      # where the plant stands: the shader fades each one by its own distance
					mm.set_instance_custom_data(i, Color(xfs[i].origin.x, xfs[i].origin.y, xfs[i].origin.z))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = origin
			mi.set_meta("range", float(o["fade"]) if o.has("fade") else dist)
			mi.set_meta("soft", 8.0 if o.has("fade") or o.get("from", 0.0) > 0.0 else 0.0)
			if o.has("fade"):
				mi.lod_bias = 4.0             # no visible thinning before it fades
			mi.add_to_group("kit")
			mi.set_meta("from", float(o.get("from", 0.0)))
			mi.set_meta("pad", float(o.get("cell", CELL)) * 0.72)
			fit_range(mi)
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC if o.get("gi", sz > 3.0) else GeometryInstance3D.GI_MODE_DISABLED
			if not o.get("shadow", sz > 0.6):  # small things cast none, grass only on the better settings
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if sz < 3.0:
					mi.set_meta("low", true)
					if o.get("grass", false):
						mi.set_meta("grass", true)
					fit_shadow(mi)
			parent.add_child(mi)
	_batches.clear()

## Grass and small plants: shadows or not, by the graphics settings.
static func fit_shadow(mi: GeometryInstance3D) -> void:
	if mi.get_meta("low", false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if low_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Draw distances follow the graphics settings.
static func fit_range(mi: GeometryInstance3D) -> void:
	var r: float = mi.get_meta("range")
	var from: float = mi.get_meta("from")
	var soft: float = mi.get_meta("soft", 0.0)
	mi.visibility_range_end = r * detail + float(mi.get_meta("pad")) + soft if r < 600.0 else 0.0
	# trees.gd's two versions overlap a little: the shaders dissolve one into the other
	mi.visibility_range_begin = maxf(0.0, from * detail - float(mi.get_meta("pad")) - soft) if from > 0.0 else 0.0

static func reset() -> void:
	_batches.clear()

static func cloth(dye: Color, travel: float, roof := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cloth.gdshader")
	mat.set_shader_parameter("grain", noise())
	mat.set_shader_parameter("dye", Vector3(dye.r, dye.g, dye.b))
	mat.set_shader_parameter("travel", travel)
	mat.set_shader_parameter("roof", roof)
	return mat
