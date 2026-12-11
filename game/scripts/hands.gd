class_name Hands
extends CanvasLayer
## What you hold up to look at: the PDA (peeking from the corner, or raised as
## the pause menu) and the clipboard (conversations and trade). They are real
## models in a small world of their own, drawn over the game, so they never
## stick into walls.

var pda: PropUi
var board: PropUi
var cam: Camera3D
var peek := true
var warning := ""
var _vp: SubViewport
var _sun: DirectionalLight3D
var _env: Environment
var _up := ""
var _tick := 0.0
var _status: StatusPage
var _map: Texture2D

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
	board = PropUi.clipboard()
	_vp.add_child(board)
	pda.transform = _place("pda_low")
	board.transform = _place("board_low")
	status_page()

func _place(k: String) -> Transform3D:
	var half := tan(deg_to_rad(cam.fov * 0.5))
	var wide := half * float(_vp.size.x) / float(_vp.size.y)
	match k:
		"pda_peek":
			return Transform3D(Basis.from_euler(Vector3(-0.12, 0.30, 0.07)), Vector3(-wide * 0.62 + 0.058, -half * 0.62 + 0.062, -0.62))
		"pda_low":
			return Transform3D(Basis.from_euler(Vector3(-0.6, 0.4, 0.2)), Vector3(-wide * 0.62 + 0.04, -0.40, -0.62))
		"pda_up":
			return Transform3D(Basis.from_euler(Vector3(-0.03, 0.045, 0.008)), Vector3(0.0, -0.001, -0.188))
		"board_up":
			return Transform3D(Basis.from_euler(Vector3(-0.10, -0.12, -0.018)), Vector3(wide * 0.58 - 0.14, -0.008, -0.58))
	return Transform3D(Basis.from_euler(Vector3(-0.9, -0.3, -0.2)), Vector3(0.16, -0.60, -0.58))

func raise(what: String) -> void:
	if what != _up:
		if what == "pda":
			Sfx.ui("cloth", -14.0)
			Sfx.ui("pda_on", -12.0)
		elif what == "board":
			Sfx.ui("cloth", -16.0)
			Sfx.ui("paper_up", -8.0)
		elif _up == "pda":
			Sfx.ui("pda_off", -12.0)
			Sfx.ui("cloth", -16.0)
		else:
			Sfx.ui("paper_down", -10.0)
	_up = what

func up() -> String:
	return _up

func _process(delta: float) -> void:
	var want := get_viewport().get_visible_rect().size
	if Vector2(_vp.size) != want and want.x > 64:
		_vp.size = Vector2i(want)
	var k := 1.0 - exp(-delta * 10.0)
	var low := "pda_peek" if peek and _up == "" else "pda_low"
	pda.transform = pda.transform.interpolate_with(_place("pda_up" if _up == "pda" else low), k)
	board.transform = board.transform.interpolate_with(_place("board_up" if _up == "board" else "board_low"), k)
	board.visible = _up == "board" or board.position.y > -0.5
	pda.visible = pda.position.y > -0.36
	# lit like the world outside
	var day := clampf(sin(clampf((Game.minutes - Game.DAWN) / (Game.DUSK - Game.DAWN), 0.0, 1.0) * PI) * 2.2, 0.0, 1.0)
	_sun.light_energy = lerpf(0.35, 0.85, day)
	_sun.light_color = Color(1.0, 0.82, 0.6).lerp(Color(1.0, 0.97, 0.92), day)
	_env.ambient_light_energy = lerpf(0.25, 0.42, day)
	_tick -= delta
	if _tick <= 0.0 and _status and is_instance_valid(_status):
		_tick = 0.1
		_status.queue_redraw()

## A click or key for whatever is held up. True if it was used.
func feed(e: InputEvent) -> bool:
	if _up == "pda":
		return pda.feed(cam, e)
	if _up == "board":
		return board.feed(cam, e)
	return false

# ------------------------------------------------------------ what the PDA shows
func backdrop(root: Control) -> void:
	var b := Backdrop.new()
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(b)

## The big-letter page for when it hangs in the corner.
func status_page() -> void:
	pda.clear()
	_status = StatusPage.new()
	_status.hands = self
	_status.set_anchors_preset(Control.PRESET_FULL_RECT)
	pda.root.add_child(_status)

func fill_me(box: Control) -> void:
	var p = Game.player
	for r in [["HEALTH", "%d / 100" % int(p.health)], _gun_row(0), _gun_row(1), ["H  MEDKITS", str(Game.medkits)], ["MONEY", "%d RUB" % Game.money],
			["BARRICADES", "%d %%" % int(100.0 * Game.base_hp / Game.base_hp_max())], ["KILLS", str(Game.total_kills)]]:
		_row(box, r[0], r[1])
	_sep(box)
	box.add_child(PropUi.label("IN THE BACKPACK (%d RUB)   [I] TO OPEN IT" % Game.loot_value(), "mono", 26, Color(PropUi.GREEN, 0.65)))
	if Game.loot.is_empty():
		box.add_child(PropUi.label("Nothing but dust.", "mono", 28, PropUi.GREEN))
	for k in Game.loot:
		_row(box, "%d x %s" % [Game.loot[k], k], "%d RUB" % int(Items.price(k, true) * int(Game.loot[k])))
	_sep(box)
	var ups := {"mag": "Long magazine", "armor": "Body armour", "fence": "Barricades"}
	for k in ups:
		_row(box, ups[k], "%d / 3" % int(Game.upg[k]))

func _gun_row(i: int) -> Array:
	var g: String = Game.slots[i]
	if g == "":
		return ["%d  NOTHING" % (i + 1), ""]
	return ["%d  %s" % [i + 1, Guns.title(g).to_upper()] + (" <" if Game.player.weapon == g else ""), "%d / %d" % [Game.guns[g], Items.count("ammo:" + str(Guns.of(g)["cal"]))]]

func _row(box: Control, a: String, b: String) -> void:
	var h := HBoxContainer.new()
	var l := PropUi.label(a, "mono", 30, PropUi.GREEN)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(PropUi.label(b, "mono", 30, PropUi.AMBER))
	h.custom_minimum_size.x = 640
	box.add_child(h)

func _sep(box: Control) -> void:
	var c := ColorRect.new()
	c.color = Color(PropUi.GREEN, 0.25)
	c.custom_minimum_size = Vector2(640, 2)
	box.add_child(c)

func fill_log(box: Control) -> void:
	if Game.events.is_empty():
		box.add_child(PropUi.label("No entries.", "mono", 28, PropUi.GREEN))
	for k in mini(6, Game.events.size()):
		var t: String = Game.events[Game.events.size() - 1 - k]
		var i := t.find(": ")
		box.add_child(PropUi.label(t.substr(0, i).to_upper(), "mono", 22, Color(PropUi.AMBER, 0.85)))
		box.add_child(PropUi.label(t.substr(i + 2), "mono", 25, PropUi.GREEN, 640))

func fill_map(box: Control) -> void:
	var m := MapPage.new()
	m.custom_minimum_size = Vector2(640, 640)
	m.map = _map
	box.add_child(m)
	box.add_child(PropUi.label("Dots mark the doors you can go in by.", "mono", 22, Color(PropUi.GREEN, 0.6)))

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

class Backdrop extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.016, 0.034, 0.024))
		for i in range(0, int(size.y), 47):
			draw_line(Vector2(0, i), Vector2(size.x, i), Color(0.2, 0.6, 0.35, 0.05), 1.0)
		for i in range(0, int(size.x), 47):
			draw_line(Vector2(i, 0), Vector2(i, size.y), Color(0.2, 0.6, 0.35, 0.05), 1.0)
		draw_string(PropUi.font("mono"), Vector2(36, 62), "DAY %d   %s" % [Game.day, Game.clock_text()], HORIZONTAL_ALIGNMENT_LEFT, -1, 38, PropUi.GREEN)
		for i in 4:
			draw_rect(Rect2(600 + i * 22, 36, 16, 26), Color(PropUi.GREEN, 0.9 if i < 3 else 0.2))

class StatusPage extends Control:
	var hands: Hands
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var f := PropUi.font("mono")
		var bg := Color(0.016, 0.034, 0.024)
		if hands.warning != "" and int(Time.get_ticks_msec() / 350.0) % 2 == 0:
			bg = Color(0.30, 0.03, 0.02)
		draw_rect(Rect2(Vector2.ZERO, size), bg)
		var p = Game.player
		if p == null or not is_instance_valid(p):
			return
		var g := PropUi.GREEN
		draw_string(f, Vector2(0, 168), Game.clock_text(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 200, PropUi.AMBER if Game.is_night() else g)
		draw_string(f, Vector2(0, 236), "DAY %d" % Game.day, HORIZONTAL_ALIGNMENT_CENTER, size.x, 58, Color(g, 0.65))
		draw_line(Vector2(40, 264), Vector2(680, 264), Color(g, 0.4), 4.0)
		# the heart
		var hp: float = clampf(p.health / 100.0, 0.0, 1.0)
		var hc := g.lerp(Color(1, 0.2, 0.15), 1.0 - smoothstep(0.25, 0.6, hp))
		var pts := PackedVector2Array()
		var t := Time.get_ticks_msec() / 1000.0 * lerpf(1.9, 0.9, hp)
		for i in 81:
			var x := i / 80.0
			var b := fposmod(x * 2.6 - t, 1.0)
			var y := 0.0
			if b < 0.06:
				y = -b / 0.06
			elif b < 0.12:
				y = -1.0 + (b - 0.06) / 0.06 * 1.7
			elif b < 0.17:
				y = 0.7 - (b - 0.12) / 0.05 * 0.7
			pts.append(Vector2(40 + x * 400.0, 360 + y * 64.0))
		draw_polyline(pts, hc, 7.0, true)
		draw_string(f, Vector2(440, 400), "%d" % ceili(p.health), HORIZONTAL_ALIGNMENT_RIGHT, 240, 130, hc)
		draw_rect(Rect2(40, 450, 640, 28), Color(g, 0.16))
		draw_rect(Rect2(40, 450, 640 * hp, 28), hc)
		# ammunition and medkits
		var am := "--" if p.reloading > 0.0 or p.weapon == "knife" else str(p.rounds())
		draw_string(f, Vector2(40, 640), am, HORIZONTAL_ALIGNMENT_LEFT, -1, 180, PropUi.AMBER if p.weapon != "knife" and p.rounds() <= p.rounds_max() / 4 else g)
		if p.weapon != "knife":
			draw_string(f, Vector2(250, 640), "/%d" % p.spare(), HORIZONTAL_ALIGNMENT_LEFT, -1, 110, Color(g, 0.7))
		draw_string(f, Vector2(440, 640), "+%d" % Game.medkits, HORIZONTAL_ALIGNMENT_RIGHT, 240, 130, Color(1.0, 0.45, 0.4))
		draw_line(Vector2(40, 690), Vector2(680, 690), Color(g, 0.4), 4.0)
		if hands.warning != "":
			draw_multiline_string(f, Vector2(40, 770), hands.warning, HORIZONTAL_ALIGNMENT_CENTER, 640, 64, 3, Color(1, 0.75, 0.5))
		else:
			draw_string(f, Vector2(40, 806), "%d" % Game.money, HORIZONTAL_ALIGNMENT_LEFT, -1, 110, g)
			draw_string(f, Vector2(40, 870), "RUB", HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(g, 0.6))
			draw_string(f, Vector2(330, 806), "%d%%" % int(100.0 * Game.base_hp / Game.base_hp_max()), HORIZONTAL_ALIGNMENT_RIGHT, 350, 110, g)
			draw_string(f, Vector2(330, 870), "FENCE", HORIZONTAL_ALIGNMENT_RIGHT, 350, 52, Color(g, 0.6))

class MapPage extends Control:
	var map: Texture2D
	const SPAN := 140.0      # metres from the middle to the edge of the screen
	func _to(p: Vector3) -> Vector2:
		return Vector2(p.x + SPAN, p.z + SPAN) / (SPAN * 2.0) * size.x
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, Vector2(size.x, size.x))
		draw_rect(r, Color(0.02, 0.04, 0.03))
		if map:
			var k := map.get_width() / (Ground.HALF * 2.0)
			draw_texture_rect_region(map, r, Rect2((Ground.HALF - SPAN) * k, (Ground.HALF - SPAN) * k, SPAN * 2 * k, SPAN * 2 * k))
		for i in 8:
			var q := r.size.x * i / 7.0
			draw_line(Vector2(q, 0), Vector2(q, r.size.y), Color(0.3, 0.8, 0.5, 0.10), 1.0)
			draw_line(Vector2(0, q), Vector2(r.size.x, q), Color(0.3, 0.8, 0.5, 0.10), 1.0)
		for s in Game.shelters:
			draw_circle(_to(s["door"]), 3.5, Color(0.8, 1.0, 0.85, 0.8))
		draw_string(PropUi.font("mono"), _to(Game.camp) + Vector2(-44, -16), "OUTPOST", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PropUi.AMBER)
		draw_arc(_to(Game.camp), 10, 0, TAU, 20, PropUi.AMBER, 2.5, true)
		for n in Game.npcs:
			if n.alive:
				draw_circle(_to(n.global_position), 4.0, PropUi.AMBER)
		var pl = Game.player
		if pl:
			var c := _to(pl.global_position).clamp(Vector2(10, 10), r.size - Vector2(10, 10))
			var a: float = -pl.rotation.y - PI / 2
			draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(a) * 17.0, c + Vector2.from_angle(a + 2.5) * 12.0, c + Vector2.from_angle(a - 2.5) * 12.0]), Color(1, 0.35, 0.25))
