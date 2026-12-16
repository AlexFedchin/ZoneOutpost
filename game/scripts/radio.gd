extends Node
## The stalkers at their posts call out what is happening over the radio: contacts
## with their side, a brute, a bloodsucker, reloading, a man down, a flare up. Lines
## are in data/radio.json (speaker = voice id); Voice plays a recording from
## assets/vo/ when one exists for the line, else the live voice, else subtitles.

const GAP := 8.0                 # at most one radio line this often
const SPEAKERS := ["grisha", "vera", "tolik"]

var main: Node3D
var lines := {}                  # event -> voice id -> [texts]
var log_lines: Array = []        # what was said, for tests: [speaker, text]
var _last := -100.0              # when the last radio line was
var _cd := {}                    # event -> when it may be said again
var _calm := 0.0                 # seconds without mutants about
var _shots := {}                 # npc -> rounds it had fired
var _poll := 0.0

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func ready_world() -> void:
	var f := FileAccess.open("res://data/radio.json", FileAccess.READ)
	if f:
		lines = JSON.parse_string(f.get_as_text())
	if main and main.get("waves"):
		var w = main.waves
		w.came.connect(_on_came)
		if w.has_signal("coming"):
			w.coming.connect(_on_coming)
	Game.stalker_down.connect(_on_down)
	Game.killed.connect(_on_killed)
	hook_defences()

## The defences feature may come later than this one.
func hook_defences() -> void:
	var d = main.features.get("Defences") if main else null
	if d and d.has_signal("tripped") and not d.tripped.is_connected(_on_tripped):
		d.tripped.connect(_on_tripped)

func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0 or not is_instance_valid(Game.player):
		return
	_poll = 0.25
	hook_defences()
	# a stalker's magazine going back to full: reloading
	for n in Game.npcs:
		if not is_instance_valid(n) or not n.alive:
			continue
		var s: int = n.get("_shots") if n.get("_shots") != null else 0
		if _shots.get(n, 0) > 2 and s == 0:
			reload_call(n)
		_shots[n] = s
	# a lull: nobody about for a long while, at night
	var any := false
	for m in Game.monsters:
		if is_instance_valid(m) and not m.dead:
			any = true
			break
	_calm = 0.0 if any or not Game.is_night() else _calm + 0.25
	if _calm > 50.0:
		_calm = 0.0
		say_event("lull", {}, null, 90.0, 0.6)

# ------------------------------------------------------------ events
func _side_of(pos: Vector3) -> String:
	var d := pos - Game.camp
	var best := "north"
	var bd := -2.0
	for s in Waves.SIDES:
		var v: Vector3 = s[1]
		var k := v.normalized().dot(Vector3(d.x, 0, d.z).normalized())
		if k > bd:
			bd = k
			best = s[0]
	return best

func _on_came(kinds: Array, where: String) -> void:
	var ev := "contact"
	if "bloodsucker" in kinds:
		ev = "bloodsucker"
	elif "brute" in kinds:
		ev = "brute"
	elif randf() < 0.35:
		return
	say_event(ev, {"side": where}, null, 20.0 if ev == "contact" else 10.0, 1.0)

func _on_coming(_dir: Vector3) -> void:
	if main and main.get("waves") and Sfx.has_method("distant_call"):
		Sfx.distant_call(_dir, main.waves.get("_next") if main.waves.get("_next") != null else [])

func _on_down(npc: Node3D) -> void:
	say_event("down", {"name": str(npc.voice_id).capitalize()}, npc, 5.0, 1.0)

func _on_tripped(where: Vector3) -> void:
	say_event("flare", {"side": _side_of(where)}, null, 12.0, 1.0)

func _on_killed(_m: Node3D, by_player: bool) -> void:
	if not by_player:
		say_event("kill", {}, null, 30.0, 0.2)

func reload_call(npc: Node3D) -> void:
	say_event("reload", {}, null, 30.0, 0.35, npc)

## Pick a speaker and a line for `ev` and say it over the radio. `cd` is how long
## before this event may be called again, `chance` how likely it is at all.
func say_event(ev: String, vars: Dictionary, except, cd: float, chance: float, who = null) -> bool:
	if main and main.get("intro_on"):          # the opening film has its own voices
		return false
	var now := _now()
	var last := maxf(_last, float(main.get("_contact")) if main and main.get("_contact") != null else -100.0)
	if now - last < GAP / Game.time_scale or now < _cd.get(ev, 0.0) or randf() > chance or not lines.has(ev):
		return false
	var cands: Array = []
	if who != null:
		cands = [who]
	else:
		for n in Game.npcs:
			if is_instance_valid(n) and n.alive and not n.is_trader and n != except and (n.voice_id in SPEAKERS or (n.voice_id == "belov" and lines[ev].has("belov") and ev != "contact")):
				cands.append(n)
	cands = cands.filter(func(n): return lines[ev].has(n.voice_id))
	if cands.is_empty():
		return false
	var n = cands[randi() % cands.size()]
	var text: String = (lines[ev][n.voice_id] as Array).pick_random()
	text = _fill(text, vars)
	_last = now
	_cd[ev] = now + cd / Game.time_scale
	log_lines.append([n.voice_id, text])
	n.speak(text, true, false)
	return true

func _fill(text: String, vars: Dictionary) -> String:
	var side: String = vars.get("side", "")
	return text.replace("{side}", side).replace("{Side}", side.capitalize()).replace("{name}", str(vars.get("name", "")))

## Every line they can call out, for voice/bake_vo.py: [[voice, text], ...].
func spoken() -> Array:
	var out: Array = []
	for ev in lines:
		for who in lines[ev]:
			for t in lines[ev][who]:
				if "{name}" in t:
					for n in ["belov", "vera", "grisha", "tolik"]:
						if n != who:
							out.append([who, _fill(t, {"name": n.capitalize()})])
				elif "{side}" in t or "{Side}" in t:
					for s in Waves.SIDES:
						out.append([who, _fill(t, {"side": s[0]})])
				else:
					out.append([who, t])
	return out

# ------------------------------------------------------------ test
func selftest() -> void:
	print("[test] radio lines loaded for events: ", lines.keys())
	_cd.clear()
	_last = -100.0
	if main:
		main.set("_contact", -100.0)
	log_lines.clear()
	for i in 12:
		_on_came(["dog", "husk"], "east")
		if not log_lines.is_empty():
			break
	var a := log_lines.size()
	for i in 10:
		_on_came(["dog", "husk"], "east")
	print("[test] radio: contact lines %d (then 10 more immediately: %d total, cooldown holds: %s)" % [a, log_lines.size(), str(log_lines.size() <= 1)])
	print("[test] radio said: ", log_lines)
	for ev in ["brute", "bloodsucker", "down", "flare", "kill", "lull", "reload"]:
		_last = -100.0
		_cd.clear()
		log_lines.clear()
		var tries := 0
		while log_lines.is_empty() and tries < 30:
			say_event(ev, {"side": "north", "name": "Grisha"}, null, 1.0, 1.0)
			_last = -100.0 if log_lines.is_empty() else _last
			tries += 1
		print("[test] radio %s -> %s" % [ev, log_lines])
	_last = -100.0
	_cd.clear()
	log_lines.clear()
	var n = Game.npcs[2]
	Game.stalker_down.emit(n)
	Game.stalker_down.emit(Game.npcs[3])
	print("[test] radio man down twice: %d line(s) %s" % [log_lines.size(), log_lines])
	await _recorded_test()
	await _music_test()

## A recorded line over the radio: is it on the radio's bus, with its filter and squelch?
func _recorded_test() -> void:
	var was := Voice.enabled
	Voice.enabled = true
	var n = main._npc("Major Belov")
	n.speak(main.EMISSION_ALARM, true, true)
	await get_tree().create_timer(0.3).timeout
	var b := AudioServer.get_bus_index("Radio")
	var on := Voice.get_children().filter(func(c): return c is AudioStreamPlayer and c.bus == "Radio" and c.playing)
	print("[test] a recorded radio line: %d players on the Radio bus (voice and squelch), filters %d" % [on.size(), AudioServer.get_bus_effect_count(b)])
	Voice.stop(n)
	Voice.enabled = was

## Monsters near the player: the threat and the fight music's level over a few seconds.
func _music_test() -> void:
	var p = Game.player
	if p == null or main == null:
		print("[test] music: no player")
		return
	var was: String = Sfx.mode
	Sfx.mode = "game"
	var ms: Array = []
	for i in 4:
		var m = main._spawn_monster(["dog", "husk", "snork", "dog"][i], p.global_position + Vector3(14 + i * 5, 0, 6))
		m.set_physics_process(false)
		m.set_process(false)
		ms.append(m)
	for t in 6:
		await get_tree().create_timer(1.0, false).timeout
		print("[test] music with 4 mutants, t=%ds: threat %.2f raw %.2f fight %s state %s track %.1f dB" % [t + 1, Sfx._threat, Sfx.threat_now(p), Sfx._fighting, Sfx._track_state, Sfx._track.volume_db if Sfx._track else -99.0])
	for m in ms:
		Game.monsters.erase(m)
		m.queue_free()
	for t in 16:
		await get_tree().create_timer(1.0, false).timeout
		if t % 2 == 1:
			print("[test] music gone, t=%ds: threat %.2f fight %s state %s track %.1f dB" % [t + 1, Sfx._threat, Sfx._fighting, Sfx._track_state, Sfx._track.volume_db if Sfx._track else -99.0])
	Sfx.mode = was
