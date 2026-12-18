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
	return FileAccess.file_exists(SAVE)

func progress(part: float, text: String) -> void:
	_load.progress(part, text)

func show_page(p: String) -> void:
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
const TABS := [["me", "ITEMS"], ["missions", "MISSIONS"], ["map", "MAP"], ["log", "LOG"], ["system", "SYSTEM"]]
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
## On the clipboard one column; on the PDA the choices on the left, the effects and sliders on the right.
func _settings(box: Control, paper: bool) -> void:
	var right := box
	if not paper:
		var cols := _cols(box, 2)
		box = cols[0]
		right = cols[1]
	_choice(box, paper, "Language", Loc.NAMES.values(), Loc.NAMES.keys().find(Loc.lang), func(i: int) -> void: Settings.lang = Loc.NAMES.keys()[i])
	_choice(box, paper, "Graphics", Settings.PRESETS, Settings.graphics, func(i: int) -> void: Settings.graphics = i)
	_choice(box, paper, "Screen", ["Window", "Full screen"], 1 if Settings.fullscreen else 0, func(i: int) -> void: Settings.fullscreen = i == 1)
	_choice(box, paper, "Improvised lines", ["Text only", "Voiced"], 1 if Settings.voices else 0, func(i: int) -> void: Settings.voices = i == 1)
	_choice(box, paper, "Opening film", ["Off", "On"], 1 if Settings.intro else 0, func(i: int) -> void: Settings.intro = i == 1)
	var effects := HFlowContainer.new()     # wraps when the words are long (Russian)
	right.add_child(effects)
	for key in ["vignette", "distortion", "motion", "head_bob", "fps"]:
		var toggle := CheckButton.new()
		toggle.text = tr({"head_bob": "Head bob", "fps": "FPS counter"}.get(key, key.capitalize()))
		toggle.add_theme_font_override("font", PropUi.font("stencil" if paper else "sign"))
		toggle.add_theme_font_size_override("font_size", 19)
		toggle.button_pressed = Settings.get(key)
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.toggled.connect(func(on: bool) -> void:
			Settings.set(key, on)
			Settings.apply_and_save())
		effects.add_child(toggle)
	_slider(right, paper, "Volume", Settings.volume, 0.0, 1.0, func(v: float) -> void: Settings.volume = v)
	_slider(right, paper, "Music", Settings.music, 0.0, 1.0, func(v: float) -> void: Settings.music = v)
	_slider(right, paper, "Mouse speed", Settings.mouse, 0.3, 2.5, func(v: float) -> void: Settings.mouse = v)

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

func _slider(box: Control, paper: bool, name: String, now: float, lo: float, hi: float, set_it: Callable) -> void:
	_name(box, paper, name)
	var s := Ruler.new()
	s.paper = paper
	s.value = inverse_lerp(lo, hi, now)
	s.custom_minimum_size = Vector2(560 if paper else 0.0, 52)     # on the PDA as wide as the column
	s.changed.connect(func(v: float) -> void:
		set_it.call(lerpf(lo, hi, v))
		Settings.apply_and_save())
	box.add_child(s)

## On the clipboard one column; on the PDA two.
func _controls(box: Control, paper: bool) -> void:
	var cols := [box] if paper else _cols(box, 2)
	if not paper:
		for c in cols:
			c.add_theme_constant_override("separation", 2)      # 20 rows above the PDA's bottom edge
	var rows :=  [["W A S D", "Move"], ["Shift", "Sprint"], ["Space", "Jump"], ["Left mouse", "Shoot"], ["Right mouse", "Aim (hold)"], ["R", "Reload"], ["1, 2, 3, 4", "Main gun, second gun, pistol, knife"], ["Q, wheel", "The next gun"],
			["E", "Talk, search, trade, cut up"], ["F", "Flashlight"], ["H", "Heal: medkit or food (pick in the backpack)"], ["I", "Backpack: choose your guns"], ["Tab", "PDA: map, log"], ["M", "Map"], ["G", "Throw a bolt"], ["X", "Anti-rad or vodka (pick in the backpack)"],["T (hold)", "Pass the time"], ["V", "Voices on or off"], ["F8", "Report a problem"], ["Esc", "Pause"]]
	for i in rows.size():
		var r: Array = rows[i]
		var col: Control = cols[i * cols.size() / rows.size()]
		var h := HBoxContainer.new()
		var k := PropUi.label(tr(r[0]), "type" if paper else "mono", 25, PropUi.RED if paper else PropUi.BRIGHT)
		k.custom_minimum_size = Vector2(190, 41) if paper else Vector2(170, 32)
		k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if not paper:
			k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN     # beside a wrapped line, at its top
		h.add_child(k)
		h.add_child(PropUi.label(tr(r[1]), "hand" if paper else "mono", 34 if paper else 25, PropUi.INK if paper else PropUi.GLOW, 0.0 if paper else col.custom_minimum_size.x - 180))
		col.add_child(h)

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
