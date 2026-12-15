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

## One page for all your work: the main story's missions (always followed), the side quests
## (pick one to follow it on the minimap), and the story so far.
func fill_missions(box: Control, track: Callable) -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 730)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	# the main story
	_section(list, "MAIN STORY", "always followed", true)
	var ms := Minimap.missions_of(get_tree())
	if ms.is_empty():
		list.add_child(PropUi.label("Nothing right now.", "mono", 25, Color(PropUi.GLOW, 0.75), 620))
	for m in ms:
		list.add_child(PropUi.label(str(m.get("title", "")).to_upper(), "mono", 27, PropUi.BRIGHT, 600))
		_steps(list, m.get("steps", []), str(m.get("step", "")), true)
		_gap(list, 8)
	# the side quests
	_gap(list, 6)
	_section(list, "SIDE QUESTS", "click one to follow it", false)
	var feats = get_tree().current_scene.get("features")
	var jobs = feats.get("Jobs") if feats is Dictionary else null
	var side: Array = jobs.ordinary() if jobs else []
	if side.is_empty():
		list.add_child(PropUi.label("None. Ask the stalkers at the outpost for work.", "mono", 25, Color(PropUi.GLOW, 0.75), 620))
	var on: Dictionary = jobs.tracked_job() if jobs else {}
	for j in side:
		var mine: bool = j == on
		var b := Button.new()
		b.text = ("> " if mine else "  ") + str(j["title"]).to_upper() + "  (%s)" % jobs.NAMES.get(str(j["giver"]), "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(620, 44)
		b.add_theme_font_size_override("font_size", 25)
		b.add_theme_color_override("font_color", PropUi.BRIGHT if mine else PropUi.GLOW)
		b.pressed.connect(track.bind(str(j["id"])), CONNECT_DEFERRED)
		list.add_child(b)
		var st: Array = jobs.steps(j)
		_steps(list, st, jobs.current_step(j), mine)
		if mine:
			list.add_child(PropUi.label("      FOLLOWED: ON THE MINIMAP", "mono", 19, Color(PropUi.BRIGHT, 0.8)))
		_gap(list, 6)
	# the story so far
	var story := Minimap.story_of(get_tree())
	var past: Array = story.journal() if story and story.has_method("journal") else []
	if past.is_empty():
		return
	_gap(list, 6)
	_section(list, "THE STORY SO FAR", "", true)
	for k in past.size():
		var e: Array = past[past.size() - 1 - k]
		_gap(list, 4)
		list.add_child(PropUi.label(str(e[0]).to_upper(), "mono", 22, Color(PropUi.BRIGHT, 0.85), 620))
		list.add_child(PropUi.label(str(e[1]), "mono", 23, PropUi.GLOW, 620))

## A section's head: a rhombus (filled for the story, hollow for side quests), the name, a dim note, a rule.
func _section(list: Control, t: String, note: String, filled: bool) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var mark := Mark.new()
	mark.filled = filled
	mark.custom_minimum_size = Vector2(22, 36)
	h.add_child(mark)
	h.add_child(PropUi.label(t, "mono", 30, PropUi.BRIGHT))
	if note != "":
		var n := PropUi.label(note, "mono", 20, Color(PropUi.GLOW, 0.55))
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(n)
	list.add_child(h)
	var c := ColorRect.new()
	c.color = Color(PropUi.GLOW, 0.4)
	c.custom_minimum_size = Vector2(620, 2)
	list.add_child(c)
	_gap(list, 4)

## [x] / [ ] steps, indented; the one you are on is bright.
func _steps(list: Control, steps: Array, now: String, lit: bool) -> void:
	for st in steps:
		var cur: bool = not st[1] and str(st[0]) == now
		var c := PropUi.BRIGHT if cur and lit else Color(PropUi.GLOW, 0.45 if st[1] else (0.9 if cur else 0.7))
		var row := HBoxContainer.new()
		var pad := Control.new()
		pad.custom_minimum_size.x = 32
		row.add_child(pad)
		row.add_child(PropUi.label(("[x] " if st[1] else "[ ] ") + str(st[0]), "mono", 23, c, 584))
		list.add_child(row)

func _gap(list: Control, h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size.y = h
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(g)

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
	m.custom_minimum_size = Vector2(640, 610)
	m.map = amber
	box.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	box.add_child(h)
	for k in [["+", func() -> void: m.zoom_by(1.5)], ["-", func() -> void: m.zoom_by(1.0 / 1.5)], ["ME", m.on_me], ["OUTPOST", m.on_camp], ["ALL", m.show_all]]:
		var b := Button.new()
		b.text = k[0]
		b.custom_minimum_size = Vector2(64 if k[0].length() < 3 else 120, 46)
		b.add_theme_font_size_override("font_size", 24)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(k[1])
		h.add_child(b)
	box.add_child(PropUi.label("Wheel: zoom. Drag or arrows: move. Filled rhombus: a mission, hollow: the side quest you follow, dots: doors.", "mono", 19, Color(PropUi.GLOW, 0.6), 640))
	m.grab_focus.call_deferred()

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

## The rhombus of the PDA's section heads: filled for the story, hollow for side quests.
class Mark extends Control:
	var filled := true
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		Minimap.rhomb(self, size / 2.0, 9.0, PropUi.GLOW, filled)

## The district plan on the PDA. Wheel zooms where you point, drag or the arrow keys move it.
## The view is kept until the game is closed.
class MapPage extends Control:
	var map: Texture2D
	const FAR := float(Ground.HALF)     # metres from the middle to the side, all of it
	const CLOSE := 22.0                # and zoomed right in
	static var span := 140.0           # metres from the middle to the left and right edges
	static var mid := Vector2.ZERO     # the world x, z in the middle
	var _drag := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		clip_contents = true

	func _k() -> float:                 # pixels a metre
		return size.x / (span * 2.0)

	func _to(p: Vector3) -> Vector2:
		return (Vector2(p.x, p.z) - mid) * _k() + size * 0.5

	func _from(q: Vector2) -> Vector2:
		return (q - size * 0.5) / _k() + mid

	func _keep() -> void:
		span = clampf(span, CLOSE, FAR)
		var half := Vector2(span, span * size.y / maxf(size.x, 1.0))
		var room := (Vector2.ONE * FAR - half).max(Vector2.ZERO)
		mid = mid.clamp(-room, room)
		queue_redraw()

	## Zoom in (k > 1) or out, keeping the point under `at` (pixels) where it is.
	func zoom_by(k: float, at := Vector2.INF) -> void:
		if at == Vector2.INF:
			at = size * 0.5
		var w := _from(at)
		span /= k
		span = clampf(span, CLOSE, FAR)
		mid = w - (at - size * 0.5) / _k()
		_keep()

	func pan(px: Vector2) -> void:
		mid -= px / _k()
		_keep()

	func on_me() -> void:
		var pl = Game.player
		if pl:
			mid = Vector2(pl.global_position.x, pl.global_position.z)
			_keep()

	func on_camp() -> void:
		mid = Vector2(Game.camp.x, Game.camp.z)
		_keep()

	func show_all() -> void:
		span = FAR
		mid = Vector2.ZERO
		_keep()

	func _ready() -> void:
		_keep.call_deferred()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			match e.button_index:
				MOUSE_BUTTON_WHEEL_UP:
					if e.pressed: zoom_by(1.2, e.position)
				MOUSE_BUTTON_WHEEL_DOWN:
					if e.pressed: zoom_by(1.0 / 1.2, e.position)
				MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
					_drag = e.pressed
					if e.pressed:
						grab_focus()
			accept_event()
		elif e is InputEventMouseMotion and _drag and e.button_mask != 0:
			pan(e.relative)
			accept_event()
		elif e is InputEventKey and e.pressed:
			var d: Vector2 = {KEY_LEFT: Vector2(1, 0), KEY_RIGHT: Vector2(-1, 0), KEY_UP: Vector2(0, 1), KEY_DOWN: Vector2(0, -1)}.get(e.keycode, Vector2.ZERO)
			if d != Vector2.ZERO:
				pan(d * size.x * 0.12)
				accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var k := _k()
		draw_rect(r, Color(0.04, 0.025, 0.01))
		if map:
			var tk := map.get_width() / (Ground.HALF * 2.0)
			var a := _from(Vector2.ZERO)
			var b := _from(size)
			draw_texture_rect_region(map, r, Rect2((a + Vector2.ONE * Ground.HALF) * tk, (b - a) * tk))
		# a grid every 50 m (every 20 m close up), fixed to the ground
		var step := 20.0 if span < 60.0 else 50.0
		var a0 := _from(Vector2.ZERO)
		var b0 := _from(size)
		var x := ceilf(a0.x / step) * step
		while x <= b0.x:
			var q := _to(Vector3(x, 0, 0)).x
			draw_line(Vector2(q, 0), Vector2(q, size.y), Color(1.0, 0.65, 0.25, 0.10), 1.0)
			x += step
		var z := ceilf(a0.y / step) * step
		while z <= b0.y:
			var q := _to(Vector3(0, 0, z)).y
			draw_line(Vector2(0, q), Vector2(size.x, q), Color(1.0, 0.65, 0.25, 0.10), 1.0)
			z += step
		var f := PropUi.font("mono")
		for s in Game.shelters:
			var d := _to(s["door"])
			if r.has_point(d):
				draw_circle(d, clampf(2.0 + k * 1.5, 2.5, 6.0), Color(PropUi.BRIGHT, 0.8))
		var cp := _to(Game.camp)
		draw_string_outline(f, cp + Vector2(-44, -16), "OUTPOST", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.8))
		draw_string(f, cp + Vector2(-44, -16), "OUTPOST", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PropUi.BRIGHT)
		draw_arc(cp, 10, 0, TAU, 20, PropUi.BRIGHT, 2.5, true)
		for n in Game.npcs:
			if n.alive:
				var q := _to(n.global_position)
				if r.has_point(q):
					draw_circle(q, 4.0, PropUi.BRIGHT)
					if span < 45.0 and "npc_name" in n:       # close up: who is who
						draw_string_outline(f, q + Vector2(7, -5), str(n.npc_name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
						draw_string(f, q + Vector2(7, -5), str(n.npc_name), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(PropUi.BRIGHT, 0.85))
		var lo := Vector2(10, 10)
		var hi := size - Vector2(10, 10)
		var feats = get_tree().current_scene.get("features") if get_tree() and get_tree().current_scene else null
		var jobs = feats.get("Jobs") if feats is Dictionary else null
		if jobs and jobs.has_method("markers"):
			for mk in jobs.markers():
				if mk["pos"] != Vector3.INF:
					Minimap.rhomb(self, _to(mk["pos"]).clamp(lo, hi), 9.0, PropUi.GLOW, false)
		for m in Minimap.missions_of(get_tree()):
			var p: Vector3 = m.get("pos", Vector3.INF)
			if p == Vector3.INF:
				continue
			var c := _to(p).clamp(lo, hi)
			Minimap.rhomb(self, c, 9.0, PropUi.GLOW)
			var t := str(m.get("title", "")).to_upper()
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var at := Vector2(c.x + 14, c.y + 6)
			if c.distance_to(cp) < 60.0:
				at = Vector2(c.x - w / 2.0, maxf(c.y, cp.y) + 40)       # clear of the OUTPOST label and you
			if at.x + w > size.x - 4:
				at.x = c.x - 14 - w
			at.x = maxf(at.x, 4)
			at.y = clampf(at.y, 18, size.y - 4)
			draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.85))
			draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PropUi.BRIGHT)
		var pl = Game.player
		if pl:
			var c := _to(pl.global_position).clamp(lo, hi)
			var ang: float = -pl.rotation.y - PI / 2
			draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(ang) * 17.0, c + Vector2.from_angle(ang + 2.5) * 12.0, c + Vector2.from_angle(ang - 2.5) * 12.0]), Color(1, 0.35, 0.25))
		# the scale
		var bar := step * k
		var y := size.y - 14.0
		draw_line(Vector2(14, y), Vector2(14 + bar, y), PropUi.BRIGHT, 2.0)
		for e in [14.0, 14.0 + bar]:
			draw_line(Vector2(e, y - 5), Vector2(e, y + 3), PropUi.BRIGHT, 2.0)
		draw_string_outline(f, Vector2(20 + bar, y + 6), "%d m" % int(step), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 4, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(20 + bar, y + 6), "%d m" % int(step), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PropUi.BRIGHT)