extends Node
## Everything you hear except speech (autoload "Sfx"): one-shots, footsteps,
## ambience, interface sounds and music. The sounds are real recordings cut by
## dev/audio/build.py; a name such as "step_grass" also finds step_grass_1, _2…
##
## Buses: Ambience (the world outside, muffled when you are indoors), Room (what
## a building itself sounds like), World (everything near you, with the echo of
## the place you're in), UI, Music.

const DIR := "res://assets/sfx/"
const MUSIC := "res://assets/music/"

var mode := ""                   # "menu", "loading", "game"
var heard := {}                  # name -> how often it was played (for tests)
var _cache := {}                 # file name -> stream
var _sets := {}                  # name -> [file names]
var _last := {}                  # name -> what was played last, so that nothing repeats
var _layers := {}                # looping ambience: name -> player
var _event_cd := 6.0
var _space := {"cut": 20500.0, "wet": 0.05, "room": 0.8, "amb": 0.0}
var _muffle: AudioEffectLowPassFilter
var _echo: AudioEffectReverb
var _voice_echo: AudioEffectReverb
var _track: AudioStreamPlayer
var _track_state := ""
var _song := ""
var _silence := 4.0              # seconds until the next piece of music
var _combat := 0.0               # seconds a nudge from fight() still counts
var _threat := 0.0               # 0...1: how bad things are right now
var _fighting := false           # the fight music is on (with hysteresis)
var _calm_t := 0.0               # how long the threat has been low
var _last_call := -100.0         # when the last distant call was
var _last_groan := -200.0        # when the wind last groaned in a ruin
var _breath := 0.0
var _gun_echo: AudioEffectReverb
var _duck := 0.0                 # 0..1: a shot of yours has just pushed the rest of the world down
var _hush := false               # quiet_notify() is emitting: no beep

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Ambience", "Room", "World", "Voice", "Gun", "UI", "Music"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_muffle = AudioEffectLowPassFilter.new()
	_muffle.cutoff_hz = 20500.0
	_muffle.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"), _muffle)
	_echo = AudioEffectReverb.new()
	_echo.dry = 1.0
	_echo.wet = 0.05
	_echo.hipass = 0.12
	AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), _echo)
	_voice_echo = AudioEffectReverb.new()       # speech: dry outdoors, a short room tone indoors
	_voice_echo.dry = 1.0
	_voice_echo.wet = 0.0
	_voice_echo.predelay_msec = 12.0
	_voice_echo.room_size = 0.3
	_voice_echo.hipass = 0.2
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Voice"), _voice_echo)
	var comp := AudioEffectCompressor.new()      # a crowd of mutants shouldn't be a wall of noise
	comp.threshold = -11.0
	comp.ratio = 4.0
	comp.attack_us = 12000.0     # lets the crack of a shot through
	comp.release_ms = 180.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), comp)
	# your own gun: past the crowd compressor, with weight in the low end and its own echo
	var gb := AudioServer.get_bus_index("Gun")
	var eq := AudioEffectEQ6.new()
	eq.set_band_gain_db(0, 5.0)      # 32 Hz
	eq.set_band_gain_db(1, 4.0)      # 100 Hz
	eq.set_band_gain_db(2, 1.0)      # 320 Hz
	eq.set_band_gain_db(4, 1.5)      # 3.2 kHz: the crack
	AudioServer.add_bus_effect(gb, eq)
	_gun_echo = AudioEffectReverb.new()
	_gun_echo.dry = 1.0
	_gun_echo.wet = 0.08
	_gun_echo.hipass = 0.15
	AudioServer.add_bus_effect(gb, _gun_echo)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)
	get_tree().node_added.connect(_on_node)
	# the game opens in silence and the menu's wind and music rise slowly out of it
	AudioServer.set_bus_volume_db(0, -60.0)
	var rise := create_tween()
	rise.tween_interval(0.4)
	rise.tween_method(func(k: float) -> void: AudioServer.set_bus_volume_db(0, linear_to_db(maxf(k * Settings.volume, 0.0001))), 0.0, 1.0, 5.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	Game.notify.connect(func(_t: String) -> void:
		if not _hush:
			ui("pda_beep", -20.0))
	apply_volumes()

func apply_volumes() -> void:
	_bus("Music", linear_to_db(maxf(Settings.music, 0.0001)) - 9.0)
	for b in ["Voice", "Radio"]:
		if AudioServer.get_bus_index(b) >= 0:
			_bus(b, linear_to_db(maxf(Settings.speech, 0.0001)))

func _bus(n: String, db: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(n), db)

# ------------------------------------------------------------ one-shots
func has(name: String) -> bool:
	return not _files(name).is_empty()

func _files(name: String) -> Array:
	if not _sets.has(name):
		var out := []
		if Game.has_ogg(DIR + name + ".ogg"):
			out.append(name)
		var i := 1
		while Game.has_ogg("%s%s_%d.ogg" % [DIR, name, i]):
			out.append("%s_%d" % [name, i])
			i += 1
		if out.is_empty():
			push_warning("no sound " + name)
		_sets[name] = out
	return _sets[name]

func stream(file: String, loop := false) -> AudioStream:
	var k := file + ("|" if loop else "")
	if not _cache.has(k):
		var s := Game.ogg(DIR + file + ".ogg")
		if s:
			s.loop = loop
		_cache[k] = s
	return _cache[k]

## A random version of a sound, never the same one twice running.
func pick(name: String) -> AudioStream:
	var f := _files(name)
	if f.is_empty():
		return null
	var c: String = f[randi() % f.size()]
	if f.size() > 1 and c == _last.get(name, ""):
		c = f[(f.find(c) + 1) % f.size()]
	_last[name] = c
	heard[name] = heard.get(name, 0) + 1
	return stream(c)

func _flat(name: String, db: float, pitch: float, bus: String) -> AudioStreamPlayer:
	var s := pick(name)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = bus
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p

## A sound you make yourself, or in your head.
func play(name: String, db := 0.0, spread := 0.06) -> AudioStreamPlayer:
	return _flat(name, db, randf_range(1.0 - spread, 1.0 + spread), "World")

## Your own shot. `weight` 0 is a pistol, 1 a rifle or shotgun that kicks like a mule:
## heavier guns get a low boom under them and an echo rolling off the ruins.
func gun(name: String, db: float, weight := 0.0, shotgun := false) -> void:
	var w := clampf(weight, 0.0, 1.5)
	_flat(name, db + 1.0 + w * 1.5, randf_range(0.97, 1.03), "Gun")
	if w > 0.05:
		_flat("boom_shotgun" if shotgun else "boom_rifle", db - 9.0 + w * 5.0, randf_range(0.82, 0.92), "Gun")
	if w > 0.3 and Game.indoors < 0.5:
		var t := _flat("shot_tail", db - 16.0 + w * 5.0, randf_range(0.9, 1.0), "Gun")
		if t:
			t.seek(0.08)          # skip its own distant crack, keep the roll
	_duck = maxf(_duck, 0.35 + w * 0.45)

func ui(name: String, db := -10.0, spread := 0.04) -> void:
	_flat(name, db, randf_range(1.0 - spread, 1.0 + spread), "UI")

func later(sec: float, name: String, db := 0.0) -> void:
	await get_tree().create_timer(sec, false).timeout
	if mode == "game":
		play(name, db)

## Like later(), but the sound is faded out after `length` seconds if it runs longer.
func later_cut(sec: float, name: String, db: float, length: float) -> void:
	await get_tree().create_timer(sec, false).timeout
	if mode != "game":
		return
	var p := play(name, db)
	if p == null:
		return
	await get_tree().create_timer(maxf(length - 0.15, 0.05), false).timeout
	if is_instance_valid(p):
		var tw := p.create_tween()
		tw.tween_property(p, "volume_db", -60.0, 0.15)
		tw.tween_callback(p.stop)
		tw.tween_callback(p.queue_free)

## A message on the HUD without the PDA beep (loot and the like).
func quiet_notify(text: String) -> void:
	_hush = true
	Game.notify.emit(text)
	_hush = false

## A sound somewhere in the world. Far-off ones arrive late, and ones behind a
## wall are duller. `size` is how far it carries: 2 a step, 12 a growl, 40 a shot.
func at(name: String, pos: Vector3, db := 0.0, size := 8.0, spread := 0.06, pitch := 1.0) -> AudioStreamPlayer3D:
	var scene := get_tree().current_scene
	var cam := get_viewport().get_camera_3d()
	if scene == null or cam == null:
		return null
	var d := cam.global_position.distance_to(pos)
	if d > size * 14.0:
		return null
	var s := pick(name)
	if s == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.unit_size = size
	p.max_distance = size * 14.0
	p.max_db = 3.0
	p.pitch_scale = pitch * randf_range(1.0 - spread, 1.0 + spread)
	p.bus = "World"
	p.attenuation_filter_cutoff_hz = 6000.0
	if d > 2.5 and _blocked(cam.global_position, pos):
		db -= 5.0
		p.attenuation_filter_cutoff_hz = 1600.0
		p.attenuation_filter_db = -30.0
	p.volume_db = db
	scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	if d > 25.0:
		get_tree().create_timer(d / 343.0, false).timeout.connect(func() -> void:
			if is_instance_valid(p):
				p.play())
	else:
		p.play()
	return p

func _blocked(a: Vector3, b: Vector3) -> bool:
	var w := get_viewport().world_3d
	if w == null or not Engine.is_in_physics_frame():
		return false
	var q := PhysicsRayQueryParameters3D.create(a, b + (a - b).normalized() * 0.6, Game.LAYER_WORLD)
	return not w.direct_space_state.intersect_ray(q).is_empty()

## A loop that comes from a place (fire, lamps, a radio).
func source(parent: Node3D, name: String, db: float, size: float, offset := Vector3.ZERO) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(name, true)
	p.volume_db = db
	p.unit_size = size
	p.max_distance = size * 12.0
	p.bus = "World"
	p.position = offset
	parent.add_child(p)
	p.play(randf() * 8.0)
	return p

# ------------------------------------------------------------ surfaces
## What a foot lands on there: the name of a set of steps.
func surface(pos: Vector3, inside: bool) -> String:
	if inside:
		return "step_concrete"
	var w = get_tree().current_scene.get("world")
	if w == null or w.ground == null:
		return "step_grass"
	if absf(pos.x - 205.0) < 5.5 and absf(pos.z) < 260.0 and pos.y - w.ground.at(pos.x, pos.z) < 1.0 \
			and get_tree().current_scene.get("expedition") != true:
		return "step_gravel"                             # the railway's crushed-stone bank (outlands.gd RAIL_X; marked built-on to keep plants off it)
	if pos.y - w.ground.at(pos.x, pos.z) > 0.45:       # on top of something
		return "step_metal" if int(pos.x * 3.0 + pos.z) % 2 == 0 else "step_wood"
	match w.ground.kind(pos.x, pos.z):
		"road", "pave", "building":
			return "step_concrete"
		"dirt":
			return "step_mud" if Game.wet > 0.6 else "step_gravel"
	return "step_mud" if Game.wet > 0.6 and randf() < 0.6 else "step_grass"

# ------------------------------------------------------------ events others report
## A nudge: counts as a moderate threat for `sec` seconds.
func fight(sec := 14.0) -> void:
	_combat = maxf(_combat, sec)

## How bad it is: mutants alive within 60 m (more and nearer count more), the
## nearest one, and your health. Smoothed in _music.
func threat_now(p: Node3D) -> float:
	var sum := 0.0
	var near := 0.0
	for m in Game.monsters:
		if not is_instance_valid(m) or m.dead or m.fleeing:
			continue
		var d: float = m.global_position.distance_to(p.global_position)
		if d >= 60.0:
			continue
		var k := 1.0 - d / 60.0
		sum += 0.15 + 0.6 * k
		near = maxf(near, pow(k, 1.5))
	var t := maxf(1.0 - exp(-sum * 1.3), near * 0.9)
	t *= 1.0 + (1.0 - clampf(p.health / 100.0, 0.0, 1.0)) * 0.5
	return clampf(maxf(t, 0.4 if _combat > 0.0 else 0.0), 0.0, 1.0)

## A far-off howl or roar from `dir` (a direction on the ground), now and then.
func distant_call(dir: Vector3, kinds: Array = []) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if mode != "game" or not is_instance_valid(Game.player) or now - _last_call < 25.0 or dir.length() < 0.01:
		return
	var what: Array = ["dog_howl_far", "roar", "creature_growls", "monster_big", "horde"]
	if "brute" in kinds:
		what = ["monster_big", "roar"]
	elif kinds.all(func(k): return k in ["dog"]) and not kinds.is_empty():
		what = ["dog_howl_far", "dogs_far"]
	elif "snork" in kinds or "husk" in kinds:
		what = ["creature_growls", "roar", "horde"]
	var n: String = what[randi() % what.size()]
	if not has(n):
		return
	_last_call = now
	var pos: Vector3 = Game.player.global_position + dir.normalized() * randf_range(90.0, 120.0) + Vector3(0, 3, 0)
	at(n, pos, -7.0, 70.0, 0.05, randf_range(0.85, 1.0))

func thunder(dist: float) -> void:
	await get_tree().create_timer(clampf(dist / 343.0, 0.05, 4.0), false).timeout
	_flat("thunder" if dist < 350.0 else "thunder_far", -3.0 if dist < 350.0 else -8.0, randf_range(0.88, 1.06), "Ambience")

# ------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	var p = Game.player if is_instance_valid(Game.player) else null
	var live := mode == "game" and p != null
	_ambience(delta, live)
	_rooms(delta, live)
	_music(delta, live, p)
	if live and not get_tree().paused:
		_events(delta, p)
		_body(delta, p)

func _layer(name: String, bus: String, db: float, delta: float, rate := 0.6) -> void:
	if not _layers.has(name):
		if db < -55.0:
			return
		var n := AudioStreamPlayer.new()
		n.stream = stream(name, true)
		n.bus = bus
		n.volume_db = -60.0
		add_child(n)
		n.play(randf() * 10.0)
		_layers[name] = n
	var l: AudioStreamPlayer = _layers[name]
	l.volume_db = move_toward(l.volume_db, db, delta * rate * maxf(6.0, absf(db - l.volume_db)))
	if l.volume_db < -58.0 and db < -55.0:
		l.queue_free()
		_layers.erase(name)

## 0…1 to decibels, with `top` at 1 and silence at 0.
func _lv(k: float, top: float) -> float:
	return -60.0 if k < 0.02 else top + linear_to_db(clampf(k, 0.02, 1.0))

func _ambience(delta: float, live: bool) -> void:
	var menu := mode == "menu"
	var h := Game.minutes / 60.0
	var night := 1.0 if menu else smoothstep(20.2, 21.8, h) + 1.0 - smoothstep(4.2, 5.8, h)
	var on := 1.0 if live else 0.0
	var em := 1.0 if Game.emission == 2 else (clampf(Game.emission_t / 75.0, 0.0, 1.0) if Game.emission == 1 else Game.em_vis)
	var calm := (1.0 - em) * (1.0 - Game.rain * 0.9)
	var morning := smoothstep(4.6, 6.0, h) * (1.0 - smoothstep(9.0, 12.0, h))
	var green := 0.45 + 0.55 * Game.forest
	_layer("amb_ext_wind", "Ambience", _lv(on * (0.35 + Game.wind * 0.4), -4.0) if not menu else -24.0, delta)
	_layer("lp_wind_hard", "Ambience", _lv(on * smoothstep(0.4, 1.0, Game.wind), -7.0), delta)
	_layer("lp_storm", "Ambience", _lv(on * smoothstep(0.35, 1.0, em), -6.0), delta)
	_layer("lp_rattle", "Ambience", _lv(on * smoothstep(0.55, 1.0, Game.wind) * (1.0 - Game.forest), -15.0), delta)
	_layer("lp_meadow", "Ambience", _lv(on * calm * (1.0 - night), -4.0), delta)
	_layer("lp_birds", "Ambience", _lv(on * calm * (1.0 - night) * green * (0.35 + 0.65 * morning), -4.0), delta)
	_layer("lp_crickets", "Ambience", _lv(maxf(on * calm, 1.0 if menu else 0.0) * night, -8.0), delta)
	_layer("lp_frogs", "Ambience", _lv(on * calm * night * Game.forest, -19.0), delta)
	_layer("lp_rain", "Ambience", _lv(on * smoothstep(0.0, 0.5, Game.rain), -8.0), delta)
	_layer("lp_rain_hard", "Ambience", _lv(on * smoothstep(0.45, 1.0, Game.rain), -7.0), delta)
	# under a roof
	var ins := on * Game.indoors
	_layer("lp_wind", "Room", _lv(ins * (0.35 + 0.65 * maxf(Game.wind, em)), -3.0), delta, 1.0)
	_layer("lp_room", "Room", _lv(ins * 0.8, -9.0), delta, 1.0)
	_layer("lp_rain_in", "Room", _lv(ins * Game.rain, -10.0), delta, 1.0)
	_layer("lp_rain_roof", "Room", _lv(ins * Game.rain, -14.0), delta, 1.0)
	# dread
	_layer("lp_dread", "Room", _lv(on * maxf(em * 0.8, night * 0.16), -15.0), delta, 0.2)
	var bad := 0.0
	if live:
		bad = em * (1.0 - Game.indoors) if Game.emission == 2 else maxf(em * 0.25 * (1.0 - Game.indoors), smoothstep(0.0, 1.0, Game.edge) * 0.4)
	_layer("geiger_crazy", "World", _lv(bad, -16.0), delta, 2.0)

## The sound of the space: walls muffle what is outside, and rooms ring.
func _rooms(delta: float, live: bool) -> void:
	var ins: float = Game.indoors if live else 0.0
	var paused := get_tree().paused
	var k := clampf(delta * 3.0, 0.0, 1.0)
	_space["cut"] = lerpf(_space["cut"], 700.0 if paused and live else lerpf(20500.0, 1300.0, sqrt(ins)), k)
	_space["amb"] = lerpf(_space["amb"], -8.0 * ins - (4.0 if paused and live else 0.0), k)
	_space["wet"] = lerpf(_space["wet"], lerpf(lerpf(0.10, 0.04, Game.forest), 0.26, ins), k)
	_space["room"] = lerpf(_space["room"], lerpf(0.86, 0.5, ins), k)
	_muffle.cutoff_hz = _space["cut"]
	_bus("Ambience", _space["amb"])
	_echo.wet = _space["wet"]
	_echo.room_size = _space["room"]
	_echo.damping = lerpf(0.7, 0.35, ins)
	_echo.predelay_msec = lerpf(140.0, 25.0, ins)
	_voice_echo.wet = lerpf(0.0, 0.09, ins)
	_voice_echo.room_size = lerpf(0.2, 0.42, ins)
	_duck = move_toward(_duck, 0.0, delta * 2.2)
	_bus("World", -60.0 if mode == "loading" else -7.0 * _duck)
	_bus("Ambience", _space["amb"] - 9.0 * _duck)
	_gun_echo.wet = lerpf(0.08, 0.2, ins)
	_gun_echo.room_size = lerpf(0.7, 0.4, ins)
	_gun_echo.damping = lerpf(0.6, 0.3, ins)

## Distant life, and the noises of empty buildings.
func _events(delta: float, p: Node3D) -> void:
	_event_cd -= delta
	if _event_cd > 0.0 or Game.emission == 2:
		return
	var a := randf() * TAU
	var far := p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(35.0, 85.0) + Vector3(0, randf_range(3, 12), 0)
	var h := Game.minutes / 60.0
	if Game.indoors > 0.5:
		_event_cd = randf_range(5.0, 14.0)
		var near := p.global_position + Vector3(cos(a) * 7.0, randf_range(0.2, 3.0), sin(a) * 7.0)
		var n: String = ["drip", "drip", "drip", "knock", "thump", "pipe"][randi() % 6]
		at(n, near, {"drip": -11.0}.get(n, -12.0), 6.0, 0.12)
		return
	_event_cd = randf_range(7.0, 22.0) * (1.6 if Game.rain > 0.3 else 1.0)
	var what := ""
	var now := Time.get_ticks_msec() / 1000.0
	# the bowed-metal groan of wind in a ruin: rare, or it sounds like constant screaming
	if Game.wind > 0.65 and randf() < 0.25 and now - _last_groan > 120.0:
		what = "groan"
		_last_groan = now
	elif Game.is_night():
		what = ["owl", "owl", "wolf", "dog_howl_far", "dogs_far", "growl_deep", "shot_far", "knock"][randi() % 8]
	elif Game.rain < 0.3:
		var set_ := ["crow1", "crow2", "raven", "raven", "dogs_far", "shot_far"]
		if Game.forest > 0.3 or h < 10.0:
			set_.append_array(["woodpecker", "woodpecker", "cuckoo"])
		if h > 17.8 and h < 18.6:
			set_.append_array(["bells_far", "bells_far", "bells_far"])
		what = set_[randi() % set_.size()]
	if what != "":
		var quiet: float = {"shot_far": -6.0, "groan": -22.0, "knock": -8.0, "bells_far": -14.0, "dogs_far": -14.0, "growl_deep": -8.0}.get(what, -6.0)
		at(what, far, quiet, 26.0, 0.05)

## Your own body: heart and breath.
func _body(delta: float, p: Node3D) -> void:
	var low := 0.0 if p.dead else clampf((40.0 - p.health) / 40.0, 0.0, 1.0)
	_layer("heartbeat_fast", "World", _lv(low, -8.0), delta, 2.0)
	var run: bool = not p.dead and Vector2(p.velocity.x, p.velocity.z).length() > 6.0
	_breath = clampf(_breath + delta * (0.14 if run else -0.22), 0.0, 1.0)
	_layer("breath", "World", _lv(smoothstep(0.55, 1.0, _breath), -19.0), delta, 1.0)

# ------------------------------------------------------------ music
## Pieces for a mood: assets/music/<mood>_1.ogg, _2…
func _score(mood: String) -> Array:
	return range(1, 13).map(func(i): return "%s_%d" % [mood, i]).filter(func(n): return Game.has_ogg(MUSIC + n + ".ogg"))

func _music(delta: float, live: bool, p) -> void:
	_combat = maxf(0.0, _combat - delta)
	if live and not p.dead:
		var t := threat_now(p)
		_threat = move_toward(_threat, t, delta * (1.0 if t > _threat else 0.2))
	else:
		_threat = move_toward(_threat, 0.0, delta)
	# on above 0.25; off only once it has stayed under 0.12 for a while
	if _threat > 0.25:
		_fighting = true
		_calm_t = 0.0
	elif _threat < 0.12:
		_calm_t += delta
		if _calm_t > 6.0:
			_fighting = false
	else:
		_calm_t = 0.0
	var st := ""
	if mode == "menu":
		st = "menu"
	elif mode == "loading":
		st = _track_state if _track_state == "menu" else ""
	elif live and not p.dead:
		if Game.emission == 2:
			st = "emission"
		elif _fighting and Game.emission == 0:
			st = "fight"
		elif Game.emission == 1:
			st = ""
		elif Game.is_night():
			st = "night"
		elif p.global_position.distance_to(Game.camp) < 16.0:
			st = "camp"
		else:
			st = "day"
	# walking in and out of the camp doesn't cut a piece short
	if _track and _track.playing and st in ["camp", "day"] and _track_state in ["camp", "day"]:
		st = _track_state
	var pressing := st in ["menu", "fight", "emission"]
	if _track and _track_state == "fight" and st == "fight":     # fades in over ~2 s
		_track.volume_db = move_toward(_track.volume_db, 5.0, delta * 24.0)
	if st != _track_state:
		_fade_out(8.0 if _track_state == "fight" else (2.0 if pressing else 5.0))
		_track_state = st
		_silence = 0.0 if pressing else randf_range(6.0, 20.0)
	if st != "" and (_track == null or not _track.playing):
		_silence -= delta
		if _silence <= 0.0:
			var l := _score(st)
			_silence = 2.0 if pressing else randf_range(45.0, 110.0)      # quiet after the piece
			if l.size() > 1:
				l.erase(_song)
			if not l.is_empty():
				_start(l[randi() % l.size()], 2.0 if st == "fight" else (6.0 if st == "menu" else (1.2 if pressing else 5.0)), pressing)

func _start(n: String, fade: float, loop: bool) -> void:
	var s := Game.ogg(MUSIC + n + ".ogg")
	if s == null:
		return
	s.loop = loop
	_song = n
	_fade_out(fade)
	_track = AudioStreamPlayer.new()
	_track.stream = s
	_track.bus = "Music"
	_track.volume_db = -40.0
	add_child(_track)
	_track.play()
	if _track_state == "fight":      # _music brings it up
		return
	create_tween().tween_property(_track, "volume_db", {"menu": 4.0, "fight": 5.0, "emission": 3.0}.get(_track_state, 0.0), fade).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func _fade_out(sec: float) -> void:
	if _track == null:
		return
	var t := _track
	_track = null
	var tw := create_tween()
	tw.tween_property(t, "volume_db", -50.0, sec)
	tw.tween_callback(t.queue_free)

# ------------------------------------------------------------ interface
## Every button gets its sounds: a pencil on paper, keys on the PDA.
func _on_node(n: Node) -> void:
	if n is BaseButton:
		var ink := n is PropUi.InkButton
		n.mouse_entered.connect(func() -> void:
			if not n.disabled:
				ui("pencil" if ink else "pda_tick", -15.0 if ink else -24.0, 0.1))
		n.pressed.connect(func() -> void: ui("pencil_tick" if ink else "pda_key", -11.0))
	elif n.has_signal("changed") and n is Control and "paper" in n:
		var last := [-1]
		n.changed.connect(func(v: float) -> void:
			var q := int(v * 20.0)
			if q != last[0]:
				last[0] = q
				ui("pencil" if n.paper else "pda_tick", -18.0))
