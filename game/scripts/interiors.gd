class_name Interiors
extends Node3D
## The inside of every building. Blocks of flats have a stairwell behind each
## entrance with a flat on either side, some open and furnished; the rest
## (school, shop, garages...) have rooms of their own. World.building() calls
## furnish() once for each. All coordinates here are the building's own: its
## front is towards +Z, the floor is y = 0.

# what a thing is: model, size, along which axis (once turned), turn (degrees) that
# makes its front face +Z, and options for Kit.item
const THINGS := {
	"sofa": ["sofa", 2.05, "x", -90], "sofa2": ["sofa2", 2.0, "x", 0], "bed": ["sovbed", 1.95, "z", 0],
	"wardrobe": ["oldwardrobe", 2.0, "y", -90], "sideboard": ["sideboard", 1.95, "y", 90], "bookcase": ["bookcase", 1.95, "y", 180],
	"drawers": ["drawers", 1.15, "x", -90], "buffet": ["furnpack", 1.5, "y", 0, {"pick": "Cube_005_5"}], "kitchencab": ["kitchencab", 1.9, "y", -90],
	"fridge": ["fridge", 1.45, "y", 0], "gasstove": ["gasstove", 0.86, "y", 0, {"pick": "soviet_oven"}], "tvstand": ["tvstand", 1.1, "x", -90], "table": ["sovtable", 0.75, "y", 0],
	"fallen": ["sovchair", 0.95, "x", -90, {"rot": Vector3(90, 0, 0)}],
	"chair": ["sovchair", 0.95, "y", -90], "stool": ["stool", 0.45, "y", 0], "armchair": ["armchair", 1.0, "y", 90], "bath": ["bath", 1.65, "x", 0, {"cz": Vector2(-9, 0.6)}],
	"toilet": ["toilet", 0.8, "y", 0], "radiator": ["radiator", 0.58, "y", 0], "mailbox": ["mailbox", 0.40, "y", 0], "elpanel": ["elpanel", 0.8, "y", 0, {"pick": "panel_Metal"}],
	"lamp": ["desklamps", 0.42, "y", 90, {"pick": "Lamp_2"}], "lamp2": ["desklamps", 0.45, "y", 90, {"pick": "Lamp_1"}], "quartz": ["quartz", 0.30, "x", 0], "phone": ["sovphone", 0.27, "x", 0], "tv": ["tv", 0.46, "y", 0],
	"carpet": ["lenincarpet", 1.75, "y", -90], "steeldoor": ["steeldoor", 2.1, "y", -90, {"bright": 2.2}], "wooddoor": ["wooddoor", 2.08, "y", -90, {"bright": 1.9, "dirt": 0.5}],
	"mattress": ["mattress", 1.9, "x", 0], "brokenchair": ["brokenchair", 0.85, "y", 0], "suitcase": ["suitcase", 0.7, "x", 0], "bucket": ["bucket", 0.32, "y", 0],
	"rubble": ["rubble1", 1.6, "x", 0], "backpack": ["backpack", 0.5, "y", 0], "cardboard": ["cardboard", 1.3, "x", 0], "bicycle": ["bicycle", 1.7, "x", 0], "pedalcar": ["pedalcar", 0.9, "x", 0],
	"desk": ["schooldesk", 0.75, "y", 180], "schoolchair": ["schoolchair", 0.85, "y", 0], "blackboard": ["blackboard", 3.2, "x", 0], "globe": ["globe", 0.4, "y", 0],
	"mat": ["gymprops", 1.9, "z", 0, {"pick": "Soft_matt"}], "bars": ["gymprops", 1.3, "y", 0, {"pick": "gym_frame"}], "hoop": ["hoop", 3.1, "y", 0],
	"crib": ["crib", 1.15, "x", 0], "teddy": ["teddy", 0.42, "x", 0], "gp5": ["gp5", 0.30, "y", 0], "gp5hose": ["gp5hose", 0.5, "x", 0],
	"shopcounter": ["shoppack", 9.6, "x", -90, {"skip": ["floor"]}], "dispfridge": ["dispfridge", 2.3, "x", 0], "cart": ["cart", 0.95, "y", 0], "rack": ["shelf", 1.75, "y", 0],
	"boiler": ["boiler", 2.7, "y", 0], "boiler2": ["boiler2", 2.4, "y", 0], "motor": ["motor", 0.9, "z", 0], "pump": ["pump", 1.3, "x", 90], "workbench": ["workbench", 2.6, "x", 0], "tools": ["tools", 1.4, "x", 0],
	"toolbox": ["toolbox", 0.85, "y", 90], "switchgear": ["switchgear", 1.95, "y", 0, {"rust": 0.35, "bright": 1.5}], "elcab": ["elcab", 1.5, "y", 0], "jbox": ["jbox", 1.2, "y", -90],
	"officedesk": ["officedesk", 1.5, "x", 0], "filing": ["filing", 1.3, "x", 0], "comp": ["sovcomp", 0.5, "y", 90, {"sat": 0.35, "bright": 0.6}], "poster1": ["posters", 0.8, "y", 0, {"pick": "/1/default"}], "poster2": ["posters", 0.8, "y", 0, {"pick": "/2/default"}], "poster3": ["nodrink", 0.75, "y", -90, {"pick": "pPlane1_"}],
	"poster4": ["posters2", 0.75, "y", 0, {"pick": "Material_011"}], "poster5": ["posters2", 0.75, "y", 0, {"pick": "Material_007"}], "poster6": ["posters2", 0.75, "y", 0, {"pick": "Material_004"}], "poster7": ["posters2", 0.75, "y", 0, {"pick": "Material_009"}],
	"locker": ["locker", 1.85, "y", 0], "bunkbed": ["bunkbed", 1.95, "x", 90], "r354": ["r354", 0.6, "x", 0], "generator": ["generator", 1.6, "x", 90], "switchboard": ["switchboard", 1.1, "y", 0],
	"potbelly": ["potbelly", 2.0, "y", 0, {"skip": ["Plane_000"]}], "gunrack": ["gunrack", 1.8, "y", 90], "hermdoor": ["hermdoor", 2.15, "y", -90], "medcab": ["medcab", 1.6, "y", 0], "notice": ["notice", 1.5, "x", 0],
	"sovdesk": ["sovdesk", 1.4, "x", -90], "jar": ["jar", 0.17, "y", 0], "mug": ["mug", 0.11, "y", 0], "ashtray": ["ashtray", 0.13, "x", 0], "ta57": ["ta57", 0.32, "x", 0], "fireshield": ["fireshield", 1.6, "y", -90],
	"safe": ["safe", 0.95, "y", -90], "ammocrate": ["ammocrate", 0.95, "x", 0], "weaponbox": ["weaponbox", 1.1, "x", 0], "ammobox": ["ammobox", 0.5, "x", 0], "gascyl": ["gascyl", 1.15, "y", 0],
	"pallets": ["pallets", 1.6, "x", 0], "tires": ["tirestack", 0.9, "y", 0], "canister": ["canister", 0.47, "y", 0], "barrel": ["barrels", 0.92, "y", 0, {"pick": "barrel_OLD", "rust": 0.5}], "bench": ["bench", 1.9, "x", 90],
	"lantern": ["lantern", 0.3, "y", 0], "conserve": ["conserve", 0.10, "y", 0], "condmilk": ["condmilk", 0.085, "y", 0], "bread": ["stbread", 0.24, "x", 0], "water": ["stwater", 0.24, "y", 0], "vodka": ["vodka", 0.28, "y", 0],
	"labjar": ["lab_jar", 0.42, "y", 0, {"bright": 1.2}], "bigjar": ["lab_jar", 1.15, "y", 0, {"bright": 1.2}], "glassware": ["lab_glass", 0.5, "x", 0], "labcab": ["lab_cabinet", 1.45, "y", 0],
}
const DOOR_H := 2.12
const STOREYS := 3               # how many storeys of a stairwell can be seen from below
const G := 0.075                  # half a wall
const WOOD := Color(0.24, 0.15, 0.09)
const PAINT := Color(0.52, 0.51, 0.46)
const CLOSE := {"range": 24.0, "cell": 14.0, "moss": 0.0, "dirt": 0.7, "sat": 0.8, "gi": false}

static var walls: Array = []       # [from, to] on the map, for the minimap
static var under: Array = []       # the rooms of the bunker

var world                          # World
var b: Node3D                      # the building being furnished
var ih := 3.3
var deep := 0.0                    # the floor's height
var r := RandomNumberGenerator.new()
var flats := 0                     # open ones, for the tests
var spots: Array = []              # [place, name]: places one must be able to walk to
var _holes: Array = []             # doorways: {"p": Vector2, "w": width, "h": height, "x": the wall runs along x}
var _taken: Array[Rect2] = []      # floor that is taken
var _high: Array[Rect2] = []       # in front of windows: nothing tall
var _leaves: Array = []            # doors still to be hung: [place, width, along x, model]
var _segs: Array = []              # every partition: [from, to]
var _stairs: Array[Rect2] = []     # where no door can swing
var _all := Rect2()                # inside the outer walls
var _shell := {}                   # material -> SurfaceTool
var _cloth: ShaderMaterial
var _pane: StandardMaterial3D
var _plank: StandardMaterial3D      # boards over a window
var _glow: StandardMaterial3D       # daylight in the gaps
var _windows: Array[Light3D] = []
var _cuts: Array = []              # every window of a block that can be opened while you are inside: {label, inv, pos}
var _cut_key := ""                 # which of them are open now
var _cut_labels: Array = []        # the buildings that have some open
var _wall_t := -1.0                # the outer wall's thickness (-1: this place has no outside to look at)
var _ext := Vector2.ZERO           # where the outer walls' inner faces stand
var _label := ""
var _jamb: Material
var _probes: Array[ReflectionProbe] = []
var _small := []
var _mats := {}
var _tick := 0.0
var _kid := RandomNumberGenerator.new()   # the camp's children's things (their own dice: the rest of a room stays as it was)

func _init() -> void:
	walls.clear()
	# glass thirty years old: see-through where it is clean, dull and dark where the rain left its streaks (ambientCG SurfaceImperfections003)
	_pane = StandardMaterial3D.new()
	_pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pane.albedo_texture = Game.tex("res://assets/tex/WindowDirt_Color.png")      # colour and opacity from the dirt
	_pane.albedo_color = Color(1, 1, 1, 0.6)        # clean glass is nearly clear: the real street shows through
	_pane.roughness = 1.0
	_pane.roughness_texture = Game.tex("res://assets/tex/WindowDirt_Roughness.jpg")
	_pane.metallic_specular = 0.6
	_pane.emission_enabled = true
	_pane.emission_texture = _pane.albedo_texture
	_pane.uv1_triplanar = true
	_pane.uv1_scale = Vector3.ONE * 0.45
	_plank = StandardMaterial3D.new()
	_plank.albedo_texture = Game.tex("res://assets/tex/Planks037A_Color.jpg")
	_plank.albedo_color = Color(0.62, 0.55, 0.46)
	_plank.roughness_texture = Game.tex("res://assets/tex/Planks037A_Roughness.jpg")
	_plank.roughness = 1.0
	_plank.cull_mode = BaseMaterial3D.CULL_DISABLED
	_plank.emission_enabled = true
	_plank.emission_texture = _plank.albedo_texture
	_plank.emission_energy_multiplier = 0.45
	_plank.uv1_triplanar = true
	_plank.uv1_world_triplanar = true
	_plank.uv1_scale = Vector3.ONE / 1.2
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color(0.78, 0.86, 0.92)
	_cloth = Kit.cloth(Color(0.50, 0.44, 0.32), 0.075)

## Daylight through the windows, and what little there is elsewhere.
func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.4
	var h := Game.minutes / 60.0
	var day := clampf(minf(h - 5.4, 21.0 - h) / 2.2, 0.0, 1.0)
	var dull := 1.0 - 0.35 * Game.overcast
	var c := Color(0.80, 0.90, 1.0).lerp(Color(1.0, 0.75, 0.5), clampf(1.0 - absf(h - 19.0) / 2.5, 0.0, 1.0) * 0.6)
	if Game.emission == 2:
		c = Color(1.0, 0.35, 0.25)
	for l in _windows:
		l.light_energy = 4.0 * day * dull
		l.light_color = c
		l.visible = day > 0.02
	_pane.emission = Color(0.62, 0.68, 0.70) * c      # only a faint haze on the dirt: the light itself comes from outside
	_pane.emission_energy_multiplier = 0.1 * day * dull + 0.01
	for p in _probes:
		p.ambient_color_energy = lerpf(0.06, 0.34, day * dull)
	_open_windows()

## While the player is inside, the windows near them are cut through the room wall, the plain wall
## and the facade (cut.gdshaderinc), so that the glass shows the real outside. Outside: all shut.
func _open_windows() -> void:
	var pick: Array = []
	if Game.indoors > 0.5 and Game.player:
		var at: Vector3 = Game.player.global_position + Vector3(0, 1.4, 0)
		for i in _cuts.size():
			var d := at.distance_squared_to(_cuts[i]["pos"])
			if d < 324.0:
				pick.append([d, i])
		pick.sort_custom(func(x, y): return x[0] < y[0])
		pick.resize(mini(pick.size(), 16))
	var key := ",".join(pick.map(func(e): return str(e[1])))
	if key == _cut_key:
		return
	_cut_key = key
	var data := PackedFloat32Array()
	var labels: Array = []
	for e in pick:
		var inv: Transform3D = _cuts[e[1]]["inv"]
		for v in [inv.basis.x, inv.basis.y, inv.basis.z]:      # one mat4, a column at a time
			data.append_array(PackedFloat32Array([v.x, v.y, v.z, 0.0]))
		data.append_array(PackedFloat32Array([inv.origin.x, inv.origin.y, inv.origin.z, 1.0]))
		if not labels.has(_cuts[e[1]]["label"]):
			labels.append(_cuts[e[1]]["label"])
	data.resize(64 * 4)
	for m in _mats.values():
		_set_cuts(m, pick.size(), data)
	for lb in _cut_labels:
		if not labels.has(lb):
			for m in Kit.cuts.get(lb, []):
				_set_cuts(m, 0, data)
	for lb in labels:
		for m in Kit.cuts.get(lb, []):
			_set_cuts(m, pick.size(), data)
	_cut_labels = labels

func _set_cuts(m: ShaderMaterial, n: int, data: PackedFloat32Array) -> void:
	m.set_shader_parameter("cut_count", n)
	if n > 0:
		m.set_shader_parameter("cut_inv", data)

# ------------------------------------------------------------ building it
func furnish(node: Node3D, w: float, d: float, h: float, t: float, high: float, doors: Array, label: String) -> void:
	begin(node, high, 0.0, label)
	var ix := w / 2.0 - t
	var iz := d / 2.0 - t
	_wall_t = t
	_ext = Vector2(ix, iz)
	_label = label
	for dx in doors:             # the way in stays clear
		_holes.append({"p": Vector2(dx, iz), "w": 2.6, "h": 2.5, "x": true})
		_taken.append(Rect2(dx - 1.3, iz - 2.2, 2.6, 2.4))
	var all := Rect2(-ix, -iz, ix * 2.0, iz * 2.0)
	_all = all
	var tall := ih
	if label.begins_with("Block") or label.begins_with("Khru") or label.begins_with("Tower"):
		_block(all, doors, h)
		tall = ih * STOREYS
	elif label == "School No. 2":
		_school(all)
	elif label == "School gym":
		_gym(all)
	elif label == "Kindergarten":
		_kindergarten(all, doors)
	elif label == "Grocery store":
		_grocery(all)
	elif label == "Boiler house":
		_boiler(all)
	elif label.begins_with("Garages"):
		_garages(all, doors)
	elif label == "Transformer substation":
		_substation(all)
	elif label == "Kiosk":
		_kiosk(all)
	elif label.begins_with("Camp dormitory"):
		_dormitory(all, label.ends_with("2"))
	elif label == "Camp canteen":
		_canteen(all)
	elif label == "Church":
		_church(all)
	elif label == "Camp boiler house":
		_camp_boiler(all)
	else:
		_office(all)
	finish(Vector2(w, d).length() * 0.5 + 34.0)
	_probe(Vector3(0, tall / 2.0, 0), Vector3(ix * 2.0 + 0.5, tall + 0.3, iz * 2.0 + 0.5), Color(0.72, 0.80, 0.86), true)

func begin(node: Node3D, high: float, floor_: float, seed_: String) -> void:
	b = node
	ih = high
	deep = floor_
	r.seed = hash(seed_)
	_wall_t = -1.0
	_holes.clear()
	_taken.clear()
	_high.clear()
	_shell.clear()
	_leaves.clear()
	_segs.clear()
	_stairs.clear()
	_all = Rect2(-500, -500, 1000, 1000)

## No daylight comes through the walls: what is left is this.
func _probe(at: Vector3, size: Vector3, c: Color, day: bool) -> void:
	var p := ReflectionProbe.new()
	p.position = at
	p.size = size
	p.interior = true
	p.intensity = 0.15
	p.max_distance = 1.0
	p.cull_mask = 0
	p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	p.ambient_color = c
	p.ambient_color_energy = 0.3
	p.blend_distance = 0.1
	b.add_child(p)
	if day:
		_probes.append(p)

## Put up the walls drawn so far.
func finish(far: float) -> void:
	_hang_doors(Rect2(-500, -500, 1000, 1000))
	var m := ArrayMesh.new()
	for mat in _shell:
		(_shell[mat] as SurfaceTool).commit(m)
		m.surface_set_material(m.get_surface_count() - 1, mat)
	_shell.clear()
	if m.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	mi.visibility_range_end = far
	b.add_child(mi)

# ---- surfaces
func wall_mat(style: int, base: Color, ink: Color, o := {}) -> ShaderMaterial:
	var key := str([style, base, ink, o, deep])
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/interior.gdshader")
	var all := {"style": style, "base": base, "ink": ink, "noise_tex": Kit.noise(), "floor_y": deep, "plaster": Game.tex("res://assets/tex/Plaster007_Color.jpg"), "mould": Game.tex("res://assets/tex/Wallpaper002C_Color.jpg")}
	all.merge(o, true)
	for e in all:
		m.set_shader_parameter(e, all[e])
	_mats[key] = m
	return m

func painted(ink: Color, line := 1.55, base := Color(0.60, 0.58, 0.52)) -> Material:
	return wall_mat(0, base, ink, {"line_y": line})

func paper() -> Material:
	var sets := [[Color(0.60, 0.52, 0.36), Color(0.40, 0.23, 0.14)], [Color(0.50, 0.53, 0.40), Color(0.25, 0.31, 0.20)], [Color(0.62, 0.54, 0.46), Color(0.46, 0.20, 0.18)], [Color(0.46, 0.50, 0.54), Color(0.22, 0.28, 0.37)], [Color(0.60, 0.53, 0.30), Color(0.52, 0.36, 0.13)], [Color(0.62, 0.57, 0.50), Color(0.40, 0.36, 0.28)]]
	var s: Array = sets[r.randi() % sets.size()]
	return wall_mat(1, s[0], s[1], {"pattern": r.randi() % 4})

func tiled(ink: Color, line := 1.7, tint := Color(0.62, 0.63, 0.58)) -> Material:
	return wall_mat(2, tint, ink, {"line_y": line, "tile": 1.2, "tex": Game.tex("res://assets/tex/Tiles133A_Color.jpg")})

func flooring(tex: String, tile: float, tint: Color) -> Material:
	return wall_mat(3, tint, Color.BLACK, {"tile": tile, "tex": Game.tex("res://assets/tex/%s_Color.jpg" % tex), "rough_tex": Game.tex("res://assets/tex/%s_Roughness.jpg" % tex)})

func parquet() -> Material: return flooring("WoodFloor052", 1.6, Color(0.50, 0.46, 0.42))
func boards() -> Material: return flooring("Planks033B", 1.8, Color(0.62, 0.46, 0.36))
func stone() -> Material: return flooring("Terrazzo012", 1.6, Color(0.40, 0.39, 0.37))
func tiles() -> Material: return flooring("Tiles133A", 1.2, Color(0.46, 0.36, 0.31))
func lino() -> Material: return flooring("Tiles133A", 3.6, Color(0.42, 0.40, 0.30))
func bare() -> Material: return flooring("Concrete032", 2.6, Color(0.66, 0.65, 0.63))
func ceiling() -> Material: return wall_mat(0, Color(0.58, 0.56, 0.51), Color(0.5, 0.5, 0.5), {"line_y": -99.0, "worn": 0.85})

func _quad(m: Material, o: Vector3, ex: Vector3, ey: Vector3, n: Vector3) -> void:
	if not _shell.has(m):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_shell[m] = s
	var st: SurfaceTool = _shell[m]
	var v := [[o, Vector2(0, 1)], [o + ex, Vector2(1, 1)], [o + ex + ey, Vector2(1, 0)], [o + ey, Vector2(0, 0)]]
	var order := [0, 1, 2, 0, 2, 3] if ex.cross(ey).dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]
	for i in order:
		st.set_normal(n)
		st.set_uv(v[i][1])
		st.add_vertex(v[i][0])

## A box to look at (turned by `bs`).
func _box(m: Material, c: Vector3, s: Vector3, bs := Basis()) -> void:
	for a in 3:
		for side in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[a] = side
			var ex := Vector3.ZERO
			var ey := Vector3.ZERO
			ex[(a + 1) % 3] = s[(a + 1) % 3]
			ey[(a + 2) % 3] = s[(a + 2) % 3]
			_quad(m, c + bs * (n * s[a] * 0.5 - ex * 0.5 - ey * 0.5), bs * ex, bs * ey, bs * n)

## A box to bump into.
func _solid(c: Vector3, s: Vector3, bs := Basis()) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	cs.transform = Transform3D(bs, c)
	world._body_for(b).add_child(cs)

func _spot(x: float, z: float, what := "") -> void:
	spots.append([b.global_transform * Vector3(x, deep + 0.1, z), str(b.get_meta("label")) + " " + what])

# ---- rooms
## Mark a doorway: do this before the walls around it. `along_x`: its wall runs along x.
func _door(at: Vector2, width: float, along_x: bool, leaf := "", high := DOOR_H) -> void:
	_holes.append({"p": at, "w": width, "h": high, "x": along_x})
	var s := Vector2(width + 0.1, 1.9) if along_x else Vector2(1.9, width + 0.1)
	_taken.append(Rect2(at - s / 2.0, s))
	var m := Game.mat("Planks037A", 1.0, Color(0.78, 0.62, 0.48))     # painted-over, worn boards
	var along := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var th := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var c := Vector3(at.x, deep, at.y)
	for side in [-1.0, 1.0]:
		_box(m, c + along * side * (width / 2.0 - 0.03) + Vector3(0, high / 2.0, 0), along * 0.07 + Vector3(0, high, 0) + th * 0.2)
	_box(m, c + Vector3(0, high - 0.03, 0), along * width + Vector3(0, 0.07, 0) + th * 0.2)
	if leaf != "" and Kit.has(THINGS[leaf][0]):
		_leaves.append([at, width, along_x, leaf])

## Hang the doors in this part of the building, standing open. Do this once its walls are
## known and before the furniture: a door swings only where there's nothing in its way.
func _hang_doors(rc: Rect2) -> void:
	for e in _leaves.duplicate():
		if not rc.grow(0.3).has_point(e[0]):
			continue
		_leaves.erase(e)
		var along := Vector3(1, 0, 0) if e[2] else Vector3(0, 0, 1)
		var th := Vector3(0, 0, 1) if e[2] else Vector3(1, 0, 0)
		var c := Vector3(e[0].x, deep, e[0].y)
		var it := _item(e[3])
		var long: float = (it["size"] as Vector3).x
		var first := r.randi() % 4
		for n in 4:
			var side := 1.0 if (first + n) % 2 else -1.0
			var into := 1.0 if (first + n) % 4 < 2 else -1.0
			var hinge: Vector3 = c + along * side * (float(e[1]) / 2.0 - 0.05)
			var dir := (along * -side).rotated(Vector3.UP, r.randf_range(2.95, 3.05) * into)
			var out := th * 0.09 * signf(dir.dot(th))
			var tip := hinge + dir * long
			var q := Rect2(hinge.x + out.x, hinge.z + out.z, 0.0, 0.0).expand(Vector2(tip.x + out.x, tip.z + out.z)).grow(0.05)
			if not _door_fits(q, e):
				continue
			_taken.append(q.grow(0.05))
			_put(it, hinge + dir * long * 0.5 + out, Basis(Vector3.UP, atan2(dir.x, dir.z) - PI / 2.0).scaled_local(Vector3(1, 1, 0.3)))
			break

func _door_fits(q: Rect2, e: Array) -> bool:
	if not _all.encloses(q):
		return false
	for s in _stairs:
		if s.intersects(q):
			return false
	for s in _segs:
		var p0: Vector2 = s[0]
		var p1: Vector2 = s[1]
		var is_x := absf(p1.x - p0.x) > absf(p1.y - p0.y)
		if is_x == e[2] and absf((p0.y - e[0].y) if is_x else (p0.x - e[0].x)) < 0.2:
			continue          # the wall it hangs on
		if Rect2(p0, Vector2.ZERO).expand(p1).grow(G + 0.02).intersects(q):
			return false
	for h in _holes:
		if h["p"] == e[0]:
			continue
		var half: Vector2 = Vector2(h["w"] / 2.0, 0.35) if h["x"] else Vector2(0.35, h["w"] / 2.0)
		if Rect2(h["p"] - half, half * 2.0).intersects(q):
			return false
	return true

func _in_wall(p0: Vector2, p1: Vector2) -> Array:
	var out := []
	var along_x := absf(p1.x - p0.x) > absf(p1.y - p0.y)
	for h in _holes:
		if h["x"] != along_x:
			continue
		var q: Vector2 = h["p"]
		if along_x and absf(q.y - p0.y) < 0.35 and q.x > minf(p0.x, p1.x) - 0.1 and q.x < maxf(p0.x, p1.x) + 0.1:
			out.append([absf(q.x - p0.x), h["w"], h["h"]])
		elif not along_x and absf(q.x - p0.x) < 0.35 and q.y > minf(p0.y, p1.y) - 0.1 and q.y < maxf(p0.y, p1.y) + 0.1:
			out.append([absf(q.y - p0.y), h["w"], h["h"]])
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out

## [from, to, bottom] pieces of a wall with its doorways cut out.
func _pieces(p0: Vector2, p1: Vector2) -> Array:
	var out := []
	var at := 0.0
	var l := p0.distance_to(p1)
	for h in _in_wall(p0, p1):
		var from := clampf(h[0] - h[1] / 2.0, 0.0, l)
		var to := clampf(h[0] + h[1] / 2.0, 0.0, l)
		if from > at + 0.01:
			out.append([at, from, 0.0])
		if to > from:
			out.append([from, to, h[2]])
		at = maxf(at, to)
	if l > at + 0.01:
		out.append([at, l, 0.0])
	return out

## A partition to bump into; the rooms on either side bring the plaster.
func _wall(p0: Vector2, p1: Vector2) -> void:
	_segs.append([p0, p1])
	var dir := (p1 - p0).normalized()
	for e in _pieces(p0, p1):
		var c: Vector2 = p0 + dir * (e[0] + e[1]) / 2.0
		var hgt: float = ih - e[2]
		var l: float = e[1] - e[0]
		_solid(Vector3(c.x, deep + e[2] + hgt / 2.0, c.y), Vector3(absf(dir.x) * l + absf(dir.y) * G * 2.0, hgt, absf(dir.y) * l + absf(dir.x) * G * 2.0))
		if e[2] == 0.0:
			var q0: Vector2 = p0 + dir * e[0]
			var q1: Vector2 = p0 + dir * e[1]
			var w0: Vector3 = b.global_transform * Vector3(q0.x, 0, q0.y)
			var w1: Vector3 = b.global_transform * Vector3(q1.x, 0, q1.y)
			walls.append([Vector2(w0.x, w0.z), Vector2(w1.x, w1.z)])

func _line(rc: Rect2, side: String) -> Array:      # [from, to, inward]
	match side:
		"N": return [rc.position, Vector2(rc.end.x, rc.position.y), Vector2(0, 1)]
		"S": return [Vector2(rc.position.x, rc.end.y), rc.end, Vector2(0, -1)]
		"W": return [rc.position, Vector2(rc.position.x, rc.end.y), Vector2(1, 0)]
		_: return [Vector2(rc.end.x, rc.position.y), rc.end, Vector2(-1, 0)]

## Paint a room.
func _room(rc: Rect2, wm: Material, fm: Material, open_to := -INF, gap := Rect2()) -> void:      # no ceiling as far as z = open_to; no floor in gap
	for side in ["N", "S", "W", "E"]:
		var l := _line(rc, side)
		var n := Vector3(l[2].x, 0, l[2].y)
		var dir: Vector2 = (l[1] - l[0]).normalized()
		for e in _pieces(l[0], l[1]):
			var o: Vector2 = l[0] + dir * e[0] + l[2] * G
			_quad(wm, Vector3(o.x, deep + e[2], o.y), Vector3(dir.x, 0, dir.y) * (e[1] - e[0]), Vector3(0, ih - e[2], 0), n)
	var o3 := Vector3(rc.position.x, deep + 0.055, rc.position.y)
	if gap.has_area():          # a stairwell down: the floor goes round it
		for q in [Rect2(rc.position.x, rc.position.y, rc.size.x, gap.position.y - rc.position.y), Rect2(rc.position.x, gap.end.y, rc.size.x, rc.end.y - gap.end.y),
				Rect2(rc.position.x, gap.position.y, gap.position.x - rc.position.x, gap.size.y), Rect2(gap.end.x, gap.position.y, rc.end.x - gap.end.x, gap.size.y)]:
			if q.size.x > 0.01 and q.size.y > 0.01:
				_quad(fm, Vector3(q.position.x, o3.y, q.position.y), Vector3(q.size.x, 0, 0), Vector3(0, 0, q.size.y), Vector3.UP)
	else:
		_quad(fm, o3, Vector3(rc.size.x, 0, 0), Vector3(0, 0, rc.size.y), Vector3.UP)
	var from := maxf(rc.position.y, open_to)
	_quad(ceiling(), Vector3(o3.x, o3.y + minf(ih, 3.3) - (0.085 if ih > 2.9 or deep < 0.0 else 0.25), from), Vector3(rc.size.x, 0, 0), Vector3(0, 0, rc.end.y - from), Vector3.DOWN)

# ---- things
func _item(key: String) -> Dictionary:
	var e: Array = THINGS[key]
	var o := CLOSE.merged({"size": e[1], "axis": e[2], "yaw": float(e[3])})
	if float(e[1]) < 1.0:
		o["shadow"] = false
	if e.size() > 4:
		o.merge(e[4], true)
	return Kit.item(e[0], o)

func _put(it: Dictionary, at: Vector3, bs := Basis()) -> void:
	Kit.add(it, b.global_transform * Transform3D(bs, at))

func _fits(q: Rect2, tall: bool) -> bool:
	for k in _taken:
		if k.intersects(q):
			return false
	if tall:
		for k in _high:
			if k.intersects(q):
				return false
	return true

## Stand something with its back to a wall of the room: at `at` (a share of the
## wall's length) or wherever there's space. `sides`: "NSWE" to choose from.
## Returns the place, or nothing. `loot`: what to call it when you search it.
func _against(rc: Rect2, key: String, sides := "NSWE", at := -1.0, loot := "") -> Dictionary:
	var it := _item(key)
	if not it["ok"]:
		return {}
	var sz: Vector3 = it["size"]
	for n in 24:
		var side := sides[r.randi() % sides.length()]
		var l := _line(rc, side)
		var along: Vector2 = (l[1] - l[0]).normalized()
		var len: float = (l[1] - l[0]).length()
		if len < sz.x + 0.2:
			continue
		var u := len * at if at >= 0.0 and n < 4 else lerpf(sz.x / 2.0 + 0.1, len - sz.x / 2.0 - 0.1, r.randf() if n % 3 else roundf(r.randf()))
		u = clampf(u, sz.x / 2.0 + 0.09, len - sz.x / 2.0 - 0.09)
		var inw: Vector2 = l[2]
		var c: Vector2 = l[0] + along * u + inw * (G + sz.z / 2.0 + 0.02)
		var s := Vector2(absf(along.x) * sz.x + absf(inw.x) * sz.z, absf(along.y) * sz.x + absf(inw.y) * sz.z)
		var q := Rect2(c - s / 2.0, s)
		if _fits(q, sz.y > 1.1):
			return _stand(it, c, atan2(inw.x, inw.y), q, loot)
	return {}

## Stand something in the open, at a point.
func _at(key: String, at: Vector2, yaw := 0.0, loot := "", solid := true) -> Dictionary:
	var it := _item(key)
	if not it["ok"]:
		return {}
	var sz: Vector3 = it["size"]
	var a := deg_to_rad(yaw)
	var s := Vector2(absf(cos(a)) * sz.x + absf(sin(a)) * sz.z, absf(sin(a)) * sz.x + absf(cos(a)) * sz.z)
	return _stand(it, at, a, Rect2(at - s / 2.0, s), loot, solid)

func _stand(it: Dictionary, c: Vector2, yaw: float, q: Rect2, loot := "", solid := true) -> Dictionary:
	if not it["ok"]:
		return {}
	var sz: Vector3 = it["size"]
	var bs := Basis(Vector3.UP, yaw)
	var at := Vector3(c.x, deep + 0.05, c.y)
	_put(it, at, bs)
	_taken.append(q)
	if loot != "":
		var crate := StaticBody3D.new()
		crate.set_script(world.CrateScript)
		crate.collision_layer = Game.LAYER_WORLD
		b.add_child(crate)
		crate.transform = Transform3D(bs, at + Vector3(0, sz.y / 2.0, 0))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		crate.add_child(cs)
		crate.where = b.get_meta("label")
		crate.what = loot
		crate.refill(true)
		world.crates.append(crate)
	elif solid and sz.y > 0.25:
		_solid(at + Vector3(0, sz.y / 2.0, 0), sz * Vector3(0.94, 1.0, 0.94), bs)
	return {"at": at, "top": at.y + sz.y, "size": sz, "bs": bs}

## Put something small on top of what `_against` or `_at` returned.
func _on(place: Dictionary, key: String, dx := 0.0, dz := 0.0, yaw := 0.0, top := -1.0) -> void:
	if place.is_empty():
		return
	var it := _item(key)
	if it["ok"]:
		var y: float = place["top"] if top < 0.0 else place["at"].y + top
		var bs: Basis = place["bs"]
		var at: Vector3 = place["at"] + bs * Vector3(dx, 0, dz)
		at.y = y - 0.01
		_put(it, at, bs * Basis(Vector3.UP, deg_to_rad(yaw)))

## Hang something on a wall.
func _hang(rc: Rect2, key: String, side: String, at: float, y: float) -> void:
	var it := _item(key)
	if not it["ok"]:
		return
	var l := _line(rc, side)
	var u := _clear_of_doors(l, at, (it["size"] as Vector3).x, y)
	if u < 0.0:
		return
	var c: Vector2 = (l[0] as Vector2).lerp(l[1], u) + l[2] * (G + (it["size"] as Vector3).z / 2.0 + 0.012)
	_put(it, Vector3(c.x, deep + y, c.y), Basis(Vector3.UP, atan2(l[2].x, l[2].y)))

	if key == "blackboard":
		var chalk := world._letter(b, Vector3(c.x, deep + y + it["size"].y * 0.55, c.y) + Vector3(l[2].x, 0, l[2].y) * (it["size"].z / 2.0 + 0.01), "Эвакуация   14:00\nСбор у школы", 0.18, Color("d9d7c6"), true) as Label3D
		chalk.rotation.y = atan2(l[2].x, l[2].y)

func _note(rc: Rect2, side: String, share: float, y: float, words: String, scale_: float) -> void:
	var l := _line(rc, side)
	var u := _clear_of_doors(l, share, 0.54, y)
	if u < 0:
		return
	var c: Vector2 = l[0].lerp(l[1], u) + l[2] * (G + 0.018)
	var basis_ := Basis(Vector3.UP, atan2(l[2].x, l[2].y))
	var at := Vector3(c.x, deep + y, c.y)
	var sheet := world.patina(Color("a08c6b"), true, "res://assets/art/home.svg" if words.is_empty() else "") as ShaderMaterial
	_quad(sheet, at + basis_ * Vector3(-0.27, -0.21, 0.003), basis_.x * 0.54, Vector3.UP * 0.42, basis_.z)
	if words.is_empty():
		return
	var note := world._letter(b, at + basis_.z * 0.008, words, scale_, Color("472821"), true, 0.49) as Label3D
	note.basis = basis_

## The nearest place on a wall (a share of its length) that's not across a doorway; -1 if there's none.
func _clear_of_doors(l: Array, at: float, wide: float, y: float) -> float:
	var long: float = (l[1] as Vector2).distance_to(l[0])
	var half := wide / 2.0 + 0.12
	var best := -1.0
	for i in 81:
		var u := at * long + 0.05 * ceilf(i / 2.0) * (1.0 if i % 2 else -1.0)
		var ok := i == 0 or (u > half and u < long - half)
		for h in _in_wall(l[0], l[1]):
			if y < float(h[2]) and absf(u - float(h[0])) < float(h[1]) / 2.0 + half:
				ok = false
		if ok:
			best = u / long
			break
	return best

func _poster(rc: Rect2, side: String, at: float, y := 1.35) -> void:
	_hang(rc, "poster%d" % (r.randi() % 7 + 1), side, at, y)

## A window in an outside wall: dirty glass, a sill, a radiator, curtains or boards.
func _window(rc: Rect2, side: String, at: float, w := 1.5, o := {}) -> void:
	var l := _line(rc, side)
	var along2: Vector2 = (l[1] - l[0]).normalized()
	var p: Vector2 = (l[0] as Vector2).lerp(l[1], at) + l[2] * (G + 0.01)
	var along := Vector3(along2.x, 0, along2.y)
	var n := Vector3(l[2].x, 0, l[2].y)
	var sill: float = o.get("sill", 0.85)
	var hgt: float = o.get("h", 1.5)
	var c := Vector3(p.x, deep + sill + hgt / 2.0, p.y)
	var fm := Game.mat("PaintedPlaster016", 0.8, Color(0.95, 0.97, 0.97))
	_quad(_pane, c - along * w / 2.0 - Vector3(0, hgt / 2.0, 0) + n * 0.005, along * w, Vector3(0, hgt, 0), n)
	var bar := func(u: float, y: float, bw: float, bh: float, deep_: float) -> void:
		_box(fm, c + along * u + Vector3(0, y, 0) + n * deep_ / 2.0, Vector3(absf(along.x) * bw + absf(n.x) * deep_, bh, absf(along.z) * bw + absf(n.z) * deep_))
	for s in [-1.0, 1.0]:
		bar.call(s * w / 2.0, 0.0, 0.10, hgt + 0.1, 0.07)
	bar.call(0.0, hgt / 2.0, w + 0.1, 0.10, 0.07)
	bar.call(w * 0.14, 0.0, 0.06, hgt, 0.04)
	bar.call(-w * 0.18, hgt * 0.22, w * 0.62, 0.05, 0.04)
	bar.call(0.0, -hgt / 2.0 - 0.02, w + 0.3, 0.05, 0.24)       # sill
	var boarded: bool = r.randf() < o.get("boards", 0.15)
	if boarded:
		_quad(_glow, c - along * (w + 0.2) / 2.0 - Vector3(0, hgt / 2.0, 0) - n * 0.03, along * (w + 0.2), Vector3(0, hgt, 0), n)
		for i in 4:
			_box(_plank, c + Vector3(0, hgt * (-0.36 + 0.24 * i), 0) + n * 0.10, Vector3(absf(along.x) * (w + 0.25) + 0.03, 0.19, absf(along.z) * (w + 0.25) + 0.03), Basis(n, r.randf_range(-0.07, 0.07)))
	elif r.randf() < o.get("curtains", 0.6):
		var wide := r.randf_range(0.25, 0.5)
		var drop := hgt + 0.55
		for s in [-1.0, 1.0]:
			if r.randf() < 0.2:
				continue
			var u0: float = s * (w / 2.0 + 0.18)
			for i in 6:               # folds
				var a: Vector3 = c + along * (u0 - s * wide * i / 6.0) + n * (0.10 + 0.05 * (i % 2))
				var e: Vector3 = c + along * (u0 - s * wide * (i + 1) / 6.0) + n * (0.10 + 0.05 * ((i + 1) % 2))
				_quad(_cloth, a + Vector3(0, hgt / 2.0 + 0.12 - drop, 0), e - a, Vector3(0, drop, 0), (n + along * 0.5 * (1.0 if i % 2 else -1.0)).normalized())
		_box(fm, c + Vector3(0, hgt / 2.0 + 0.14, 0) + n * 0.12, Vector3(absf(along.x) * (w + 0.6) + 0.025, 0.025, absf(along.z) * (w + 0.6) + 0.025))
	var hw := Vector2(absf(along2.x) * w + absf(l[2].x) * 0.9, absf(along2.y) * w + absf(l[2].y) * 0.9)
	_high.append(Rect2(p + (l[2] as Vector2) * 0.45 - hw / 2.0, hw))
	if o.get("radiator", true):
		_put(_item("radiator"), Vector3(p.x, deep + 0.10, p.y) + n * 0.12, Basis(Vector3.UP, atan2(n.x, n.z)))
	if not boarded and _wall_t > 0.0:
		_reveal(p, along, n, w, hgt, c.y)
	if not boarded:
		var sl := SpotLight3D.new()
		sl.position = c + n * 0.12 + Vector3(0, 0.2, 0)
		sl.spot_range = 8.5
		sl.spot_angle = 68.0
		sl.spot_angle_attenuation = 0.7
		sl.spot_attenuation = 0.8
		sl.light_specular = 0.15
		sl.light_volumetric_fog_energy = 2.4
		sl.distance_fade_enabled = true
		sl.distance_fade_begin = 22.0
		sl.distance_fade_length = 10.0
		b.add_child(sl)
		sl.basis = Basis.looking_at((n + Vector3(0, -0.38, 0)).normalized())
		_windows.append(sl)

## What is seen through a window once it is opened (_open_windows): the box to cut out of the wall layers,
## and a plaster lining round it, inside the wall, so that the opening has a reveal instead of a hollow wall.
## `p` is the glass, `n` points into the room, `y` the middle of the window.
func _reveal(p: Vector2, along: Vector3, n: Vector3, w: float, hgt: float, y: float) -> void:
	var plane := p - Vector2(n.x, n.z) * 0.01          # the room wall
	var out_ := absf(plane.x) if absf(n.x) > 0.5 else absf(plane.y)
	if absf(out_ - (_ext.x if absf(n.x) > 0.5 else _ext.y) + G) > 0.1:
		return          # not in an outer wall
	var hw := w / 2.0 - 0.02
	var hh := hgt / 2.0 - 0.02
	var wall := Vector3(plane.x, y, plane.y)
	var far := _wall_t + G + 0.7         # through the plain wall and the facade
	var half := (far + 0.005) / 2.0
	var box := Transform3D(Basis(along * hw, Vector3.UP * hh, n * half), wall - n * (far - 0.005) / 2.0)
	var wx: Transform3D = b.global_transform * box
	_cuts.append({"label": _label, "inv": wx.affine_inverse(), "pos": wx.origin})
	if _jamb == null:
		_jamb = Game.flat(Color(0.46, 0.44, 0.40), 0.95)
	var lin := _wall_t + G - 0.03         # as far as the outside face of the plain wall
	var th := 0.08
	var mid := wall - n * (lin / 2.0 + 0.01)
	var sz := func(u: float, v: float) -> Vector3:        # u across the window, v up, then the depth
		return Vector3(absf(along.x) * u + absf(n.x) * lin, v, absf(along.z) * u + absf(n.z) * lin)
	for s in [-1.0, 1.0]:
		_box(_jamb, mid + along * s * (hw + th / 2.0) + Vector3(0, 0, 0), sz.call(th, hgt + 2.0 * th - 0.04))
		_box(_jamb, mid + Vector3(0, s * (hh + th / 2.0), 0), sz.call(2.0 * hw, th))

## Rubbish on the floor.
func _mess(rc: Rect2, n: int, big := 0) -> void:
	if _small.is_empty():
		var o := {"range": 18.0, "shadow": false, "gi": false, "moss": 0.0, "dirt": 0.8, "sat": 0.7, "cell": 14.0}
		for i in 4:
			_small.append(Kit.item("paper", {"pick": "Paper_0%d" % (i + 1), "size": 0.34, "axis": "x", "bright": 0.7}.merged(o)))
		for i in [0, 1, 4, 6]:
			_small.append(Kit.item("newspapers", {"pick": "/Plane_%d/" % i if i == 0 else "/Plane_00%d_%d/" % [i, i], "size": 0.6, "axis": "x", "bright": 0.75}.merged(o)))
		_small.append(Kit.item("cans", {"pick": "Can_02", "size": 0.12, "axis": "x", "rust": 0.5}.merged(o)))
		_small.append(Kit.item("dirtybottle", {"size": 0.28, "axis": "z"}.merged(o)))
		_small.append(Kit.item("bottles", {"pick": "Material_001", "size": 0.3}.merged(o)))
	for i in n:
		var p := Vector3(r.randf_range(rc.position.x + 0.3, rc.end.x - 0.3), deep + 0.06, r.randf_range(rc.position.y + 0.3, rc.end.y - 0.3))
		_put(_small[r.randi() % _small.size()], p, Basis(Vector3.UP, r.randf() * TAU))
	for i in big:
		var it := _item(["brokenchair", "suitcase", "cardboard", "bucket", "rubble", "mattress"][r.randi() % 6])
		if not it["ok"]:
			continue
		var sz: Vector3 = it["size"]
		for t in 12:
			var c := Vector2(r.randf_range(rc.position.x + 0.8, rc.end.x - 0.8), r.randf_range(rc.position.y + 0.8, rc.end.y - 0.8))
			var q := Rect2(c - Vector2.ONE * maxf(sz.x, sz.z) * 0.5, Vector2.ONE * maxf(sz.x, sz.z))
			if _fits(q, false):
				_stand(it, c, r.randf() * TAU, q, "", false)
				break

const REDS := [[Color(0.28, 0.06, 0.05), Color(0.07, 0.05, 0.07)], [Color(0.24, 0.06, 0.05), Color(0.32, 0.22, 0.10)], [Color(0.14, 0.11, 0.07), Color(0.28, 0.07, 0.05)]]

func _rug(c: Vector2, s: Vector2, k: Array) -> void:
	_quad(wall_mat(4, k[0], k[1], {"tile": s.x / s.y}), Vector3(c.x - s.x / 2.0, deep + 0.07, c.y - s.y / 2.0), Vector3(s.x, 0, 0), Vector3(0, 0, s.y), Vector3.UP)

func _wall_rug(rc: Rect2, side: String, at: float, s: Vector2, y: float) -> void:
	var l := _line(rc, side)
	var along: Vector2 = (l[1] - l[0]).normalized()
	var p: Vector2 = (l[0] as Vector2).lerp(l[1], at) + l[2] * (G + 0.015)
	var k: Array = REDS[r.randi() % 3]
	_quad(wall_mat(4, k[0], k[1], {"tile": s.x / s.y}), Vector3(p.x - along.x * s.x / 2.0, deep + y, p.y - along.y * s.x / 2.0), Vector3(along.x, 0, along.y) * s.x, Vector3(0, s.y, 0), Vector3(l[2].x, 0, l[2].y))

# ------------------------------------------------------------ blocks of flats
func _block(all: Rect2, doors: Array, h: float) -> void:
	var ds := doors.duplicate()
	ds.sort()
	var depth := minf(all.size.y, 10.4)
	var front := all.end.y
	var back := front - depth
	var ink: Color = [Color(0.13, 0.22, 0.19), Color(0.12, 0.18, 0.26), Color(0.25, 0.18, 0.12), Color(0.16, 0.24, 0.16)][r.randi() % 4]
	# which flats are open: about half, at least one in every block
	var n := ds.size() * 2
	var open := []
	for i in n:
		open.append(r.randf() < 0.45)
	if not true in open:
		open[r.randi() % n] = true
	if all.size.y > depth + 0.5:
		_wall(Vector2(all.position.x, back), Vector2(all.end.x, back))
	for i in ds.size():
		var x0: float = all.position.x if i == 0 else (ds[i - 1] + ds[i]) / 2.0
		var x1: float = all.end.x if i == ds.size() - 1 else (ds[i] + ds[i + 1]) / 2.0
		if i > 0:
			_wall(Vector2(x0, back), Vector2(x0, front))
		var s0: float = ds[i] - 1.65
		var s1: float = ds[i] + 1.65
		var entry := front - 5.05
		for k in 2:
			if open[i * 2 + k]:
				_door(Vector2(s0 if k == 0 else s1, entry), 1.5, false, "wooddoor")
		for x in [s0, s1]:
			_wall(Vector2(x, back), Vector2(x, front))
		_stairwell(Rect2(s0, back, 3.3, depth), ink, open[i * 2], open[i * 2 + 1], h)
		for k in 2:
			if open[i * 2 + k]:
				_flat(Rect2(x0, back, s0 - x0, depth) if k == 0 else Rect2(s1, back, x1 - s1, depth), k == 1, entry)

func _stairwell(rc: Rect2, ink: Color, open_l: bool, open_r: bool, h: float) -> void:
	var x := rc.get_center().x
	var f := rc.end.y
	_room(rc, painted(ink), stone(), f - 6.0)
	# shut doors
	for k in 2:
		if not (open_l if k == 0 else open_r):
			_hang(rc, "steeldoor", "W" if k == 0 else "E", (rc.size.y - 5.05) / rc.size.y, 0.05)
	# mailboxes, meters
	for i in 8:
		_hang(rc, "mailbox", "E", (rc.size.y - 1.4 - 0.34 * (i % 4)) / rc.size.y, 1.1 + 0.44 * int(i / 4.0))
	_hang(rc, "elpanel", "W", (rc.size.y - 3.2) / rc.size.y, 1.2)
	_hang(rc, "radiator", "W", (rc.size.y - 1.7) / rc.size.y, 0.12)
	if h > 20.0:                 # a lift that hasn't come for a long time
		var lx := rc.end.x - G
		_box(Game.mat("Metal032", 0.8, Color(0.18, 0.18, 0.17)), Vector3(lx - 0.03, 1.05, f - 3.55), Vector3(0.08, 2.15, 1.15))
		for s in [-1.0, 1.0]:
			_box(Game.mat("Rust009", 1.5, Color(0.34, 0.36, 0.36)), Vector3(lx - 0.07, 1.03, f - 3.55 + s * 0.245), Vector3(0.05, 2.0, 0.47))
		_box(Game.flat(Color(0.35, 0.05, 0.03), 0.6), Vector3(lx - 0.03, 1.2, f - 2.8), Vector3(0.04, 0.16, 0.1))
	# the stairs: up along the left wall, a landing, then back, storey after storey; nobody gets any further
	var top := 1.65
	var run := 2.8
	var z0 := f - 6.0
	var steps := 10
	var sm := Game.mat("Terrazzo012", 1.2, Color(0.36, 0.35, 0.33))
	var slope := atan2(top, run)
	var long := Vector2(top, run).length()
	_solid(Vector3(x - 0.8, top / 2.0 - 0.13, z0 - run / 2.0), Vector3(1.56, 0.2, long), Basis(Vector3.RIGHT, slope))
	_solid(Vector3(x + 0.8, top * 1.5 - 0.13, z0 - run / 2.0), Vector3(1.56, 0.2, long), Basis(Vector3.RIGHT, -slope))
	var ld := z0 - run - rc.position.y
	_solid(Vector3(x, top - 0.1, rc.position.y + ld / 2.0), Vector3(3.15, 0.2, ld))
	var rail := Game.mat("Metal032", 0.8, Color(0.14, 0.22, 0.17))
	for k in STOREYS:
		var y0 := ih * k
		for i in steps:
			var y := y0 + top * (i + 1) / steps
			_box(sm, Vector3(x - 0.8, y - 0.11, z0 - run * (i + 0.5) / steps), Vector3(1.5, 0.22, run / steps + 0.02))
			_box(sm, Vector3(x + 0.8, top + y - 0.11, z0 - run + run * (i + 0.5) / steps), Vector3(1.5, 0.22, run / steps + 0.02))
		_box(sm, Vector3(x, y0 + top - 0.1, rc.position.y + ld / 2.0), Vector3(3.15, 0.2, ld))
		for s in [0.0, 1.0]:
			var at: float = x - 0.06 + 0.12 * s
			# (the way up falls to +Z, the way on to -Z)
			_box(rail, Vector3(at, y0 + top * s + top / 2.0 + 0.85, z0 - run / 2.0), Vector3(0.05, 0.05, long), Basis(Vector3.RIGHT, slope if s == 0.0 else -slope))
			for i in 5:
				var t := (i + 0.5) / 5.0
				_box(rail, Vector3(at, y0 + top * s + top * (t if s == 0.0 else 1.0 - t) + 0.42, z0 - run * t), Vector3(0.02, 0.85, 0.02))
	for k in range(1, STOREYS):          # the storeys above
		deep = ih * k
		var wm := painted(ink)
		for side in ["N", "S", "W", "E"]:
			var l := _line(rc, side)
			var o: Vector2 = l[0] + l[2] * G
			var dir: Vector2 = l[1] - l[0]
			_quad(wm, Vector3(o.x, deep, o.y), Vector3(dir.x, 0, dir.y), Vector3(0, ih, 0), Vector3(l[2].x, 0, l[2].y))
		_box(sm, Vector3(x, deep - 0.14, z0 + 0.1), Vector3(3.15, 0.28, 0.2))         # the edge of the floor
		_quad(stone(), Vector3(rc.position.x, deep, z0), Vector3(rc.size.x, 0, 0), Vector3(0, 0, f - z0), Vector3.UP)
		if k > 1:
			_quad(ceiling(), Vector3(rc.position.x, deep - 0.03, z0), Vector3(rc.size.x, 0, 0), Vector3(0, 0, f - z0), Vector3.DOWN)
		for s in ["W", "E"]:
			_hang(rc, "steeldoor", s, (rc.size.y - 5.05) / rc.size.y, 0.0)
		_window(Rect2(rc.position.x, rc.position.y, rc.size.x, ld), "N", 0.3, 1.0, {"sill": top + 0.35, "h": 0.95, "radiator": false, "curtains": 0.0, "boards": 0.2})
	deep = 0.0
	_quad(ceiling(), Vector3(rc.position.x, ih * STOREYS - 0.03, rc.position.y), Vector3(rc.size.x, 0, 0), Vector3(0, 0, rc.size.y), Vector3.DOWN)
	_taken.append(Rect2(rc.position.x, rc.position.y, rc.size.x, rc.size.y - 5.9))
	_stairs.append(_taken[-1])
	# what blocks the way up
	_put(_item("mattress"), Vector3(x + 0.8, top + 0.25, z0 - run + 0.35), Basis.from_euler(Vector3(0.2, 0.4, 0.9)))
	_put(_item("wardrobe"), Vector3(x + 0.85, top + 0.3, z0 - run + 0.9), Basis.from_euler(Vector3(-0.5, 2.9, 0.15)))
	_solid(Vector3(x + 0.8, top + 0.9, z0 - run + 0.8), Vector3(1.5, 1.8, 1.0))
	_put(_item("rubble"), Vector3(x + 0.6, 0.03, z0 - 1.2))
	_mess(Rect2(rc.position.x, f - 6.0, rc.size.x, 5.8), 9)
	_window(Rect2(rc.position.x, rc.position.y, rc.size.x, ld), "N", 0.3, 1.0, {"sill": top + 0.35, "h": 0.95, "radiator": false, "curtains": 0.0, "boards": 0.3})

## One flat: hall, living room and perhaps a bedroom at the front, bathroom,
## kitchen and perhaps another bedroom at the back. `right`: it lies right of the stairs.
func _flat(rc: Rect2, right: bool, entry: float) -> void:
	flats += 1
	var f := rc.end.y
	var back := rc.position.y
	var h0 := entry - 0.95         # the hall
	var h1 := entry + 0.95
	var u := func(a: float) -> float:      # metres from the stairs
		return rc.position.x + a if right else rc.end.x - a
	var strip := func(a: float, e: float, z0: float, z1: float) -> Rect2:
		return Rect2(minf(u.call(a), u.call(e)), z0, absf(e - a), z1 - z0)
	var w := rc.size.x
	var two := w > 6.6
	var us := w * 0.54 if two else w
	var bw := 2.0 if w > 4.6 else 1.5
	var uk := minf(w, bw + 3.1)
	var uc := bw + minf(0.95, (uk - bw) / 2.0)
	if w - uk < 1.8:
		uk = w
	# doorways
	var ul := us - 1.5
	_door(Vector2(u.call(ul), h1), 1.5, true, "wooddoor")
	if two:
		_door(Vector2(u.call(us + 1.1), h1), 1.4, true, "wooddoor")
	_door(Vector2(u.call(bw / 2.0), h0), 0.95, true, "wooddoor")
	_door(Vector2(u.call(uc), h0), 1.5 if bw > 1.6 else 1.6, true)
	if uk < w:
		_door(Vector2(u.call(minf(uk + 1.0, w - 0.8)), h0), 1.4, true, "wooddoor")
	_wall(Vector2(rc.position.x, h1), Vector2(rc.end.x, h1))
	_wall(Vector2(rc.position.x, h0), Vector2(rc.end.x, h0))
	_wall(Vector2(u.call(bw), back), Vector2(u.call(bw), h0))
	if two:
		_wall(Vector2(u.call(us), h1), Vector2(u.call(us), f))
	if uk < w:
		_wall(Vector2(u.call(uk), back), Vector2(u.call(uk), h0))
	_hang_doors(rc)
	_spot(u.call(w * 0.5), entry, "hall")
	_spot(u.call(ul), h1 + 1.0, "living room")
	_spot(u.call(uc), h0 - 1.0, "kitchen")
	var out_side := "E" if right else "W"
	var in_side := "W" if right else "E"
	var wood := parquet() if r.randf() < 0.6 else boards()
	var hall: Rect2 = strip.call(0.0, w, h0, h1)
	_room(hall, paper(), lino())
	var chest := _against(hall, "drawers", out_side, 0.5, "drawers")
	# One story per hall. Use the same drawers and keep the path to the kitchen free.
	match flats:
		1:
			_on(chest, "suitcase")
			_note(hall, out_side, 0.5, 1.94, "26  АПРЕЛЯ\n1986", 0.092)
		3:
			_on(chest, "teddy", 0.1)
			_note(hall, out_side, 0.5, 1.7, "", 0)
		4:
			_on(chest, "water", -0.2)
			_on(chest, "jar", 0.08)
			_note(hall, out_side, 0.5, 1.8, "Перекрыть воду!\nКлюч у соседа", 0.075)
		6:
			_on(chest, "gp5")
			_note(hall, out_side, 0.5, 1.95, "СМЕНА  21:00\nПроверить рацию", 0.065)
		7:
			_on(chest, "phone", -0.2, 0, -20)
			_note(hall, out_side, 0.5, 1.72, "Мама звонила.\nАвтобус в 14:00", 0.075)
		8:
			_on(chest, "lantern", 0.16)
			_on(chest, "mug", -0.15)
			_note(hall, out_side, 0.5, 1.95, "Домой.\n30 лет спустя", 0.078)
		10:
			_on(chest, "globe", -0.18)
			_on(chest, "quartz", 0.22)
			_note(hall, out_side, 0.5, 1.85, "Урок географии\nРеки Полесья", 0.075)
		14:
			_note(hall, out_side, 0.5, 1.95, "Пробы почвы\nЛес  •  Сектор 4", 0.075)
		17:
			_on(chest, "backpack")
			_note(hall, out_side, 0.5, 1.98, "Ночую на крыше.\nЗдесь опять течёт.", 0.074)
		21:
			_on(chest, "lamp2", 0.18)
			_on(chest, "ta57", -0.21)
			_note(hall, out_side, 0.5, 1.95, "Линия оборвана\nу старого моста", 0.08)
	_mess(hall, 4)
	var living: Rect2 = strip.call(0.0, us, h1, f)
	_room(living, paper(), wood)
	_window(living, "S", 0.5, 1.7 if us > 4.0 else 1.4)
	_living(living, in_side, out_side)
	if two:
		var bed: Rect2 = strip.call(us, w, h1, f)
		_room(bed, paper(), wood)
		_window(bed, "S", 0.5, 1.4)
		_bedroom(bed)
	var bath: Rect2 = strip.call(0.0, bw, back, h0)
	_room(bath, tiled(Color(0.75, 0.85, 0.8)), tiles())
	_against(bath, "bath", "N" if bw > 1.6 else in_side, 0.5)
	_against(bath, "toilet", in_side + out_side, 0.35)
	_against(bath, "bucket")
	_mess(bath, 2)
	if flats in [4, 17]:
		var wet := Game.flat(Color(0.13, 0.16, 0.14, 0.62), 0.07).duplicate() as StandardMaterial3D
		wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wet.metallic_specular = 0.86
		var floor_area := bath.grow(-G)
		_quad(wet, Vector3(floor_area.position.x, 0.078, floor_area.position.y), Vector3.RIGHT * floor_area.size.x, Vector3.BACK * floor_area.size.y, Vector3.UP)
		_box(wet, Vector3(u.call(bw * 0.5), 0.067, h0), Vector3(0.6, 0.006, 0.9))
	var kit: Rect2 = strip.call(bw, uk, back, h0)
	_room(kit, painted([Color(0.30, 0.36, 0.30), Color(0.22, 0.31, 0.36), Color(0.42, 0.36, 0.22)][r.randi() % 3], 1.5), lino() if r.randf() < 0.5 else tiles())
	_window(kit, "N", 0.5, 1.4)
	_kitchen(kit)
	if uk < w:
		var bed2: Rect2 = strip.call(uk, w, back, h0)
		_room(bed2, paper(), wood)
		_window(bed2, "N", 0.5, 1.3)
		if bed2.size.x > 2.4:
			_bedroom(bed2)
		else:
			_against(bed2, "bookcase", out_side, 0.4)
			_against(bed2, "crib")
			_at("teddy", bed2.get_center(), r.randf() * 360.0, "", false)
			_mess(bed2, 3)

func _living(rc: Rect2, in_side: String, out_side: String) -> void:
	_rug(rc.get_center(), Vector2(minf(2.4, rc.size.x - 1.2), minf(1.6, rc.size.y - 1.2)), REDS[r.randi() % 3])
	var s := out_side if r.randf() < 0.6 else in_side
	var o := in_side if s == out_side else out_side
	var sofa := _against(rc, "sofa" if r.randf() < 0.5 else "sofa2", s, 0.5)
	if not sofa.is_empty():
		var l := _line(rc, s)
		_wall_rug(rc, s, inverse_lerp(l[0].y, l[1].y, sofa["at"].z), Vector2(2.3, 1.45), 1.0)
	var big: String = ["sideboard", "bookcase", "buffet"][r.randi() % 3]
	_against(rc, big, o, 0.3, "cabinet" if big != "bookcase" else "bookcase")
	var tv := _against(rc, "tvstand", o + "S")
	_on(tv, "tv", r.randf_range(-0.2, 0.2))
	# Fit the actual rotated mesh before reserving its footprint and collision.
	if flats != 7 or _against(rc, "fallen").is_empty():
		_against(rc, "armchair")
	if rc.size.x > 4.0:
		var tb := _against(rc, "table", "NS")
		_on(tb, "quartz", 0.1, 0.0, 15.0)
		_on(tb, "ashtray", -0.2, 0.15)
	_against(rc, "chair")
	_mess(rc, 7, 1)
	if r.randf() < 0.5:
		_poster(rc, s, 0.9)

func _bedroom(rc: Rect2) -> void:
	_against(rc, "bed", "NWE" if r.randf() < 0.5 else "WE")
	_against(rc, "wardrobe", "NSWE", -1.0, "wardrobe")
	var d := _against(rc, "drawers")
	_on(d, "lamp", -0.3, 0.0, 20.0)
	if r.randf() < 0.5:
		_against(rc, "chair")
	if r.randf() < 0.35:
		_hang(rc, "carpet", "W", 0.5, 0.9)
	_mess(rc, 4, 1)

func _kitchen(rc: Rect2) -> void:
	_against(rc, "gasstove", "WE", 0.2)
	_against(rc, "fridge", "WES", -1.0, "fridge")
	_against(rc, "kitchencab", "WE")
	var t := _against(rc, "table", "NWE")
	_on(t, "mug", 0.15, 0.1)
	var bottle := "vodka" if r.randf() < 0.5 else "jar"
	match flats:
		1:
			_on(t, "bread", -0.22, -0.05, 18)
			_on(t, "condmilk", 0.12, -0.17)
		6:
			_on(t, "r354", 0.0, -0.20)
			_on(t, "ashtray", -0.19, 0.21)
		7:
			_on(t, "bread", -0.16, -0.06, 32)
			_on(t, "mug", -0.18, 0.18)
		14:
			_on(t, "glassware", 0.0, -0.21)
			_on(t, "labjar", -0.16, 0.19)
		_:
			_on(t, bottle, -0.2, 0.0)
			_on(t, "conserve", 0.0, -0.25)
	_against(rc, "stool", "NWE")
	_against(rc, "chair")
	_mess(rc, 4)

# ------------------------------------------------------------ the rest
const SCHOOL_STAIR := Rect2(-1.25, -2.8, 2.5, 3.4)     # the way down to the lab: a hole in the library's floor, in front of its door (x, z; see World._lab)

func _school(all: Rect2) -> void:
	var z := all.end.y - 2.8          # corridor in front, classrooms behind it
	_taken.append(SCHOOL_STAIR.grow(0.3))
	_stairs.append(SCHOOL_STAIR.grow(0.3))
	var x0 := all.position.x
	var xs := [x0, x0 + all.size.x * 0.36, x0 + all.size.x * 0.64, all.end.x]
	var dx := [2.2, 0.0, 0.0]
	for i in 3:
		_door(Vector2((xs[i] + xs[i + 1]) / 2.0 + dx[i], z), 1.6, true, "wooddoor")
	_wall(Vector2(x0, z), Vector2(all.end.x, z))
	_hang_doors(all)
	var hall := Rect2(x0, z, all.size.x, 2.8)
	_room(hall, painted(Color(0.12, 0.20, 0.26)), stone())
	for i in 3:
		_window(hall, "S", [0.06, 0.5, 0.94][i], 1.6, {"curtains": 0.0})
	for k in 3:
		_against(hall, "locker", "W", 0.2 + 0.25 * k, "locker" if k == 1 else "")
	_against(hall, "bench", "N", 0.4)
	for k in 4:
		_poster(hall, "N", [0.06, 0.34, 0.6, 0.93][k])
	_mess(hall, 12, 2)
	for i in 3:
		var rc := Rect2(xs[i], all.position.y, xs[i + 1] - xs[i], z - all.position.y)
		if i > 0:
			_wall(rc.position, Vector2(rc.position.x, z))
		_spot(rc.get_center().x + dx[i], z - 1.4, "room %d" % i)
		_room(rc, painted(Color(0.18, 0.25, 0.18), 1.3), boards(), -INF, SCHOOL_STAIR if i == 1 else Rect2())
		for k in 2:
			_window(rc, "N", 0.28 + 0.44 * k, 1.8, {"curtains": 0.2, "boards": 0.1})
		if i == 1:             # the library, or what is left of it
			for k in 2:
				_against(rc, "bookcase", "WE", 0.25 + 0.3 * k)
			var d := _against(rc, "officedesk", "N", 0.5, "desk")
			_on(d, "globe", 0.3, 0.0, 0.0, 0.78)
			_against(rc, "filing", "WE")
			_hang(rc, "notice", "S", 0.2, 1.0)
			_mess(rc, 14, 1)
			continue
		_hang(rc, "blackboard", "W" if i == 0 else "E", 0.5, 0.95)
		var far := 1.0 if i == 0 else -1.0        # from the board into the room
		var bx := rc.position.x if i == 0 else rc.end.x
		var t := _at("sovdesk", Vector2(bx + far * 1.5, rc.position.y + 1.9), 90.0 * far, "teacher's desk")
		_on(t, "lamp2", 0.4, 0.0)
		if i == 0:
			_on(t, "globe", -0.4, 0.0)
		for col in 3:
			for row in 3:
				var c := Vector2(bx + far * (3.4 + col * 1.75), rc.position.y + 1.3 + row * 1.75)
				if c.x > rc.end.x - 0.7 or c.x < rc.position.x + 0.7 or (absf(c.x - rc.get_center().x - dx[i]) < 1.3 and row == 2) or r.randf() < 0.12:
					continue
				c += Vector2(r.randf_range(-0.15, 0.15), r.randf_range(-0.12, 0.12))
				_at("desk", c, -90.0 * far + r.randf_range(-12, 12))
				if r.randf() < 0.8:
					_at("schoolchair", c + Vector2(far * r.randf_range(0.5, 0.75), r.randf_range(-0.2, 0.2)), -90.0 * far + r.randf_range(-30, 30), "", false)
		_poster(rc, "S", 0.15)
		_mess(rc, 12, 1)

func _gym(all: Rect2) -> void:
	_room(all, painted(Color(0.14, 0.24, 0.20), 1.9), boards())
	for s in [["W", 0.5], ["E", 0.5], ["N", 0.15], ["N", 0.85]]:
		_window(all, s[0], s[1], 1.8, {"sill": 1.7, "h": 1.3, "radiator": false, "curtains": 0.0, "boards": 0.3})
	for k in 3:                # wall bars
		var x := all.get_center().x + (k - 1) * 1.1
		for s in [-0.48, 0.48]:
			_box(world.m_wood, Vector3(x + s, 1.35, all.position.y + 0.2), Vector3(0.06, 2.6, 0.12))
		for i in 11:
			_box(world.m_wood, Vector3(x, 0.25 + i * 0.22, all.position.y + 0.24), Vector3(0.94, 0.035, 0.05))
	_taken.append(Rect2(all.get_center().x - 1.7, all.position.y, 3.4, 0.5))
	var m := Game.flat(Color(0.30, 0.29, 0.25), 0.9)             # the lines of a ball court
	var q := all.grow(-1.2)
	for e in [[q.position.x, q.position.y, q.size.x, 0.06], [q.position.x, q.end.y, q.size.x, 0.06], [q.position.x, q.position.y, 0.06, q.size.y], [q.end.x, q.position.y, 0.06, q.size.y], [q.get_center().x, q.position.y, 0.06, q.size.y]]:
		_quad(m, Vector3(e[0], 0.062, e[1]), Vector3(e[2], 0, 0), Vector3(0, 0, e[3]), Vector3.UP)
	_against(all, "hoop", "W", 0.5)
	_against(all, "hoop", "E", 0.5)
	for k in 3:
		_at("mat", all.get_center() + Vector2(-2.2 + k * 1.2, -1.4 + 0.5 * k), 90.0 * (k % 2) + 8.0 * k, "", false)
	_at("bars", all.get_center() + Vector2(1.8, 1.2), 25.0)
	_against(all, "bench", "S", 0.15)
	_against(all, "locker", "S", 0.9, "locker")
	_against(all, "locker", "S", 0.82)
	_poster(all, "S", 0.25)
	_spot(0, -1.0)
	_mess(all, 12, 2)

func _kindergarten(all: Rect2, doors: Array) -> void:
	# lobby in the middle, the playroom on the left, the bedroom on the right
	var xa: float = doors[0] - 1.9
	var xb: float = doors[-1] + 1.9
	for x in [xa, xb]:
		_door(Vector2(x, 0.4), 1.6, false, "wooddoor")
		_wall(Vector2(x, all.position.y), Vector2(x, all.end.y))
	_hang_doors(all)
	var lobby := Rect2(xa, all.position.y, xb - xa, all.size.y)
	var play := Rect2(all.position.x, all.position.y, xa - all.position.x, all.size.y)
	var sleep := Rect2(xb, all.position.y, all.end.x - xb, all.size.y)
	_room(lobby, painted(Color(0.30, 0.22, 0.12), 1.4), lino())
	_window(lobby, "N", 0.2)
	_window(lobby, "N", 0.8)
	for k in 4:
		_against(lobby, "locker", "N", 0.36 + 0.07 * k, "locker" if k == 2 else "")
	_against(lobby, "bench", "N", 0.65)
	_against(lobby, "bench", "S", 0.5)
	for k in 3:
		_poster(lobby, "S", 0.4 + 0.1 * k, 1.2)
	_at("pedalcar", lobby.get_center() + Vector2(0.6, -0.3), 40.0)
	_mess(lobby, 10, 1)
	_room(play, painted(Color(0.35, 0.28, 0.12), 1.2, Color(0.56, 0.60, 0.50)), boards())
	_window(play, "S", 0.4, 1.7)
	_window(play, "N", 0.5, 1.7)
	_rug(play.get_center() + Vector2(-0.4, 0), Vector2(2.6, 1.9), [Color(0.10, 0.17, 0.14), Color(0.34, 0.22, 0.08)])
	for e in [[-1.2, -0.5, "teddy"], [0.4, 0.3, "teddy"], [-0.6, 0.9, "gp5"], [0.9, -1.2, "gp5hose"]]:
		_at(e[2], play.get_center() + Vector2(e[0], e[1]), r.randf() * 360.0, "", false)
	_against(play, "bookcase", "W", 0.2, "toy cupboard")
	_against(play, "drawers", "W", 0.8)
	_against(play, "chair", "N")
	_against(play, "table", "SN")
	_against(play, "suitcase", "WE")
	_mess(play, 9, 1)
	_room(sleep, painted(Color(0.18, 0.26, 0.32), 1.2, Color(0.55, 0.58, 0.58)), boards())
	_window(sleep, "S", 0.6, 1.7)
	_window(sleep, "N", 0.5, 1.7)
	for i in int((sleep.size.x - 1.2) / 1.45):
		for k in 2:
			if r.randf() > 0.15:
				_at("crib", Vector2(sleep.end.x - 0.85 - i * 1.45, sleep.position.y + 1.6 + k * 1.7), r.randf_range(-9, 9))
	_at("teddy", Vector2(sleep.position.x + 1.2, sleep.position.y + 0.8), 70.0, "", false)
	_at("gp5", Vector2(sleep.end.x - 0.9, sleep.end.y - 0.8), 200.0, "", false)
	_against(sleep, "wardrobe", "WES", -1.0, "wardrobe")
	_hang(sleep, "carpet", "E", 0.5, 0.9)
	_mess(sleep, 8)
	_spot(play.get_center().x + 1.0, 0.4, "playroom")
	_spot(sleep.position.x + 1.4, 0.4, "bedroom")

func _grocery(all: Rect2) -> void:
	# the shop, and a store-room across the right-hand end
	var x := all.end.x - 4.2
	_door(Vector2(x, all.position.y + 5.2), 1.6, false)
	_wall(Vector2(x, all.position.y), Vector2(x, all.end.y))
	var shop := Rect2(all.position.x, all.position.y, x - all.position.x, all.size.y)
	var store := Rect2(x, all.position.y, 4.2, all.size.y)
	_room(shop, tiled(Color(0.8, 0.9, 0.95), 1.9), tiles())
	for k in 2:
		_window(shop, "S", [0.07, 0.52][k], 2.0, {"sill": 0.7, "h": 2.0, "curtains": 0.0, "boards": 0.2, "radiator": false})
	_window(shop, "W", 0.5, 2.0, {"curtains": 0.0})
	_at("shopcounter", Vector2(shop.position.x + 7.6, shop.position.y + 2.7), 0.0)
	for k in 6:
		_against(shop, "rack", "N", 0.1 + 0.145 * k, "shelves" if k == 2 else "")
	for k in 3:
		_at("rack", Vector2(shop.position.x + 1.2 + k * 1.25, 1.6), 90.0)
	for k in 2:
		_at("dispfridge", Vector2(shop.get_center().x + 3.0, 0.3 + k * 1.25))
	_at("cart", Vector2(1.2, 3.2), 40.0)
	_at("cart", Vector2(-2.0, 1.0), 200.0)
	_at("cart", Vector2(3.4, 4.0), -70.0)
	_poster(shop, "S", 0.2)
	_poster(shop, "E", 0.75)
	_mess(shop, 18, 2)
	_room(store, painted(Color(0.28, 0.28, 0.24), 1.2), bare())
	_against(store, "pallets", "E", 0.2)
	_against(store, "rack", "E", 0.5, "shelves")
	_against(store, "rack", "E", 0.7)
	var d := _against(store, "sovdesk", "S", 0.9, "desk")
	_on(d, "phone", 0.2, 0.0)
	_on(d, "lamp", -0.4, 0.0)
	_against(store, "safe", "N", 0.9, "safe")
	_against(store, "fridge", "N", 0.3)
	_against(store, "cardboard", "W", 0.8)
	_mess(store, 7, 2)
	_spot(0.0, 2.2, "shop")
	_spot(store.get_center().x, 0.0, "store-room")

## The pioneer camp's little boiler house (outlands.gd): two boilers, a bench, coal dust.
func _camp_boiler(all: Rect2) -> void:
	_room(all, painted(Color(0.16, 0.15, 0.13), 1.4, Color(0.42, 0.38, 0.33)), bare())
	_against(all, "boiler", "N", 0.3)
	_against(all, "boiler2", "N", 0.78)
	_against(all, "workbench", "E", 0.45, "workbench")
	_against(all, "toolbox", "W", 0.3, "toolbox")
	_against(all, "barrel", "W", 0.75)
	_against(all, "gascyl", "S", 0.85)
	var pipe: MeshInstance3D = world.cyl(b, Vector3(0, 2.9, all.position.y + 0.35), 0.1, all.size.x, world.m_rust, false)
	pipe.rotation_degrees.z = 90.0
	_mess(all, 8, 1)

func _boiler(all: Rect2) -> void:
	_room(all, painted(Color(0.20, 0.23, 0.22), 1.3, Color(0.5, 0.45, 0.4)), bare())
	var o := {"curtains": 0.0, "sill": 1.5, "h": 1.2, "radiator": false, "boards": 0.3}
	for k in 2:
		_window(all, "S", [0.2, 0.8][k], 1.6, o)
	_window(all, "W", 0.5, 1.4, o)
	for k in 3:
		_against(all, "boiler", "N", 0.20 + 0.18 * k)
	_against(all, "boiler2", "N", 0.78)
	_against(all, "boiler2", "N", 0.88)
	for k in 3:                # pipes along the back wall
		var pm: Material = [world.m_rust, Game.flat(Color(0.28, 0.27, 0.24), 0.8), world.m_rust][k]
		var pipe: MeshInstance3D = world.cyl(b, Vector3(0, 2.95 - 0.26 * k, all.position.y + 0.35 + 0.12 * k), 0.11 - 0.02 * k, all.size.x, pm, false)
		pipe.rotation_degrees.z = 90.0
	_against(all, "motor", "E", 0.4)
	_against(all, "pump", "E", 0.7)
	_against(all, "elcab", "W", 0.2)
	_hang(all, "jbox", "W", 0.8, 1.1)
	_hang(all, "fireshield", "S", 0.32, 0.1)
	_against(all, "workbench", "S", 0.68, "workbench")
	_against(all, "toolbox", "S", 0.9, "toolbox")
	_against(all, "locker", "W", 0.75, "locker")
	_against(all, "barrel", "E")
	_against(all, "barrel", "E")
	_against(all, "gascyl", "SE")
	_poster(all, "S", 0.1)
	_mess(all, 14, 2)
	_spot(-4.0, 0.8)
	_spot(4.0, 0.8)

func _garages(all: Rect2, doors: Array) -> void:
	var ds := doors.duplicate()
	ds.sort()
	for i in ds.size():
		var x0: float = all.position.x if i == 0 else (ds[i - 1] + ds[i]) / 2.0
		var x1: float = all.end.x if i == ds.size() - 1 else (ds[i] + ds[i + 1]) / 2.0
		if i > 0:
			_wall(Vector2(x0, all.position.y), Vector2(x0, all.end.y))
		var rc := Rect2(x0, all.position.y, x1 - x0, all.size.y)
		_room(rc, painted(Color(0.30, 0.28, 0.24), -9.0, Color(0.42, 0.40, 0.37)), bare())
		var far: bool = ds[i] < rc.get_center().x
		var other := "E" if far else "W"
		_against(rc, "workbench", "N", 0.3 if far else 0.7, "workbench" if i % 2 == 0 else "")
		_hang(rc, "tools", "W" if far else "E", 0.35, 1.25)
		_against(rc, "toolbox", "NWE", -1.0, "toolbox" if i % 2 == 1 else "")
		_against(rc, "tires", other + "N")
		_against(rc, "barrel", "NWE")
		_against(rc, "rack", other, 0.25, "shelves" if i == 0 else "")
		_against(rc, "canister", "NWE")
		_against(rc, ["bicycle", "motor", "sofa2", "gascyl"][i % 4], "NWE")
		if i % 2 == 1:
			_poster(rc, other, 0.5, 1.2)
		_mess(rc, 6, 1)

func _substation(all: Rect2) -> void:
	_room(all, painted(Color(0.22, 0.24, 0.24), 1.2), bare())
	_against(all, "switchgear", "N", 0.3)
	_against(all, "switchgear", "N", 0.75)
	_against(all, "elcab", "W", 0.4, "cabinet")
	_hang(all, "switchboard", "E", 0.5, 1.0)
	_hang(all, "jbox", "W", 0.8, 1.2)
	_against(all, "bucket", "E")
	_mess(all, 5)

## The crate made by `place` (an _against/_at that had loot) holds these, once: it never refills.
func _fixed(place: Dictionary, contents: Array) -> void:
	if place.is_empty() or world.crates.is_empty():
		return
	var cr = world.crates[-1]
	cr.set_meta("fixed", true)
	cr.contents = contents.duplicate(true)
	cr.searched = false

# ---- the outlands (outlands.gd)
## A dormitory of the pioneer camp: a hall at the door, the long dorm on one side, a smaller one and the
## counsellor's room on the other. The door is +Z.
func _dormitory(all: Rect2, boys: bool) -> void:
	var xa := -1.7
	var xb := 1.7
	var xc := all.end.x - 3.4
	_door(Vector2(xa, 0.0), 1.3, false, "wooddoor")        # (all the doors in the aisle between the rows of beds)
	_door(Vector2(xb, 0.0), 1.3, false, "wooddoor")
	_door(Vector2(xc, 0.0), 1.3, false, "wooddoor")
	for x in [xa, xb, xc]:
		_wall(Vector2(x, all.position.y), Vector2(x, all.end.y))
	_hang_doors(all)
	var hall := Rect2(xa, all.position.y, xb - xa, all.size.y)
	var big := Rect2(all.position.x, all.position.y, xa - all.position.x, all.size.y)
	var small := Rect2(xb, all.position.y, xc - xb, all.size.y)
	var lead := Rect2(xc, all.position.y, all.end.x - xc, all.size.y)
	var tint := Color(0.16, 0.24, 0.30) if boys else Color(0.32, 0.20, 0.16)
	_kid.seed = hash(_label + " kids")
	# the hall: a bench for boots, the notice board, the squad's duty list, the shelf of panama hats
	_room(hall, painted(Color(0.24, 0.26, 0.18), 1.4), boards())
	_against(hall, "bench", "W", 0.55)
	_against(hall, "locker", "E", 0.3, "locker")
	_hang(hall, "notice", "N", 0.5, 1.3)
	_note(hall, "E", 0.75, 1.45, "Отряд «%s»\nДежурные:\nПетров, Ким" % ("Буревестник" if boys else "Искра"), 0.05)
	_camp_hats(hall, "W", 0.17, 1.72, 7)
	_mess(hall, 6, 1)
	# the dorms: two rows of iron beds, heads to the long walls
	for rc: Rect2 in [big, small]:
		_room(rc, painted(tint, 1.3, Color(0.58, 0.58, 0.52)), boards())
		for side in ["N", "S"]:
			for k in 2:
				_window(rc, side, [0.3, 0.72][k], 1.4, {"radiator": false, "curtains": 0.7, "boards": 0.2})
		var n := int((rc.size.x - 1.6) / 1.3)
		for i in n:
			var x := rc.position.x + 0.8 + i * 1.3
			for row in [-1.0, 1.0]:
				var z: float = (rc.position.y + G + 1.02) if row < 0.0 else (rc.end.y - G - 1.02)
				var roll := r.randf()
				if roll < 0.12:
					continue
				elif roll < 0.22:
					_at("mattress", Vector2(x, z + r.randf_range(-0.3, 0.3)), 90.0 + r.randf_range(-20, 20), "", false)
				else:
					_camp_bedding(_at("bed", Vector2(x, z), r.randf_range(-5, 5)), row)
					if r.randf() < 0.3:
						_at("suitcase", Vector2(x + r.randf_range(-0.15, 0.15), z - row * 1.3), r.randf_range(-30, 30), "suitcase" if r.randf() < 0.6 else "", false)
		if rc == big:
			_at("potbelly", Vector2(rc.position.x + 0.75, rc.get_center().y + 0.6), 90.0)
		_against(rc, "wardrobe", "W" if rc == big else "E", 0.5, "wardrobe")
		for k in 3:
			var toy: String = ["gp5", "backpack", "stool"][k] if boys else ["teddy", "teddy", "stool"][k]
			_at(toy, Vector2(r.randf_range(rc.position.x + 0.6, rc.end.x - 1.4), r.randf_range(-0.5, 0.5)), r.randf() * 360.0, "", false)
		_poster(rc, "W" if rc == big else "E", 0.3, 1.7)
		# their drawings pinned over the beds, the squad's wall newspaper by the door
		for side in ["N", "S"]:
			for share in [0.1, 0.5, 0.9]:
				if _kid.randf() < 0.75:
					_camp_drawing(rc, side, share + _kid.randf_range(-0.04, 0.04), _kid.randf_range(1.2, 1.55))
		_camp_newspaper(rc, "E" if rc == big else "W", 0.22, 1.5, "ОТРЯДНАЯ ГАЗЕТА\n«%s»" % ("БУРЕВЕСТНИК" if boys else "ИСКРА"),
			"Итоги дня:\nчистота — 5\nзарядка — 4\nпоход — ура!", "Поздравляем\nСерёжу К.\nс днём рожденья!" if boys else "Поздравляем\nОлю Т.\nс днём рожденья!")
		_mess(rc, 12, 2)
	# the counsellor's room: a bed, a desk, the locker with her things
	_room(lead, painted(Color(0.28, 0.22, 0.12), 1.4, Color(0.56, 0.54, 0.48)), boards())
	_window(lead, "N", 0.5, 1.4, {"radiator": false})
	_window(lead, "S", 0.6, 1.4, {"radiator": false})
	_at("bed", Vector2(lead.end.x - 0.65, lead.position.y + 1.1), 0.0)
	var desk := _against(lead, "sovdesk", "E", 0.62)
	_on(desk, "lamp", 0.4, 0.0)
	_on(desk, "mug", -0.3, 0.1)
	_on(desk, "ashtray", 0.0, 0.15)
	_against(lead, "chair", "W", 0.75)
	_hang(lead, "carpet", "N", 0.45, 0.9)
	_fixed(_against(lead, "locker", "W", 0.2, "counsellor's locker"),
		[{"kind": "gun", "id": "tt"}, {"kind": "rounds", "cal": "7.62x25", "n": 24}, {"kind": "item", "name": "gas mask filter"}, {"kind": "money", "n": 250}] if boys
		else [{"kind": "money", "n": 450}, {"kind": "medkit", "n": 1}, {"kind": "give", "id": "anti-rad", "n": 2}, {"kind": "item", "name": "old radio"}])
	_mess(lead, 6, 1)
	_spot(0.0, 0.5, "hall")
	_spot(big.get_center().x, 0.0, "dorm")
	_spot(lead.get_center().x, 0.0, "counsellor's room")

## The camp canteen: the dining hall with its tables, the kitchen behind it.
func _canteen(all: Rect2) -> void:
	var xk := all.end.x - 5.0
	_door(Vector2(xk, -1.6), 1.4, false, "wooddoor")
	_wall(Vector2(xk, all.position.y), Vector2(xk, all.end.y))
	_hang_doors(all)
	var hall := Rect2(all.position.x, all.position.y, xk - all.position.x, all.size.y)
	var kit := Rect2(xk, all.position.y, all.end.x - xk, all.size.y)
	_room(hall, painted(Color(0.30, 0.26, 0.14), 1.3, Color(0.6, 0.58, 0.5)), lino())
	for side in ["N", "S"]:
		for k in 3:
			_window(hall, side, [0.16, 0.45, 0.8][k], 1.5, {"radiator": false, "curtains": 0.4, "boards": 0.25})
	for row in [-1.3, 1.1]:
		var x := hall.position.x + 1.0
		while x < hall.end.x - 2.0:            # (and clear of the kitchen door)
			if absf(x) > 1.7 or row < 0.0:        # (the way in from the door stays clear)
				if r.randf() < 0.85:
					var t := _at("table", Vector2(x, row), r.randf_range(-4, 4))
					if r.randf() < 0.35:
						_on(t, ["mug", "bread", "conserve", "jar"][r.randi() % 4], r.randf_range(-0.2, 0.2), r.randf_range(-0.15, 0.15), r.randf() * 360.0)
				else:
					_at("fallen", Vector2(x, row), r.randf() * 360.0, "", false)
				for s in [-1.0, 1.0]:
					if r.randf() < 0.65:
						_at("schoolchair" if r.randf() < 0.6 else "stool", Vector2(x + r.randf_range(-0.2, 0.2), row + s * 0.78), 90.0 - s * 90.0 + r.randf_range(-25, 25), "", false)
			x += 1.3
	_hang(hall, "carpet", "W", 0.5, 0.9)
	_note(hall, "N", 0.5, 1.5, "МЕНЮ\nкаша манная\nхлеб с маслом\nкомпот", 0.05)
	_kid.seed = hash(_label + " kids")
	_camp_newspaper(hall, "S", 0.62, 1.55, "СТЕНГАЗЕТА\n«ЗВОНКИЙ ГОРН»", "Смена II, июль.\nКонкурс рисунка:\n«Мы рисуем мир»", "Повара говорят\nспасибо отряду\n«Орлята»!")
	for share in [0.58, 0.72, 0.86]:            # the drawing contest, on the kitchen wall
		_camp_drawing(hall, "E", share, 1.45 + _kid.randf_range(-0.08, 0.08))
	_poster(hall, "S", 0.15, 1.7)
	_poster(hall, "N", 0.85, 1.7)
	_mess(hall, 16, 2)
	# the kitchen: the stoves, the cupboards, the pantry shelf
	_room(kit, painted(Color(0.22, 0.30, 0.28), 1.2, Color(0.62, 0.64, 0.6)), tiles())
	_window(kit, "N", 0.5, 1.3, {"radiator": false, "curtains": 0.0})
	_window(kit, "S", 0.5, 1.3, {"radiator": false, "curtains": 0.0})
	_against(kit, "gasstove", "E", 0.3)
	_against(kit, "gasstove", "E", 0.55)
	_against(kit, "kitchencab", "N", 0.4, "kitchen cupboard")
	_against(kit, "kitchencab", "S", 0.6, "kitchen cupboard")
	_against(kit, "fridge", "E", 0.85)
	_fixed(_against(kit, "rack", "N", 0.85, "pantry shelf"), [{"kind": "item", "name": "canned food"}, {"kind": "item", "name": "canned food"}, {"kind": "item", "name": "canned food"}, {"kind": "item", "name": "vodka"}, {"kind": "medkit", "n": 1}])
	for k in 2:
		_at("bucket", Vector2(r.randf_range(kit.position.x + 0.6, kit.end.x - 0.8), r.randf_range(-1.0, 1.0)), 0.0, "", false)
	_mess(kit, 8, 1)
	_spot(hall.get_center().x, 0.2, "dining hall")
	_spot(kit.get_center().x, 0.0, "kitchen")

# ---- the camp's children's things
const CAMP_ART := ["res://assets/art/home.svg", "res://assets/art/rocket.svg", "res://assets/art/family.svg"]

## A child's crayon drawing pinned to a wall, a little crooked.
func _camp_drawing(rc: Rect2, side: String, share: float, y: float) -> void:
	var k := _kid.randi() % CAMP_ART.size()
	var size := Vector2(0.3, 0.42) if k == 1 else Vector2(0.42, 0.3)
	var l := _line(rc, side)
	var u := _clear_of_doors(l, share, size.x, y)
	if u < 0.0:
		return
	var c: Vector2 = (l[0] as Vector2).lerp(l[1], u) + l[2] * (G + 0.016 + _kid.randf() * 0.004)
	var bs := Basis(Vector3.UP, atan2(l[2].x, l[2].y)) * Basis(Vector3.BACK, _kid.randf_range(-0.12, 0.12))
	var at := Vector3(c.x, deep + y, c.y)
	_quad(world.patina(Color(0.96, 0.93, 0.85), true, CAMP_ART[k]), at - bs.x * size.x / 2.0 - bs.y * size.y / 2.0, bs.x * size.x, bs.y * size.y, bs.z)

## The squad's wall newspaper: a big sheet, its title in red, two columns in a child's hand, a drawing pasted on.
func _camp_newspaper(rc: Rect2, side: String, share: float, y: float, title: String, left: String, right: String) -> void:
	var l := _line(rc, side)
	var u := _clear_of_doors(l, share, 1.2, y)
	if u < 0.0:
		return
	var c: Vector2 = (l[0] as Vector2).lerp(l[1], u) + l[2] * (G + 0.016)
	var bs := Basis(Vector3.UP, atan2(l[2].x, l[2].y))
	var at := Vector3(c.x, deep + y, c.y)
	_quad(world.patina(Color(0.9, 0.87, 0.78), true), at - bs.x * 0.6 - bs.y * 0.4, bs.x * 1.2, bs.y * 0.8, bs.z)
	var head := world._letter(b, at + bs * Vector3(0, 0.27, 0.006), title, 0.075, Color(0.62, 0.1, 0.07), false, 1.05) as Label3D
	head.basis = bs
	for e in [[-0.3, left], [0.33, right]]:
		var t := world._letter(b, at + bs * Vector3(float(e[0]), -0.06, 0.006), e[1], 0.042, Color(0.18, 0.2, 0.38), true, 0.5) as Label3D
		t.basis = bs
	var k := _kid.randi() % CAMP_ART.size()
	var d := at + bs * Vector3(0.02, -0.2, 0.004)
	_quad(world.patina(Color(0.96, 0.93, 0.85), true, CAMP_ART[k]), d - bs.x * 0.09 - bs.y * 0.065, bs.x * 0.18, bs.y * 0.13, bs.z)

## Bedding left as it was when they were woken at four: a pillow, the blanket thrown back or half on the floor.
## `place`: what _at returned for the bed; `row`: -1 if its head is to the -z wall.
func _camp_bedding(place: Dictionary, row: float) -> void:
	if place.is_empty():
		return
	var at: Vector3 = place["at"]
	var bs: Basis = place["bs"]
	var top := 0.6
	var wool := [Color(0.34, 0.36, 0.3), Color(0.42, 0.3, 0.24), Color(0.28, 0.32, 0.42), Color(0.46, 0.42, 0.34)]
	var blanket := Game.mat("Fabric030", 0.6, wool[_kid.randi() % wool.size()] / 0.36)
	var linen := Game.mat("Fabric030", 0.6, Color(1.0, 1.0, 0.95))
	var roll := _kid.randf()
	if roll < 0.85:                                    # the pillow, at the head
		_box(linen, at + bs * Vector3(_kid.randf_range(-0.1, 0.1), top + 0.05, row * 0.72), Vector3(0.52, 0.1, 0.34), bs * Basis(Vector3.UP, _kid.randf_range(-0.3, 0.3)))
	if roll < 0.45:                                    # thrown back to the foot, in a heap
		var z := -row * _kid.randf_range(0.45, 0.65)
		_box(blanket, at + bs * Vector3(0, top + 0.04, z), Vector3(0.78, 0.07, 0.5), bs * Basis(Vector3.UP, _kid.randf_range(-0.25, 0.25)))
		_box(blanket, at + bs * Vector3(0.05, top + 0.1, z + 0.05), Vector3(0.6, 0.06, 0.34), bs * Basis(Vector3.UP, _kid.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, 0.12))
	elif roll < 0.8:                                   # dragged half off the side, to the floor
		var s := 1.0 if _kid.randf() < 0.5 else -1.0
		_box(blanket, at + bs * Vector3(s * 0.15, top + 0.025, row * 0.1), Vector3(0.62, 0.04, 1.3), bs * Basis(Vector3.UP, _kid.randf_range(-0.15, 0.15)))
		var hang := bs * Basis(Vector3.BACK, s * 1.35)
		_box(blanket, at + bs * Vector3(s * 0.52, top * 0.5, row * 0.1), Vector3(0.62, 0.035, 1.2), hang)
		_box(blanket, at + bs * Vector3(s * 0.8, 0.03, row * 0.1), Vector3(0.45, 0.05, 1.1), bs * Basis(Vector3.UP, 0.1))
	if _kid.randf() < 0.12:                            # a suitcase open on the bed, half packed
		var c := at + bs * Vector3(_kid.randf_range(-0.12, 0.12), top, -row * 0.25)
		var sb := bs * Basis(Vector3.UP, _kid.randf_range(-0.4, 0.4))
		var hide := Game.mat("Leather011", 0.5, Color(1.15, 3.6, 2.4))
		_box(hide, c + sb * Vector3(0, 0.07, 0), Vector3(0.56, 0.14, 0.36), sb)
		_box(Game.flat(Color(0.55, 0.5, 0.42), 0.95), c + sb * Vector3(0, 0.135, 0), Vector3(0.5, 0.02, 0.3), sb)      # the clothes in it
		_box(Game.flat(Color(0.62, 0.16, 0.1), 0.95), c + sb * Vector3(-0.1, 0.15, 0.03), Vector3(0.22, 0.02, 0.16), sb * Basis(Vector3.UP, 0.4))   # a red tie
		_box(hide, c + sb * Vector3(0, 0.2, -0.2), Vector3(0.56, 0.36, 0.03), sb * Basis(Vector3.RIGHT, -0.25))        # the lid, thrown back
	if _kid.randf() < 0.4:                             # small sandals at the foot
		var leather := Game.mat("Leather011", 0.5, [Color(1.35, 3.6, 2.2), Color(1.7, 2.2, 1.8), Color(0.75, 4.5, 6.4)][_kid.randi() % 3])
		var f := at + bs * Vector3(_kid.randf_range(-0.3, 0.3), 0.025, -row * 1.15)
		for k in 2:
			var sb := bs * Basis(Vector3.UP, _kid.randf_range(-0.5, 0.5))
			_box(leather, f + bs * Vector3(k * 0.1 - 0.05, 0, _kid.randf_range(-0.04, 0.04)), Vector3(0.07, 0.04, 0.17), sb)

## A shelf of white panama hats on the wall of a hall; one has fallen.
func _camp_hats(rc: Rect2, side: String, share: float, y: float, n: int) -> void:
	var l := _line(rc, side)
	var u := _clear_of_doors(l, share, 1.0, y)
	if u < 0.0:
		return
	var along: Vector2 = ((l[1] as Vector2) - l[0]).normalized()
	var c: Vector2 = (l[0] as Vector2).lerp(l[1], u) + l[2] * (G + 0.13)
	var bs := Basis(Vector3.UP, atan2(l[2].x, l[2].y))
	_box(Game.mat("Planks033B", 1.0, Color(0.52, 0.51, 0.49)), Vector3(c.x, deep + y, c.y), Vector3(1.0, 0.025, 0.25), bs)
	var crowns: Array[Transform3D] = []
	var brims: Array[Transform3D] = []
	for k in n:
		var p := c + along * (-0.42 + 0.84 * k / maxf(1.0, n - 1.0))
		var at := Vector3(p.x, deep + y + 0.013, p.y)
		if k == n - 2:                                 # this one fell
			at = Vector3(p.x + l[2].x * 0.4, deep + 0.06, p.y + l[2].y * 0.4)
		var tw := Basis(Vector3.UP, _kid.randf() * TAU) * Basis(Vector3.RIGHT, _kid.randf_range(-0.12, 0.12))
		brims.append(b.global_transform * Transform3D(tw, at + Vector3(0, 0.004, 0)))
		crowns.append(b.global_transform * Transform3D(tw, at + tw * Vector3(0, 0.04, 0)))
	var white := Game.flat(Color(0.8, 0.78, 0.7), 0.95)
	var crown := CylinderMesh.new()
	crown.top_radius = 0.07
	crown.bottom_radius = 0.085
	crown.height = 0.07
	crown.radial_segments = 10
	var brim := CylinderMesh.new()
	brim.top_radius = 0.15
	brim.bottom_radius = 0.15
	brim.height = 0.008
	brim.radial_segments = 12
	world._mm(crowns, crown, white)
	world._mm(brims, brim, white)

## Father Mikhail's table in the church (his diary lies on it: outlands.gd), and where the thing sleeps.
const CHURCH_PRIEST := Vector2(3.9, -0.6)
const CHURCH_LAIR := Vector2(-2.2, -4.6)
const CHURCH_HOLE := Vector2(0.3, 1.1)          # under the hole in the nave's roof (outlands._church_roof cuts it)
const CHURCH_EAVES := 4.15                      # where the scan's roof lies on the walls

## The church on the bog: one room inside the ruin. The west door is +Z; the iconostasis stood across the east
## end, the altar behind it. The middle of the nave's roof has fallen in: the sky, leaves and bricks come in.
func _church(all: Rect2) -> void:
	var zi := all.position.y + 2.3
	var gilt := Game.mat("Metal032", 0.5, Color(0.86, 0.57, 0.21)).duplicate() as StandardMaterial3D     # scratched gilding
	gilt.metallic = 0.6
	gilt.roughness = 0.8
	var wood := Game.mat("Planks033B", 1.2, Color(0.36, 0.27, 0.2))
	var dark := Game.mat("Planks033B", 1.0, Color(0.11, 0.117, 0.114))
	var wax := Game.flat(Color(0.80, 0.74, 0.60), 0.7)
	var fresco := _church_mat(0, 0.0)
	var icons := [_church_mat(1, 0.13), _church_mat(1, 0.57), _church_mat(1, 0.91)]
	# brick under lime and faded saints up to the eaves (no ceiling: the sanctuary behind the screen keeps one),
	# the worn stone flags
	_room(all, fresco, flooring("Concrete044C", 1.4, Color(0.44, 0.42, 0.39)), all.end.y)
	for side in ["N", "S", "W", "E"]:
		var l := _line(all, side)
		var o: Vector2 = l[0] + l[2] * G
		var dir: Vector2 = l[1] - l[0]
		_quad(fresco, Vector3(o.x, deep + ih, o.y), Vector3(dir.x, 0, dir.y), Vector3(0, CHURCH_EAVES - ih, 0), Vector3(l[2].x, 0, l[2].y))
	_quad(fresco, Vector3(all.position.x, deep + 0.055 + minf(ih, 3.3) - 0.085, all.position.y), Vector3(all.size.x, 0, 0), Vector3(0, 0, zi - all.position.y + 0.1), Vector3.DOWN)
	# daylight down through the hole (a window light: it follows the hour, see _process)
	var sun := SpotLight3D.new()
	sun.position = Vector3(CHURCH_HOLE.x, deep + CHURCH_EAVES + 0.6, CHURCH_HOLE.y)
	sun.spot_range = 7.5
	sun.spot_angle = 52.0
	sun.spot_angle_attenuation = 0.8
	sun.spot_attenuation = 0.7
	sun.light_specular = 0.1
	sun.light_volumetric_fog_energy = 3.0
	sun.distance_fade_enabled = true
	sun.distance_fade_begin = 30.0
	sun.distance_fade_length = 10.0
	b.add_child(sun)
	sun.basis = Basis.looking_at(Vector3(0.18, -1.0, 0.12).normalized(), Vector3.BACK)
	_windows.append(sun)
	# what came down with the roof: drifts of leaves, bricks, two rafters
	var litter := ShaderMaterial.new()
	litter.shader = load("res://shaders/litter.gdshader")
	litter.set_shader_parameter("leaves", Game.tex("res://assets/tex/ScatteredLeaves009_Color.jpg"))
	litter.set_shader_parameter("noise_tex", Kit.noise())
	for k in 9:
		var a := r.randf() * TAU
		var s := r.randf_range(1.0, 2.2)
		var q := Vector3(CHURCH_HOLE.x + r.randf_range(-3.2, 3.2), deep + 0.062 + k * 0.002, CHURCH_HOLE.y + r.randf_range(-2.0, 2.6))
		var ex := Vector3(cos(a), 0, sin(a)) * s
		var ey := Vector3(-sin(a), 0, cos(a)) * s * r.randf_range(0.6, 1.0)
		_quad(litter, q - (ex + ey) * 0.5, ex, ey, Vector3.UP)
	for e in [Vector2(-3.9, -2.4), Vector2(-4.2, 4.6), Vector2(4.2, 4.8)]:      # and in the corners
		_quad(litter, Vector3(e.x - 0.8, deep + 0.06, e.y - 0.8), Vector3(1.6, 0, 0), Vector3(0, 0, 1.6), Vector3.UP)
	var brick := Game.mat("Bricks060", 1.0, Color(0.5, 0.36, 0.3))
	for k in 34:
		var a := r.randf() * TAU
		var d := r.randf_range(0.0, 1.0)
		var heap := Vector2(-1.6, 2.4) if k % 2 == 0 else Vector2(1.5, 1.8)
		var q := heap + Vector2(cos(a), sin(a)) * d * d * 1.6
		_box(brick, Vector3(q.x, deep + 0.09 + (1.0 - d) * 0.12 * float(k % 3), q.y), Vector3(0.25, 0.065, 0.12), Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.4, 0.4)))
	for e in [[Vector3(-2.8, 1.0, 1.4), Vector3(0.0, 0.6, 0.5)], [Vector3(2.0, 0.9, -1.4), Vector3(0.0, -0.9, -0.45)]]:
		var bs := Basis.from_euler(e[1])
		_box(wood, e[0], Vector3(0.24, 0.24, 5.0), bs)
		_solid(e[0], Vector3(0.24, 0.24, 5.0), bs)
	# the iconostasis: the south half still stands, its upper tiers broken off, frames empty or with an icon left
	# in them; the north half has fallen forward on its face; the royal doors lie between
	_taken.append(Rect2(all.position.x, zi - 0.3, all.size.x, 0.6))
	var a0 := all.position.x
	var e0 := -1.0
	_box(wood, Vector3((a0 + e0) / 2.0, 1.0, zi), Vector3(e0 - a0, 2.0, 0.16))
	_solid(Vector3((a0 + e0) / 2.0, 1.0, zi), Vector3(e0 - a0, 2.0, 0.16))
	var x := a0 + 0.12
	var col := 0
	while x < e0 - 0.55:
		_box(gilt, Vector3(x + 0.27, 1.2, zi + 0.085), Vector3(0.5, 1.0, 0.02))
		var ic: Material = icons[col % 3] if r.randf() < 0.45 else dark
		_box(ic, Vector3(x + 0.27, 1.2, zi + 0.097), Vector3(0.4, 0.9, 0.01))
		if col % 2 == 0:                                  # the posts between them, snapped off at uneven heights
			var up := r.randf_range(0.3, 1.0)
			_box(gilt, Vector3(x - 0.03, 2.0 + up / 2.0, zi), Vector3(0.08, up, 0.12))
			if up > 0.7:
				_box(gilt, Vector3(x + 0.27, 2.0 + up - 0.35, zi + 0.085), Vector3(0.44, 0.5, 0.02))
				_box(dark, Vector3(x + 0.27, 2.0 + up - 0.35, zi + 0.097), Vector3(0.34, 0.4, 0.01))
		_box(gilt, Vector3(x + 0.27, 2.02, zi + 0.09), Vector3(0.6, 0.06, 0.04))      # the carved cornice, chipped
		x += 0.62
		col += 1
	var stub := Vector2(1.0, all.end.x - 0.4)
	_box(wood, Vector3((stub.x + stub.y) / 2.0, 0.45, zi), Vector3(stub.y - stub.x, 0.9, 0.16))
	_solid(Vector3((stub.x + stub.y) / 2.0, 0.45, zi), Vector3(stub.y - stub.x, 0.9, 0.16))
	var fall := Basis(Vector3.RIGHT, deg_to_rad(66.0)) * Basis(Vector3.UP, 0.04)
	var fc := Vector3(2.1, 0.47, zi + 1.04)
	_box(wood, fc, Vector3(2.0, 2.1, 0.14), fall)
	for k in 4:                                       # the frames on its back side show through the boards
		_box(gilt, fc + fall * Vector3(-0.7 + k * 0.47, 0.1, -0.085), Vector3(0.06, 1.9, 0.03), fall)
	_solid(fc, Vector3(2.0, 2.1, 0.2), fall)
	_taken.append(Rect2(1.0, zi, 2.3, 2.2))
	var rd := Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, -PI / 2.0)
	var rc := Vector3(-0.2, deep + 0.08, zi + 1.4)
	for e in [[Vector3(-0.33, 0, 0), Vector3(0.05, 1.7, 0.04)], [Vector3(0.33, 0, 0), Vector3(0.05, 1.7, 0.04)], [Vector3(0, 0.83, 0), Vector3(0.7, 0.05, 0.04)],
			[Vector3(0, -0.83, 0), Vector3(0.7, 0.05, 0.04)], [Vector3(0, 0.3, 0), Vector3(0.66, 0.04, 0.03)], [Vector3(0, -0.2, 0), Vector3(0.04, 1.2, 0.03)]]:
		_box(gilt, rc + rd * e[0], e[1], rd)
	_box(icons[1], rc + rd * Vector3(0, 0.58, 0.005), Vector3(0.5, 0.42, 0.01), rd)
	# icons fallen out of it, face up on the flags, one leaning on the screen
	for k in 6:
		var q := Vector2(r.randf_range(-3.6, 0.6), zi + r.randf_range(0.6, 2.4))
		_box(icons[k % 3], Vector3(q.x, deep + 0.075, q.y), Vector3(0.34, 0.02, 0.46), Basis(Vector3.UP, r.randf_range(-0.8, 0.8)))
	_box(icons[2], Vector3(-2.6, deep + 0.32, zi + 0.32), Vector3(0.4, 0.55, 0.025), Basis(Vector3.RIGHT, -0.3))
	# behind it: the altar, the vestry cupboard, and the lair of what lives here
	var stone_m := Game.mat("Concrete044C", 1.0, Color(1.25, 1.27, 1.22))
	_box(stone_m, Vector3(0, 0.5, all.position.y + 0.6), Vector3(1.3, 1.0, 0.8))
	_solid(Vector3(0, 0.5, all.position.y + 0.6), Vector3(1.3, 1.0, 0.8))
	_put(_item("lantern"), Vector3(0.35, 1.0, all.position.y + 0.6))
	_at("sideboard", Vector2(all.end.x - 0.45, all.position.y + 1.0), -90.0, "vestry cupboard")
	var bone := Game.mat("Concrete044C", 0.5, Color(2.05, 2.05, 1.9))
	for k in 14:
		var q := Vector3(CHURCH_LAIR.x + r.randf_range(-1.0, 1.0), 0.07, CHURCH_LAIR.y + r.randf_range(-0.5, 0.6))
		_box(bone, q, Vector3(0.04, 0.04, r.randf_range(0.2, 0.4)), Basis(Vector3.UP, r.randf() * TAU))
	_at("mattress", CHURCH_LAIR + Vector2(0.3, 0.2), 80.0, "", false)
	# the nave: candle stands with their stubs, the lectern, the chandelier come down
	for e in [Vector2(-3.0, zi + 1.3), Vector2(3.0, zi + 1.3), Vector2(-2.2, 2.6), Vector2(2.4, 3.2)]:
		if Rect2(1.0, zi, 2.3, 2.2).has_point(e):
			continue                                      # (under the fallen screen)
		_box(gilt, Vector3(e.x, 0.55, e.y), Vector3(0.05, 1.1, 0.05))
		_box(gilt, Vector3(e.x, 0.03, e.y), Vector3(0.3, 0.06, 0.3))
		_box(gilt, Vector3(e.x, 1.1, e.y), Vector3(0.42, 0.03, 0.42))
		_solid(Vector3(e.x, 0.55, e.y), Vector3(0.3, 1.1, 0.3))
		for k in 6:
			var s := r.randf_range(0.02, 0.1)
			_box(wax, Vector3(e.x + r.randf_range(-0.16, 0.16), 1.115 + s / 2.0, e.y + r.randf_range(-0.16, 0.16)), Vector3(0.02, s, 0.02))
		_taken.append(Rect2(e - Vector2(0.3, 0.3), Vector2(0.6, 0.6)))
	for e in [Vector2(-3.0, zi + 1.3), Vector2(2.4, 3.2)]:          # somebody still lights two of them
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.4)
		l.light_energy = 0.7
		l.omni_range = 5.0
		l.position = Vector3(e.x, 1.35, e.y)
		b.add_child(l)
		world._flicker.append([l, 0.7, r.randf() * 6.0])
	var lec := Vector3(1.7, 0, zi + 2.6)            # the lectern, its book still open
	_box(wood, lec + Vector3(0, 0.55, 0), Vector3(0.09, 1.1, 0.09))
	_box(wood, lec + Vector3(0, 0.03, 0), Vector3(0.36, 0.06, 0.36))
	_box(wood, lec + Vector3(0, 1.12, 0), Vector3(0.5, 0.04, 0.4), Basis(Vector3.RIGHT, 0.45))
	_box(Game.flat(Color(0.62, 0.56, 0.44), 0.8), lec + Vector3(0, 1.15, 0.02), Vector3(0.42, 0.03, 0.3), Basis(Vector3.RIGHT, 0.45))
	_solid(lec + Vector3(0, 0.55, 0), Vector3(0.4, 1.1, 0.4))
	_taken.append(Rect2(lec.x - 0.4, lec.z - 0.4, 0.8, 0.8))
	# the chandelier (a ring of candle cups) on the floor where it fell, bent, a gap where it broke, its chain beside it
	var ring := Vector2(-0.6, 0.6)
	var tilt := Basis(Vector3(1, 0, 0.4).normalized(), 0.12)
	for k in 24:
		if k == 7 or k == 8:
			continue
		var a := TAU * k / 24.0
		var rr := 1.0 + 0.08 * sin(a * 2.0)
		var p := tilt * Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		_box(gilt, Vector3(ring.x, 0.1, ring.y) + p, Vector3(0.045, 0.045, 0.27), tilt * Basis(Vector3.UP, -a))
		if k % 3 == 0:
			_box(gilt, Vector3(ring.x, 0.18, ring.y) + p, Vector3(0.06, 0.08, 0.06), tilt)
			_box(wax, Vector3(ring.x, 0.25, ring.y) + p, Vector3(0.02, 0.06, 0.02), tilt)
	for k in 14:
		var t := k / 13.0
		_box(dark, Vector3(ring.x + 1.1 + t * 1.4, 0.07, ring.y - 0.3 + sin(t * 5.0) * 0.35), Vector3(0.06, 0.025, 0.04), Basis(Vector3.UP, t * 4.0))
	_taken.append(Rect2(ring - Vector2(1.2, 1.2), Vector2(2.4, 2.4)))
	for side in ["W", "E"]:                                     # two icons still hang on the walls, askew
		var l := _line(all, side)
		var p: Vector2 = (l[0] as Vector2).lerp(l[1], 0.62 if side == "W" else 0.35) + (l[2] as Vector2) * (G + 0.03)
		var turn := Basis(Vector3.UP, PI / 2.0 if side == "W" else -PI / 2.0) * Basis(Vector3.BACK, r.randf_range(-0.12, 0.12))
		_box(gilt, Vector3(p.x, 1.85, p.y), Vector3(0.52, 0.7, 0.03), turn)
		_box(icons[0 if side == "W" else 2], Vector3(p.x, 1.85, p.y) + Vector3(l[2].x, 0, l[2].y) * 0.02, Vector3(0.42, 0.6, 0.01), turn)
	# Father Mikhail's corner: his table, his bedding, his chest
	var t := _at("table", CHURCH_PRIEST, 90.0)
	_on(t, "lantern", 0.2, 0.25)
	_on(t, "mug", -0.2, 0.2)
	_at("mattress", CHURCH_PRIEST + Vector2(0.4, 2.0), 0.0, "", false)
	_at("bucket", CHURCH_PRIEST + Vector2(-0.9, -0.9), 0.0, "", false)
	_fixed(_at("suitcase", CHURCH_PRIEST + Vector2(0.5, -1.5), 75.0, "priest's chest"),
		[{"kind": "item", "name": "old icon"}, {"kind": "medkit", "n": 1}, {"kind": "medkit", "n": 1}, {"kind": "money", "n": 350}])
	_at("rubble", Vector2(all.position.x + 1.0, 3.6), 30.0, "", false)
	_at("rubble", Vector2(all.end.x - 1.1, 4.4), 200.0, "", false)
	_mess(all, 8, 1)
	_spot(0.0, 3.5, "nave")
	_spot(-1.4, all.position.y + 1.65, "altar")

## The church's walls (mode 0: brick, lime and frescoes) and its icons (mode 1, one look per `s`).
func _church_mat(mode: int, s: float) -> ShaderMaterial:
	var key := "church|%d|%s|%s" % [mode, s, deep]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fresco.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("seed", s)
	m.set_shader_parameter("floor_y", deep)
	m.set_shader_parameter("brick", Game.tex("res://assets/tex/Bricks060_Color.jpg"))
	m.set_shader_parameter("plaster", Game.tex("res://assets/tex/Plaster007_Color.jpg"))
	m.set_shader_parameter("noise_tex", Kit.noise())
	_mats[key] = m
	return m

func _kiosk(all: Rect2) -> void:
	_room(all, painted(Color(0.22, 0.28, 0.34), 1.1), lino())
	for k in 3:
		_against(all, "rack", "N", 0.15 + 0.3 * k, "shelves" if k == 1 else "")
	_against(all, "fridge", "E", 0.3)
	_at("dispfridge", Vector2(-0.9, -0.2))
	_against(all, "stool", "W", 0.3)
	_window(all, "W", 0.6, 1.2, {"curtains": 0.0, "radiator": false})
	_poster(all, "E", 0.8)
	_mess(all, 7, 1)

func _office(all: Rect2) -> void:
	# a waiting room, and the dispatcher's room behind a partition
	var x := minf(all.position.x + all.size.x * 0.36, -1.9)
	_door(Vector2(x, 0.8), 1.6, false, "wooddoor")
	_wall(Vector2(x, all.position.y), Vector2(x, all.end.y))
	_hang_doors(all)
	var desk := Rect2(all.position.x, all.position.y, x - all.position.x, all.size.y)
	var wait := Rect2(x, all.position.y, all.end.x - x, all.size.y)
	_room(wait, painted(Color(0.26, 0.20, 0.13), 1.4), stone())
	_window(wait, "S", 0.85, 1.5, {"curtains": 0.0})
	_window(wait, "N", 0.3, 1.5, {"curtains": 0.0})
	for k in 2:
		_against(wait, "bench", "N" if k == 0 else "E", 0.7 - 0.2 * k)
	_hang(wait, "notice", "E", 0.15, 1.1)
	_against(wait, "locker", "E", 0.9, "locker")
	_against(wait, "locker", "E", 0.8)
	for k in 2:
		_poster(wait, "N", 0.65 + 0.2 * k)
	_mess(wait, 9, 1)
	_room(desk, painted(Color(0.20, 0.26, 0.24), 1.2), lino())
	_window(desk, "W", 0.5)
	var d := _against(desk, "officedesk", "N", 0.5, "desk")
	_on(d, "comp", -0.1, 0.1, 0.0, 0.78)
	_against(desk, "filing", "SW", 0.25, "filing cabinet")
	_against(desk, "armchair", "E")
	var sd := _against(desk, "sovdesk", "S")
	_on(sd, "phone", -0.2, 0.0)
	_mess(desk, 8)
	_spot(desk.get_center().x + 0.5, 0.8, "dispatcher")
	_spot(wait.get_center().x, 0.0, "waiting room")

# ------------------------------------------------------------ the bunker
## Three rooms under the yard: the one with the stairs and Kuzmich's counter,
## the barracks to the north and the machine room to the south.
func bunker(node: Node3D, main: Rect2, north: Rect2, south: Rect2, stairs: Vector2) -> void:
	begin(node, 2.6, -4.0, "Bunker")      # the slab above has its underside at -1.30: the ceiling stays well clear of it
	under = [main, north, south, Rect2(-17, 1, 6, 2)]
	var green := Color(0.15, 0.20, 0.15)
	_holes.append({"p": Vector2(main.end.x, stairs.y), "w": 2.0, "h": 2.6, "x": false})
	_taken.append(Rect2(main.end.x - 1.8, stairs.y - 1.1, 2.0, 2.2))
	_taken.append(Rect2(main.position.x, main.position.y, 3.4, main.size.y))      # the shop
	_taken.append(Rect2(-22.4, 1.2, 3.2, 3.4))                                   # where people wait out an emission
	_door(Vector2(-22.4, main.position.y - 0.1), 1.8, true)
	_door(Vector2(-22.4, main.end.y + 0.1), 1.8, true)
	for z in [main.position.y - 0.15, main.end.y + 0.15]:      # the thickness of the wall
		for s in [-0.93, 0.93]:
			_box(world.m_concrete, Vector3(-22.4 + s, -4.0 + 1.06, z), Vector3(0.10, 2.12, 0.5))
		_box(world.m_concrete, Vector3(-22.4, -4.0 + 2.15, z), Vector3(1.96, 0.10, 0.5))
	# ---- the main room
	_room(main.grow(0.065), painted(green, 1.45, Color(0.52, 0.51, 0.46)), bare())
	_at("bunkbed", Vector2(-18.15, 5.4))
	_wall_rug(main, "S", 0.86, Vector2(2.0, 1.2), 1.15)
	_rug(Vector2(-18.4, 4.1), Vector2(2.0, 1.1), REDS[0])
	_at("medcab", Vector2(-17.35, 3.75), -90.0)
	_at("backpack", Vector2(-19.6, 5.6), 30.0, "", false)
	var desk := _at("sovdesk", Vector2(-18.4, -1.55))
	_on(desk, "r354", -0.15, -0.1)
	_on(desk, "ta57", 0.42, 0.0, -15.0)
	_on(desk, "mug", 0.25, 0.22)
	_on(desk, "ashtray", -0.55, 0.2)
	_at("stool", Vector2(-18.5, -0.7), 10.0)
	_hang(main, "notice", "N", 0.86, 1.25)
	_hang(main, "poster4", "N", 0.885, 1.55)
	_hang(main, "poster6", "N", 0.825, 1.5)
	_on(_at("locker", Vector2(-17.4, 0.0), -90.0), "quartz", 0.0, 0.0, 15.0)
	_at("gunrack", Vector2(-20.4, -1.68))
	_hang(main, "hermdoor", "N", 0.275, 0.05)
	_at("ammocrate", Vector2(-19.7, -1.0), 80.0)
	_at("bench", Vector2(-20.6, 5.2), 180.0)
	_hang(main, "poster1", "S", 0.72, 1.4)
	_hang(main, "elpanel", "E", 0.22, 1.3)
	var tb := _at("table", Vector2(-21.4, -0.1))
	_on(tb, "vodka", 0.1, 0.1)
	_on(tb, "mug", -0.15, 0.25)
	_on(tb, "conserve", 0.2, -0.3)
	_on(tb, "bread", -0.15, -0.2, 40.0)
	_at("stool", Vector2(-21.3, 0.75), 20.0)
	_at("chair", Vector2(-22.1, -0.2), 90.0)
	_mess(Rect2(-21, -1.5, 3.5, 2.5), 3)
	# ---- the barracks
	_room(north, painted(Color(0.20, 0.17, 0.11), 1.45, Color(0.52, 0.50, 0.44)), boards())
	_at("bunkbed", Vector2(north.position.x + 0.75, north.position.y + 1.3), 90.0)
	_at("bunkbed", Vector2(north.position.x + 3.2, north.position.y + 0.75))
	_at("bunkbed", Vector2(north.end.x - 0.75, north.position.y + 1.3), -90.0)
	_wall_rug(north, "N", 0.43, Vector2(1.9, 1.1), 1.2)
	_rug(Vector2(north.get_center().x - 0.2, north.get_center().y + 0.3), Vector2(2.4, 1.6), REDS[1])
	var t := _at("table", Vector2(north.end.x - 0.6, north.end.y - 0.95), 90.0)
	_on(t, "lantern", 0.0, 0.0)
	_on(t, "bread", 0.2, 0.25, 30.0)
	_on(t, "conserve", -0.2, 0.2)
	_on(t, "vodka", -0.2, -0.25)
	_at("chair", Vector2(north.end.x - 1.35, north.end.y - 0.9), 90.0)
	_at("stool", Vector2(north.end.x - 0.6, north.end.y - 1.9))
	_at("potbelly", Vector2(north.position.x + 0.75, north.end.y - 0.7), 180.0)
	_at("armchair", Vector2(north.end.x - 2.6, north.get_center().y + 0.2), -130.0)
	_against(north, "locker", "N", 0.72)
	_against(north, "locker", "N", 0.79)
	_hang(north, "poster5", "W", 0.75, 1.4)
	_hang(north, "poster3", "E", 0.6, 1.4)
	_hang(north, "carpet", "S", 0.2, 0.8)
	_at("suitcase", Vector2(north.position.x + 0.8, north.position.y + 2.7), 20.0, "", false)
	_mess(north, 3)
	# ---- the machine room
	_room(south, painted(Color(0.22, 0.23, 0.22), 1.2, Color(0.46, 0.45, 0.42)), bare())
	_at("generator", Vector2(south.position.x + 1.3, south.end.y - 0.8), 180.0)
	_at("pump", Vector2(south.end.x - 0.8, south.end.y - 1.0), -90.0)
	_hang(south, "switchboard", "W", 0.45, 1.0)
	_hang(south, "jbox", "W", 0.25, 1.1)
	_at("workbench", Vector2(south.position.x + 3.9, south.end.y - 0.55), 180.0)
	_against(south, "rack", "E", 0.35)
	for e in [[0.5, 0.0], [0.5, 0.2], [0.5, -0.25]]:
		_at("jar", Vector2(south.end.x - 0.45, south.position.y + 1.5 + e[1]), 0.0, "", false)
	_against(south, "barrel", "N", 0.06)
	_against(south, "barrel", "N", 0.17)
	_against(south, "canister", "NW")
	_against(south, "canister", "NW")
	_taken.append(Rect2(-21.6, south.position.y, 2.0, 0.6))      # the fire shield
	_against(south, "gascyl", "E", 0.55)
	_against(south, "tires", "E", 0.1)
	_hang(south, "fireshield", "N", 0.79, 0.1)
	_hang(south, "poster2", "W", 0.72, 1.4)
	for k in 2:
		var pipe: MeshInstance3D = world.cyl(b, Vector3(south.get_center().x, -1.6 - 0.22 * k, south.end.y - 0.25), 0.09 - 0.02 * k, south.size.x - 0.2, world.m_rust, false)
		pipe.rotation_degrees.z = 90.0
	_spot(-22.4, north.end.y - 1.2, "barracks")
	_spot(-22.4, south.position.y + 1.2, "machine room")
	_spot(-19.0, 0.4, "main room")
	finish(60.0)

const BENCH := 0.7                 # the workbench's top (its pegboard and toolbox stand higher)

## Sasha's lab under the school (World._lab builds the walls). The floor is at y = -2.5;
## all coordinates are the map's. `way`: the corridor, `lab_`: the room with the desk,
## `lair`: the other one. Returns where the notes lie.
func lab(node: Node3D, way: Rect2, lab_: Rect2, lair: Rect2, doors: Array, stairs_z: float) -> Dictionary:
	begin(node, 2.2, -2.5, "Lab")
	var marks := {}
	var sick := Color(0.13, 0.19, 0.17)
	for dz in doors:                 # the doorways in the corridor's east wall
		_door(Vector2(way.end.x + 0.15, dz), 1.4, false, "", 2.1)
	_door(Vector2(way.end.x + 0.15, stairs_z), 2.5, false, "", 2.1)     # the stairs come in from the east
	# ---- the corridor: nothing in the middle
	_room(way.grow(0.065), painted(sick, 1.4, Color(0.50, 0.50, 0.46)), bare())
	_hang(way, "notice", "W", 0.3, 1.4)
	_hang(way, "elpanel", "W", 0.62, 1.3)
	_hang(way, "poster3", "W", 0.9, 1.4)
	_hang(way, "jbox", "W", 0.45, 1.1)
	for k in 2:
		var pipe: MeshInstance3D = world.cyl(b, Vector3(way.position.x + 0.5 + 0.35 * k, -0.85, way.get_center().y), 0.07 - 0.02 * k, way.size.y, world.m_rust, false)
		pipe.rotation_degrees.x = 90.0
	for z in [way.position.y + 2.5, way.position.y + 9.0, way.position.y + 16.5]:       # things that were dropped
		_at("rubble", Vector2(way.position.x + 0.45, z), r.randf() * 360.0, "", false)
	_mess(way, 8)
	# ---- the lab
	_room(lab_.grow(0.065), painted(Color(0.18, 0.24, 0.22), 1.45, Color(0.55, 0.55, 0.50)), tiles())
	var desk := _against(lab_, "officedesk", "N", 0.28)
	_on(desk, "lamp", -0.3, 0.0)
	_on(desk, "mug", 0.05, 0.2)
	if not desk.is_empty():
		marks["notes"] = Vector3((desk["at"] as Vector3).x, desk["top"], (desk["at"] as Vector3).z)
		_at("chair", Vector2((desk["at"] as Vector3).x, (desk["at"] as Vector3).z + 0.85), 180.0 + 20.0)
	for k in 2:
		_against(lab_, "labcab", "N", 0.62 + 0.15 * k)
	_against(lab_, "labcab", "W", 0.2)
	for k in 3:                          # specimens, big
		_at("bigjar", Vector2(lab_.end.x - 0.55, lab_.position.y + 1.6 + 1.0 * k), 0.0)
	# the benches stand with their pegboards to a wall; things go on the bench (0.7 m), not on the pegboard
	var bench := _against(lab_, "workbench", "W", 0.64)
	_on(bench, "glassware", -0.85, 0.05, 10.0, BENCH)
	for k in 3:
		_on(bench, "labjar", 0.4 + 0.3 * k, 0.05, 0.0, BENCH)
	var bench2 := _against(lab_, "workbench", "S", 0.47)
	_on(bench2, "comp", 0.8, 0.0, 0.0, BENCH)
	_on(bench2, "glassware", -0.85, 0.05, -20.0, BENCH)
	_on(bench2, "labjar", 0.25, 0.05, 0.0, BENCH)
	_against(lab_, "rack", "S", 0.86)
	_against(lab_, "safe", "E", 0.9)
	_hang(lab_, "notice", "W", 0.8, 1.5)
	_hang(lab_, "poster2", "S", 0.5, 1.4)
	_hang(lab_, "elpanel", "N", 0.1, 1.3)
	_mess(lab_, 12, 2)
	_spot(lab_.position.x + 1.3, 37.0, "lab")
	# ---- the lair: a nest of mattresses and rubbish
	_room(lair.grow(0.065), painted(Color(0.16, 0.15, 0.12), 1.2, Color(0.42, 0.40, 0.36)), bare())
	_at("mattress", Vector2(lair.position.x + 1.4, lair.position.y + 1.2), 20.0, "", false)
	_at("mattress", Vector2(lair.get_center().x + 0.5, lair.end.y - 1.1), -70.0, "", false)
	_at("mattress", Vector2(lair.position.x + 1.6, lair.end.y - 1.6), 110.0, "", false)
	_against(lair, "barrel", "W", 0.5)
	_against(lair, "bucket", "N")
	_against(lair, "brokenchair", "NSW")
	_against(lair, "cardboard", "S")
	_hang(lair, "poster4", "N", 0.7, 1.5)
	_mess(lair, 14, 4)
	marks["lair"] = Vector3(lair.get_center().x, -2.5, lair.get_center().y)
	finish(60.0)
	return marks
