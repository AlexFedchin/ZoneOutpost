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
var _opts: VBoxContainer
var bag: Bag                 # the backpack, and the trade
var _holo: Holo              # your answers in a conversation
var _holo_on := false
var _who_lab: Label
var _root: Control
var dose: Label              # the radiation dose
var det: Label               # what the detector shows
var mark: Mark               # a mission's rhombus by the name of the one you must talk to
var _fps: Label              # frames per second, top right (Settings.fps)

## The rhombus by a name: filled when a mission wants this person, hollow for the tracked task.
class Mark extends Control:
	var filled := true
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(22, 22)
	func _draw() -> void:
		Minimap.rhomb(self, size * 0.5, 9.0, GunMark.TONE, filled)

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
	## The HUD's amber instead: dark glass, a glowing bar at the left, amber letters.
	func amber(text_col: Color) -> Tape:
		var s := (get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
		s.bg_color = Color(0.035, 0.022, 0.006, 0.74)
		s.border_color = Color(Holo.TONE, 0.9)
		s.border_width_top = 0
		s.border_width_left = 3
		s.shadow_color = Color(Holo.TONE, 0.10)
		s.shadow_size = 6
		s.shadow_offset = Vector2.ZERO
		add_theme_stylebox_override("panel", s)
		lab.add_theme_color_override("font_color", text_col)
		lab.add_theme_color_override("font_shadow_color", Color(Holo.TONE, 0.35))
		lab.add_theme_constant_override("shadow_offset_x", 0)
		lab.add_theme_constant_override("shadow_offset_y", 0)
		lab.add_theme_constant_override("shadow_outline_size", 6)
		return self
	func say(t: String) -> void:
		if lab.text != t:
			lab.text = t
			reset_size()

func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = PropUi.font("type")
	th.default_font_size = 20
	root.theme = th
	add_child(root)
	_root = root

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

	prompt = Tape.new(19).amber(Holo.TONE)
	root.add_child(prompt)
	name_tape = Tape.new(25).amber(Holo.BRIGHT)
	root.add_child(name_tape)
	role_tape = Tape.new(16).amber(Holo.TONE)
	root.add_child(role_tape)
	mark = Mark.new()
	mark.visible = false
	root.add_child(mark)

	warn = _label(root, "", 25, HORIZONTAL_ALIGNMENT_CENTER)
	_place(warn, 0.5, 0.0, -500, 104, 1000, 40)
	warn.add_theme_color_override("font_color", GunMark.TONE)
	_outline(warn, 8)

	center = _label(root, "", 44, HORIZONTAL_ALIGNMENT_CENTER)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)      # offsets too, or it sits in the corner
	center.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_outline(center, 10)

	dose = _readout(root, -150)
	det = _readout(root, -116)

	_fps = _label(root, "", 18, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_fps, 1.0, 0.0, -160, 14, 144, 24)
	_fps.add_theme_font_override("font", PropUi.font("mono"))
	_fps.add_theme_color_override("font_color", Color(0.92, 0.9, 0.82, 0.75))
	_outline(_fps, 6)
	var tick := Timer.new()          # twice a second: a number that changes every frame can't be read
	tick.wait_time = 0.5
	tick.autostart = true
	tick.timeout.connect(func() -> void:
		_fps.visible = Settings.fps
		_fps.text = "%d FPS" % Engine.get_frames_per_second())
	add_child(tick)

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

	_build_holo()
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
	warn.text = Loc.line(str(info.get("warn", ""))) if not p.frozen else ""
	warn.modulate.a = 1.0 if int(Time.get_ticks_msec() / 350.0) % 2 == 0 else 0.35
	if hands:
		minimap.map = hands.amber
	cross.visible = false        # the crosshair is drawn in radar.gd
	var rr: float = p.rad_rate
	dose.visible = Game.rad > 0.05 or rr > 0.0
	if dose.visible:
		dose.text = tr("RAD  %d%s") % [int(Game.rad), (tr("   +%.1f/s") % rr) if rr > 0.0 else ""]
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
			name_tape.say(tr(str(_who.npc_name)).to_upper())
			role_tape.say(tr(str(_who.role)).to_upper() + (Game.keyed(tr("    [E]  TALK")) if f == _who else ""))
			var k := smoothstep(0.0, 1.0, _seen)
			name_tape.position = q + Vector2(14.0 - (1.0 - k) * 22.0, -20)
			role_tape.position = name_tape.position + Vector2(16, name_tape.size.y + 1)
			name_tape.modulate.a = k
			role_tape.modulate.a = k
			var want := _wanted(_who)
			mark.visible = want != 0
			if mark.visible:
				if mark.filled != (want == 2):
					mark.filled = want == 2
					mark.queue_redraw()
				mark.position = name_tape.position + Vector2(name_tape.size.x + 6.0, (name_tape.size.y - mark.size.y) * 0.5)
				mark.modulate.a = k
	if not name_tape.visible:
		mark.visible = false
	notes.position.y = maxf(296.0, minimap.position.y + minimap.list_end + 12.0)
	var want := dialog_open() and not bag.is_open()
	if want != _holo_on:
		_holo_on = want
		_holo.show_it(want)
	# people say [E] TALK on their name tag; anything else that asks (a crate, a dead mutant to cut up) says it here
	var what: String = f.prompt() if f and not ("npc_name" in f) else ""
	prompt.visible = what != ""
	if what != "":
		prompt.say(Game.keyed("[E]  ") + what.to_upper())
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

## 2 if a mission wants you to talk to this person, 1 if the tracked task is to go back to them, else 0.
func _wanted(n) -> int:
	if not is_instance_valid(n) or not ("voice_id" in n):
		return 0
	var st := Minimap.story_of(get_tree())
	if st and st.talk_targets().has(n.voice_id):
		return 2
	var feats = get_tree().current_scene.get("features")
	var jobs = feats.get("Jobs") if feats is Dictionary else null
	if jobs:
		for mk in jobs.markers():
			if mk.get("who", "") == n.voice_id:
				return 1
	return 0

func note(t: String) -> void:
	var l := Tape.new(17)
	l.say(Loc.line(t))
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.set_meta("age", 0.0)
	notes.add_child(l)
	if notes.get_child_count() > 5:
		notes.get_child(0).queue_free()

## A small table at the top of the screen for a few seconds: [[what, how much], ...].
func report(head: String, rows: Array) -> void:
	var h := Holo.new()
	_place(h, 0.5, 0.0, -230, 110, 460, 74.0 + rows.size() * 32.0)
	_root.add_child(h)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 26
	v.offset_right = -26
	v.offset_top = 14
	var back := ColorRect.new()                 # the pane alone is too thin against a bright sky
	back.color = Color(0.03, 0.02, 0.008, 0.72)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.root.add_child(back)
	h.root.add_child(v)
	var top := PropUi.label(head, "stencil", 27, Holo.BRIGHT)
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(top)
	for r in rows:
		var line := HBoxContainer.new()
		var a := PropUi.label(str(r[0]), "mono", 21, Color(Holo.TONE, 0.85))
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(a)
		line.add_child(PropUi.label(str(r[1]), "mono", 21, Holo.BRIGHT))
		v.add_child(line)
	h.visible = false
	h.show_it(true)
	Sfx.ui("pda_on", -14.0)
	await get_tree().create_timer(9.0, false).timeout
	if is_instance_valid(h):
		h.show_it(false)
		await get_tree().create_timer(0.4, false).timeout
		h.queue_free()

func subtitle(who: String, t: String, radio: bool) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(920, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := "#9fc7dd" if radio else "#f0c67e"
	l.text = "[center][outline_size=8][outline_color=#000000dd][color=%s]%s%s:[/color] %s[/outline_color][/outline_size][/center]" % [col, Loc.line(who), (" " + tr("(radio)")) if radio else "", Loc.line(t)]
	l.add_theme_font_size_override("normal_font_size", [19, 24, 31][Settings.subs])
	l.set_meta("age", 0.0)
	l.set_meta("life", clampf(3.0 + t.length() * 0.06, 4.0, 10.0))
	subs.add_child(l)
	while subs.get_child_count() > 3:
		subs.get_child(0).free()

func big(t: String) -> void:
	center.text = Loc.line(t)

# ------------------------------------------------------------------ talking: an amber hologram of your answers
const HOLO_W := 820.0

func _build_holo() -> void:
	_holo = Holo.new()
	_holo.visible = false
	_place(_holo, 0.5, 1.0, -HOLO_W * 0.5, -300, HOLO_W, 270)
	_root.add_child(_holo)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 26
	v.offset_right = -26
	v.offset_top = 16
	v.offset_bottom = -14
	v.add_theme_constant_override("separation", 2)
	_holo.root.add_child(v)
	_who_lab = PropUi.label("", "mono", 21, Color(Holo.BRIGHT, 0.85))
	v.add_child(_who_lab)
	var line := ColorRect.new()
	line.color = Color(Holo.TONE, 0.45)
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)
	_opts = VBoxContainer.new()
	_opts.add_theme_constant_override("separation", 0)
	v.add_child(_opts)
	var hint := PropUi.label(tr("CLICK OR PRESS 1-9.  ESC TO LEAVE"), "mono", 16, Color(Holo.TONE, 0.5))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint)

func open_dialog(who: String) -> void:
	_talk = who
	_who_lab.text = tr("TALKING TO  %s") % tr(who).to_upper()
	Sfx.ui("pda_on", -16.0)

## A line of the conversation: shown as a subtitle like any other speech.
func add_line(who: String, t: String, mine := false) -> void:
	if not dialog_open():
		return
	subtitle("You" if mine else who, t, false)

## Show the player's reply options. `items`: [{"text", "dim"}]
func set_options(items: Array) -> void:
	if _opts == null or not is_instance_valid(_opts):
		return
	for c in _opts.get_children():
		_opts.remove_child(c)
		c.queue_free()
	var rows := 0
	for i in items.size():
		var b := Button.new()
		b.text = "%d.  %s" % [i + 1, Loc.line(str(items[i]["text"]))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = HOLO_W - 52.0
		b.add_theme_font_size_override("font_size", 25)
		b.focus_mode = Control.FOCUS_NONE
		if items[i].get("dim", false):
			b.add_theme_color_override("font_color", Color(Holo.TONE, 0.5))
		b.mouse_entered.connect(func() -> void: Sfx.ui("pda_tick", -24.0))
		b.pressed.connect(func() -> void:
			Sfx.ui("pda_key", -16.0)
			option_chosen.emit(i), CONNECT_DEFERRED)
		_opts.add_child(b)
		rows += 1 + int(b.text.length() / 52)
	var h := 76.0 + rows * 41.0
	_holo.offset_top = -h - 28.0
	_holo.offset_bottom = -28.0
	subs.offset_bottom = _holo.offset_top - 10.0
	subs.offset_top = subs.offset_bottom - 240.0

func close_dialog() -> void:
	if not dialog_open():
		return
	if _trading:
		_trading = false
		bag.close()
	_talk = ""
	Sfx.ui("pda_off", -16.0)
	subs.offset_bottom = -40.0
	subs.offset_top = -280.0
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
