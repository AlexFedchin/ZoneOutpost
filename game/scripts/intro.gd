extends Node3D
## The opening of a new game, played in the game itself before you get control:
## a radio voice in the dark, the plant at dawn, the newbie walking in from the
## highway, a dog pack on the east lane, the outpost's guns at the east gate, Belov
## telling him where he is, and the title.
##
## Everything is the game's own: its world, sky and weather, the stalkers' bodies
## and clips, the dogs and their ragdolls, your own gun in first person, the
## recorded voices (Voice.recorded) and the sounds. The camera is a physical one
## (CameraAttributesPhysical): a real focal length, aperture and focus distance per
## shot, so the depth of field is what that lens would give.
##
## Hold Space, Enter or Esc to skip.
##
## Tests (main.gd --intro=<folder>, run with --fixed-fps): saves a frame every
## --intro-every=<n> frames as <shot>_<time>.jpg; --intro-from=<shot> and
## --intro-to=<shot> play only part of it.

signal finished
signal tick

const SHOTS := ["radio", "plant", "boots", "road", "profile", "lane", "pack", "turn", "run", "leap", "gate", "after", "talk", "title"]
const WHO := {"belov": "Major Belov", "vera": "Vera", "tolik": "Tolik", "grisha": "Grisha", "kuzmich": "Kuzmich", "newbie": "Newbie", "sasha": "Radio"}
const BELOV_HELLO := "You're the new one. Listen. Every night they come from the south-east, from the plant, and every morning I count who is left. Nobody knows what drives them. The radio has been dead for a week, so we are deaf as well. Today, learn the camp: Kuzmich sells, Vera patches you up, Grisha fixes things. Tonight you hold the fence with us. Live till morning, and I'll have real work for you."
# Lines written for the film. Until they are recorded (voice/bake_vo.py) they show as subtitles only.
const L_EASY := "Easy... Just a dog. Just a dog."
const L_BACK := "Get back! Get back!"
const L_EMPTY := "Empty... no, no, no!"
const L_HELP := "Open the gate! Help!"
const L_DOWN := "Get down, kid!"
const L_KID := "Mind the kid! Don't hit the kid!"
const L_CEASE := "Cease fire! Cease fire."
const L_ALIVE := "He's breathing. Lucky boy."
const L_PACK := "Dogs... a whole pack. From the highway."
const L_WELCOME := "Welcome to the outpost, newbie."
const NPP := Vector3(560, 40, 450)
const GATE := Vector3(38.5, 0, 0)
const VERA_AT := Vector3(6.9, 0, 9.6)          # by the fire, clear of the benches (npc.gd RING[3])
const SKIP_HOLD := 0.9
const WorldScript := preload("res://scripts/world.gd")

var main: Node
var world: Node
var player: CharacterBody3D
var capture := ""             # folder for test frames
var every := 6
var from_shot := ""
var to_shot := ""

var cam: Camera3D
var lens: CameraAttributesPhysical
var fp_lens: CameraAttributesPractical
var st := 0.0                 # seconds into the shot (slowed down by slow motion)
var shot := ""
var _cam_fn := Callable()
var _events: Array = []       # [time, Callable], sorted
var _movers: Array = []
var _over := false
var _frame := 0
var _skip := 0.0
var _hand := 0.0              # handheld shake, radians
var _hand_t := 0.0
var _minutes := 6.0 * 60.0
var _fy := 0.0                # your own look (first person): yaw and pitch, eased frame to frame
var _fpp := 0.0
var _fog := 1.0               # this shot's air: 1 as the weather has it, less to see further

var people := {}              # key -> Person
var dogs: Array = []
var newbie: Person

# picture and sound
var ui: CanvasLayer
var _grade: ShaderMaterial
var _bars: Array = []
var _bar := 0.0               # 0..1: how far the letterbox is in
var _black: ColorRect
var _sub: Label
var _sub_who: Label
var _subs: Array = []         # [from, to, who, text] in real seconds since start
var _clock := 0.0             # real seconds since start
var _caption: Label
var _hint: Label
var _title: Control
var _loops := {}
var _tracks: Array = []
var _was := {}

func _ready() -> void:
	world = main.world
	player = main.player
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 4000.0
	add_child(cam)
	lens = CameraAttributesPhysical.new()
	lens.frustum_near = 0.05
	lens.frustum_far = 4000.0
	lens.auto_exposure_enabled = false
	cam.attributes = lens
	fp_lens = CameraAttributesPractical.new()
	fp_lens.dof_blur_far_enabled = true
	fp_lens.dof_blur_far_distance = 30.0
	fp_lens.dof_blur_far_transition = 25.0
	fp_lens.dof_blur_amount = 0.05
	_make_ui()

# ================================================================== running

func play() -> void:
	_setup()
	var on := from_shot == ""
	if from_shot not in ["", "radio", "plant"]:
		# started part way in (a test film): the picture and the bars are already up by then
		_black.color.a = 0.0
		_bar = 1.0
	for s in SHOTS:
		if s == from_shot:
			on = true
		if not on:
			continue
		shot = s
		st = 0.0
		_events.clear()
		_movers.clear()
		_cam_fn = Callable()
		_fog = 1.0
		print("[intro] shot ", s)
		await call("_s_" + s)
		if _over:
			return
		if s == to_shot:
			break
	_end()

func _setup() -> void:
	_was = {"dof": [ProjectSettings.get_setting("rendering/camera/depth_of_field/depth_of_field_bokeh_quality", 1),
		ProjectSettings.get_setting("rendering/camera/depth_of_field/depth_of_field_use_jitter", false)],
		"mouse": Input.mouse_mode, "hud": main.hud.visible}
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_HIGH, true)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_HEXAGON)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Sfx.mode = "cinema"
	main.intro_on = true
	main.hud.visible = false
	main.hands.visible = false
	for n in Game.npcs:
		n.visible = false
		n.process_mode = Node.PROCESS_MODE_DISABLED
	# a grey dawn: low mist in the yards, a sun that only just gets through
	main.weather.fixed = true
	Game.overcast = 0.42
	Game.wind = 0.45
	Game.rain = 0.0
	Game.mist = 0.55
	Game.mist_override = 0.55
	Game.minutes = _minutes
	_fp(false)
	player.cinema = true
	player.frozen = true
	cam.current = true
	# the cast
	newbie = _man("newbie", "bandit")
	_man("belov", "degtyarov")
	_man("vera", "vera")
	_man("tolik", "stsuit")
	_man("grisha", "csky")
	_man("kuzmich", "sttrader", false)
	for k in people:
		people[k].visible = false
	for i in 3:
		_dog(Vector3(80.0 + i * 3.0, 0, 120.0), 0.0).visible = false

func _process(delta: float) -> void:
	if _over:
		return
	var real := delta / maxf(Engine.time_scale, 0.001)
	_clock += real
	st += delta
	# the dawn comes up a little while we watch
	_minutes += real * 0.25
	Game.minutes = _minutes
	_skip_input(real)
	while not _events.is_empty() and float(_events[0][0]) <= st:
		var e: Array = _events.pop_front()
		(e[1] as Callable).call()
	for m in _movers.duplicate():
		_move(m, delta)
	_hand_t += delta
	if _cam_fn.is_valid():
		_cam_fn.call(st)
	if _fog != 1.0:
		main.env.fog_density *= _fog
		main.env.volumetric_fog_density *= _fog
	_tick_ui(real)
	var was := _cam_fn
	tick.emit()
	# a shot that cut on this tick places its camera now, not a frame late
	if _cam_fn != was and _cam_fn.is_valid():
		_cam_fn.call(st)
	if capture != "":
		_frame += 1
		if _frame % every == 0:
			var img := get_viewport().get_texture().get_image()
			img.save_jpg("%s/%s_%05.1f.jpg" % [capture, shot, st], 0.82)

## Wait until the shot has run this long.
func _hold(sec: float) -> void:
	while st < sec:
		await tick

## Do this when the shot has run this long.
func _at(t: float, f: Callable) -> void:
	var i := 0
	while i < _events.size() and float(_events[i][0]) <= t:
		i += 1
	_events.insert(i, [t, f])

func _skip_input(real: float) -> void:
	if capture != "":
		return
	var held := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_ESCAPE)
	_skip = _skip + real if held else maxf(0.0, _skip - real * 2.0)
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if (held or _clock < 7.0) else 0.0, real * 2.0)
	_hint.text = "Hold SPACE to skip" if _skip <= 0.05 else "Skipping" + ".".repeat(1 + int(_skip / SKIP_HOLD * 3.0))
	if _skip >= SKIP_HOLD:
		_black.color.a = 1.0
		for t in _tracks:
			if is_instance_valid(t):
				t.stop()
		for l in _loops.values():
			l.stop()
		_end()

## Hand everything back to the game, on a black screen (main.gd fades in).
func _end() -> void:
	if _over:
		return
	_over = true
	_black.color.a = 1.0
	_sub.text = ""
	_sub_who.text = ""
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	RenderingServer.camera_attributes_set_dof_blur_quality(_was["dof"][0], _was["dof"][1])
	main.weather.fixed = false
	Game.mist_override = -1.0
	for n in Game.npcs:
		n.visible = true
		n.process_mode = Node.PROCESS_MODE_INHERIT
	for p in people.values():
		Voice.stop(p)
	player.cinema = false
	player.drive = Vector3.ZERO
	player.drive_aim = false
	player.eye_h = 1.65
	player.cam.attributes = null
	player.cam.rotation = Vector3.ZERO
	player.global_position = WorldScript.CAMP + Vector3(-1, 0.2, 7)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	player.health = 100.0
	player.drive_low = false
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	Game.guns["ak"] = Guns.mag("ak")
	Game.guns["pm"] = Guns.mag("pm")
	Input.mouse_mode = _was["mouse"]
	main.hands.visible = true
	main.intro_on = false
	finished.emit()

# ================================================================== the shots

## 1. Black. A broken voice on the radio, and the wind.
func _s_radio() -> void:
	_black.color.a = 1.0
	_loop("amb_ext_wind", -30.0, "Ambience")
	_fade_loop("amb_ext_wind", -9.0, 6.0)
	_music("intro_drone", -40.0)
	_fade_track(0, -1.0, 16.0)
	_at(0.8, func() -> void: _loop("radio_static", -34.0, "Radio"); _fade_loop("radio_static", -16.0, 1.5))
	_at(2.2, func() -> void: _say("sasha", null, "...krrk... this is... Orlov...", true))
	_at(5.6, func() -> void: _say("sasha", null, "...the heart... it is calling them... every night...", true))
	_at(9.4, func() -> void: _fade_loop("radio_static", -60.0, 1.2))
	_at(9.6, func() -> void: Sfx.play("squelch", -12.0))
	_at(10.2, func() -> void: _play2("dog_howl_far", -10.0))
	await _hold(11.0)

## 2. The plant at dawn, beyond the forest and the power line.
func _s_plant() -> void:
	_fog = 0.28          # clear enough to read the plant, not so clear its towers glow
	_letterbox(1.0, 0.1)
	_fade_black(0.0, 3.5)
	_caption_show("CHERNOBYL EXCLUSION ZONE", 2.5, 6.5)
	_at(3.0, func() -> void: _play2("crow1", -14.0))
	_at(7.5, func() -> void: _play2("crow2", -17.0))
	_cam_fn = func(t: float) -> void:
		# high over the misty forest and the power line, drifting towards the plant
		var k := t / 11.0
		var from := Vector3(94.0, 47.0, 98.0).lerp(Vector3(106.0, 44.0, 116.0), k)
		_put(from, Vector3(505.0, 58.0, 615.0), 0.0012)
		_lens_set(42.0, 8.0, 650.0)
	await _hold(11.0)

## 3. The highway. Boots on the asphalt, the newbie coming out of the mist.
func _s_boots() -> void:
	_show(newbie, Vector3(111.6, 0, 127.5), PI)
	newbie.pose = "stand"
	_go(newbie, [Vector3(111.6, 0, 127.5), Vector3(111.1, 0, 113.5)], 1.45, {"steps": "step_concrete"})
	var low: Vector3 = world.ground.on(Vector3(110.35, 0, 111.0), 0.22)
	_cam_fn = func(t: float) -> void:
		var head := newbie.global_position + Vector3(0, 1.0 + _k(t, 4.0, 9.0) * 0.5, 0)
		var look := Vector3(111.4, low.y + 0.1, 117.0).lerp(head, _k(t, 1.5, 7.0))
		_put(low + Vector3(0, _k(t, 5.0, 9.5) * 0.25, 0), look, 0.002)
		# rack focus: from the cracked asphalt a few metres off to the man
		_lens_set(40.0, 2.0, lerpf(3.0, _fd(newbie.global_position + Vector3(0, 0.8, 0)), _k(t, 2.0, 4.5)))
	await _hold(9.0)

## 4. His own eyes: down the highway, a howl from the forest, then left into the street.
func _s_road() -> void:
	newbie.visible = false
	_fp(true, Vector3(111.0, 0, 112.0), 0.0)
	_loop("breath", -26.0, "World")
	_fy = 0.0
	_fpp = -0.08
	_at(2.4, func() -> void: Sfx.at("dog_howl", Vector3(150, 6, 88), 4.0, 40.0))
	_at(4.4, func() -> void: _say("newbie", player, L_EASY))
	_cam_fn = func(t: float) -> void:
		# walk north, stop to listen, then turn west into the street
		var p := player.global_position
		if t < 2.6:
			player.drive = Vector3(0, 0, -1.5)
		elif t < 6.0:
			player.drive = Vector3(0, 0, -1.5).lerp(Vector3.ZERO, _k(t, 2.6, 3.4))
		elif p.z > 101.6:
			player.drive = Vector3(0, 0, -1.4)
		else:
			player.drive = Vector3(-1.5, 0, 0)
		var want_yaw := 0.0
		if t > 2.9 and t < 6.2:
			want_yaw = -1.1             # to the right, where the howl came from
		if t > 6.2:
			want_yaw = lerpf(0.0, PI * 0.5, _k(t, 7.0, 10.0))
		_fy = lerp_angle(_fy, want_yaw, clampf(get_process_delta_time() * (2.2 if t > 2.9 and t < 4.0 else 1.6), 0.0, 1.0))
		_fpp = lerpf(_fpp, 0.02 if t > 2.9 and t < 6.2 else -0.08, clampf(get_process_delta_time() * 2.0, 0.0, 1.0))
		_fp_look(_fy, _fpp)
	await _hold(11.0)
	player.drive = Vector3.ZERO

## 5. Tracking beside his face down the south street; he looks back at the plant.
func _s_profile() -> void:
	_fp(false)
	_fade_loop("breath", -60.0, 1.0)
	_show(newbie, Vector3(101.0, 0, 101.4), PI * 0.5)
	_go(newbie, [Vector3(101.0, 0, 101.4), Vector3(87.0, 0, 101.2)], 1.5, {"steps": "step_concrete", "db": -12.0})
	_at(3.6, func() -> void: newbie.look = NPP)
	_at(6.4, func() -> void: newbie.look = Vector3.INF)
	_cam_fn = func(t: float) -> void:
		var h := newbie.global_position + Vector3(0, 1.62, 0)
		var from := h + Vector3(-1.1 - t * 0.04, 0.02, 2.0)
		_put(from, h + Vector3(-0.25, -0.03, 0), 0.004)
		_lens_set(75.0, 1.8, _fd(h))
	await _hold(8.0)

## 6. High and wide over the east lane: a small man walking north between the blocks.
func _s_lane() -> void:
	newbie.look = Vector3.INF
	_show(newbie, Vector3(69.4, 0, 95.0), 0.0)
	_go(newbie, [Vector3(69.4, 0, 95.0), Vector3(69.3, 0, 82.0)], 1.45, {"steps": "step_concrete", "db": -14.0})
	_at(1.0, func() -> void: _play2("crow1", -18.0))
	_at(4.5, func() -> void: Sfx.at("creak", Vector3(80, 6, 86), -6.0, 20.0))
	_cam_fn = func(t: float) -> void:
		# a slow crane down in front of him, the blocks either side
		var from := Vector3(67.6, 0, 70.5 + t * 0.35)
		from = world.ground.on(from, lerpf(7.5, 2.6, _k(t, 0.0, 8.0)))
		var h := newbie.global_position + Vector3(0, 1.1, 0)
		_put(from, h + Vector3(0, 1.2, -4.0), 0.0015)
		_lens_set(40.0, 4.0, _fd(h))
	await _hold(8.0)

## 7. Low in the weeds: the pack comes out of the next street and finds him.
func _s_pack() -> void:
	_show(newbie, Vector3(69.3, 0, 82.0), 0.0)
	_go(newbie, [Vector3(69.3, 0, 82.0), Vector3(69.2, 0, 72.0)], 1.4, {"steps": "step_concrete", "db": -20.0})
	var lead: Beast = dogs[0]
	var d2: Beast = dogs[1]
	var d3: Beast = dogs[2]
	_place(lead, Vector3(92.0, 0, 103.5), PI * 0.5)
	_place(d2, Vector3(97.0, 0, 104.5), PI * 0.5)
	_place(d3, Vector3(100.0, 0, 102.0), PI * 0.5)
	_go(lead, [Vector3(92.0, 0, 103.5), Vector3(84.0, 0, 100.0)], 2.2)
	_at(3.4, func() -> void:
		lead.look = newbie.global_position + Vector3(0, 1, 0)
		lead.act("bark")
		Sfx.at("dog_idle", lead.global_position + Vector3(0, 0.6, 0), 4.0, 14.0))
	_at(1.6, func() -> void: _go(d2, [Vector3(97.0, 0, 104.5), Vector3(87.5, 0, 102.5)], 2.6))
	_at(2.8, func() -> void: _go(d3, [Vector3(100.0, 0, 102.0), Vector3(89.0, 0, 98.0)], 2.8))
	_at(0.5, func() -> void: _loop("heartbeat_fast", -40.0, "World"); _fade_loop("heartbeat_fast", -16.0, 5.0))
	_at(1.2, func() -> void: Sfx.at("creature_growls", Vector3(90, 0.6, 102), 0.0, 12.0))
	_at(5.0, func() -> void: Sfx.at("dog_idle", d2.global_position + Vector3(0, 0.6, 0), 2.0, 12.0))
	_fade_track(0, -14.0, 6.0)
	var eye: Vector3 = world.ground.on(Vector3(78.5, 0, 101.2), 0.42)      # low on the street he came down
	_cam_fn = func(t: float) -> void:
		_put(eye + Vector3(-t * 0.05, 0, 0), lead.global_position + Vector3(0, 0.45, 0), 0.0025)
		# from the asphalt a metre off to the lead dog
		_lens_set(50.0, 1.4, lerpf(1.2, _fd(lead.global_position + Vector3(0, 0.5, 0)), _k(t, 1.6, 3.2)))
	await _hold(7.0)

## 8. His eyes: a growl behind him, a whip round, the pack running at him; he opens up.
func _s_turn() -> void:
	newbie.visible = false
	for d in dogs:
		d.visible = false
	_fp(true, Vector3(69.3, 0, 63.0), 0.0)
	var lead: Beast = dogs[0]
	var d2: Beast = dogs[1]
	var d3: Beast = dogs[2]
	for d in dogs:
		d.visible = true
	_place(lead, Vector3(69.8, 0, 86.0), 0.0)
	_place(d2, Vector3(71.5, 0, 91.0), 0.0)
	_place(d3, Vector3(67.0, 0, 95.0), 0.0)
	_fy = 0.0
	_fpp = -0.06
	_at(0.4, func() -> void: Sfx.at("creature_growls2", player.global_position + Vector3(1, 0.6, 14), 6.0, 14.0))
	_at(0.6, func() -> void: _play2("cs_riser", -8.0))
	_at(0.9, func() -> void: _play2("cs_whoosh", -10.0, 0.0, 1.6))
	_at(0.5, func() -> void:
		_go(lead, [lead.global_position, Vector3(69.4, 0, 66.0)], 6.4)
		_go(d2, [d2.global_position, Vector3(70.5, 0, 68.0)], 6.2)
		_go(d3, [d3.global_position, Vector3(68.0, 0, 70.0)], 6.0))
	_at(1.5, func() -> void: _music_hard("intro_riff", -3.0); _fade_track(0, -60.0, 1.5))
	_at(1.3, func() -> void: player.drive_aim = true)
	# bursts: the first goes into the asphalt, the second takes the lead dog
	for i in 4:
		_at(1.9 + i * 0.1, func() -> void: _fp_shot(lead.global_position + Vector3(0, 0.1, 2.5)))
	for i in 4:
		_at(2.75 + i * 0.1, func() -> void: _fp_shot(lead.global_position + Vector3(0, 0.45, 0)))
	_at(3.0, func() -> void: _kill(lead, lead.global_position + Vector3(0, 0.5, 0), Vector3(0, 0.1, 1), Vector3(0, 1.0, 5.0)))
	for i in 3:
		_at(3.9 + i * 0.11, func() -> void: _fp_shot(d2.global_position + Vector3(randf_range(-0.6, 0.6), 0.3, 1.5)))
	_at(1.6, func() -> void: _say("newbie", player, L_BACK))
	_at(4.6, func() -> void: _play2("dry_fire", -4.0))
	_at(4.8, func() -> void: _say("newbie", player, L_EMPTY))
	_at(4.8, func() -> void: player.drive_aim = false)
	_cam_fn = func(t: float) -> void:
		var want_yaw := 0.0
		var want_pitch := -0.06
		var rate := 2.0
		if t > 0.9:
			want_yaw = PI
			rate = 9.0
			var target: Node3D = lead if not lead.dead else d2
			var to: Vector3 = target.global_position + Vector3(0, 0.4, 0) - player.cam.global_position
			want_yaw = atan2(-to.x, -to.z)
			want_pitch = asin(clampf(to.normalized().y, -1.0, 1.0))
		if t > 1.5:
			rate = 6.0
		player.drive = Vector3(0, 0, -1.6) if t < 0.9 else (Vector3(0, 0, -1.2) if t > 3.6 else Vector3.ZERO)
		_fy = lerp_angle(_fy, want_yaw, clampf(get_process_delta_time() * rate, 0.0, 1.0))
		_fpp = lerpf(_fpp, want_pitch, clampf(get_process_delta_time() * rate, 0.0, 1.0))
		_fp_look(_fy, _fpp)
	await _hold(5.4)
	player.drive_aim = false

## 9. Running for it under the heating pipes, two dogs on his heels.
func _s_run() -> void:
	_fp(false)
	_loop("cs_breath_run", -12.0, "World")
	_show(newbie, Vector3(69.2, 0, 43.0), 0.0)
	newbie.walk = 6.0
	var d2: Beast = dogs[1]
	var d3: Beast = dogs[2]
	_place(d2, Vector3(69.8, 0, 47.5), 0.0)
	_place(d3, Vector3(68.4, 0, 50.0), 0.0)
	_go(newbie, [Vector3(69.2, 0, 43.0), Vector3(69.0, 0, 6.0), Vector3(66.5, 0, 1.0)], 6.0, {"steps": "step_concrete", "db": -6.0, "run": true})
	_go(d2, [Vector3(69.8, 0, 47.5), Vector3(69.5, 0, 6.0), Vector3(66.5, 0, 1.5)], 6.05)
	_go(d3, [Vector3(68.4, 0, 50.0), Vector3(68.8, 0, 6.0), Vector3(66.5, 0, 1.5)], 6.0)
	_at(1.2, func() -> void: Sfx.at("dog_attack", d2.global_position + Vector3(0, 0.6, 0), 4.0, 14.0))
	_at(3.4, func() -> void: Sfx.at("dog_idle", d3.global_position + Vector3(0, 0.6, 0), 3.0, 14.0))
	_at(0.7, func() -> void: _say("newbie", newbie, L_HELP))
	_at(3.9, func() -> void: _say("vera", null, L_DOWN))
	_cam_fn = func(t: float) -> void:
		var n := newbie.global_position
		var from := n + Vector3(2.4, 0.0, -6.0 + t * 0.15)
		from = world.ground.on(from, 0.85)
		_put(from, n + Vector3(0, 1.0, 2.0), 0.012)
		_lens_set(28.0, 2.8, _fd(n + Vector3(0, 1.1, 0)))
	await _hold(5.6)

## 10. The driveway. A dog leaps; the world slows; a shot from the gate takes it out of the air.
func _s_leap() -> void:
	_movers.clear()
	var d2: Beast = dogs[1]
	var d3: Beast = dogs[2]
	_show(people["vera"], Vector3(36.9, 0, -4.2), -PI * 0.5, "aim")      # at the gate, out of the picture: her shot comes from there
	people["vera"].look = Vector3(60, 1, 0.7)
	_show(newbie, Vector3(61.0, 0, 0.6), PI * 0.5)
	_go(newbie, [Vector3(61.0, 0, 0.6), Vector3(57.0, 0, 0.5)], 5.5, {"steps": "step_concrete", "db": -6.0})
	_place(d2, Vector3(66.5, 0, 0.9), PI * 0.5)
	_place(d3, Vector3(72.0, 0, 1.5), PI * 0.5)
	_go(d2, [Vector3(66.5, 0, 0.9), Vector3(60.0, 0, 0.7)], 6.4)
	_go(d3, [Vector3(72.0, 0, 1.5), Vector3(64.0, 0, 1.2)], 4.5)
	var air := [Vector3.ZERO, Vector3.ZERO]
	_at(0.75, func() -> void:
		# he spins round to face it, backing off
		_unmove(newbie)
		newbie.walk = 0.0
		newbie.pose = "aim"
		newbie.rotation.y = -PI * 0.5)
	_at(0.85, func() -> void:
		_unmove(d2)
		air[0] = d2.global_position
		air[1] = newbie.global_position + Vector3(1.3, 0, 0.1)
		d2.act("wolf:Gallop_Jump", {"from": 0.3, "to": 0.65, "rate": 0.3, "in": 0.06, "flat": true, "hold": true})      # forelegs reaching for him (the fox jump is a hop on the spot: it hung upright)
		Sfx.at("dog_attack", d2.global_position + Vector3(0, 0.6, 0), 6.0, 14.0)
		_leap(d2, air[0], air[1], 0.62, 1.4))
	_at(1.05, func() -> void: _slow(0.12, 0.25))
	_at(1.1, func() -> void: _play2("cs_whoosh", -8.0, 2.0, 2.5); _fade_track(-1, -22.0, 0.3); _loop("heartbeat_fast", -40.0, "World"); _fade_loop("heartbeat_fast", -6.0, 0.3))
	_at(1.36, func() -> void:
		# Vera, from the sandbags at the gate
		var at := d2.global_position + Vector3(0, 0.55, 0)
		var from: Vector3 = people["vera"].global_position + Vector3(0, 1.45, 0)
		Fx.now.tracer(from, at, 1.4)
		Sfx.play("npc_shot", 0.0)
		_play2("cs_brass", -14.0)
		_kill(d2, at, Vector3(1, 0.2, 0), Vector3(1.5, 1.0, 0))
		_unleap(d2))
	_at(1.42, func() -> void:
		_slow(1.0, 0.35)
		_stop_tracks(0.1)
		_fade_loop("heartbeat_fast", -60.0, 2.0)
		_loop("cs_tinnitus", -12.0, "World")
		_fade_loop("cs_tinnitus", -30.0, 6.0)
		newbie.act("hit-knockback", {"in": 0.05, "out": 0.4, "rate": 1.2}))
	_cam_fn = func(t: float) -> void:
		# over his shoulder, swinging round on the asphalt as the dog flies at him
		var n := newbie.global_position
		var k := _k(t, 0.5, 1.7)
		var from := n + Vector3(-2.4 + 0.5 * k, 1.3 + 0.1 * k, 1.7 + 0.35 * k)    # stays off his shoulder: he holds the left of the frame
		var flying: bool = t > 0.8 and t < 1.6
		var look: Vector3 = d2.global_position + Vector3(0, 0.85, 0) if flying else n + Vector3(3.0, 1.1, 0.2)      # the dog low enough in the frame to keep its head
		if not flying and t >= 1.6:
			look = n + Vector3(2.0, 0.6, 0.4)
		_put(from, look, 0.01 if t < 1.0 or t > 1.45 else 0.002)
		var f: Vector3 = d2.global_position + Vector3(0, 0.5, 0) if t > 0.75 else n + Vector3(0, 1.4, 0)
		_lens_set(50.0, 2.0, _fd(f))
	await _hold(2.4)

## 11. Reverse: the gate. The stalkers fire over him; the last dog drops; Belov calls it.
func _s_gate() -> void:
	_movers.clear()
	_slow(1.0, 0.0)
	var d3: Beast = dogs[2]
	_show(people["vera"], Vector3(36.9, 0, -4.2), -PI * 0.5, "aim")
	_show(people["tolik"], Vector3(36.8, 0, 4.4), -PI * 0.5, "aim")
	_show(people["belov"], Vector3(38.3, 0, 1.4), -PI * 0.5, "aim")
	_show(people["grisha"], Vector3(35.2, 0, -1.9), -PI * 0.5, "aim")
	_show(newbie, Vector3(56.4, 0, -1.6), -PI * 0.5, "crouch")
	newbie.look = Vector3(66, 0.5, 1.5)
	for k in ["vera", "tolik", "belov", "grisha"]:
		people[k].look = Vector3(70, 1.0, 1.0)
	_place(d3, Vector3(70.0, 0, 1.8), PI * 0.5)
	_go(d3, [Vector3(70.0, 0, 1.8), Vector3(52.0, 0, 1.6)], 6.3)
	_at(0.2, func() -> void: _say("belov", people["belov"], "Contact! From the east!"))
	for i in 5:
		_at(0.9 + i * 0.13, func() -> void: _npc_shot(people["tolik"], d3.global_position + Vector3(0, 0.6, 0) + Vector3(randf_range(-1, 1), randf_range(-0.2, 0.5), randf_range(-1, 1))))
	_at(1.3, func() -> void: _npc_shot(people["belov"], d3.global_position + Vector3(0, 0.6, 0) + Vector3(0, 0.3, 1.2)))
	_at(1.55, func() -> void: _npc_shot(people["grisha"], d3.global_position + Vector3(0, 0.6, 0) + Vector3(0.5, 0.0, -1.4)))
	for i in 4:
		_at(2.05 + i * 0.12, func() -> void: _npc_shot(people["tolik"], d3.global_position + Vector3(0, 0.5, 0)))
	_at(2.3, func() -> void: _kill(d3, d3.global_position + Vector3(0, 0.5, 0), Vector3(1, 0.15, 0), Vector3(-5.0, 0.6, 0)))
	_at(3.2, func() -> void: _say("tolik", people["tolik"], "Dead."))
	_at(1.75, func() -> void: _say("grisha", people["grisha"], L_KID))
	_at(4.2, func() -> void: _say("vera", people["vera"], "Got one."))
	_at(5.4, func() -> void: _say("belov", people["belov"], L_CEASE))
	_at(5.6, func() -> void:
		for k in ["vera", "tolik", "belov", "grisha"]:
			people[k].pose = "stand"
			people[k].look = newbie.global_position + Vector3(0, 1.5, 0))
	_cam_fn = func(t: float) -> void:
		var from: Vector3 = world.ground.on(Vector3(58.5, 0, 2.6), 1.15)
		var look := Vector3(37.5, 1.3, -0.5)
		_put(from, look, 0.004)
		# on Vera first, then the dog runs into the near field
		var f: float = _fd(people["vera"].global_position + Vector3(0, 1.4, 0))
		_lens_set(85.0, 2.8, f)
	await _hold(6.6)

## 12. His eyes again, on the ground: the dead dog, the tinnitus, then Belov walking out.
func _s_after() -> void:
	_movers.clear()
	newbie.visible = false
	_fp(true, Vector3(57.4, 0, 0.5), -PI * 0.5)
	player.eye_h = 0.85
	player.drive_aim = false
	var b: Person = people["belov"]
	_show(b, Vector3(38.8, 0, 1.2), -PI * 0.5)
	b.pose = "stand"
	b.look = Vector3.INF
	_at(0.6, func() -> void: _go(b, [Vector3(38.8, 0, 1.2), Vector3(55.2, 0, 0.7)], 1.6, {"steps": "step_concrete", "db": -10.0}))
	_at(2.6, func() -> void: player.drive_low = true)
	_at(0.2, func() -> void: _fade_loop("cs_breath_run", -22.0, 6.0))
	_at(3.0, func() -> void: _fade_loop("cs_tinnitus", -60.0, 5.0))
	_at(5.2, func() -> void: _play2("cs_gate", -16.0))
	_at(6.4, func() -> void: _say("vera", null, L_ALIVE))
	var dead_at := _body_at(dogs[1], Vector3(59.5, 0, 0.8))
	_fy = _yaw_to(dead_at) + 0.5
	_fpp = -0.5
	_cam_fn = func(t: float) -> void:
		# down at the dog for a breath, then up at the gate
		var want_yaw := _yaw_to(dead_at) if t < 2.4 else _yaw_to(b.global_position)
		var want_pitch := -0.5 if t < 2.4 else -0.02
		_fy = lerp_angle(_fy, want_yaw, clampf(get_process_delta_time() * 1.4, 0.0, 1.0))
		_fpp = lerpf(_fpp, want_pitch, clampf(get_process_delta_time() * 1.2, 0.0, 1.0))
		_fp_look(_fy + sin(t * 1.7) * 0.006, _fpp + sin(t * 2.3) * 0.005)
		fp_lens.dof_blur_far_distance = lerpf(4.0, 30.0, _k(t, 2.0, 5.0))
	_music("intro_theme", -40.0)
	_fade_track(-1, -16.0, 10.0)
	await _hold(9.5)
	await _wait_say("belov", b, "Newbie. Report.")

## 13. On his feet: "What is this place?" Belov's answer, cut to what he talks about.
func _s_talk() -> void:
	var b: Person = people["belov"]
	if b.global_position.distance_to(Vector3(55.2, 0, 0.7)) > 0.4:
		_go(b, [b.global_position, Vector3(55.2, 0, 0.7)], 1.3, {"steps": "step_concrete", "db": -10.0})
	b.look = player.cam.global_position
	b.talking = true
	# he gets up and asks
	_cam_fn = func(t: float) -> void:
		player.eye_h = lerpf(0.85, 1.65, _k(t, 0.0, 1.4))
		_fp_look(_yaw_to(b.global_position), lerpf(-0.02, 0.03, _k(t, 0.0, 1.4)))
		fp_lens.dof_blur_far_distance = 8.0
	_at(0.2, func() -> void: _fade_loop("cs_breath_run", -60.0, 2.0))
	await _hold(1.4)
	await _wait_say("newbie", player, L_PACK)
	await _hold(st + 0.3)
	await _wait_say("newbie", player, "I'm new here. What is this place?")
	await _hold(st + 0.5)
	# Belov, and over his words, the outpost
	_unmove(b)
	b.walk = 0.0
	b.global_position = world.ground.on(Vector3(55.2, 0, 0.7))
	_fp(false)
	_show(newbie, player.global_position, player.rotation.y)
	newbie.pose = "stand"
	newbie.look = b.global_position + Vector3(0, 1.6, 0)
	b.look = newbie.global_position + Vector3(0, 1.6, 0)
	var dur := _say("belov", null, BELOV_HELLO)      # over the cutaways too: not from where he stands
	var marks := _marks(BELOV_HELLO, dur)
	var t0 := st
	# the rest of the camp, at their places
	_show(people["vera"], VERA_AT, atan2(-(WorldScript.CAMP.x - VERA_AT.x), -(WorldScript.CAMP.z - VERA_AT.z)), "clean")
	_show(people["grisha"], Vector3(12.45, 0, 4.4), atan2(-1.05, -0.5), "use")
	_show(people["tolik"], Vector3(3.0, 0, -13.4), 0.0, "watch")
	_show(people["kuzmich"], Vector3(-7.3, 0, 3.1), -PI * 0.5, "stand")
	people["kuzmich"].armed = false
	var vera: Person = people["vera"]
	var grisha: Person = people["grisha"]
	var tolik: Person = people["tolik"]
	var kuz: Person = people["kuzmich"]
	var view := {"n": 0}
	var set_view := func(n: int) -> void: view["n"] = n
	# sentence: 0 new one, 1 listen, 2 south-east, 3 nobody knows, 4 radio, 5 learn the camp (Kuzmich, Vera, Grisha), 6 tonight, 7 live till morning
	_at(t0 + marks[2], set_view.bind(1))
	_at(t0 + marks[3], set_view.bind(2))
	_at(t0 + marks[4], set_view.bind(3))
	_at(t0 + marks[5], set_view.bind(4))
	_at(t0 + marks[5] + (marks[6] - marks[5]) * 0.36, set_view.bind(5))
	_at(t0 + marks[5] + (marks[6] - marks[5]) * 0.68, set_view.bind(6))
	_at(t0 + marks[6], set_view.bind(7))
	_at(t0 + marks[7], set_view.bind(8))
	_at(t0 + marks[4] + 0.6, func() -> void: Sfx.at("radio_static", grisha.global_position + Vector3(-1, 1, -1), -14.0, 4.0))
	_at(t0 + marks[5] + (marks[6] - marks[5]) * 0.36 + 0.5, func() -> void: vera.look = cam.global_position)
	_at(t0 + marks[5] + 0.2, func() -> void: kuz.act("head-nod", {"only": ["neck", "head"], "in": 0.3, "out": 0.5}))
	_at(t0 + marks[5] + (marks[6] - marks[5]) * 0.68 + 0.3, func() -> void: grisha.look = cam.global_position)
	_at(t0 + marks[6] + 0.4, func() -> void: tolik.look = cam.global_position)
	_cam_fn = func(t: float) -> void:
		var lt := t - t0
		match int(view["n"]):
			0, 7:          # Belov, over the newbie's shoulder
				var bh := b.global_position + Vector3(0, 1.6, 0)
				var nh := newbie.global_position + Vector3(0, 1.62, 0)
				var side := (bh - nh).cross(Vector3.UP).normalized()
				_put(nh + side * 0.45 + Vector3(0, 0.05, 0) + (nh - bh).normalized() * 0.6, bh, 0.003)
				_lens_set(85.0, 2.0, _fd(bh))
			1:             # the plant on the skyline, long lens, high over the district
				_fog = 0.28
				_put(Vector3(96.0, 42.0, 101.0) + Vector3(lt * 0.25, -lt * 0.05, lt * 0.3), Vector3(505, 58, 615), 0.0012)
				_lens_set(110.0, 8.0, 650.0)
			2:             # the yard in the mist, from the gate
				_fog = 1.0
				_put(world.ground.on(Vector3(35.5 - lt * 0.12, 0, 0.8), 2.0), Vector3(6, 1.2, 12), 0.002)
				_lens_set(32.0, 4.0, 30.0)
			3:             # the dead radio, Grisha behind it: from his side of the table, above the grass
				var r: Vector3 = Game.places["radio"]["pos"] if Game.places.has("radio") else Vector3(13.5, 1.0, 5.5)
				var away := r - grisha.global_position
				away.y = 0.0
				away = away.normalized()
				var side := away.cross(Vector3.UP)
				_put(r + away * 1.4 + side * (0.4 + lt * 0.03) + Vector3(0, 1.1, 0), r + Vector3(0, 0.25, 0) - away * 0.7, 0.002)      # down over the table
				_lens_set(40.0, 2.2, _fd(r))
			4:             # Kuzmich at his door
				var kh := kuz.global_position + Vector3(0, 1.55, 0)
				_put(kh + Vector3(2.6, -0.1, -0.9), kh, 0.003)
				_lens_set(70.0, 2.0, _fd(kh))
			5:             # Vera by the fire with her rifle
				# seated at the fire: from in front of her, a little to her right
				var vh := vera.global_position + Vector3(0, 0.5, 0)       # bent over the rifle: her head is low
				var vf := -vera.global_basis.z
				var vr := vera.global_basis.x
				_put(vh + vf * 2.4 + vr * 0.8 + Vector3(0, 0.55, 0), vh + Vector3(0, -0.05, 0), 0.003)      # across the fire, a little down at her
				_lens_set(60.0, 2.0, _fd(vh))
			6:             # Grisha at the radio
				var gh := grisha.global_position + Vector3(0, 1.45, 0)
				var gf := -grisha.global_basis.z
				var gr := grisha.global_basis.x
				_put(gh + gf * 2.0 - gr * 0.8 + Vector3(0, 0.25, 0), gh, 0.003)      # in front of him, over his work
				_lens_set(50.0, 2.0, _fd(gh))
			8:             # Tolik at the north fence, looking out
				var th := tolik.global_position + Vector3(0, 1.75, 0)
				var tf := -tolik.global_basis.z
				var tr := tolik.global_basis.x
				_put(th + tf * 2.4 + tr * 1.0 + Vector3(0, -0.1, 0), th + Vector3(0, -0.15, 0), 0.003)      # from the gate: the mask, the camp behind him
				_lens_set(60.0, 2.2, _fd(th))
	await _hold(t0 + dur + 0.6)

## 14. Tolik's word on the Zone, then up over the outpost to the plant, and the title.
func _s_title() -> void:
	_movers.clear()
	var tolik: Person = people["tolik"]
	var b: Person = people["belov"]
	b.talking = false
	# everyone at the fire now; the newbie walks in
	_show(tolik, Vector3(3.6, 0, 8.6), atan2(1.0, 5.4), "stand")    # turned to the newbie, who comes from the gate side
	_show(people["vera"], VERA_AT, atan2(-(WorldScript.CAMP.x - VERA_AT.x), -(WorldScript.CAMP.z - VERA_AT.z)), "clean")
	_show(people["grisha"], Vector3(3.2, 0, 13.6), -PI * 0.6, "stand")
	_show(b, Vector3(9.2, 0, 9.4), PI * 0.25, "guard")
	_show(newbie, Vector3(2.6, 0, 3.2), PI)
	_show(people["kuzmich"], Vector3(-7.3, 0, 3.1), -PI * 0.5, "stand")
	newbie.look = tolik.global_position + Vector3(0, 1.7, 0)
	tolik.look = newbie.global_position + Vector3(0, 1.6, 0)
	_cam_fn = func(t: float) -> void:
		var th := tolik.global_position + Vector3(0, 1.72, 0)
		var nh := newbie.global_position + Vector3(0, 1.6, 0)
		_put(nh + Vector3(0.5, 0.05, -0.35), th, 0.003)
		_lens_set(85.0, 2.0, _fd(th))
	await _hold(0.4)
	await _wait_say("tolik", tolik, "Zone is alive. It watches you. Respect it, and it lets you live.")
	tolik.look = Vector3.INF
	_go(newbie, [newbie.global_position, Vector3(4.6, 0, 9.0)], 1.3, {"steps": "step_gravel", "db": -14.0})
	var t0 := st
	_at(t0 + 0.6, func() -> void: _say("grisha", people["grisha"], L_WELCOME))
	# the crane: from the fire up over the yard, the district and the plant beyond
	_play2("cs_swell", -10.0, 0.0, 0.0, 4.5)
	_at(t0 + 5.0, func() -> void: _play2("cs_riser", -10.0))
	_fade_track(-1, -6.0, 6.0)
	_at(t0 + 8.2, func() -> void: _title_slam())
	_at(t0 + 8.2, func() -> void: _play2("cs_braam", -2.0); _play2("impact_deep", 0.0); _play2("em_boom", -10.0))
	_at(t0 + 15.0, func() -> void: _fade_black(1.0, 3.5); _fade_track(-1, -60.0, 4.0); _fade_loop("amb_ext_wind", -60.0, 4.0))
	_cam_fn = func(t: float) -> void:
		var k := _k(t - t0, 0.0, 9.5)
		var k2 := _k(t - t0, 7.5, 18.0)
		# high enough at the end that the plant on the skyline clears the roofs of the flats
		var from := Vector3(1.0, 1.5, 0.5).lerp(Vector3(-24.0, 44.0, -30.0), k).lerp(Vector3(-27.0, 50.0, -33.0), k2)
		var look := Vector3(6.0, 1.2, 12.0).lerp(Vector3(170.0, 22.0, 150.0), _k(t - t0, 1.0, 10.0))
		_fog = lerpf(1.0, 0.32, k)          # the air clears as we rise: the plant on the skyline behind the title
		_put(from, look, 0.0015)
		_lens_set(lerpf(28.0, 24.0, k), lerpf(2.8, 8.0, k), lerpf(8.0, 300.0, k))
	await _hold(t0 + 19.0)

# ================================================================== camera

## Where the camera stands and looks, with a little hand in it.
func _put(from: Vector3, to: Vector3, hand := 0.0) -> void:
	cam.global_position = from
	if from.distance_to(to) > 0.01:
		cam.look_at(to, Vector3.UP)
	var t := _hand_t
	var a := hand
	cam.rotate_object_local(Vector3.RIGHT, (sin(t * 1.13) * 0.6 + sin(t * 2.71 + 1.3) * 0.3 + sin(t * 6.3 + 0.4) * 0.1) * a)
	cam.rotate_object_local(Vector3.UP, (sin(t * 0.87 + 2.0) * 0.6 + sin(t * 2.23 + 0.2) * 0.3 + sin(t * 5.1 + 2.4) * 0.1) * a)
	cam.rotate_object_local(Vector3.BACK, sin(t * 0.61 + 0.7) * a * 0.5)

## The lens: focal length (mm, full frame), aperture (f-number), focus distance (m).
func _lens_set(mm: float, f: float, focus: float) -> void:
	lens.frustum_focal_length = mm
	lens.exposure_aperture = f
	lens.frustum_focus_distance = clampf(focus, 0.3, 2000.0)

## How far a point is in front of the lens (along its axis): the focus distance for it.
func _fd(p: Vector3) -> float:
	return maxf(0.3, (p - cam.global_position).dot(-cam.global_basis.z))

## Your own eyes and gun (player.gd), or the film camera.
func _fp(on: bool, at := Vector3.INF, yaw := 0.0) -> void:
	player.visible = on
	player.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on:
		if at != Vector3.INF:
			player.global_position = world.ground.on(at, 0.05)
			player.velocity = Vector3.ZERO
			player.drive = Vector3.ZERO          # a walk left over from an earlier shot would carry you off
			player.rotation.y = yaw
			player.cam.rotation = Vector3.ZERO
		player.cam.attributes = fp_lens
		player.eye_h = 1.65
		player.cam.current = true
	else:
		player.drive = Vector3.ZERO
		cam.current = true

func _fp_look(yaw: float, pitch: float) -> void:
	player.rotation.y = yaw
	player.cam.rotation.x = pitch

func _yaw_to(p: Vector3) -> float:
	var d := p - player.global_position
	return atan2(-d.x, -d.z)

## A shot of yours at that point: the real gun, its sound, flash and kick, and the hole it makes.
func _fp_shot(at: Vector3) -> void:
	var from: Vector3 = player.cam.global_position
	var to: Vector3 = (at - from).normalized()
	var yaw := atan2(-to.x, -to.z)
	player.rotation.y = lerp_angle(player.rotation.y, yaw, 0.6)
	player.fire_now()

# ================================================================== people and dogs

func _man(key: String, kind: String, armed := true) -> Person:
	var p := Person.make(kind, "stand", armed)
	p.name = "Cine_" + key
	add_child(p)
	people[key] = p
	return p

func _show(p: Person, at: Vector3, yaw: float, pose := "") -> void:
	p.visible = true
	_unmove(p)
	p.walk = 0.0
	if pose != "":
		p.pose = pose
	p.global_position = world.ground.on(at)
	p.rotation.y = yaw

func _place(n: Node3D, at: Vector3, yaw: float) -> void:
	n.visible = true
	n.global_position = world.ground.on(at)
	n.rotation.y = yaw

func _dog(at: Vector3, yaw: float) -> Beast:
	var d := Beast.make("dog")
	add_child(d)
	d.global_position = world.ground.on(at)
	d.rotation.y = yaw
	dogs.append(d)
	return d

## Along these points (on the ground) at this speed, facing the way it goes.
## o: "steps" (sound set), "db", "face" (a point to keep facing), "done" (Callable).
func _go(n: Node3D, pts: Array, speed: float, o := {}) -> void:
	_unmove(n)
	var ps: Array = []
	for q in pts:
		ps.append(Vector3(q.x, 0, q.z))
	_movers.append({"n": n, "pts": ps, "s": 0.0, "v": speed, "o": o, "stride": randf() * 0.5})

func _unmove(n: Node3D) -> void:
	for m in _movers.duplicate():
		if m["n"] == n:
			_movers.erase(m)

func _move(m: Dictionary, delta: float) -> void:
	var n: Node3D = m["n"]
	if not is_instance_valid(n) or ("dead" in n and n.dead):
		_movers.erase(m)
		return
	var pts: Array = m["pts"]
	var v: float = m["v"]
	m["s"] = float(m["s"]) + v * delta
	var s: float = m["s"]
	var at: Vector3 = pts[0]
	var dir := Vector3.FORWARD
	var left := s
	var arrived := true
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l := a.distance_to(b)
		if left <= l:
			at = a.lerp(b, left / maxf(l, 0.001))
			dir = (b - a).normalized()
			arrived = false
			break
		left -= l
		at = b
		dir = (b - a).normalized()
	n.global_position = world.ground.on(at)
	var o: Dictionary = m["o"]
	var face_yaw := atan2(-dir.x, -dir.z)
	var want := face_yaw
	if o.has("face"):
		var f: Vector3 = o["face"] - n.global_position
		want = atan2(-f.x, -f.z)
	n.rotation.y = lerp_angle(n.rotation.y, want, clampf(delta * 7.0, 0.0, 1.0))
	n.set("walk", 0.0 if arrived else v)
	if n is Person:
		n.heading = wrapf(face_yaw - n.rotation.y, -PI, PI)
	if o.has("steps") and not arrived:
		m["stride"] = float(m["stride"]) + v * delta
		if float(m["stride"]) > (1.15 if v > 3.5 else 0.72):
			m["stride"] = 0.0
			Sfx.at(o["steps"], n.global_position + Vector3(0, 0.05, 0), float(o.get("db", -8.0)) + (5.0 if v > 3.5 else 0.0), 4.0, 0.1)
	if arrived:
		_movers.erase(m)
		if o.has("done"):
			(o["done"] as Callable).call()

## Where a dog that was shot came to rest (its ragdoll), or `or_else`.
func _body_at(d: Beast, or_else: Vector3) -> Vector3:
	if d.has_meta("body") and is_instance_valid(d.get_meta("body")):
		return (d.get_meta("body") as Ragdoll).lying().origin
	return or_else

## A dog in the air from a to b, as high as h, over `sec` seconds.
func _leap(d: Beast, a: Vector3, b: Vector3, h: float, sec: float) -> void:
	var tw := create_tween()
	d.set_meta("leap", tw)
	tw.tween_method(func(k: float) -> void:
		var p := a.lerp(b, k)
		p.y = lerpf(world.ground.at(a.x, a.z), world.ground.at(b.x, b.z), k) + sin(k * PI) * h
		d.global_position = p, 0.0, 1.0, sec)

func _unleap(d: Beast) -> void:
	if d.has_meta("leap"):
		(d.get_meta("leap") as Tween).kill()
		d.remove_meta("leap")

## Shot dead: blood, the yelp, and it falls as a body (the game's own ragdoll).
func _kill(d: Beast, at: Vector3, dir: Vector3, moving: Vector3) -> void:
	if d.dead:
		return
	_unmove(d)
	d.dead = true
	d.walk = 0.0
	d.look = Vector3.INF
	Fx.now.blood(at, dir, true)
	Sfx.at("hit_body", at, 3.0, 10.0, 0.1)
	Sfx.at("imp_flesh", at, 0.0, 8.0, 0.1)
	Sfx.at("dog_die", at + Vector3(0, 0.3, 0), 3.0, 14.0, 0.08)
	var floor_y: float = world.ground.at(d.global_position.x, d.global_position.z) - 1.5
	var r := Ragdoll.drop(d, "dog", moving, at, dir, 34.0, floor_y)
	d.set_meta("body", r)
	r.settled.connect(func() -> void: Fx.now.pool(r.lying().origin + Vector3.UP * 0.02, 1.2), CONNECT_ONE_SHOT)

## A stalker's shot at a point: flash at the barrel, the sound, a tracer, and what it hits.
func _npc_shot(p: Person, at: Vector3) -> void:
	if not p.has_meta("barrel") and p.gun:
		var b := Fx.make_flash(1.3)
		b.position = Vector3(0, 0.06, -0.62)
		p.gun.add_child(b)
		p.set_meta("barrel", b)
	var from := p.global_position + Vector3(0, 1.45, 0)
	var barrel: Node3D = p.get_meta("barrel", null)
	if barrel and p.gun and p.gun.visible:
		Fx.fire_flash(barrel, 1.3)
		from = barrel.global_position
	Fx.now.muzzle_light(from, 1.2, 9.0)
	p.kick()
	Sfx.at("npc_shot", from, 1.0, 30.0, 0.06)
	var dir := (at - from).normalized()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, Game.LAYER_WORLD))
	Fx.now.tracer(from, hit.position if hit else at)
	if hit:
		main.bullet_hit(hit, dir)
	var ear: Vector3 = cam.global_position if cam.current else player.cam.global_position
	var c := Geometry3D.get_closest_point_to_segment(ear, from, at)
	if c.distance_to(ear) < 3.0 and from.distance_to(ear) > 5.0:
		Sfx.at("whiz", c, 2.0, 4.0)

## Slow motion: the world and every sound, eased to this speed.
func _slow(to: float, sec: float) -> void:
	if sec <= 0.0:
		Engine.time_scale = to
		AudioServer.playback_speed_scale = 1.0 if to >= 1.0 else lerpf(0.55, 1.0, to)
		return
	var from := Engine.time_scale
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(k: float) -> void:
		Engine.time_scale = lerpf(from, to, k)
		AudioServer.playback_speed_scale = lerpf(0.55, 1.0, clampf(Engine.time_scale, 0.0, 1.0)), 0.0, 1.0, sec)

# ================================================================== voices

## Say a recorded line (Voice.recorded) from this person (or over the radio, or in your own head
## when `from` is the player or null). Shows the subtitle and returns how long it lasts.
func _say(voice: String, from: Node3D, text: String, radio := false) -> float:
	# a test film (sound off) still times each line by its recording
	var path := Voice.recorded(voice, text) if Voice.enabled or capture != "" else ""
	var dur := 1.4 + text.length() * 0.065
	if path != "":
		var s := AudioStreamOggVorbis.load_from_file(path)
		if s:
			dur = s.get_length()
			var p: Node
			if radio or from == null or from == player:
				var a := AudioStreamPlayer.new()
				a.bus = "Radio" if radio else "Voice"
				a.volume_db = 1.0 if radio else 2.0
				p = a
				add_child(a)
			else:
				var a3 := AudioStreamPlayer3D.new()
				a3.bus = "Voice"
				a3.unit_size = 16.0
				a3.max_distance = 120.0
				a3.volume_db = 6.0
				a3.position = Vector3(0, 1.6, 0)
				from.add_child(a3)
				p = a3
			p.stream = s
			p.finished.connect(p.queue_free)
			p.play()
	_subtitle(WHO.get(voice, voice), text.replace("...krrk...", "").strip_edges(), dur, radio)
	return dur

func _wait_say(voice: String, from: Node3D, text: String) -> void:
	var dur := _say(voice, from, text)
	await _hold(st + dur * maxf(Engine.time_scale, 0.001) + 0.25)

## The text cut into sentences, each shown for its share of the time.
func _subtitle(who: String, text: String, dur: float, radio := false) -> void:
	var parts := _sentences(text)
	var marks := _marks(text, dur)
	for i in parts.size():
		var a: float = _clock + marks[i]
		var b: float = _clock + (marks[i + 1] if i + 1 < marks.size() else dur) + 0.15
		# a long sentence goes up in pieces, at its commas, so it stays on one line
		var bits := _chunks(parts[i])
		var all := 0.0
		for c in bits:
			all += float((c as String).length()) + 3.0
		var at := a
		for j in bits.size():
			var len: float = (b - a) * (float((bits[j] as String).length()) + 3.0) / all
			_subs.append([at, at + len, who, bits[j], radio])
			at += len

## A sentence cut at commas, colons and semicolons into pieces of at most about 60 letters.
static func _chunks(s: String) -> Array:
	if s.length() <= 62:
		return [s]
	var best := -1
	for i in s.length():
		if s[i] in [",", ":", ";"] and i + 1 < s.length() and s[i + 1] == " ":
			if best < 0 or absf(i - s.length() * 0.5) < absf(best - s.length() * 0.5):
				best = i
	if best < 0:
		return [s]
	return _chunks(s.substr(0, best + 1).strip_edges()) + _chunks(s.substr(best + 1).strip_edges())

static func _sentences(text: String) -> Array:
	var out: Array = []
	var cur := ""
	for i in text.length():
		cur += text[i]
		var c := text[i]
		var nxt := text[i + 1] if i + 1 < text.length() else " "
		if (c in [".", "?", "!"]) and nxt == " " and not cur.ends_with("...") and cur.strip_edges().length() > 2:
			out.append(cur.strip_edges())
			cur = ""
	if cur.strip_edges() != "":
		out.append(cur.strip_edges())
	return out

## When each sentence starts, in seconds, if the line lasts `dur`.
static func _marks(text: String, dur: float) -> Array:
	var parts := _sentences(text)
	var total := 0.0
	for p in parts:
		total += float(p.length()) + 6.0
	var out: Array = []
	var acc := 0.0
	for p in parts:
		out.append(acc / total * dur)
		acc += float(p.length()) + 6.0
	return out

# ================================================================== sound

func _loop(name: String, db: float, bus: String) -> AudioStreamPlayer:
	if _loops.has(name):
		return _loops[name]
	var p := AudioStreamPlayer.new()
	p.stream = Sfx.stream(name, true)
	p.bus = bus
	p.volume_db = db
	add_child(p)
	p.play()
	_loops[name] = p
	return p

func _fade_loop(name: String, db: float, sec: float) -> void:
	if not _loops.has(name):
		return
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_loops[name], "volume_db", db, sec)

## A sound with no place: in your head, or the score's own hits.
func _play2(name: String, db: float, from := 0.0, fade_in := 0.0, length := 0.0) -> void:
	var s := Sfx.pick(name)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Music" if name.begins_with("cs_") or name in ["impact_deep", "em_boom", "em_braam"] else "World"
	p.volume_db = db if fade_in <= 0.0 else -40.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play(from)
	if fade_in > 0.0:
		var tw := create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(p, "volume_db", db, fade_in)
	if length > 0.0:
		var tw2 := create_tween()
		tw2.set_ignore_time_scale(true)
		tw2.tween_interval(length)
		tw2.tween_property(p, "volume_db", -60.0, 1.5)
		tw2.tween_callback(p.queue_free)

func _music(file: String, db: float) -> AudioStreamPlayer:
	var s := AudioStreamOggVorbis.load_from_file("res://assets/music/%s.ogg" % file)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Music"
	p.volume_db = db
	add_child(p)
	p.play()
	_tracks.append(p)
	return p

## A piece that comes in at once, on the beat of the action.
func _music_hard(file: String, db: float) -> void:
	_music(file, db)

## Fade a track (an index into _tracks; -1 is the newest).
func _fade_track(i: int, db: float, sec: float) -> void:
	if _tracks.is_empty():
		return
	var p: AudioStreamPlayer = _tracks[i] if i >= 0 else _tracks[_tracks.size() - 1]
	if not is_instance_valid(p):
		return
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(p, "volume_db", db, sec)

func _stop_tracks(sec: float) -> void:
	for p in _tracks:
		if is_instance_valid(p) and p.playing:
			var tw := create_tween()
			tw.set_ignore_time_scale(true)
			tw.tween_property(p, "volume_db", -60.0, sec)
			tw.tween_callback(p.stop)

# ================================================================== picture

const GRADE := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float grain = 0.045;
uniform float vignette = 0.42;
uniform float aberration = 0.0016;
uniform float desat = 0.28;
uniform float contrast = 0.18;
uniform float flash = 0.0;
uniform float seed = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	vec3 c;
	c.r = texture(screen, uv - d * aberration).r;
	c.g = texture(screen, uv).g;
	c.b = texture(screen, uv + d * aberration).b;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l), desat);
	// cold shadows, a little warmth in the light
	c *= mix(vec3(0.90, 0.99, 1.05), vec3(1.05, 1.0, 0.92), smoothstep(0.15, 0.75, l));
	c = mix(c, c * c * (3.0 - 2.0 * c), contrast);
	c *= 1.0 - vignette * smoothstep(0.15, 0.85, length(d * vec2(1.25, 1.0)));
	float n = fract(sin(dot(uv * 1024.0 + seed, vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * grain;
	c = mix(c, vec3(1.0, 0.96, 0.9), flash);
	COLOR = vec4(c, 1.0);
}
"""

func _make_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 15
	add_child(ui)
	var g := ColorRect.new()
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GRADE
	_grade.shader = sh
	g.material = _grade
	ui.add_child(g)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(b)
		_bars.append(b)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_black)      # under the words: the radio in the dark opening is read too
	var font: Font = load("res://assets/fonts/RobotoCondensed.ttf")
	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = 26
	ls.font_color = Color(0.92, 0.9, 0.86)
	ls.outline_size = 6
	ls.outline_color = Color(0, 0, 0, 0.85)
	_sub.label_settings = ls
	ui.add_child(_sub)
	_sub_who = Label.new()
	_sub_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lw := ls.duplicate() as LabelSettings
	lw.font_size = 17
	lw.font_color = Color(0.94, 0.72, 0.42)
	_sub_who.label_settings = lw
	ui.add_child(_sub_who)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lc := LabelSettings.new()
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/fonts/RobotoCondensed.ttf")
	fv.spacing_glyph = 9
	lc.font = fv
	lc.font_size = 22
	lc.font_color = Color(0.95, 0.93, 0.88)
	lc.outline_size = 4
	lc.outline_color = Color(0, 0, 0, 0.55)
	lc.shadow_color = Color(0, 0, 0, 0.5)
	lc.shadow_size = 10
	_caption.label_settings = lc
	_caption.modulate.a = 0.0
	ui.add_child(_caption)
	_hint = Label.new()
	var lh := LabelSettings.new()
	lh.font = font
	lh.font_size = 15
	lh.font_color = Color(0.8, 0.78, 0.72, 0.75)
	_hint.label_settings = lh
	_hint.modulate.a = 0.0
	ui.add_child(_hint)
	_title = Control.new()
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.visible = false
	ui.add_child(_title)

func _tick_ui(real: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var bh := vs.y * 0.128 * _bar
	_bars[0].position = Vector2.ZERO
	_bars[0].size = Vector2(vs.x, bh)
	_bars[1].position = Vector2(0, vs.y - bh)
	_bars[1].size = Vector2(vs.x, bh + 1.0)
	_grade.set_shader_parameter("seed", fmod(_clock * 37.0, 97.0))
	# subtitles in the lower bar
	var now: Array = []
	for s in _subs:
		if _clock >= float(s[0]) and _clock < float(s[1]):
			now = s
	_sub.text = now[3] if not now.is_empty() else ""
	_sub_who.text = (now[2] as String).to_upper() if not now.is_empty() else ""
	_sub.label_settings.font_color = Color(0.62, 0.82, 0.92) if not now.is_empty() and now[4] else Color(0.92, 0.9, 0.86)
	# sized to the screen: the name and the line fit in the lower bar at any resolution
	var fs := maxi(12, roundi(vs.y * 0.031))
	_sub.label_settings.font_size = fs
	_sub.label_settings.outline_size = maxi(3, roundi(fs * 0.22))
	_sub_who.label_settings.font_size = maxi(9, roundi(fs * 0.62))
	_sub_who.label_settings.outline_size = maxi(2, roundi(fs * 0.15))
	var w := minf(vs.x * 0.86, 1600.0)
	var lh := float(fs) * 1.25
	var wh := float(fs) * 0.8
	var block := lh + wh
	var top := vs.y - maxf(bh, block + 8.0) * 0.5 - block * 0.5
	_sub_who.size = Vector2(w, wh)
	_sub_who.position = Vector2((vs.x - w) * 0.5, top)
	_sub.size = Vector2(w, lh)
	_sub.position = Vector2((vs.x - w) * 0.5, top + wh - float(fs) * 0.1)
	_caption.label_settings.font_size = maxi(14, roundi(vs.y * 0.03))
	_caption.size = Vector2(vs.x, vs.y * 0.05)
	_caption.position = Vector2(0, vs.y * 0.70)
	_hint.position = Vector2(vs.x - 190.0, vs.y - 30.0)

func _letterbox(to: float, sec: float) -> void:
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(self, "_bar", to, sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _fade_black(to: float, sec: float) -> void:
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_black, "color:a", to, sec).set_trans(Tween.TRANS_SINE)

func _caption_show(text: String, at: float, until: float) -> void:
	_caption.text = text
	_at(at, func() -> void:
		var tw := create_tween()
		tw.tween_property(_caption, "modulate:a", 1.0, 1.8))
	_at(until, func() -> void:
		var tw := create_tween()
		tw.tween_property(_caption, "modulate:a", 0.0, 1.6))

# ------------------------------------------------------------------ the title

const TITLE_SHADER := """
shader_type canvas_item;
uniform float sweep = -0.5;
uniform float burn = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float x = SCREEN_UV.x + (SCREEN_UV.y - 0.5) * 0.35;
	float b = exp(-pow((x - sweep) * 9.0, 2.0));
	c.rgb += vec3(1.0, 0.86, 0.66) * b * 0.9 * c.a;
	c.rgb = mix(c.rgb, vec3(1.0, 0.55, 0.25), burn * c.a);
	COLOR = c;
}
"""

func _title_slam() -> void:
	var vs := get_viewport().get_visible_rect().size
	_title.visible = true
	for c in _title.get_children():
		c.queue_free()
	_flash(0.85, 0.9)
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/fonts/StardosStencil-Bold.ttf")
	fv.spacing_glyph = int(vs.y * 0.012)
	var ls := LabelSettings.new()
	ls.font = fv
	ls.font_size = int(vs.y * 0.155)
	ls.font_color = Color(0.93, 0.9, 0.83)
	ls.shadow_color = Color(1.0, 0.36, 0.1, 0.42)
	ls.shadow_size = int(vs.y * 0.03)
	ls.shadow_offset = Vector2.ZERO
	var t := Label.new()
	t.text = "ZONE OUTPOST"
	t.label_settings = ls
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.size = Vector2(vs.x, vs.y * 0.3)
	t.position = Vector2(0, vs.y * 0.33)
	t.pivot_offset = t.size * 0.5
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = TITLE_SHADER
	mat.shader = sh
	t.material = mat
	_title.add_child(t)
	# a darker sky behind the letters
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.add_child(shade)
	_title.move_child(shade, 0)
	var line := ColorRect.new()
	line.color = Color(0.95, 0.55, 0.25, 0.85)
	line.size = Vector2(0, 2)
	line.position = Vector2(vs.x * 0.5, vs.y * 0.635)
	_title.add_child(line)
	var sub := Label.new()
	var sv := FontVariation.new()
	sv.base_font = load("res://assets/fonts/RobotoCondensed.ttf")
	sv.spacing_glyph = int(vs.y * 0.011)
	var ss := LabelSettings.new()
	ss.font = sv
	ss.font_size = int(vs.y * 0.028)
	ss.font_color = Color(0.92, 0.9, 0.85)
	ss.shadow_color = Color(0, 0, 0, 0.6)
	ss.shadow_size = 6
	sub.label_settings = ss
	sub.text = "HOLD THE FENCE.  LIVE TILL MORNING."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(vs.x, 40)
	sub.position = Vector2(0, vs.y * 0.655)
	sub.modulate.a = 0.0
	_title.add_child(sub)
	var dust := CPUParticles2D.new()
	dust.position = Vector2(vs.x * 0.5, vs.y * 0.5)
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(vs.x * 0.55, vs.y * 0.34)    # inside the picture, not over the bars
	dust.amount = 160
	dust.lifetime = 6.0
	dust.preprocess = 6.0
	dust.direction = Vector2(1, -0.3)
	dust.spread = 25.0
	dust.initial_velocity_min = 8.0
	dust.initial_velocity_max = 30.0
	dust.gravity = Vector2(0, -4)
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 3.2
	dust.color = Color(0.95, 0.75, 0.55, 0.35)
	_title.add_child(dust)
	# the slam, then a slow push in; the glow burns off; a light runs across
	t.scale = Vector2.ONE * 1.22
	t.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(t, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "modulate:a", 1.0, 0.08)
	tw.tween_property(shade, "color:a", 0.45, 0.6)
	tw.chain().tween_property(t, "scale", Vector2.ONE * 1.06, 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	mat.set_shader_parameter("burn", 0.8)
	var tb := create_tween()
	tb.tween_method(func(v: float) -> void: mat.set_shader_parameter("burn", v), 0.8, 0.0, 1.6)
	var ts := create_tween()
	ts.tween_interval(0.9)
	ts.tween_method(func(v: float) -> void: mat.set_shader_parameter("sweep", v), -0.3, 1.4, 2.6).set_trans(Tween.TRANS_SINE)
	var tl := create_tween()
	tl.tween_interval(0.5)
	tl.set_parallel(true)
	tl.tween_property(line, "size:x", vs.x * 0.34, 1.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tl.tween_property(line, "position:x", vs.x * 0.33, 1.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tl.chain().tween_property(sub, "modulate:a", 1.0, 1.5)
	# a floodlight that doesn't quite want to come on
	var fl := create_tween()
	for i in 5:
		fl.tween_property(t, "modulate:a", randf_range(0.35, 0.7), 0.04)
		fl.tween_property(t, "modulate:a", 1.0, 0.05 + randf() * 0.06)
	# and the picture shakes with the hit
	_shake_cam(0.9)

func _flash(power: float, sec: float) -> void:
	_grade.set_shader_parameter("flash", power)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(v: float) -> void: _grade.set_shader_parameter("flash", v), power, 0.0, sec).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)

func _shake_cam(sec: float) -> void:
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		cam.h_offset = sin(k * 90.0) * 0.06 * (1.0 - k)
		cam.v_offset = cos(k * 77.0) * 0.05 * (1.0 - k), 0.0, 1.0, sec)

## Eased 0..1 as t goes from a to b.
static func _k(t: float, a: float, b: float) -> float:
	return smoothstep(0.0, 1.0, clampf((t - a) / maxf(b - a, 0.001), 0.0, 1.0))

## Every line the film speaks, as [voice, text], for the voice list (main.gd --voicelines).
static func spoken() -> Array:
	return [["sasha", "...krrk... this is... Orlov..."], ["sasha", "...the heart... it is calling them... every night..."],
		["newbie", L_EASY], ["newbie", L_BACK], ["newbie", L_EMPTY], ["newbie", L_HELP], ["vera", L_DOWN],
		["belov", "Contact! From the east!"], ["grisha", L_KID], ["tolik", "Dead."], ["vera", "Got one."], ["belov", L_CEASE],
		["vera", L_ALIVE], ["belov", "Newbie. Report."], ["newbie", L_PACK], ["newbie", "I'm new here. What is this place?"],
		["belov", BELOV_HELLO], ["tolik", "Zone is alive. It watches you. Respect it, and it lets you live."], ["grisha", L_WELCOME]]
