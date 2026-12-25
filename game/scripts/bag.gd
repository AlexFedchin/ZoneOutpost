class_name Bag
extends CanvasLayer
## The whole screen: your backpack (I), trading with Kuzmich, or the stash in the
## bunker. Trading is barter: put things on the table from both sides, and
## whoever's pile is worth less adds the difference in credits (K). The stash is two
## columns, yours and the locker's, and things just change sides.

signal closed
signal dealt(text: String)         # what was traded

const METAL := Color(0.62, 0.60, 0.50)
const BONE := Color(0.86, 0.83, 0.73)
const DIM := Color(0.70, 0.67, 0.58)
const GOOD := Color(0.66, 0.80, 0.45)
const BAD := Color(0.83, 0.42, 0.31)
const CELL := 82.0
const ORDER := ["gun", "suit", "ammo", "medkit", "art", "part", "thing", "quest", "up", "def"]

var trading := false
var stashing := false           # the locker in the bunker
var give := {}                   # on the table: yours
var take := {}                   # and his
var _root: Control
var _lists := {}                 # "mine", "give", "take", "his" -> Drop
var _labels := {}
var _deal: Button
var _info: HBoxContainer
static var _icons := {}

func _ready() -> void:
	layer = 9
	visible = false

static func icon(id: String) -> Texture2D:
	var k := id.replace("gun:", "g_").replace("ammo:", "a_").replace("up:", "u_").replace("suit:", "s_").replace("body:", "sb_").replace("art:", "art_").replace("def:", "def_").replace("q:", "q_").replace(" ", "").replace(".", "")
	if not _icons.has(k):
		var p := "res://assets/icons/%s.png" % k
		_icons[k] = load(p) if ResourceLoader.exists(p) else null
	return _icons[k]

func is_open() -> bool:
	return visible

func open(trade: bool, stash := false) -> void:
	trading = trade
	stashing = stash
	give.clear()
	take.clear()
	_build()
	_fill()
	visible = true
	Sfx.ui("bag_zip", -12.0)

func close() -> void:
	if not visible:
		return
	visible = false
	_root.queue_free()
	_root = null
	Sfx.ui("cloth", -14.0)
	closed.emit()

func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("bag") or e.is_action_pressed("pda"):
		get_viewport().set_input_as_handled()
		close()

# ------------------------------------------------------------ building it
static func box(bg: Color, edge: Color, w := 1, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(w)
	s.set_content_margin_all(pad)
	return s

## A sheet of worn metal with a title: [the sheet, what goes in it, the label on the right].
func _panel(title: String, wide := 1.0, kg := false) -> Array:
	var p := Plate.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = wide
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var l := PropUi.label(tr(title).to_upper(), "stencil", 25, BONE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if kg:
		var w := PropUi.label("", "mono", 22, BONE)
		w.add_theme_constant_override("outline_size", 0)
		h.add_child(w)
		_labels["kg"] = w
		var gap := Control.new()
		gap.custom_minimum_size.x = 18
		h.add_child(gap)
	var badge := Credit.new(26)            # (hidden where this shows kilograms: the stash)
	h.add_child(badge)
	var r := PropUi.label("", "mono", 25, PropUi.AMBER)
	r.set_meta("badge", badge)
	h.add_child(r)
	var line := ColorRect.new()
	line.color = Color(METAL, 0.35)
	line.custom_minimum_size.y = 2
	v.add_child(line)
	if kg:
		var gauge := LoadGauge.new()
		gauge.custom_minimum_size.y = 28
		v.add_child(gauge)
		_labels["gauge"] = gauge
	return [p, v, r]

func _list(v: Control, key: String) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var drop := Drop.new()
	drop.bag = self
	drop.key = key
	drop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(drop)
	v.add_child(sc)
	_lists[key] = drop

func _build() -> void:
	if _root:
		_root.queue_free()
	_lists.clear()
	_labels.clear()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = """shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec3 c = textureLod(scr, SCREEN_UV, 3.0).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.35) * vec3(0.24, 0.23, 0.20);
	float v = smoothstep(0.95, 0.25, distance(UV, vec2(0.5)));
	COLOR = vec4(c * (0.35 + 0.65 * v), 1.0);
}"""
	dim.material = sm
	_root.add_child(dim)
	var win := get_viewport().get_visible_rect().size
	var k := minf(win.y / 900.0, win.x / 1600.0)
	var page := Control.new()                # laid out for 900 high; as wide as there is room, within reason
	page.size = Vector2(minf(win.x / k, 1760.0) - 60.0, 852.0)
	page.scale = Vector2.ONE * k
	page.position = (win - page.size * k) * 0.5
	var th := Theme.new()
	th.default_font = PropUi.font("mono")
	th.default_font_size = 20
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(METAL, 0.5)
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color(0, 0, 0, 0.35)
	rail.content_margin_left = 4
	rail.content_margin_right = 4
	for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
		th.set_stylebox(s, "VScrollBar", grab)
	th.set_stylebox("scroll", "VScrollBar", rail)
	page.theme = th
	_root.add_child(page)
	var all := VBoxContainer.new()
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	all.add_theme_constant_override("separation", 12)
	page.add_child(all)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	all.add_child(cols)
	if trading:
		_build_trade(cols)
	elif stashing:
		_build_stash(cols)
	else:
		_build_bag(cols)
	var foot := Plate.new()                  # what you point at
	foot.custom_minimum_size.y = 162
	all.add_child(foot)
	_info = HBoxContainer.new()
	_info.add_theme_constant_override("separation", 22)
	foot.add_child(_info)

func _build_trade(cols: Control) -> void:
	var me := _panel("Newbie", 1.15, true)
	_labels["money"] = me[2]
	_list(me[1], "mine")
	me[1].add_child(_button("OFFER ALL MUTANT PARTS", 18, offer_parts))
	cols.add_child(me[0])
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 12)
	cols.add_child(mid)
	for e in [["You give", "give"], ["You take", "take"]]:
		var g := _panel(e[0])
		_labels[e[1]] = g[2]
		_list(g[1], e[1])
		mid.add_child(g[0])
	var sum := Plate.new()
	mid.add_child(sum)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	sum.add_child(sv)
	for key in ["Selling", "Buying", "Change", "Remaining"]:
		var line := HBoxContainer.new()
		var value := PropUi.label("", "sign", 18, BONE)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(PropUi.label(tr(key), "stencil", 20, DIM))
		line.add_child(value)
		sv.add_child(line)
		_labels[key] = value
	var bal := PropUi.label("", "mono", 24, BONE)
	bal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(bal)
	_labels["balance"] = bal
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	sv.add_child(row)
	row.add_child(_button("CLEAR", 20, func() -> void:
		give.clear()
		take.clear()
		_fill()))
	row.add_child(_button("LEAVE", 20, close))
	_deal = _button("TRADE", 20, deal)
	var rust := Color(0.72, 0.42, 0.10)
	_deal.add_theme_stylebox_override("normal", box(rust, PropUi.AMBER, 2, 6))
	_deal.add_theme_stylebox_override("hover", box(Color(0.88, 0.56, 0.16), PropUi.AMBER, 2, 6))
	_deal.add_theme_stylebox_override("pressed", box(Color(0.52, 0.30, 0.07), PropUi.AMBER, 2, 6))
	_deal.add_theme_stylebox_override("disabled", box(Color(0.22, 0.15, 0.07, 0.8), Color(METAL, 0.2), 2, 6))
	var ink := Color(0.09, 0.07, 0.04)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		_deal.add_theme_color_override(c, ink)
	row.add_child(_deal)
	var him := _panel("Kuzmich", 1.15)
	_labels["his money"] = him[2]
	_list(him[1], "his")
	cols.add_child(him[0])

func _build_bag(cols: Control) -> void:
	var left := _panel("In your hands", 0.72)
	cols.add_child(left[0])
	for i in 4:
		var s := SlotBox.new()
		s.bag = self
		s.slot = i
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
		s.size_flags_stretch_ratio = 0.55 if i == 3 else 1.0
		left[1].add_child(s)
	for pair in [Items.HEALS, Items.RADS]:
		var pb := PickBox.new()
		pb.bag = self
		pb.heal = pair == Items.HEALS
		left[1].add_child(pb)
	_labels["slots"] = left[1]
	var worn := _panel("Suit", 0.42)
	(worn[2] as Label).get_meta("badge").visible = false
	var sb := SuitBox.new()
	sb.bag = self
	sb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	worn[1].add_child(sb)
	worn[1].add_child(PropUi.label(tr("On the belt"), "stencil", 20, DIM))
	var bb := BeltBox.new()
	bb.bag = self
	worn[1].add_child(bb)
	_labels["belt"] = bb
	cols.add_child(worn[0])
	_labels["suit"] = sb
	var me := _panel("Backpack", 1.0, true)
	_labels["money"] = me[2]
	_list(me[1], "mine")
	cols.add_child(me[0])

## Your things on the left, the locker on the right. No money, no table.
func _build_stash(cols: Control) -> void:
	var me := _panel("Newbie", 1.0, true)
	_face(me[1], "face_player")
	_labels["money"] = me[2]
	_list(me[1], "mine")
	me[1].add_child(_button("PUT AWAY EVERYTHING FOR SALE", 18, put_away))
	cols.add_child(me[0])
	var box := _panel("The stash", 1.0)
	_labels["his money"] = box[2]
	_list(box[1], "his")
	box[1].add_child(_button("LEAVE", 20, close))
	cols.add_child(box[0])

func _face(v: Control, what: String) -> void:
	var t := icon(what)
	if t == null:
		return
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.custom_minimum_size = Vector2(0, 114)
	r.clip_contents = true
	var portrait := ShaderMaterial.new()
	portrait.shader = Shader.new()
	portrait.shader.code = """shader_type canvas_item;
void fragment() {
	vec4 p = texture(TEXTURE, UV);
	float key = 1.0 - smoothstep(0.32, 0.65, UV.x);
	vec3 lit = mix(p.rgb, vec3(dot(p.rgb, vec3(.3,.6,.1))), .26);
	lit *= mix(vec3(.38,.42,.45), vec3(.95,.83,.65), key);
	float grain = fract(sin(dot(floor(FRAGCOORD.xy),vec2(12.99,78.23)))*4375.5);
	vec3 plate = vec3(.20,.18,.13) * (1.0 - smoothstep(.02,.48,abs(UV.x-.5)));
	COLOR = vec4(mix(plate,lit,p.a) + (grain-.5)*.045,1.);
}"""
	r.material = portrait
	v.add_child(r)

func _button(t: String, px: int, f: Callable) -> Button:
	var b := Button.new()
	b.text = tr(t)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 50
	b.add_theme_font_override("font", PropUi.font("stencil"))
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_stylebox_override("normal", box(Color(0.16, 0.15, 0.12, 0.9), Color(METAL, 0.6), 2, 6))
	b.add_theme_stylebox_override("hover", box(Color(0.30, 0.26, 0.16, 0.95), PropUi.AMBER, 2, 6))
	b.add_theme_stylebox_override("pressed", box(Color(0.10, 0.09, 0.07, 1), PropUi.AMBER, 2, 6))
	b.add_theme_stylebox_override("disabled", box(Color(0.09, 0.09, 0.08, 0.8), Color(METAL, 0.2), 2, 6))
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, BONE)
	b.add_theme_color_override("font_disabled_color", Color(DIM, 0.5))
	b.pressed.connect(f, CONNECT_DEFERRED)
	b.mouse_entered.connect(func() -> void: Sfx.ui("pda_tick", -26.0))
	return b

# ------------------------------------------------------------ what is where
func _piles(key: String) -> Dictionary:
	match key:
		"give": return give
		"take": return take
	var from: Dictionary = Items.mine() if key == "mine" else (Game.stash if stashing else Game.stock)
	var off: Dictionary = {} if stashing else (give if key == "mine" else take)
	var out := {}
	for id in from:
		if trading and key == "mine" and Items.kind(id) == "quest":
			continue                     # not for sale
		var n: int = int(from[id]) - int(off.get(id, 0))
		if n > 0:
			out[id] = n
	return out

func _fill() -> void:
	if _root == null:
		return
	for key in _lists:
		var d: Dictionary = _piles(key)
		var l: Control = _lists[key]
		for c in l.get_children():
			l.remove_child(c)
			c.queue_free()
		var ids := d.keys()
		ids.sort_custom(func(a, b):
			var x := ORDER.find(Items.kind(a))
			var y := ORDER.find(Items.kind(b))
			return x < y if x != y else Items.price(a, false) > Items.price(b, false))
		for id in ids:
			var c := Cell.new()
			c.bag = self
			c.id = id
			c.n = d[id]
			c.key = key
			l.add_child(c)
	_labels["money"].text = Credit.text(Game.money)
	_weigh()
	if trading:
		var g := Items.worth(give, true)
		var t := Items.worth(take, false)
		_labels["his money"].text = Credit.text(Game.trader_money)
		_labels["his money"].get_meta("badge").visible = true
		_labels["give"].text = "%d" % g
		_labels["take"].text = "%d" % t
		_labels["Selling"].text = "+" + Credit.text(g)
		_labels["Buying"].text = "−" + Credit.text(t)
		_labels["Change"].text = "%+d %s" % [g - t, Credit.SIGN]
		_labels["Remaining"].text = Credit.text(Game.money + g - t)
		_labels["Remaining"].add_theme_color_override("font_color", BAD if Game.money + g < t else PropUi.AMBER)
		var b: Label = _labels["balance"]
		var why := _why_not()
		_deal.disabled = why != "" or give.is_empty() and take.is_empty()
		b.add_theme_color_override("font_color", BAD if why != "" else (BONE if t == g else (PropUi.AMBER if t > g else GOOD)))
		if why != "":
			b.text = why
		elif give.is_empty() and take.is_empty():
			b.text = tr("Nothing on the table yet")
		elif t > g:
			b.text = tr("You pay %s") % Credit.text(t - g)
		elif g > t:
			b.text = tr("Kuzmich pays %s") % Credit.text(g - t)
		else:
			b.text = tr("An even trade")
	elif stashing:
		var kg := 0.0
		for id in Game.stash:
			kg += Items.weight(id) * int(Game.stash[id])
		_labels["his money"].text = tr("%.1f kg") % kg
		_labels["his money"].get_meta("badge").visible = false
	else:
		for c in _labels["slots"].get_children():
			if c is SlotBox or c is PickBox:
				c.queue_redraw()
		_labels["suit"].queue_redraw()
		_labels["belt"].queue_redraw()
	point("")

## "kg carried / 60", amber past 30, red past 50.
func _weigh() -> void:
	if not _labels.has("kg"):
		return
	var kg := Items.carried()
	_labels["gauge"].queue_redraw()
	var l: Label = _labels["kg"]
	l.text = tr("%.1f / %d kg") % [kg, int(Items.CARRY_MAX)]
	l.add_theme_color_override("font_color", BAD if kg > Items.CARRY_HEAVY else (PropUi.AMBER if kg > Items.CARRY_EASY else BONE))

## How many of these still fit in the pack (for anything that picks things up).
static func room(id: String, n := 1) -> int:
	var w := Items.weight(id)
	if w <= 0.0:
		return n
	return clampi(floori((Items.CARRY_MAX - Items.carried()) / w + 0.0001), 0, n)

func _why_not() -> String:
	var after := Items.carried()
	for id in take:
		after += Items.weight(id) * int(take[id])
	for id in give:
		after -= Items.weight(id) * int(give[id])
	if after > Items.CARRY_MAX and after > Items.carried():
		return tr("Too heavy to carry")
	for id in take:
		if Items.kind(id) == "gun" and Game.guns.has(Items.rest(id)):
			return tr("You already carry one of those")
	var diff := Items.worth(take, false) - Items.worth(give, true)
	if diff > Game.money:
		return tr("You are %s short") % Credit.text(diff - Game.money)
	if -diff > Game.trader_money:
		return tr("Kuzmich can't pay that much")
	return ""

## A click on something, or it was dragged: move it to the other side.
func move(id: String, key: String, n: int) -> void:
	if stashing:
		_stash_move(id, key, n)
		return
	if not trading:
		return
	var pile: Dictionary = give if key in ["mine", "give"] else take
	var back := key in ["give", "take"]
	n = mini(n, int(_piles(key).get(id, 0)))
	if n <= 0:
		return
	pile[id] = int(pile.get(id, 0)) + (-n if back else n)
	if pile[id] <= 0:
		pile.erase(id)
	Sfx.ui({"ammo": "get_ammo", "gun": "gun_up"}.get(Items.kind(id), "get_item"), -13.0)
	_fill()

## Every mutant part you carry onto the table.
func offer_parts() -> void:
	for id in _piles("mine"):
		if Items.kind(id) == "part" and not _wanted_for_job(id):
			move(id, "mine", 9999)

## Parts, finds and spare artifacts into the locker; what you use, wear or owe somebody stays.
func put_away() -> void:
	for id in _piles("mine"):
		if Items.HEALS.has(id) or Items.RADS.has(id) or _wanted_for_job(id):
			continue
		if Items.kind(id) in ["part", "thing"]:
			_stash_move(id, "mine", 9999)
		elif Items.kind(id) == "art":
			_stash_move(id, "mine", Items.count(id) - Items.worn(Items.rest(id)))

## Somebody is waiting for this.
func _wanted_for_job(id: String) -> bool:
	var feats = get_tree().current_scene.get("features")
	var jobs = feats.get("Jobs") if feats is Dictionary else null
	if jobs == null:
		return false
	for j in jobs.active:
		var need: Dictionary = j.get("need", {})
		if need.has(id) or Items.kind(id) == "art" and need.has("art:*"):
			return true
	return false

## The stash: a click or a drag puts it on the other side at once.
func _stash_move(id: String, key: String, n: int) -> void:
	n = mini(n, int(_piles(key).get(id, 0)))
	if n <= 0:
		return
	if Items.kind(id) == "quest":
		Game.notify.emit("That one stays with you.")
		Sfx.ui("pda_deny", -12.0)
		return
	if key == "mine":
		Items.give(id, -n)
		Game.stash[id] = int(Game.stash.get(id, 0)) + n
	else:
		if Items.kind(id) == "gun" and Game.guns.has(Items.rest(id)):
			Game.notify.emit("You already carry one of those.")
			Sfx.ui("pda_deny", -12.0)
			return
		n = room(id, n)
		if n <= 0:
			Game.notify.emit("Too heavy. Leave something.")
			Sfx.ui("pda_deny", -12.0)
			return
		var found := Game.artifacts_found           # (taking one back is not finding it)
		Items.give(id, n)
		Game.artifacts_found = found
		if Items.kind(id) == "gun":
			Game.guns[Items.rest(id)] = 0           # its rounds stayed with you when you put it away
		Game.stash[id] = int(Game.stash.get(id, 0)) - n
		if Game.stash[id] <= 0:
			Game.stash.erase(id)
	Sfx.ui({"ammo": "get_ammo", "gun": "gun_up"}.get(Items.kind(id), "get_item"), -13.0)
	if Game.player:
		Game.player.recheck()
	_fill()

func can_drop(d, key: String) -> bool:
	if stashing:
		return typeof(d) == TYPE_DICTIONARY and {"mine": "his", "his": "mine"}.get(d.get("key", ""), "") == key
	return trading and typeof(d) == TYPE_DICTIONARY and {"mine": "give", "give": "mine", "his": "take", "take": "his"}.get(d.get("key", ""), "") == key

func deal() -> void:
	if _why_not() != "" or give.is_empty() and take.is_empty():
		return
	var diff := Items.worth(take, false) - Items.worth(give, true)
	var said: Array[String] = []
	for id in give:
		said.append("sold %s" % _some(id, give[id]))
		Items.give(id, -int(give[id]))
		Game.stock[id] = int(Game.stock.get(id, 0)) + int(give[id])
	for id in take:
		said.append("bought %s" % _some(id, take[id]))
		Items.give(id, take[id])
		Game.stock[id] = int(Game.stock.get(id, 0)) - int(take[id])
		if Game.stock[id] <= 0:
			Game.stock.erase(id)
	Game.money -= diff
	Game.trader_money += diff
	Blackbox.note("trade", {"give": give.duplicate(), "take": take.duplicate(), "paid": diff, "money": Game.money})
	Sfx.ui("stamp", -8.0)
	if diff != 0:
		Sfx.ui("get_money", -6.0)
	give.clear()
	take.clear()
	if Game.player:
		Game.player.recheck()
	dealt.emit(", ".join(said))
	_fill()

func _some(id: String, n: int) -> String:
	var t := Items.title(id)
	return t if n == 1 else "%d x %s" % [n, t]

## In the backpack: a gun into your hands, a medkit into you. A right click on
## something for H or X (medkit, food, anti-rad, vodka) makes it the one the key uses.
func use(id: String, second: bool) -> void:
	if trading or stashing:
		return
	if Items.kind(id) == "gun":
		equip(Items.rest(id), 1 if second else 0)
	elif Items.kind(id) == "suit":
		wear(Items.rest(id))
	elif Items.kind(id) == "art":
		if Items.wear_art(Items.rest(id)):
			Sfx.ui("cloth", -10.0)
		else:
			Game.notify.emit("No free place on the belt")
			Sfx.ui("pda_deny", -12.0)
	elif (Items.HEALS.has(id) or Items.RADS.has(id)) and second:
		choose(id)
	elif Items.HEALS.has(id):
		var was: String = Game.heal_pick
		Game.heal_pick = id                  # this one, now
		var ok: bool = Game.player.use_medkit()
		Game.heal_pick = was
		if ok and id == "medkit":
			close()
			return
		if not ok:
			Sfx.ui("pda_deny", -12.0)
	elif Items.RADS.has(id):
		var was: String = Game.rad_pick
		Game.rad_pick = id
		if not Game.player.use_antirad():
			Sfx.ui("pda_deny", -12.0)
		Game.rad_pick = was
	_fill()

## What H (or X) will use from now on.
func choose(id: String) -> void:
	if Items.HEALS.has(id):
		Game.heal_pick = id
	else:
		Game.rad_pick = id
	Sfx.ui("pda_tick", -14.0)
	_fill()

## Put on a suit from the backpack: the one you wore goes into the backpack.
func wear(k: String) -> void:
	if Items.count("suit:" + k) <= 0:
		return
	if Game.suit != "" and Items.weight("suit:" + Game.suit) - Items.weight("suit:" + k) > Items.CARRY_MAX - Items.carried():
		Game.notify.emit(tr("No room in the backpack for the %s.") % Items.title("suit:" + Game.suit))
		Sfx.ui("pda_deny", -12.0)
		return
	Items.give("suit:" + k, -1)
	if Game.suit != "":
		Items.give("suit:" + Game.suit, 1)
	Game.suit = k
	Blackbox.note("suit", {"on": k})
	Sfx.ui("cloth", -8.0)
	if Game.player:
		Game.player.recheck()
	_fill()
	point("suit:" + k)

## Take the suit off, into the backpack.
func strip() -> void:
	if Game.suit == "":
		return
	if room("suit:" + Game.suit) < 1:
		Game.notify.emit("No room in the backpack for it.")
		Sfx.ui("pda_deny", -12.0)
		return
	Items.give("suit:" + Game.suit, 1)
	Blackbox.note("suit", {"off": Game.suit})
	Game.suit = ""
	Sfx.ui("cloth", -10.0)
	if Game.player:
		Game.player.recheck()
	_fill()

## Into place 1 (the main gun), 2 or 3. Pistols only go in 3, and only pistols.
func equip(gun: String, slot: int) -> void:
	var long: bool = Guns.of(gun).get("long", false)
	if not long:
		slot = 2
	elif slot == 2:
		slot = 0
	var was := Game.slots.find(gun)
	if was >= 0 and was != slot:
		Game.slots[was] = Game.slots[slot]          # they change places
	Game.slots[slot] = gun
	Sfx.ui("gun_up", -10.0)
	Game.player.recheck()
	Game.player.take(gun)
	_fill()

# ------------------------------------------------------------ what it is
func point(id: String) -> void:
	for c in _info.get_children():
		_info.remove_child(c)
		c.queue_free()
	if id == "":
		var hint := tr("Click puts one thing (or one box of rounds) on the other side; Shift + click moves all of it. You can also drag.\nNo one touches what is in here but you. Story things can't be left.") if stashing else tr("Click puts one thing (or one box of rounds) on the table; Shift + click puts all of it. You can also drag.\nHe buys guns and rounds for about half of what he asks. Mutant parts he takes at full price.") if trading else tr("Left click a rifle: it becomes your main gun, the one every other is weighed against. Right click: your second. A pistol goes in place 3. Click a suit to put it on; click the one you wear to take it off. Or drag.\nIn the field: 1, 2, 3, the knife on 4, Q or the wheel to change over. Click a medkit, food, an anti-rad or vodka to use it; right click it to put it on H or X. Click an artifact to wear it on your belt.")
		var l := PropUi.label(hint, "mono", 21, DIM, 100)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_info.add_child(l)
		return
	var gun := Items.kind(id) == "gun"
	var t := icon(id.replace("suit:", "body:")) if Items.kind(id) == "suit" else icon(id)
	if t:
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = Vector2(290 if gun else 130, 130)
		_info.add_child(r)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(PropUi.label(Items.title(id).to_upper(), "stencil", 27, BONE))
	v.add_child(PropUi.label(Items.about(id), "mono", 20, Color(BONE, 0.75), 100))
	var lot := Items.lot(id)
	var pr: PackedStringArray = []
	var kg := Items.weight(id) * lot
	if stashing:
		v.add_child(PropUi.label(tr("%.2f kg each") % kg if lot == 1 else tr("%.2f kg for %d") % [kg, lot], "mono", 20, PropUi.AMBER))
	else:
		if Items.kind(id) not in ["up", "def", "quest"]:
			pr.append(tr("Kuzmich gives %d") % int(Items.price(id, true) * lot))
		if trading and Items.kind(id) != "quest":
			pr.append(tr("Kuzmich asks %d") % ceili(Items.price(id, false) * lot))
		var txt := "  /  ".join(pr) + (" " + tr("%s for %d") % [Credit.SIGN, lot] if lot > 1 else " " + Credit.SIGN) if not pr.is_empty() else tr("Not for sale")
		if kg > 0.0:
			txt += "    " + tr("%.2f kg") % kg
		v.add_child(PropUi.label(txt, "mono", 20, PropUi.AMBER))
	_info.add_child(v)
	if gun:
		var name := Items.rest(id)
		var g := Guns.of(name)
		var bars := Bars.new()
		bars.custom_minimum_size = Vector2(470, 130)
		bars.rows = stats(name)
		var main: String = Game.slots[0]
		if main != "" and main != name:             # weighed against your main gun
			bars.base = stats(main)
			bars.base_name = Guns.title(main)
		bars.foot = "%s    %s%s" % [tr(g["cal"]), tr("holds %d") % Guns.mag(name), "    " + tr("silent") if g.get("quiet", false) else ""]
		_info.add_child(bars)
	elif Items.kind(id) == "suit":
		var k := Items.rest(id)
		var bars := Bars.new()
		bars.custom_minimum_size = Vector2(470, 130)
		bars.rows = suit_stats(k)
		if Game.suit != "" and Game.suit != k:        # weighed against the one you wear
			bars.base = suit_stats(Game.suit)
			bars.base_name = Items.title("suit:" + Game.suit)
		bars.foot = tr("prot. %d %%  rad %d %%") % [roundi(bars.rows[0][1] * 100.0), roundi(bars.rows[1][1] * 100.0)] + ("    " + tr("worn now") if Game.suit == k else "")
		_info.add_child(bars)

## A suit's two bars, each 0…1: how much less a blow hurts, how much less radiation gets in.
static func suit_stats(k: String) -> Array:
	var d: Array = Items.SUITS[k]
	return [["Protection", float(d[2])], ["Radiation", float(d[3])]]

## A gun's four bars, each 0…1: [name, share].
static func stats(gun: String) -> Array:
	var g := Guns.of(gun)
	return [["Damage", clampf(float(g["dmg"]) * int(g.get("pellets", 1)) / 190.0, 0.05, 1.0)], ["Rate of fire", clampf(0.075 / float(g["cd"]), 0.04, 1.0)],
		["Accuracy", clampf(1.0 - (float(g["hip"]) + float(g.get("spread", 0.0)) + float(g["bloom"]) * 2.0 - (0.02 if g.has("pierce") else 0.0)) / 0.075, 0.08, 1.0)],
		["Steadiness", clampf(1.0 - float(g["kick"]) / 0.09, 0.05, 1.0)]]

# ------------------------------------------------------------ its parts
class LoadGauge extends Control:
	func _draw() -> void:
		var kg := Items.carried()
		var start := 0.0
		for band in [[Items.CARRY_EASY, Bag.GOOD, "Slow"], [Items.CARRY_HEAVY, PropUi.AMBER, "Walk"], [Items.CARRY_MAX, Bag.BAD, "Full"]]:
			var end: float = band[0]
			var scale_x := size.x / Items.CARRY_MAX
			var width := (end - start) * scale_x - 2
			draw_rect(Rect2(start * scale_x, 0, width, 5), Color(band[1], 0.28))
			draw_rect(Rect2(start * scale_x, 0, width * clampf((kg - start) / (end - start), 0, 1), 5), band[1])
			draw_string(PropUi.font("sign"), Vector2(start * scale_x, 23), "%s %d" % [tr(band[2]), end], HORIZONTAL_ALIGNMENT_RIGHT, width, 14, Bag.DIM)
			start = end

class Plate extends PanelContainer:
	var _tex: Texture2D
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		clip_contents = true
		_tex = Game.tex("res://assets/tex/Rust009_Color.jpg")
		add_theme_stylebox_override("panel", Bag.box(Color(0.05, 0.05, 0.045, 0.93), Color(0, 0, 0, 0), 0, 14))
	func _draw() -> void:
		draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), true, Color(0.30, 0.28, 0.25, 0.34))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.9), false, 4.0)
		draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), Color(Bag.METAL, 0.45), false, 1.0)
		draw_line(Vector2(4, 4), Vector2(size.x - 4, 4), Color(1, 1, 0.9, 0.16), 1.0)
		for p in [Vector2(9, 9), Vector2(size.x - 9, 9), Vector2(9, size.y - 9), size - Vector2(9, 9)]:
			draw_circle(p, 3.6, Color(0, 0, 0, 0.8), true, -1.0, true)
			draw_circle(p, 2.6, Color(0.42, 0.39, 0.32), true, -1.0, true)

## A grid of cells, each put in the first free place, row by row: a gun takes two
## places side by side, a suit two one over the other, everything else one.
class Drop extends Container:
	const GAP := 6.0
	var bag: Bag
	var key := ""
	var _h := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _get_minimum_size() -> Vector2:
		return Vector2(Bag.CELL * 2.0 + GAP, _h)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			_pack()
	func _pack() -> void:
		var cols := maxi(2, floori((size.x + GAP) / (Bag.CELL + GAP)))
		var taken := {}                      # Vector2i(col, row) -> true
		var rows := 0
		for c in get_children():
			if not c is Control or not c.visible:
				continue
			var w := 2 if c.custom_minimum_size.x > Bag.CELL * 1.5 else 1
			var h := 2 if c.custom_minimum_size.y > Bag.CELL * 1.5 else 1
			var at := Vector2i(-1, -1)
			var r := 0
			while at.x < 0:
				for x in cols - w + 1:
					var free := true
					for dx in w:
						for dy in h:
							if taken.has(Vector2i(x + dx, r + dy)):
								free = false
					if free:
						at = Vector2i(x, r)
						break
				r += 1
			for dx in w:
				for dy in h:
					taken[Vector2i(at.x + dx, at.y + dy)] = true
			rows = maxi(rows, at.y + h)
			fit_child_in_rect(c, Rect2(Vector2(at) * (Bag.CELL + GAP), c.custom_minimum_size))
		var h_now := maxf(0.0, rows * (Bag.CELL + GAP) - GAP)
		if not is_equal_approx(h_now, _h):
			_h = h_now
			update_minimum_size()
	func _can_drop_data(_at: Vector2, d) -> bool:
		return bag.can_drop(d, key)
	func _drop_data(_at: Vector2, d) -> void:
		bag.move.call_deferred(d["id"], d["key"], d["n"])

class Cell extends Control:
	var bag: Bag
	var id := ""
	var n := 1
	var key := ""
	var _on := false
	func _ready() -> void:
		var gun := Items.kind(id) == "gun"
		var tall := Items.kind(id) == "suit"
		custom_minimum_size = Vector2(Bag.CELL * (2.0 if gun else 1.0) + (6.0 if gun else 0.0), Bag.CELL * (2.0 if tall else 1.0) + (6.0 if tall else 0.0))
		mouse_filter = Control.MOUSE_FILTER_STOP if key != "" else Control.MOUSE_FILTER_IGNORE
		mouse_entered.connect(func() -> void:
			_on = true
			bag.point(id)
			Sfx.ui("pda_tick", -28.0)
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_on = false
			queue_redraw())
	func lot() -> int:
		return n if Input.is_key_pressed(KEY_SHIFT) else mini(n, Items.lot(id))
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and Rect2(Vector2.ZERO, size).has_point(e.position):
			accept_event()
			if bag.trading or bag.stashing:
				bag.move.call_deferred(id, key, n if e.shift_pressed else lot())
			else:
				bag.use.call_deferred(id, e.button_index == MOUSE_BUTTON_RIGHT)
	func _get_drag_data(_at: Vector2) -> Variant:
		var c := Cell.new()
		c.bag = bag
		c.id = id
		c.n = lot()
		c.size = size
		c.position = -size * 0.5
		c.modulate.a = 0.8
		var holder := Control.new()
		holder.add_child(c)
		set_drag_preview(holder)
		return {"id": id, "key": key, "n": lot()}
	# something dropped on a cell is dropped on the list it's in
	func _can_drop_data(_at: Vector2, d) -> bool:
		return bag.can_drop(d, key)
	func _drop_data(_at: Vector2, d) -> void:
		bag.move.call_deferred(d["id"], d["key"], d["n"])
	func _draw() -> void:
		var kind := Items.kind(id)
		var tone: Color = {"gun": Color(0.15, 0.14, 0.11), "ammo": Color(0.12, 0.13, 0.10), "medkit": Color(0.17, 0.10, 0.09), "part": Color(0.16, 0.08, 0.08), "up": Color(0.10, 0.12, 0.15), "suit": Color(0.10, 0.13, 0.11), "def": Color(0.10, 0.12, 0.15), "art": Color(0.08, 0.14, 0.15), "quest": Color(0.17, 0.13, 0.07)}.get(kind, Color(0.12, 0.12, 0.11))
		draw_rect(Rect2(Vector2.ZERO, size), Color(tone * (1.7 if _on else 1.0), 0.92))
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), PropUi.AMBER if _on else Color(Bag.METAL, 0.28), false, 2.0 if _on else 1.0)
		var t := Bag.icon(id.replace("suit:", "body:") if kind == "suit" else id)       # a suit: all of him, head to foot
		var f := PropUi.font("mono")
		if t:
			var ts := t.get_size()
			var k := minf((size.x - 16.0) / ts.x, (size.y - 18.0) / ts.y)
			draw_texture_rect(t, Rect2((size - ts * k) * 0.5, ts * k), false, Color(1.12, 1.10, 1.04) if kind == "part" else Color.WHITE)
		else:
			draw_multiline_string(f, Vector2(6, 26), Items.title(id), HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, 16, 3, Bag.BONE)
		if kind == "ammo":
			_small(tr(Items.rest(id)), Vector2(6, 17), Bag.BONE, 15)
		if kind == "art" and key == "mine" and Items.worn(Items.rest(id)) > 0:
			_small(tr("WORN"), Vector2(6, 16), PropUi.AMBER, 14, "sign")
		if kind == "gun" and key == "mine" and Items.rest(id) in Game.slots:
			draw_rect(Rect2(1, 1, 56, 20), Color("45341c"))
			_small(tr("EQP %d") % (Game.slots.find(Items.rest(id)) + 1), Vector2(6, 16), PropUi.AMBER, 14, "sign")
		if n > 1:
			var w := f.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			_small(str(n), Vector2(size.x - w - 6, size.y - 7), Color.WHITE, 19)
	func _small(t: String, at: Vector2, c: Color, px: int, face := "mono") -> void:
		var f := PropUi.font(face)
		draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.9))
		draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

class SlotBox extends Control:
	var bag: Bag
	var slot := 0
	func _ready() -> void:
		mouse_entered.connect(func() -> void:
			if slot < 3 and Game.slots[slot] != "":
				bag.point("gun:" + Game.slots[slot]))
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Game.player.take(Game.slots[slot] if slot < 3 else "knife")
			bag._fill.call_deferred()
	func _can_drop_data(_at: Vector2, d) -> bool:
		if slot >= 3 or typeof(d) != TYPE_DICTIONARY or Items.kind(d["id"]) != "gun":
			return false
		return Guns.of(Items.rest(d["id"])).get("long", false) == (slot < 2)
	func _drop_data(_at: Vector2, d) -> void:
		bag.equip.call_deferred(Items.rest(d["id"]), slot)
	func _draw() -> void:
		var g: String = Game.slots[slot] if slot < 3 else "knife"
		var held: bool = Game.player != null and Game.player.weapon == g and g != ""
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.105, 0.09, 0.9))
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), PropUi.AMBER if held else Color(Bag.METAL, 0.35), false, 2.0)
		var f := PropUi.font("mono")
		draw_string(f, Vector2(12, 28), "%d   %s" % [slot + 1, [tr("MAIN GUN"), tr("SECOND GUN"), tr("PISTOL"), tr("KNIFE")][slot]], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Bag.DIM)
		if held:
			draw_string(f, Vector2(0, 28), tr("IN HAND"), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12, 18, PropUi.AMBER)
		if g == "":
			draw_string(f, Vector2(0, size.y * 0.5 + 8), tr("drag a pistol here") if slot == 2 else tr("drag a rifle here"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(Bag.DIM, 0.6))
			return
		var t := Bag.icon("gun:" + g)
		if t:                          # as large as the place allows (the pictures have room around them)
			var ts := t.get_size()
			var k := minf(size.x * 0.6 / ts.x, (size.y - 20.0) / ts.y)
			draw_texture_rect(t, Rect2((size - ts * k) * 0.5 + Vector2(0, 2), ts * k), false)
		if slot < 3:
			draw_string(PropUi.font("stencil"), Vector2(12, size.y - 14), Guns.title(g), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Bag.BONE)
		if slot < 3:
			draw_string(f, Vector2(0, size.y - 14), "%d / %d" % [Game.guns[g], Items.count("ammo:" + str(Guns.of(g)["cal"]))], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12, 22, PropUi.AMBER)

## The suit you wear, head to foot, and what it keeps out. Click to take it off; drop a suit on it to put that on.
class SuitBox extends Control:
	var bag: Bag
	func _ready() -> void:
		mouse_entered.connect(func() -> void:
			if Game.suit != "":
				bag.point("suit:" + Game.suit))
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			bag.strip.call_deferred()
	func _can_drop_data(_at: Vector2, d) -> bool:
		return typeof(d) == TYPE_DICTIONARY and d.get("key", "") == "mine" and Items.kind(d["id"]) == "suit"
	func _drop_data(_at: Vector2, d) -> void:
		bag.wear.call_deferred(Items.rest(d["id"]))
	func _draw() -> void:
		var f := PropUi.font("mono")
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.105, 0.09, 0.9))
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Color(Bag.METAL, 0.35), false, 2.0)
		if Game.suit == "":
			draw_string(f, Vector2(0, size.y * 0.45), tr("nothing but a shirt"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(Bag.DIM, 0.8))
			draw_string(f, Vector2(0, size.y * 0.45 + 30), tr("drag a suit here"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color(Bag.DIM, 0.6))
			return
		var foot := 150.0                   # room under the figure for the name and the bars
		var t := Bag.icon("body:" + Game.suit)
		if t:
			var ts := t.get_size()
			var k := minf((size.x - 24.0) / ts.x, (size.y - foot - 14.0) / ts.y)
			draw_texture_rect(t, Rect2(Vector2((size.x - ts.x * k) * 0.5, 10.0), ts * k), false)
		var y := size.y - foot + 22.0
		draw_string(PropUi.font("stencil"), Vector2(14, y), Items.title("suit:" + Game.suit), HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, 22, Bag.BONE)
		var rows := Bag.suit_stats(Game.suit)
		for i in rows.size():
			var by := y + 34.0 + i * 44.0
			var v := float(rows[i][1])
			draw_string(f, Vector2(14, by), tr(str(rows[i][0])).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Bag.DIM)
			draw_string(f, Vector2(0, by), "%d %%" % roundi(v * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14, 18, PropUi.AMBER)
			draw_rect(Rect2(14, by + 8, size.x - 28, 9), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(15, by + 9, (size.x - 30) * v, 7), Color(Bag.GOOD, 0.85))

## The artifacts on your belt. Click one to take it off; places without a container are barred.
class BeltBox extends Control:
	var bag: Bag
	func _init() -> void:
		custom_minimum_size.y = 74
	func _cell(i: int) -> Rect2:
		var w := (size.x - 12.0) / 3.0
		return Rect2(i * (w + 6.0), 0, w, size.y)
	func _at(p: Vector2) -> int:
		for i in 3:
			if _cell(i).has_point(p):
				return i
		return -1
	func _gui_input(e: InputEvent) -> void:
		var i := _at(e.position) if e is InputEventMouse else -1
		if i < 0 or i >= Game.belt.size():
			return
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			Game.belt.remove_at(i)
			Sfx.ui("cloth", -12.0)
			bag._fill.call_deferred()
		elif e is InputEventMouseMotion:
			bag.point("art:" + Game.belt[i])
	func _can_drop_data(_p: Vector2, d) -> bool:
		return typeof(d) == TYPE_DICTIONARY and d.get("key", "") == "mine" and Items.kind(d["id"]) == "art" and Game.belt.size() < Items.belt_size()
	func _drop_data(_p: Vector2, d) -> void:
		bag.use.call_deferred(d["id"], false)
	func _draw() -> void:
		for i in 3:
			var r := _cell(i)
			var open := i < Items.belt_size()
			draw_rect(r, Color(0.08, 0.14, 0.15, 0.9) if open else Color(0, 0, 0, 0.35))
			draw_rect(r.grow(-1.0), PropUi.AMBER if i < Game.belt.size() else Color(Bag.METAL, 0.35 if open else 0.15), false, 2.0)
			if not open:
				draw_line(r.position + Vector2(8, 8), r.end - Vector2(8, 8), Color(Bag.METAL, 0.18), 2.0, true)
				draw_line(Vector2(r.end.x - 8, r.position.y + 8), Vector2(r.position.x + 8, r.end.y - 8), Color(Bag.METAL, 0.18), 2.0, true)
			elif i < Game.belt.size():
				var t := Bag.icon("art:" + Game.belt[i])
				if t:
					var k := minf((r.size.x - 10.0) / t.get_size().x, (r.size.y - 10.0) / t.get_size().y)
					draw_texture_rect(t, Rect2(r.get_center() - t.get_size() * k * 0.5, t.get_size() * k), false)

## What H (or X) uses: two choices side by side, the chosen one lit. Click to choose.
class PickBox extends Control:
	var bag: Bag
	var heal := true
	func _ready() -> void:
		custom_minimum_size.y = 76
	func _ids() -> Array:
		return (Items.HEALS if heal else Items.RADS).keys()
	func _half(x: float) -> int:
		return 0 if x < 44.0 + (size.x - 44.0) * 0.5 else 1
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.position.x > 44.0:
			bag.choose(_ids()[_half(e.position.x)])
		elif e is InputEventMouseMotion:
			bag.point(_ids()[_half(e.position.x)])
	func _draw() -> void:
		var f := PropUi.font("mono")
		var chosen: String = Game.heal_pick if heal else Game.rad_pick
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.105, 0.09, 0.9))
		var key := Game.key_name("medkit" if heal else "antirad")
		var kr := Rect2(8, size.y * 0.5 - 15, 30, 30)
		draw_rect(kr, PropUi.AMBER, false, 2.0)
		draw_string(f, kr.position + Vector2(0, 22), key, HORIZONTAL_ALIGNMENT_CENTER, 30, 21, PropUi.AMBER)
		var w := (size.x - 50.0) * 0.5
		var ids := _ids()
		for i in 2:
			var id: String = ids[i]
			var r := Rect2(46.0 + i * w, 4, w - 4, size.y - 8)
			var on := id == chosen
			var n := Items.count(id)
			draw_rect(r, Color(0.2, 0.17, 0.1, 0.9) if on else Color(0, 0, 0, 0.25))
			draw_rect(r, PropUi.AMBER if on else Color(Bag.METAL, 0.3), false, 2.0 if on else 1.0)
			var t := Bag.icon(id)
			if t:
				var k := minf(46.0 / t.get_size().x, 46.0 / t.get_size().y)
				draw_texture_rect(t, Rect2(r.position + Vector2(6, (r.size.y - t.get_size().y * k) * 0.5), t.get_size() * k), false, Color(1, 1, 1, 1.0 if n > 0 else 0.35))
			draw_string(f, r.position + Vector2(58, 28), Items.title(id), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 62, 17, Bag.BONE if on else Bag.DIM)
			draw_string(f, r.position + Vector2(58, 52), "x %d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PropUi.AMBER if on and n > 0 else Color(Bag.DIM, 0.8))

## The bars, and over them (when `base` is given) your main gun's: what this one has more of
## is bright green, what it has less of is a red stretch up to the main gun's mark.
class Bars extends Control:
	var rows: Array = []
	var base: Array = []
	var base_name := ""
	var foot := ""
	func _draw() -> void:
		var f := PropUi.font("mono")
		var full := size.x - 184.0
		for i in rows.size():
			var y := 20.0 + i * 25.0
			var v := float(rows[i][1])
			draw_string(f, Vector2(0, y), tr(rows[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Bag.DIM)
			draw_rect(Rect2(172, y - 13, size.x - 182, 13), Color(0, 0, 0, 0.6))
			if base.is_empty():
				draw_rect(Rect2(173, y - 12, full * v, 11), Color(Bag.GOOD, 0.85))
				continue
			var b := float(base[i][1])
			draw_rect(Rect2(173, y - 12, full * minf(v, b), 11), Color(Bag.GOOD, 0.55))
			if v > b + 0.005:                  # better than yours
				draw_rect(Rect2(173 + full * b, y - 12, full * (v - b), 11), Bag.GOOD)
			elif b > v + 0.005:                # worse: what you would lose
				draw_rect(Rect2(173 + full * v, y - 12, full * (b - v), 11), Color(Bag.BAD, 0.6))
			var mx := 173.0 + full * b         # your main gun's mark
			draw_rect(Rect2(mx - 1.5, y - 16, 3, 19), PropUi.AMBER)
		if not base.is_empty():
			draw_rect(Rect2(0, 103, 3, 14), PropUi.AMBER)
			draw_string(f, Vector2(9, 116), tr("your %s") % base_name, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5, 16, Color(PropUi.AMBER, 0.85))
		draw_string(f, Vector2(0 if base.is_empty() else size.x * 0.5, 124 if base.is_empty() else 116), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 19 if base.is_empty() else 16, PropUi.AMBER)
