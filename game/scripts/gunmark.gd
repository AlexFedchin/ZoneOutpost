class_name GunMark
extends Control
## The bottom right corner: the outline of what you hold, the rounds left for it,
## and under them what H heals you with and what X takes the radiation with (chosen in the
## backpack), each with its key and how many you have.

const TONE := Color(1.0, 0.70, 0.26)         # all of the HUD is drawn in this
const HOT := Color(1.0, 0.34, 0.14)
const WIDE := 250.0                          # of a rifle, pixels
const SHAPE := """shader_type canvas_item;
uniform vec4 tone : source_color;
void fragment() {
	float a = smoothstep(0.35, 0.65, texture(TEXTURE, UV).a);
	float s = 0.0;                               // a soft shadow: there is no background
	for (int i = 0; i < 8; i++) {
		float t = float(i) * 0.7854;
		s = max(s, texture(TEXTURE, UV + vec2(cos(t) * 0.009, sin(t) * 0.02)).a);
	}
	COLOR = vec4(tone.rgb * a, max(a * tone.a, s * 0.5)) * vec4(1.0, 1.0, 1.0, COLOR.a);
}"""
var _pic: TextureRect
var _mat: ShaderMaterial
var _shown := ""
var _in := 1.0                               # 0…1: sliding into view

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic = TextureRect.new()
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = SHAPE
	_pic.material = _mat
	add_child(_pic)

func _process(delta: float) -> void:
	var pl = Game.player
	visible = pl != null and is_instance_valid(pl) and not pl.frozen and not pl.dead
	if not visible:
		return
	if pl.weapon != _shown:
		_in -= delta * 7.0                   # the old one out, the new one in
		if _in <= 0.0 or _shown == "":
			_in = 0.0
			_shown = pl.weapon
			_pic.texture = load("res://assets/icons/g_%s.png" % _shown)
	else:
		_in = minf(1.0, _in + delta * 5.0)
	var wide := WIDE * _share(_shown)
	var tall := wide * 190.0 / 420.0
	_pic.size = Vector2(wide, tall)
	var low := 106.0 if _shown == "knife" else (156.0 if wide < 180.0 else 136.0)      # a pistol fills its picture
	_pic.position = size - Vector2(34 + wide - (1.0 - smoothstep(0.0, 1.0, _in)) * 46.0, low + tall)
	_pic.modulate.a = _in
	_pic.pivot_offset = _pic.size * 0.5
	_pic.rotation = 0.56 if _shown == "knife" else 0.0       # (its icon lies at an angle)
	_mat.set_shader_parameter("tone", HOT if _dry(pl) else TONE)
	queue_redraw()

## How large it is drawn, against a rifle.
func _share(w: String) -> float:
	var m: float = {"pm": 0.161, "knife": 0.8, "ak": 0.94}.get(w, ViewModel.LOOK.get(w, {}).get("len", 0.9))
	return clampf(lerpf(0.46, 1.0, (m - 0.16) / 0.6), 0.46, 1.0)

func _dry(pl) -> bool:
	return pl.weapon != "knife" and pl.rounds() <= 0

func _text(t: String, right: Vector2, px: int, c: Color) -> float:
	var f := PropUi.font("mono")
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := right - Vector2(w, 0)
	draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Color(0, 0, 0, 0.75 * c.a))
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
	return w

func _draw() -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl):
		return
	var edge := size.x - 36.0
	# rounds: in the gun, and for it
	if pl.weapon != "knife":
		var y := size.y - 112.0
		var few: bool = pl.rounds() <= pl.rounds_max() / 4
		var w := _text(" / %d" % pl.spare(), Vector2(edge, y), 26, Color(TONE, 0.9))
		_text("--" if pl.reloading > 0.0 else str(pl.rounds()), Vector2(edge - w, y), 42, HOT if few and pl.reloading <= 0.0 else TONE)
	# H: what heals you, X: what takes the radiation
	var heal := Items.pick(Items.HEALS, Game.heal_pick)
	var hurt: bool = pl.health < 50.0 and not pl.healing and pl.eating <= 0.0
	_line(size.y - 64.0, "medkit", heal if heal != "" else Game.heal_pick, hurt)
	var rad := Items.pick(Items.RADS, Game.rad_pick)
	_line(size.y - 26.0, "antirad", rad if rad != "" else Game.rad_pick, Game.rad > 50.0)

## One line: [key] picture NAME  count. `want`: you could do with one now.
func _line(y: float, action: String, id: String, want: bool) -> void:
	var edge := size.x - 36.0
	var n := Items.count(id)
	var c := Color(TONE, 1.0 if n > 0 else 0.35)
	if n > 0 and want:
		c = TONE.lerp(HOT, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006))
	_text(str(n), Vector2(edge, y), 28, c)
	var f := PropUi.font("mono")                   # in columns: [key] picture NAME   count
	var name_x := edge - 150.0
	var nc := Color(c, c.a * 0.8)
	draw_string_outline(f, Vector2(name_x, y - 2), tr(SHORT.get(id, id.to_upper())), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 7, Color(0, 0, 0, 0.75 * nc.a))
	draw_string(f, Vector2(name_x, y - 2), tr(SHORT.get(id, id.to_upper())), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, nc)
	var at := Vector2(name_x - 44.0, y - 24.0)
	match id:
		"medkit": _case(at, c)
		"canned food": _can(at, c)
		"vodka": _bottle(at, c)
		_: _pills(at, c)
	_key(at - Vector2(36, -1), _key_name(action), Color(TONE, c.a * 0.9))

const SHORT := {"medkit": "MEDKIT", "canned food": "FOOD", "anti-rad": "ANTI-RAD", "vodka": "VODKA"}

## A tin can, its lid ridged.
func _can(at: Vector2, c: Color) -> void:
	var r := Rect2(at + Vector2(6, 3), Vector2(22, 24))
	draw_rect(r.grow(1.5), Color(0, 0, 0, 0.55 * c.a))
	draw_rect(r, c)
	for k in [0.3, 0.7]:
		draw_line(Vector2(r.position.x, r.position.y + r.size.y * k), Vector2(r.end.x, r.position.y + r.size.y * k), Color(0.10, 0.05, 0.02, c.a), 2.0)
	draw_rect(Rect2(r.position + Vector2(-1, -2), Vector2(r.size.x + 2, 3)), c)

## A bottle: a body, shoulders and a neck.
func _bottle(at: Vector2, c: Color) -> void:
	var parts := [Rect2(at + Vector2(9, 12), Vector2(16, 16)), Rect2(at + Vector2(11, 8), Vector2(12, 5)), Rect2(at + Vector2(14, 0), Vector2(6, 9))]
	for r in parts:
		draw_rect((r as Rect2).grow(1.5), Color(0, 0, 0, 0.55 * c.a))
	for r in parts:
		draw_rect(r, c)
	draw_rect(Rect2(at + Vector2(9, 16), Vector2(16, 6)), Color(0.10, 0.05, 0.02, c.a))

## A box of pills with the trefoil on it.
func _pills(at: Vector2, c: Color) -> void:
	var r := Rect2(at + Vector2(2, 6), Vector2(30, 20))
	draw_rect(r.grow(1.5), Color(0, 0, 0, 0.55 * c.a))
	draw_rect(r, c)
	var m := r.get_center()
	for k in 3:
		var a := -PI / 2.0 + k * TAU / 3.0
		draw_circle(m + Vector2(cos(a), sin(a)) * 4.5, 3.2, Color(0.10, 0.05, 0.02, c.a))
	draw_circle(m, 1.6, c)

## A first-aid case.
func _case(at: Vector2, c: Color) -> void:
	var r := Rect2(at + Vector2(0, 5), Vector2(34, 22))
	draw_rect(Rect2(at + Vector2(10, 0), Vector2(14, 8)).grow(1.5), Color(0, 0, 0, 0.55 * c.a), false, 5.0)
	draw_rect(r.grow(1.5), Color(0, 0, 0, 0.55 * c.a))
	draw_rect(Rect2(at + Vector2(10, 0), Vector2(14, 8)), c, false, 2.5)
	draw_rect(r, c)
	var m := r.get_center()
	for q in [Vector2(14, 5), Vector2(5, 14)]:
		draw_rect(Rect2(m - q * 0.5, q), Color(0.10, 0.05, 0.02, c.a))

## A key of the keyboard.
func _key(at: Vector2, t: String, c: Color) -> void:
	var r := Rect2(at, Vector2(27, 27))
	draw_rect(r.grow(1.0), Color(0, 0, 0, 0.45 * c.a))
	draw_rect(r, c, false, 1.8)
	var f := PropUi.font("mono")
	draw_string(f, at + Vector2(0, 20), t, HORIZONTAL_ALIGNMENT_CENTER, 27, 19, c)

func _key_name(action := "medkit") -> String:
	if InputMap.has_action(action):
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:
				return OS.get_keycode_string(e.physical_keycode if e.physical_keycode else e.keycode)
	return "H" if action == "medkit" else "X"
