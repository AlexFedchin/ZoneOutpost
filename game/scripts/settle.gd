class_name Settle
## Dirt and dry leaves heaped around things that have stood on the ground for years.
## Each object gets a Decal a little bigger than its footprint, baked as dirt with dry leaf litter,
## thick against the object and breaking up into single leaves at the rim.

const LEAVES := "res://assets/tex/ScatteredLeaves009_Color.jpg"

## model -> [strength, margin factor, height of the box]
const LIST := {
	"roots": [0.85, 0.45, 0.45], "campfire": [1.0, 0.42, 0.28], "sandbags": [0.85, 0.24, 0.45],
	"zhiguli": [1.0, 0.35, 0.9], "vaz2104": [1.0, 0.35, 0.9], "pirozhok": [1.0, 0.35, 0.9], "moskvich": [1.0, 0.35, 0.9], "uaz469": [1.0, 0.35, 0.9],
	"wreck1": [1.1, 0.4, 0.9], "wreck2": [1.1, 0.4, 0.9], "wreck4": [1.1, 0.4, 0.9], "crushedvan": [1.1, 0.4, 0.9],
	"zil131": [1.0, 0.3, 1.0], "ural": [1.0, 0.3, 1.0], "zil130": [1.0, 0.3, 1.0], "btr70": [1.0, 0.3, 1.0], "lazbus": [1.0, 0.25, 1.0], "uaz452": [1.0, 0.35, 0.9],
	"barrels": [1.0, 0.6, 0.7], "barrels2": [1.0, 0.6, 0.7], "cratesbarrels": [1.0, 0.5, 0.7],
	"dumpster": [1.0, 0.4, 0.8], "lenin": [1.0, 0.45, 0.8], "mosaic": [0.9, 0.12, 0.6], "pripyatsign": [0.9, 0.1, 0.6],
	"heli_crash": [1.0, 0.18, 1.0], "busstop": [0.9, 0.3, 0.7], "busstop2": [0.9, 0.3, 0.7], "billboard": [0.8, 0.3, 0.6],
	"jersey": [0.9, 0.35, 0.5], "tires": [1.0, 0.6, 0.6], "trashbags": [1.0, 0.6, 0.6], "watertower": [0.9, 0.12, 0.8],
	"carousel": [0.9, 0.3, 0.6], "slide": [0.9, 0.35, 0.6], "swingbench": [0.8, 0.3, 0.6], "bench": [0.8, 0.4, 0.5],
	"debris": [1.0, 0.3, 0.6], "fallentree": [1.0, 0.2, 0.8],
}

static var _seen: Array = []   # [model, transform, size]
static var _baked := {}
static var _tile: Image
static var count := 0
const MOUND := ["zhiguli", "vaz2104", "pirozhok", "moskvich", "uaz469", "wreck1", "wreck2", "wreck4", "crushedvan", "zil131", "ural", "zil130", "btr70", "lazbus", "uaz452", "dumpster", "lenin", "heli_crash", "cratesbarrels", "tires", "jersey"]

## Called by World.put() for every placed model.
static func note(model: String, xf: Transform3D, size: Vector3, on_ground: bool) -> void:
	if on_ground and LIST.has(model):
		_seen.append([model, xf, size])

## Called once by World.build() after all props are placed.
static func build(world: Node3D) -> void:
	if OS.get_environment("ZO_SETTLE_OFF") != "":   # for before/after shots
		_seen.clear()
		return
	var ground = world.get("ground")
	if ground and world.has_node("Outpost"):
		_tracks(world, ground)
	var spots: Array = []   # [position, radius] of decals already laid
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dump := OS.get_environment("ZO_SETTLE_DUMP")
	var lines: PackedStringArray = []
	count = 0
	for s in _seen:
		var model: String = s[0]
		var xf: Transform3D = s[1]
		var size: Vector3 = s[2]
		var cfg: Array = LIST[model]
		var o := xf.origin
		if dump != "":
			lines.append("%s %.1f %.1f %.1f %s" % [model, o.x, o.y, o.z, size])
		var kind := "soil"
		if ground:
			kind = ground.kind(o.x, o.z)
		if kind == "building":
			continue
		var skip := false
		for sp in spots:   # a few barrels in a row share one patch
			if size.x < 1.6 and Vector2(o.x - sp[0].x, o.z - sp[0].z).length() < minf(sp[1], 1.6):
				skip = true
				break
		if skip:
			continue
		var r := RandomNumberGenerator.new()
		r.seed = hash(Vector2i(roundi(o.x * 10.0), roundi(o.z * 10.0)))
		var strength: float = cfg[0] * 1.0
		var fp := Vector2(maxf(size.x, 0.5), maxf(size.z, 0.5))
		var mar := clampf(maxf(fp.x, fp.y) * float(cfg[1]), 0.55, 2.2 if kind == "soil" or kind == "dirt" else 1.0)
		var box := Vector3(fp.x + mar * 2.0, float(cfg[2]), fp.y + mar * 2.0)
		var d := Decal.new()
		d.size = box
		d.texture_albedo = _texture(box, r.randi() % 2)
		d.modulate = Color(1, 1, 1, clampf(strength, 0.0, 1.0))
		if model == "campfire":
			d.modulate = Color(0.21, 0.18, 0.16)
		elif model == "roots":
			d.modulate = Color(0.76, 0.82, 0.53, 0.8)
		elif model in ["zhiguli", "vaz2104", "uaz469", "moskvich", "wreck1", "wreck2", "wreck4"]:
			# Cool, dark oil concentrated in a smaller patch under one axle.
			var oil := Decal.new()
			oil.texture_albedo = _texture(Vector3.ONE, 1)
			oil.size = Vector3(1.55, 0.23, 1.9)
			oil.modulate = Color(0.16, 0.2, 0.24, 0.92)
			oil.transform = Transform3D(xf.basis, o + xf.basis * Vector3(fp.x * 0.27, 0, fp.y * 0.28))
			oil.distance_fade_enabled = true
			oil.distance_fade_begin = 24
			oil.distance_fade_length = 9
			world.add_child(oil)
		d.upper_fade = 0.9
		d.lower_fade = 0.3
		d.normal_fade = 0.35
		d.distance_fade_enabled = true
		d.distance_fade_begin = 28.0 if model == "roots" else 85.0
		d.distance_fade_length = 40.0
		var b := xf.basis.orthonormalized()
		var shift := b * Vector3(r.randf_range(-0.12, 0.12) * box.x, 0, r.randf_range(-0.12, 0.12) * box.z)
		d.transform = Transform3D(b, o + shift + b * Vector3(0, box.y * 0.5 - 0.1, 0))
		world.add_child(d)
		if MOUND.has(model) and ground:
			_mound(st, ground, xf, fp, kind, r)
		spots.append([o, maxf(fp.x, fp.y)])
		count += 1
	if dump != "":
		FileAccess.open(dump, FileAccess.WRITE).store_string("\n".join(lines))
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(LEAVES)
		mat.normal_enabled = true
		mat.normal_texture = load("res://assets/tex/ScatteredLeaves009_NormalGL.jpg")
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * 0.7
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 120.0
		world.add_child(mi)
	print("[settle] decals: ", count)
	_seen.clear()

static func _texture(box: Vector3, variant: int) -> Texture2D:
	var long_side := maxf(box.x, box.z)
	var cls := 2.5 if long_side < 3.2 else (4.5 if long_side < 6.0 else (8.0 if long_side < 11.0 else 14.0))
	var asp := box.x / box.z
	var ab := 1.0 if (asp > 0.7 and asp < 1.45) else (2.0 if asp >= 1.45 else 0.5)
	var key := "%s_%s_%d" % [cls, ab, variant]
	if not _baked.has(key):
		var bw := cls * (1.0 if ab >= 1.0 else 0.5)
		var bh := cls * (1.0 if ab <= 1.0 else 0.5)
		_baked[key] = _bake(bw, bh, variant * 7 + int(cls * 3.0))
	return _baked[key]

## Dirt with leaf litter. The shape is in normalised coordinates, so any box stretches it.
static func _bake(w_m: float, h_m: float, sd: int) -> Texture2D:
	if _tile == null:
		_tile = (load(LEAVES) as Texture2D).get_image()
		if _tile.is_compressed():
			_tile.decompress()
	var px := 0.03   # metres per pixel
	var W := clampi(int(w_m / px), 64, 448)
	var H := clampi(int(h_m / px), 64, 448)
	var img := Image.create(W, H, true, Image.FORMAT_RGBA8)
	var n1 := FastNoiseLite.new()
	n1.seed = sd
	n1.frequency = 2.0 / maxf(w_m, h_m)
	n1.fractal_octaves = 3
	var n2 := FastNoiseLite.new()
	n2.seed = sd + 101
	n2.frequency = 1.6
	n2.fractal_octaves = 2
	var tw := _tile.get_width()
	var th := _tile.get_height()
	var tile_m := 1.4
	for y in H:
		var v := (float(y) + 0.5) / H * 2.0 - 1.0
		for x in W:
			var u := (float(x) + 0.5) / W * 2.0 - 1.0
			var r := pow(pow(absf(u), 3.0) + pow(absf(v), 3.0), 1.0 / 3.0)
			var wx := u * w_m * 0.5
			var wy := v * h_m * 0.5
			var nn := n1.get_noise_2d(wx + 40.0, wy)                    # big drifts
			var nl := n2.get_noise_2d(wx, wy + 77.0) * 0.5 + 0.5
			var rim := 1.0 - smoothstep(0.8, 0.97, maxf(absf(u), absf(v)))   # always fully clear at the box edge
			var e := clampf(1.0 - smoothstep(0.42, 1.0, r + nn * 0.28), 0.0, 1.0) * rim   # 1 against the object, 0 at the rim
			var c := _tile.get_pixel(int(fposmod(wx / tile_m, 1.0) * tw), int(fposmod(wy / tile_m, 1.0) * th))
			var lum := c.r * 0.5 + c.g * 0.4 + c.b * 0.1
			var dens := e * (0.75 + 0.5 * nl) + 0.12 * nn
			var thr := 0.22 + 0.6 * clampf(lum * 1.4, 0.0, 1.0) * (1.0 - 0.3 * nl)
			var a_leaf := smoothstep(thr - 0.07, thr + 0.07, dens * 1.7) * rim
			var soil := Color(0.11, 0.08, 0.055).lerp(Color(0.06, 0.045, 0.03), nl) * (0.8 + 0.4 * (1.0 - e))
			var a_soil := smoothstep(0.0, 0.45, e - 0.03 + 0.2 * nn) * 0.95 * rim
			var g := lum * 0.9
			var leaf := Color(lerpf(g, c.r, 1.0), lerpf(g, c.g, 0.95), lerpf(g, c.b, 0.9)) * (0.6 + 0.2 * nl) * Color(1.0, 0.88, 0.72)
			var col := soil.lerp(leaf, a_leaf)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, maxf(a_soil, a_leaf)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A low noisy heap of leaf litter around the footprint: rings from under the body out to the ground.
static func _mound(st: SurfaceTool, ground, xf: Transform3D, fp: Vector2, kind: String, r: RandomNumberGenerator) -> void:
	var hard := kind != "soil" and kind != "dirt"
	var hmax := (0.05 if hard else 0.13) * r.randf_range(0.8, 1.2)
	var reach := (0.5 if hard else 1.0) * r.randf_range(0.8, 1.25)
	var rings := [[-0.12, 1.0, 0.0], [0.0, 1.0, 0.0], [reach * 0.35, 0.8, 0.0], [reach * 0.7, 0.35, 0.0], [reach, 0.0, 0.0]]
	var n := 36
	var nz := FastNoiseLite.new()
	nz.seed = r.randi()
	nz.frequency = 0.9
	var b := xf.basis.orthonormalized()
	var hx := fp.x * 0.5
	var hz := fp.y * 0.5
	var verts: Array = []   # [ring][i] = [pos, color]
	for ri in rings.size():
		var row: Array = []
		for i in n:
			var a := TAU * float(i) / n
			var ca := cos(a)
			var sa := sin(a)
			# superellipse outline of the footprint, pushed out by the ring and the noise
			var k := 1.0 / pow(pow(absf(ca), 4.0) + pow(absf(sa), 4.0), 0.25)
			var wob := 0.6 + 0.7 * (nz.get_noise_2d(ca * 3.0, sa * 3.0 + ri * 0.3) * 0.5 + 0.5)
			var off: float = rings[ri][0] * wob
			var lx := ca * k * hx + ca * off * 1.0
			var lz := sa * k * hz + sa * off * 1.0
			if ri == 0:
				lx *= 0.9
				lz *= 0.9
			var w := xf.origin + b * Vector3(lx, 0, lz)
			var hh: float = hmax * float(rings[ri][1]) * (0.7 + 0.5 * nz.get_noise_2d(w.x * 2.0, w.z * 2.0))
			w.y = ground.at(w.x, w.z) + hh + 0.01
			var shade := 0.42 + 0.3 * nz.get_noise_2d(w.x * 4.0 + 9.0, w.z * 4.0)
			var al: float = 1.0 if ri < 3 else (0.7 if ri == 3 else 0.0)
			row.append([w, Color(shade, shade * 0.88, shade * 0.72, al * 0.92)])
		verts.append(row)
	for ri in rings.size() - 1:
		for i in n:
			var j := (i + 1) % n
			var q := [verts[ri][i], verts[ri][j], verts[ri + 1][j], verts[ri + 1][i]]
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_color(q[t][1])
				st.set_normal(Vector3.UP)
				st.add_vertex(q[t][0])

## Worn tracks through the two gates, with alternating scuffed heel and sole marks.
## All four decals share one mask and cull before the rest of the litter.
static func _tracks(world: Node3D, ground: Ground) -> void:
	var image := Image.create_empty(96, 256, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.18
	for y in 256:
		for x in 96:
			var step_ := y / 32
			var u := x - 48.0 + (7.0 if step_ % 2 == 0 else -7.0) + 4.0 * sin(y * 0.046)
			var v := y % 32 - 16.0
			var scuff := 1.0 - smoothstep(0.7, 1.2, minf(Vector2(u / 4.5, (v + 3.0) / 7.0).length(), Vector2(u / 3.8, (v - 6.0) / 3.5).length()))
			var wear := (0.25 + 0.45 * scuff) * (0.65 + noise.get_noise_2d(x,y))
			wear *= smoothstep(0, 20, minf(y, 255 - y)) * (1.0 - smoothstep(10, 43, absf(u)))
			image.set_pixel(x, y, Color(0.12, 0.08, 0.04, clampf(wear, 0.0, 0.82)))
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	for point in [Vector3(-0.45,0,-15), Vector3(0.65,0,-13), Vector3(35,0,0.35), Vector3(33,0,-0.5)]:
		var mark := Decal.new()
		mark.texture_albedo = tex
		mark.size = Vector3(1.48, 0.55, 4.1)
		mark.position = ground.on(point)
		mark.rotation.y = (PI / 2.0 if point.x > 20 else 0.0) + 0.1 * sin(point.z)
		mark.distance_fade_enabled = true
		mark.distance_fade_begin = 16.0
		mark.distance_fade_length = 8.0
		world.add_child(mark)
