extends Node3D
## The opening of a new game, played in the game itself before you get control:
## a radio voice in the dark, the plant at dusk, the newbie walking in from the
## highway with his torch, a dog pack on the east lane, a dog that brings him down
## at the outpost's east gate, the stalkers walking out firing, Belov telling him
## where he is, and the title.
##
## Everything is the game's own: its world, sky and weather, the stalkers' bodies
## and clips, the dogs and their ragdolls, your own gun in first person, the
## recorded voices (Voice.recorded; the film's are acted, voice/film_vo.py) and the
## sounds. The camera is a physical one (CameraAttributesPhysical): a real focal
## length, aperture and focus distance per shot, so the depth of field is what that
## lens would give.
##
## In first person the film moves your head itself (_head_to, _fp_apply): a spring
## that starts quickly and settles, a dip and a lean through a fast turn, heavier
## steps than in play, recoil that climbs and comes back, all apart from the gun's
## own sway. Your shots hit the dogs where you look (_fp_fire).
##
## Hold Space, Enter or Esc to skip.
##
## Tests (main.gd --intro=<folder>, run with --fixed-fps): saves a frame every
## --intro-every=<n> frames as <shot>_<time>.jpg; --intro-from=<shot> and
## --intro-to=<shot> play only part of it.

signal finished
signal tick

const SHOTS := ["radio", "plant", "boots", "road", "profile", "lane", "pack", "turn", "run", "leap", "down", "pinned", "gate", "after", "talk", "title"]
const WHO := {"belov": "Major Belov", "vera": "Vera", "tolik": "Tolik", "grisha": "Grisha", "kuzmich": "Kuzmich", "newbie": "Newbie", "sasha": "Radio"}
const BELOV_HELLO := "You're the new one. Listen. Every night they come from the south-east, from the plant, and every morning I count who is left. Nobody knows what drives them. The radio has been dead for a week, so we are deaf as well. Tonight, you rest. In the morning, learn the camp: Kuzmich sells, Vera patches you up, Grisha fixes things. Tomorrow night you hold the fence with us. Live till morning, and I'll have real work for you."
# The film's lines; their delivery is in voice/film.json (recorded by voice/film_vo.py).
const L_EASY := "Easy... Just a dog. Just a dog."
const L_BACK := "Get back! Get back!"
const L_EMPTY := "Fuck!"
const L_OFF := "Get off me! Get off!"
const L_DOWN := "Get down, kid!"
const L_KID := "Mind the kid! Don't hit the kid!"
const L_CEASE := "Cease fire! Cease fire."
const L_ALIVE := "He's breathing. Lucky boy."
const L_PACK := "D-dogs... a wh-whole pack... F-from the highway!"
const L_WELCOME := "Welcome to the outpost, newbie."
const NPP := Vector3(560, 40, 450)
const GATE := Vector3(38.5, 0, 0)
const VERA_AT := Vector3(6.9, 0, 9.6)          # by the fire, clear of the benches (npc.gd RING[3])
const DOWN_AT := Vector3(57.4, 0, 0.5)         # where the dog brings him down, short of the gate
const SKIP_HOLD := 0.9
const HIT_GAP := 1.05             # the dog's middle from his, as its jaws reach his chest
const EVENING := 20.0 * 60.0 + 20.0      # the sun just down: the light going, not yet night
const WorldScript := preload("res://scripts/world.gd")
const PlayerScript := preload("res://scripts/player.gd")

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
var _hand_t := 0.0
var _minutes := EVENING
var _fog := 1.0               # this shot's air: 1 as the weather has it, less to see further
var _expo := 1.0              # how bright the film camera takes the night
var _fill: OmniLight3D        # a faint light by the lens, for faces in the dark

# your own head (first person): where it turns to and how fast, the recoil, the lean
var _fy := 0.0
var _fpp := 0.0
var _fyv := 0.0
var _fppv := 0.0
var _rec := Vector2.ZERO
var _rec_v := Vector2.ZERO
var _roll := 0.0
var _nerves := 1.0            # how much the head wanders and shakes
var _walk := 0.0              # metres a second, eased
var _dip := 0.0               # how far the head sinks (a crouch, a flinch)
# where your hands point: their own slower spring, so the head looks about on its own
var _hy := 0.0
var _hp := 0.0
var _hyv := 0.0
var _hpv := 0.0
var _free := 0.0              # 0: the gun follows the eye, as in play; 1: the hands go their own way

var people := {}              # key -> Person
var dogs: Array = []
var newbie: Person

# picture and sound
var ui: CanvasLayer
var _grade: ShaderMaterial
var _splat: ShaderMaterial
var _splat_tw: Tween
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
var _tracks := {}             # name -> AudioStreamPlayer
var _was := {}
var _verb := -1               # the outdoor reverb bus this film adds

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
	_fill = OmniLight3D.new()
	_fill.light_color = Color(0.7, 0.8, 1.0)
	_fill.light_energy = 0.0
	_fill.omni_range = 5.0
	_fill.shadow_enabled = false
	cam.add_child(_fill)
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
		_music("intro_drone", -6.0)
		_loop("cs_wind_night", -14.0, "World")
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
		_expo = 1.0
		_fill.light_energy = 0.0
		_free = 0.0
		print("[intro] shot ", s)
		_fresh_air()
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
	# a raw evening: wind, low mist in the yards
	main.weather.fixed = true
	Game.overcast = 0.42
	Game.wind = 0.6
	Game.rain = 0.0
	Game.mist = 0.45
	Game.mist_override = 0.45
	Game.minutes = _minutes
	_make_verb()
	if Fx.now and Fx.now.wet_blood:          # red, not black, in the dark
		_was["blood"] = Fx.now.wet_blood.emission
		Fx.now.wet_blood.emission = Color(0.2, 0.006, 0.002)
	_fp(false)
	player.cinema = true
	player.frozen = true
	cam.current = true
	# the cast
	newbie = _man("newbie", "shram")
	_torch(newbie, 3.2, true)
	_man("belov", "degtyarov")
	_man("vera", "vera")
	_man("tolik", "stsuit")
	_man("grisha", "csky")
	_man("kuzmich", "sttrader", false)
	for k in ["belov", "vera", "tolik", "grisha"]:
		_torch(people[k], 1.2, false)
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
	_minutes += real * 0.1
	Game.minutes = _minutes
	_skip_input(real)
	while not _events.is_empty() and float(_events[0][0]) <= st:
		var e: Array = _events.pop_front()
		(e[1] as Callable).call()
	for m in _movers.duplicate():
		_move(m, delta)
	_hand_t += delta
	if _air_t > 0.0:
		_air_t -= real
		if _air_t <= 0.0:
			main.env.volumetric_fog_temporal_reprojection_enabled = true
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

## A cut: the volumetric fog forgets the last shot's air at once, instead of drifting into this
## one's over the first second (its temporal filter is off for a few frames).
var _air_t := 0.0

func _fresh_air() -> void:
	main.env.volumetric_fog_temporal_reprojection_enabled = false
	_air_t = 0.2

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
		for t in _tracks.values():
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
	main.env.volumetric_fog_temporal_reprojection_enabled = true
	_unshock()
	RenderingServer.camera_attributes_set_dof_blur_quality(_was["dof"][0], _was["dof"][1])
	main.weather.fixed = false
	Game.mist_override = -1.0
	if _was.has("blood") and Fx.now and Fx.now.wet_blood:
		Fx.now.wet_blood.emission = _was["blood"]
	for n in Game.npcs:
		n.visible = true
		n.process_mode = Node.PROCESS_MODE_INHERIT
	for p in people.values():
		Voice.stop(p)
	for t in _tracks.values():
		if is_instance_valid(t):
			t.stop()
	for l in _loops.values():
		l.stop()
	player.cinema = false
	player.cine_bob = 1.0
	player.cine_head = Vector3.ZERO
	player.drive = Vector3.ZERO
	player.drive_aim = false
	player.gun.inspect = 0.0
	player.gun.cine_off = Vector3.ZERO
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
	if _verb >= 0 and _verb < AudioServer.bus_count and AudioServer.get_bus_name(_verb) == "CineVerb":
		AudioServer.remove_bus(_verb)
	_verb = -1
	finished.emit()

# ================================================================== the shots

## 1. Black. A broken voice on the radio, and the wind.
func _s_radio() -> void:
	_black.color.a = 1.0
	_loop("cs_wind_night", -40.0, "World")
	_fade_loop("cs_wind_night", -12.0, 5.0)
	_music("intro_drone", -40.0)
	_fade_track("intro_drone", -3.0, 16.0)
	_at(0.8, func() -> void: _loop("radio_static", -34.0, "Radio"); _fade_loop("radio_static", -16.0, 1.5))
	_at(2.2, func() -> void: _say("sasha", null, "...krrk... this is... Orlov...", true))
	_at(5.6, func() -> void: _say("sasha", null, "...the heart... it is calling them... every night...", true))
	_at(9.4, func() -> void: _fade_loop("radio_static", -60.0, 1.2))
	_at(9.6, func() -> void: Sfx.play("squelch", -12.0))
	_at(10.2, func() -> void: _snd3("dog_howl_far", Vector3(200, 10, 300), -2.0, 40.0, 6.0))
	await _hold(11.0)

## 2. The plant at dusk, beyond the forest and the power line.
func _s_plant() -> void:
	_fog = 0.2          # thick enough to soften the plant's detail, not to lose its shape
	_letterbox(1.0, 0.1)
	_fade_black(0.0, 4.0)
	_caption_show(tr("CHERNOBYL EXCLUSION ZONE"), 2.5, 6.5)
	_at(4.0, func() -> void: _snd3("cs_night_far", Vector3(300, 20, 320), -4.0, 60.0, 8.0))
	_cam_fn = func(t: float) -> void:
		# high over the misty forest and the power line, drifting towards the plant
		var k := t / 11.0
		var from := Vector3(94.0, 47.0, 98.0).lerp(Vector3(106.0, 44.0, 116.0), k)
		_put(from, Vector3(505.0, 58.0, 615.0), 0.0012)
		_lens_set(42.0, 8.0, 650.0)
	await _hold(10.5)

## 3. The highway. Boots on the asphalt, the newbie and his torch coming out of the mist.
func _s_boots() -> void:
	# out from behind the car on the verge (a wreck stands at 112, 128), towards the lens
	var start := Vector3(108.6, 0, 124.0)
	_show(newbie, start, _yaw_from(start, Vector3(111.1, 0, 113.5)), "wary")
	# on past the end of the shot, so he never stops before the cut
	_go(newbie, [start, Vector3(111.1, 0, 113.5), Vector3(111.4, 0, 111.8)], 1.3, {"steps": "step_concrete"})
	var low: Vector3 = world.ground.on(Vector3(110.35, 0, 111.0), 0.22)
	_cam_fn = func(t: float) -> void:
		var head := newbie.global_position + Vector3(0, 1.0 + _k(t, 4.0, 9.0) * 0.5, 0)
		var look := Vector3(111.4, low.y + 0.1, 117.0).lerp(head, _k(t, 1.5, 7.0))
		_put(low + Vector3(0, _k(t, 5.0, 9.5) * 0.25, 0), look, 0.002)
		# rack focus: from the cracked asphalt a few metres off to the man
		_lens_set(40.0, 2.0, lerpf(3.0, _fd(newbie.global_position + Vector3(0, 0.8, 0)), _k(t, 2.0, 4.5)))
	await _hold(9.0)

## 4. His own eyes: down the highway, a howl from the forest, then left into the street. Never still:
## the head keeps working round as he walks, eases over to the howl, and on round the corner.
func _s_road() -> void:
	newbie.visible = false
	var scan := func(t: float) -> float: return 0.3 * sin(t * 0.6 + 0.8) + 0.08 * sin(t * 1.7 + 0.3)
	# where the shot before left him, still walking
	_fp(true, Vector3(111.3, 0, 112.6), 0.0)
	_fp_reset(scan.call(0.0), -0.1)
	_fyv = 0.3 * 0.6 * cos(0.8) + 0.08 * 1.7 * cos(0.3)
	_walk = 1.3
	player.velocity = Vector3(0, 0, -1.3)
	player.cine_bob = 2.6
	_loop("cs_breath_scared", -60.0, "World")
	_fade_loop("cs_breath_scared", -15.0, 2.0)
	var howl := Vector3(150, 6, 88)
	_at(2.3, func() -> void: _snd3("dog_howl", howl, 2.0, 30.0, 8.0))
	_at(3.0, func() -> void: _fade_loop("cs_breath_scared", -9.0, 0.6))
	_at(4.5, func() -> void: _say("newbie", player, L_EASY))
	_at(6.4, func() -> void: _snd3("cs_night_far", Vector3(60, 6, 60), -6.0, 30.0, 8.0))
	_cam_fn = func(t: float) -> void:
		var dt := _dt()
		# the body: north, a stop at the howl, then round the corner into the street west
		var body := lerpf(0.0, PI * 0.5, _k(t, 6.4, 10.5))
		var speed := lerpf(1.3, 0.0, _k(t, 2.5, 3.3)) + lerpf(0.0, 1.35, _k(t, 6.4, 7.6))
		# the head: always moving, over to the trees where the howl was, then back round with the body
		var free: float = body + float(scan.call(t))
		var heard := _yaw_to(howl) + 0.14 * sin(t * 0.9)
		var want_yaw := lerp_angle(free, heard, _k(t, 2.3, 3.4) - _k(t, 5.8, 7.2))
		var want_pitch := -0.1 + 0.13 * (_k(t, 2.3, 3.4) - _k(t, 5.8, 7.2)) + 0.02 * sin(t * 0.8)
		_nerves = 1.0 + _k(t, 2.5, 3.0) * 0.8 - _k(t, 6.0, 9.0) * 0.5
		_head_to(want_yaw, want_pitch, 2.2, 0.95, dt)
		# the rifle carried along the way he walks: it follows the head only a little, and late
		_free = 1.0
		_hands_to(body + 0.3 * wrapf(want_yaw - body, -PI, PI), -0.16 + 0.3 * (want_pitch + 0.1), 2.4, dt)
		_fp_walk(speed, dt, false, body)
		_fp_apply(dt)
	await _hold(11.0)
	player.drive = Vector3.ZERO

## 5. Tracking beside his face down the south street; he looks back at the plant.
func _s_profile() -> void:
	_fp(false)
	_fade_loop("cs_breath_scared", -60.0, 1.0)
	# a slow beat comes in under the drone, and stays till the dog is shot off him
	_music("intro_beat", -40.0)
	_fade_track("intro_beat", -24.0, 6.0)
	_show(newbie, Vector3(95.0, 0, 101.3), PI * 0.5, "wary")
	_go(newbie, [Vector3(95.0, 0, 101.3), Vector3(83.0, 0, 101.2)], 1.4, {"steps": "step_concrete", "db": -12.0})
	_at(3.4, func() -> void: newbie.look = NPP)
	_at(6.0, func() -> void: newbie.look = Vector3.INF)
	_fill.light_energy = 0.35
	_cam_fn = func(t: float) -> void:
		var h := newbie.global_position + Vector3(0, 1.62, 0)
		var from := h + Vector3(-1.1 - t * 0.04, 0.02, 2.0)
		_put(from, h + Vector3(-0.25, -0.03, 0), 0.004)
		_lens_set(75.0, 1.8, _fd(h))
	await _hold(7.5)

## 6. High and wide over the east lane: a small man and his torch walking north between the blocks.
func _s_lane() -> void:
	newbie.look = Vector3.INF
	_show(newbie, Vector3(69.4, 0, 95.0), 0.0, "wary")
	_go(newbie, [Vector3(69.4, 0, 95.0), Vector3(69.3, 0, 82.0)], 1.35, {"steps": "step_concrete", "db": -14.0})
	_at(1.0, func() -> void: _snd3("cs_night_far", Vector3(40, 10, 120), -6.0, 30.0, 8.0))
	_fade_track("intro_beat", -15.0, 7.0)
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
	_show(newbie, Vector3(69.3, 0, 82.0), 0.0, "wary")
	_go(newbie, [Vector3(69.3, 0, 82.0), Vector3(69.2, 0, 72.0)], 1.3, {"steps": "step_concrete", "db": -20.0})
	var lead: Beast = dogs[0]
	var d2: Beast = dogs[1]
	var d3: Beast = dogs[2]
	_place(lead, Vector3(92.0, 0, 103.5), PI * 0.5)
	_place(d2, Vector3(97.0, 0, 104.5), PI * 0.5)
	_place(d3, Vector3(100.0, 0, 102.0), PI * 0.5)
	_go(lead, [Vector3(92.0, 0, 103.5), Vector3(84.0, 0, 100.0)], 2.2)
	_at(1.2, func() -> void: _dog_say(lead, "cs_dog_growl", -2.0))
	_at(3.4, func() -> void:
		lead.look = newbie.global_position + Vector3(0, 1, 0)
		lead.act("bark")
		_dog_say(lead, "cs_dog_bark", 2.0))
	_at(1.6, func() -> void: _go(d2, [Vector3(97.0, 0, 104.5), Vector3(87.5, 0, 102.5)], 2.6))
	_at(2.8, func() -> void: _go(d3, [Vector3(100.0, 0, 102.0), Vector3(89.0, 0, 98.0)], 2.8))
	_at(4.6, func() -> void: _dog_say(d2, "cs_dog_growl", -1.0))
	_at(0.5, func() -> void: _loop("heartbeat_fast", -40.0, "World"); _fade_loop("heartbeat_fast", -16.0, 5.0))
	_fade_track("intro_drone", 0.0, 5.0)          # the drone swells under the dogs
	# a heavy sub drone comes up under everything, and stays till the shot over his face
	_music("intro_bed", -40.0)
	_fade_track("intro_bed", -12.0, 6.0)
	_at(1.1, func() -> void: _play2("bb_drone_hit", -10.0))
	_fade_track("intro_beat", -9.0, 4.0)
	_at(2.45, func() -> void: _play2("bb_hit_hard", -8.0))          # lands as the lead dog barks
	var eye: Vector3 = world.ground.on(Vector3(78.5, 0, 101.2), 0.42)      # low on the street he came down
	_cam_fn = func(t: float) -> void:
		_put(eye + Vector3(-t * 0.05, 0, 0), lead.global_position + Vector3(0, 0.45, 0), 0.0025)
		# from the asphalt a metre off to the lead dog
		_lens_set(50.0, 1.4, lerpf(1.2, _fd(lead.global_position + Vector3(0, 0.5, 0)), _k(t, 1.6, 3.2)))
	await _hold(7.0)

## 8. His eyes: a growl behind him, a whip round, the pack running at him; he opens up, runs dry, runs.
func _s_turn() -> void:
	newbie.visible = false
	_fp(true, Vector3(69.3, 0, 66.0), 0.0)
	_fp_reset(0.0, -0.08)
	player.cine_bob = 2.4
	var lead: Beast = dogs[0]
	var d2: Beast = dogs[1]
	var d3: Beast = dogs[2]
	lead.set_meta("hp", 4)
	_place(lead, Vector3(69.8, 0, 86.0), 0.0)
	# further back than the lead: they reach him only after he has looked at the empty gun
	_place(d2, Vector3(71.5, 0, 95.0), 0.0)
	_place(d3, Vector3(67.0, 0, 99.0), 0.0)
	_fade_loop("cs_breath_scared", -12.0, 0.5)
	_at(0.3, func() -> void: _dog_say(lead, "cs_dog_snarl", 4.0))
	_at(0.45, func() -> void: _play2("cs_gasp", -8.0))          # a sharp breath in, nothing more
	_at(0.55, func() -> void: _play2("cs_whoosh", -12.0, 0.0, 1.2))
	_at(0.6, func() -> void:
		# the drums come in under the drone
		_music("intro_pulse", -4.0)
		_music("intro_throb", -9.0)          # a deep pulse on the drums' own beat
		_fade_track("intro_bed", -8.0, 1.0)
		_fade_track("intro_beat", -6.0, 1.0)
		_play2("impact_deep", -6.0))
	_at(0.5, func() -> void:
		# flat out at him and on through where he stood: they don't stop
		_go(lead, [lead.global_position, Vector3(69.4, 0, 70.0), Vector3(69.2, 0, 58.0)], 6.4)
		_go(d2, [d2.global_position, Vector3(70.5, 0, 72.0), Vector3(69.8, 0, 56.0)], 6.2)
		_go(d3, [d3.global_position, Vector3(68.0, 0, 74.0), Vector3(68.6, 0, 55.0)], 6.0))
	_at(1.0, func() -> void: player.drive_aim = true)
	_at(1.3, func() -> void: _say("newbie", player, L_BACK))
	_at(1.9, func() -> void: _dog_say(d2, "cs_dog_bark", 3.0))
	# two bursts at the lead dog, one wild one at the next, then the click of an empty gun
	for i in 5:
		_at(1.65 + i * 0.1, _fp_fire)
	for i in 4:
		_at(2.35 + i * 0.1, _fp_fire)
	_at(2.8, func() -> void: _play2("bb_boom", -8.0))
	_at(2.8, func() -> void:
		if not lead.dead:
			_kill(lead, lead.global_position + Vector3(0, 0.5, 0), Vector3(0, 0.1, -1), Vector3(0, 1.0, -5.0)))
	for i in 4:
		_at(3.15 + i * 0.1, _fp_fire.bind(1.4))
	# the click; again; the gun comes up off the shoulder and over, to see why, held a beat; then he runs
	_at(3.55, func() -> void: _play2("dry_fire", -2.0); _rec_v.y += 0.4)
	_at(3.72, func() -> void: _play2("dry_fire", -4.0); _rec_v.y += 0.25)
	_at(3.76, func() -> void:
		player.drive_aim = false
		_play2("cs_gear", -10.0)
		create_tween().tween_property(player.gun, "inspect", 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))
	_at(3.95, func() -> void: _say("newbie", player, L_EMPTY))
	_at(4.6, func() -> void:
		create_tween().tween_property(player.gun, "inspect", 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_dog_say(d3, "cs_dog_snarl", 2.0))
	_cam_fn = func(t: float) -> void:
		var dt := _dt()
		var want_yaw := 0.0
		var want_pitch := -0.08
		var w := 3.0
		var z := 0.9
		var speed := 1.3 if t < 0.5 else 0.0
		if t >= 0.5 and t < 4.6:
			# round, hard: a fast spring that overshoots a little, then he tracks the nearest dog
			var target: Node3D = lead if not lead.dead else d2
			var at: Vector3 = target.global_position + Vector3(0, 0.45, 0)
			if t > 3.1:
				at += Vector3(1.2, 0.4, 0)           # wild, in a panic: over its shoulder
			var to: Vector3 = at - player.cam.global_position
			want_yaw = atan2(-to.x, -to.z)
			want_pitch = asin(clampf(to.normalized().y, -1.0, 1.0))
			w = 11.0 if t < 1.3 else 7.0
			z = 0.62 if t < 1.3 else 0.85
			speed = -0.5 if t > 1.2 and t < 3.6 else 0.0        # backing off as he fires
			if t > 3.76:          # eyes down to the gun in his hands
				want_pitch -= 0.15 * _k(t, 3.76, 4.2)
				w = 6.0
				z = 0.9
		elif t >= 4.6:
			want_yaw = 0.0                             # and away, north, flat out
			want_pitch = -0.05
			w = 9.0
			z = 0.7
			speed = lerpf(0.0, 5.2, _k(t, 4.7, 5.15))
		_nerves = 2.2
		_head_to(want_yaw, want_pitch, w, z, dt)
		# the eyes whip round first, the rifle comes after them; on the aim they are one
		_free = 1.0 - _k(t, 1.0, 1.5) + _k(t, 4.6, 4.9)
		_hands_to(_fy, _fpp - 0.05, 4.5, dt)
		_fp_walk(speed, dt, true)
		_fp_apply(dt)
	await _hold(5.6)
	player.drive_aim = false
	player.gun.inspect = 0.0
	player.gun.cine_off = Vector3.ZERO

## 9. Running for it under the heating pipes, two dogs on his heels; a shout from the gate.
func _s_run() -> void:
	_fp(false)
	_fade_loop("cs_breath_scared", -60.0, 0.4)
	_loop("cs_breath_run", -12.0, "World")
	_fade_track("intro_throb", -5.0, 2.0)
	_fade_track("intro_bed", -6.0, 3.0)
	_at(2.35, func() -> void: _play2("bb_riser_dark", -6.0))          # its peak lands on the leap
	_show(newbie, Vector3(69.2, 0, 43.0), 0.0, "flee")
	var d2: Beast = dogs[1]
	var d3: Beast = dogs[2]
	_place(d2, Vector3(69.8, 0, 47.5), 0.0)
	_place(d3, Vector3(68.4, 0, 50.0), 0.0)
	_show(people["vera"], Vector3(36.9, 0, -4.2), -PI * 0.5, "aim")      # at the gate, out of the picture: her voice comes from there
	_go(newbie, [Vector3(69.2, 0, 43.0), Vector3(69.0, 0, 6.0), Vector3(66.5, 0, 1.0)], 6.0, {"steps": "step_concrete", "db": -6.0})
	# not in step: one gains, the other drops back a little
	_go(d2, [Vector3(69.8, 0, 47.5), Vector3(69.5, 0, 6.0), Vector3(66.5, 0, 1.5)], 6.3)
	_go(d3, [Vector3(68.4, 0, 50.0), Vector3(68.8, 0, 6.0), Vector3(66.5, 0, 1.5)], 5.6)
	_at(1.2, func() -> void: _dog_say(d2, "cs_dog_snarl", 3.0))
	_at(3.4, func() -> void: _dog_say(d3, "cs_dog_bark", 2.0))
	# no voices yet: only him, his breath and the dogs. He looks back at them over his shoulder, ahead,
	# about him for somewhere to go, and back again
	newbie.look_reach = 2.1
	var behind := func(d: Beast) -> void: newbie.look = d.global_position + Vector3(0, 0.5, 0)
	_at(0.7, behind.bind(d2))
	_at(1.0, func() -> void: _play2("cs_gasp", -11.0))
	_at(1.8, func() -> void: newbie.look = newbie.global_position + Vector3(-4.0, 1.5, -12.0))
	_at(2.5, func() -> void: newbie.look = newbie.global_position + Vector3(6.0, 1.6, -8.0))
	_at(3.2, behind.bind(d3))
	_at(4.3, func() -> void: newbie.look = Vector3.INF)
	_cam_fn = func(t: float) -> void:
		var n := newbie.global_position
		var from := n + Vector3(2.4, 0.0, -6.0 + t * 0.15)
		from = world.ground.on(from, 0.85)
		_put(from, n + Vector3(0, 1.0, 2.0), 0.012)
		_lens_set(28.0, 2.8, _fd(n + Vector3(0, 1.1, 0)))
	await _hold(5.6)
	newbie.look_reach = 1.15

## 10. The driveway. A dog leaps; the world slows as he looks back over his shoulder; it takes him
## off his feet. One unbroken take: the lens eases onto the dog as it flies and stays where it is.
func _s_leap() -> void:
	_movers.clear()
	var d2: Beast = dogs[1]
	var d3: Beast = dogs[2]
	_show(newbie, Vector3(61.0, 0, 0.6), PI * 0.5, "flee")
	_go(newbie, [Vector3(61.0, 0, 0.6), Vector3(57.0, 0, 0.5)], 5.5, {"steps": "step_concrete", "db": -6.0})
	_place(d2, Vector3(66.5, 0, 0.9), PI * 0.5)
	_place(d3, Vector3(72.0, 0, 1.5), PI * 0.5)
	_go(d2, [Vector3(66.5, 0, 0.9), Vector3(60.0, 0, 0.7)], 6.4)
	_go(d3, [Vector3(72.0, 0, 1.5), Vector3(64.0, 0, 1.2)], 4.5)
	var air := [Vector3.ZERO, Vector3.ZERO]
	_at(0.85, func() -> void:
		_unmove(d2)
		air[0] = d2.global_position
		# where he will be when it gets there (he runs on 0.05 s, then slows 1.6 m over the turn): the
		# flight ends with its jaws and forepaws at his chest (its middle is 0.6 m behind its head), not through him
		air[1] = newbie.global_position + Vector3(-0.275 - 1.6 + HIT_GAP - 0.05, 0, 0.05)
		d2.look = Vector3.INF
		d2.walk = 0.0
		# a leap, not a run through the air: the wolf's jump, stretched over the flight
		var jump := "wolf:Gallop_Jump"
		if d2.motion.has(jump):
			d2.act(jump, {"in": 0.06, "rate": d2.motion.length(jump) / 0.8, "hold": true, "flat": true})
		_dog_say(d2, "cs_dog_snarl", 6.0)
		_leap(d2, air[0], air[1], 0.55, 0.78, 0.75))
	_at(0.9, func() -> void:
		# he hears it and looks back, still running, slowing: only turning, the world slowing round him
		_unmove(newbie)
		newbie.look = d2.global_position + Vector3(0, 0.6, 0)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(newbie, "walk", 1.4, 0.7)
		tw.tween_property(newbie, "global_position", newbie.global_position + Vector3(-1.6, 0, 0), 0.72).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tw.tween_property(newbie, "rotation:y", PI * 0.5 + 2.5, 0.72).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE))
	_at(0.95, func() -> void: _slow(0.14, 0.55))
	_at(1.0, func() -> void:
		_play2("cs_whoosh", -8.0, 2.0, 2.5)
		_play2("cs_gasp", -6.0)
		_fade_track("intro_pulse", -14.0, 0.5)
		_fade_track("intro_beat", -10.0, 0.5)
		_fade_track("intro_drone", -4.0, 0.5)
		_loop("heartbeat_fast", -40.0, "World")
		_fade_loop("heartbeat_fast", -4.0, 0.4))
	# it hits him the moment it reaches him (checked every frame below), not at a set time
	var hit := {"done": false}
	var strike := func() -> void:
		if hit["done"]:
			return
		hit["done"] = true
		# back to full speed, down he goes, the rifle out of his hands
		_slow(1.0, 0.2)
		_fade_track("intro_pulse", -4.0, 0.3)
		_fade_track("intro_beat", -6.0, 0.3)
		_play2("bb_sub_impact", -4.0)
		_play2("bb_boom", -6.0)
		_play2("cs_dog_hit", 2.0)
		_play2("cs_gasp", -2.0)
		_play2("cs_dog_fight", 0.0)
		_shake_cam(0.5)
		newbie.look = Vector3.INF
		newbie.act("hit-knockback", {"in": 0.03, "to": newbie.motion.length("hit-knockback") * 0.36, "hold": true, "rate": 1.25})
		newbie._drop()
		# the dog's weight carries on into him and down with him, its chest on his
		_unleap(d2)
		d2.motion.stop_act()
		d2.act("bite", {"in": 0.1})
		_leap(d2, d2.global_position, newbie.global_position + Vector3(0.35, 0, 0.0), 0.04, 0.45)
		_at(st + 0.33, func() -> void: _play2("cs_bodyfall", 0.0); _play2("cs_rifle_drop", -6.0); _play2("cs_scuffle", -4.0))
	_at(1.72, strike)          # in case it never quite reaches
	_fill.light_energy = 0.4
	var start := newbie.global_position
	_cam_fn = func(t: float) -> void:
		if not hit["done"] and t > 1.0 and absf(d2.global_position.x - newbie.global_position.x) <= HIT_GAP:
			strike.call()
		# over his shoulder, drifting round on the asphalt as the dog flies at him; nothing jumps
		var n := newbie.global_position
		var k := _k(t, 0.4, 1.7)
		var base := start.lerp(n, 0.6)          # a camera that keeps up with him, but not stuck to him
		# from the north side of the drive (the south verge is all tall weeds), a little above his shoulder
		var from := base + Vector3(-1.5 + 0.6 * k, 1.45 - 0.25 * _k(t, 1.5, 2.2), -2.6 - 0.5 * k)
		var runner := n + Vector3(2.5, 1.0, -0.2)
		var dog: Vector3 = (d2.global_position + Vector3(0, 0.75, 0)).lerp(n + Vector3(0, 1.2, 0), 0.3)
		var fallen := n + Vector3(-0.6, 0.35, 0.0)
		var look := runner.lerp(dog, _k(t, 0.55, 1.15)).lerp(fallen, _k(t, 1.6, 2.1))
		_put(from, look, lerpf(0.01, 0.003, _k(t, 0.6, 1.1)) if t < 1.6 else lerpf(0.003, 0.01, _k(t, 1.6, 2.0)))
		var f: Vector3 = (n + Vector3(0, 1.4, 0)).lerp(d2.global_position + Vector3(0, 0.5, 0), _k(t, 0.6, 1.0))
		_lens_set(lerpf(50.0, 35.0, _k(t, 1.6, 2.2)), 2.0, _fd(f))
	await _hold(2.35)

## Where the rifle lies when it is out of his hands: on the asphalt by his right hand, its torch on.
func _rifle_down() -> void:
	if newbie._dropped and is_instance_valid(newbie._dropped):
		var g: Node3D = newbie._dropped
		g.get_parent().remove_child(g)
		add_child(g)
		g.global_transform = Transform3D(Basis.looking_at(Vector3(1, 0, 0.6).normalized(), Vector3(0, 0.2, 1).normalized()), world.ground.on(DOWN_AT + Vector3(0.45, 0, 0.75), 0.04))
		newbie._dropped = null

## Him on his back where the dog brought him down, the head to the west, fighting it off.
func _lay_down() -> void:
	newbie.visible = true
	newbie.armed = false
	newbie.motion.stop_act()
	newbie.pose = "pinned"
	newbie.walk = 0.0
	newbie.look = Vector3.INF
	newbie.global_position = world.ground.on(DOWN_AT)
	newbie.rotation.y = -PI * 0.5
	newbie._yaw = INF
	newbie.motion.cut()
	_rifle_down()

## The dog standing over him, lunging at his face.
func _dog_on_him(d2: Beast, t: float) -> void:
	if d2.dead:
		return
	var chest := newbie.joint("chest")
	var lunge := maxf(0.0, sin(t * 9.0)) * 0.12 + sin(t * 23.0) * 0.02
	d2.global_position = Vector3(chest.x + 0.95 - lunge, world.ground.at(chest.x, chest.z), chest.z + sin(t * 3.0) * 0.05)
	d2.rotation.y = PI * 0.5
	d2.look = newbie.joint("head")

## A struggle: the dog worrying at him, his clothes and boots on the asphalt, his breath.
func _struggle(d2: Beast, from: float, to: float) -> void:
	var t := from
	var i := 0
	while t < to:
		var dog := i % 2 == 0
		_at(t, func() -> void:
			if d2.dead:
				return
			if dog:
				_dog_say(d2, "cs_dog_fight", 6.0)
			else:
				_play2("cs_scuffle", -3.0)
				_play2("cs_gasp", -7.0))
		t += randf_range(0.45, 0.7)
		i += 1

## 11. Wide and low on the asphalt: him flat on his back, the rifle out of reach, his hands at the
## dog's throat as it goes for his face.
func _s_down() -> void:
	_movers.clear()
	_slow(1.0, 0.0)
	var d2: Beast = dogs[1]
	_unleap(d2)
	_unmove(d2)
	_lay_down()
	d2.motion.stop_act()
	_place(d2, DOWN_AT, PI * 0.5)
	_struggle(d2, 0.05, 2.6)
	_at(0.15, func() -> void: _music("intro_screech", -10.0))          # 5 s to its peak: Vera's shot
	_at(0.4, func() -> void: d2.act("bite"))
	_at(1.3, func() -> void: d2.act("infernal:Attack(2)", {"rate": 1.4}))
	_at(2.0, func() -> void: d2.act("bite"))
	_fill.light_energy = 0.6
	_cam_fn = func(t: float) -> void:
		_dog_on_him(d2, t)
		var c: Vector3 = world.ground.on(DOWN_AT)
		# on the asphalt of the drive, off his feet and to the side: no weeds in front of the lens
		_put(c + Vector3(0.9 - t * 0.08, 0.6, -2.4), c + Vector3(-0.25, 0.35, 0.05), 0.008)
		_lens_set(30.0, 2.4, _fd(c + Vector3(-0.2, 0.4, 0)))
	await _hold(2.7)

## 12. His eyes, on his back: the dog over him, teeth at his face; a shot from the gate.
func _s_pinned() -> void:
	_movers.clear()
	_slow(1.0, 0.0)
	var d2: Beast = dogs[1]
	_lay_down()
	newbie.headless = true
	_unleap(d2)
	_unmove(d2)
	_place(d2, DOWN_AT, PI * 0.5)
	# Vera at the sandbags by the gate, out of the picture: the shot comes from there, over his head
	var vera: Person = people["vera"]
	_show(vera, GATE + Vector3(-0.2, 0, -1.2), -PI * 0.5, "aim")
	vera.look = d2.global_position + Vector3(0, 0.7, 0)
	_at(0.0, func() -> void: _dog_say(d2, "cs_dog_snarl", 6.0))
	_at(0.25, func() -> void: _say("newbie", player, L_OFF))
	_struggle(d2, 0.5, 2.4)
	_at(0.9, func() -> void: d2.act("bite"))
	_at(1.5, func() -> void: d2.act("bite"))
	_at(2.05, func() -> void: d2.act("infernal:Attack(2)", {"rate": 1.4}); _dog_say(d2, "cs_dog_snarl", 6.0))
	_at(2.45, func() -> void:
		# Vera: the crack, the round past his face into it, the bass of it in the chest
		var head := d2.joint("head") if d2.has_method("joint") else d2.global_position + Vector3(-0.5, 0.75, 0)
		_npc_shot(vera, head)
		# loud and whole, before anything muffles it: the hard slam of a shotgun, its boom and its roll
		Sfx.gun("g_toz", 4.0, 1.5, true)
		_play2("boom_shotgun", 2.0)
		_play2("npc_shot", 0.0)
		_play2("bb_hit_hard", -2.0)
		_play2("bb_bass_hit", 0.0)
		_splatter(1.0)
		_kill(d2, head, Vector3(1.0, 0.3, 0.4).normalized(), Vector3(0.5, 1.2, 4.0), false)
		Fx.now.stain("splat", world.ground.on(d2.global_position + Vector3(0.6, 0, 0.3), 0.02), Vector3.UP, Vector2(1.4, 1.4), Vector3.FORWARD)
		_shake_cam(0.35)
		# the music cut dead under the shot
		_stop_tracks(0.08))
	_at(2.65, func() -> void:
		# a beat later, the shell shock: muffled, ringing, a long hollow tail
		_shell_shock(7.0, 0.18)
		_play2("bb_shock", -12.0, 0.0, 0.0, 9.0)
		_fade_loop("heartbeat_fast", -60.0, 2.5)
		_loop("cs_tinnitus", -10.0, "World")
		_fade_loop("cs_tinnitus", -30.0, 7.0))
	_at(2.75, func() -> void: _play2("cs_gasp", -6.0))
	var ys := {"y": 0.0, "p": 0.0}
	_cam_fn = func(t: float) -> void:
		# lying on his back: the eye at his head, looking up at what is on him; it jerks with the fight
		var dt := _dt()
		_dog_on_him(d2, t)
		var eye := newbie.joint("head") + Vector3(0, 0.08, 0)
		var at: Vector3 = d2.joint("head") if not d2.dead else eye + Vector3(1.0, 1.4, 0.4)
		var to: Vector3 = at - eye
		var shake := (0.035 if not d2.dead else 0.008) * Vector2(sin(t * 23.0) + sin(t * 37.0 + 1.0) * 0.6, cos(t * 19.0) + sin(t * 31.0 + 2.0) * 0.6)
		ys["y"] = lerp_angle(float(ys["y"]), atan2(-to.x, -to.z), clampf(dt * 8.0, 0.0, 1.0))
		ys["p"] = lerpf(float(ys["p"]), asin(clampf(to.normalized().y, -1.0, 1.0)), clampf(dt * 8.0, 0.0, 1.0))
		cam.global_position = eye
		cam.rotation = Vector3(float(ys["p"]) + shake.y, float(ys["y"]) + shake.x, sin(t * 5.0) * 0.12 - 0.25)
		_lens_set(22.0, 2.0, eye.distance_to(at))
	_fill.light_energy = 0.5
	await _hold(3.6)

## 13. Low by his boots: the stalkers come out of the gate at a walk, firing; the last dog drops.
func _s_gate() -> void:
	_movers.clear()
	_splatter(0.0)
	_fill.light_energy = 0.0
	var d3: Beast = dogs[2]
	newbie.headless = false
	_show(people["vera"], Vector3(38.5, 0, -3.6), -PI * 0.5, "advance")
	_show(people["tolik"], Vector3(38.0, 0, 3.8), -PI * 0.5, "advance")
	_show(people["belov"], Vector3(39.4, 0, 1.2), -PI * 0.5, "advance")
	_show(people["grisha"], Vector3(37.2, 0, -1.4), -PI * 0.5, "advance")
	for k in ["vera", "tolik", "belov", "grisha"]:
		var p: Person = people[k]
		_go(p, [p.global_position, p.global_position + Vector3(4.2, 0, 0)], 0.65, {"steps": "step_concrete", "db": -14.0, "face": Vector3(80, 0, p.global_position.z)})
		p.look = Vector3(70, 1.0, 1.0)
	_place(d3, Vector3(72.0, 0, 3.0), PI * 0.5)
	_go(d3, [Vector3(72.0, 0, 3.0), Vector3(62.0, 0, 2.2), Vector3(52.0, 0, 1.6)], 6.3)
	_at(0.15, func() -> void: _say("belov", people["belov"], "Contact! From the east!"))
	_at(0.4, func() -> void: _dog_say(d3, "cs_dog_snarl", 4.0))
	for i in 5:
		_at(0.9 + i * 0.13, func() -> void: _npc_shot(people["tolik"], d3.global_position + Vector3(0, 0.6, 0) + Vector3(randf_range(-1, 1), randf_range(-0.2, 0.5), randf_range(-1, 1))))
	_at(1.3, func() -> void: _npc_shot(people["belov"], d3.global_position + Vector3(0, 0.6, 0) + Vector3(0, 0.3, 1.2)))
	_at(1.55, func() -> void: _npc_shot(people["grisha"], d3.global_position + Vector3(0, 0.6, 0) + Vector3(0.5, 0.0, -1.4)))
	_at(1.75, func() -> void: _say("grisha", people["grisha"], L_KID))
	for i in 4:
		_at(2.05 + i * 0.12, func() -> void: _npc_shot(people["tolik"], d3.global_position + Vector3(0, 0.5, 0)))
	_at(2.3, func() -> void: _kill(d3, d3.global_position + Vector3(0, 0.5, 0), Vector3(1, 0.15, 0), Vector3(-5.0, 0.6, 0)))
	_at(3.2, func() -> void: _say("tolik", people["tolik"], "Dead."))
	_at(4.2, func() -> void: _say("vera", people["vera"], "Got one."))
	_at(5.4, func() -> void: _say("belov", people["belov"], L_CEASE))
	# the rifles come down one by one, slowly, each when its man is sure
	var order := ["belov", "grisha", "tolik", "vera"]
	for i in order.size():
		_at(5.7 + i * 0.55 + randf_range(0.0, 0.25), func() -> void:
			var p: Person = people[order[i]]
			p.motion.ease_time = 0.45          # a slow lowering, not a snap
			p.pose = "stand"
			p.look = newbie.global_position + Vector3(0, 0.6, 0))
	# he lies where he fell, stunned; we are down by his boots, looking up the drive at the gate
	_lay_down()
	newbie.pose = "sleep"
	newbie.motion.cut()
	_cam_fn = func(t: float) -> void:
		var from: Vector3 = world.ground.on(Vector3(59.4, 0, -0.75), 0.42)       # beside his boots, low on the asphalt
		var look := Vector3(40.0, 1.4, 0.4)
		_put(from, look, 0.004)
		var f: float = _fd(people["belov"].global_position + Vector3(0, 1.4, 0))
		_lens_set(70.0, 2.8, f)
	await _hold(6.6)

## 14. His eyes, propped up on his hands: his own legs, the rifle beside him; Belov walking round to him.
func _s_after() -> void:
	_movers.clear()
	var b: Person = people["belov"]
	var vera: Person = people["vera"]
	for k in ["vera", "tolik", "grisha", "belov"]:
		var p: Person = people[k]
		p.visible = true
		p.pose = "stand"
		p.motion.ease_time = 0.13
	_show(b, Vector3(48.5, 0, -2.4), -PI * 0.5, "wary")          # walking up with the rifle low (the Mixamo walk)
	_show(vera, Vector3(44.0, 0, -3.4), -PI * 0.5, "stand")
	b.look = Vector3.INF
	# your body: on the asphalt, leaning back on both hands, legs out in front (the first frame of
	# getting up), the rifle by your right hand
	newbie.visible = true
	newbie.headless = true
	newbie.armed = false
	newbie.motion.stop_act()
	newbie.pose = "propped"
	newbie.global_position = world.ground.on(DOWN_AT)
	newbie.rotation.y = -PI * 0.5            # facing east, the way he fell
	newbie.motion.cut()
	_rifle_down()
	var to_him := func() -> void:
		# the short way round to face him, never the long way
		var want := _yaw_from(b.global_position, newbie.global_position)
		var tw := create_tween()
		tw.tween_property(b, "rotation:y", b.rotation.y + wrapf(want - b.rotation.y, -PI, PI), 0.6).set_trans(Tween.TRANS_SINE)
		b.pose = "stand"
		b.look = newbie.joint("head")
	# round the north side of him and into his view, not up behind him
	_at(0.6, func() -> void: _go(b, [Vector3(48.5, 0, -2.4), Vector3(52.0, 0, -3.2), Vector3(57.5, 0, -3.0), Vector3(59.4, 0, -1.0)], 1.5, {"steps": "step_concrete", "db": -10.0, "done": to_him}))
	# Vera runs to him and drops to one knee close at his left shoulder, her hand on it, her eyes on his;
	# then she says it
	var shoulder := func() -> Vector3: return newbie.joint("armL") + Vector3(0, 0.07, 0)
	var kneel_at := DOWN_AT + Vector3(0.1, 0, -0.75)
	var check := func() -> void:
		# turned to him, then down on one knee once, slowly, and held there, reaching to him
		var tw := create_tween()
		tw.tween_property(vera, "rotation:y", vera.rotation.y + wrapf(_yaw_from(vera.global_position, shoulder.call()) - vera.rotation.y, -PI, PI), 0.5).set_trans(Tween.TRANS_SINE)
		vera.pose = "watch"           # the rifle slung on her back: her hands are free
		vera.look = _eye()
		vera.act("kneel", {"from": 0.35, "to": 2.45, "rate": 0.85, "hold": true, "in": 0.35})
		_play2("cs_cloth", -10.0)
		_at(st + 1.3, func() -> void: _play2("cs_gear", -14.0); _play2("cs_cloth", -12.0))
		# down beside him: a hand on his shoulder; a look down his chest where the dog was, then into his eyes
		_at(st + 1.5, func() -> void: vera.touch_side = "R"; vera.touch = shoulder.call(); _play2("cs_cloth", -14.0))
		_at(st + 1.9, func() -> void: vera.look = newbie.joint("chest"))
		_at(st + 2.6, func() -> void: vera.look = _eye())
	_at(0.3, func() -> void: _go(vera, [vera.global_position, Vector3(50.0, 0, -2.6), kneel_at + Vector3(-1.4, 0, -0.9), kneel_at], 3.6,
		{"steps": "step_concrete", "db": -8.0, "done": check, "arrive": 3.2, "slow": 0.9}))
	_at(0.2, func() -> void: _loop("cs_breath_shaky", -40.0, "World"); _fade_loop("cs_breath_shaky", -9.0, 1.0))
	_at(3.0, func() -> void: _fade_loop("cs_tinnitus", -60.0, 5.0))
	_at(7.5, func() -> void: _say("vera", vera, L_ALIVE))
	_at(8.6, func() -> void: _fade_loop("cs_breath_shaky", -15.0, 3.0))
	var fwd := -PI * 0.5
	var aim := {"y": fwd + 0.15, "p": -0.55, "vy": 0.0, "vp": 0.0}
	_fill.light_energy = 0.35          # the faint light there is, on your own legs and hands
	_cam_fn = func(t: float) -> void:
		var dt := _dt()
		if vera.touch != Vector3.INF:
			vera.touch = shoulder.call()          # her hand stays on him as he breathes
		# down over your legs, at your hand and the rifle, then round to the left for Belov
		var want_y := fwd + 0.1 * sin(t * 0.7)
		var want_p := -0.62          # down your body to your boots
		if t > 1.8 and t < 3.4:
			want_y = fwd - 0.95          # your right hand on the asphalt, the rifle beside it
			want_p = -0.8
		elif t >= 3.4 and t < 9.3:
			# Vera, coming at a run and down on her knee beside you; then her eyes, close
			var to: Vector3 = (vera.joint("head") if vera.motion.acting() == "kneel" else vera.global_position + Vector3(0, 1.5, 0)) - newbie.joint("head")
			want_y = fwd + clampf(wrapf(atan2(-to.x, -to.z) - fwd, -PI, PI), -1.9, 1.9)
			want_p = asin(clampf(to.normalized().y, -1.0, 1.0))
		elif t >= 9.3:
			var to: Vector3 = b.global_position + Vector3(0, 1.55, 0) - newbie.joint("head")
			want_y = fwd + clampf(wrapf(atan2(-to.x, -to.z) - fwd, -PI, PI), -1.9, 1.9)
			want_p = asin(clampf(to.normalized().y, -1.0, 1.0))
		var w := 2.6
		var e := wrapf(want_y - float(aim["y"]), -PI, PI)
		aim["vy"] = float(aim["vy"]) + (w * w * e - 2.0 * 0.95 * w * float(aim["vy"])) * dt
		aim["y"] = float(aim["y"]) + float(aim["vy"]) * dt
		aim["vp"] = float(aim["vp"]) + (w * w * (want_p - float(aim["p"])) - 2.0 * 0.95 * w * float(aim["vp"])) * dt
		aim["p"] = float(aim["p"]) + float(aim["vp"]) * dt
		var breath := sin(t * 2.6) * 0.012
		cam.global_position = _eye() + Vector3(0, breath, 0)
		cam.rotation = Vector3(float(aim["p"]) + breath * 0.6, float(aim["y"]), -float(aim["vy"]) * 0.04 + sin(t * 1.3) * 0.01)
		var near := vera.motion.acting() == "kneel" and t < 9.3
		_lens_set(18.0, 2.4, cam.global_position.distance_to(vera.joint("head")) if near else lerpf(1.2, 6.0, _k(t, 3.2, 5.0)))
	_music("intro_theme", -40.0)
	_fade_track("intro_theme", -16.0, 10.0)
	await _hold(10.0)
	await _wait_say("belov", b, "Newbie. Report.")

## Your eyes in the newbie's body (first person in shots that show it): in front of the top of the
## neck, where the folded head would be.
func _eye() -> Vector3:
	var h := newbie.joint("head")
	var n := newbie.joint("neck")
	var up := (h - n).normalized()
	var fwd := -newbie.global_basis.z
	return h + up * 0.1 + (fwd - up * fwd.dot(up)).normalized() * 0.12

## 15. On his feet: "What is this place?" Belov's answer, cut to what he talks about.
func _s_talk() -> void:
	var b: Person = people["belov"]
	_unmove(b)
	b.walk = 0.0
	b.talking = true
	var vera: Person = people["vera"]
	# the same faint light as the shot before: no jump in brightness at the cut
	_fill.light_energy = 0.35
	create_tween().tween_property(_fill, "light_energy", 0.0, 3.0)
	# he gets up, seen from his own eyes: a look down at his hands on the asphalt, a push, and up,
	# the head following the body (eased, not glued to the clip's head), then up to Belov
	_at(0.45, func() -> void: newbie.act("laytoidle", {"from": 0.3, "in": 0.4, "rate": 0.85, "hold": true}))
	_at(0.3, func() -> void: _play2("cs_cloth", -9.0))
	_at(0.7, func() -> void: _play2("cs_gasp", -13.0))
	_at(0.95, func() -> void: _play2("cs_gear", -11.0))
	_at(1.4, func() -> void: _play2("cs_cloth", -8.0))
	_at(1.9, func() -> void: _play2("cs_gear", -12.0))
	_at(2.4, func() -> void: _play2("cs_cloth", -11.0))
	_at(0.4, func() -> void: vera.touch = Vector3.INF)          # her hand off him as he starts to get up
	_at(0.9, func() -> void: vera.act("kneel", {"from": 0.35, "to": 2.45, "rate": 1.0, "hold": true, "in": 0.05, "back": true}))
	_at(3.1, func() -> void:
		vera.motion.stop_act()
		vera.pose = "stand"
		_go(vera, [vera.global_position, DOWN_AT + Vector3(-1.2, 0, -1.8)], 0.9, {"face": newbie.global_position}))
	var fwd := newbie.rotation.y
	var aim := {"y": fwd, "p": -0.75, "vy": 0.0, "vp": 0.0, "at": _eye()}
	_cam_fn = func(t: float) -> void:
		var dt := _dt()
		var want_y := fwd
		var want_p := lerpf(-0.95, -0.55, _k(t, 0.4, 1.6))          # your hands pushing off the ground
		if t > 1.9:
			var to: Vector3 = b.joint("head") - _eye()
			want_y = atan2(-to.x, -to.z)
			want_p = asin(clampf(to.normalized().y, -1.0, 1.0))
		var w := 2.2 if t < 1.9 else 1.7
		aim["vy"] = float(aim["vy"]) + (w * w * wrapf(want_y - float(aim["y"]), -PI, PI) - 2.0 * w * float(aim["vy"])) * dt
		aim["y"] = float(aim["y"]) + float(aim["vy"]) * dt
		aim["vp"] = float(aim["vp"]) + (w * w * (want_p - float(aim["p"])) - 2.0 * w * float(aim["vp"])) * dt
		aim["p"] = float(aim["p"]) + float(aim["vp"]) * dt
		aim["at"] = (aim["at"] as Vector3).lerp(_eye(), clampf(dt * 9.0, 0.0, 1.0))
		# a little in front of the face, so the collar and shoulders never come over the lens as he rises
		var ahead := Vector3(-sin(float(aim["y"])), 0, -cos(float(aim["y"]))) * 0.16 * (1.0 - _k(t, 2.6, 3.2))
		cam.global_position = (aim["at"] as Vector3) + ahead + Vector3(0, 0.05, 0)
		cam.rotation = Vector3(float(aim["p"]) + sin(t * 2.0) * 0.006, float(aim["y"]), sin(t * 1.1) * 0.012)
		_lens_set(24.0, 2.4, 1.2 if t < 1.9 else (b.joint("head") - _eye()).length())
	b.look = _eye()
	_at(0.2, func() -> void: _fade_loop("cs_breath_shaky", -12.0, 2.0))
	_at(1.0, func() -> void: b.look = _eye())
	await _hold(3.2)
	var stand_at: Vector3 = world.ground.on(Vector3(newbie.joint("hips").x, 0, newbie.joint("hips").z))
	_at(st + 0.5, func() -> void: b.look = _eye())
	await _wait_say("newbie", player, L_PACK)
	await _hold(st + 0.3)
	await _wait_say("newbie", player, "I'm new here. What is this place?")
	await _hold(st + 0.5)
	# Belov, and over his words, the outpost
	_fade_loop("cs_breath_shaky", -60.0, 3.0)
	newbie.headless = false
	newbie.armed = false          # his rifle is still on the asphalt
	newbie.motion.stop_act()
	_show(newbie, stand_at, _yaw_from(stand_at, b.global_position), "easy")          # standing loose: his rifle is still on the ground
	newbie.look = b.global_position + Vector3(0, 1.6, 0)
	b.look = newbie.global_position + Vector3(0, 1.6, 0)
	var dur := _say("belov", null, BELOV_HELLO)      # over the cutaways too: not from where he stands
	var t0 := st
	# Vera stays by you, a step off; the rest of the camp at their places
	var va := DOWN_AT + Vector3(-1.2, 0, -1.8)
	_show(vera, va, _yaw_from(va, stand_at), "guard")
	vera.look = newbie.global_position + Vector3(0, 1.6, 0)
	_show(people["grisha"], Vector3(12.45, 0, 4.4), atan2(-1.05, -0.5), "use")
	_show(people["tolik"], Vector3(3.0, 0, -13.4), 0.0, "watch")
	_show(people["kuzmich"], Vector3(-7.3, 0, 3.1), -PI * 0.5, "stand")
	people["kuzmich"].armed = false
	var grisha: Person = people["grisha"]
	var tolik: Person = people["tolik"]
	var kuz: Person = people["kuzmich"]
	var view := {"n": 0}
	var set_view := func(n: int) -> void: view["n"] = n
	# each cut on the word itself, as the recording has it (game/data/film_marks.json, from Whisper):
	# 1 "Every night..." the two of them and Vera, the outpost behind; 2 "Nobody knows" the yard;
	# 3 "The radio"; 0 "Tonight" Belov; 4 Kuzmich; 5 Vera; 6 Grisha; 7 "Tomorrow" Belov; 8 "Live" Tolik
	var marks := _marks(BELOV_HELLO, dur)
	var w := func(word: String, nth: int, guess: float) -> float: return t0 + _word_at("belov", BELOV_HELLO, word, nth, guess)
	var at_every: float = w.call("Every", 0, marks[2])
	var at_kuz: float = w.call("Kuzmich", 0, marks[6] + 0.1)
	var at_vera: float = w.call("Vera", 0, marks[6] + (marks[7] - marks[6]) * 0.36)
	var at_grisha: float = w.call("Grisha", 0, marks[6] + (marks[7] - marks[6]) * 0.68)
	_at(at_every, set_view.bind(1))
	_at(w.call("Nobody", 0, marks[3]), set_view.bind(2))
	_at(w.call("radio", 0, marks[4]), set_view.bind(3))
	_at(w.call("Tonight", 0, marks[5]), set_view.bind(0))
	_at(at_kuz, set_view.bind(4))
	_at(at_vera, set_view.bind(5))
	_at(at_grisha, set_view.bind(6))
	_at(w.call("Tomorrow", 0, marks[7]), set_view.bind(7))
	_at(w.call("Live", 0, marks[8]), set_view.bind(8))
	_at(at_every + 0.6, func() -> void: b.look = b.global_position + Vector3(30, 1.4, 30))          # south-east, at the dark
	_at(w.call("Nobody", 0, marks[3]) - 0.3, func() -> void: b.look = newbie.global_position + Vector3(0, 1.6, 0))
	_at(w.call("radio", 0, marks[4]) + 0.6, func() -> void: Sfx.at("radio_static", grisha.global_position + Vector3(-1, 1, -1), -14.0, 4.0))
	_at(at_vera + 0.3, func() -> void: vera.look = cam.global_position)
	_at(at_kuz + 0.2, func() -> void: kuz.act("head-nod", {"only": ["neck", "head"], "in": 0.3, "out": 0.5}))
	_at(at_grisha + 0.3, func() -> void: grisha.look = cam.global_position)
	_at(w.call("Live", 0, marks[8]) + 0.4, func() -> void: tolik.look = cam.global_position)
	_cam_fn = func(t: float) -> void:
		var lt := t - t0
		_fill.light_energy = 0.0
		match int(view["n"]):
			0, 7:          # Belov, over the newbie's shoulder
				var bh := b.global_position + Vector3(0, 1.6, 0)
				var nh := newbie.global_position + Vector3(0, 1.62, 0)
				var side := (bh - nh).cross(Vector3.UP).normalized()
				_put(nh + side * 0.45 + Vector3(0, 0.05, 0) + (nh - bh).normalized() * 0.6, bh, 0.003)
				_lens_set(85.0, 2.0, _fd(bh))
				_fill.light_energy = 0.25
			1:             # wide: the two of them talking, Vera a step off, the outpost's gate behind them
				var bh := b.global_position + Vector3(0, 1.5, 0)
				var nh := newbie.global_position + Vector3(0, 1.5, 0)
				var mid := (bh + nh) * 0.5 + (vera.global_position + Vector3(0, 1.4, 0) - (bh + nh) * 0.5) * 0.25
				var from: Vector3 = world.ground.on(Vector3(mid.x + 7.6 - lt * 0.08, 0, mid.z + 2.4), 1.45)
				_put(from, mid + Vector3(-2.0, -0.1, -0.2), 0.002)
				_lens_set(35.0, 4.0, _fd(mid))
			2:             # the yard in the mist, from the gate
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
				_fill.light_energy = 0.2
			5:             # Vera, a step off from you, the gate lights behind her
				var vh := vera.global_position + Vector3(0, 1.58, 0)
				var vf := -vera.global_basis.z
				var vr := vera.global_basis.x
				_put(vh + vf * 2.3 + vr * 0.7 + Vector3(0, 0.02, 0), vh, 0.003)
				_lens_set(70.0, 2.0, _fd(vh))
				_fill.light_energy = 0.2
			6:             # Grisha at the radio
				var gh := grisha.global_position + Vector3(0, 1.45, 0)
				var gf := -grisha.global_basis.z
				var gr := grisha.global_basis.x
				_put(gh + gf * 2.0 - gr * 0.8 + Vector3(0, 0.25, 0), gh, 0.003)      # in front of him, over his work
				_lens_set(50.0, 2.0, _fd(gh))
				_fill.light_energy = 0.2
			8:             # Tolik at the north fence, looking out
				var th := tolik.global_position + Vector3(0, 1.75, 0)
				var tf := -tolik.global_basis.z
				var tr := tolik.global_basis.x
				_put(th + tf * 2.4 + tr * 1.0 + Vector3(0, -0.1, 0), th + Vector3(0, -0.15, 0), 0.003)      # from the gate: the mask, the camp behind him
				_lens_set(60.0, 2.2, _fd(th))
				_fill.light_energy = 0.25
	await _hold(t0 + dur + 0.6)

## 16. Tolik's word on the Zone, then up over the outpost to the plant, and the title.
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
	_show(newbie, Vector3(2.6, 0, 3.2), PI, "easy")
	_show(people["kuzmich"], Vector3(-7.3, 0, 3.1), -PI * 0.5, "stand")
	newbie.look = tolik.global_position + Vector3(0, 1.7, 0)
	tolik.look = newbie.global_position + Vector3(0, 1.6, 0)
	_fill.light_energy = 0.25
	_cam_fn = func(t: float) -> void:
		var th := tolik.global_position + Vector3(0, 1.72, 0)
		var nh := newbie.global_position + Vector3(0, 1.6, 0)
		_put(nh + Vector3(0.5, 0.05, -0.35), th, 0.003)
		_lens_set(85.0, 2.0, _fd(th))
	await _hold(0.4)
	await _wait_say("tolik", tolik, "Zone is alive. It watches you. Respect it, and it lets you live.")
	tolik.look = Vector3.INF
	_fill.light_energy = 0.0
	_go(newbie, [newbie.global_position, Vector3(4.6, 0, 9.0)], 1.3, {"steps": "step_gravel", "db": -14.0})
	var t0 := st
	_at(t0 + 0.6, func() -> void: _say("grisha", people["grisha"], L_WELCOME))
	# the crane: from the fire up over the yard, the district and the plant beyond
	_play2("cs_swell", -10.0, 0.0, 0.0, 4.5)
	_at(t0 + 5.0, func() -> void: _play2("cs_riser", -10.0))
	_fade_track("intro_theme", -6.0, 6.0)
	_at(t0 + 8.2, func() -> void: _title_slam())
	_at(t0 + 8.2, func() -> void: _play2("cs_braam", -2.0); _play2("impact_deep", 0.0); _play2("em_boom", -10.0))
	# under the title the Zone gets in: radiation noise, a counter ticking faster and faster, the
	# picture glitching more and more, a riser; on its peak the picture tears and is gone
	var out := t0 + 16.6
	_at(t0 + 8.6, func() -> void:
		_music("title_rad", -40.0)
		_fade_track("title_rad", -9.0, out - t0 - 8.6)
		_play2("bb_riser_title", -6.0)
		var tw := create_tween()
		tw.tween_property(self, "_glitch_base", 0.22, out - t0 - 8.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.parallel().tween_method(func(v: float) -> void: _grade.set_shader_parameter("grain", v), 0.05, 0.2, out - t0 - 8.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN))
	var tick_at := t0 + 8.9
	while tick_at < out:
		var k := (tick_at - t0 - 8.9) / (out - t0 - 8.9)
		var db := lerpf(-22.0, -6.0, k)
		_at(tick_at, func() -> void: _play2("geiger_tick", db + randf_range(-2.0, 1.0)))
		tick_at += lerpf(0.55, 0.035, pow(k, 0.7)) * randf_range(0.5, 1.5)
	_at(t0 + 13.8, func() -> void: _loop("geiger_crazy", -40.0, "World"); _fade_loop("geiger_crazy", -8.0, out - t0 - 13.8))
	var g_at := t0 + 10.0
	while g_at < out - 0.3:
		var k := (g_at - t0 - 10.0) / (out - t0 - 10.0)
		_at(g_at, _glitch_hit.bind(lerpf(0.35, 0.9, k), lerpf(-16.0, -4.0, k)))
		g_at += lerpf(1.6, 0.25, k) * randf_range(0.6, 1.3)
	var last := {}
	_at(out, func() -> void:
		# torn out: everything breaks up at once, then black and silence
		last["p"] = _play2("bb_glitch_out", 0.0)
		_glitch_out = 1.0
		_flash(0.35, 0.2))
	_at(out + 0.32, func() -> void:
		_black.color.a = 1.0
		_title.visible = false
		_glitch_out = 0.0
		_glitch_base = 0.0
		_grade.set_shader_parameter("grain", 0.05)
		for p in _tracks.values():
			if is_instance_valid(p):
				p.stop()
		for l in _loops.values():
			l.stop()
		for c in find_children("*", "", true, false):
			if (c is AudioStreamPlayer or c is AudioStreamPlayer3D) and c != last.get("p"):
				c.stop())
	_cam_fn = func(t: float) -> void:
		var k := _k(t - t0, 0.0, 9.5)
		var k2 := _k(t - t0, 7.5, 18.0)
		# high enough at the end that the plant on the skyline clears the roofs of the flats
		var from := Vector3(1.0, 1.5, 0.5).lerp(Vector3(-24.0, 44.0, -30.0), k).lerp(Vector3(-27.0, 50.0, -33.0), k2)
		var look := Vector3(6.0, 1.2, 12.0).lerp(Vector3(170.0, 22.0, 150.0), _k(t - t0, 1.0, 10.0))
		_fog = lerpf(1.0, 0.32, k)          # the air clears as we rise: the plant on the skyline behind the title
		_expo = lerpf(1.0, 0.9, k)          # the last of the light going
		_put(from, look, 0.0015)
		_lens_set(lerpf(28.0, 24.0, k), lerpf(2.8, 8.0, k), lerpf(8.0, 300.0, k))
	await _hold(out + 1.6)          # a moment of black and silence before the game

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
	lens.exposure_multiplier = _expo          # set per shot: some take the night brighter or darker
	lens.frustum_focus_distance = clampf(focus, 0.3, 2000.0)

## How far a point is in front of the lens (along its axis): the focus distance for it.
func _fd(p: Vector3) -> float:
	return maxf(0.3, (p - cam.global_position).dot(-cam.global_basis.z))

func _dt() -> float:
	return clampf(get_process_delta_time(), 0.0, 0.05)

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
		player.flashlight.visible = true
		player.flashlight.shadow_enabled = false          # else the gun throws a shaft of shadow into the mist
		for c in player.flashlight.get_children():
			if c is Light3D:
				(c as Light3D).shadow_enabled = false
		player.cam.current = true
	else:
		player.drive = Vector3.ZERO
		player.cine_head = Vector3.ZERO
		cam.current = true

func _fp_reset(yaw: float, pitch: float) -> void:
	_fy = yaw
	_fpp = pitch
	_fyv = 0.0
	_fppv = 0.0
	_rec = Vector2.ZERO
	_rec_v = Vector2.ZERO
	_roll = 0.0
	_walk = 0.0
	_dip = 0.0
	_hy = yaw
	_hp = pitch
	_hyv = 0.0
	_hpv = 0.0
	_fp_apply(0.0)

## The hands towards (yaw, pitch), slower than the head and without its overshoot.
func _hands_to(yaw: float, pitch: float, w: float, dt: float) -> void:
	_hyv += (w * w * wrapf(yaw - _hy, -PI, PI) - 2.0 * w * _hyv) * dt
	_hy += _hyv * dt
	_hpv += (w * w * (pitch - _hp) - 2.0 * w * _hpv) * dt
	_hp += _hpv * dt

## Turn the head towards (yaw, pitch) like a real one: a spring of `w` radians a second and damping
## `z`, so it starts quickly and eases in (and overshoots a little below 1).
func _head_to(yaw: float, pitch: float, w: float, z: float, dt: float) -> void:
	var e := wrapf(yaw - _fy, -PI, PI)
	_fyv += (w * w * e - 2.0 * z * w * _fyv) * dt
	_fy += _fyv * dt
	_fppv += (w * w * (pitch - _fpp) - 2.0 * z * w * _fppv) * dt
	_fpp += _fppv * dt

## Walk at `speed` (negative: backing off) the way the head points (or `heading`), eased in and out.
func _fp_walk(speed: float, dt: float, quick := false, heading := INF) -> void:
	_walk = move_toward(_walk, speed, dt * (6.0 if quick else 1.6))
	var h := _fy if heading == INF else heading
	player.drive = Vector3(-sin(h), 0, -cos(h)) * _walk

## The head as the film has it: where it turned to, the recoil coming back, the wander of a scared
## man, a dip and a lean through a fast turn. The gun keeps its own sway (viewmodel.gd).
func _fp_apply(dt: float) -> void:
	if dt > 0.0:
		_rec_v += (-_rec * 230.0 - _rec_v * 22.0) * dt
		_rec += _rec_v * dt
	var t := _hand_t
	var wander := Vector2(sin(t * 0.83) * 0.007 + sin(t * 2.3 + 1.0) * 0.003 + sin(t * 7.1) * 0.0012,
		sin(t * 1.21 + 0.5) * 0.005 + sin(t * 0.41) * 0.004 + sin(t * 6.3 + 2.0) * 0.001) * _nerves
	var turn := clampf(_fyv, -6.0, 6.0)
	player.rotation.y = _fy + _rec.x + wander.x
	player.cam.rotation.x = clampf(_fpp + _rec.y + wander.y - absf(turn) * 0.018, -1.3, 1.3)
	_roll = lerpf(_roll, clampf(turn * 0.03, -0.1, 0.1), clampf(dt * 7.0, 0.0, 1.0))
	player.cine_head = Vector3(sin(t * 0.7) * 0.01 * _nerves, -absf(turn) * 0.012 - _dip, _roll + sin(t * 0.53) * 0.006 * _nerves)
	# the gun where the hands are, not where the eyes are (it is on the camera: turned back by the difference)
	var oy := clampf(wrapf(_hy - _fy, -PI, PI), -0.45, 0.45) * _free
	var op := clampf(_hp - _fpp, -0.3, 0.3) * _free
	player.gun.cine_off = Vector3(op, oy, oy * 0.3)

func _yaw_to(p: Vector3) -> float:
	var d := p - player.global_position
	return atan2(-d.x, -d.z)

static func _yaw_from(a: Vector3, b: Vector3) -> float:
	return atan2(-(b.x - a.x), -(b.z - a.z))

## One round from your rifle: the real gun (sound, flash, kick, and the hole where it lands), a
## recoil that climbs, and if the line from your eye passes through a dog, it is hit.
## `wild`: the hands shake, the round goes anywhere near where you look.
func _fp_fire(wild := 0.0) -> void:
	player.fire_now()
	_rec_v += Vector2(randf_range(-0.6, 0.6) * (1.0 + wild), randf_range(1.6, 2.4))
	var from: Vector3 = player.cam.global_position
	var dir: Vector3 = -player.cam.global_basis.z
	dir = (dir + player.cam.global_basis * Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.012 * (1.0 + wild * 3.0)).normalized()
	var best: Beast = null
	var best_along := INF
	for d in dogs:
		if d.dead or not d.visible:
			continue
		var c: Vector3 = d.global_position + Vector3(0, 0.5, 0)
		var along := (c - from).dot(dir)
		if along < 0.5:
			continue
		if (from + dir * along).distance_to(c) < 0.45 and along < best_along:
			best = d
			best_along = along
	if best:
		_hurt(best, from + dir * (best_along - 0.3), dir)

## A round into a dog: blood, a flinch and a yelp; enough of them and it drops.
func _hurt(d: Beast, at: Vector3, dir: Vector3) -> void:
	var hp: int = d.get_meta("hp", 99) - 1
	d.set_meta("hp", hp)
	if hp <= 0:
		_kill(d, at, dir, dir * 5.0 + Vector3(0, 1.0, 0))
		return
	Fx.now.blood(at, -dir + Vector3(0, 0.3, 0), true)
	_snd3("imp_flesh", at, 0.0, 6.0, 0.0)
	d.act("wolf:Idle_HitReact_Left" if randf() < 0.5 else "wolf:Idle_HitReact_Right", {"rate": 1.6, "in": 0.03})
	if randf() < 0.6:
		_dog_say(d, "cs_dog_yelp", 0.0)

# ================================================================== people and dogs

func _man(key: String, kind: String, armed := true) -> Person:
	var p := Person.make(kind, "stand", armed)
	p.name = "Cine_" + key
	add_child(p)
	people[key] = p
	return p

## A torch under the barrel of a person's rifle: the beam in the mist.
func _torch(p: Person, energy: float, shadows: bool) -> void:
	if p.gun == null:
		return
	var f := PlayerScript.make_flashlight()
	f.visible = true
	f.light_energy = energy
	f.shadow_enabled = shadows
	f.position = Vector3(0.0, -0.04, -0.55)
	f.light_volumetric_fog_energy = 2.0
	p.gun.add_child(f)

func _show(p: Person, at: Vector3, yaw: float, pose := "") -> void:
	p.visible = true
	_unmove(p)
	p.walk = 0.0
	if pose != "":
		p.pose = pose
	p.global_position = world.ground.on(at)
	p.rotation.y = yaw
	# a cut: no turn on the spot from where it stood in the last shot, no blend from its old pose
	p._yaw = INF
	p._turn_rate = 0.0
	p.motion.cut()

func _place(n: Node3D, at: Vector3, yaw: float) -> void:
	n.visible = true
	n.global_position = world.ground.on(at)
	n.rotation.y = yaw
	if n is Beast:
		(n as Beast).motion.cut()

func _dog(at: Vector3, yaw: float) -> Beast:
	var d := Beast.make("dog")
	add_child(d)
	d.global_position = world.ground.on(at)
	d.rotation.y = yaw
	dogs.append(d)
	return d

## Along these points (on the ground) at this speed, facing the way it goes.
## o: "steps" (sound set), "db", "face" (a point to keep facing), "done" (Callable),
## "arrive": over this many metres before the end it slows to "slow" m/s (a run easing into a walk).
func _go(n: Node3D, pts: Array, speed: float, o := {}) -> void:
	_unmove(n)
	var ps: Array = []
	var len := 0.0
	for q in pts:
		if not ps.is_empty():
			len += (ps[-1] as Vector3).distance_to(Vector3(q.x, 0, q.z))
		ps.append(Vector3(q.x, 0, q.z))
	_movers.append({"n": n, "pts": ps, "s": 0.0, "v": speed, "o": o, "stride": randf() * 0.5, "len": len})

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
	var o: Dictionary = m["o"]
	if o.has("arrive"):
		v = lerpf(float(o.get("slow", 1.0)), v, smoothstep(0.0, float(o["arrive"]), float(m["len"]) - float(m["s"])))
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
	var face_yaw := atan2(-dir.x, -dir.z)
	var want := face_yaw
	if o.has("face"):
		var f: Vector3 = o["face"] - n.global_position
		want = atan2(-f.x, -f.z)
	n.rotation.y = lerp_angle(n.rotation.y, want, clampf(delta * 7.0, 0.0, 1.0))
	n.set("walk", 0.0 if arrived else v)
	# a pack doesn't run in step: once its gait has started, each dog is put at its own point in the stride
	if n is Beast and not m.has("phased"):
		m["frames"] = int(m.get("frames", 0)) + 1
		if int(m["frames"]) >= 2:
			m["phased"] = true
			var mo = (n as Beast).motion
			mo._cycle = fposmod(float(mo._cycle) + randf_range(0.2, 0.8), 1.0)
	if n is Person:
		n.heading = wrapf(face_yaw - n.rotation.y, -PI, PI)
	if o.has("steps") and not arrived:
		m["stride"] = float(m["stride"]) + v * delta
		if float(m["stride"]) > (1.15 if v > 3.5 else 0.72):
			m["stride"] = 0.0
			_snd3(o["steps"], n.global_position + Vector3(0, 0.05, 0), float(o.get("db", -8.0)) + (5.0 if v > 3.5 else 0.0), 3.0, 0.0)
	if arrived:
		_movers.erase(m)
		if o.has("done"):
			(o["done"] as Callable).call()

## Where a dog that was shot came to rest (its ragdoll), or `or_else`.
func _body_at(d: Beast, or_else: Vector3) -> Vector3:
	if d.has_meta("body") and is_instance_valid(d.get_meta("body")):
		return (d.get_meta("body") as Ragdoll).lying().origin
	return or_else

## A dog in the air from a to b, as high as h over the line, over `sec` seconds; `rise`: how far
## off the ground it still is at b (it arrives at a man's chest, not at his feet).
func _leap(d: Beast, a: Vector3, b: Vector3, h: float, sec: float, rise := 0.0) -> void:
	var tw := create_tween()
	d.set_meta("leap", tw)
	tw.tween_method(func(k: float) -> void:
		var p := a.lerp(b, k)
		p.y = lerpf(maxf(a.y, world.ground.at(a.x, a.z)), world.ground.at(b.x, b.z) + rise, sin(k * PI * 0.5)) + sin(k * PI) * h
		d.global_position = p
		d.rotation.x = lerpf(0.3, -0.35, k) * minf(1.0, h / 0.5), 0.0, 1.0, sec)      # nose up off the ground, down as it comes in

func _unleap(d: Beast) -> void:
	d.rotation.x = 0.0
	if d.has_meta("leap"):
		(d.get_meta("leap") as Tween).kill()
		d.remove_meta("leap")

## Shot dead: blood, the yelp, and it falls as a body (the game's own ragdoll).
func _kill(d: Beast, at: Vector3, dir: Vector3, moving: Vector3, bleed := true) -> void:
	if d.dead:
		return
	_unmove(d)
	_unleap(d)
	d.dead = true
	d.walk = 0.0
	d.look = Vector3.INF
	if bleed:
		Fx.now.blood(at, dir, true)
	_snd3("hit_body", at, 3.0, 6.0, 0.0)
	_snd3("imp_flesh", at, 0.0, 6.0, 0.0)
	_dog_say(d, "cs_dog_yelp", 4.0)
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
	Fx.now.muzzle_light(from, 1.6, 12.0)
	p.kick()
	_snd3("npc_shot", from, 4.0, 30.0, 2.0)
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

## Shell shock, after the shot over his face: everything muffled and swimming in a hollow echo,
## clearing over `sec` seconds (a low-pass and a reverb on the master bus, taken off after).
var _shock_fx: Array = []

func _shell_shock(sec: float, attack := 0.0) -> void:
	_unshock()
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 380.0 if attack <= 0.0 else 9000.0
	lp.resonance = 0.6
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.7
	rv.damping = 0.5
	rv.wet = 0.35
	rv.dry = 1.0
	rv.predelay_msec = 40.0
	for e in [lp, rv]:
		AudioServer.add_bus_effect(0, e)
		_shock_fx.append(e)
	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	if attack > 0.0:          # closing in over the tail of the shot, not cutting it off
		tw.tween_property(lp, "cutoff_hz", 380.0, attack).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
		tw.chain()
	tw.tween_property(lp, "cutoff_hz", 20000.0, sec).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(rv, "wet", 0.0, sec * 1.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(_unshock)

func _unshock() -> void:
	for e in _shock_fx:
		for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
			if AudioServer.get_bus_effect(0, i) == e:
				AudioServer.remove_bus_effect(0, i)
	_shock_fx.clear()

# ================================================================== voices

## Say a recorded line (Voice.recorded) from this person, or over the radio, or in your own head
## when `from` is the player or null. From a person it is heard where they stand: quieter and duller
## with distance, and the yard answers it (the reverb bus). Shows the subtitle; returns how long it lasts.
func _say(voice: String, from: Node3D, text: String, radio := false) -> float:
	text = Loc.line(text)                 # the Russian line has its own recording
	# a test film (sound off) still times each line by its recording
	var path := Voice.recorded(voice, text) if Voice.enabled or capture != "" else ""
	var dur := 1.4 + text.length() * 0.065
	if path != "":
		var s := AudioStreamOggVorbis.load_from_file(path)
		if s:
			dur = s.get_length()
			if radio or from == null or from == player:
				var a := AudioStreamPlayer.new()
				a.bus = "Radio" if radio else "Voice"
				a.volume_db = 1.0 if radio else 3.0
				a.stream = s
				add_child(a)
				a.finished.connect(a.queue_free)
				a.play()
			else:
				_spatial(s, from, Vector3(0, 1.6, 0), 4.0, 3.0, "Voice", 0.0)
	_subtitle(tr(WHO.get(voice, voice)), text.replace("...krrk...", "").replace("...кррк...", "").strip_edges(), dur, radio)
	return dur

func _wait_say(voice: String, from: Node3D, text: String) -> void:
	var dur := _say(voice, from, text)
	await _hold(st + dur * maxf(Engine.time_scale, 0.001) + 0.25)

## When `word` (its nth time) is heard in the recording of this line, in seconds from its start:
## game/data/film_marks.json (voice/film_marks.py reads it off the recording with Whisper), or `guess`.
var _word_marks = null
const CUES_RU := {"Every": "каждую", "Nobody": "что", "radio": "рация", "Tonight": "сегодня", "Kuzmich": "кузьмич", "Vera": "вера", "Grisha": "гриша"}

func _word_at(voice: String, text: String, word: String, nth: int, guess: float) -> float:
	if _word_marks == null:
		_word_marks = {}
		var f := FileAccess.open("res://data/film_marks.json", FileAccess.READ)
		if f:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary:
				_word_marks = j
	if Loc.ru():                 # the same cue in the Russian recording (its sentences match the English ones)
		text = Loc.line(text)
		word = CUES_RU.get(word, word)
	var k := "%s_%s" % [voice, ("%s|%s" % [voice, text]).sha1_text().left(12)]
	var seen := 0
	for e in _word_marks.get(k, []):
		var said := (e[0] as String).to_lower().strip_edges().trim_suffix(",").trim_suffix(".").trim_suffix(":").replace("ё", "е")
		if said == word.to_lower():
			if seen == nth:
				return float(e[1])
			seen += 1
	return guess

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

## The yard's answer: a reverb bus of its own (wet only), for voices, shots and dogs heard outdoors.
func _make_verb() -> void:
	_verb = AudioServer.bus_count
	AudioServer.add_bus(_verb)
	AudioServer.set_bus_name(_verb, "CineVerb")
	AudioServer.set_bus_send(_verb, "Master")
	var r := AudioEffectReverb.new()
	# a short outdoor answer off the walls of the blocks, not a hall: small, damped, quick to die
	r.room_size = 0.3
	r.damping = 0.85
	r.spread = 0.8
	r.wet = 0.5
	r.dry = 0.0
	r.predelay_msec = 25.0
	r.predelay_feedback = 0.0
	r.hipass = 0.25
	AudioServer.add_bus_effect(_verb, r)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 3200.0
	AudioServer.add_bus_effect(_verb, lp)

## A sound in the world, at a point or on a node (it moves with it): a dry part that falls off with
## distance and loses its top, and a faint wet part (the reverb bus) that falls off a little slower.
## Far away is quieter and duller, not more echo. `unit`: metres at which the dry part is at full level.
func _spatial(s: AudioStream, at, offset: Vector3, db: float, unit: float, bus: String, verb_db: float) -> void:
	for wet in [false, true]:
		if wet and (verb_db <= -60.0 or _verb < 0):
			continue
		var p := AudioStreamPlayer3D.new()
		p.stream = s
		p.bus = "CineVerb" if wet else bus
		p.unit_size = unit * 1.6 if wet else unit
		p.max_db = 0.0 if wet else 6.0
		p.max_distance = 250.0
		p.volume_db = db + (verb_db - 22.0 if wet else 0.0)
		p.attenuation_filter_cutoff_hz = 20500.0 if wet else 6000.0
		p.attenuation_filter_db = -20.0
		p.panning_strength = 0.6 if wet else 1.0
		if at is Node3D:
			(at as Node3D).add_child(p)
			p.position = offset
		else:
			add_child(p)
			p.global_position = (at as Vector3) + offset
		p.finished.connect(p.queue_free)
		p.play()

## A sound effect (Sfx name, a random variant) heard in the world.
func _snd3(name: String, at, db: float, unit: float, verb_db: float) -> void:
	var s := Sfx.pick(name)
	if s == null:
		return
	_spatial(s, at, Vector3.ZERO, db, unit, "World", verb_db if verb_db != 0.0 else -60.0)

## A dog's voice from its head: the film's recordings (cs_dog_*), or the game's own if they are missing.
func _dog_say(d: Beast, name: String, db: float) -> void:
	var fallback := {"cs_dog_growl": "creature_growls", "cs_dog_snarl": "dog_attack", "cs_dog_bark": "dog_idle", "cs_dog_yelp": "dog_die"}
	var s := Sfx.pick(name)
	if s == null:
		s = Sfx.pick(fallback.get(name, "dog_idle"))
	if s == null:
		return
	_spatial(s, d, Vector3(0, 0.6, -0.6), db, 3.5, "World", -2.0)

func _loop(name: String, db: float, bus: String) -> AudioStreamPlayer:
	if _loops.has(name):
		return _loops[name]
	var p := AudioStreamPlayer.new()
	p.stream = Sfx.stream(name, true)
	if p.stream == null:
		var alt := {"cs_wind_night": "amb_ext_wind", "cs_breath_scared": "breath", "cs_breath_pant": "cs_breath_run"}
		if alt.has(name):
			p.stream = Sfx.stream(alt[name], true)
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
func _play2(name: String, db: float, from := 0.0, fade_in := 0.0, length := 0.0) -> AudioStreamPlayer:
	var s := Sfx.pick(name)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Music" if name.begins_with("bb_") or name in ["cs_braam", "cs_brass", "cs_riser", "cs_swell", "cs_whoosh", "impact_deep", "em_boom", "em_braam"] else "World"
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
	return p

## A piece of music, by name (game/assets/music/<name>.ogg); it keeps playing until faded or stopped.
func _music(file: String, db: float) -> AudioStreamPlayer:
	var path := "res://assets/music/%s.ogg" % file
	if not ResourceLoader.exists(path):
		return null
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	if file in ["intro_beat", "intro_pulse"] and p.stream is AudioStreamOggVorbis:
		p.stream = p.stream.duplicate()
		(p.stream as AudioStreamOggVorbis).loop = true          # they run as long as the chase does
	p.bus = "Music"
	p.volume_db = db
	add_child(p)
	p.play()
	_tracks[file] = p
	return p

func _fade_track(file: String, db: float, sec: float) -> void:
	var p: AudioStreamPlayer = _tracks.get(file)
	if p == null or not is_instance_valid(p):
		return
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(p, "volume_db", db, sec)

func _stop_track(file: String, sec: float) -> void:
	var p: AudioStreamPlayer = _tracks.get(file)
	if p == null or not is_instance_valid(p) or not p.playing:
		return
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(p, "volume_db", -60.0, sec)
	tw.tween_callback(p.stop)

func _stop_tracks(sec: float) -> void:
	for f in _tracks:
		_stop_track(f, sec)

# ================================================================== picture

const GRADE := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float grain = 0.05;
uniform float vignette = 0.48;
uniform float aberration = 0.0016;
uniform float desat = 0.3;
uniform float contrast = 0.2;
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
	// cold night shadows, warm where the torches and the fire are
	c *= mix(vec3(0.86, 0.97, 1.08), vec3(1.06, 1.0, 0.9), smoothstep(0.12, 0.7, l));
	c = mix(c, c * c * (3.0 - 2.0 * c), contrast);
	c *= 1.0 - vignette * smoothstep(0.15, 0.85, length(d * vec2(1.25, 1.0)));
	float n = fract(sin(dot(uv * 1024.0 + seed, vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * grain;
	c = mix(c, vec3(1.0, 0.96, 0.9), flash);
	COLOR = vec4(c, 1.0);
}
"""

# blood on the lens: a spray of drops from one side, a few big ones and many fine ones, each
# with a ragged rim (value noise, not a star) and thicker in the middle
const SPLAT := """
shader_type canvas_item;
uniform float amount = 0.0;
uniform float seed = 4.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 from = vec2(0.62, 0.3);
	float a = 0.0;
	for (int i = 0; i < 46; i++) {
		float fi = float(i);
		float ang = h(vec2(fi, seed)) * 6.283;
		float dist = pow(h(vec2(seed, fi)), 1.6) * 0.55;
		vec2 c = from + vec2(cos(ang) * 1.3, sin(ang)) * dist * vec2(0.56, 1.0);
		float big = pow(h(vec2(fi * 1.3, seed + 1.0)), 5.0);
		float r = 0.0025 + 0.028 * big * (1.0 - dist);
		vec2 d = (uv - c) * vec2(1.78, 1.0);
		float rim = 1.0 + 0.35 * (vn(d / r * 1.6 + fi * 7.0) - 0.5);
		float dd = length(d) / (r * rim);
		a = max(a, smoothstep(1.0, 0.88, dd) * (0.55 + 0.45 * smoothstep(1.0, 0.2, dd)));
	}
	COLOR = vec4(0.26, 0.012, 0.008, a * amount * 0.92);
}
"""

# a broken picture: bands torn sideways, blocks out of place, the colours apart, snow; `tear_out`
# breaks it all up into blocks of white and black (the end of the film)
const GLITCH := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float amount = 0.0;
uniform float tear_out = 0.0;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	float a = clamp(amount + tear_out, 0.0, 1.0);
	float bands = mix(10.0, 70.0, h(vec2(seed, 1.0)));
	float band = floor(uv.y * bands);
	float tear = step(1.0 - a * 0.6, h(vec2(band, seed))) * (h(vec2(band, seed + 3.0)) - 0.5) * 0.22 * a;
	uv.x += tear + (h(vec2(floor(uv.y * 360.0), seed)) - 0.5) * 0.005 * a;
	vec2 blk = floor(uv * vec2(16.0, 9.0));
	float b = step(1.0 - a * 0.3, h(blk + seed * 7.0));
	uv += b * (vec2(h(blk + 1.3 + seed), h(blk + 2.7 + seed)) - 0.5) * 0.07;
	float sp = 0.01 * a + abs(tear) * 0.35;
	vec3 c;
	c.r = texture(screen, uv + vec2(sp, 0.0)).r;
	c.g = texture(screen, uv).g;
	c.b = texture(screen, uv - vec2(sp, 0.0)).b;
	float n = h(SCREEN_UV * vec2(913.0, 577.0) + seed);
	c = mix(c, vec3(n), a * a * 0.3 + b * 0.35 * a);
	c *= 1.0 - 0.18 * a * step(0.5, fract(SCREEN_UV.y * 170.0));
	vec2 big = floor(SCREEN_UV * vec2(24.0, 14.0));
	c = mix(c, vec3(step(0.55, h(big + seed * 3.1))), step(1.0 - tear_out * 0.75, h(big + seed * 5.7)));
	COLOR = vec4(c, 1.0);
}
"""
var _glitch_rect: ColorRect
var _glitch_mat: ShaderMaterial
var _glitch_base := 0.0       # a glitch that is always there, creeping up
var _glitch_now := 0.0        # a burst
var _glitch_out := 0.0

## A burst of glitch, a fraction of a second, with its sound.
func _glitch_hit(power: float, db: float) -> void:
	_play2("bb_glitch", db)
	var tw := create_tween()
	tw.tween_property(self, "_glitch_now", power, 0.02)
	tw.tween_interval(randf_range(0.05, 0.16))
	tw.tween_property(self, "_glitch_now", 0.0, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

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
	var sp := ColorRect.new()
	sp.set_anchors_preset(Control.PRESET_FULL_RECT)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splat = ShaderMaterial.new()
	var sh2 := Shader.new()
	sh2.code = SPLAT
	_splat.shader = sh2
	sp.material = _splat
	ui.add_child(sp)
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
	# the glitch, over everything (the title too): a fresh copy of the screen as it is by now
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	ui.add_child(copy)
	_glitch_rect = ColorRect.new()
	_glitch_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glitch_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glitch_rect.visible = false
	_glitch_mat = ShaderMaterial.new()
	var sh3 := Shader.new()
	sh3.code = GLITCH
	_glitch_mat.shader = sh3
	_glitch_rect.material = _glitch_mat
	ui.add_child(_glitch_rect)

func _tick_ui(real: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var g := maxf(_glitch_base, _glitch_now)
	_glitch_rect.visible = g > 0.001 or _glitch_out > 0.0
	if _glitch_rect.visible:
		_glitch_mat.set_shader_parameter("amount", g)
		_glitch_mat.set_shader_parameter("tear_out", _glitch_out)
		_glitch_mat.set_shader_parameter("seed", floorf(_clock * 24.0))          # new tears 24 times a second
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

## Blood on the lens: in at once at `amount`, then it fades over a few seconds (0 clears it).
func _splatter(amount: float) -> void:
	if _splat_tw and _splat_tw.is_valid():
		_splat_tw.kill()
	_splat.set_shader_parameter("seed", randf() * 10.0)
	_splat.set_shader_parameter("amount", amount)
	if amount > 0.0:
		var tw := create_tween()
		_splat_tw = tw
		tw.set_ignore_time_scale(true)
		tw.tween_interval(1.2)
		tw.tween_method(func(v: float) -> void: _splat.set_shader_parameter("amount", v), amount, 0.0, 3.5)

func _caption_show(text: String, at: float, until: float) -> void:
	_caption.text = text
	_at(at, func() -> void:
		var tw := create_tween()
		tw.tween_property(_caption, "modulate:a", 1.0, 1.8))
	_at(until, func() -> void:
		var tw := create_tween()
		tw.tween_property(_caption, "modulate:a", 0.0, 1.6))

# ------------------------------------------------------------------ the title

# The letters, drawn into their own picture first, then lit like a film title: a cold white face, a
# faint grain in it, a soft bloom round it, a band of light that crosses once. On the slam they burn
# in from a slit along their middle with the colours split apart, and settle clean.
const TITLE_SHADER := """
shader_type canvas_item;
uniform sampler2D letters : filter_linear;
uniform vec2 px = vec2(0.001, 0.003);   // one pixel, in UV
uniform float light_x = -0.8;
uniform float shown = 1.0;              // the slit opening: 0 shut, 1 all of it
uniform float split = 0.0;              // how far the colours are pulled apart
uniform float seed = 0.0;
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float A(vec2 uv) { return texture(letters, uv).a; }
void fragment() {
	vec2 uv = UV;
	// the colours apart on the slam, and a jitter along the lines as it settles
	float jit = (hash(vec2(floor(uv.y / px.y / 3.0), seed)) - 0.5) * split * 0.6;
	vec2 o = vec2(px.x * 14.0 * split, 0.0);
	float ar = A(uv + o + vec2(jit * px.x * 20.0, 0.0));
	float ag = A(uv + vec2(jit * px.x * 10.0, 0.0));
	float ab = A(uv - o);
	float a = max(ar, max(ag, ab));
	// the bloom: the letters blurred wide
	float glow = 0.0;
	for (int i = 0; i < 12; i++) {
		float an = float(i) * 0.5236;
		glow += A(uv + vec2(cos(an), sin(an)) * px * 9.0) + A(uv + vec2(cos(an), sin(an)) * px * 22.0) * 0.6;
	}
	glow /= 19.2;
	// the face: cold white, brighter at the top, a fine grain, the light crossing it
	vec3 face = mix(vec3(0.78, 0.81, 0.86), vec3(0.97, 0.97, 0.98), smoothstep(0.75, 0.3, uv.y));
	face *= 0.94 + 0.06 * hash(uv / px + seed);
	float band = exp(-pow((uv.x - (light_x * 0.5 + 0.5)) * 5.0, 2.0));
	face += vec3(1.0, 0.95, 0.88) * band * 0.25;
	vec3 col = vec3(ar, ag, ab) * face;
	// the slit: open from the middle line out
	float slit = smoothstep(0.0, 0.02, shown * 0.5 - abs(uv.y - 0.5) + (hash(vec2(uv.x * 40.0, seed)) - 0.5) * 0.01);
	vec4 o2 = vec4(vec3(0.72, 0.8, 0.92) * 0.6, glow * 0.28 * (1.0 - a));
	o2 = mix(o2, vec4(col / max(a, 0.001), 1.0), a);
	o2.a *= slit * min(1.0, shown * 3.0);
	COLOR = o2;
}
"""
const TITLE_FONT := "res://assets/fonts/BigShouldersDisplay.ttf"          # Big Shoulders Display (OFL)
const TITLE_WEIGHT := 780
const TITLE_FONT_RU := "res://assets/fonts/Oswald.ttf"                     # Oswald (OFL), for the Russian title

func _title_slam() -> void:
	var vs := get_viewport().get_visible_rect().size
	_title.visible = true
	for c in _title.get_children():
		c.queue_free()
	_flash(0.6, 0.7)
	# the words into a picture of their own, then that picture through the shader
	var size := Vector2i(int(vs.x), int(vs.y * 0.34))
	var sv := SubViewport.new()
	sv.transparent_bg = true
	sv.size = size
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	var fv := FontVariation.new()
	fv.base_font = load(TITLE_FONT_RU if Loc.ru() else TITLE_FONT)          # Big Shoulders has no Cyrillic
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): mini(TITLE_WEIGHT, 700) if Loc.ru() else TITLE_WEIGHT}
	fv.spacing_glyph = int(vs.y * 0.034)
	var ls := LabelSettings.new()
	ls.font = fv
	ls.font_size = int(vs.y * 0.2)
	ls.font_color = Color.WHITE
	var l := Label.new()
	l.text = tr("ZONE OUTPOST")
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(size)
	sv.add_child(l)
	_title.add_child(sv)
	var t := TextureRect.new()
	t.texture = sv.get_texture()
	t.size = Vector2(size)
	t.position = Vector2(0, vs.y * 0.3)
	t.pivot_offset = t.size * 0.5
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = TITLE_SHADER
	mat.shader = sh
	mat.set_shader_parameter("px", Vector2(1.0 / size.x, 1.0 / size.y))
	mat.set_shader_parameter("letters", sv.get_texture())
	t.material = mat
	# a darker sky behind the letters
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(shade)
	_title.add_child(t)
	# a thin rule under the words, drawn out from the middle
	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.87, 0.9, 0.7)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rw := vs.x * 0.46
	var ry := vs.y * 0.3 + size.y * 0.5 + vs.y * 0.12
	rule.size = Vector2(0, maxf(1.0, vs.y * 0.0018))
	rule.position = Vector2(vs.x * 0.5, ry)
	_title.add_child(rule)
	var dust := CPUParticles2D.new()
	dust.position = Vector2(vs.x * 0.5, vs.y * 0.5)
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(vs.x * 0.55, vs.y * 0.34)    # inside the picture, not over the bars
	dust.amount = 90
	dust.lifetime = 6.0
	dust.preprocess = 6.0
	dust.direction = Vector2(1, -0.3)
	dust.spread = 25.0
	dust.initial_velocity_min = 8.0
	dust.initial_velocity_max = 30.0
	dust.gravity = Vector2(0, -4)
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.5
	dust.color = Color(0.85, 0.82, 0.78, 0.2)
	_title.add_child(dust)
	# the slam: in from the slit, the colours split and pulling together, then a slow push in; the light crosses once
	t.scale = Vector2.ONE * 1.12
	mat.set_shader_parameter("shown", 0.0)
	mat.set_shader_parameter("split", 1.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(t, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("shown", v), 0.0, 1.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("split", v), 1.0, 0.0, 0.9).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("seed", v), 0.0, 40.0, 0.9)
	tw.tween_property(shade, "color:a", 0.25, 0.6)
	tw.tween_property(rule, "size:x", rw, 1.4).set_delay(0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(rule, "position:x", vs.x * 0.5 - rw * 0.5, 1.4).set_delay(0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(t, "scale", Vector2.ONE * 1.04, 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var tl := create_tween()
	tl.tween_interval(0.6)
	tl.tween_method(func(v: float) -> void: mat.set_shader_parameter("light_x", v), -1.4, 1.4, 5.5).set_trans(Tween.TRANS_SINE)
	# a floodlight that doesn't quite want to come on
	var fl := create_tween()
	fl.tween_interval(0.12)
	for i in 4:
		fl.tween_property(t, "modulate", Color(0.5, 0.5, 0.5), 0.04)
		fl.tween_property(t, "modulate", Color.WHITE, 0.05 + randf() * 0.07)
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
		["newbie", L_EASY], ["newbie", L_BACK], ["newbie", L_EMPTY], ["newbie", L_OFF], ["vera", L_DOWN],
		["belov", "Contact! From the east!"], ["grisha", L_KID], ["tolik", "Dead."], ["vera", "Got one."], ["belov", L_CEASE],
		["vera", L_ALIVE], ["belov", "Newbie. Report."], ["newbie", L_PACK], ["newbie", "I'm new here. What is this place?"],
		["belov", BELOV_HELLO], ["tolik", "Zone is alive. It watches you. Respect it, and it lets you live."], ["grisha", L_WELCOME]]
