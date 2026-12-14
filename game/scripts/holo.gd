class_name Holo
extends Control
## An amber hologram hanging in the air: a dark glass pane with glowing edges,
## scan lines and a faint flicker. Put what it shows in `root`.

const TONE := Color(1.0, 0.70, 0.26)          # the HUD's amber
const BRIGHT := Color(1.0, 0.93, 0.74)
const SHADER := """shader_type canvas_item;
uniform vec4 tone : source_color = vec4(1.0, 0.70, 0.26, 1.0);
uniform vec2 size = vec2(600.0, 300.0);
uniform float on = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = UV * size;
	vec2 c = min(p, size - p);
	float edge = min(c.x, c.y);
	float g = 0.10;                                              // the pane's own glow
	g += 0.035 * sin(p.y * 1.9 - TIME * 7.0);                    // scan lines
	g += 0.03 * hash(floor(p / 2.0) + floor(TIME * 20.0));       // static
	float band = fract(UV.y * 0.6 - TIME * 0.09);
	g += 0.07 * smoothstep(0.0, 0.03, band) * smoothstep(0.08, 0.03, band);
	g += smoothstep(26.0, 0.0, edge) * 0.12;                     // light gathers at the rim
	g += smoothstep(2.2, 0.6, edge) * 0.55;                      // the rim
	float br = step(max(c.x, c.y), 30.0) * step(min(c.x, c.y), 4.0);
	g += br * 0.7;                                               // corner brackets
	float flick = 0.95 + 0.05 * sin(TIME * 31.0) * sin(TIME * 4.3);
	vec3 col = mix(vec3(0.035, 0.022, 0.006), tone.rgb, clamp(g, 0.0, 1.0));
	COLOR = vec4(col, clamp(0.58 + g * 0.7, 0.0, 1.0) * flick * on);
}"""

var root := Control.new()
var _pane := ColorRect.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Holo.make_theme()
	_pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SHADER
	_pane.material = m
	add_child(_pane)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	resized.connect(func() -> void: m.set_shader_parameter("size", size))

func clear() -> void:
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()

## Fade it in or out.
func show_it(yes: bool) -> void:
	if yes and not visible:
		modulate.a = 0.0
		visible = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0 if yes else 0.0, 0.18)
	if not yes:
		tw.tween_callback(hide)

static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = PropUi.font("mono")
	th.default_font_size = 26
	for t in ["Label", "Button"]:
		th.set_color("font_color", t, TONE)
		th.set_color("font_shadow_color", t, Color(TONE, 0.35))      # the glow round the letters
		th.set_constant("shadow_offset_x", t, 0)
		th.set_constant("shadow_offset_y", t, 0)
		th.set_constant("shadow_outline_size", t, 7)
	for s in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		th.set_color(s, "Button", Color(0.06, 0.035, 0.01))
	th.set_color("font_disabled_color", "Button", Color(TONE, 0.35))
	var none := StyleBoxEmpty.new()
	none.content_margin_left = 14
	none.content_margin_right = 14
	none.content_margin_top = 5
	none.content_margin_bottom = 5
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(TONE, 0.88)
	lit.content_margin_left = 14
	lit.content_margin_right = 14
	lit.content_margin_top = 5
	lit.content_margin_bottom = 5
	for s in ["normal", "focus", "disabled"]:
		th.set_stylebox(s, "Button", none)
	for s in ["hover", "pressed", "hover_pressed"]:
		th.set_stylebox(s, "Button", lit)
	return th
