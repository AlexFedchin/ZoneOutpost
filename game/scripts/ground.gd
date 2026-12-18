class_name Ground
extends Node3D
## The ground: one height function for the mesh, the collision and everything
## that stands on it, plus the mask that says what is asphalt, pavement or dirt.
## Grid: 1 m heights, 0.5 m mask, over the playable square (±HALF).

const HALF := 260
const N := HALF * 2 + 1
const M := HALF * 4
const PAVE_W := 1.9
const HOLE := Rect2i(-17, 1, 6, 2)    # the bunker's stairs (x, z; whole metres)
var h := PackedFloat32Array()
var mask := PackedByteArray()         # rgb: asphalt, pavement, dirt
var blocked := PackedByteArray()      # 1 where a building stands (mask grid)
const T := HALF * 8                 # 0.25 m
var tufts := PackedByteArray()       # where plants broke through the asphalt
var litter := PackedByteArray()      # rg (mask grid): the foot of a wall, under a leafy tree
static var current: Ground           # the one being built, for Trees.plant
var _mat: ShaderMaterial
var _flat := PackedFloat32Array()     # 0 = level (buildings), 1 = free
var _low := FastNoiseLite.new()
var _fine := FastNoiseLite.new()
var _bump := FastNoiseLite.new()
var district := Rect2(-104, -97, 200, 219)

func _init() -> void:
	_low.seed = 7; _low.frequency = 0.022; _low.fractal_octaves = 3
	_fine.seed = 11; _fine.frequency = 0.16; _fine.fractal_octaves = 2
	_bump.seed = 5; _bump.frequency = 0.05; _bump.fractal_octaves = 2

## buildings: [[center Vector3, half Vector2, yaw rad]], streets: [[a, b, width, kind]]
## kind: "road" (with pavements), "drive" (no pavements), "dirt"
## flats: [[center Vector3, half Vector2, yaw rad]] levelled like a building's plot, without a building on them
## hollows: [[center Vector2, radius, depth]] bowls with ragged edges pressed into the ground (bog pools), muddy to the rim
func prepare(buildings: Array, streets: Array, dirt_spots: Array, flats: Array = [], hollows: Array = []) -> void:
	h.resize(N * N); _flat.resize(N * N); _flat.fill(1.0)
	mask.resize(M * M * 3); mask.fill(0)
	blocked.resize(M * M); blocked.fill(0)
	tufts.resize(T * T); tufts.fill(0)
	litter.resize(M * M * 2); litter.fill(0)
	current = self
	for b in buildings:
		_raster_building(b[0], b[1], b[2])
	for f in flats:
		_raster_flat(f[0], f[1], f[2])
	for iz in N:
		for ix in N:
			var x := ix - HALF
			var z := iz - HALF
			var d := maxf(maxf(district.position.x - x, x - district.end.x), maxf(district.position.y - z, z - district.end.y))
			var wild := smoothstep(-12.0, 34.0, d)
			var v := _low.get_noise_2d(x, z) * lerpf(0.42, 2.4, wild) + _fine.get_noise_2d(x, z) * 0.09 + _bump.get_noise_2d(x, z) * lerpf(0.16, 0.5, wild)
			h[iz * N + ix] = v * _flat[iz * N + ix]
	for s in streets:
		_raster_street(s[0], s[1], s[2], s[3])
	for s in dirt_spots:
		_raster_spot(s[0], s[1])
	if not hollows.is_empty():
		_raster_hollows(hollows)

func _raster_building(c: Vector3, half: Vector2, yaw: float) -> void:
	var r := half.length() + 7.0
	var cs := cos(yaw)
	var sn := sin(yaw)
	for iz in range(maxi(0, int(c.z - r) + HALF), mini(N, int(c.z + r) + HALF + 1)):
		for ix in range(maxi(0, int(c.x - r) + HALF), mini(N, int(c.x + r) + HALF + 1)):
			var dx := ix - HALF - c.x
			var dz := iz - HALF - c.z
			var q := Vector2(maxf(0.0, absf(dx * cs - dz * sn) - half.x), maxf(0.0, absf(dx * sn + dz * cs) - half.y))
			var f := smoothstep(1.2, 6.0, q.length())
			_flat[iz * N + ix] = minf(_flat[iz * N + ix], f)
	for iz in range(maxi(0, int((c.z - r + HALF) * 2)), mini(M, int((c.z + r + HALF) * 2))):
		for ix in range(maxi(0, int((c.x - r + HALF) * 2)), mini(M, int((c.x + r + HALF) * 2))):
			var dx := ix * 0.5 - HALF - c.x
			var dz := iz * 0.5 - HALF - c.z
			var lx := absf(dx * cs - dz * sn) - half.x
			var lz := absf(dx * sn + dz * cs) - half.y
			if lx < 0.3 and lz < 0.3:
				blocked[iz * M + ix] = 1
			# leaves, dust and shade gather in the last 3 m before a wall
			var q := Vector2(maxf(0.0, lx), maxf(0.0, lz)).length()
			if q < 3.0:
				var j := (iz * M + ix) * 2
				litter[j] = maxi(litter[j], int((1.0 - q / 3.0) * 255.0))

func _raster_flat(c: Vector3, half: Vector2, yaw: float) -> void:
	var r := half.length() + 7.0
	var cs := cos(yaw)
	var sn := sin(yaw)
	for iz in range(maxi(0, int(c.z - r) + HALF), mini(N, int(c.z + r) + HALF + 1)):
		for ix in range(maxi(0, int(c.x - r) + HALF), mini(N, int(c.x + r) + HALF + 1)):
			var dx := ix - HALF - c.x
			var dz := iz - HALF - c.z
			var q := Vector2(maxf(0.0, absf(dx * cs - dz * sn) - half.x), maxf(0.0, absf(dx * sn + dz * cs) - half.y))
			_flat[iz * N + ix] = minf(_flat[iz * N + ix], smoothstep(1.2, 8.0, q.length()))

func _raster_street(a: Vector2, b: Vector2, width: float, kind: String) -> void:
	var dir := (b - a).normalized()
	var length := a.distance_to(b)
	var hw := width / 2.0
	var reach := hw + 4.0
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * reach
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * reach
	if kind != "dirt":
		for iz in range(clampi(int(lo.y) + HALF, 0, N), clampi(int(hi.y) + HALF + 1, 0, N)):
			for ix in range(clampi(int(lo.x) + HALF, 0, N), clampi(int(hi.x) + HALF + 1, 0, N)):
				var p := Vector2(ix - HALF, iz - HALF)
				var t := (p - a).dot(dir)
				var over := maxf(0.0, maxf(-t, t - length) - hw)
				var d := Vector2(absf((p - a).cross(dir)), over).length()
				if d > reach:
					continue
				var i := iz * N + ix
				var base := _low.get_noise_2d(p.x, p.y) * 0.34 * _flat[i]
				var road := base - 0.14 + 0.05 * (1.0 - clampf(d / hw, 0.0, 1.0)) - 0.07 * smoothstep(0.35, 0.7, _bump.get_noise_2d(p.x * 3.0, p.y * 3.0))
				h[i] = lerpf(minf(h[i], road), h[i], smoothstep(hw - 0.1, hw + 0.9, d))
				if kind == "road" and d > hw + 0.4:
					h[i] = lerpf(maxf(h[i], base + 0.03), h[i], smoothstep(hw + PAVE_W, reach, d))
	for iz in range(clampi(int((lo.y + HALF) * 2), 0, M), clampi(int((hi.y + HALF) * 2) + 1, 0, M)):
		for ix in range(clampi(int((lo.x + HALF) * 2), 0, M), clampi(int((hi.x + HALF) * 2) + 1, 0, M)):
			var p := Vector2(ix * 0.5 - HALF, iz * 0.5 - HALF)
			var t := (p - a).dot(dir)
			var d := absf((p - a).cross(dir))
			var over := maxf(-t, t - length)
			var e := clampf(0.5 + minf(hw - d, hw - over) * 0.5, 0.0, 1.0)
			var i := (iz * M + ix) * 3
			var ch := 2 if kind == "dirt" else 0
			mask[i + ch] = maxi(mask[i + ch], int(e * 255.0))
			if kind == "road":
				var pv := clampf(0.5 + minf(minf(hw + PAVE_W - d, d - hw + 0.5), hw - over) * 0.5, 0.0, 1.0)
				mask[i + 1] = maxi(mask[i + 1], int(pv * 255.0))

func _raster_spot(c: Vector2, r: float) -> void:
	for iz in range(clampi(int((c.y - r + HALF) * 2), 0, M), clampi(int((c.y + r + HALF) * 2), 0, M)):
		for ix in range(clampi(int((c.x - r + HALF) * 2), 0, M), clampi(int((c.x + r + HALF) * 2), 0, M)):
			var d := Vector2(ix * 0.5 - HALF, iz * 0.5 - HALF).distance_to(c)
			var i := (iz * M + ix) * 3 + 2
			mask[i] = maxi(mask[i], int(clampf(1.0 - d / r, 0.0, 1.0) * 190.0))

## Bowls pressed into the ground, their rims made ragged by a noise of their own (the rest of the ground keeps its
## shape). Where two overlap the deeper one wins. Mud (the dirt mask) to a little past the rim.
func _raster_hollows(list: Array) -> void:
	var rag := FastNoiseLite.new()
	rag.seed = 23
	rag.frequency = 0.11
	rag.fractal_octaves = 2
	var low := PackedFloat32Array()
	low.resize(N * N)
	for e in list:
		var c: Vector2 = e[0]
		var r: float = e[1]
		var dp: float = e[2]
		var reach := r * 1.5 + 2.0
		for iz in range(clampi(int(c.y - reach) + HALF, 0, N), clampi(int(c.y + reach) + HALF + 1, 0, N)):
			for ix in range(clampi(int(c.x - reach) + HALF, 0, N), clampi(int(c.x + reach) + HALF + 1, 0, N)):
				var x := float(ix - HALF)
				var z := float(iz - HALF)
				var f := Vector2(x, z).distance_to(c) / (r * (1.0 + 0.32 * rag.get_noise_2d(x, z)))
				var k := 1.0 - smoothstep(0.5, 1.0, f)
				var i := iz * N + ix
				low[i] = maxf(low[i], dp * k * (0.88 + 0.24 * _fine.get_noise_2d(x * 2.0, z * 2.0)))
		for iz in range(clampi(int((c.y - reach + HALF) * 2), 0, M), clampi(int((c.y + reach + HALF) * 2), 0, M)):
			for ix in range(clampi(int((c.x - reach + HALF) * 2), 0, M), clampi(int((c.x + reach + HALF) * 2), 0, M)):
				var x := ix * 0.5 - HALF
				var z := iz * 0.5 - HALF
				var f := Vector2(x, z).distance_to(c) / (r * (1.0 + 0.32 * rag.get_noise_2d(x, z)))
				var j := (iz * M + ix) * 3 + 2
				mask[j] = maxi(mask[j], int((1.0 - smoothstep(0.95, 1.3, f)) * 235.0))
	for i in N * N:
		h[i] -= low[i]

## Height at a world position.
func at(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, N - 1.001)
	var fz := clampf(z + HALF, 0.0, N - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var i := iz * N + ix
	return lerpf(lerpf(h[i], h[i + 1], fx - ix), lerpf(h[i + N], h[i + N + 1], fx - ix), fz - iz)

func on(p: Vector3, up := 0.0) -> Vector3:
	return Vector3(p.x, at(p.x, p.z) + up, p.z)

func slope_basis(x: float, z: float) -> Basis:
	var n := Vector3(at(x - 1, z) - at(x + 1, z), 2.0, at(x, z - 1) - at(x, z + 1)).normalized()
	return Basis(Quaternion(Vector3.UP, n))

## What is underfoot: "building", "road", "pave", "dirt" or "soil".
func kind(x: float, z: float) -> String:
	var ix := int((x + HALF) * 2)
	var iz := int((z + HALF) * 2)
	if ix < 0 or iz < 0 or ix >= M or iz >= M:
		return "soil"
	var i := iz * M + ix
	if blocked[i]:
		return "building"
	if mask[i * 3] > 118:
		return "road"
	if mask[i * 3 + 1] > 128:
		return "pave"
	if mask[i * 3 + 2] > 120:
		return "dirt"
	return "soil"

## Soil and moss around a plant that grows out of the asphalt.
func paint_tuft(x: float, z: float, r: float) -> void:
	for iz in range(clampi(int((z - r + HALF) * 4), 0, T), clampi(int((z + r + HALF) * 4) + 2, 0, T)):
		for ix in range(clampi(int((x - r + HALF) * 4), 0, T), clampi(int((x + r + HALF) * 4) + 2, 0, T)):
			var d := Vector2((ix + 0.5) * 0.25 - HALF - x, (iz + 0.5) * 0.25 - HALF - z).length()
			var i := iz * T + ix
			tufts[i] = maxi(tufts[i], int(clampf(1.0 - d / r, 0.0, 1.0) * 255.0))

## Fallen leaves under a tree that sheds them (Trees.plant).
func paint_litter(x: float, z: float, r: float) -> void:
	for iz in range(clampi(int((z - r + HALF) * 2), 0, M), clampi(int((z + r + HALF) * 2) + 2, 0, M)):
		for ix in range(clampi(int((x - r + HALF) * 2), 0, M), clampi(int((x + r + HALF) * 2) + 2, 0, M)):
			var d := Vector2(ix * 0.5 - HALF - x, iz * 0.5 - HALF - z).length()
			if d < r:
				var j := (iz * M + ix) * 2 + 1
				litter[j] = mini(255, litter[j] + int((1.0 - d / r) * 150.0))

func finish() -> void:
	if current == self:
		current = null
	if _mat and DisplayServer.get_name() != "headless":
		_mat.set_shader_parameter("tufts", ImageTexture.create_from_image(Image.create_from_data(T, T, false, Image.FORMAT_R8, tufts)))
		_mat.set_shader_parameter("litter", ImageTexture.create_from_image(Image.create_from_data(M, M, false, Image.FORMAT_RG8, litter)))

func build(body: StaticBody3D) -> void:
	var m := _material()
	_mat = m
	var cells := 43
	for cz in range(0, N - 1, cells):
		for cx in range(0, N - 1, cells):
			_chunk(cx, cz, mini(cells, N - 1 - cx), mini(cells, N - 1 - cz), m)
	_outskirts(m)
	var cs := CollisionShape3D.new()
	# a triangle mesh, because a height map can't have a hole in it
	var sh := ConcavePolygonShape3D.new()
	var f := PackedVector3Array()
	f.resize((N - 1) * (N - 1) * 6)
	var k := 0
	for z in N - 1:
		for x in N - 1:
			if HOLE.has_point(Vector2i(x - HALF, z - HALF)):
				continue
			var i := z * N + x
			var a := Vector3(x - HALF, h[i], z - HALF)
			var b := Vector3(x + 1 - HALF, h[i + 1], z - HALF)
			var c := Vector3(x - HALF, h[i + N], z + 1 - HALF)
			var d := Vector3(x + 1 - HALF, h[i + N + 1], z + 1 - HALF)
			f[k] = a; f[k + 1] = b; f[k + 2] = c
			f[k + 3] = b; f[k + 4] = d; f[k + 5] = c
			k += 6
	f.resize(k)
	sh.set_faces(f)
	cs.shape = sh
	var land := StaticBody3D.new()     # on its own: Jolt can't put so big a mesh in with other shapes
	body.get_parent().add_child(land)
	land.add_child(cs)

func _chunk(cx: int, cz: int, w: int, d: int, m: Material) -> void:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var tg := PackedFloat32Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for z in range(cz, cz + d + 1):
		for x in range(cx, cx + w + 1):
			v.append(Vector3(x - HALF, h[z * N + x], z - HALF))
			uv.append(Vector2(x, z))
			tg.append_array([1.0, 0.0, 0.0, -1.0])
			var l := h[z * N + maxi(0, x - 1)]
			var r := h[z * N + mini(N - 1, x + 1)]
			var u := h[maxi(0, z - 1) * N + x]
			var b := h[mini(N - 1, z + 1) * N + x]
			nn.append(Vector3(l - r, 2.0, u - b).normalized())
	for z in d:
		for x in w:
			var i := z * (w + 1) + x
			idx.append_array([i, i + 1, i + w + 1, i + 1, i + w + 2, i + w + 1])
	_mesh(v, nn, tg, uv, idx, m)

func _mesh(v: PackedVector3Array, nn: PackedVector3Array, tg: PackedFloat32Array, uv: PackedVector2Array, idx: PackedInt32Array, m: Material) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	am.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Coarse land from the edge of the playable square to the horizon.
func _outskirts(m: Material) -> void:
	var rings := [HALF, HALF + 8, HALF + 30, 380, 600, 1100, 2600]
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var tg := PackedFloat32Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var per := HALF * 8          # one step per metre, like the land it joins
	for ri in rings.size():
		var r: float = rings[ri]
		for k in per + 1:
			var t := fmod(float(k) / per * 4.0, 4.0)
			var s := int(t)
			var f := (t - s) * 2.0 - 1.0
			var p: Vector2 = [Vector2(f, -1), Vector2(1, f), Vector2(-f, 1), Vector2(-1, -f)][s] * r
			var y := at(p.x, p.y)
			if ri > 0:
				y = _low.get_noise_2d(p.x, p.y) * 1.2 - 0.25
			if ri > 2:
				y = -0.6
			v.append(Vector3(p.x, y, p.y))
			nn.append(Vector3.UP)
			tg.append_array([1.0, 0.0, 0.0, -1.0])
			uv.append(p)
	for ri in rings.size() - 1:
		for k in per:
			var i := ri * (per + 1) + k
			idx.append_array([i, i + per + 1, i + 1, i + 1, i + per + 1, i + per + 2])
	_mesh(v, nn, tg, uv, idx, m)

func _material() -> ShaderMaterial:
	var names := ["Grass004", "Ground037", "ScatteredLeaves009", "Ground067", "Asphalt026C", "Asphalt031"]
	var m := ShaderMaterial.new()
	if DisplayServer.get_name() == "headless":
		return m
	var arr := {}
	for k in ["Color", "NormalGL", "Roughness"]:
		var imgs: Array[Image] = []
		for n in names:
			var g := Game.tex("res://assets/tex/%s_%s.jpg" % [n, k]).get_image()
			if g.is_compressed():
				g.decompress()
			g.clear_mipmaps()
			g.convert(Image.FORMAT_RGBA8)
			g.generate_mipmaps()
			g.compress(Image.COMPRESS_S3TC)
			imgs.append(g)
		arr[k] = Texture2DArray.new()
		arr[k].create_from_images(imgs)
	m.shader = load("res://shaders/ground.gdshader")
	m.set_shader_parameter("albedo_arr", arr["Color"])
	m.set_shader_parameter("normal_arr", arr["NormalGL"])
	m.set_shader_parameter("rough_arr", arr["Roughness"])
	m.set_shader_parameter("noise_tex", Kit.noise())
	m.set_shader_parameter("hole", Vector4(HOLE.position.x, HOLE.position.y, HOLE.end.x, HOLE.end.y))
	m.set_shader_parameter("mask", ImageTexture.create_from_image(Image.create_from_data(M, M, false, Image.FORMAT_RGB8, mask)))
	m.set_shader_parameter("district", Vector4(district.position.x, district.position.y, district.end.x, district.end.y))
	return m
