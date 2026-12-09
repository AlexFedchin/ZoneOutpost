extends CanvasLayer
## Minimal HUD: a clock, small vitals line, prompts, subtitles, dialogue and trade.

signal option_chosen(index: int)
signal dialog_closed
signal trade_pressed(id: String)
signal trade_toggled(open: bool)

var clock: Label
var day_lbl: Label
var vitals: Label
var prompt: Label
var cross: ColorRect
var notes: VBoxContainer
var subs: VBoxContainer
var vignette: ColorRect
var tint: ColorRect
var warn: Label
var center: Label
var help: PanelContainer

var dialog: PanelContainer
var d_name: Label
var d_log: RichTextLabel
var d_opts: VBoxContainer
var trade: PanelContainer
var trade_list: VBoxContainer
var trade_money: Label

func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var th := Theme.new()
	th.default_font_size = 18
	root.theme = th

	vignette = _rect(root, Color(0.6, 0, 0, 0))
	tint = _rect(root, Color(0.5, 0.05, 0.02, 0))

	clock = _label(root, "08:00", 44, HORIZONTAL_ALIGNMENT_CENTER)
	_place(clock, 0.5, 0.0, -100, 14, 200, 54)
	clock.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	clock.add_theme_constant_override("outline_size", 6)
	day_lbl = _label(root, "DAY 1", 14, HORIZONTAL_ALIGNMENT_CENTER)
	_place(day_lbl, 0.5, 0.0, -100, 66, 200, 20)
	day_lbl.modulate = Color(1, 1, 1, 0.7)

	vitals = _label(root, "", 17)
	_place(vitals, 0.0, 1.0, 24, -46, 1100, 30)
	vitals.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	vitals.add_theme_constant_override("outline_size", 5)

	cross = ColorRect.new()
	cross.color = Color(1, 1, 1, 0.75)
	cross.size = Vector2(4, 4)
	_place(cross, 0.5, 0.5, -2, -2, 4, 4)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross)

	prompt = _label(root, "", 18, HORIZONTAL_ALIGNMENT_CENTER)
	_place(prompt, 0.5, 0.5, -300, 30, 600, 30)
	prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	prompt.add_theme_constant_override("outline_size", 6)

	warn = _label(root, "", 22, HORIZONTAL_ALIGNMENT_CENTER)
	_place(warn, 0.5, 0.0, -400, 100, 800, 34)
	warn.add_theme_color_override("font_color", Color(1, 0.55, 0.4))
	warn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	warn.add_theme_constant_override("outline_size", 7)

	center = _label(root, "", 34, HORIZONTAL_ALIGNMENT_CENTER)
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	center.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	center.add_theme_constant_override("outline_size", 8)

	notes = VBoxContainer.new()
	notes.position = Vector2(24, 24)
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(notes)

	subs = VBoxContainer.new()
	_place(subs, 0.5, 1.0, -520, -330, 1040, 250)
	subs.alignment = BoxContainer.ALIGNMENT_END
	subs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(subs)

	_build_dialog(root)
	_build_trade(root)
	_build_help(root)

	Game.notify.connect(note)
	Game.say.connect(subtitle)

## Anchor a control to a point of the screen (ax, ay in 0..1) with a pixel rect.
func _place(c: Control, ax: float, ay: float, x: float, y: float, w: float, hgt: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = x
	c.offset_top = y
	c.offset_right = x + w
	c.offset_bottom = y + hgt

func _rect(root: Control, c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	return r

func _label(parent: Control, t: String, size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _panel_style(alpha := 0.82) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.065, 0.07, alpha)
	s.border_color = Color(1, 1, 1, 0.08)
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	return s

# ------------------------------------------------------------------ live HUD
func update(p, world_info: Dictionary) -> void:
	clock.text = Game.clock_text()
	day_lbl.text = "DAY %d" % Game.day
	var hp_txt := "HP %d" % int(p.health)
	var mag_txt := "%d / %d" % [p.mag, Game.ammo]
	if p.reloading > 0.0:
		mag_txt = "reloading…"
	vitals.text = "%s     AK  %s     MEDKITS %d     RUB %d" % [hp_txt, mag_txt, Game.medkits, Game.money]
	vitals.modulate = Color(1, 0.55, 0.5) if p.health < 35 else Color(1, 1, 1, 0.92)
	var low := clampf((40.0 - p.health) / 40.0, 0.0, 1.0)
	vignette.color.a = maxf(p.hurt_flash * 0.9, low * 0.25)
	tint.color.a = world_info.get("tint", 0.0)
	warn.text = world_info.get("warn", "")
	var f = world_info.get("focus")
	prompt.text = ("[E]  " + f.prompt()) if f and f.prompt() != "" else ""
	for c in notes.get_children():
		var age: float = c.get_meta("age") + get_process_delta_time()
		c.set_meta("age", age)
		c.modulate.a = clampf(5.0 - age, 0.0, 1.0)
		if age > 5.0:
			c.queue_free()
	for c in subs.get_children():
		var age: float = c.get_meta("age") + get_process_delta_time()
		c.set_meta("age", age)
		var life: float = c.get_meta("life")
		c.modulate.a = clampf(life - age, 0.0, 1.0)
		if age > life:
			c.queue_free()

func note(t: String) -> void:
	var l := _label(notes, t, 16)
	l.set_meta("age", 0.0)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	if notes.get_child_count() > 6:
		notes.get_child(0).queue_free()

func subtitle(who: String, t: String, radio: bool) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(1040, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := "#9fd0ff" if radio else "#ffd27a"
	var tag := " [color=#888](radio)[/color]" if radio else ""
	l.text = "[center][outline_size=6][outline_color=#000000cc][color=%s]%s%s:[/color] %s[/outline_color][/outline_size][/center]" % [col, who, tag, t]
	l.add_theme_font_size_override("normal_font_size", 20)
	l.set_meta("age", 0.0)
	l.set_meta("life", clampf(3.0 + t.length() * 0.06, 4.0, 10.0))
	subs.add_child(l)
	while subs.get_child_count() > 3:
		subs.get_child(0).free()

func big(t: String) -> void:
	center.text = t

# ------------------------------------------------------------------ dialogue
func _build_dialog(root: Control) -> void:
	dialog = PanelContainer.new()
	dialog.add_theme_stylebox_override("panel", _panel_style())
	_place(dialog, 0.5, 1.0, -420, -520, 840, 490)
	dialog.visible = false
	root.add_child(dialog)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	dialog.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	d_name = _label(top, "", 22)
	d_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_name.add_theme_color_override("font_color", Color(1, 0.82, 0.48))
	var hint := _label(top, "click or press 1–9  ·  Esc to leave", 13)
	hint.modulate = Color(1, 1, 1, 0.45)
	d_log = RichTextLabel.new()
	d_log.bbcode_enabled = true
	d_log.scroll_following = true
	d_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_log.custom_minimum_size = Vector2(780, 150)
	d_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_log.add_theme_font_size_override("normal_font_size", 18)
	v.add_child(d_log)
	var sep := HSeparator.new()
	sep.modulate = Color(1, 1, 1, 0.15)
	v.add_child(sep)
	d_opts = VBoxContainer.new()
	d_opts.add_theme_constant_override("separation", 2)
	v.add_child(d_opts)

func open_dialog(who: String) -> void:
	d_name.text = who
	d_log.clear()
	dialog.visible = true

func add_line(who: String, t: String, mine := false) -> void:
	var col := "#a9c7a0" if mine else "#ffd27a"
	d_log.append_text("[color=%s]%s:[/color] %s
" % [col, who, t])

## Show the player's reply options. `items`: [{"text", "dim"}]
func set_options(items: Array) -> void:
	for c in d_opts.get_children():
		c.queue_free()
	for i in items.size():
		var b := Button.new()
		b.text = "%d.  %s" % [i + 1, items[i]["text"]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", Color(1, 1, 1, 0.5) if items[i].get("dim", false) else Color(0.92, 0.95, 1.0))
		b.add_theme_color_override("font_hover_color", Color(1, 0.82, 0.48))
		b.pressed.connect(option_chosen.emit.bind(i))
		d_opts.add_child(b)

func close_dialog() -> void:
	if not dialog_open():
		return
	dialog.visible = false
	trade.visible = false
	dialog_closed.emit()

func dialog_open() -> bool:
	return dialog.visible or trade.visible

# ------------------------------------------------------------------ trade
func _build_trade(root: Control) -> void:
	trade = PanelContainer.new()
	trade.add_theme_stylebox_override("panel", _panel_style(0.92))
	_place(trade, 0.5, 0.5, -300, -330, 600, 300)
	trade.visible = false
	root.add_child(trade)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	trade.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var t := _label(top, "Kuzmich's goods", 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trade_money = _label(top, "", 18)
	trade_list = VBoxContainer.new()
	trade_list.add_theme_constant_override("separation", 6)
	v.add_child(trade_list)
	var back := Button.new()
	back.text = "Done"
	back.pressed.connect(func() -> void: show_trade(false))
	v.add_child(back)

func show_trade(on: bool) -> void:
	trade.visible = on
	dialog.visible = not on
	trade_toggled.emit(on)

func fill_trade(rows: Array) -> void:
	trade_money.text = "%d RUB" % Game.money
	for c in trade_list.get_children():
		c.queue_free()
	for r in rows:
		var b := Button.new()
		b.text = r["text"]
		b.disabled = r.get("disabled", false)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id: String = r["id"]
		b.pressed.connect(func() -> void: trade_pressed.emit(id))
		trade_list.add_child(b)

# ------------------------------------------------------------------ help
func _build_help(root: Control) -> void:
	help = PanelContainer.new()
	help.add_theme_stylebox_override("panel", _panel_style(0.85))
	_place(help, 0.5, 0.5, -330, -260, 660, 520)
	root.add_child(help)
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.custom_minimum_size = Vector2(620, 0)
	l.add_theme_font_size_override("normal_font_size", 17)
	l.text = """[font_size=28][b]ZONE OUTPOST[/b][/font_size]  [color=#888]proof of concept[/color]

You've joined a stalker outpost in the old city square.
[color=#ffd27a]Day:[/color] talk to the stalkers, loot the buildings around, trade with Kuzmich.
[color=#ffd27a]Night (21:00–05:30):[/color] mutants attack. Defend the outpost. Kills pay rubles.
[color=#ffd27a]Emission:[/color] when the siren howls, get inside any building.

[color=#9fd0ff]WASD[/color] move   [color=#9fd0ff]Shift[/color] sprint   [color=#9fd0ff]Space[/color] jump
[color=#9fd0ff]LMB[/color] shoot   [color=#9fd0ff]R[/color] reload   [color=#9fd0ff]F[/color] flashlight   [color=#9fd0ff]H[/color] medkit
[color=#9fd0ff]E[/color] talk / search / trade   [color=#9fd0ff]V[/color] voices on/off
[color=#9fd0ff]T[/color] (hold) fast-forward time   [color=#9fd0ff]F1[/color] this help   [color=#9fd0ff]Esc[/color] free mouse

[color=#888]%s[/color]

[center][b]Click to start[/b][/center]"""
	help.add_child(l)
	help.set_meta("label", l)
	help.set_meta("tpl", l.text)
	set_help_status("")

func set_help_status(s: String) -> void:
	var l: RichTextLabel = help.get_meta("label")
	l.text = str(help.get_meta("tpl")).replace("%s", s)
