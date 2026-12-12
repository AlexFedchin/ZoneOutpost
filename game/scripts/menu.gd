extends CanvasLayer
## Menus as things you hold: the main menu is written on the clipboard by the
## campfire (camp.gd), the pause menu and your notes are on the PDA (hands.gd).
## Also the loading screen. Saves live in user://.

signal play(continued: bool)
signal resumed
signal to_main_menu
signal quit_game

var SAVE := "user://save.json"      # tests use another file

var page := ""            # "", "loading", "main", "confirm", "settings", "controls", "me", "map", "log", "system"
var camp: Node3D          # the campfire scene, while the main menu is up
var hands: Hands          # the player's PDA and clipboard, while the game runs
var _back_to := "main"
var _load: LoadingScreen
var _fade: ColorRect

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not InputMap.has_action("map"):
		InputMap.add_action("map")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_M
		InputMap.action_add_event("map", ev)
	_load = LoadingScreen.new()
	_load.visible = false
	add_child(_load)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)

## Cut to black, do something, come back.
func fade(what: Callable, out := 0.5, back := 0.9) -> void:
	if out > 0.0:
		var tw := create_tween()
		tw.tween_property(_fade, "color:a", 1.0, out)
		await tw.finished
	_fade.color.a = 1.0
	await what.call()
	for i in 4:
		await get_tree().process_frame
	create_tween().tween_property(_fade, "color:a", 0.0, back)

func is_open() -> bool:
	return page != ""

func has_save() -> bool:
	return FileAccess.file_exists(SAVE)

func progress(part: float, text: String) -> void:
	_load.progress(part, text)

func show_page(p: String) -> void:
	if camp and page != "" and p != page and p != "loading":
		Sfx.ui("page", -13.0)
	page = p
	_load.visible = p == "loading"
	if p == "loading":
		_load.begin()
		return
	if camp:
		camp.board.clear()
		if p != "":
			_paper(camp.board.root, p)
	elif hands:
		hands.raise("pda" if p != "" else "")
		if p != "":
			hands.pda.clear()
			_screen(hands.pda.root, p)

func _sub(p: String, from: String) -> void:
	_back_to = from
	show_page(p)

## M in play: the PDA straight on the map.
func _open_map(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.is_action_pressed("map") or e.echo:
		return
	var m := get_tree().current_scene
	var p = Game.player
	if m == null or p == null or not is_instance_valid(p) or p.dead or p.frozen or p.skinning or p.healing:
		return
	if not m.get("started") or m.has_method("_testing") and m._testing():
		return
	if m.hud.dialog_open() or m.hud.bag.is_open() or get_tree().paused:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	m._pause("map")
	get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if Blackbox.open:
		return
	if not is_open():
		if hands != null and camp == null:
			_open_map(e)
		return
	if page == "loading":
		return
	var tab := (e.is_action_pressed("pda") or e.is_action_pressed("map")) and hands != null and camp == null
	if e.is_action_pressed("map") and (get_viewport().gui_get_focus_owner() is LineEdit):
		return
	if not (e.is_action_pressed("ui_cancel") or tab):
		return
	get_viewport().set_input_as_handled()
	match page:
		"settings", "controls":
			if tab:
				resumed.emit()
			else:
				show_page(_back_to)
		"confirm": show_page("main")
		"main": pass
		_: resumed.emit()

func _input(e: InputEvent) -> void:
	if Blackbox.open or not is_open() or page == "loading":
		return
	var used := false
	if camp:
		used = camp.board.feed(camp.cam, e)
	elif hands:
		used = hands.feed(e)
	if used:
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------ the clipboard by the fire
func _paper(root: Control, p: String) -> void:
	var big := p in ["main", "confirm"]
	var head: String = {"main": "ZONE\nOUTPOST", "confirm": "START\nOVER?", "settings": "SETTINGS", "controls": "CONTROLS"}[p]
	var t := PropUi.label(head, "stencil", 102 if big else 84, Color(0.13, 0.12, 0.12, 0.92))
	t.add_theme_constant_override("line_spacing", -34)
	t.position = Vector2(62, 92 if big else 100)
	root.add_child(t)
	var box := VBoxContainer.new()
	box.position = Vector2(62, 352 if big else 216)
	box.size = Vector2(590, 560)
	box.add_theme_constant_override("separation", 0)
	root.add_child(box)
	match p:
		"main":
			var st := Stamp.new()
			st.position = Vector2(525, 800)
			root.add_child(st)
			box.add_child(PropUi.label("Pripyat outskirts, 30 years after", "type", 27, Color(PropUi.INK, 0.75)))
			_gap(box, 16)
			if has_save():
				_ink(box, "Continue", func() -> void: play.emit(true))
				_ink(box, "New game", func() -> void: show_page("confirm"))
			else:
				_ink(box, "Play", func() -> void: play.emit(false))
			_ink(box, "Settings", _sub.bind("settings", "main"))
			_ink(box, "Controls", _sub.bind("controls", "main"))
			_ink(box, "Quit", func() -> void: quit_game.emit())
		"confirm":
			box.add_child(PropUi.label("Your saved game will be lost. Nobody will remember you.", "type", 29, PropUi.INK, 560))
			_gap(box, 24)
			_ink(box, "Yes, start again", func() -> void: play.emit(false))
			_ink(box, "No, go back", func() -> void: show_page("main"))
		"settings":
			_settings(box, true)
			_gap(box, 8)
			_ink(box, "Back to the fire", func() -> void: show_page(_back_to), 52)
		_:
			_controls(box, true)
			_gap(box, 4)
			_ink(box, "Back to the fire", func() -> void: show_page(_back_to), 52)

func _gap(box: Control, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(c)

func _ink(box: Control, t: String, what: Callable, size := 70) -> Button:
	var b := PropUi.InkButton.new(t, size)
	b.pressed.connect(what, CONNECT_DEFERRED)
	box.add_child(b)
	return b

# ------------------------------------------------------------ the PDA
const TABS := [["me", "ITEMS"], ["map", "MAP"], ["log", "LOG"], ["system", "SYSTEM"]]

func _screen(root: Control, p: String) -> void:
	hands.backdrop(root)
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(24, 84)
	tabs.add_theme_constant_override("separation", 4)
	root.add_child(tabs)
	for t in TABS:
		var b := Button.new()
		b.text = t[1]
		b.custom_minimum_size = Vector2(164, 52)
		b.focus_mode = Control.FOCUS_NONE
		if t[0] == p or (t[0] == "system" and p in ["settings", "controls"]):
			b.add_theme_color_override("font_color", PropUi.AMBER)
		b.pressed.connect(show_page.bind(t[0]), CONNECT_DEFERRED)
		tabs.add_child(b)
	var line := ColorRect.new()
	line.color = Color(PropUi.GREEN, 0.5)
	line.position = Vector2(24, 138)
	line.size = Vector2(672, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(line)
	var box := VBoxContainer.new()
	box.position = Vector2(40, 160)
	box.size = Vector2(640, 740)
	box.add_theme_constant_override("separation", 6)
	root.add_child(box)
	match p:
		"me": hands.fill_me(box)
		"map": hands.fill_map(box)
		"log": hands.fill_log(box)
		"system":
			_key(box, "Back to the game", func() -> void: resumed.emit())
			_key(box, "Settings", _sub.bind("settings", "system"))
			_key(box, "Controls", _sub.bind("controls", "system"))
			_key(box, "Save, return to the campfire", func() -> void: to_main_menu.emit())
			_key(box, "Save and quit", func() -> void: quit_game.emit())
		"settings":
			_settings(box, false)
			_gap(box, 12)
			_key(box, "Back", func() -> void: show_page(_back_to))
		"controls":
			_controls(box, false)
			_gap(box, 8)
			_key(box, "Back", func() -> void: show_page(_back_to))

func _key(box: Control, t: String, what: Callable) -> Button:
	var b := Button.new()
	b.text = "> " + t
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(640, 64)
	b.add_theme_font_size_override("font_size", 36)
	b.pressed.connect(what, CONNECT_DEFERRED)
	box.add_child(b)
	return b

# ------------------------------------------------------------ shared pages
func _settings(box: Control, paper: bool) -> void:
	_choice(box, paper, "Graphics", Settings.PRESETS, Settings.graphics, func(i: int) -> void: Settings.graphics = i)
	_choice(box, paper, "Screen", ["Window", "Full screen"], 1 if Settings.fullscreen else 0, func(i: int) -> void: Settings.fullscreen = i == 1)
	_choice(box, paper, "Improvised lines", ["Text only", "Voiced"], 1 if Settings.voices else 0, func(i: int) -> void: Settings.voices = i == 1)
	_slider(box, paper, "Volume", Settings.volume, 0.0, 1.0, func(v: float) -> void: Settings.volume = v)
	_slider(box, paper, "Music", Settings.music, 0.0, 1.0, func(v: float) -> void: Settings.music = v)
	_slider(box, paper, "Mouse speed", Settings.mouse, 0.3, 2.5, func(v: float) -> void: Settings.mouse = v)

func _name(box: Control, paper: bool, t: String) -> void:
	box.add_child(PropUi.label(t, "type" if paper else "mono", 27 if paper else 26, Color(PropUi.INK, 0.7) if paper else Color(PropUi.GREEN, 0.7)))

func _choice(box: Control, paper: bool, name: String, options: Array, now: int, set_it: Callable) -> void:
	_name(box, paper, name)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	box.add_child(h)
	for i in options.size():
		var t := str(options[i])
		var b: Button = PropUi.InkButton.new(t, 46) if paper else Button.new()
		b.text = t if paper else ("[%s]" % t if i == now else " %s " % t)
		if i == now:
			b.add_theme_color_override("font_color", PropUi.RED if paper else PropUi.AMBER)
			if paper:
				var ring := Ring.new()
				ring.set_anchors_preset(Control.PRESET_FULL_RECT)
				b.add_child(ring)
		b.pressed.connect(func() -> void:
			set_it.call(i)
			Settings.apply_and_save()
			show_page.call_deferred(page))
		h.add_child(b)

func _slider(box: Control, paper: bool, name: String, now: float, lo: float, hi: float, set_it: Callable) -> void:
	_name(box, paper, name)
	var s := Ruler.new()
	s.paper = paper
	s.value = inverse_lerp(lo, hi, now)
	s.custom_minimum_size = Vector2(560, 52)
	s.changed.connect(func(v: float) -> void:
		set_it.call(lerpf(lo, hi, v))
		Settings.apply_and_save())
	box.add_child(s)

func _controls(box: Control, paper: bool) -> void:
	for r in [["W A S D", "Move"], ["Shift", "Sprint"], ["Space", "Jump"], ["Left mouse", "Shoot"], ["Right mouse", "Aim (hold)"], ["R", "Reload"], ["1, 2, 3", "First gun, second gun, knife"], ["Q, wheel", "The other gun"],
			["E", "Talk, search, trade, cut up"], ["F", "Flashlight"], ["H", "Use a medkit"], ["I", "Backpack: choose your guns"], ["Tab", "PDA: map, log"], ["M", "Map"], ["G", "Throw a bolt"], ["X", "Anti-rad"],["T (hold)", "Pass the time"], ["V", "Voices on or off"], ["F8", "Report a problem"], ["Esc", "Pause"]]:
		var h := HBoxContainer.new()
		var k := PropUi.label(r[0], "type" if paper else "mono", 25, PropUi.RED if paper else PropUi.AMBER)
		k.custom_minimum_size = Vector2(190, 41)
		k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(k)
		h.add_child(PropUi.label(r[1], "hand" if paper else "mono", 34 if paper else 25, PropUi.INK if paper else PropUi.GREEN))
		box.add_child(h)

## A pencil ring round the chosen word.
class Ring extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in 34:
			var a := -0.6 + i / 33.0 * (TAU + 0.5)
			var r := 1.0 + i * 0.002
			pts.append(size * 0.5 + Vector2(cos(a) * size.x * 0.52 * r, sin(a) * size.y * 0.42 * r + sin(a * 3.0) * 1.5))
		draw_polyline(pts, Color(PropUi.RED, 0.8), 3.0, true)

## A slider: a drawn scale with a mark on it.
class Ruler extends Control:
	signal changed(v: float)
	var value := 0.5
	var paper := true
	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			value = clampf((e.position.x - 12.0) / (size.x - 24.0), 0.0, 1.0)
			changed.emit(value)
			queue_redraw()
			accept_event()
	func _draw() -> void:
		var c := PropUi.INK if paper else PropUi.GREEN
		var y := size.y * 0.55
		draw_line(Vector2(12, y), Vector2(size.x - 12, y), Color(c, 0.7), 2.0, true)
		for i in 11:
			var x := 12.0 + (size.x - 24.0) * i / 10.0
			draw_line(Vector2(x, y - (10 if i % 5 == 0 else 6)), Vector2(x, y), Color(c, 0.6), 2.0, true)
		var m := Vector2(12.0 + (size.x - 24.0) * value, y)
		if paper:
			draw_line(m + Vector2(-9, -19), m + Vector2(8, 13), PropUi.RED, 4.0, true)
			draw_line(m + Vector2(9, -18), m + Vector2(-9, 14), PropUi.RED, 4.0, true)
		else:
			draw_rect(Rect2(m - Vector2(6, 18), Vector2(12, 30)), PropUi.AMBER)

## A faded rubber stamp.
class Stamp extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotation = -0.22
	func _draw() -> void:
		var c := Color(0.55, 0.08, 0.06, 0.6)
		draw_arc(Vector2.ZERO, 92, 0, TAU, 60, c, 5.0, true)
		draw_arc(Vector2.ZERO, 80, 0, TAU, 60, c, 2.0, true)
		for i in 3:
			var a := -PI / 2 + i * TAU / 3.0
			var pts := PackedVector2Array()
			for k in 13:
				pts.append(Vector2.from_angle(a - 0.52 + k * 1.04 / 12.0) * 58.0)
			for k in 13:
				pts.append(Vector2.from_angle(a + 0.52 - k * 1.04 / 12.0) * 19.0)
			draw_colored_polygon(pts, c)
		draw_circle(Vector2.ZERO, 10, c)
		draw_string(PropUi.font("stencil"), Vector2(-104, 124), "EXCLUSION ZONE", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, c)
