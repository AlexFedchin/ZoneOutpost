extends CanvasLayer
## What is drawn straight onto the screen: the map and the time, the gun and its
## rounds, label tapes for names and prompts, subtitles and short messages. How hurt
## you are shows as blood (gore.gd) and in how you see (lens.gdshader). Conversations
## are on the clipboard, see hands.gd.

signal option_chosen(index: int)
signal dialog_closed
signal trade_toggled(open: bool)

var hands: Hands
var cross: Panel
var radar: Radar
var minimap: Minimap
var gunmark: GunMark
var gore: Gore
var prompt: Tape
var name_tape: Tape
var role_tape: Tape
var notes: VBoxContainer
var subs: VBoxContainer
var vignette: ColorRect
var tint: ColorRect
var warn: Label
var center: Label
var _who: Node3D
var _seen := 0.0
var _talk := ""              # who you are talking to
var _trading := false
var _log: RichTextLabel
var _opts: VBoxContainer
var bag: Bag                 # the backpack, and the trade
var _money: Label
var dose: Label              # the radiation dose
var det: Label               # what the detector shows

## Embossed plastic tape, the kind they labelled everything with.
class Tape extends PanelContainer:
	var lab := Label.new()
	func _init(size := 22, c := Color(0.075, 0.075, 0.085, 0.96), rot := 0.0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.border_color = Color(1, 1, 1, 0.13)
		s.border_width_top = 1
		s.shadow_color = Color(0, 0, 0, 0.5)
		s.shadow_size = 5
		s.shadow_offset = Vector2(2, 3)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 4
		s.content_margin_bottom = 3
		s.set_corner_radius_all(2)
		add_theme_stylebox_override("panel", s)
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/RobotoCondensed.ttf")
		f.variation_opentype = {"wght": 650}
		f.spacing_glyph = 3
		lab.add_theme_font_override("font", f)
		lab.add_theme_font_size_override("font_size", size)
		lab.add_theme_color_override("font_color", Color(0.94, 0.93, 0.88))
		lab.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		lab.add_theme_constant_override("shadow_offset_x", 1)
		lab.add_theme_constant_override("shadow_offset_y", 2)
		add_child(lab)
		rotation = rot
	func say(t: String) -> void:
		if lab.text != t:
			lab.text = t
			reset_size()

func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = PropUi.font("type")
	th.default_font_size = 20
	root.theme = th
	add_child(root)

	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = Shader.new()
	vm.shader.code = """shader_type canvas_item;
uniform float hurt = 0.0;
void fragment() {
	float d = distance(UV, vec2(0.5)) * 1.35;
	COLOR = vec4(0.42, 0.0, 0.0, hurt * smoothstep(0.30, 0.95, d));
}"""
	vignette.material = vm
	root.add_child(vignette)
	gore = Gore.new()
	root.add_child(gore)
	tint = ColorRect.new()
	tint.color = Color(0.5, 0.05, 0.02, 0)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tint)

	cross = Panel.new()
	var dot := StyleBoxFlat.new()
	dot.bg_color = Color(1, 1, 1, 0.6)
	dot.set_corner_radius_all(3)
	cross.add_theme_stylebox_override("panel", dot)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(cross, 0.5, 0.5, -2, -2, 4, 4)
	root.add_child(cross)

	radar = Radar.new()
	radar.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(radar)
	minimap = Minimap.new()
	minimap.position = Vector2(18, 18)
	root.add_child(minimap)
	gunmark = GunMark.new()
	root.add_child(gunmark)

	prompt = Tape.new(19)
	root.add_child(prompt)
	name_tape = Tape.new(25, Color(0.36, 0.06, 0.05, 0.96), -0.035)
	root.add_child(name_tape)
	role_tape = Tape.new(16, Color(0.075, 0.075, 0.085, 0.96), 0.02)
	root.add_child(role_tape)

	warn = _label(root, "", 25, HORIZONTAL_ALIGNMENT_CENTER)
	_place(warn, 0.5, 0.0, -500, 104, 1000, 40)
	warn.add_theme_color_override("font_color", GunMark.TONE)
	_outline(warn, 8)

	center = _label(root, "", 44, HORIZONTAL_ALIGNMENT_CENTER)
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_outline(center, 10)

	dose = _readout(root, -150)
	det = _readout(root, -116)

	notes = VBoxContainer.new()
	notes.position = Vector2(28, 296)
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notes.add_theme_constant_override("separation", 7)
	root.add_child(notes)

	subs = VBoxContainer.new()
	_place(subs, 0.5, 1.0, -460, -280, 920, 240)
	subs.alignment = BoxContainer.ALIGNMENT_END
	subs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(subs)

	bag = Bag.new()
	add_child(bag)
	bag.closed.connect(func() -> void:
		if _trading:
			show_trade(false))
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

func _label(parent: Control, t: String, size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

## A small amber reading in the bottom left corner.
func _readout(root: Control, y: float) -> Label:
	var l := _label(root, "", 30)
	_place(l, 0.0, 1.0, 28, y, 420, 30)
	l.add_theme_font_override("font", PropUi.font("mono"))
	l.add_theme_color_override("font_color", GunMark.TONE)
	_outline(l, 8)
	l.visible = false
	return l

## What the detector shows ("" for nothing).
func detector(t: String) -> void:
	det.text = t
	det.visible = t != ""

func _outline(l: Control, w: int) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", w)

# ------------------------------------------------------------------ live HUD
func update(p, info: Dictionary) -> void:
	var delta := get_process_delta_time()
	gore.follow(p, delta)
	gore.visible = not p.dead
	(vignette.material as ShaderMaterial).set_shader_parameter("hurt", maxf(p.hurt_flash * 2.0, p.hurting() * 0.4))
	tint.color.a = info.get("tint", 0.0)
	warn.text = info.get("warn", "") if not p.frozen else ""
	warn.modulate.a = 1.0 if int(Time.get_ticks_msec() / 350.0) % 2 == 0 else 0.35
	if hands:
		minimap.map = hands.amber
	cross.visible = false        # the crosshair is drawn in radar.gd
	var rr: float = p.rad_rate
	dose.visible = Game.rad > 0.05 or rr > 0.0
	if dose.visible:
		dose.text = "RAD  %d%s" % [int(Game.rad), ("   +%.1f/s" % rr) if rr > 0.0 else ""]
		dose.add_theme_color_override("font_color", GunMark.HOT if Game.rad > 50.0 else GunMark.TONE)
	# a name appears only for the person you look at, close up
	var n = info.get("who")
	if n and not p.frozen:
		_who = n
		_seen = minf(1.0, _seen + delta * 5.0)
	else:
		_seen = maxf(0.0, _seen - delta * 4.0)
	name_tape.visible = _seen > 0.01 and is_instance_valid(_who)
	role_tape.visible = name_tape.visible
	var f = info.get("focus")
	if name_tape.visible:
		var cam: Camera3D = p.cam
		var at: Vector3 = _who.global_position + Vector3(0, 1.62, 0) + cam.global_transform.basis.x * 0.34
		if cam.is_position_behind(at):
			name_tape.visible = false
			role_tape.visible = false
		else:
			var q := cam.unproject_position(at)
			name_tape.say(str(_who.npc_name).to_upper())
			role_tape.say(str(_who.role).to_upper() + ("    [E]  TALK" if f == _who else ""))
			var k := smoothstep(0.0, 1.0, _seen)
			name_tape.position = q + Vector2(14.0 - (1.0 - k) * 22.0, -20)
			role_tape.position = name_tape.position + Vector2(16, name_tape.size.y + 1)
			name_tape.modulate.a = k
			role_tape.modulate.a = k
	var what: String = f.prompt() if f and not (f is CharacterBody3D) else ""
	prompt.visible = what != ""
	if what != "":
		prompt.say("[E]  " + what.to_upper())
		prompt.position = get_viewport().get_visible_rect().size * 0.5 + Vector2(-prompt.size.x * 0.5, 44)
	for c in notes.get_children():
		var age: float = c.get_meta("age") + delta
		c.set_meta("age", age)
		c.modulate.a = clampf(5.0 - age, 0.0, 1.0)
		if age > 5.0:
			c.queue_free()
	for c in subs.get_children():
		var age: float = c.get_meta("age") + delta
		c.set_meta("age", age)
		var life: float = c.get_meta("life")
		c.modulate.a = clampf(life - age, 0.0, 1.0)
		if age > life:
			c.queue_free()

func note(t: String) -> void:
	var l := Tape.new(17)
	l.say(t)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.set_meta("age", 0.0)
	notes.add_child(l)
	if notes.get_child_count() > 5:
		notes.get_child(0).queue_free()

func subtitle(who: String, t: String, radio: bool) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(920, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := "#9fc7dd" if radio else "#f0c67e"
	l.text = "[center][outline_size=8][outline_color=#000000dd][color=%s]%s%s:[/color] %s[/outline_color][/outline_size][/center]" % [col, who, " (radio)" if radio else "", t]
	l.add_theme_font_size_override("normal_font_size", 24)
	l.set_meta("age", 0.0)
	l.set_meta("life", clampf(3.0 + t.length() * 0.06, 4.0, 10.0))
	subs.add_child(l)
	while subs.get_child_count() > 3:
		subs.get_child(0).free()

func big(t: String) -> void:
	center.text = t

# ------------------------------------------------------------------ the clipboard: talking
func _head(t: String, right := "") -> void:
	var h := PropUi.label(t.to_upper(), "stencil", 50 if t.length() < 14 else 40, Color(PropUi.INK, 0.92))
	h.position = Vector2(60, 112)
	hands.board.root.add_child(h)
	_money = PropUi.label(right, "hand", 46, PropUi.RED)
	_money.position = Vector2(60, 204)
	hands.board.root.add_child(_money)

func open_dialog(who: String) -> void:
	_talk = who
	hands.raise("board")
	_dialog_page()
	_log.clear()

func _dialog_page() -> void:
	hands.board.clear()
	_head(_talk)
	if _log == null or not is_instance_valid(_log) or _log.is_queued_for_deletion():
		_log = RichTextLabel.new()
		_log.bbcode_enabled = true
		_log.scroll_following = true
		_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_log.add_theme_font_override("normal_font", PropUi.font("type"))
		_log.add_theme_font_size_override("normal_font_size", 27)
		_log.add_theme_color_override("default_color", PropUi.INK)
		_log.add_theme_constant_override("line_separation", 3)
		_log.position = Vector2(62, 214)
		_log.size = Vector2(586, 332)
	hands.board.root.add_child(_log)
	_opts = VBoxContainer.new()
	_opts.position = Vector2(54, 562)
	_opts.size = Vector2(600, 340)
	_opts.add_theme_constant_override("separation", -7)
	hands.board.root.add_child(_opts)
	var hint := PropUi.label("click or press 1-9. Esc to leave.", "type", 19, Color(PropUi.INK, 0.5))
	hint.position = Vector2(62, 918)
	hands.board.root.add_child(hint)

func add_line(who: String, t: String, mine := false) -> void:
	if _log == null or not is_instance_valid(_log):
		return
	Sfx.ui("pencil", -20.0)
	_log.append_text("[color=%s]%s[/color] %s\n" % ["#3a4f35" if mine else "#8c1f15", "-" if mine else who.split(" ")[-1].replace("'", "") + ":", t])

## Show the player's reply options. `items`: [{"text", "dim"}]
func set_options(items: Array) -> void:
	if _opts == null or not is_instance_valid(_opts):
		return
	for c in _opts.get_children():
		_opts.remove_child(c)
		c.queue_free()
	for i in items.size():
		var b := PropUi.InkButton.new("%d.  %s" % [i + 1, items[i]["text"]], 41)
		b.focus_mode = Control.FOCUS_NONE
		if items[i].get("dim", false):
			b.add_theme_color_override("font_color", Color(PropUi.INK, 0.45))
		b.pressed.connect(func() -> void: option_chosen.emit(i), CONNECT_DEFERRED)
		_opts.add_child(b)

func close_dialog() -> void:
	if not dialog_open():
		return
	if _trading:
		_trading = false
		bag.close()
	_talk = ""
	hands.raise("")
	dialog_closed.emit()

func dialog_open() -> bool:
	return _talk != ""

func trading() -> bool:
	return _trading

# ------------------------------------------------------------------ trading
func show_trade(on: bool) -> void:
	_trading = on
	if on:
		bag.open(true)
	trade_toggled.emit(on)
