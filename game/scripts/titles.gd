extends Node
## The end titles: black, the epilogue, a line for each stalker, the numbers, then the credits
## (data/credits.txt, a copy of CREDITS.md made for the game: refresh it when CREDITS.md changes).
## `play("quiet" or "greed")`; `finished` when it is over (main goes to the main menu).
## Esc skips all of it, Enter skips the page.

signal finished

const TONE := Color(1.0, 0.70, 0.26)               # the HUD's amber
const PAPER := Color(0.94, 0.93, 0.88)
const FATES := ["belov", "vera", "kuzmich", "grisha", "tolik"]
const NAMES := {"belov": "Major Belov", "vera": "Vera", "kuzmich": "Kuzmich", "grisha": "Grisha 'Lantern'", "tolik": "Tolik 'Mute'"}

var main: Node
var _d: Dictionary = {}
var _layer: CanvasLayer
var _black: ColorRect
var _page: Control
var _skip_page := false
var _skip_all := false
var _on := false
var _k := 1.0                                      # time scale: tiny in tests

func _ready() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	_d = d if d is Dictionary else {}

func _input(e: InputEvent) -> void:
	if not _on or not e is InputEventKey or not e.pressed or e.echo:
		return
	if e.keycode == KEY_ESCAPE:
		_skip_all = true
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_skip_page = true
	else:
		return
	get_viewport().set_input_as_handled()

func play(ending: String) -> void:
	if _on:
		return
	_on = true
	_skip_all = false
	_k = 0.03 if Game.test_mode else 1.0
	Game.story["chapter"] = 5
	Game.story["ending"] = ending
	if Game.player:
		Game.player.frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_layer = CanvasLayer.new()
	_layer.layer = 100
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.modulate.a = 0.0
	_layer.add_child(_black)
	var hint := _label(tr("Esc: skip"), 18, Color(TONE, 0.45), "mono")
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.position = Vector2(-150, -40)
	_layer.add_child(hint)
	await _fade(0.0, 1.0, 2.0)
	for text in _pages(ending):
		if _skip_all:
			break
		await _show(text)
	if not _skip_all:
		await _credits()
	if not _skip_all:
		await _show(tr(str(_d.get("end_line", "ZONE OUTPOST"))) + "\n\n" + tr(str(_d.get("thanks", ""))), 5.0, 60)
	_on = false                           # the black stays: main goes to the menu
	finished.emit()

# ------------------------------------------------------------------ the pages
func _pages(ending: String) -> Array:
	var out: Array = []
	out.append(tr(str(_d.get("epilogue", {}).get(ending, ""))))
	var lines: Array[String] = []
	for vid in FATES:
		lines.append(_fate(vid, ending))
	out.append("\n\n".join(lines))
	out.append(tr("DAYS AT THE OUTPOST\t%d\nMUTANTS KILLED\t%d\nARTIFACTS FOUND\t%d\nJOBS DONE\t%d") % [Game.day, Game.total_kills, Game.artifacts_found, Game.jobs_done])
	return out

func _fate(vid: String, ending: String) -> String:
	var n = null
	for x in Game.npcs:
		if is_instance_valid(x) and x.voice_id == vid:
			n = x
	var key := "dead"
	var then: String = Game.story.get("fates", {}).get(vid, "")      # they stayed at the outpost: how you left them
	if n == null and then != "":
		key = "alive_" + ending if then == "alive" else then
	if n != null and n.alive:
		key = "down" if "downed" in n and n.downed else "alive_" + ending
	return tr(str(_d.get("fates", {}).get(vid, {}).get(key, "")))

func _label(t: String, size: int, c: Color, font := "type") -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", PropUi.font(font))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("line_spacing", 6)
	return l

## One page of text in the middle: fades in, stays, fades out.
func _show(text: String, hold := -1.0, size := 34) -> void:
	var numbers := "\t" in text
	var l := _label(text.replace("\t", "     "), 40 if numbers else size, TONE if numbers else PAPER, "mono" if numbers else "type")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.custom_minimum_size = Vector2(1100, 0)
	l.position = Vector2(-550, -200)
	l.size = Vector2(1100, 400)
	l.modulate.a = 0.0
	_layer.add_child(l)
	if hold < 0.0:
		hold = 3.5 + text.length() * 0.05
	_skip_page = false
	var t := 0.0
	var total := (hold + 3.0) * _k
	while t < total and not _skip_page and not _skip_all:
		await get_tree().process_frame
		t += get_process_delta_time()
		l.modulate.a = clampf(minf(t / (1.5 * _k), (total - t) / (1.5 * _k)), 0.0, 1.0)
	l.queue_free()
	_skip_page = false

func _credits() -> void:
	var text := FileAccess.get_file_as_string("res://data/credits.txt")
	var l := _label(text, 22, PAPER, "type")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(1000, 0)
	l.size = Vector2(1000, 0)
	_layer.add_child(l)
	await get_tree().process_frame
	var screen := get_viewport().get_visible_rect().size
	l.position = Vector2((screen.x - 1000.0) * 0.5, screen.y)
	var end := -l.size.y - 20.0
	_skip_page = false
	while l.position.y > end and not _skip_page and not _skip_all:
		await get_tree().process_frame
		l.position.y -= get_process_delta_time() * (60.0 if _k == 1.0 else 60000.0)
	l.queue_free()
	_skip_page = false

func _fade(from: float, to: float, sec: float) -> void:
	var t := 0.0
	while t < sec * _k and not _skip_all:
		await get_tree().process_frame
		t += get_process_delta_time()
		_black.modulate.a = lerpf(from, to, clampf(t / (sec * _k), 0.0, 1.0))
	_black.modulate.a = to

func selftest() -> void:
	for e in ["quiet", "greed"]:
		print("[test] titles ", e)
		for p in _pages(e):
			print("[test]   ", str(p).replace("\n", " / "))
	play("quiet")
	await finished
	print("[test] titles finished")
