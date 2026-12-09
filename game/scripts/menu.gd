extends CanvasLayer
## Main menu, pause menu, settings and the loading screen. Saves live in user://.

signal play(continued: bool)
signal resumed
signal to_main_menu
signal quit_game

var SAVE := "user://save.json"      # tests use another file
const LAMP := Color(1, 0.82, 0.48)
const INK := Color(0.93, 0.94, 0.93)

var page := ""            # "", "loading", "main", "pause", "settings", "controls", "confirm"
var _back_to := "main"
var _root: Control
var _shade: ColorRect
var _box: VBoxContainer
var _title: VBoxContainer
var _note: Label

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var th := Theme.new()
	th.default_font_size = 22
	_root.theme = th
	add_child(_root)
	# dark on the left, where the words are; the world shows on the right
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float dark = 0.0;
void fragment() {
	float left = smoothstep(0.75, 0.0, UV.x);
	float edge = smoothstep(0.35, 0.85, distance(UV, vec2(0.5)));
	COLOR = vec4(0.015, 0.02, 0.02, clamp(left * 0.86 + edge * 0.35 + dark, 0.0, 1.0));
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_shade.material = m
	_root.add_child(_shade)

	_title = VBoxContainer.new()
	_title.add_theme_constant_override("separation", -4)
	_title.position = Vector2(90, 110)
	_root.add_child(_title)
	var t := _text("ZONE OUTPOST", 76, INK)
	t.add_theme_constant_override("outline_size", 4)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	_title.add_child(t)
	_title.add_child(_text("Pripyat outskirts, thirty years after", 20, Color(INK, 0.6)))

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	_box.anchor_top = 0.5
	_box.anchor_bottom = 0.5
	_box.position = Vector2(90, 0)
	_box.offset_top = -110
	_root.add_child(_box)

	_note = _text("", 16, Color(INK, 0.5))
	_note.anchor_top = 1.0
	_note.anchor_bottom = 1.0
	_note.offset_left = 92
	_note.offset_top = -60
	_root.add_child(_note)
	show_page("loading")

func is_open() -> bool:
	return page != ""

func has_save() -> bool:
	return FileAccess.file_exists(SAVE)

func set_note(s: String) -> void:
	_note.text = s

func _text(s: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(s: String, what: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(380, 52)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", Color(INK, 0.85))
	for k in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, LAMP)
	var none := StyleBoxEmpty.new()
	none.content_margin_left = 2
	var on := StyleBoxFlat.new()
	on.bg_color = Color(1, 0.82, 0.48, 0.07)
	on.border_color = LAMP
	on.border_width_left = 3
	on.content_margin_left = 16
	b.add_theme_stylebox_override("normal", none)
	b.add_theme_stylebox_override("hover", on)
	b.add_theme_stylebox_override("focus", on)
	b.add_theme_stylebox_override("pressed", on)
	b.pressed.connect(what)
	_box.add_child(b)
	return b

func show_page(p: String) -> void:
	page = p
	_root.visible = p != ""
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_title.visible = p in ["main", "loading"]
	(_shade.material as ShaderMaterial).set_shader_parameter("dark", {"loading": 1.0, "main": 0.0}.get(p, 0.45))
	match p:
		"loading":
			_box.add_child(_text("Entering the Zone…", 26, Color(INK, 0.8)))
		"main":
			if has_save():
				_button("Continue", func() -> void: play.emit(true))
				_button("New game", func() -> void: show_page("confirm"))
			else:
				_button("Play", func() -> void: play.emit(false))
			_button("Settings", _sub.bind("settings", "main"))
			_button("Controls", _sub.bind("controls", "main"))
			_button("Quit", func() -> void: quit_game.emit())
		"confirm":
			_heading("Start over?")
			_box.add_child(_text("Your saved game will be replaced.", 20, Color(INK, 0.7)))
			_button("Start a new game", func() -> void: play.emit(false))
			_button("Back", func() -> void: show_page("main"))
		"pause":
			_heading("Paused")
			_button("Resume", func() -> void: resumed.emit())
			_button("Settings", _sub.bind("settings", "pause"))
			_button("Controls", _sub.bind("controls", "pause"))
			_button("Save and exit to menu", func() -> void: to_main_menu.emit())
			_button("Save and quit", func() -> void: quit_game.emit())
		"settings":
			_heading("Settings")
			_choice("Graphics", Settings.PRESETS, Settings.graphics, func(i: int) -> void: Settings.graphics = i)
			_choice("Screen", ["Window", "Full screen"], 1 if Settings.fullscreen else 0, func(i: int) -> void: Settings.fullscreen = i == 1)
			_slider("Volume", Settings.volume, 0.0, 1.0, func(v: float) -> void: Settings.volume = v)
			_slider("Mouse speed", Settings.mouse, 0.3, 2.5, func(v: float) -> void: Settings.mouse = v)
			_choice("Improvised speech", ["Text only", "Voiced"], 1 if Settings.voices else 0, func(i: int) -> void: Settings.voices = i == 1)
			_button("Back", func() -> void: show_page(_back_to))
		"controls":
			_heading("Controls")
			for r in [["W A S D", "Move"], ["Shift", "Sprint"], ["Space", "Jump"], ["Left mouse", "Shoot"], ["R", "Reload"],
					["E", "Talk, search, trade"], ["F", "Flashlight"], ["H", "Use a medkit"], ["T (hold)", "Pass the time"], ["V", "Voices on or off"], ["Esc", "Pause"]]:
				var h := HBoxContainer.new()
				var k := _text(r[0], 20, LAMP)
				k.custom_minimum_size.x = 150
				h.add_child(k)
				h.add_child(_text(r[1], 20, INK))
				_box.add_child(h)
			_button("Back", func() -> void: show_page(_back_to))
	_box.reset_size()
	_box.offset_top = -minf(_box.get_combined_minimum_size().y * 0.5 - (70.0 if p == "main" else 0.0), 330.0)
	for c in _box.get_children():
		if c is Button:
			c.grab_focus.call_deferred()
			break

func _sub(p: String, from: String) -> void:
	_back_to = from
	show_page(p)

func _heading(s: String) -> void:
	_box.add_child(_text(s, 44, INK))

func _row(name: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := _text(name, 22, INK)
	l.custom_minimum_size = Vector2(190, 44)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	_box.add_child(h)
	return h

func _choice(name: String, options: Array, now: int, set_it: Callable) -> void:
	var h := _row(name)
	var group := ButtonGroup.new()
	for i in options.size():
		var b := Button.new()
		b.text = options[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == now
		b.custom_minimum_size = Vector2(110, 44)
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_color_override("font_pressed_color", LAMP)
		b.pressed.connect(func() -> void:
			set_it.call(i)
			Settings.apply_and_save())
		h.add_child(b)

func _slider(name: String, now: float, lo: float, hi: float, set_it: Callable) -> void:
	var h := _row(name)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = now
	s.custom_minimum_size = Vector2(330, 44)
	s.value_changed.connect(func(v: float) -> void:
		set_it.call(v)
		Settings.apply_and_save())
	h.add_child(s)

func _unhandled_input(e: InputEvent) -> void:
	if not is_open() or not e.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	match page:
		"pause": resumed.emit()
		"settings", "controls": show_page(_back_to)
		"confirm": show_page("main")
