class_name LoadingScreen
extends Control
## The loading screen: a table by lamplight with a photograph of the place you
## are going to, a torn page with advice, and pencil marks that count the way.

const TIPS := [
	["Night falls at nine.", "Whatever lives in the forest knows the way to our fence. Be behind it."],
	["When the siren howls,", "you have less than a minute. Any roof will do. Run first, ask later."],
	["Kuzmich buys anything.", "Copper, radios, medals. If you find a crystal that glows, show nobody else."],
	["Look in the stairwells.", "People left in a hurry. Their boxes are still there."],
	["Do not wander off.", "Belov counts heads every evening. He has a rifle and a long memory."],
	["Stay low.", "Crouched and in the dark, you get close to anything. The knife does the rest."],
	["A shot carries.", "Every rifle wakes the whole lair. A silent one doesn't."],
	["Artifacts want to be worn.", "Hang one on your belt and it does more than shine. It also ticks."],
	["Short bursts.", "Aim for the head. Belov will mention every round you waste."],
]
const PHOTOS := ["res://assets/ui/photo1.jpg", "res://assets/ui/photo2.jpg", "res://assets/ui/photo3.jpg",
	"res://assets/ui/photo4.jpg", "res://assets/ui/photo5.jpg", "res://assets/ui/photo6.jpg"]
var _status: Label
var _marks: Marks
var _photo: TextureRect
var _tip: Label
var _tip2: Label
var _desk: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var wood := TextureRect.new()
	wood.set_anchors_preset(Control.PRESET_FULL_RECT)
	wood.texture = Game.tex("res://assets/tex/Planks037A_Color.jpg")
	wood.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wood.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wood.modulate = Color(0.62, 0.48, 0.38)
	add_child(wood)
	_desk = Control.new()          # laid out for 1600 x 900, scaled to the window
	_desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_desk)
	# the photograph
	var ph := _sheet(Rect2(150, 110, 820, 570), Color(0.80, 0.77, 0.68), -0.035)
	_photo = TextureRect.new()
	_photo.position = Vector2(34, 32)
	_photo.size = Vector2(752, 424)
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var pm := ShaderMaterial.new()
	pm.shader = Shader.new()
	pm.shader.code = """shader_type canvas_item;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(g) * vec3(1.06, 0.96, 0.78), c, 0.28) * 0.95 + vec3(0.05, 0.035, 0.02);
	float v = smoothstep(0.95, 0.35, distance(UV, vec2(0.5)));
	float s = fract(sin(dot(floor(UV * vec2(420.0, 240.0)), vec2(12.9, 78.2))) * 43758.5);
	COLOR = vec4(c * (0.55 + 0.45 * v) + (s - 0.5) * 0.05, 1.0);
}"""
	_photo.material = pm
	ph.add_child(_photo)
	var cap := PropUi.label(tr("Pripyat. Before you go: remember the way back."), "hand", 44, Color(0.15, 0.14, 0.2))
	cap.position = Vector2(50, 480)
	ph.add_child(cap)
	_tape(ph, Vector2(350, -18), 0.05)
	# the torn page
	var pg := _sheet(Rect2(1010, 170, 440, 430), Color(0.86, 0.82, 0.68), 0.045)
	var lines := Lines.new()
	lines.size = Vector2(440, 430)
	pg.add_child(lines)
	_tip = PropUi.label("", "hand", 50, PropUi.RED, 370)
	var words := VBoxContainer.new()
	words.position = Vector2(48, 36)
	words.add_theme_constant_override("separation", 4)
	pg.add_child(words)
	_tip.add_theme_constant_override("line_spacing", -12)
	words.add_child(_tip)
	_tip2 = PropUi.label("", "hand", 42, PropUi.INK, 360)
	_tip2.add_theme_constant_override("line_spacing", -10)
	words.add_child(_tip2)
	_tape(pg, Vector2(150, -16), -0.08)
	# progress: chalk marks on the wood
	_marks = Marks.new()
	_marks.position = Vector2(170, 735)
	_marks.size = Vector2(1100, 90)
	_desk.add_child(_marks)
	_status = PropUi.label("", "type", 30, Color(1.0, 0.92, 0.72))
	_status.position = Vector2(170, 824)
	_desk.add_child(_status)
	# lamplight
	var sh := ColorRect.new()
	sh.set_anchors_preset(Control.PRESET_FULL_RECT)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """shader_type canvas_item;
render_mode blend_mul;
void fragment() {
	float d = distance(UV, vec2(0.42, 0.40)) * 1.1;
	vec3 c = mix(vec3(1.0, 0.92, 0.74), vec3(0.10, 0.085, 0.09), smoothstep(0.15, 0.95, d));
	COLOR = vec4(c, 1.0);
}"""
	sh.material = m
	add_child(sh)
	move_child(sh, 1)        # over the wood, under the paper

func _sheet(r: Rect2, c: Color, rot: float) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.rotation = rot
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 22
	s.shadow_offset = Vector2(8, 14)
	p.add_theme_stylebox_override("panel", s)
	_desk.add_child(p)
	return p

func _tape(on: Control, at: Vector2, rot: float) -> void:
	var t := ColorRect.new()
	t.color = Color(0.85, 0.78, 0.55, 0.55)
	t.position = at
	t.size = Vector2(130, 40)
	t.rotation = rot
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(t)

func begin() -> void:
	var t: Array = TIPS[randi() % TIPS.size()]
	_tip.text = tr(t[0])
	_tip2.text = tr(t[1])
	var f: String = PHOTOS[randi() % PHOTOS.size()]
	if ResourceLoader.exists(f):
		_photo.texture = load(f)
	progress(0.0, "Packing your things")

func progress(part: float, text: String) -> void:
	_status.text = tr(text) + "..."
	_marks.value = part
	_marks.queue_redraw()

func _process(_d: float) -> void:
	if not visible or size.y < 1.0:
		return
	var k := minf(size.x / 1600.0, size.y / 900.0)
	_desk.scale = Vector2.ONE * k
	_desk.position = (size - Vector2(1600, 900) * k) * 0.5

## Tally marks, five by five, like a prisoner counting days.
class Marks extends Control:
	var value := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var n := 30
		var done := int(round(value * n))
		for i in n:
			var x := floorf(i / 5.0) * 160.0
			var c := Color(1.0, 0.93, 0.76, 0.95) if i < done else Color(0, 0, 0, 0.32)
			if i % 5 < 4:
				var a := Vector2(x + (i % 5) * 26.0, 4 + (i * 7 % 5))
				draw_line(a, a + Vector2(-3 + (i * 13 % 7), 66), c, 5.0, true)
			else:
				draw_line(Vector2(x - 14, 58), Vector2(x + 94, 14), c, 5.0, true)

class Lines extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in 9:
			draw_line(Vector2(0, 92 + i * 38), Vector2(size.x, 92 + i * 38), Color(0.3, 0.42, 0.6, 0.28), 1.5)
		draw_line(Vector2(36, 0), Vector2(36, size.y), Color(0.75, 0.2, 0.2, 0.3), 1.5)
