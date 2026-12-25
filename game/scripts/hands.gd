class_name Hands
extends CanvasLayer
## What you hold up to look at: the PDA (the pause menu, your tasks, the map). It is a real
## model in a small world of its own, drawn over the game, so they never
## stick into walls. You lift it in your left hand (the rifleman's arms, posed once
## from the rifle's idle grip), and the game behind it goes soft.

var pda: PropUi
var cam: Camera3D
var arm: Node3D                  # your left arm, a child of the PDA: it holds the left end
var _vp: SubViewport
var _sun: DirectionalLight3D
var _env: Environment
var _up := ""
var lift := 0.0                  # 0 put away, 1 held up to read
var _blur: ColorRect
const UP_S := 0.42               # lifting it takes this long
const DOWN_S := 0.32             # and putting it away this long
# How the left hand holds it, in the PDA's space (x right, y up, z out of the screen): which way
# the fingers point from the wrist, which way the palm faces, where the middle of the palm is.
var grip_f := Vector3(0.15, 1.0, -0.55)
var grip_n := Vector3(1.0, 0.0, 0.6)
var grip_at := Vector3(-0.135, -0.02, -0.03)
const ARM_K := 0.75              # the rifleman's arms are drawn big for the gun view
var _map: Texture2D
var amber: Texture2D         # the same, for the corner of the screen

func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(1600, 900)
	add_child(_vp)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_CLEAR_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.85, 0.88, 0.95)
	we.environment = _env
	_vp.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42, 28, 0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 3.0
	_vp.add_child(_sun)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.02
	_vp.add_child(cam)
	_blur = ColorRect.new()          # under the PDA: everything drawn before this layer, the HUD too, goes soft
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/blur.gdshader")
	_blur.material = sm
	_blur.visible = false
	add_child(_blur)
	var pic := TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.texture = _vp.get_texture()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(pic)
	pda = PropUi.pda()
	_vp.add_child(pda)
	_make_arm()
	_pose(0.0)

## The rifleman's arms, standing still in the rifle's idle; only the left one is shown.
func _make_arm() -> void:
	var src: Node3D = (load("res://assets/m/fpsak.glb") as PackedScene).instantiate()
	arm = Node3D.new()
	arm.add_child(src)
	pda.add_child(arm)
	var sk: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	ap.play("Rig|AK_Idle")
	ap.seek(0.35, true)
	ap.pause()
	ap.active = false
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.begins_with("Arm_R_") or n.begins_with("IK_Hand_Cntrl_R_"):     # the right arm folds away to nothing
			sk.set_bone_pose_scale(i, Vector3.ONE * 0.001)
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.visible = g.get_aabb().size.x > 0.5          # the arms, not the rifle
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.extra_cull_margin = 2.0
	# stood up as the gun view stands it (ViewModel._stand): its forward -Z, its up +Y
	var up := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3.ZERO)
	src.transform = up * (src.global_transform.affine_inverse() * sk.global_transform).affine_inverse()
	# the left hand's own frame: x from the index knuckle to the little one, y from the wrist
	# to the knuckles, z out of the palm; at the middle of the palm
	var w := up * sk.get_bone_global_pose(sk.find_bone("Hand_L_016")).origin
	var i1 := up * sk.get_bone_global_pose(sk.find_bone("Bone_L.005_018")).origin
	var i4 := up * sk.get_bone_global_pose(sk.find_bone("Bone_L.017_030")).origin
	var k := (i1 + i4) * 0.5
	var x := (i4 - i1).normalized()
	var y := (k - w).slide(x).normalized()
	_palm = Transform3D(Basis(x, y, x.cross(y)), w.lerp(k, 0.5))
	_hold()

var _palm := Transform3D()       # the left hand's frame, in the stood-up arms' space

func _hold() -> void:
	var n := grip_n.normalized()
	var y := grip_f.slide(n).normalized()
	var want := Transform3D(Basis(y.cross(n), y, n), grip_at)
	arm.transform = want * Transform3D(Basis.from_scale(Vector3.ONE * ARM_K), Vector3.ZERO) * _palm.affine_inverse()

## Held up: as close as fits the screen with a margin, a little right of the middle for the hand.
func _place_up() -> Transform3D:
	var half := tan(deg_to_rad(cam.fov * 0.5))
	var wide := half * float(_vp.size.x) / float(_vp.size.y)
	var d := maxf(0.14 / (2.0 * half), 0.28 / (2.0 * wide))
	return Transform3D(Basis.from_euler(Vector3(-0.03, 0.06, 0.02)), Vector3(0.024 * d / 0.25, -0.004, -d))

## Lifting it: from low at your left hip, the screen to the sky, up and round to your face.
func _pose(k: float) -> void:
	var up := _place_up()
	var e := 1.0 - pow(1.0 - k, 3.0)          # quick off the hip, slowing as it comes to your eyes (and back the same way)
	var low := Transform3D(Basis.from_euler(Vector3(-1.05, 0.45, 0.35)), up.origin + Vector3(-0.17, -0.3, 0.06))
	var b := low.basis.get_rotation_quaternion().slerp(up.basis.get_rotation_quaternion(), e)
	var o := low.origin.lerp(up.origin, e) + Vector3(-0.03, 0.0, 0.02) * sin(e * PI)      # a slight arc, out and in
	var t := Transform3D(Basis(b), o)
	if _art:                    # the artifact, not the hand, in the middle of the view, a little closer
		t.origin += Basis(b) * Vector3(0.07, -0.01, -0.03) * e
		# and the hand turns over as it comes up, palm to your eyes, the artifact lying in it
		var pivot := Transform3D(Basis(), grip_at)
		t = t * pivot * Transform3D(Basis(grip_f.normalized(), art_turn * e) * Basis(grip_n.normalized().cross(grip_f.normalized()).normalized(), art_tilt * e), Vector3.ZERO) * pivot.affine_inverse()
	pda.transform = t
	pda.visible = k > 0.001

## A found artifact, held up close in the left hand for a moment, then down to the pocket.
## `model`: its model as it lies in the world (centred, 0.28 m across).
func show_art(model: Node3D, col: Color) -> void:
	if _up == "pda":
		return
	_drop_art()
	_art = Node3D.new()
	_art.add_child(model.duplicate())
	_art.scale = Vector3.ONE * (art_size / 0.28)        # (the PDA, 28 cm, fills the view this close)
	var n := grip_n.normalized()                         # held in the hand's own frame: out of the palm, then up to the fingertips
	var fd := grip_f.slide(n).normalized()
	_art.position = grip_at + n * art_in + fd * 0.03 + n.cross(fd) * art_side
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 0.8
	l.omni_range = 1.2
	_art.add_child(l)
	pda.add_child(_art)
	_hidden.clear()
	for c in pda.get_children():                         # only the hand, not the PDA in it
		if c != arm and c != _art and c is Node3D and c.visible:
			c.visible = false
			_hidden.append(c)
	_art_t = 1.4
	_up = "art"
	Sfx.ui("cloth", -14.0)
	if Game.player and Game.player.gun.visible:          # the left hand is busy: the gun goes down for a moment
		Game.player.gun.visible = false
		_gun_back = true

var _gun_back := false
var art_turn := -1.6            # how far the hand turns over to show it (radians, round the fingers' line)
var art_tilt := 0.5             # and tips back towards you
var art_in := 0.06              # how far it lies out of the palm: in the curl of the fingers
var art_side := -0.03            # and across the palm (less than 0: towards the thumb), into the cup of the hand
var art_size := 0.065           # across, in metres

var _art: Node3D
var _art_t := 0.0                # seconds left looking at it
var _hidden: Array = []

func _drop_art() -> void:
	if _art:
		_art.queue_free()
		_art = null
	for c in _hidden:
		if is_instance_valid(c):
			c.visible = true
	_hidden.clear()
	if _up == "art":
		_up = ""
	if _gun_back and Game.player:
		Game.player.gun.visible = true
	_gun_back = false

func raise(what: String) -> void:
	if what == "pda" and _art:          # the PDA now: the artifact is already in the pocket
		_drop_art()
		lift = 0.0
	if what != _up:
		if what == "pda":
			Sfx.ui("cloth", -14.0)
			Sfx.ui("pda_on", -12.0)
		elif _up == "pda":
			Sfx.ui("pda_off", -12.0)
			Sfx.ui("cloth", -16.0)
	_up = what

func up() -> String:
	return _up

func _process(delta: float) -> void:
	var want := get_viewport().get_visible_rect().size
	if Vector2(_vp.size) != want and want.x > 64:
		_vp.size = Vector2i(want)
	var was := lift
	if _up == "art":
		_art_t -= delta
		if _art_t <= 0.0:
			_up = ""                    # and down it goes, into the pocket
	if _art:
		_art.rotate_y(delta * 0.9)
	var held := _up == "pda" or _up == "art"
	lift = move_toward(lift, 1.0 if held else 0.0, delta / (UP_S if held else DOWN_S))
	if lift != was or lift > 0.0:
		_pose(lift)
	if _art and lift <= 0.0 and _up != "art":
		_drop_art()
	_blur.visible = lift > 0.0 and _art == null
	(_blur.material as ShaderMaterial).set_shader_parameter("amount", smoothstep(0.0, 1.0, lift))
	# lit like the world outside
	var day := clampf(sin(clampf((Game.minutes - Game.DAWN) / (Game.DUSK - Game.DAWN), 0.0, 1.0) * PI) * 2.2, 0.0, 1.0)
	_sun.light_energy = lerpf(0.35, 0.85, day)
	_sun.light_color = Color(1.0, 0.82, 0.6).lerp(Color(1.0, 0.97, 0.92), day)
	_env.ambient_light_energy = lerpf(0.25, 0.42, day)

## A click or key for whatever is held up. True if it was used.
func feed(e: InputEvent) -> bool:
	if _up == "pda":
		return pda.feed(cam, e)
	return false

# ------------------------------------------------------------ what the PDA shows
func backdrop(root: Control) -> void:
	var b := Backdrop.new()
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(b)

## Two columns: left your guns, the kit and the upgrades; right the money, the outpost and the backpack.
func fill_me(box: Control) -> void:
	var cols := _columns(box, 2)
	var left: Control = cols[0]
	var right: Control = cols[1]
	for r in [_gun_row(0), _gun_row(1), _gun_row(2), [Game.key_name("medkit") + "  " + Items.title(Game.heal_pick).to_upper(), str(Items.count(Game.heal_pick))],
			[Game.key_name("antirad") + "  " + Items.title(Game.rad_pick).to_upper(), str(Items.count(Game.rad_pick))]]:
		_row(left, r[0], r[1])
	_sep(left)
	_row(left, tr("SUIT"), Items.title("suit:" + Game.suit) if Game.suit != "" else tr("none"))
	_row(left, tr("PROTECTION / RADIATION"), "%d %% / %d %%" % [roundi(Items.guard() * 100.0), roundi(Items.rad_guard() * 100.0)])
	var ups := {"mag": tr("Long magazine"), "fence": tr("Bunker door"), "belt": tr("Artifact container")}
	for k in ups:
		_row(left, ups[k], "%d / %d" % [int(Game.upg[k]), Items.UP_MAX[k]])
	for r in [[tr("MONEY"), Credit.text(Game.money)], [tr("BUNKER DOOR"), "%d %%" % int(100.0 * Game.base_hp / Game.base_hp_max())], [tr("KILLS"), str(Game.total_kills)]]:
		_row(right, r[0], r[1])
	_sep(right)
	right.add_child(PropUi.label(tr("IN THE BACKPACK (%s)   [I] TO OPEN IT") % Credit.text(Game.loot_value()), "mono", 26, Color(PropUi.GLOW, 0.65)))
	var scroll := _scroll(right)
	if Game.loot.is_empty():
		scroll.add_child(PropUi.label(tr("Nothing but dust."), "mono", 28, PropUi.GLOW))
	for k in Game.loot:
		_row(scroll, "%d x %s" % [Game.loot[k], Items.title(k)], Credit.text(int(Items.price(k, true) * int(Game.loot[k]))))

## Your rank, how far the next one is, and all you have done.
func fill_record(box: Control) -> void:
	var cols := _columns(box, 2)
	var left: Control = cols[0]
	var s := func(k: String) -> int: return int(Game.stats.get(k, 0.0))
	left.add_child(PropUi.label(tr("RANK"), "mono", 24, Color(PropUi.GLOW, 0.65)))
	left.add_child(PropUi.label(Rank.title().to_upper(), "stencil", 46, PropUi.BRIGHT))
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 18
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = Rank.share()
	bar.add_theme_stylebox_override("background", Bag.box(Color(PropUi.GLOW, 0.12), Color(PropUi.GLOW, 0.5), 1, 0))
	bar.add_theme_stylebox_override("fill", Bag.box(PropUi.GLOW, PropUi.GLOW, 0, 0))
	left.add_child(bar)
	var r := Rank.now()
	left.add_child(PropUi.label((tr("Next: %s, %d of %d points") % [Rank.title(r + 1), Rank.points(), int(Rank.ALL[r + 1][1])]) if r < Rank.ALL.size() - 1 else tr("Nobody in the Zone stands higher."), "mono", 22, PropUi.GLOW, 560))
	_row(left, tr("Kuzmich's prices"), "-%d %%" % roundi(Rank.discount() * 100.0))
	_sep(left)
	for e in [["Nights survived", "nights"], ["Emissions survived", "emissions"], ["Jobs done", "jobs"], ["Artifacts found", "arts"], ["Money earned", "earned"], ["Times knocked out", "deaths"]]:
		_row(left, tr(e[0]), str(s.call(e[1])))
	var right: Control = cols[1]
	_row(right, tr("KILLS"), str(s.call("kills")))
	for e in [["Dogs", "dog"], ["Husks", "husk"], ["Snorks", "snork"], ["Tushkanos", "tushkano"], ["Brutes", "brute"], ["Bloodsuckers", "bloodsucker"]]:
		_row(right, "   " + tr(e[0]), str(s.call("kill_" + e[1])))
	_sep(right)
	var shots: int = s.call("shots")
	_row(right, tr("Accuracy"), "%d %%" % roundi(100.0 * minf(1.0, s.call("hits") / float(maxi(1, shots)))))
	for e in [["Head shots", "heads"], ["Unseen knife strikes", "sneaked"]]:
		_row(right, tr(e[0]), str(s.call(e[1])))

## Side by side columns filling the box: the list of their VBoxes.
func _columns(box: Control, n: int, gap := 40.0) -> Array:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(gap))
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(h)
	var out := []
	for i in n:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.custom_minimum_size.x = (box.size.x - gap * (n - 1)) / n
		h.add_child(v)
		out.append(v)
	return out

## A scrolling list filling the rest of a column: the VBox to put things in.
func _scroll(col: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list

## One page for all your work: left the main story's missions (always followed) and the side
## quests (pick one to follow it on the minimap), right the story so far.
func fill_missions(box: Control, track: Callable) -> void:
	var cols := _columns(box, 2)
	var list := _scroll(cols[0])
	var w: float = cols[0].custom_minimum_size.x - 24      # room for the scroll bar
	# the main story
	_section(list, tr("MAIN STORY"), tr("always followed"), true)
	var ms := Minimap.missions_of(get_tree())
	if ms.is_empty():
		list.add_child(PropUi.label(tr("Nothing right now."), "mono", 25, Color(PropUi.GLOW, 0.75), w))
	for m in ms:
		list.add_child(PropUi.label(tr(str(m.get("title", ""))).to_upper(), "mono", 27, PropUi.BRIGHT, w))
		_steps(list, m.get("steps", []), str(m.get("step", "")), true, w)
		_gap(list, 8)
	# the side quests
	_gap(list, 6)
	_section(list, tr("SIDE QUESTS"), tr("click one to follow it"), false)
	var feats = get_tree().current_scene.get("features")
	var jobs = feats.get("Jobs") if feats is Dictionary else null
	var side: Array = jobs.ordinary() if jobs else []
	if side.is_empty():
		list.add_child(PropUi.label(tr("None. Ask the stalkers at the outpost for work."), "mono", 25, Color(PropUi.GLOW, 0.75), w))
	var on: Dictionary = jobs.tracked_job() if jobs else {}
	for j in side:
		var mine: bool = j == on
		var b := Button.new()
		b.text = ("> " if mine else "  ") + jobs.title_of(j).to_upper() + "  (%s)" % tr(jobs.NAMES.get(str(j["giver"]), ""))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(w, 44)
		b.add_theme_font_size_override("font_size", 25)
		b.add_theme_color_override("font_color", PropUi.BRIGHT if mine else PropUi.GLOW)
		b.pressed.connect(track.bind(str(j["id"])), CONNECT_DEFERRED)
		list.add_child(b)
		var st: Array = jobs.steps(j)
		_steps(list, st, jobs.current_step(j), mine, w)
		if mine:
			list.add_child(PropUi.label("      " + tr("FOLLOWED: ON THE MINIMAP"), "mono", 19, Color(PropUi.BRIGHT, 0.8)))
		_gap(list, 6)
	# the story so far
	var past_list := _scroll(cols[1])
	_section(past_list, tr("THE STORY SO FAR"), "", true)
	var story := Minimap.story_of(get_tree())
	var past: Array = story.journal() if story and story.has_method("journal") else []
	if past.is_empty():
		past_list.add_child(PropUi.label(tr("Nothing yet."), "mono", 25, Color(PropUi.GLOW, 0.75), w))
	for k in past.size():
		var e: Array = past[past.size() - 1 - k]
		_gap(past_list, 4)
		past_list.add_child(PropUi.label(tr(str(e[0])).to_upper(), "mono", 22, Color(PropUi.BRIGHT, 0.85), w))
		past_list.add_child(PropUi.label(tr(str(e[1])), "mono", 23, PropUi.GLOW, w))

## A section's head: a rhombus (filled for the story, hollow for side quests), the name, a dim note, a rule.
func _section(list: Control, t: String, note: String, filled: bool) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var mark := Mark.new()
	mark.filled = filled
	mark.custom_minimum_size = Vector2(22, 36)
	h.add_child(mark)
	h.add_child(PropUi.label(t, "mono", 30, PropUi.BRIGHT))
	if note != "":
		var n := PropUi.label(note, "mono", 20, Color(PropUi.GLOW, 0.55))
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(n)
	list.add_child(h)
	var c := ColorRect.new()
	c.color = Color(PropUi.GLOW, 0.4)
	c.custom_minimum_size.y = 2           # as wide as the list
	list.add_child(c)
	_gap(list, 4)

## [x] / [ ] steps, indented; the one you are on is bright.
func _steps(list: Control, steps: Array, now: String, lit: bool, w: float) -> void:
	for st in steps:
		var cur: bool = not st[1] and str(st[0]) == now
		var c := PropUi.BRIGHT if cur and lit else Color(PropUi.GLOW, 0.45 if st[1] else (0.9 if cur else 0.7))
		var row := HBoxContainer.new()
		var pad := Control.new()
		pad.custom_minimum_size.x = 32
		row.add_child(pad)
		row.add_child(PropUi.label(("[x] " if st[1] else "[ ] ") + tr(str(st[0])), "mono", 23, c, w - 36))
		list.add_child(row)

func _gap(list: Control, h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size.y = h
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(g)

func _gun_row(i: int) -> Array:
	var g: String = Game.slots[i]
	if g == "":
		return [tr("%d  NOTHING") % (i + 1), ""]
	return ["%d  %s" % [i + 1, Guns.title(g).to_upper()] + (" <" if Game.player.weapon == g else ""), "%d / %d" % [Game.guns[g], Items.count("ammo:" + str(Guns.of(g)["cal"]))]]

func _row(box: Control, a: String, b: String) -> void:
	var h := HBoxContainer.new()
	var l := PropUi.label(a, "mono", 30, PropUi.GLOW)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(PropUi.label(b, "mono", 30, PropUi.BRIGHT))
	box.add_child(h)

func _sep(box: Control) -> void:
	var c := ColorRect.new()
	c.color = Color(PropUi.GLOW, 0.25)
	c.custom_minimum_size.y = 2
	box.add_child(c)

## The newest entries first, the time on the left; it scrolls when there are more than fit.
func fill_log(box: Control) -> void:
	var list := _scroll(box)
	list.add_theme_constant_override("separation", 8)
	if Game.events.is_empty():
		list.add_child(PropUi.label(tr("No entries."), "mono", 28, PropUi.GLOW))
	for k in mini(40, Game.events.size()):
		var t: String = Game.events[Game.events.size() - 1 - k]
		var i := t.find(": ")
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		var when := PropUi.label(Loc.event(t.substr(0, i)).to_upper(), "mono", 22, Color(PropUi.BRIGHT, 0.85))
		when.custom_minimum_size = Vector2(200, 34)
		when.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		when.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(when)
		h.add_child(PropUi.label(Loc.event(t.substr(i + 2)), "mono", 25, PropUi.GLOW, box.size.x - 240))
		list.add_child(h)

## The map big on the left; its keys and the legend in a column on the right.
func fill_map(box: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(h)
	var side := 260.0
	var m := MapPage.new()
	m.custom_minimum_size = Vector2(box.size.x - side - 24, box.size.y)
	m.map = amber
	h.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.custom_minimum_size.x = side
	h.add_child(col)
	var zoom := HBoxContainer.new()
	zoom.add_theme_constant_override("separation", 8)
	col.add_child(zoom)
	for k in [["+  ZOOM", func() -> void: m.zoom_by(1.5)], ["-", func() -> void: m.zoom_by(1.0 / 1.5)], ["ME", m.on_me], ["OUTPOST", m.on_camp], ["ALL", m.show_all]]:
		var b := Button.new()
		var small: bool = k[0].length() < 2 or k[0].begins_with("+")
		b.text = "[ + ]" if k[0].begins_with("+") else ("[ - ]" if k[0] == "-" else tr(k[0]))
		b.custom_minimum_size = Vector2((side - 8) / 2.0 if small else side, 52)
		b.add_theme_font_size_override("font_size", 34 if small else 24)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(k[1])
		(zoom if small else col).add_child(b)
	_gap(col, 8)
	col.add_child(PropUi.label(tr("Wheel: zoom. Drag or arrows: move.\n\nFilled rhombus: a mission.\nHollow: the side quest you follow.\nDots: doors."), "mono", 19, Color(PropUi.GLOW, 0.6), side))
	m.grab_focus.call_deferred()

## Draw the district plan once, from the ground's own mask.
func make_map(g: Ground) -> void:
	var n := Ground.M / 2
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	for z in n:
		for x in n:
			var i := (z * 2) * Ground.M + x * 2
			var c := Color(0.03, 0.075, 0.05)
			if not g.district.has_point(Vector2(x - Ground.HALF, z - Ground.HALF)):
				c = Color(0.02, 0.05, 0.03) if (x * 7 + z * 13) % 5 else Color(0.04, 0.10, 0.05)
			if g.mask[i * 3 + 2] > 120:
				c = Color(0.07, 0.10, 0.06)
			if g.mask[i * 3 + 1] > 128:
				c = Color(0.07, 0.14, 0.10)
			if g.mask[i * 3] > 118:
				c = Color(0.10, 0.22, 0.15)
			if g.blocked[i]:
				c = Color(0.22, 0.46, 0.30)
			img.set_pixel(x, z, c)
	_map = ImageTexture.create_from_image(img)
	for z in n:
		for x in n:
			var v := img.get_pixel(x, z).g
			img.set_pixel(x, z, Color(v * 1.25, v * 0.78, v * 0.26))
	amber = ImageTexture.create_from_image(img)

## The PDA's page under everything: the grid, the day and time (or a title), the battery, and in
## the two framed strips of the model under the glass the weight you carry and your money.
class Backdrop extends Control:
	var head := ""           # instead of the day and the time (the main menu)
	const WEIGHT := Rect2(18, 678, 954, 36)       # the model's strips, in page pixels
	const MONEY := Rect2(998, 678, 258, 36)
	var _t := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:          # the clock, the weight and the money now and then
		_t += delta
		if _t > 1.0:
			_t = 0.0
			queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.036, 0.022, 0.008))
		for i in range(0, int(size.y), 47):
			draw_line(Vector2(0, i), Vector2(size.x, i), Color(1.0, 0.62, 0.2, 0.05), 1.0)
		for i in range(0, int(size.x), 47):
			draw_line(Vector2(i, 0), Vector2(i, size.y), Color(1.0, 0.62, 0.2, 0.05), 1.0)
		draw_string(PropUi.font("mono"), Vector2(36, 62), tr(head) if head != "" else tr("DAY %d   %s") % [Game.day, Game.clock_text()], HORIZONTAL_ALIGNMENT_LEFT, -1, 38, PropUi.GLOW)
		for i in 4:
			draw_rect(Rect2(size.x - 118 + i * 22, 36, 16, 26), Color(PropUi.GLOW, 0.9 if i < 3 else 0.2))
		if head == "":            # (by the campfire no game is loaded yet: nothing to weigh or count)
			_strips()

	func _strips() -> void:
		var f := PropUi.font("mono")
		var y := WEIGHT.get_center().y
		draw_string(f, Vector2(WEIGHT.position.x + 12, y + 6), tr("WEIGHT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(PropUi.GLOW, 0.6))
		var kg := Items.carried()
		var txt := tr("%.1f / %d kg") % [kg, int(Items.CARRY_MAX)]
		var tw := 150.0
		draw_string(f, Vector2(WEIGHT.end.x - 12 - tw, y + 6), txt, HORIZONTAL_ALIGNMENT_RIGHT, tw, 18, PropUi.BRIGHT)
		var bar := Rect2(WEIGHT.position.x + 100, y - 7, WEIGHT.size.x - 100 - tw - 28, 14)
		draw_rect(bar, Color(PropUi.GLOW, 0.12))
		var fill := bar
		fill.size.x *= clampf(kg / Items.CARRY_MAX, 0.0, 1.0)
		draw_rect(fill, GunMark.HOT if kg > Items.CARRY_SLOW else PropUi.GLOW)
		draw_rect(bar, Color(PropUi.GLOW, 0.5), false, 1.0)
		for t in [Items.CARRY_EASY, Items.CARRY_SLOW]:
			var x: float = bar.position.x + bar.size.x * t / Items.CARRY_MAX
			draw_line(Vector2(x, bar.position.y - 4), Vector2(x, bar.end.y + 4), Color(PropUi.BRIGHT, 0.8), 2.0)
		y = MONEY.get_center().y
		Credit.badge(self, Vector2(MONEY.position.x + 22, y), 11.0, PropUi.GLOW)
		draw_string(f, Vector2(MONEY.position.x + 44, y + 8), str(Game.money), HORIZONTAL_ALIGNMENT_RIGHT, MONEY.size.x - 56, 22, PropUi.BRIGHT)

## The rhombus of the PDA's section heads: filled for the story, hollow for side quests.
class Mark extends Control:
	var filled := true
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		Minimap.rhomb(self, size / 2.0, 9.0, PropUi.GLOW, filled)

## The district plan on the PDA. Wheel zooms where you point, drag or the arrow keys move it.
## The view is kept until the game is closed.
class MapPage extends Control:
	var map: Texture2D
	const FAR := float(Ground.HALF)     # metres from the middle to the side, all of it
	const CLOSE := 22.0                # and zoomed right in
	static var span := 140.0           # metres from the middle to the left and right edges
	static var mid := Vector2.ZERO     # the world x, z in the middle
	var _drag := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		clip_contents = true

	func _k() -> float:                 # pixels a metre
		return size.x / (span * 2.0)

	func _to(p: Vector3) -> Vector2:
		return (Vector2(p.x, p.z) - mid) * _k() + size * 0.5

	func _from(q: Vector2) -> Vector2:
		return (q - size * 0.5) / _k() + mid

	func _keep() -> void:
		span = clampf(span, CLOSE, FAR)
		var half := Vector2(span, span * size.y / maxf(size.x, 1.0))
		var room := (Vector2.ONE * FAR - half).max(Vector2.ZERO)
		mid = mid.clamp(-room, room)
		queue_redraw()

	## Zoom in (k > 1) or out, keeping the point under `at` (pixels) where it is.
	func zoom_by(k: float, at := Vector2.INF) -> void:
		if at == Vector2.INF:
			at = size * 0.5
		var w := _from(at)
		span /= k
		span = clampf(span, CLOSE, FAR)
		mid = w - (at - size * 0.5) / _k()
		_keep()

	func pan(px: Vector2) -> void:
		mid -= px / _k()
		_keep()

	func on_me() -> void:
		var pl = Game.player
		if pl:
			mid = Vector2(pl.global_position.x, pl.global_position.z)
			_keep()

	func on_camp() -> void:
		mid = Vector2(Game.camp.x, Game.camp.z)
		_keep()

	func show_all() -> void:
		span = FAR
		mid = Vector2.ZERO
		_keep()

	func _ready() -> void:
		_keep.call_deferred()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			match e.button_index:
				MOUSE_BUTTON_WHEEL_UP:
					if e.pressed: zoom_by(1.2, e.position)
				MOUSE_BUTTON_WHEEL_DOWN:
					if e.pressed: zoom_by(1.0 / 1.2, e.position)
				MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
					_drag = e.pressed
					if e.pressed:
						grab_focus()
			accept_event()
		elif e is InputEventMouseMotion and _drag and e.button_mask != 0:
			pan(e.relative)
			accept_event()
		elif e is InputEventKey and e.pressed:
			var d: Vector2 = {KEY_LEFT: Vector2(1, 0), KEY_RIGHT: Vector2(-1, 0), KEY_UP: Vector2(0, 1), KEY_DOWN: Vector2(0, -1)}.get(e.keycode, Vector2.ZERO)
			if d != Vector2.ZERO:
				pan(d * size.x * 0.12)
				accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var k := _k()
		draw_rect(r, Color(0.04, 0.025, 0.01))
		if map:
			var tk := map.get_width() / (Ground.HALF * 2.0)
			var a := _from(Vector2.ZERO)
			var b := _from(size)
			draw_texture_rect_region(map, r, Rect2((a + Vector2.ONE * Ground.HALF) * tk, (b - a) * tk))
		# a grid every 50 m (every 20 m close up), fixed to the ground
		var step := 20.0 if span < 60.0 else 50.0
		var a0 := _from(Vector2.ZERO)
		var b0 := _from(size)
		var x := ceilf(a0.x / step) * step
		while x <= b0.x:
			var q := _to(Vector3(x, 0, 0)).x
			draw_line(Vector2(q, 0), Vector2(q, size.y), Color(1.0, 0.65, 0.25, 0.10), 1.0)
			x += step
		var z := ceilf(a0.y / step) * step
		while z <= b0.y:
			var q := _to(Vector3(0, 0, z)).y
			draw_line(Vector2(0, q), Vector2(size.x, q), Color(1.0, 0.65, 0.25, 0.10), 1.0)
			z += step
		var f := PropUi.font("mono")
		for s in Game.shelters:
			var d := _to(s["door"])
			if r.has_point(d):
				draw_circle(d, clampf(2.0 + k * 1.5, 2.5, 6.0), Color(PropUi.BRIGHT, 0.8))
		var cp := _to(Game.camp)
		draw_string_outline(f, cp + Vector2(-44, -16), tr("OUTPOST"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.8))
		draw_string(f, cp + Vector2(-44, -16), tr("OUTPOST"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PropUi.BRIGHT)
		draw_arc(cp, 10, 0, TAU, 20, PropUi.BRIGHT, 2.5, true)
		for n in Game.npcs:
			if n.alive:
				var q := _to(n.global_position)
				if r.has_point(q):
					draw_circle(q, 4.0, PropUi.BRIGHT)
					if span < 45.0 and "npc_name" in n:       # close up: who is who
						draw_string_outline(f, q + Vector2(7, -5), tr(str(n.npc_name)), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
						draw_string(f, q + Vector2(7, -5), tr(str(n.npc_name)), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(PropUi.BRIGHT, 0.85))
		var lo := Vector2(10, 10)
		var hi := size - Vector2(10, 10)
		var feats = get_tree().current_scene.get("features") if get_tree() and get_tree().current_scene else null
		var jobs = feats.get("Jobs") if feats is Dictionary else null
		if jobs and jobs.has_method("markers"):
			for mk in jobs.markers():
				if mk["pos"] != Vector3.INF:
					Minimap.rhomb(self, _to(mk["pos"]).clamp(lo, hi), 9.0, PropUi.GLOW, false)
		var sites = feats.get("Sites") if feats is Dictionary else null
		if sites and sites.has_method("map_marks"):          # the places past the district: "?" until you have been there
			for mk in sites.map_marks():
				var c := _to(mk["pos"])
				if not r.has_point(c):
					continue
				draw_arc(c, 7.0, 0, TAU, 16, Color(PropUi.GLOW, 0.9 if mk["seen"] else 0.5), 2.0, true)
				var t := tr(str(mk["title"]))
				draw_string_outline(f, c + Vector2(11, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.85))
				draw_string(f, c + Vector2(11, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(PropUi.BRIGHT, 0.9 if mk["seen"] else 0.55))
		for m in Minimap.missions_of(get_tree()):
			var p: Vector3 = m.get("pos", Vector3.INF)
			if p == Vector3.INF:
				continue
			var c := _to(p).clamp(lo, hi)
			Minimap.rhomb(self, c, 9.0, PropUi.GLOW)
			var t := tr(str(m.get("title", ""))).to_upper()
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var at := Vector2(c.x + 14, c.y + 6)
			if c.distance_to(cp) < 60.0:
				at = Vector2(c.x - w / 2.0, maxf(c.y, cp.y) + 40)       # clear of the OUTPOST label and you
			if at.x + w > size.x - 4:
				at.x = c.x - 14 - w
			at.x = maxf(at.x, 4)
			at.y = clampf(at.y, 18, size.y - 4)
			draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.85))
			draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PropUi.BRIGHT)
		var pl = Game.player
		if pl:
			var c := _to(pl.global_position).clamp(lo, hi)
			var ang: float = -pl.rotation.y - PI / 2
			draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(ang) * 17.0, c + Vector2.from_angle(ang + 2.5) * 12.0, c + Vector2.from_angle(ang - 2.5) * 12.0]), Color(1, 0.35, 0.25))
		# the scale
		var bar := step * k
		var y := size.y - 14.0
		draw_line(Vector2(14, y), Vector2(14 + bar, y), PropUi.BRIGHT, 2.0)
		for e in [14.0, 14.0 + bar]:
			draw_line(Vector2(e, y - 5), Vector2(e, y + 3), PropUi.BRIGHT, 2.0)
		draw_string_outline(f, Vector2(20 + bar, y + 6), tr("%d m") % int(step), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 4, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(20 + bar, y + 6), tr("%d m") % int(step), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PropUi.BRIGHT)