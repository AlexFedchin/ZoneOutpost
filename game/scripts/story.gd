extends Node
## The story, "The call from Unit 5" (docs/campaign.md): the chapters, the radio message at 20:00,
## the story's jobs (handed to jobs.gd), the siege and Belov's way to the plant.
## Everything is kept in Game.story (saved with the game); the text is in data/story.json.
##   chapter 0 arrival, 1 radio fixed, 2 the notebook, 3 the notes (and the dampener),
##   4 the expedition, 5 the end.
## Every step of the story is a mission (missions()): always on the HUD, the minimap, the PDA's
## map and its Missions tab, so nothing hangs on a notice you might miss.
## Pacing: day 1 is for learning the camp and the first night; Belov's radio job comes at the first
## dawn, and after the notebook Vera takes a day before she sends you to the lab.

const LISTEN_R := 40.0          # the radio message plays when you are this close to the radio

var main: Node
var _d: Dictionary = {}
var _jobs: Node
var _radio_busy := false

func _ready() -> void:
	_d = _read()

func _read() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	return d if d is Dictionary else {}

func ready_world() -> void:
	_jobs = main.features.get("Jobs")
	if _jobs:
		_jobs.job_done.connect(_on_job_done)
	Game.dusk.connect(_on_dusk)
	Game.dawn.connect(_on_dawn)
	ready_world_again()

func chapter() -> int:
	return int(Game.story.get("chapter", 0))

func flag(k: String) -> bool:
	return bool(Game.story.get(k, false))

func put(k: String, v = true) -> void:
	Game.story[k] = v

func set_chapter(n: int) -> void:
	Game.story["chapter"] = n
	_refresh()
	if Game.test_mode:
		print("[test] chapter %d: %s" % [n, Game.story["so_far"]])

## The short "story so far" that the improvised speech (talk.gd) can mention.
func _refresh() -> void:
	var ch := chapter()
	if ch == 3 and flag("collected"):
		ch = 4                           # the dampener is in hand
	var s: String = _d.get("so_far", [""])[clampi(ch, 0, 5)]
	if flag("siege_tonight"):
		s += _d.get("so_far_siege", "")
	if flag("go_ready"):
		s += _d.get("so_far_ready", "")
	Game.story["so_far"] = s

## Put one of the story's jobs on offer.
func _offer(id: String) -> void:
	if _jobs == null:
		return
	var t: Dictionary = _d["jobs"][id].duplicate(true)
	var pay := int(t.get("pay", 0))
	t["id"] = "s_" + id
	t["reward"] = {"money": pay, "items": t.get("items", {})}
	t["need"] = t.get("need", {})
	if t.has("item"):
		t["need"] = {t["item"]: 1}
	if t["kind"] == "bolts":
		t["seen"] = []
	if id == "radio":
		put("radio_offered")
	_jobs.add_offer(t, true)

func _on_job_done(j: Dictionary) -> void:
	match str(j["id"]):
		"s_radio":
			put("radio_fixed")
			set_chapter(1)
		"s_heli":
			set_chapter(2)
			put("lab_wait", Game.day)       # Vera needs a day: the lab is offered at a later dawn
		"s_lab":
			set_chapter(3)
			put("suit_for_sale")
			if not Items.has_suit("ozk"):
				Game.stock["suit:ozk"] = 1
			Game.notify.emit("Kuzmich has the radiation suit for sale now")
			_offer("dampener")
		"s_dampener":
			put("dampener_building")
		"s_collect":
			put("dampener_building", false)
			put("collected")
			put("siege_tonight")          # the waves read it at the next dusk
			_refresh()
			if Game.test_mode:
				print("[test] siege armed for the next night")

func _on_dusk() -> void:
	if flag("siege_tonight"):
		put("siege_seen")

func _on_dawn() -> void:
	if chapter() == 0 and not flag("radio_offered"):
		_offer("radio")                   # the morning after the first night
	if Game.story.has("lab_wait") and Game.day > int(Game.story["lab_wait"]):
		Game.story.erase("lab_wait")
		_offer("lab")
	if flag("dampener_building") and not flag("collect_offered"):
		put("collect_offered")
		_offer("collect")
		Game.notify.emit("Grisha says the dampener is ready")
	if flag("siege_seen"):
		put("siege_seen", false)
		put("siege_tonight", false)
		if main.game_over or Game.base_hp <= 0.0:
			return
		put("go_ready")
		_refresh()
		Game.notify.emit("The outpost held. Belov wants a word.")
		if Game.test_mode:
			print("[test] the outpost held: Belov is ready to send you")

# ------------------------------------------------------------------ the radio message
func _process(_delta: float) -> void:
	if _radio_busy or not flag("radio_fixed") or flag("radio_played") or main == null or not main.started:
		return
	if (Game.minutes >= 20.0 * 60.0 or Game.minutes < Game.DAWN) and Game.player and not Game.player.dead and _near_radio():
		_radio()

func _radio_pos() -> Vector3:
	return Game.places["radio"]["pos"] if Game.places.has("radio") else Game.camp

func _near_radio() -> bool:
	var p: Vector3 = Game.player.global_position
	var r := _radio_pos()
	return Vector2(p.x - r.x, p.z - r.z).length() < LISTEN_R

func _radio() -> void:
	_radio_busy = true
	put("radio_played")
	var at := _radio_pos()
	var k := 0.05 if Game.test_mode else 1.0
	for line in _d.get("radio", []):
		Sfx.at("squelch", at, 2.0, 14.0)
		Sfx.at("radio_static", at, -4.0, 10.0)
		await get_tree().create_timer(1.3 * k, false).timeout
		if Game.player and Voice.recorded("sasha", str(line)) != "":
			var over := [false]
			Voice.say(Game.player, "sasha", str(line), true, func() -> void: Game.say.emit("Radio", str(line), true), true, func() -> void: over[0] = true)
			var t := 0.0
			while not over[0] and t < 10.0:
				t += get_process_delta_time()
				await get_tree().process_frame
			await get_tree().create_timer(0.8 * k, false).timeout
		else:
			Game.say.emit("Radio", str(line), true)
			await get_tree().create_timer(4.2 * k, false).timeout
	Sfx.at("squelch", at, 0.0, 14.0)
	var v = main._npc("Vera")
	if v and v.alive:
		v.speak(str(_d.get("vera_radio", "")), false, true)
	await get_tree().create_timer(3.0 * k, false).timeout
	_offer("heli")
	_offer("bolts")
	_radio_busy = false

# ------------------------------------------------------------------ Belov: the first word and the last question
func topics(npc) -> Array:
	if npc.voice_id == _who("belov") and chapter() == 0 and not flag("met_belov"):
		return [{"id": "arrival", "ask": str(_d.get("arrival_ask", "")), "action": "f:Story:arrival"}]
	if npc.voice_id == _who("belov") and flag("go_ready") and chapter() < 5:      # (4: on the way there; come back from the menu and you can set out again)
		return [{"id": "go_plant", "ask": "I'm ready to go to the plant.", "action": "f:Story:go"}]
	return []

## Who has this stalker's part in the story now: themselves, or whoever took over when they died.
func _who(vid: String) -> String:
	return _jobs.stand_in(vid) if _jobs else vid

func on_option(_npc, t: Dictionary) -> String:
	if str(t.get("id", "")) == "arrival":
		put("met_belov")
		Game.log_event("Newbie reported to Major Belov.")
		return str(_d.get("arrival", ""))
	if not main.has_method("start_expedition"):
		Game.notify.emit(str(_d.get("no_way", "The way isn't ready yet")))
		return str(_d.get("belov_wait", "Not yet."))
	_go.call_deferred()
	return str(_d.get("belov_go", "Go."))

## What the story says aloud, for voice/bake_vo.py: [[voice, text], ...].
func spoken() -> Array:
	var out: Array = [["newbie", "I'm ready to go to the plant."], ["vera", _d["vera_radio"]], ["belov", _d["belov_go"]], ["belov", _d["belov_wait"]],
		["newbie", _d["arrival_ask"]], ["belov", _d["arrival"]]]
	for s in _d["radio"] + _d["trip"]["pda"]:
		out.append(["sasha", s])
	return out

func _go() -> void:
	await get_tree().create_timer(2.5, false).timeout
	set_chapter(4)
	main.start_expedition()

# ------------------------------------------------------------------ the missions
## Every step of the story there is now, for the HUD, the minimaps and the PDA:
## [{"id", "title", "steps": [[text, done], ...], "step": the one you are on, "pos": Vector3 (where it
## leads; INF only if nowhere is known), "who": the stalker to talk to, or ""}]. Worked out from the
## story's flags and its jobs, so a save needs nothing new. Cached for a moment: it is asked every frame.
var _ms: Array = []
var _ms_at := -1000

func missions() -> Array:
	var now := Time.get_ticks_msec()
	if now - _ms_at < 250 and not Game.test_mode:
		return _ms
	_ms_at = now
	_ms = _missions()
	return _ms

func _missions() -> Array:
	var out: Array = []
	if _jobs == null:
		return out
	var t: Dictionary = _d.get("missions", {})
	var ch := chapter()
	if ch == 0 and not flag("radio_offered"):
		var met := flag("met_belov")
		out.append(_m("arrival", t.get("arrival", ""), [[t.get("report", ""), met], [t.get("first_night", ""), false]],
			_at(_who("belov")) if not met else Game.camp, "" if met else _who("belov")))
	if flag("go_ready") and ch < 5:
		out.append(_m("go", t.get("go", ""), [[t.get("go_step", ""), false]], _at(_who("belov")), _who("belov")))
	if flag("siege_tonight"):
		out.append(_m("siege", t.get("siege", ""), [[t.get("siege_ready", ""), flag("siege_seen")], [t.get("siege_hold", ""), false]], Game.camp, ""))
	if flag("radio_fixed") and not flag("radio_played"):
		out.append(_m("signal", t.get("signal", ""), [[t.get("listen", ""), false]], _radio_pos(), ""))
	if Game.story.has("lab_wait"):
		out.append(_m("lab_wait", str(_d["jobs"]["lab"]["title"]), [[t.get("lab_wait", ""), false]], _at(_who("vera")), ""))
	if flag("dampener_building") and not flag("collect_offered"):
		out.append(_m("building", str(_d["jobs"]["dampener"]["title"]), [[t.get("building", ""), false]], _at(_who("grisha")), ""))
	for j in _jobs.offers:                       # offered: go and talk to them
		if j.get("story", false):
			var g := str(j["giver"])
			out.append(_m(str(j["id"]), str(j["title"]), [[(str(j["offer_step"]) if j.has("offer_step") else tr("Talk to %s") % tr(_jobs.NAMES.get(g, g))), false]], _at(g), g))
	for j in _jobs.active:                       # taken: its own steps
		if j.get("story", false):
			var tg: Dictionary = _jobs.target(j)
			out.append(_m(str(j["id"]), str(j["title"]), _jobs.steps(j), tg["pos"], tg["who"]))
	return out

func _m(id: String, title: String, steps: Array, pos: Vector3, who: String) -> Dictionary:
	var step := ""
	var shown: Array = []
	for st in steps:
		shown.append([tr(str(st[0])), st[1]])
		if step == "" and not st[1]:
			step = tr(str(st[0]))
	return {"id": id, "title": tr(title), "steps": shown, "step": step, "pos": pos, "who": who}

func _at(vid: String) -> Vector3:
	var n = _jobs._npc(vid) if _jobs else null
	return n.global_position if n and is_instance_valid(n) and n.alive else Game.camp

## The stalkers a mission wants you to talk to now (a rhombus by their name).
func talk_targets() -> Array:
	var out: Array = []
	for m in missions():
		if m["who"] != "" and not out.has(m["who"]):
			out.append(m["who"])
	return out

## The story so far, for the PDA: [[title, text], ...] in order.
func journal() -> Array:
	var out: Array = []
	for e in _d.get("journal", []):
		var w := str(e["when"])
		var seen := w == "start" or (chapter() >= int(w.substr(2)) if w.begins_with("ch") else flag(w))
		if seen:
			out.append([tr(str(e["title"])), tr(str(e["text"]))])
	return out

# ------------------------------------------------------------------ save
func save_state() -> Dictionary:
	return {}          # everything is in Game.story

func load_state(_d2: Dictionary) -> void:
	# saved while the radio was still talking: what comes after the message was never offered
	if _jobs and flag("radio_played") and chapter() == 1:
		var has := func(id: String) -> bool: return (_jobs.offers + _jobs.active).any(func(j): return str(j["id"]) == id)
		if not has.call("s_heli"):
			_offer("heli")
			if not has.call("s_bolts"):
				_offer("bolts")
	_refresh()

# ------------------------------------------------------------------ test
func _check(what: String, ok: bool) -> void:
	print("[test] %s: %s" % [what, "ok" if ok else "FAILED"])

func _talk(vid: String, ask: String) -> String:
	var n = main._npc({"belov": "Major Belov", "vera": "Vera", "grisha": "Grisha 'Lantern'", "kuzmich": "Kuzmich", "tolik": "Tolik 'Mute'"}[vid])
	for t in main._topics(n):
		if t["ask"] == ask:
			var a: String = t["action"]
			var f = main.features.get(a.get_slice(":", 1))
			var r: String = f.on_option(n, t)
			print("[test]   %s: %s" % [vid, r])
			return r
	print("[test]   (%s has no option \"%s\")" % [vid, ask])
	return ""

## Print the missions; every one must have a step and a place on the map. With `who`, one must want that stalker.
func _missions_ok(when: String, who := "") -> bool:
	var ms := missions()
	var ok := not ms.is_empty()
	for m in ms:
		print("[test]   mission [%s] %s: %s  at %s%s" % [when, m["title"], m["step"], m["pos"], ("  (talk to %s)" % m["who"]) if m["who"] != "" else ""])
		ok = ok and m["step"] != "" and m["pos"] != Vector3.INF
	if who != "":
		ok = ok and talk_targets().has(who)
	_check("missions (%s): each has a step and a map point" % when, ok)
	return ok

## The whole story, from the first radio to Belov's last question.
func selftest() -> void:
	_jobs._fake_places()
	var pl: Node3D = Game.player
	Game.story = {"chapter": 0}
	Game.day = 1
	_jobs.offers.clear()
	_jobs.active.clear()
	ready_world_again()
	_check("day 1: no story job yet, the arrival mission points at Belov", _jobs._offer_for("belov").is_empty() and _missions_ok("arrival", "belov"))
	_check("Belov has the arrival talk", _talk("belov", str(_d["arrival_ask"])) != "" and flag("met_belov"))
	_missions_ok("arrival (reported)")
	Game.day = 2
	_on_dawn()
	_check("the first dawn: the radio job is on offer from Belov", chapter() == 0 and not _jobs._offer_for("belov").is_empty() and _missions_ok("radio offered", "belov"))
	_talk("belov", "Got any work?")
	_missions_ok("radio taken")
	Items.give("old radio", 1)
	Items.give("scrap copper", 2)
	_check("Grisha gets \"About the job...\"", _talk("grisha", "About the job...") != "")
	_check("radio fixed, chapter 1", chapter() == 1 and flag("radio_fixed"))
	# the evening message: only by the radio
	_check("the signal mission points at the radio", _missions_ok("signal") and missions().any(func(m): return m["id"] == "signal" and m["pos"].distance_to(_radio_pos()) < 1.0))
	pl.global_position = _radio_pos() + Vector3(LISTEN_R + 20.0, 0.5, 0)
	Game.minutes = 20.0 * 60.0 + 5.0
	await get_tree().create_timer(0.3).timeout
	_check("far from the radio, it waits", not flag("radio_played"))
	pl.global_position = _radio_pos() + Vector3(3, 0.5, 3)
	await get_tree().create_timer(0.1).timeout
	var said: Array = []
	Game.say.connect(func(who, text, _r): said.append(who + ": " + text))
	for i in 200:
		await get_tree().create_timer(0.1).timeout
		if not _radio_busy and flag("radio_played") and not _jobs._offer_for("vera").is_empty():
			break
	print("[test] radio lines: ", said.size())
	for s in said:
		print("[test]   ", s)
	_check("the radio played once, Vera's and Tolik's jobs are on offer", flag("radio_played") and not _jobs._offer_for("vera").is_empty() and not _jobs._offer_for("tolik").is_empty())
	_check("Vera and Tolik get the rhombus", talk_targets().has("vera") and talk_targets().has("tolik"))
	_missions_ok("after the radio")
	# Tolik's bolts
	_talk("tolik", "Got any work?")
	for i in 3:
		var a := Node3D.new()
		main.add_child(a)
		a.global_position = Game.camp + Vector3(9 * i, 0, 50)
		_jobs.bolt_in(a)
		a.queue_free()
	_talk("tolik", "About the job...")
	# the helicopter and the notebook
	_talk("vera", "Got any work?")
	_missions_ok("heli taken")
	var pk: Node = _jobs._pickups.get("s_heli")
	_check("the notebook lies at the helicopter", pk != null and pk.global_position.distance_to(Game.places["heli_note"]["pos"]) < 3.0)
	pk.interact(pl)
	_check("q:notebook in the bag", Items.count("q:notebook") == 1)
	_talk("vera", "About the job...")
	_check("chapter 2, the notebook is Vera's", chapter() == 2 and Items.count("q:notebook") == 0)
	# the lab and the notes, after a day
	_check("Vera takes a day: no lab job yet", _jobs._offer_for("vera").is_empty() or not _jobs._offer_for("vera").get("story", false))
	_missions_ok("Vera's day")
	_on_dawn()
	_check("not the same day's dawn", not _jobs.offers.any(func(j): return j["id"] == "s_lab"))
	Game.day += 1
	_on_dawn()
	_check("the next dawn: the lab job", _jobs.offers.any(func(j): return j["id"] == "s_lab"))
	_talk("vera", "Got any work?")
	pk = _jobs._pickups.get("s_lab")
	_check("the notes lie in the lab", pk != null and pk.global_position.distance_to(Game.places["lab_notes"]["pos"]) < 3.0)
	pk.interact(pl)
	_talk("vera", "About the job...")
	_check("chapter 3, the suit is for sale, Grisha has the dampener job", chapter() == 3 and flag("suit_for_sale") and Game.stock.has("suit:ozk") and not _jobs._offer_for("grisha").is_empty())
	# the dampener
	_talk("grisha", "Got any work?")
	_missions_ok("dampener taken")
	for a in ["thorns", "cyan", "crystal"]:
		Items.give("art:" + a, 1)
	_talk("grisha", "About the job...")                   # not enough glands yet: a reminder
	_check("still no dampener without the glands", flag("dampener_building") == false and not _jobs.active.is_empty())
	Items.give("mutant gland", 2)
	_talk("grisha", "About the job...")
	_check("the parts are taken, the dampener is being built", flag("dampener_building") and Items.count("mutant gland") == 0 and Items.count("art:thorns") == 0)
	_missions_ok("building")
	_on_dawn()                                           # next morning
	_check("Grisha has it ready", not _jobs._offer_for("grisha").is_empty())
	_talk("grisha", "Got any work?")
	_talk("grisha", "About the job...")
	_check("q:dampener in the bag, the siege is set for the next night", Items.count("q:dampener") == 1 and flag("siege_tonight"))
	_missions_ok("siege")
	_on_dusk()
	_on_dawn()
	_check("Belov is ready to send you", flag("go_ready") and not topics(main._npc("Major Belov")).is_empty())
	_check("the last mission points at Belov", _missions_ok("go", "belov"))
	print("[test] the story so far, on the PDA: ", journal().map(func(e): return e[0]))
	_talk("belov", "I'm ready to go to the plant.")
	await get_tree().create_timer(3.0).timeout
	print("[test] chapter now ", chapter(), " (4 if the expedition exists)")
	# saving
	var s := JSON.stringify(Game.save_state())
	var js := JSON.stringify(_jobs.save_state())
	var gs: Dictionary = JSON.parse_string(s)
	Game.story = {"chapter": 0}
	Game.load_state(gs)
	_jobs.load_state(JSON.parse_string(js))
	_refresh()
	_check("the story survives saving and loading (chapter %d)" % chapter(), chapter() >= 3 and flag("suit_for_sale") and flag("go_ready"))
	print("[test] so far: ", Game.story["so_far"])
	print("[test] tasks: ", Game.story.get("tasks", ""))
	# the end titles
	var t = main.features.get("Titles")
	if t:
		t.play("quiet")
		await t.finished
		_check("the end titles ran and finished", true)
	else:
		print("[test] (no titles.gd)")

func ready_world_again() -> void:
	if chapter() == 0 and not flag("radio_offered") and Game.day >= 2:
		_offer("radio")                   # (a game saved after the first night)
	_refresh()
