class_name PropUi
extends Node3D
## A real object with a page you can read and click: a clipboard or a PDA.
## The page is a small 2D interface drawn onto the object. Locally the page
## faces +Z, is centred on the origin, and is `size_m` metres large.

const FONTS := {
	"sign": "res://assets/fonts/RussoOne-Regular.ttf", "script": "res://assets/fonts/MarckScript-Regular.ttf",
	"hand": "res://assets/fonts/Caveat.ttf", "type": "res://assets/fonts/SpecialElite-Regular.ttf",
	"mono": "res://assets/fonts/ShareTechMono-Regular.ttf", "stencil": "res://assets/fonts/StardosStencil-Bold.ttf",
}
const INK := Color(0.10, 0.10, 0.16)
const RED := Color(0.62, 0.10, 0.07)
const GLOW := Color(1.0, 0.70, 0.26)      # the PDA screen: the same amber as the HUD
const AMBER := Color(1.0, 0.76, 0.33)
const BRIGHT := Color(1.0, 0.93, 0.74)    # what is chosen or worth a look, on the PDA

var kind := ""
var size_m := Vector2.ONE
var px := Vector2i(700, 1000)
var vp: SubViewport
var root: Control
var _face: MeshInstance3D
var _inside := false
static var _fonts := {}

static func font(n: String) -> Font:
	if not _fonts.has(n):
		var f: Font = load(FONTS[n])
		if n == "hand":
			var v := FontVariation.new()
			v.base_font = f
			v.variation_opentype = {"wght": 650}
			f = v
		_fonts[n] = f
	return _fonts[n]

static func clipboard() -> PropUi:
	var p := PropUi.new()
	p.kind = "clipboard"
	p.size_m = Vector2(0.224, 0.316)
	p.px = Vector2i(710, 1000)
	# on the model the sheet lies flat with its top towards -X
	p._build("clipboard", Transform3D(Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)), Vector3(0.01, 0.0135, -0.0154)), 0.316 / 0.5055)
	return p

## The horizontal PDA (assets/m/pda_h.glb, by b4_cobra): about 19 cm long, the screen 15 x 8.6 cm.
## On the model the screen faces +X at x = 1.714, its right side towards -Z; it is 14.24 x 8.16 units.
const PDA_PX := Vector2i(1280, 734)

static func pda() -> PropUi:
	var p := PropUi.new()
	p.kind = "pda"
	var k := 0.0105
	p.size_m = Vector2(14.236, 8.162) * k
	p.px = PDA_PX
	p._build("pda_h", Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(1.714, 0.2516, 0.3684)), k)
	return p

func _build(model: String, page: Transform3D, k: float) -> void:
	var m: Node3D = (load("res://assets/m/%s.glb" % model) as PackedScene).instantiate()
	m.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO) * page.affine_inverse() * m.transform
	add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for si in mi.mesh.get_surface_count():
			var mt := mi.mesh.surface_get_material(si).duplicate() as BaseMaterial3D
			if kind == "clipboard":
				mt.albedo_color = Color(0.86, 0.78, 0.62)     # yellowed
				mt.roughness = 0.95
				mt.metallic = 0.0
			else:
				mt.metallic = 0.1
				mt.roughness = 0.6
				mt.albedo_color = Color(1.25, 1.25, 1.2)
			mi.set_surface_override_material(si, mt)
	vp = SubViewport.new()
	vp.size = px
	vp.transparent_bg = kind == "clipboard"
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vp.msaa_2d = Viewport.MSAA_4X
	vp.disable_3d = true
	vp.gui_embed_subwindows = true
	vp.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(vp)
	root = Control.new()
	root.size = px
	root.theme = theme_for(kind)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	vp.add_child(root)
	_face = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size_m
	_face.mesh = q
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_face.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if kind == "clipboard":
		var mt := StandardMaterial3D.new()
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_texture = vp.get_texture()
		mt.roughness = 0.9
		mt.metallic_specular = 0.1
		mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		_face.material_override = mt
	else:
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D page : source_color, filter_linear;
uniform float lit = 1.0;
void fragment() {
	vec2 u = UV;
	vec3 c = texture(page, u).rgb;
	// phosphor: a soft bloom, lines and a darker rim
	vec3 b = vec3(0.0);
	for (int i = -2; i <= 2; i++) b += texture(page, u + vec2(float(i) * 0.004, 0.0)).rgb + texture(page, u + vec2(0.0, float(i) * 0.003)).rgb;
	c += b * 0.035;
	c *= 0.93 + 0.07 * sin(u.y * 734.0 * 1.57);
	float v = smoothstep(0.0, 0.05, u.x) * smoothstep(1.0, 0.95, u.x) * smoothstep(0.0, 0.04, u.y) * smoothstep(1.0, 0.96, u.y);
	c *= 0.45 + 0.55 * v;
	c += vec3(0.06, 0.05, 0.04) * smoothstep(0.25, 0.0, abs(u.x * 0.8 + u.y - 0.55) ) * 0.6;   // dusty glass
	ALBEDO = c * lit;
}"""
		sm.shader = sh
		sm.set_shader_parameter("page", vp.get_texture())
		_face.material_override = sm
	add_child(_face)
	_face.position.z = 0.0006

# ------------------------------------------------------------ pointing at it
## Page position under a screen point, or (-1, -1).
func at(cam: Camera3D, p: Vector2) -> Vector2:
	var inv := global_transform.affine_inverse()
	var o := inv * cam.project_ray_origin(p)
	var d := inv.basis * cam.project_ray_normal(p)
	if absf(d.z) < 0.0001 or o.z / -d.z < 0.0:
		return Vector2(-1, -1)
	var h := o + d * (o.z / -d.z)
	var uv := Vector2(h.x / size_m.x + 0.5, 0.5 - h.y / size_m.y)
	if uv.x < 0.0 or uv.y < 0.0 or uv.x > 1.0 or uv.y > 1.0:
		return Vector2(-1, -1)
	return uv * Vector2(px)

## Pass a mouse or key event on to the page. True if the page took it.
func feed(cam: Camera3D, e: InputEvent) -> bool:
	if e is InputEventMouse:
		var p := at(cam, e.position)
		var on := p.x >= 0.0
		var dragging: bool = e is InputEventMouseMotion and e.button_mask != 0
		if on != _inside:
			_inside = on
			vp.notification(NOTIFICATION_VP_MOUSE_ENTER if on else NOTIFICATION_VP_MOUSE_EXIT)
		if not on and not dragging:
			return false
		if not on:
			return false
		var c := e.duplicate() as InputEventMouse
		c.position = p
		c.global_position = p
		if c is InputEventMouseMotion:
			c.relative = c.relative * 1.0
		vp.push_input(c, true)
		return true
	if e is InputEventKey and (e.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER]):
		vp.push_input(e, true)
		return true
	return false

func clear() -> void:
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()

# ------------------------------------------------------------ looks
static func theme_for(k: String) -> Theme:
	var th := Theme.new()
	var paper := k == "clipboard"
	th.default_font = font("type" if paper else "mono")
	th.default_font_size = 26 if paper else 28
	th.set_color("font_color", "Label", INK if paper else GLOW)
	th.set_color("default_color", "RichTextLabel", INK if paper else GLOW)
	th.set_color("font_color", "Button", INK if paper else GLOW)
	for s in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		th.set_color(s, "Button", RED if paper else Color(0.07, 0.04, 0.01))
	th.set_color("font_disabled_color", "Button", Color(INK, 0.35) if paper else Color(GLOW, 0.3))
	var none := StyleBoxEmpty.new()
	none.content_margin_left = 10
	none.content_margin_right = 10
	var on := StyleBoxFlat.new()
	on.bg_color = Color(GLOW, 0.9)
	on.content_margin_left = 10
	on.content_margin_right = 10
	for s in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]:
		th.set_stylebox(s, "Button", on if not paper and s in ["hover", "focus", "pressed", "hover_pressed"] else none)
	return th

static func label(t: String, f: String, size: int, c: Color, wrap := 0.0) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font(f))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap
	return l

## A line written by hand; the pencil underlines it when you point at it.
class InkButton extends Button:
	var wobble: int = randi() % 1000
	func _init(t := "", size := 56) -> void:
		text = t
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_theme_font_override("font", PropUi.font("hand"))
		add_theme_font_size_override("font_size", size)
	func _draw() -> void:
		if disabled or not (is_hovered() or has_focus()):
			return
		var f := get_theme_font("font")
		var fs := get_theme_font_size("font_size")
		var w := minf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16.0, size.x)
		for pass_ in 2:
			var pts := PackedVector2Array()
			var y := size.y - fs * 0.12 + pass_ * 5.0
			for i in 25:
				var t := i / 24.0
				pts.append(Vector2(6.0 + t * w, y + sin(t * 7.0 + wobble + pass_ * 2.0) * 2.4 + sin(t * 23.0 + wobble) * 0.9 - t * 4.0))
			draw_polyline(pts, Color(PropUi.RED, 0.85 - pass_ * 0.3), 3.2 - pass_, true)
