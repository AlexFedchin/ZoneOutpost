extends Node
## Draws the icons of everything in the backpack from the models themselves, into game/assets/icons.
##   python dev/hidden.py engine:res://dev/icons.tscn [--only=g_akm,medkit]     (then: play.ps1 -ImportOnly)
## The suits (Items.SUITS): s_<id> from the chest up for the backpack, sb_<id> head to foot for the suit you wear.

# file name -> [model, options for Kit.item, size, turn (Euler degrees)]
const CLEAN := {"moss": 0.0, "dirt": 0.35}
const OLD := {"moss": 0.0, "dirt": 0.9, "sat": 0.45, "bright": 0.8}
const THINGS := {
	"a_545x39": ["a_box", CLEAN, Vector3(18, 35, 0)], "a_762x39": ["ammobox", CLEAN, Vector3(18, 35, 0)], "a_762x54R": ["a_box", {"sat": 0.5, "dirt": 0.5, "moss": 0.0}, Vector3(18, -40, 0)],
	"a_556x45": ["a_boxes", {"pick": "BlazerBrass", "moss": 0.0, "dirt": 0.9, "sat": 0.5}, Vector3(28, 35, 0)], "a_9x39": ["a_box", {"moss": 0.0, "dirt": 1.0, "sat": 0.1, "bright": 0.45}, Vector3(18, 35, 0)],
	"a_762x25": ["a_boxes", {"pick": "Browning", "moss": 0.0, "dirt": 0.9, "sat": 0.45}, Vector3(28, 35, 0)], "a_762x38": ["a_pm", {"moss": 0.0, "dirt": 0.2, "bright": 1.6}, Vector3(60, 70, 20)],
	"a_9x18": ["a_pm", {"moss": 0.0, "dirt": 0.0, "bright": 2.2}, Vector3(12, 20, 0)], "a_12gauge": ["a_shells", CLEAN, Vector3(22, 35, 0)],
	"medkit": ["stmedkit", CLEAN, Vector3(25, 25, 0)], "cannedfood": ["conserve", CLEAN, Vector3(15, 20, 0)], "vodka": ["vodka", CLEAN, Vector3(5, 20, 10)], "oldradio": ["radio", CLEAN, Vector3(12, 60, 0)],
	"gasmaskfilter": ["gp5", CLEAN, Vector3(5, 20, 0)], "huskhand": ["p_hand", {"moss": 0.0, "dirt": 0.7, "sat": 0.6, "bright": 0.75}, Vector3(0, 30, -40)], "dogclaw": ["p_claw", {"moss": 0.0, "dirt": 0.2, "bright": 1.5}, Vector3(0, 20, 0)],
	"bruteheart": ["p_heart", {"moss": 0.0, "dirt": 0.5, "sat": 0.8, "bright": 0.7}, Vector3(0, 10, 8)], "mutanteye": ["p_eye", {"plain": true}, Vector3(10, -28, 0)],
	"mutantgland": ["p_heart", {"moss": 0.0, "dirt": 1.0, "sat": 0.35, "bright": 0.55}, Vector3(160, 60, 30)], "u_fence": ["sandbags", CLEAN, Vector3(18, 25, 0)],
	"art_thorns": ["art_thorns", {"plain_art": true}, Vector3(15, 30, 0)], "art_cyan": ["art_cyan", {"plain_art": true}, Vector3(15, 30, 0)],
	"art_brain": ["art_brain", {"plain_art": true}, Vector3(15, 30, 0)], "art_crystal": ["art_crystal", {"plain_art": true}, Vector3(15, 30, 0)],
	"anti-rad": ["syringe", CLEAN, Vector3(0, 0, 35)],
	"def_wire": ["wire_coil", CLEAN, Vector3(25, 30, 0)], "def_mg": ["dshk", CLEAN, Vector3(10, 60, 0)], "def_flares": ["flare", CLEAN, Vector3(20, 30, 30)], "def_lights": ["generator", CLEAN, Vector3(18, 35, 0)],
	"q_notebook": ["journal", CLEAN, Vector3(40, 20, 0)], "q_notes": ["journal", OLD, Vector3(70, -30, 0)], "q_dampener": ["lab_jar", CLEAN, Vector3(10, 30, 0)],
	"q_package": ["weaponbox", OLD, Vector3(18, 35, 0)], "q_sensor": ["jbox", CLEAN, Vector3(18, 35, 0)], "q_pda": ["pda", CLEAN, Vector3(10, 20, 0)],
}
# guns: model, options, turn so that the muzzle points right and up is up
const GUNS := {
	"g_pm": ["pm", {"skip": ["ammo"], "mag1": true}, Vector3(0, 180, 0)], "g_nagant": ["g_nagant", {"skip": ["patron"]}, Vector3(0, 90, 0)], "g_tt": ["g_tt", {"skip": ["cartridge", "bullet"]}, Vector3(0, 90, 0)], "g_aps": ["g_aps", {}, Vector3.ZERO],
	"g_obrez": ["g_obrez", {}, Vector3(90, -90, 0)], "g_smg": ["g_smg", {}, Vector3(0, 180, 0)], "g_aksu": ["g_aksu", {}, Vector3(0, -90, 0)], "g_akm": ["g_akm", {}, Vector3(0, 90, 0)], "g_lr": ["g_lr", {}, Vector3(0, -90, 0)],
	"g_val": ["g_val", {"skip": ["bullet", "M_internals", "M_springs"]}, Vector3.ZERO], "g_toz": ["g_toz", {}, Vector3.ZERO], "g_pump": ["g_pump", {}, Vector3(0, -90, 0)], "g_saiga": ["g_saiga", {}, Vector3.ZERO],
	"g_mosin": ["g_mosin", {"skip": ["LP_Clip", "LP_Bullet"]}, Vector3(0, 90, 0)], "g_svd": ["g_svd", {}, Vector3(0, -90, 0)], "g_knife": ["g_knife", {"pick": "Knife_001"}, Vector3(90, 0, 0)],
}
var vp: SubViewport
var cam: Camera3D
var stage: Node3D
var only: PackedStringArray = []
const OUT := "res://assets/icons"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	vp = SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_8X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.85, 0.9, 1.0); e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e; vp.add_child(we)
	for l in [[Vector3(-50, 35, 0), 2.2, Color(1, 0.95, 0.85)], [Vector3(-15, -60, 0), 1.0, Color(0.7, 0.8, 1.0)], [Vector3(-10, 170, 0), 1.2, Color(1, 0.9, 0.75)]]:
		var d := DirectionalLight3D.new(); d.rotation_degrees = l[0]; d.light_energy = l[1]; d.light_color = l[2]; vp.add_child(d)
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; vp.add_child(cam); cam.current = true
	for k in GUNS:
		await _model(k, GUNS[k], Vector2i(420, 190))
	for k in THINGS:
		await _model(k, THINGS[k], Vector2i(190, 190))
	await _ak()
	await _made()
	await _bodies()
	await _suits()
	get_tree().quit()

func _want(k: String) -> bool:
	return only.is_empty() or k in only

func _clear() -> Node3D:
	if stage: stage.free()
	stage = Node3D.new(); vp.add_child(stage)
	return stage

func _model(k: String, d: Array, px: Vector2i) -> void:
	if not _want(k) or not Kit.has(d[0]): return
	var gun := k.begins_with("g_")
	var found := []
	var root: Node3D = (load("res://assets/m/%s.glb" % d[0]) as PackedScene).instantiate()
	Kit._collect(root, Transform3D(), "", d[1], found)
	if d[1].get("mag1", false):           # the Makarov comes with spare magazines: the upright one is in the gun
		var mags := found.filter(func(f): return "magazine" in str(root.get_path_to(f[2])))
		mags.sort_custom(func(a, b): return Kit.bounds(a[0], a[1]).size.y > Kit.bounds(b[0], b[1]).size.y)
		for m in mags.slice(1): found.erase(m)
	_clear()
	for f in found:
		var mi := MeshInstance3D.new(); mi.mesh = f[0]; mi.transform = f[1]; stage.add_child(mi)
		for si in mi.mesh.get_surface_count():
			var m: Material = f[2].get_surface_override_material(si)
			if m == null: m = mi.mesh.surface_get_material(si)
			if d[1].get("plain", false):
				m = m.duplicate()
				if m is BaseMaterial3D: m.albedo_color = Color(0.8, 0.72, 0.6, m.albedo_color.a); m.metallic = 0.0
			elif d[1].get("plain_art", false):
				pass                      # artifacts glow and gleam as they are
			elif gun:
				m = m.duplicate()
				if m is BaseMaterial3D: m.metallic = minf(m.metallic, 0.45)
			else:
				m = Kit.weather(m, d[1])
			mi.set_surface_override_material(si, m)
	stage.rotation_degrees = d[2]
	root.free()
	await _shoot(k, px)

## Fit what is on the stage into the picture, and keep it.
func _shoot(k: String, px: Vector2i, at := Vector3.INF, wide := 0.0) -> void:
	vp.size = px
	await get_tree().process_frame
	var bb := AABB(); var first := true
	for mi in stage.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible: continue
		var b := Kit.bounds(mi.mesh, mi.global_transform)
		bb = b if first else bb.merge(b); first = false
	var c := bb.get_center() if at == Vector3.INF else at
	var asp := float(px.x) / px.y
	cam.size = maxf(bb.size.y, bb.size.x / asp) * 1.06 if wide == 0.0 else wide
	var far := maxf(bb.size.length(), 0.01) if wide == 0.0 else 4.0
	cam.near = far * 0.01; cam.far = far * 6.0
	cam.global_position = c + Vector3(0, 0, far * 2.0)
	for i in 5: await get_tree().process_frame
	var img := vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT, k]))
	print("[icon] ", k, " ", bb.size)

func _ak() -> void:
	for e in [["g_ak", "97", Vector2i(420, 190)], ["u_mag", "99", Vector2i(190, 190)]]:
		if not _want(e[0]): continue
		var root: Node3D = load("res://assets/m/fpsak.glb").instantiate()
		_clear()
		for s in root.find_children("*", "MeshInstance3D", true, false):
			if not s.name.ends_with(e[1]): continue
			var mi := MeshInstance3D.new(); mi.mesh = s.mesh; stage.add_child(mi)
		stage.rotation_degrees = Vector3(0, 90, 0)
		root.free()
		await _shoot(e[0], e[2])

## Simple things there's no model of.
func _made() -> void:
	var add := func(mesh: Mesh, c: Color, metal: float, at := Vector3.ZERO, rot := Vector3.ZERO, glow := 0.0) -> void:
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.position = at; mi.rotation_degrees = rot
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = metal; m.roughness = 0.35
		if glow > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
		mi.material_override = m; stage.add_child(mi)
	if _want("scrapcopper"):
		_clear()
		for i in 5:
			var t := TorusMesh.new(); t.inner_radius = 0.30 + 0.02 * (i % 2); t.outer_radius = 0.36 + 0.02 * (i % 2)
			add.call(t, Color(0.72, 0.36, 0.18), 0.6, Vector3(0.02 * (i % 3), i * 0.055, 0), Vector3(5 * (i % 3), 0, 4 * (i % 2)))
		stage.rotation_degrees = Vector3(35, 20, 12)
		await _shoot("scrapcopper", Vector2i(190, 190))
	if _want("Sovietmedals"):
		_clear()
		var d := CylinderMesh.new(); d.top_radius = 0.3; d.bottom_radius = 0.3; d.height = 0.05
		var st := CylinderMesh.new(); st.top_radius = 0.22; st.bottom_radius = 0.22; st.height = 0.09; st.radial_segments = 5
		var r := BoxMesh.new(); r.size = Vector3(0.34, 0.34, 0.03)
		add.call(d, Color(0.75, 0.58, 0.25), 0.7, Vector3.ZERO, Vector3(90, 0, 0))
		add.call(st, Color(0.60, 0.09, 0.07), 0.2, Vector3.ZERO, Vector3(90, 0, 0))
		add.call(r, Color(0.50, 0.08, 0.07), 0.0, Vector3(0, 0.46, 0))
		r = BoxMesh.new(); r.size = Vector3(0.09, 0.34, 0.035)
		add.call(r, Color(0.70, 0.58, 0.28), 0.0, Vector3(0, 0.46, 0))
		stage.rotation_degrees = Vector3(0, 18, 8)
		await _shoot("Sovietmedals", Vector2i(190, 190))
	if _want("anomalouscrystal"):
		_clear()
		for i in 5:
			var c := CylinderMesh.new(); c.radial_segments = 6; c.top_radius = 0.0; c.bottom_radius = 0.16 - 0.02 * i; c.height = 1.0 - 0.14 * i
			add.call(c, Color(0.22, 0.75, 0.85), 0.1, Vector3([0.0, 0.17, -0.18, 0.08, -0.06][i], -0.07 * i, [0.0, 0.05, 0.02, 0.16, 0.15][i]), Vector3([0, -8, 6, 24, 20][i], 0, [0, -24, 28, -10, 14][i]), 0.35)
		await _shoot("anomalouscrystal", Vector2i(190, 190))
	if _want("bloodsuckertentacle"):       # a curled, tapering feeler, dark and wet
		_clear()
		var n := 40
		for i in n:
			var t := float(i) / n
			var r := 0.085 * (1.0 - t * 0.85) + 0.008
			var sp := SphereMesh.new(); sp.radius = r; sp.height = r * 2.0
			var a := t * 4.6
			add.call(sp, Color(0.30, 0.09, 0.08).lerp(Color(0.5, 0.25, 0.22), t * 0.6), 0.0, Vector3(cos(a) * (0.5 - t * 0.32), sin(a) * (0.5 - t * 0.32), t * 0.1))
		stage.rotation_degrees = Vector3(20, 10, 0)
		await _shoot("bloodsuckertentacle", Vector2i(190, 190))

func _bone_at(n: Node, part: String) -> Vector3:
	for sk in n.find_children("*", "Skeleton3D", true, false):
		for i in sk.get_bone_count():
			if part in sk.get_bone_name(i).to_lower():
				return sk.global_transform * sk.get_bone_global_pose(i).origin
	return Vector3.INF

func _bodies() -> void:
	for e in [["snorkfoot", "snork"], ["tushkanocarcass", "tushkano"]]:
		if not _want(e[0]): continue
		_clear()
		var b := Beast.make(e[1]); stage.add_child(b)
		if e[1] == "tushkano":
			b.die()
		for i in 70: await get_tree().process_frame
		stage.rotation_degrees = Vector3(12, 60, 0)
		for i in 3: await get_tree().process_frame
		if e[1] == "snork":
			var at := _bone_at(b, "l_foot")
			if at == Vector3.INF: at = _bone_at(b, "foot")
			print("[icon] snork foot at ", at)
			await _shoot(e[0], Vector2i(190, 190), at, 0.5)
		else:
			await _shoot(e[0], Vector2i(190, 190), Vector3(0, 0.12, 0), 0.8)
	var bg := ColorRect.new()
	for e in [["face_player", "mercst"], ["face_kuzmich", "sttrader"]]:
		if not _want(e[0]): continue
		_clear()
		var p := Person.make(e[1], "stand", false); stage.add_child(p)
		for i in 60: await get_tree().process_frame
		stage.rotation_degrees = Vector3(0, 180 + 14, 0)
		for i in 3: await get_tree().process_frame
		var at := _bone_at(p, "head")
		print("[icon] head at ", at)
		await _shoot(e[0], Vector2i(720, 260), at + Vector3(0, 0.06, 0), 0.62)
	bg.free()

## Every suit on its stalker: the chest and head for the backpack, all of him for the suit you wear.
func _suits() -> void:
	for k in Items.SUITS:
		if not _want("s_" + k) and not _want("sb_" + k): continue
		_clear()
		var p := Person.make(str(Items.SUITS[k][5]), "stand", false); stage.add_child(p)
		for i in 60: await get_tree().process_frame
		stage.rotation_degrees = Vector3(0, 180 + 22, 0)
		for i in 3: await get_tree().process_frame
		var head := _bone_at(p, "head")
		if _want("sb_" + k):
			await _shoot("sb_" + k, Vector2i(300, 600), Vector3(0, 0.98, 0), 2.08)
		if _want("s_" + k):
			await _shoot("s_" + k, Vector2i(190, 190), head + Vector3(0, -0.2, 0), 1.02)
