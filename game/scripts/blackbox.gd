extends Node
## The flight recorder (autoload "Blackbox"). Writes what happens to the player
## to logs/session_<time>.jsonl, one JSON object a line, so that the difficulty
## can be studied afterwards (python dev/logs.py). F8 adds a report: a
## screenshot, the state of everything and what the player says is wrong.

const KEEP := 40                 # sessions
var dir := ""
var open := false                # the report form is on screen
var writing := true              # off in tests
var _file: FileAccess
var _t0 := Time.get_ticks_msec()
var _tick := 0.0
var _recent: Array[String] = []
var _sum := {}                   # shots and hits since the last snapshot
var _worst := 0.0                # longest frame since the last snapshot, ms
var _ui: CanvasLayer
var _text: TextEdit
var _shot: Image
var _state := {}
var _was_paused := false
var _was_mouse := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots") or a.begins_with("--menushots") or a.begins_with("--soundtest") or a.begins_with("--mapshots") or a.ends_with("test") or a.begins_with("--out") or a.begins_with("--views") or a.begins_with("--battle") or a.begins_with("--nightsim"):
			writing = false
	dir = ProjectSettings.globalize_path("res://").path_join("../logs").simplify_path()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--logs="):      # tests of the log itself
			dir = a.substr(7)
			writing = true

func _stamp() -> String:
	return Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")

func _begin() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var old: Array = Array(DirAccess.get_files_at(dir)).filter(func(f): return f.begins_with("session_"))
	old.sort()
	while old.size() >= KEEP:
		DirAccess.remove_absolute(dir.path_join(old.pop_front()))
	_file = FileAccess.open(dir.path_join("session_%s.jsonl" % _stamp()), FileAccess.WRITE)
	note("session", {"graphics": Settings.graphics, "gpu": RenderingServer.get_video_adapter_name(), "save": Game.save_state()})

## Record something that happened.
func note(ev: String, data := {}) -> void:
	if not writing:
		return
	if _file == null:
		if ev == "session":
			return
		_begin()
	var d := {"t": snappedf((Time.get_ticks_msec() - _t0) / 1000.0, 0.01), "day": Game.day, "clock": Game.clock_text(), "ev": ev}
	d.merge(data)
	var line := JSON.stringify(d)
	_recent.append(line)
	if _recent.size() > 60:
		_recent.pop_front()
	if _file:
		_file.store_line(line)
		_file.flush()

## Something too frequent for a line of its own: counted, and written with the next snapshot.
func count(what: String, n := 1.0) -> void:
	if writing:
		_sum[what] = _sum.get(what, 0.0) + n

func _at(p: Vector3) -> Array:
	return [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)]

func state() -> Dictionary:
	var p = Game.player if is_instance_valid(Game.player) else null
	var d := {"fps": Engine.get_frames_per_second(), "worst_ms": int(_worst), "where": Sfx.mode}
	if p == null:
		return d
	d.merge({"pos": _at(p.global_position), "yaw": int(rad_to_deg(p.rotation.y)), "hp": int(p.health), "weapon": p.weapon, "mag": p.rounds(), "guns": Game.guns, "rounds": Game.rounds, "loot": Game.loot,
		"medkits": Game.medkits, "money": Game.money, "base": int(100.0 * Game.base_hp / Game.base_hp_max()), "sheltered": p.shelter > 0, "dead": p.dead})
	var near := 999.0
	for m in Game.monsters:
		if is_instance_valid(m) and not m.dead:
			near = minf(near, m.global_position.distance_to(p.global_position))
	d["mutants"] = Game.monsters.size()
	if near < 900.0:
		d["nearest"] = snappedf(near, 0.1)
	var men := {}
	for n in Game.npcs:
		if is_instance_valid(n) and not n.is_trader:
			men[n.npc_name] = int(n.hp) if n.alive else 0
	d["stalkers"] = men
	return d

func _process(delta: float) -> void:
	_worst = maxf(_worst, delta * 1000.0)
	if Sfx.mode != "game" or get_tree().paused:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 2.0 if not Game.monsters.is_empty() else 6.0
		var d := state()
		d.merge(_sum)
		_sum = {}
		_worst = 0.0
		note("state", d)

# ------------------------------------------------------------ the report form (F8)
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F8 and not open:
		get_viewport().set_input_as_handled()
		_open()
	elif open and e is InputEventKey and e.pressed:
		if e.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close()
		elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and not e.shift_pressed:
			get_viewport().set_input_as_handled()
			_save()

func _open() -> void:
	open = true
	await RenderingServer.frame_post_draw
	_shot = get_viewport().get_texture().get_image()
	_state = state()
	_was_paused = get_tree().paused
	_was_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ui = CanvasLayer.new()
	_ui.layer = 100
	add_child(_ui)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(760, 0)
	box.offset_left = -380
	box.offset_right = 380
	box.offset_top = -190
	box.add_theme_constant_override("separation", 14)
	dim.add_child(box)
	box.add_child(PropUi.label(tr("What is wrong?"), "stencil", 44, PropUi.GLOW))
	_text = TextEdit.new()
	_text.custom_minimum_size = Vector2(760, 190)
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.add_theme_font_override("font", PropUi.font("mono"))
	_text.add_theme_font_size_override("font_size", 24)
	_text.placeholder_text = tr("Describe the problem. A screenshot and the state of the game are saved with it.")
	box.add_child(_text)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	box.add_child(h)
	for b in [["Save (Enter)", _save], ["Cancel (Esc)", _close]]:
		var n := Button.new()
		n.text = tr(b[0])
		n.add_theme_font_override("font", PropUi.font("mono"))
		n.add_theme_font_size_override("font_size", 24)
		n.focus_mode = Control.FOCUS_NONE
		n.pressed.connect(b[1], CONNECT_DEFERRED)
		h.add_child(n)
	h.add_child(PropUi.label(tr("Shift+Enter: new line"), "mono", 20, Color(1, 1, 1, 0.5)))
	_text.grab_focus.call_deferred()

func _close() -> void:
	if _ui == null:
		return
	_ui.queue_free()
	_ui = null
	get_tree().paused = _was_paused
	Input.mouse_mode = _was_mouse
	open = false

func _save() -> void:
	if _ui == null:
		return
	var said := _text.text.strip_edges()
	var to := dir.path_join("reports/" + _stamp())
	DirAccess.make_dir_recursive_absolute(to)
	_shot.save_jpg(to.path_join("screenshot.jpg"), 0.92)
	var d := {"text": said, "state": _state, "day": Game.day, "clock": Game.clock_text(), "session": _file.get_path().get_file() if _file else "",
		"emission": Game.emission, "weather": {"rain": Game.rain, "mist": Game.mist, "overcast": Game.overcast}, "graphics": Settings.graphics, "window": str(get_viewport().get_visible_rect().size),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "vram_mb": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		"save": Game.save_state(), "recent": _recent.map(func(l): return JSON.parse_string(l))}
	var mut := []
	for m in Game.monsters:
		if is_instance_valid(m):
			mut.append({"kind": m.kind, "pos": _at(m.global_position), "hp": int(m.hp)})
	d["mutants"] = mut
	var f := FileAccess.open(to.path_join("report.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, "  "))
		f.close()
	note("report", {"text": said, "dir": to})
	_close()
	Game.notify.emit("Report saved. Thank you.")
