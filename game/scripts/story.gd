extends Node
## The story, "The call from Unit 5" (docs/campaign.md): the chapters, the radio message at 20:00,
## the story's jobs (handed to jobs.gd), the siege and Belov's way to the plant.
## Everything is kept in Game.story (saved with the game); the text is in data/story.json.
##   chapter 0 arrival, 1 radio fixed, 2 the notebook, 3 the notes (and the dampener),
##   4 the expedition, 5 the end.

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
	if chapter() == 0 and not flag("radio_offered"):
		_offer("radio")
	_refresh()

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
			_offer("lab")
		"s_lab":
			set_chapter(3)
			put("suit_for_sale")
			if int(Game.upg.get("suit", 0)) < 1:
				Game.stock["up:suit"] = 1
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
	if Game.minutes >= 20.0 * 60.0 and Game.minutes < 21.0 * 60.0 and Game.player and not Game.player.dead:
		_radio()

func _radio() -> void:
	_radio_busy = true
	put("radio_played")
	var at: Vector3 = Game.places["radio"]["pos"] if Game.places.has("radio") else Game.camp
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

# ------------------------------------------------------------------ Belov's last question
func topics(npc) -> Array:
	if npc.voice_id == "belov" and flag("go_ready") and chapter() < 4:
		return [{"id": "go_plant", "ask": "I'm ready to go to the plant.", "action": "f:Story:go"}]
	return []

func on_option(_npc, _t: Dictionary) -> String:
	if not main.has_method("start_expedition"):
		Game.notify.emit(str(_d.get("no_way", "The way isn't ready yet")))
		return str(_d.get("belov_wait", "Not yet."))
	_go.call_deferred()
	return str(_d.get("belov_go", "Go."))

## What the story says aloud, for voice/bake_vo.py: [[voice, text], ...].
func spoken() -> Array:
	var out: Array = [["newbie", "I'm ready to go to the plant."], ["vera", _d["vera_radio"]], ["belov", _d["belov_go"]], ["belov", _d["belov_wait"]]]
	for s in _d["radio"] + _d["trip"]["pda"]:
		out.append(["sasha", s])
	return out

func _go() -> void:
	await get_tree().create_timer(2.5, false).timeout
	set_chapter(4)
	main.start_expedition()

# ------------------------------------------------------------------ save
func save_state() -> Dictionary:
	return {}          # everything is in Game.story

func load_state(_d2: Dictionary) -> void:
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

## The whole story, from the first radio to Belov's last question.
func selftest() -> void:
	_jobs._fake_places()
	var pl: Node3D = Game.player
	Game.story = {"chapter": 0}
	_jobs.offers.clear()
	_jobs.active.clear()
	ready_world_again()
	_check("chapter 0, the radio job is on offer from Belov", chapter() == 0 and not _jobs._offer_for("belov").is_empty())
	_talk("belov", "Got any work?")
	Items.give("old radio", 1)
	Items.give("scrap copper", 2)
	_check("Grisha gets \"About the job...\"", _talk("grisha", "About the job...") != "")
	_check("radio fixed, chapter 1", chapter() == 1 and flag("radio_fixed"))
	# the evening message
	Game.minutes = 20.0 * 60.0 + 5.0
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
	var pk: Node = _jobs._pickups.get("s_heli")
	_check("the notebook lies at the helicopter", pk != null and pk.global_position.distance_to(Game.places["heli_note"]["pos"]) < 3.0)
	pk.interact(pl)
	_check("q:notebook in the bag", Items.count("q:notebook") == 1)
	_talk("vera", "About the job...")
	_check("chapter 2, the notebook is Vera's", chapter() == 2 and Items.count("q:notebook") == 0)
	# the lab and the notes
	_talk("vera", "Got any work?")
	pk = _jobs._pickups.get("s_lab")
	_check("the notes lie in the lab", pk != null and pk.global_position.distance_to(Game.places["lab_notes"]["pos"]) < 3.0)
	pk.interact(pl)
	_talk("vera", "About the job...")
	_check("chapter 3, the suit is for sale, Grisha has the dampener job", chapter() == 3 and flag("suit_for_sale") and Game.stock.has("up:suit") and not _jobs._offer_for("grisha").is_empty())
	# the dampener
	_talk("grisha", "Got any work?")
	for a in ["thorns", "cyan", "crystal"]:
		Items.give("art:" + a, 1)
	_talk("grisha", "About the job...")                   # not enough glands yet: a reminder
	_check("still no dampener without the glands", flag("dampener_building") == false and not _jobs.active.is_empty())
	Items.give("mutant gland", 2)
	_talk("grisha", "About the job...")
	_check("the parts are taken, the dampener is being built", flag("dampener_building") and Items.count("mutant gland") == 0 and Items.count("art:thorns") == 0)
	_on_dawn()                                           # next morning
	_check("Grisha has it ready", not _jobs._offer_for("grisha").is_empty())
	_talk("grisha", "Got any work?")
	_talk("grisha", "About the job...")
	_check("q:dampener in the bag, the siege is set for the next night", Items.count("q:dampener") == 1 and flag("siege_tonight"))
	_on_dusk()
	_on_dawn()
	_check("Belov is ready to send you", flag("go_ready") and not topics(main._npc("Major Belov")).is_empty())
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
	if chapter() == 0 and not flag("radio_offered"):
		_offer("radio")
	_refresh()
