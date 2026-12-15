class_name Hands
extends CanvasLayer
## What you hold up to look at: the PDA (the pause menu, your tasks, the map). It is a real
## model in a small world of its own, drawn over the game, so they never
## stick into walls.

var pda: PropUi
var cam: Camera3D
var _vp: SubViewport
var _sun: DirectionalLight3D
var _env: Environment
var _up := ""
var _map: Texture2D
var amber: Texture2D         # the same, for the corner of the screen

func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(1600, 900)
	add_child(_vp)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.85, 0.88, 0.95)
	we.environment = _env
	_vp.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42, 28, 0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 3.0
	_vp.add_child(_sun)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.02
	_vp.add_child(cam)
	var pic := TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.texture = _vp.get_texture()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(pic)
	pda = PropUi.pda()
	_vp.add_child(pda)
	pda.transform = _place("pda_low")

func _place(k: String) -> Transform3D:
	var half := tan(deg_to_rad(cam.fov * 0.5))
	var wide := half * float(_vp.size.x) / float(_vp.size.y)
	match k:
		"pda_low":
			return Transform3D(Basis.from_euler(Vector3(-0.6, 0.4, 0.2)), Vector3(-wide * 0.62 + 0.04, -0.40, -0.62))
		"pda_up":
			return Transform3D(Basis.from_euler(Vector3(-0.03, 0.045, 0.008)), Vector3(0.0, -0.001, -0.188))
	return Transform3D()

func raise(what: String) -> void:
	if what != _up:
		if what == "pda":
			Sfx.ui("cloth", -14.0)
			Sfx.ui("pda_on", -12.0)
		elif _up == "pda":
			Sfx.ui("pda_off", -12.0)
			Sfx.ui("cloth", -16.0)
	_up = what

func up() -> String:
	return _up

func _process(delta: float) -> void:
	var want := get_viewport().get_visible_rect().size
	if Vector2(_vp.size) != want and want.x > 64:
		_vp.size = Vector2i(want)
	var k := 1.0 - exp(-delta * 10.0)
	pda.transform = pda.transform.interpolate_with(_place("pda_up" if _up == "pda" else "pda_low"), k)
	pda.visible = pda.position.y > -0.36
	# lit like the world outside
	var day := clampf(sin(clampf((Game.minutes - Game.DAWN) / (Game.DUSK - Game.DAWN), 0.0, 1.0) * PI) * 2.2, 0.0, 1.0)
	_sun.light_energy = lerpf(0.35, 0.85, day)
	_sun.light_color = Color(1.0, 0.82, 0.6).lerp(Color(1.0, 0.97, 0.92), day)
	_env.ambient_light_energy = lerpf(0.25, 0.42, day)

## A click or key for whatever is held up. True if it was used.
func feed(e: InputEvent) -> bool:
	if _up == "pda":
		return pda.feed(cam, e)
	return false

# ------------------------------------------------------------ what the PDA shows
func backdrop(root: Control) -> void:
	var b := Backdrop.new()
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(b)

func fill_me(box: Control) -> void:
	var p = Game.player
	for r in [_gun_row(0), _gun_row(1), _gun_row(2), ["H  " + Items.title(Game.heal_pick).to_upper(), str(Items.count(Game.heal_pick))],
			["X  " + Items.title(Game.rad_pick).to_upper(), str(Items.count(Game.rad_pick))], ["MONEY", "%d RUB" % Game.money],
			["BARRICADES", "%d %%" % int(100.0 * Game.base_hp / Game.base_hp_max())], ["KILLS", str(Game.total_kills)]]:
		_row(box, r[0], r[1])
	_sep(box)
	box.add_child(PropUi.label("IN THE BACKPACK (%d RUB)   [I] TO OPEN IT" % Game.loot_value(), "mono", 26, Color(PropUi.GLOW, 0.65)))
	if Game.loot.is_empty():
		box.add_child(PropUi.label("Nothing but dust.", "mono", 28, PropUi.GLOW))
	for k in Game.loot:
		_row(box, "%d x %s" % [Game.loot[k], k], "%d RUB" % int(Items.price(k, true) * int(Game.loot[k])))
	_sep(box)
	var ups := {"mag": "Long magazine", "armor": "Body armour", "fence": "Barricades"}
	for k in ups:
		_row(box, ups[k], "%d / 3" % int(Game.upg[k]))

## The story's missions, always followed, and the story so far.
func fill_missions(box: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 690)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var ms := Minimap.missions_of(get_tree())
	if ms.is_empty():
		list.add_child(PropUi.label("No missions right now.", "mono", 28, PropUi.GLOW, 620))
	for m in ms:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var mark := Mark.new()
		mark.custom_minimum_size = Vector2(22, 36)
		h.add_child(mark)
		h.add_child(PropUi.label(str(m.get("title", "")).to_upper(), "mono", 28, PropUi.BRIGHT, 586))
		list.add_child(h)
		var now := str(m.get("step", ""))
		for st in m.get("steps", []):
			var cur: bool = not st[1] and str(st[0]) == now
			var c := PropUi.BRIGHT if cur else Color(PropUi.GLOW, 0.45 if st[1] else 0.75)
			var row := HBoxContainer.new()
			var pad := Control.new()
			pad.custom_minimum_size.x = 32
			row.add_child(pad)
			row.add_child(PropUi.label(("[x] " if st[1] else "[ ] ") + str(st[0]), "mono", 23, c, 584))
			list.add_child(row)
		var gap := Control.new()
		gap.custom_minimum_size.y = 12
		list.add_child(gap)
	var story := Minimap.story_of(get_tree())
	var past: Array = story.journal() if story and story.has_method("journal") else []
	if past.is_empty():
		return
	_sep(list)
	list.add_child(PropUi.label("THE STORY SO FAR", "mono", 22, PropUi.BRIGHT))
	for k in past.size():
		var e: Array = past[past.size() - 1 - k]
		var g := Control.new()
		g.custom_minimum_size.y = 6
		list.add_child(g)
		list.add_child(PropUi.label(str(e[0]).to_upper(), "mono", 22, Color(PropUi.BRIGHT, 0.85), 620))
		list.add_child(PropUi.label(str(e[1]), "mono", 23, PropUi.GLOW, 620))

## Your ordinary tasks and their steps (the story's are missions). Pick one to follow it on the minimap.
func fill_tasks(box: Control, track: Callable) -> void:
	var feats = get_tree().current_scene.get("features")
	var jobs = feats.get("Jobs") if feats is Dictionary else null
	var mine_all: Array = jobs.ordinary() if jobs else []
	if mine_all.is_empty():
		box.add_child(PropUi.label("No tasks. Ask the stalkers at the outpost for work. Story missions are on the MISSIONS tab.", "mono", 28, PropUi.GLOW, 640))
		return
	box.add_child(PropUi.label("CLICK A TASK TO FOLLOW IT ON THE MINIMAP", "mono", 22, Color(PropUi.GLOW, 0.6)))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 690)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var on: Dictionary = jobs.tracked_job()
	for j in mine_all:
		var mine: bool = j == on
		var b := Button.new()
		b.text = ("> " if mine else "  ") + str(j["title"]).to_upper() + "  (%s)" % jobs.NAMES.get(str(j["giver"]), "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(620, 48)
		b.add_theme_font_size_override("font_size", 28)
		b.add_theme_color_override("font_color", PropUi.BRIGHT if mine else PropUi.GLOW)
		b.pressed.connect(track.bind(str(j["id"])), CONNECT_DEFERRED)
		list.add_child(b)
		for st in jobs.steps(j):
			var l := PropUi.label(("   [x] " if st[1] else "   [ ] ") + str(st[0]), "mono", 23, Color(PropUi.GLOW, 0.45 if st[1] else (0.95 if mine else 0.75)), 610)
			list.add_child(l)
		if mine:
			list.add_child(PropUi.label("   TRACKED: ON THE MINIMAP", "mono", 20, Color(PropUi.BRIGHT, 0.8)))
		var gap := Control.new()
		gap.custom_minimum_size.y = 12
		list.add_child(gap)

func _gun_row(i: int) -> Array:
	var g: String = Game.slots[i]
	if g == "":
		return ["%d  NOTHING" % (i + 1), ""]
	return ["%d  %s" % [i + 1, Guns.title(g).to_upper()] + (" <" if Game.player.weapon == g else ""), "%d / %d" % [Game.guns[g], Items.count("ammo:" + str(Guns.of(g)["cal"]))]]

func _row(box: Control, a: String, b: String) -> void:
	var h := HBoxContainer.new()
	var l := PropUi.label(a, "mono", 30, PropUi.GLOW)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(PropUi.label(b, "mono", 30, PropUi.BRIGHT))
	h.custom_minimum_size.x = 640
	box.add_child(h)

func _sep(box: Control) -> void:
	var c := ColorRect.new()
	c.color = Color(PropUi.GLOW, 0.25)
	c.custom_minimum_size = Vector2(640, 2)
	box.add_child(c)

func fill_log(box: Control) -> void:
	if Game.events.is_empty():
		box.add_child(PropUi.label("No entries.", "mono", 28, PropUi.GLOW))
	for k in mini(6, Game.events.size()):
		var t: String = Game.events[Game.events.size() - 1 - k]
		var i := t.find(": ")
		box.add_child(PropUi.label(t.substr(0, i).to_upper(), "mono", 22, Color(PropUi.BRIGHT, 0.85)))
		box.add_child(PropUi.label(t.substr(i + 2), "mono", 25, PropUi.GLOW, 640))

func fill_map(box: Control) -> void:
	var m := MapPage.new()
	m.custom_minimum_size = Vector2(640, 640)
	m.map = amber
	box.add_child(m)
	box.add_child(PropUi.label("Filled rhombus: a mission. Hollow: the task you follow. Dots: doors you can go in by.", "mono", 22, Color(PropUi.GLOW, 0.6), 640))

## Draw the district plan once, from the ground's own mask.
func make_map(g: Ground) -> void:
	var n := Ground.M / 2
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	for z in n:
		for x in n:
			var i := (z * 2) * Ground.M + x * 2
			var c := Color(0.03, 0.075, 0.05)
			if not g.district.has_point(Vector2(x - Ground.HALF, z - Ground.HALF)):
				c = Color(0.02, 0.05, 0.03) if (x * 7 + z * 13) % 5 else Color(0.04, 0.10, 0.05)
			if g.mask[i * 3 + 2] > 120:
				c = Color(0.07, 0.10, 0.06)
			if g.mask[i * 3 + 1] > 128:
				c = Color(0.07, 0.14, 0.10)
			if g.mask[i * 3] > 118:
				c = Color(0.10, 0.22, 0.15)
			if g.blocked[i]:
				c = Color(0.22, 0.46, 0.30)
			img.set_pixel(x, z, c)
	_map = ImageTexture.create_from_image(img)
	for z in n:
		for x in n:
			var v := img.get_pixel(x, z).g
			img.set_pixel(x, z, Color(v * 1.25, v * 0.78, v * 0.26))
	amber = ImageTexture.create_from_image(img)

class Backdrop extends Control:
	var head := ""           # instead of the day and the time (the main menu)
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.036, 0.022, 0.008))
		for i in range(0, int(size.y), 47):
			draw_line(Vector2(0, i), Vector2(size.x, i), Color(1.0, 0.62, 0.2, 0.05), 1.0)
		for i in range(0, int(size.x), 47):
			draw_line(Vector2(i, 0), Vector2(i, size.y), Color(1.0, 0.62, 0.2, 0.05), 1.0)
		draw_string(PropUi.font("mono"), Vector2(36, 62), head if head != "" else "DAY %d   %s" % [Game.day, Game.clock_text()], HORIZONTAL_ALIGNMENT_LEFT, -1, 38, PropUi.GLOW)
		for i in 4:
			draw_rect(Rect2(600 + i * 22, 36, 16, 26), Color(PropUi.GLOW, 0.9 if i < 3 else 0.2))

## The mission rhombus, for the PDA's mission headers.
class Mark extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		Minimap.rhomb(self, size / 2.0, 9.0, PropUi.GLOW)

class MapPage extends Control:
	var map: Texture2D
	const SPAN := 140.0      # metres from the middle to the edge of the screen
	func _to(p: Vector3) -> Vector2:
		return Vector2(p.x + SPAN, p.z + SPAN) / (SPAN * 2.0) * size.x
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, Vector2(size.x, size.x))
		draw_rect(r, Color(0.04, 0.025, 0.01))
		if map:
			var k := map.get_width() / (Ground.HALF * 2.0)
			draw_texture_rect_region(map, r, Rect2((Ground.HALF - SPAN) * k, (Ground.HALF - SPAN) * k, SPAN * 2 * k, SPAN * 2 * k))
		for i in 8:
			var q := r.size.x * i / 7.0
			draw_line(Vector2(q, 0), Vector2(q, r.size.y), Color(1.0, 0.65, 0.25, 0.10), 1.0)
			draw_line(Vector2(0, q), Vector2(r.size.x, q), Color(1.0, 0.65, 0.25, 0.10), 1.0)
		for s in Game.shelters:
			draw_circle(_to(s["door"]), 3.5, Color(PropUi.BRIGHT, 0.8))
		draw_string(PropUi.font("mono"), _to(Game.camp) + Vector2(-44, -16), "OUTPOST", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PropUi.BRIGHT)
		draw_arc(_to(Game.camp), 10, 0, TAU, 20, PropUi.BRIGHT, 2.5, true)
		for n in Game.npcs:
			if n.alive:
				draw_circle(_to(n.global_position), 4.0, PropUi.BRIGHT)
		var lo := Vector2(10, 10)
		var hi := r.size - Vector2(10, 10)
		var feats = get_tree().current_scene.get("features") if get_tree() and get_tree().current_scene else null
		var jobs = feats.get("Jobs") if feats is Dictionary else null
		if jobs and jobs.has_method("markers"):
			for mk in jobs.markers():
				if mk["pos"] != Vector3.INF:
					Minimap.rhomb(self, _to(mk["pos"]).clamp(lo, hi), 9.0, PropUi.GLOW, false)
		var f := PropUi.font("mono")
		for m in Minimap.missions_of(get_tree()):
			var p: Vector3 = m.get("pos", Vector3.INF)
			if p == Vector3.INF:
				continue
			var c := _to(p).clamp(lo, hi)
			Minimap.rhomb(self, c, 9.0, PropUi.GLOW)
			var t := str(m.get("title", "")).to_upper()
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var at := Vector2(c.x + 14, c.y + 6)
			if c.distance_to(_to(Game.camp)) < 60.0:
				at = Vector2(c.x - w / 2.0, maxf(c.y, _to(Game.camp).y) + 40)       # clear of the OUTPOST label and you
			if at.x + w > r.size.x - 4:
				at.x = c.x - 14 - w
			at.x = maxf(at.x, 4)
			at.y = clampf(at.y, 18, r.size.y - 4)
			draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.85))
			draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PropUi.BRIGHT)
		var pl = Game.player
		if pl:
			var c := _to(pl.global_position).clamp(Vector2(10, 10), r.size - Vector2(10, 10))
			var a: float = -pl.rotation.y - PI / 2
			draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(a) * 17.0, c + Vector2.from_angle(a + 2.5) * 12.0, c + Vector2.from_angle(a - 2.5) * 12.0]), Color(1, 0.35, 0.25))
