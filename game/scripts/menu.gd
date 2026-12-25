extends CanvasLayer
## Menus as things you hold: the main menu is on the PDA on the ammo crates by the
## campfire (camp.gd), the pause menu and your notes are on the PDA in your left hand (hands.gd).
## Also the loading screen. Saves live in user://.

signal play(continued: bool)
signal resumed
signal to_main_menu
signal quit_game

var SAVE := "user://save.json"      # tests use another file

var page := ""            # "", "loading", "main", "confirm", "settings", "controls", "me", "missions", "map", "log", "system"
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
	return FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE + ".bak")

func forget_save() -> void:
	for end in ["", ".new", ".bak"]:
		if FileAccess.file_exists(SAVE + end):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + end))

func progress(part: float, text: String) -> void:
	_load.progress(part, text)

var _grab := ""           # the action that waits for its new key
var _part := "game"       # which third of the settings is open

func show_page(p: String) -> void:
	if p != "controls":
		_grab = ""
	if camp and page != "" and p != page and p != "loading":
		Sfx.ui("pda_key", -14.0)
	page = p
	_load.visible = p == "loading"
	if p == "loading":
		_load.begin()
		return
	if camp:
		camp.board.clear()
		if p != "":
			_lap(camp.board.root, p)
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
	if _grab != "" and e is InputEventKey:         # waiting for a key to put an action on
		get_viewport().set_input_as_handled()
		if e.pressed and not e.echo:
			var code: int = e.physical_keycode
			if code in [KEY_F1, KEY_F8, KEY_1, KEY_2, KEY_3, KEY_4]:
				Sfx.ui("pda_deny", -12.0)
				return
			if code != KEY_ESCAPE:
				Settings.rebind(_grab, code)
			_grab = ""
			show_page.call_deferred("controls")
		return
	var used := false
	if camp:
		used = camp.board.feed(camp.cam, e)
	elif hands:
		used = hands.feed(e)
	if used:
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------ the PDA by the fire
func _lap(root: Control, p: String) -> void:
	var bd := Hands.Backdrop.new()
	bd.head = tr("ZONE OUTPOST")
	bd.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bd)
	var line := ColorRect.new()
	line.color = Color(PropUi.GLOW, 0.5)
	line.position = Vector2(24, 96)
	line.size = Vector2(root.size.x - 48, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(line)
	var box := VBoxContainer.new()
	box.position = Vector2(40, 118)
	box.size = Vector2(root.size.x - 80, BOTTOM - 118)
	box.add_theme_constant_override("separation", 6)
	root.add_child(box)
	match p:
		"main":
			box.add_child(PropUi.label(tr("PRIPYAT OUTSKIRTS, 30 YEARS AFTER"), "mono", 24, Color(PropUi.GLOW, 0.6)))
			_gap(box, 40)
			if has_save():
				_key(box, "Continue", func() -> void: play.emit(true))
				_key(box, "New game", func() -> void: show_page("confirm"))
			else:
				_key(box, "Play", func() -> void: play.emit(false))
			_key(box, "Settings", _sub.bind("settings", "main"))
			_key(box, "Controls", _sub.bind("controls", "main"))
			_key(box, "Quit", func() -> void: quit_game.emit())
		"confirm":
			box.add_child(PropUi.label(tr("START OVER?"), "mono", 40, PropUi.BRIGHT))
			_gap(box, 10)
			box.add_child(PropUi.label(tr("Your saved game will be lost. Nobody will remember you."), "mono", 28, PropUi.GLOW, 620))
			_gap(box, 30)
			_key(box, "Yes, start again", func() -> void: play.emit(false))
			_key(box, "No, go back", func() -> void: show_page("main"))
		"settings":
			_settings(box, false)
			_gap(box, 12)
			_key(box, "Back", func() -> void: show_page(_back_to))
		_:
			_controls(box, false)
			_gap(box, 4)
			_key(box, "Back", func() -> void: show_page(_back_to))

## Side by side columns filling the box: the list of their VBoxes.
func _cols(box: Control, n: int, gap := 40.0) -> Array:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(gap))
	box.add_child(h)
	var out := []
	for i in n:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		v.custom_minimum_size.x = (box.size.x - gap * (n - 1)) / n
		h.add_child(v)
		out.append(v)
	return out

func _gap(box: Control, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(c)

# ------------------------------------------------------------ the PDA
const TABS := [["me", "ITEMS"], ["missions", "MISSIONS"], ["map", "MAP"], ["log", "LOG"], ["record", "RECORD"], ["system", "SYSTEM"]]
const BOTTOM := 650.0      # the PDA's pages end here: the model's strips and frame are below

func _screen(root: Control, p: String) -> void:
	hands.backdrop(root)
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(24, 84)
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	for t in TABS:
		var b := Button.new()
		b.text = tr(t[1])
		b.custom_minimum_size = Vector2((root.size.x - 48 - 6 * (TABS.size() - 1)) / TABS.size(), 52)
		b.add_theme_font_size_override("font_size", 24)
		b.focus_mode = Control.FOCUS_NONE
		if t[0] == p or (t[0] == "system" and p in ["settings", "controls"]):
			b.add_theme_color_override("font_color", PropUi.BRIGHT)
		b.pressed.connect(show_page.bind(t[0]), CONNECT_DEFERRED)
		tabs.add_child(b)
	var line := ColorRect.new()
	line.color = Color(PropUi.GLOW, 0.5)
	line.position = Vector2(24, 138)
	line.size = Vector2(root.size.x - 48, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(line)
	var box := VBoxContainer.new()
	box.position = Vector2(40, 158)
	box.size = Vector2(root.size.x - 80, BOTTOM - 158)
	box.add_theme_constant_override("separation", 6)
	root.add_child(box)
	match p:
		"me": hands.fill_me(box)
		"missions": hands.fill_missions(box, func(id: String) -> void:
			var jobs = get_tree().current_scene.get("features").get("Jobs")
			jobs.track(id)
			show_page.call_deferred("missions"))
		"map": hands.fill_map(box)
		"log": hands.fill_log(box)
		"record": hands.fill_record(box)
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
	b.text = "> " + tr(t)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(640, 64)
	b.add_theme_font_size_override("font_size", 36)
	b.pressed.connect(what, CONNECT_DEFERRED)
	box.add_child(b)
	return b

# ------------------------------------------------------------ shared pages
## Three parts, the choices on the left, the switches and sliders on the right.
func _settings(box: Control, paper: bool) -> void:
	var parts := HBoxContainer.new()
	parts.add_theme_constant_override("separation", 14)
	box.add_child(parts)
	for e in [["game", "Game"], ["picture", "Picture"], ["sound", "Sound"]]:
		var b := Button.new()
		b.text = ("[%s]" if e[0] == _part else " %s ") % tr(e[1])
		b.add_theme_font_size_override("font_size", 28)
		if e[0] == _part:
			b.add_theme_color_override("font_color", PropUi.BRIGHT)
		b.pressed.connect(func() -> void:
			_part = e[0]
			show_page.call_deferred(page))
		parts.add_child(b)
	var cols := _cols(box, 2)
	var left: Control = cols[0]
	var right: Control = cols[1]
	match _part:
		"game":
			_choice(left, paper, "Language", Loc.NAMES.values(), Loc.NAMES.keys().find(Loc.lang), func(i: int) -> void: Settings.lang = Loc.NAMES.keys()[i])
			_choice(left, paper, "Difficulty", Settings.LEVELS, Settings.difficulty, func(i: int) -> void: Settings.difficulty = i)
			_choice(left, paper, "Crouching", ["Hold the key", "Press once"], 1 if Settings.crouch_toggle else 0, func(i: int) -> void: Settings.crouch_toggle = i == 1)
			_choice(left, paper, "Opening film", ["Off", "On"], 1 if Settings.intro else 0, func(i: int) -> void: Settings.intro = i == 1)
			_slider(right, paper, "Mouse speed", Settings.mouse, 0.3, 2.5, func(v: float) -> void: Settings.mouse = v, "%.1f")
			_slider(right, paper, "Field of view", Settings.fov, 60.0, 100.0, func(v: float) -> void: Settings.fov = roundf(v), "%.0f°")
			_switches(right, ["invert", "head_bob"])
		"picture":
			_choice(left, paper, "Graphics", Settings.PRESETS, Settings.graphics, func(i: int) -> void: Settings.graphics = i)
			_choice(left, paper, "Screen", ["Window", "Full screen"], 1 if Settings.fullscreen else 0, func(i: int) -> void: Settings.fullscreen = i == 1)
			_choice(left, paper, "Frame limit", Settings.CAPS, Settings.cap, func(i: int) -> void: Settings.cap = i)
			_switches(right, ["vignette", "distortion", "motion", "fps"])
		"sound":
			for e in [["Volume", "volume"], ["Music", "music"], ["Speech", "speech"]]:
				_slider(left, paper, e[0], Settings.get(e[1]), 0.0, 1.0, func(v: float) -> void: Settings.set(e[1], v), "%d %%", 100.0)
			_choice(right, paper, "Subtitles", ["Small", "Normal", "Large"], Settings.subs, func(i: int) -> void: Settings.subs = i)
			_choice(right, paper, "Improvised lines", ["Text only", "Voiced"], 1 if Settings.voices else 0, func(i: int) -> void: Settings.voices = i == 1)

const SWITCH := {"vignette": "Vignette", "distortion": "Distortion", "motion": "Motion", "head_bob": "Head bob", "fps": "FPS counter", "invert": "Invert the mouse"}
func _switches(box: Control, names: Array) -> void:
	for key in names:
		var b := Button.new()
		var on: bool = Settings.get(key)
		b.text = ("[x] " if on else "[ ] ") + tr(SWITCH[key])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 27)
		if on:
			b.add_theme_color_override("font_color", PropUi.BRIGHT)
		b.pressed.connect(func() -> void:
			Settings.set(key, not on)
			Settings.apply_and_save()
			show_page.call_deferred(page))
		box.add_child(b)

func _name(box: Control, paper: bool, t: String) -> void:
	box.add_child(PropUi.label(tr(t), "type" if paper else "mono", 27 if paper else 26, Color(PropUi.INK, 0.7) if paper else Color(PropUi.GLOW, 0.7)))

func _choice(box: Control, paper: bool, name: String, options: Array, now: int, set_it: Callable) -> void:
	_name(box, paper, name)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	box.add_child(h)
	for i in options.size():
		var t: String = options[i] if name == "Language" else tr(str(options[i]))
		var b: Button = PropUi.InkButton.new(t, 46) if paper else Button.new()
		b.text = t if paper else ("[%s]" % t if i == now else " %s " % t)
		if i == now:
			b.add_theme_color_override("font_color", PropUi.RED if paper else PropUi.BRIGHT)
			if paper:
				var ring := Ring.new()
				ring.set_anchors_preset(Control.PRESET_FULL_RECT)
				b.add_child(ring)
		b.pressed.connect(func() -> void:
			set_it.call(i)
			Settings.apply_and_save()
			show_page.call_deferred(page))
		h.add_child(b)

func _slider(box: Control, paper: bool, name: String, now: float, lo: float, hi: float, set_it: Callable, shown := "", times := 1.0) -> void:
	_name(box, paper, name)
	var head: Label = box.get_child(box.get_child_count() - 1)
	var say := func(v: float) -> void:
		if shown != "":
			head.text = tr(name) + "   " + shown % (v * times)
	say.call(now)
	var s := Ruler.new()
	s.paper = paper
	s.value = inverse_lerp(lo, hi, now)
	s.custom_minimum_size = Vector2(560 if paper else 0.0, 52)     # on the PDA as wide as the column
	s.changed.connect(func(v: float) -> void:
		set_it.call(lerpf(lo, hi, v))
		say.call(lerpf(lo, hi, v))
		Settings.touch())
	box.add_child(s)

## Every key: click one of yours and press another.
const CONTROLS := [["fwd", "Forward"], ["back", "Back"], ["left", "Left"], ["right", "Right"], ["sprint", "Sprint"], ["crouch", "Crouch, sneak"], ["jump", "Jump, climb"],
	["interact", "Talk, search, trade, cut up"], ["", "Left mouse", "Shoot"], ["", "Right mouse", "Aim (hold)"], ["reload", "Reload"], ["", "1, 2, 3, 4", "Guns and the knife"],
	["weapon_other", "The next gun (or the wheel)"], ["medkit", "Heal: medkit or food"], ["antirad", "Anti-rad or vodka"], ["bolt", "Throw a bolt"], ["flashlight", "Flashlight"], ["bag", "Backpack"],
	["pda", "PDA"], ["map", "Map"], ["fast", "Pass the time (hold)"], ["tts", "Voices on or off"], ["", "F8", "Report a problem"], ["", "Esc", "Pause"]]

func _controls(box: Control, _paper: bool) -> void:
	var cols := _cols(box, 2)
	for c in cols:
		c.add_theme_constant_override("separation", 1)
	for i in CONTROLS.size():
		var r: Array = CONTROLS[i]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		if r[0] == "":
			var k := PropUi.label(tr(r[1]), "mono", 23, Color(PropUi.BRIGHT, 0.6))
			k.custom_minimum_size = Vector2(176, 32)
			k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(k)
		else:
			var b := Button.new()
			b.text = "[%s]" % ("..." if _grab == r[0] else Game.key_name(r[0]))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(176, 32)
			b.add_theme_font_size_override("font_size", 23)
			for st in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			b.add_theme_color_override("font_color", PropUi.RED.lightened(0.4) if _grab == r[0] else PropUi.BRIGHT)
			b.pressed.connect(func() -> void:
				_grab = r[0]
				show_page.call_deferred("controls"))
			h.add_child(b)
		var what := PropUi.label(tr(r[r.size() - 1]), "mono", 23, PropUi.GLOW)
		what.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(what)
		(cols[0] if i < 12 else cols[1]).add_child(h)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 30)
	box.add_child(foot)
	foot.add_child(PropUi.label(tr("Press the new key, or Esc to leave it") if _grab != "" else tr("Click a key to change it"), "mono", 22, Color(PropUi.GLOW, 0.65)))
	if not Settings.keys.is_empty():
		var again := Button.new()
		again.text = "> " + tr("All keys as they were")
		again.add_theme_font_size_override("font_size", 22)
		again.pressed.connect(func() -> void:
			Settings.keys = {}
			Settings.apply_keys()
			Settings.apply_and_save()
			show_page.call_deferred("controls"))
		foot.add_child(again)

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
		var c := PropUi.INK if paper else PropUi.GLOW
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
			draw_rect(Rect2(m - Vector2(6, 18), Vector2(12, 30)), PropUi.BRIGHT)
