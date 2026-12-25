extends Node3D
## Builds the scene and runs the game loop: clock, sky, nights, emissions,
## NPC remarks, dialogue and trading.

const WorldScript := preload("res://scripts/world.gd")
const PlayerScript := preload("res://scripts/player.gd")
const NpcScript := preload("res://scripts/npc.gd")
const MonsterScript := preload("res://scripts/monster.gd")
const HudScript := preload("res://scripts/hud.gd")
const Talk := preload("res://scripts/talk.gd")
const MenuScript := preload("res://scripts/menu.gd")

var world: NavigationRegion3D
var player: CharacterBody3D
var hud: CanvasLayer
var hands: Hands
var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var drone: AudioStreamPlayer
var siren: AudioStreamPlayer

var nav_ready := false
var started := false
var game_over := false
var _was_night := false
var _spawn_cd := 5.0
var _bark_cd := 0.0
var _lightning := 0.0
var _surge := 0.0
var _lightning_cd := 1.0
var _base_warn_cd := 0.0
var _was_inside := true
var _loot_on_leave := 0
var _money_on_leave := 0
var _hurt_bark_cd := 0.0
var _outside_bark_cd := 0.0

var _dialog_npc = null
var _trade_log: Array[String] = []

var menu: CanvasLayer
var weather: Weather
var waves: Waves
var radar: Radar
var mood: Mood
var lens: ShaderMaterial
var _starting := false
var _deserting := 0         # 0 no, 1 warned, 2 shot
var _shots_dir := ""
var _menu_shots := ""
var _views_file := ""
var _prewarmed := false
var _moon_shadows := true          # (the perf test switches them off)
var _featuretest := ""
var intro_on := false          # the opening cutscene has the world (intro.gd)
var _intro_args := {}

## The campaign's systems (docs/campaign.md): each is created if its script exists.
const FEATURES := ["anomalies", "jobs", "story", "defences", "stash", "radio", "titles", "sites"]
const TRIP_FEATURES := ["anomalies", "titles"]     # what runs on the way to the plant
const ExpeditionPath := "res://scripts/expedition.gd"
var expedition := false        # this is the trip to the plant (expedition.gd), not the outpost
var _trip := false
var features := {}             # node name -> node
# kept in memory, so that a wave at night doesn't have to read them from disk
var _keep := ["stzombie", "snork", "tushkano"].map(func(n): return load("res://assets/m/%s.glb" % n))
const BIG := "Something big, from the %s!"
const CONTACT := ["Contact! From the %s!", "Movement to the %s!", "More of them, %s side!", "Eyes on the %s!"]
const EMISSION_OVER := "It's over. The emission has passed. Everyone, back to work."
const EMISSION_ALARM := "Emission! Everyone inside, now! Newbie, find cover. Any building, the bunker, anything with a roof!"

func _ready() -> void:
	# paint the loading screen before the long work of building the world
	set_process(false)
	set_process_unhandled_input(false)
	menu = MenuScript.new()
	add_child(menu)
	menu.play.connect(_on_play)
	menu.resumed.connect(_resume)
	menu.to_main_menu.connect(_to_main_menu)
	menu.quit_game.connect(_quit)
	get_tree().auto_accept_quit = false
	_read_args()
	if _testing() or Game.launch != "":
		menu.show_page("loading")
		await get_tree().process_frame
		await get_tree().process_frame
		await _start()
		if not _testing():
			await _warm_up()
			_begin(Game.launch == "continue")
	else:
		_open_camp()

func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots_dir = a.substr(8)
		if a in ["--selftest", "--voicetest", "--dialogtest", "--edgetest", "--perftest"]:
			_shots_dir = a.substr(2)
		if a.begins_with("--soundtest="):
			_shots_dir = "sound:" + a.substr(12)
		if a.begins_with("--battle="):
			_shots_dir = "battle:" + a.substr(9)
		if a.begins_with("--nightsim"):
			_shots_dir = "nightsim"
		if a.begins_with("--sneakshots="):
			_shots_dir = "sneak:" + a.substr(13)
		if a.begins_with("--mapshots="):
			_shots_dir = "map:" + a.substr(11)
		if a.begins_with("--menushots="):
			_menu_shots = a.substr(12)
			menu.SAVE = "user://save_test.json"      # never touch the player's own save
		if a.begins_with("--views="):
			_views_file = a.substr(8)
		if a == "--trip":               # load the way to the plant (with a test)
			_trip = true
		if a.begins_with("--voicelines="):
			_shots_dir = "lines:" + a.substr(13)
		if a.begins_with("--intro="):          # film the opening (with engine:--fixed-fps), see intro.gd
			_shots_dir = "intro:" + a.substr(8)
		for k in ["--intro-from=", "--intro-to=", "--intro-every="]:
			if a.begins_with(k):
				_intro_args[k] = a.substr(k.length())
		if a.begins_with("--featuretest="):
			_featuretest = a.substr(14)
			_shots_dir = "featuretest"

## The night camp with the main menu. Nothing of the city is loaded yet.
func _open_camp() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.mode = "menu"
	var c: Node3D = load("res://camp.tscn").instantiate()
	add_child(c)
	menu.camp = c
	menu.show_page("main")
	menu.fade(func() -> void: pass, 0.0, 2.0)
	if _menu_shots != "":
		_run_menushots()

func _start() -> void:
	_environment()
	_lens()
	weather = Weather.new()
	weather.fixed = _testing()
	weather.lightning.connect(_strike)
	add_child(weather)
	mood = Mood.new()
	add_child(Fx.new())
	waves = Waves.new()
	waves.name = "Waves"
	waves.main = self
	waves.came.connect(_on_mutants)
	add_child(waves)
	expedition = Game.launch == "expedition" or _trip
	world = load(ExpeditionPath).new() if expedition else WorldScript.new()
	world.name = "World"
	add_child(world)
	var t0 := Time.get_ticks_msec()
	world.progress.connect(menu.progress)
	await world.build()
	print("[world] built in %d ms" % (Time.get_ticks_msec() - t0))
	world.baked.connect(_on_baked)
	world.bake_async()

	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = WorldScript.CAMP + Vector3(-1, 0.2, 7)
	player.rotation.y = 0.0
	Game.camp = WorldScript.CAMP
	if expedition:
		player.global_position = world.START + Vector3(0, 0.2, 0)
		player.rotation.y = world.START_YAW
		Game.camp = world.START
	player.died.connect(_on_player_died)
	Game.player = player

	if not expedition:
		var door: Node3D = load("res://scripts/bunker_door.gd").new()
		add_child(door)
		door.global_position = Vector3(-9.35, 0.02, 2)
		_spawn_npcs()
	_drift()
	_sound_sources()

	hands = Hands.new()
	add_child(hands)
	hands.make_map(world.ground)
	menu.hands = hands
	hud = HudScript.new()
	hud.hands = hands
	add_child(hud)
	radar = hud.radar
	hud.option_chosen.connect(_on_option)
	_load_dialogue()
	hud.dialog_closed.connect(_close_dialogue)
	hud.bag.dealt.connect(_on_dealt)
	hud.bag.closed.connect(_on_bag_closed)
	hud.trade_toggled.connect(_on_trade_toggled)
	_make_features()

	drone = _loop("low_rumble", -80.0)
	siren = AudioStreamPlayer.new()
	siren.bus = "Ambience"
	siren.stream = Sfx.stream("siren")
	siren.volume_db = -4.0
	add_child(siren)

	Game.emission_at = 12.5 * 60.0     # the first emission comes on day 1 at 12:30
	_was_night = Game.is_night()
	Game.log_event("Newbie arrived at the outpost this morning, a fresh face in the Zone.")
	_update_sky(0.0)
	if _testing():
		Sfx.mode = "game"
	Settings.graphics_to(get_viewport(), get_tree().get_first_node_in_group("world_env"))
	set_process(true)
	set_process_unhandled_input(true)
	if _testing():
		menu.show_page("")
	if _shots_dir == "edgetest":
		_run_edgetest()
	if _shots_dir == "featuretest":
		_run_featuretest()
	elif _shots_dir == "selftest":
		_run_selftest()
	elif _shots_dir == "voicetest":
		_run_voicetest()
	elif _shots_dir == "dialogtest":
		_run_dialogtest()
	elif _shots_dir == "perftest":
		_run_perftest()
	elif _shots_dir.begins_with("intro:"):
		_film_intro(_shots_dir.substr(6))
	elif _shots_dir.begins_with("lines:"):
		_list_lines(_shots_dir.substr(6))
	elif _shots_dir.begins_with("sound:"):
		_run_soundtest(_shots_dir.substr(6))
	elif _shots_dir.begins_with("battle:"):
		_run_battle(_shots_dir.substr(7))
	elif _shots_dir.begins_with("sneak:"):
		_run_sneakshots(_shots_dir.substr(6))
	elif _shots_dir == "nightsim":
		_run_nightsim()
	elif _shots_dir.begins_with("map:"):
		_run_mapshots(_shots_dir.substr(4))
	elif _views_file != "":
		_run_views()
	elif _shots_dir != "" and _shots_dir != "edgetest":
		_run_shots()

# ------------------------------------------------------------------ the trip to the plant
## Belov lets you go: the outpost is saved and the way to the plant is loaded.
func start_expedition() -> void:
	if Game.test_mode:
		print("[test] start_expedition() called")
		return
	var fates := {}                 # the titles tell what became of them, and they don't come along
	for n in Game.npcs:
		fates[n.voice_id] = "down" if n.downed and n.alive else ("alive" if n.alive else "dead")
	Game.story["fates"] = fates
	save_game()
	Game.launch = "expedition"
	Game.log_event("Newbie left the outpost for the plant at dawn.")
	await menu.fade(func() -> void: menu.show_page("loading"), 0.8, 0.0)
	for k in ["npcs", "monsters", "shelters", "bodies"]:
		Game.get(k).clear()
	Game.places = {}
	get_tree().reload_current_scene()

func _begin_trip() -> void:
	Game.launch = ""
	Sfx.mode = "game"
	player.cam.current = true
	player.frozen = false
	hud.visible = true
	started = true
	Game.minutes = 6.7 * 60.0
	Game.emission = 0
	Game.emission_at = -1.0
	_was_night = false
	menu.show_page("")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.notify.emit("The way to the plant. Follow the power line.")

## The end of the story: "quiet" (the Heart is dead) or "greed" (you took it).
func end_game(ending: String) -> void:
	Game.story["ending"] = ending
	Game.story["chapter"] = 5
	Game.log_event("The story ended: " + ending)
	player.frozen = true
	if features.has("Titles"):
		features["Titles"].play(ending)
	else:
		_to_main_menu()

# ------------------------------------------------------------------ the campaign's systems
func _make_features() -> void:
	for f in (TRIP_FEATURES if expedition else FEATURES):
		var path := "res://scripts/%s.gd" % f
		if not ResourceLoader.exists(path):
			continue
		var script = load(path)
		if script == null or not script.can_instantiate():
			push_error("feature %s doesn't load" % f)     # one broken system mustn't stop the rest
			continue
		var n: Node = script.new()
		n.name = f.capitalize().replace(" ", "")
		if "main" in n:
			n.main = self
		add_child(n)
		features[n.name] = n
	for n in features.values():
		if n.has_method("ready_world"):
			n.ready_world()
	# the systems talk to each other
	var an = features.get("Anomalies")
	var jobs = features.get("Jobs")
	if an and jobs:
		an.anomaly_triggered.connect(func(a, by): if by is Bolt: jobs.bolt_in(a))
	if features.has("Titles"):
		features["Titles"].finished.connect(func() -> void: if not Game.test_mode: _to_main_menu())

## One system's own test: `--featuretest=<Name>` (prints [test] lines, then quits).
func _run_featuretest() -> void:
	Game.test_mode = true
	started = true
	while not nav_ready:
		await get_tree().process_frame
	var f = features.get(_featuretest, get_node_or_null(_featuretest))
	if f == null:
		print("[test] no feature called ", _featuretest, "; there are ", features.keys())
	elif not f.has_method("selftest"):
		print("[test] ", _featuretest, " has no selftest()")
	else:
		await f.selftest()
	print("[test] done")
	get_tree().quit()

# ------------------------------------------------------------------ menus and saving
func _testing() -> bool:
	return _shots_dir != ""

## Let the navigation finish and the shaders compile behind the loading screen.
func _warm_up() -> void:
	menu.progress(0.94, tr("Checking your magazine"))
	var t0 := Time.get_ticks_msec()
	while not nav_ready and Time.get_ticks_msec() - t0 < 15000:
		await get_tree().process_frame
	for i in 25:
		await get_tree().process_frame
	menu.progress(1.0, tr("Opening your eyes"))
	for i in 5:
		await get_tree().process_frame

func _on_play(continued: bool) -> void:
	if _starting:
		return
	_starting = true
	Sfx.mode = "loading"
	if not continued:
		menu.forget_save()
	await menu.fade(func() -> void:
		menu.camp.queue_free()
		menu.camp = null
		menu.show_page("loading"), 0.6, 0.5)
	await get_tree().create_timer(0.55).timeout
	Game.reset()
	await _start()
	await _warm_up()
	var intro: Node = null
	if not continued and not expedition and Settings.intro:
		intro = await _intro()
	await menu.fade(func() -> void:
		if intro:
			intro.queue_free()
		_begin(continued), 0.5, 1.2)

## The opening cutscene (intro.gd), on a new game. Returns once it has handed back, on black.
func _intro(capture := "") -> Node:
	var it: Node = load("res://scripts/intro.gd").new()
	it.main = self
	it.capture = capture
	it.from_shot = _intro_args.get("--intro-from=", "")
	it.to_shot = _intro_args.get("--intro-to=", "")
	it.every = int(_intro_args.get("--intro-every=", "6"))
	add_child(it)
	menu.show_page("")
	await it.play()
	if not it._over:
		await it.finished
	return it

## Film the opening into a folder (tests): a frame every few, then quit.
func _film_intro(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	while not nav_ready:
		await get_tree().process_frame
	for i in 20:
		await get_tree().process_frame
	await _intro(dir)
	print("[intro] filmed")
	get_tree().quit()

func _begin(continued: bool) -> void:
	if expedition:
		_begin_trip()
		return
	Game.launch = ""
	Sfx.mode = "game"
	player.cam.current = true
	player.frozen = false
	hud.visible = true
	started = true
	Game.minutes = 8.0 * 60.0
	Game.emission_at = 12.5 * 60.0
	if continued:
		_load_game()
	if Game.stock.is_empty():
		Items.restock()
	_was_night = Game.is_night()
	menu.show_page("")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _pause(page := "system") -> void:
	save_game()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_page(page)

func _resume() -> void:
	menu.show_page("")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _to_main_menu() -> void:
	save_game()
	get_tree().paused = false
	Game.reset()
	get_tree().reload_current_scene()

func _quit() -> void:
	if started:
		save_game()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()

func save_game() -> void:
	if expedition:
		return          # the save stays at the outpost, at the dawn before the trip
	if _testing() and _menu_shots == "" or not started or player.dead or Game.emission != 0 or game_over:
		return      # no saving halfway through an emission or a death, nor once the outpost has fallen
	var d: Dictionary = Game.save_state()
	var p: Vector3 = player.global_position
	d["player"] = {"x": p.x, "y": p.y, "z": p.z, "yaw": player.rotation.y, "hp": player.health}
	d["bodies"] = Game.bodies.filter(func(b): return is_instance_valid(b)).map(func(b): return {"kind": b.kind, "x": b.global_position.x, "y": b.global_position.y, "z": b.global_position.z, "yaw": b.rotation.y, "pose": b.pose})
	d["crates"] = world.crates.map(func(c): return {"s": c.searched, "c": c.contents})
	d["npcs"] = Game.npcs.map(func(n): return {"alive": n.alive, "hp": n.hp, "downed": n.downed})
	var fs := {}
	for k in features:
		if features[k].has_method("save_state"):
			fs[k] = features[k].save_state()
	d["features"] = fs
	_write_save(JSON.stringify(d))

## The new save is written beside the old one and only then takes its place; the old one stays as
## a spare, so a crash or a power cut halfway can't cost you the game.
func _write_save(text: String) -> bool:
	var tmp: String = menu.SAVE + ".new"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null or not f.store_string(text):
		push_warning("could not write the save")
		Game.notify.emit("The game could not be saved")
		return false
	f.close()
	if FileAccess.file_exists(menu.SAVE):
		if JSON.parse_string(FileAccess.get_file_as_string(menu.SAVE)) is Dictionary:      # never a broken one over a good spare
			DirAccess.copy_absolute(menu.SAVE, menu.SAVE + ".bak")
		DirAccess.remove_absolute(menu.SAVE)
	return DirAccess.rename_absolute(tmp, menu.SAVE) == OK

## The save, or the spare one if it is missing or broken. Null: neither can be read.
func _read_save() -> Variant:
	for path in [menu.SAVE, menu.SAVE + ".new", menu.SAVE + ".bak"]:
		if FileAccess.file_exists(path):
			var j := JSON.new()
			if j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Dictionary:
				if path != menu.SAVE:
					push_warning("the save was broken: read " + path)
					Game.notify.emit("The last save was damaged: an earlier one was loaded")
				return j.data
	return null

func _load_game() -> void:
	var d = _read_save()
	if typeof(d) != TYPE_DICTIONARY:
		return
	Game.load_state(d)
	var p: Dictionary = d.get("player", {})
	if not p.is_empty():
		player.global_position = Vector3(p["x"], float(p["y"]) + 0.3, p["z"])
		player.rotation.y = p["yaw"]
		player.health = p["hp"]
		if p.has("mag"):             # an old save
			Game.guns = {"ak": int(p["mag"]), "pm": int(p.get("pm_mag", 8))}
	player.recheck()
	for b in d.get("bodies", []):
		var m := _spawn_monster(b["kind"], Vector3(b["x"], float(b["y"]) - 0.3, b["z"]))
		m.lie_dead(b["yaw"], b.get("pose", {}))
	var cs: Array = d.get("crates", [])
	for i in mini(cs.size(), world.crates.size()):
		world.crates[i].searched = cs[i]["s"]
		world.crates[i].contents = cs[i]["c"]
	var ns: Array = d.get("npcs", [])
	for i in mini(ns.size(), Game.npcs.size()):
		Game.npcs[i].hp = ns[i]["hp"]
		if not ns[i]["alive"]:
			Game.npcs[i].alive = false
			Game.npcs[i].visible = false
			Game.npcs[i].collision_layer = 0
		elif ns[i].get("downed", false):
			Game.npcs[i].set_downed(true)
	var fs: Dictionary = d.get("features", {})
	for k in features:
		if fs.has(k) and features[k].has_method("load_state"):
			features[k].load_state(fs[k])
	_update_sky(0.0)

## Pictures of every menu page, and a save/load check (testing).
func _run_menushots() -> void:
	DirAccess.make_dir_recursive_absolute(_menu_shots)
	await _snap(_menu_shots, "menu_main", 260)
	menu._sub("settings", "main")
	await _snap(_menu_shots, "menu_settings", 40)
	for part in ["picture", "sound"]:
		menu._part = part
		menu.show_page("settings")
		await _snap(_menu_shots, "menu_settings_" + part, 40)
	menu._part = "game"
	menu._sub("controls", "main")
	await _snap(_menu_shots, "menu_controls", 40)
	menu.show_page("main")
	await _frames_drawn(5)
	var ok: bool = await _click(menu.camp.cam, menu.camp.board, "> Play")
	print("[menu] clicking Play works: ", ok)
	if not ok:
		_on_play(false)
	await get_tree().create_timer(1.2).timeout
	await _snap(_menu_shots, "loading", 1)
	while not started:
		await get_tree().process_frame
	Game.money = 777
	player.global_position += Vector3(2, 0, 0)
	var at: Vector3 = player.global_position
	await _snap(_menu_shots, "game", 120)
	var am = features.get("Anomalies")             # an artifact just picked up: up close in the hand, then on its way to the pocket
	if am and not am.arts.is_empty():
		hands.show_art(am.arts[0].pivot.get_child(0), am.GLOW[am.arts[0].id])
		await _snap(_menu_shots, "art_up", 50)
		await _snap(_menu_shots, "art_pocket", 52)
	Game.stats = {"kills": 41, "kill_dog": 22, "kill_husk": 14, "kill_snork": 4, "kill_brute": 1, "nights": 3, "emissions": 2, "jobs": 4, "arts": 2, "shots": 412, "hits": 236, "heads": 31, "sneaked": 2, "earned": 3120, "deaths": 1}
	for pg in ["system", "me", "missions", "map", "log", "record", "settings", "controls"]:
		_pause(pg)
		await _snap(_menu_shots, "pda_" + pg, 60)
		_resume()
	_pause()
	await _frames_drawn(60)
	print("[menu] clicking the PDA works: ", await _click(hands.cam, hands.pda, "> Back to the game") and not get_tree().paused)
	_resume()
	Game.money = 1
	player.global_position = Vector3.ZERO
	_load_game()
	print("[menu] save/load ok: ", Game.money == 777 and player.global_position.distance_to(at) < 1.0)
	menu.forget_save()
	var n = _npc("Vera")
	player.global_position = n.global_position + Vector3(0.6, 0.1, 2.0)
	player.look_at(Vector3(n.global_position.x, player.global_position.y, n.global_position.z))
	await _snap(_menu_shots, "name", 60)
	open_dialogue(n)
	await _snap(_menu_shots, "talk", 150)
	hud.close_dialog()
	var kz = _npc("Kuzmich")
	open_dialogue(kz)
	await _frames_drawn(30)
	Items.restock()
	for g in ["akm", "nagant"]:
		Items.give("gun:" + g)
	for l in [["snork foot", 3], ["husk hand", 2], ["dog claw", 5], ["brute heart", 1], ["mutant eye", 1], ["mutant gland", 1], ["tushkano carcass", 2], ["vodka", 2], ["Soviet medals", 1], ["scrap copper", 3], ["anomalous crystal", 1], ["ammo:7.62x39", 45], ["ammo:7.62x38", 14]]:
		Items.give(l[0], l[1])
	hud.show_trade(true)
	await _snap(_menu_shots, "trade", 90)
	hud.bag.move("ammo:5.45x39", "his", 60)
	hud.bag.move("gun:toz", "his", 1)
	hud.bag.move("vodka", "mine", 2)
	for c in hud.bag._lists["his"].get_children():
		if c.id == "gun:obrez":
			hud.bag.point(c.id)
	await _snap(_menu_shots, "trade2", 30)
	hud.bag.close()
	Items.give("art:thorns", 1)
	Items.give("art:crystal", 1)
	Game.upg["belt"] = 1
	Items.wear_art("thorns")
	Items.wear_art("crystal")
	hud.bag.open(false)
	hud.bag.point("gun:ak")
	await _snap(_menu_shots, "bag", 30)
	hud.bag.point("art:thorns")
	await _snap(_menu_shots, "bag_belt", 10)
	hud.bag.close()
	hud.bag.open(false, true)
	await _snap(_menu_shots, "stash", 30)
	hud.bag.close()
	hud.close_dialog()
	_night_report()
	await _snap(_menu_shots, "night_report", 60)
	open_dialogue(kz)
	await _frames_drawn(60)
	await _frames_drawn(20)
	var asked: int = kz.asked.size()
	for b in hud._opts.find_children("*", "Button", true, false):
		if b.text.begins_with("2."):
			await _click_screen(b)
			break
	print("[menu] picking a reply works: ", kz.asked.size() > asked)
	get_tree().quit()

func _frames_drawn(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## Click a button on the screen through the real mouse path (testing).
func _click_screen(b: Control) -> void:
	var sp: Vector2 = b.get_global_rect().get_center()
	for k in 3:
		var e: InputEvent
		if k == 0:
			e = InputEventMouseMotion.new()
		else:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = k == 1
		e.position = sp
		e.global_position = sp
		Input.parse_input_event(e)
		await _frames_drawn(4)
	await _frames_drawn(4)

## Click a button on a held page through the real mouse path (testing).
func _click(cam: Camera3D, prop: PropUi, text: String) -> bool:
	for b in prop.root.find_children("*", "Button", true, false):
		if b.text != text and b.text != "> " + tr(text.trim_prefix("> ")):      # the label as shown, in either language
			continue
		var c: Vector2 = b.global_position + Vector2(40, b.size.y * 0.5)
		var local := Vector3((c.x / prop.px.x - 0.5) * prop.size_m.x, (0.5 - c.y / prop.px.y) * prop.size_m.y, 0)
		var sp := cam.unproject_position(prop.global_transform * local)
		if menu.camp == null:
			sp *= get_viewport().get_visible_rect().size / Vector2(hands._vp.size)
		for k in 3:
			var e: InputEvent
			if k == 0:
				e = InputEventMouseMotion.new()
			else:
				e = InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = k == 1
			e.position = sp
			e.global_position = sp
			Input.parse_input_event(e)
			await _frames_drawn(4)
		await _frames_drawn(4)
		return _starting if text == "> Play" else true
	return false

func _loop(name: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Ambience"
	p.stream = Sfx.stream(name, true)
	p.volume_db = db
	p.autoplay = true
	add_child(p)
	return p

## Pre-generate fixed lines once the voice server is up (cached on disk).
func _prewarm() -> void:
	if _prewarmed or not Voice.online:
		return
	_prewarmed = true
	Voice.prewarm("belov", EMISSION_ALARM)
	Voice.prewarm("belov", "Night's here. Positions, everyone. Newbie, watch the north gate.")
	Voice.prewarm("kuzmich", "Ah, my friend! Buying or selling?")
	Voice.prewarm("belov", "Newbie. Report.")

func _on_baked() -> void:
	nav_ready = true

# ------------------------------------------------------------------ setup
func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/day_sky.gdshader")
	sky_mat.set_shader_parameter("noise_tex", Kit.noise())
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.12
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 0.88
	env.ssao_detail = 0.72
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.ssil_enabled = true
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.9
	env.sdfgi_enabled = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.4
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 1.7
	env.sdfgi_bounce_feedback = 0.45
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.02
	env.fog_enabled = true
	env.fog_density = 0.004
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.4
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_detail_spread = 1.5
	env.volumetric_fog_anisotropy = 0.25     # more than this and haze in front of the sun goes white
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.95
	env.adjustment_contrast = 1.07
	# reflections in the puddles: _update_sky switches them on when it is wet (High and Ultra)
	env.ssr_enabled = false
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	we.add_to_group("world_env")
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0       # (160 drew 1200 more objects into the shadows for little you can see)
	sun.light_angular_distance = 0.0         # soft shadows from further off let the sun in through walls
	sun.light_specular = 0.25
	sun.shadow_blur = 1.3
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.74, 0.80, 0.92)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 80.0       # (shorter, or two splits, let the moon light far walls: the night grows lighter)
	moon.rotation_degrees = Vector3(-48, 150, 0)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)

## Grade, grain and vignette over the game picture, under the PDA and the text;
## and leaves and dust in the air around you.
func _lens() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 1
	add_child(cl)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens = ShaderMaterial.new()
	lens.shader = load("res://shaders/lens.gdshader")
	r.material = lens
	cl.add_child(r)

var _drifting := []

func _drift() -> void:
	for e in [[70, Vector2(0.11, 0.11), Color(0.34, 0.25, 0.10), 9.0, 0.9], [160, Vector2(0.013, 0.013), Color(0.8, 0.78, 0.7, 0.5), 7.0, 0.15]]:
		var p := GPUParticles3D.new()
		p.amount = e[0]
		p.lifetime = e[3]
		p.preprocess = e[3]
		p.local_coords = false
		p.visibility_aabb = AABB(Vector3(-20, -8, -20), Vector3(40, 20, 40))
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(14, 4, 14)
		m.direction = Vector3(1, -0.2, 0.5)
		m.spread = 30.0
		m.initial_velocity_min = 0.3
		m.initial_velocity_max = 1.1 * float(e[4]) + 0.2
		m.gravity = Vector3(0.05, -0.32, 0.05) * float(e[4])
		m.angle_min = -180.0
		m.angle_max = 180.0
		m.angular_velocity_min = -120.0 * float(e[4])
		m.angular_velocity_max = 160.0 * float(e[4])
		m.particle_flag_rotate_y = e[4] > 0.5
		m.turbulence_enabled = true
		m.turbulence_noise_strength = 0.7
		m.turbulence_noise_scale = 4.0
		m.scale_min = 0.5
		m.scale_max = 1.3
		m.anim_offset_max = 1.0           # which of the eight leaves
		p.process_material = m
		var q := QuadMesh.new()
		q.size = e[1]
		if float(e[4]) > 0.5:             # real leaves (ambientCG LeafSet007/008/021/030)
			var lm := ShaderMaterial.new()
			lm.shader = load("res://shaders/leaf.gdshader")
			lm.set_shader_parameter("atlas", load("res://assets/tex/flying_leaves.png"))
			q.material = lm
			p.draw_pass_1 = q
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.position = Vector3(0, 3.5, 0)
			player.add_child(p)
			_drifting.append(p)
			continue
		var mt := StandardMaterial3D.new()
		mt.albedo_color = e[2]
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.roughness = 1.0
		if float(e[4]) < 0.5:
			mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			mt.albedo_texture = Anomaly._soft_tex()      # a soft round speck, not a square
			q.size = e[1] * 2.2                          # (the soft edge eats most of the quad)
		mt.backlight_enabled = true
		mt.backlight = e[2]
		q.material = mt
		p.draw_pass_1 = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = Vector3(0, 3.5, 0)
		player.add_child(p)
		_drifting.append(p)

## Places that make a noise of their own.
func _sound_sources() -> void:
	var kiosk := Node3D.new()
	add_child(kiosk)
	kiosk.global_position = WorldScript.TRADER + Vector3(-0.6, 0.6, -1.8)
	Sfx.source(kiosk, "lp_fridge", -16.0, 1.6)
	var radio := Node3D.new()
	add_child(radio)
	radio.global_position = WorldScript.TRADER + Vector3(0.4, 1.2, 1.6)
	Sfx.source(radio, "lp_radio", -22.0, 1.4)
	for f in world.floodlights:
		Sfx.source(f, "lp_hum", -18.0, 2.0)

## Lightning: a flash now, the thunder when it gets here.
func _strike(dist: float) -> void:
	if dist < 700.0:
		_lightning = 0.18
	Sfx.thunder(dist)

func _spawn_npcs() -> void:
	var bunker: Vector3 = WorldScript.BUNKER
	var posts: Array = WorldScript.POSTS
	var specs := [
		["Major Belov", "the outpost's commander, a former army officer in his fifties. Dry, stern and practical, hates wasted ammo, secretly cares about every one of his people. Gives short orders.",
			WorldScript.CAMP + Vector3(2.6, 0, -2.8), posts[0], "belov", false, "degtyarov", "guard", "Commander"],
		["Kuzmich", "the outpost's trader, an old, greedy but funny haggler who keeps his shop in the concrete bunker under the yard and never goes up at night. Calls everyone 'my friend', always thinks in credits, buys any junk.",
			WorldScript.TRADER, Vector3.ZERO, "kuzmich", true, "sttrader", "counter", "Trader"],
		["Grisha 'Lantern'", "a young, talkative stalker, nervous at night, loves rumours and stories about the Zone, looks up to anyone brave.",
			WorldScript.CAMP + Vector3(-3.2, 0, 2.3), posts[1], "grisha", false, "csky", "warm", "Stalker"],
		["Vera", "the outpost's medic and its best shot. Sarcastic, calm, tired of men showing off, but always patches people up.",
			WorldScript.CAMP + Vector3(3.3, 0, 2.9), posts[2], "vera", false, "vera", "guard", "Medic"],
		["Tolik 'Mute'", "a huge, quiet machine-gunner who speaks in as few words as possible. Blunt and superstitious about the Zone.",
			WorldScript.CAMP + Vector3(-2.6, 0, -3.4), posts[3], "tolik", false, "stsuit", "stand", "Machine-gunner"],
	]
	var i := 0
	for s in specs:
		var n := NpcScript.new()
		# spots inside the bunker, lined up with its door (door faces the fire)
		var along: Vector3 = WorldScript.BUNKER_ALONG
		var inward: Vector3 = WorldScript.BUNKER_INWARD
		var bk := bunker + along * ((i % 3) - 1.0) * 1.2 + inward * (0.3 + (i / 3) * 1.3)
		n.setup(s[0], s[1], s[2], s[3], bk, s[6], s[4], s[5])
		n.idle = s[7]
		n.role = s[8]
		n.bunker_door = WorldScript.BUNKER_DOOR
		n.name = "NPC%d" % i
		add_child(n)
		Game.npcs.append(n)
		i += 1

# ------------------------------------------------------------------ main loop
func _process(delta: float) -> void:
	if (not started and not _testing()) or intro_on:
		_update_sky(delta)
		return
	_tick_time(delta)
	_update_sky(delta)
	_tick_emission(delta)
	_tick_spawns(delta)
	_tick_barks(delta)
	_prewarm()

	var info := {"focus": player.focus_target() if not player.frozen else null, "who": player.person_ahead() if not player.frozen else null}
	if Game.emission == 1:
		info["warn"] = tr("EMISSION!  GET INSIDE") if player.shelter <= 0 else tr("UNDER COVER.  WAIT")
	elif Game.emission == 2:
		info["warn"] = tr("EMISSION!  FIND COVER") if player.shelter <= 0 else tr("UNDER COVER")
	info["tint"] = 0.06 * Game.em_vis if Game.emission != 1 else 0.0
	_tick_edge(delta, info)
	hud.update(player, info)
	if _drifting.size() >= 2:
		var leaves: GPUParticles3D = _drifting[0]
		var dust: GPUParticles3D = _drifting[1]
		var still := 1.0 - smoothstep(0.05, 0.26, Game.wind)
		leaves.visible = Game.indoors < 0.5 and still * Game.forest < 0.7
		leaves.speed_scale = 0.35 + Game.wind * 1.65
		dust.position.y = lerpf(3.5, 1.75, Game.indoors)
		dust.speed_scale = lerpf(1.0, 0.35, Game.indoors) + 1.5 * Game.em_vis
		var drift := dust.process_material as ParticleProcessMaterial
		drift.emission_box_extents = Vector3(14, 4, 14).lerp(Vector3(3.5, 1.1, 3.5), Game.indoors)
		drift.gravity = Vector3(0.008, -0.048 - 0.8 * Game.em_vis * Game.indoors, 0.008)

	# camera shake during the storm
	if Settings.motion and Game.emission == 2:
		# a slow sway, and a soft surge when the lightning strikes
		var st := Time.get_ticks_msec() * 0.001
		_surge = move_toward(_surge, 1.0 if _lightning > 0.0 else 0.0, delta * (4.0 if _lightning > 0.0 else 1.0))
		var amp := 0.005 + 0.005 * _surge
		player.cam.h_offset = (sin(st * 4.4) * 0.6 + sin(st * 9.1 + 1.3) * 0.4) * amp
		player.cam.v_offset = (sin(st * 5.7 + 0.7) * 0.6 + sin(st * 11.3 + 2.1) * 0.4) * amp
	else:
		_surge = 0.0
		player.cam.h_offset = 0.0
		player.cam.v_offset = 0.0

func _unhandled_input(e: InputEvent) -> void:
	if hud.dialog_open() and e is InputEventKey and e.pressed and not e.echo 			and e.keycode >= KEY_1 and e.keycode <= KEY_9 and not hud.trading():
		_on_option(e.keycode - KEY_1)
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("bag") and started and not _testing() and not hud.dialog_open() and not player.dead and not player.skinning and not player.healing:
		_open_bag()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_cancel"):
		if hud.dialog_open():
			hud.close_dialog()
		elif started and not _testing():
			_pause()
			get_viewport().set_input_as_handled()
	elif e.is_action_pressed("pda") and started and not _testing() and not hud.dialog_open():
		_pause("me")
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("help") and started and not _testing() and not hud.dialog_open():
		_pause("controls")
	elif e.is_action_pressed("tts"):
		Voice.enabled = not Voice.enabled
		Game.notify.emit(tr("Voices on") if Voice.enabled else tr("Voices off (subtitles only)"))
	elif game_over and e is InputEventKey and e.pressed and e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		Game.reset()
		Game.launch = "continue" if menu.has_save() else "new"
		get_tree().reload_current_scene()

func _tick_time(delta: float) -> void:
	var ts := 1.0
	if Input.is_action_pressed("fast") and not player.frozen and started:
		ts = 30.0
	if expedition:
		ts = 0.0            # one grey morning, however long the walk takes
	Game.time_scale = ts
	Game.minutes += delta * Game.MIN_PER_SEC * ts * Game.clock_rate()
	if Game.minutes >= 1440.0:
		Game.minutes -= 1440.0
		Game.day += 1
	var night := Game.is_night()
	if night != _was_night:
		_was_night = night
		if night:
			_on_dusk()
		else:
			_on_dawn()

func _on_dusk() -> void:
	Game.kills_tonight = 0
	Game.npc_kills_tonight = 0
	Game.log_event("Night fell. Everyone took their positions at the fence.")
	Sfx.at("dog_howl_far", player.global_position + Vector3(60, 0, -80), 0.0, 30.0)
	Sfx.ui("sting_night", -10.0)
	waves.dusk()
	for b in Game.bodies.duplicate():        # what nobody cut up has rotted by now
		if is_instance_valid(b):
			b.vanish()
	Game.bodies.clear()
	Blackbox.note("dusk", Blackbox.state())
	Game.dusk.emit()
	if Game.night_kind == "":     # a special night is announced by the waves
		Talk.bark(_npc("Major Belov"), "night has just fallen, mutants will come soon; give Newbie an order where to stand", "Night's here. Positions, everyone. Newbie, watch the north gate.", true)

func _on_dawn() -> void:
	for m in Game.monsters:
		if is_instance_valid(m):
			m.fleeing = true
	Game.tally("nights")
	_night_report()
	Items.restock()
	var pct := int(100.0 * Game.base_hp / Game.base_hp_max())
	Blackbox.note("dawn", {"kills": Game.kills_tonight, "others": Game.npc_kills_tonight, "state": Blackbox.state()})
	Game.log_event("Dawn. The mutants retreated. Newbie killed %d of them tonight, the others %d. The bunker door at %d%%." % [Game.kills_tonight, Game.npc_kills_tonight, pct])
	Game.base_hp = minf(Game.base_hp_max(), Game.base_hp + Game.base_hp_max() * 0.3)
	for c in world.crates:
		c.refill()
	Game.emission_at = randf_range(9.0, 17.0) * 60.0 if randf() < 0.55 else -1.0
	Game.dawn.emit()
	save_game()
	var bel = _npc("Major Belov")
	if bel and bel.alive:
		Talk.bark(bel, "dawn came, the night's attack is over; sum up how Newbie did tonight (%d kills)" % Game.kills_tonight,
			"Dawn. We held. %d kills from you, Newbie. Not bad." % Game.kills_tonight, true)
		if Game.kills_tonight > 0:
			Game.add_money(50, "night watch pay")

## What the night came to, for a few seconds.
func _night_report() -> void:
	if not started or player.dead:
		return
	var downed := 0
	for n in Game.npcs:
		if n.alive and n.downed:
			downed += 1
	hud.report(tr("NIGHT %d IS OVER") % maxi(1, Game.day - 1), [
		[tr("Your kills"), str(Game.kills_tonight)],
		[tr("The others' kills"), str(Game.npc_kills_tonight)],
		[tr("Bunker door"), "%d %%" % int(100.0 * Game.base_hp / Game.base_hp_max())],
		[tr("Wounded stalkers"), str(downed)],
		[tr("Rank"), Rank.title()]])

# ------------------------------------------------------------------ sky
func _update_sky(delta: float) -> void:
	var m := Game.minutes
	var day_t := (m - Game.DAWN) / (Game.DUSK - Game.DAWN)
	if m < Game.DAWN:
		day_t = (m + 1440.0 - Game.DAWN) / (Game.DUSK - Game.DAWN)
	var elev := sin(clampf(day_t, -0.1, 1.1) * PI) * 56.0
	if day_t > 1.1:
		elev = -10.0
	var az := lerpf(-110.0, 110.0, clampf(day_t, 0.0, 1.0))
	sun.rotation_degrees = Vector3(-maxf(elev, 1.0), az, 0)
	var dayness := clampf((elev + 4.0) / 16.0, 0.0, 1.0)
	var golden := clampf(1.0 - absf(elev - 5.0) / 14.0, 0.0, 1.0) * dayness

	weather.tick(delta, player, dayness)
	var want_e := 0.0
	if Game.emission == 1:
		want_e = clampf(Game.emission_t / 75.0, 0.0, 1.0) * 0.7
	elif Game.emission == 2:
		want_e = 1.0
	# up with the storm; after it the sky clears slowly, the way it came
	Game.em_vis = want_e if want_e >= Game.em_vis or Game.emission == 1 else move_toward(Game.em_vis, want_e, delta / 40.0)
	var e := Game.em_vis

	var top := Color(0.012, 0.016, 0.03).lerp(Color(0.27, 0.39, 0.55), dayness).lerp(Color(0.3, 0.3, 0.45), golden * 0.6)
	var hor := Color(0.035, 0.045, 0.07).lerp(Color(0.64, 0.67, 0.70), dayness).lerp(Color(0.95, 0.6, 0.38), golden * 0.75)
	var grey := Color(0.44, 0.47, 0.50) * lerpf(0.10, 1.15, dayness)
	var dull := clampf((Game.overcast - 0.25) / 0.75, 0.0, 1.0)
	var air := Weather.air                # the outland places' own air (weather.gd)
	var bog: float = air["bog"]
	var dust: float = air["dust"]
	var damp: float = air["damp"]
	dull = maxf(dull, float(air["camp"]) * 0.5 + damp * 0.25)      # the camp lies under a grey sky, the pump house in a raw one
	hor = hor.lerp(grey, dull * 0.75)
	top = top.lerp(grey * 0.72, dull * 0.85)
	# the warning reddens the sky slowly; the storm is deep red-orange and throbs
	mood.storm_tick(delta)
	var pulse: float = mood.pulse
	var wave: float = mood.wave
	var warn := clampf(Game.emission_t / 75.0, 0.0, 1.0) if Game.emission == 1 else Game.em_vis
	top = top.lerp(Color(0.16, 0.035, 0.03), e).lerp(Color(0.28, 0.06, 0.03), warn * 0.2)
	hor = hor.lerp(Color(0.62, 0.20, 0.08), e)
	hor = hor * (1.0 + 0.3 * pulse * float(Game.emission == 2)) + Color(0.5, 0.12, 0.04) * wave * 0.5
	sky_mat.set_shader_parameter("top", top)
	sky_mat.set_shader_parameter("horizon", hor)
	sky_mat.set_shader_parameter("night", 1.0 - dayness)
	sky_mat.set_shader_parameter("storm", e)
	# sunrise and sunset: from the sun a dozen degrees below the horizon to twenty above it
	var raw_elev := sin(clampf(day_t, -0.12, 1.12) * PI) * 56.0
	var tw := smoothstep(0.0, 1.0, clampf(1.0 - absf(raw_elev - 3.0) / 16.0, 0.0, 1.0)) * (1.0 - smoothstep(1.12, 1.3, day_t))
	var dusk := day_t > 0.5
	sky_mat.set_shader_parameter("golden", tw)
	sky_mat.set_shader_parameter("glow_dir", Basis.from_euler(Vector3(deg_to_rad(-raw_elev), deg_to_rad(az), 0)) * Vector3.BACK)
	sky_mat.set_shader_parameter("glow_low", Color(0.98, 0.30, 0.09) if dusk else Color(0.98, 0.50, 0.24))
	sky_mat.set_shader_parameter("glow_high", Color(0.60, 0.30, 0.38) if dusk else Color(0.66, 0.44, 0.50))
	sky_mat.set_shader_parameter("belt", Color(0.50, 0.32, 0.40) if dusk else Color(0.58, 0.42, 0.46))
	sky_mat.set_shader_parameter("veil", clampf(maxf(maxf(dull * 1.4, Game.rain * 1.5), Game.mist * 1.2), 0.0, 1.0))
	sky_mat.set_shader_parameter("cover", lerpf(0.52, 0.95, maxf(e, dull)) + sin(Game.day * 1.7 + m * 0.004) * 0.16)
	var sky_energy := lerpf(0.4, 1.1, dayness) * (1.0 - e * 0.25) * (1.0 - dull * 0.05) * (1.0 + 0.3 * pulse) * (1.0 + wave * 0.8)
	if _lightning > 0.0:
		sky_energy += 2.5 * _lightning / 0.18
	sky_mat.set_shader_parameter("energy", sky_energy)
	sky_mat.set_shader_parameter("glow_gain", clampf(0.75 / maxf(sky_energy, 0.3), 1.0, 2.2))
	var night_k := 1.0 - dayness
	# at night a mist is a grey haze the moon lights up
	env.fog_light_color = (hor.darkened(0.1) * (1.0 + 0.2 * pulse)).lerp(Color(0.16, 0.175, 0.195), night_k * Game.mist * (1.0 - e) * 0.9)
	# at sunrise and sunset the haze takes the glow's colour and lets the sky's colours through
	env.fog_light_color = env.fog_light_color.lerp((Color(0.58, 0.42, 0.34) if dusk else Color(0.56, 0.46, 0.42)) * lerpf(0.5, 1.0, dayness), tw * 0.22 * smoothstep(-6.0, 4.0, raw_elev) * (1.0 - e))
	env.fog_sky_affect = lerpf(0.35, 0.12, tw * (1.0 - e))
	env.fog_density = lerpf(0.007, 0.0016, dayness) + night_k * Game.mist * 0.006 + e * 0.0025 + Game.mist * 0.010 + Game.rain * 0.0035 + Game.forest * 0.0008
	# the outland places: mist off the bog in the cool hours, dust round the wreck, a raw haze at the pump house
	var cool := clampf(0.15 + golden * 1.3 + night_k * 0.85, 0.0, 1.0)
	var lit := lerpf(0.14, 0.95, dayness)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.66, 0.58, 0.45) * lit, dust * 0.55 * (1.0 - e)).lerp(Color(0.44, 0.5, 0.54) * lit, damp * 0.45 * (1.0 - e)).lerp(Color(0.52, 0.57, 0.54) * lit, bog * cool * 0.4 * (1.0 - e))
	env.fog_density += bog * (0.0015 + cool * 0.005) + dust * 0.004 * (1.0 - Game.rain * 0.7) + damp * (0.0015 + cool * 0.002) + float(air["camp"]) * 0.0012
	# mist lies low in the morning and the evening
	env.fog_height = 1.5 + bog * 0.5
	env.fog_height_density = 0.05 * clampf(golden * 1.4 + (1.0 - dayness) * 0.6, 0.0, 1.0) + (bog * 0.12 + damp * 0.05) * cool
	env.volumetric_fog_density = lerpf(0.013, 0.0020, dayness) + golden * 0.006 + e * 0.006 + Game.mist * 0.02 + Game.rain * 0.001
	env.volumetric_fog_density += bog * cool * 0.006 + dust * 0.006 * (0.4 + 0.6 * dayness) + damp * 0.004
	env.volumetric_fog_density *= 1.0 - Game.indoors * 0.6
	env.volumetric_fog_albedo = Color(1, 1, 1).lerp(Color(0.95, 0.85, 0.68), dust * 0.7).lerp(Color(0.9, 0.55, 0.5), e)
	weather.veils(dayness, golden)
	env.volumetric_fog_emission = Color(1.0, 0.32, 0.12) * (wave * 0.25 + pulse * 0.02) + Color(0.5, 0.55, 0.62) * (night_k * Game.mist * 0.035 * (1.0 - e))
	env.ambient_light_energy = lerpf(1.6, 1.0, dayness) * (1.0 + 0.12 * pulse + wave * 1.2) * (1.0 - Game.indoors * 0.7)
	env.ssr_enabled = Settings.graphics >= 2 and Game.wet > 0.2
	# outdoors by day the shade needs light from the sky
	env.sdfgi_energy = lerpf(1.7, 1.95, dayness * (1.0 - Game.indoors))

	sun.light_energy = clampf(elev / 10.0, 0.0, 1.0) * 2.4 * (1.0 - e * 0.55) * (1.0 - dull * 0.82)
	sun.light_color = Color(1.0, 0.95, 0.88).lerp(Color(1.0, 0.62, 0.38), golden).lerp(Color(1.0, 0.6, 0.5), e)
	sun.light_volumetric_fog_energy = lerpf(0.45, 0.30, Game.mist)
	sun.visible = sun.light_energy > 0.01
	moon.light_energy = (1.0 - dayness) * 0.5 * (1.0 - dull * 0.85)
	moon.light_volumetric_fog_energy = (1.0 - dull * 0.85) * (1.0 + Game.mist * 2.5)
	moon.visible = moon.light_energy > 0.005
	# at dusk and dawn both are up: only the brighter one casts shadows (two shadow passes cost 6000 draws)
	moon.shadow_enabled = moon.light_energy > sun.light_energy and _moon_shadows
	sun.shadow_enabled = not moon.shadow_enabled

	# lightning during the storm
	if Game.emission == 2 and not Game.test_mode:
		_lightning_cd -= delta
		if _lightning_cd <= 0.0:
			_lightning_cd = randf_range(0.8, 3.0)
			_lightning = 0.18
			Sfx.thunder(randf_range(40.0, 600.0))
			if randf() < 0.3:
				Sfx.at(["em_groan", "impact_deep", "whisper", "em_boom"][randi() % 4], player.global_position + Vector3(randf_range(-60, 60), 10, randf_range(-60, 60)), -6.0, 30.0, 0.15)
	_lightning = maxf(0.0, _lightning - delta)
	if _lightning > 0.0:
		sun.visible = true
		var storm := Game.emission == 2
		sun.light_energy += (8.0 if storm else 5.0) * _lightning / 0.18
		sun.light_color = Color(1.0, 0.6, 0.52) if storm else Color(1.0, 0.5, 0.45)
		if storm:
			# low and behind: things stand out black against the sky
			sun.rotation_degrees = Vector3(-14.0, az + 180.0, 0.0)

	mood.apply(delta, env, lens, player, dayness, golden)
	# down the sights: gun.ads already eases in and out; through a scope it has its own ring
	var aim_k: float = smoothstep(0.0, 1.0, player.gun.ads) if player and player.gun and not player.dead and not player._scoped else 0.0
	lens.set_shader_parameter("aim", aim_k)
	var lights_on := dayness < 0.35
	for f in world.floodlights:
		f.visible = lights_on
		for a in f.get_children():
			if a is AudioStreamPlayer3D:
				a.stream_paused = not lights_on

# ------------------------------------------------------------------ emission
func _tick_emission(delta: float) -> void:
	var dm := delta * Game.MIN_PER_SEC * Game.time_scale
	if Game.emission == 0:
		if Game.emission_at >= 0.0 and Game.minutes >= Game.emission_at and Game.minutes < Game.emission_at + 20.0 and not Game.is_night():
			Game.emission = 1
			Game.emission_t = 0.0
			Game.emission_at = -1.0
			siren.play()
			Game.log_event("The sirens went off: an emission is coming. Everyone ran for the bunker and the buildings.")
			Game.emission_started.emit()
			var bel = _npc("Major Belov")
			if bel and bel.alive:
				bel.speak(EMISSION_ALARM, true, true)
			_bark_cd = 4.0
		drone.volume_db = lerpf(drone.volume_db, -80.0, delta)
		return
	Game.emission_t += dm
	if Game.emission == 1:
		drone.volume_db = lerpf(drone.volume_db, -14.0, delta * 0.5)
		if Game.emission_t > 25.0 and not siren.playing and Game.emission_t < 60.0:
			siren.stream = Sfx.stream("siren")
			siren.play()
		if Game.emission_t >= 75.0:
			Game.emission = 2
			Game.emission_t = 0.0
			Sfx.ui("em_hit", 0.0)
			Sfx.ui("em_braam", -4.0)
			Sfx.at("monster_big", player.global_position + Vector3(0, 20, 0), 2.0, 30.0, 0.0, 0.5)
			Game.log_event("The emission hit the city. %s" % ("Newbie made it under cover." if player.shelter > 0 else "Newbie was caught outside!"))
	elif Game.emission == 2:
		drone.volume_db = lerpf(drone.volume_db, -2.0, delta)
		if Game.emission_t >= 60.0:
			Game.emission = 0
			Game.emission_t = 0.0
			Sfx.ui("em_end", -5.0)
			Game.tally("emissions")
			Game.log_event("The emission passed. The sky cleared.")
			Game.emission_ended.emit()
			var bel2 = _npc("Major Belov")
			if bel2 and bel2.alive:
				bel2.speak(EMISSION_OVER, true, true)
			var n = _nearest_npc(player.global_position, 1000.0)
			if n:
				Talk.bark(n, "the emission has just ended and everyone survived it; say something relieved", "That's it, it's over. Everyone alive? Good.", n.global_position.distance_to(player.global_position) > 25.0)

# ------------------------------------------------------------------ the night
func _tick_spawns(delta: float) -> void:
	if nav_ready and not _testing() and not expedition:
		waves.tick(delta)

var _contact := 0.0              # when Belov last called out

## Some more of them. Nobody counts; now and then somebody sees where from.
func _on_mutants(kinds: Array, where: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if kinds.size() < 2 and not "brute" in kinds or now - _contact < 40.0 / Game.time_scale:
		return
	_contact = now
	Game.log_event("Mutants came at the outpost from the %s." % where)
	var bel = _npc("Major Belov")
	if bel and bel.alive:
		if "brute" in kinds:
			bel.speak(BIG % where, true, true)
		else:
			bel.speak(CONTACT.pick_random() % where, true, true)

func _spawn_monster(k: String, pos: Vector3) -> Node3D:
	var m := MonsterScript.new()
	m.setup(k)
	add_child(m)
	m.global_position = pos + Vector3(0, 0.3, 0)
	Game.monsters.append(m)
	return m

func on_player_kill(m: Node3D) -> void:
	Game.log_event("Newbie killed %s %d metres from the outpost." % [m.label, int(m.global_position.length())])
	if _bark_cd > 0.0:
		return
	var n = _nearest_npc(player.global_position, 45.0)
	if n and (Game.total_kills == 1 or randf() < 0.35):
		_bark_cd = 10.0
		Talk.bark(n, "Newbie just shot %s nearby (that's %d tonight)" % [m.label, Game.kills_tonight],
			["Nice shot!", "Got it! Keep going!", "One less of them.", "Good kill, Newbie."][randi() % 4])

func damage_base(d: float, who: String) -> void:
	if expedition or game_over or Game.base_hp <= 0.0:
		return
	Game.base_hp -= d
	Blackbox.count("base_damage", d)
	Sfx.fight(8.0)
	_base_warn_cd -= 1.0
	if _base_warn_cd <= 0.0:
		_base_warn_cd = 12.0
		Game.notify.emit(tr("They're at the bunker door! (door %d%%)") % int(100.0 * Game.base_hp / Game.base_hp_max()))
		var n = _nearest_npc(WorldScript.BUNKER_DOOR, 40.0)
		if n and _bark_cd <= 0.0:
			_bark_cd = 8.0
			Talk.bark(n, "%s is tearing at the bunker door with Kuzmich inside; call for help" % who, "They're at the bunker door! Help!")
	if Game.base_hp <= 0.0:
		Game.base_hp = 0.0
		Blackbox.note("door_down", {"by": who})
		Game.notify.emit("The bunker door is down! Keep them off Kuzmich!")
		Sfx.at("door_metal", WorldScript.BUNKER_DOOR + Vector3(0, 1.2, 0), 6.0, 30.0)

## Kuzmich is dead (npc.gd): with the trader gone the outpost is lost.
func kuzmich_killed(who: String) -> void:
	if game_over:
		return
	game_over = true
	_outpost_fallen(who)

## The game is lost. Say so plainly, and offer the last dawn back.
func _outpost_fallen(who: String) -> void:
	Blackbox.note("fallen", {"by": who, "state": Blackbox.state()})
	player.frozen = true
	hud.bag.close()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var under: Node = hud.center.get_parent()
	under.add_child(shade)
	under.move_child(shade, hud.center.get_index())
	create_tween().tween_property(shade, "color:a", 0.82, 2.5)
	var again := tr("Enter: go back to the last dawn") if menu.has_save() else tr("Enter: start a new game")
	hud.big(tr("THE OUTPOST HAS FALLEN\n\n%s broke into the bunker and killed Kuzmich.\nWithout him the outpost can't be held: the game is lost.\nKeep the mutants busy outside, and mend the bunker door by day.\n\n%s") % [(tr(who).left(1).to_upper() + tr(who).substr(1)) if who != "" else tr("The mutants"), again])
	Sfx.fight(10.0)

## A bullet strikes something: what you see and hear there.
func bullet_hit(hit: Dictionary, dir: Vector3) -> void:
	var at: Vector3 = hit.position
	if hit.collider.is_in_group("monster"):
		return                      # it bleeds by itself
	if hit.collider.is_in_group("npc"):
		Fx.now.blood(at, dir)
		return
	var what := "concrete"
	var above: float = at.y - world.ground.at(at.x, at.z)
	if at.y > -1.0 and above < 0.12 and hit.normal.y > 0.5 and world.ground.kind(at.x, at.z) in ["soil", "dirt"]:
		what = "soil"
	elif hit.collider in world.crates:
		what = "wood"
	elif hit.collider == world._body and above > 0.15:      # cars, barrels, fences, trees
		what = "metal" if randf() < 0.65 else "wood"
	Fx.now.impact(what, at, hit.normal)
	Sfx.at({"soil": "imp_dirt", "wood": "imp_wood", "metal": "imp_metal"}.get(what, "imp_hard"), at, -2.0, 7.0, 0.12)
	if what != "soil" and randf() < 0.18:
		Sfx.at("ricochet", at, -5.0, 9.0, 0.1)

# ------------------------------------------------------------------ remarks
func _npc(n: String):
	for x in Game.npcs:
		if x.npc_name == n:
			return x
	return null

func _nearest_npc(p: Vector3, r: float, include_trader := false):
	var best = null
	var bd := r
	for x in Game.npcs:
		if not x.alive or (x.is_trader and not include_trader) or x.talking:
			continue
		var d: float = x.global_position.distance_to(p)
		if d < bd:
			best = x
			bd = d
	return best

var _left_at := 0                # when the player last went out of the yard (ms)

func _tick_barks(delta: float) -> void:
	_bark_cd = maxf(0.0, _bark_cd - delta)
	_hurt_bark_cd = maxf(0.0, _hurt_bark_cd - delta)
	_outside_bark_cd = maxf(0.0, _outside_bark_cd - delta)
	if not started or player.frozen:
		return
	var pp := player.global_position
	var inside: bool = WorldScript.YARD.has_point(Vector2(pp.x, pp.z))

	# coming back from a looting trip
	if inside and not _was_inside:
		var gained := Game.loot_value() - _loot_on_leave
		var cash := Game.money - _money_on_leave
		var away := (Time.get_ticks_msec() - _left_at) / 1000.0       # a step out of the gate is no trip
		if (gained > 0 or cash > 0) and _bark_cd <= 0.0 and away > 180.0:
			var n = _nearest_npc(pp, 30.0, true)
			if n:
				_bark_cd = 12.0
				Talk.bark(n, "Newbie just walked back into the outpost from a trip into the city, carrying %s (loot worth about %d credits)" % [Game.loot_text(), Game.loot_value()],
					"Back in one piece? Show Kuzmich what you dragged in.")
	elif not inside and _was_inside:
		_loot_on_leave = Game.loot_value()
		_money_on_leave = Game.money
		_left_at = Time.get_ticks_msec()
		Game.log_event("Newbie left the outpost and headed into the city.")
	_was_inside = inside

	# badly hurt
	if player.health < 35.0 and _hurt_bark_cd <= 0.0 and not player.dead:
		var n = _nearest_npc(pp, 25.0)
		if n:
			_hurt_bark_cd = 40.0
			Talk.bark(n, "Newbie is badly hurt (health %d/100) and has %d medkits" % [int(player.health), Game.medkits],
				"You're bleeding all over, Newbie. Use a medkit!")

	# still outside while the emission is coming
	if Game.emission == 1 and player.shelter <= 0 and _outside_bark_cd <= 0.0 and Game.emission_t > 20.0:
		var n = _nearest_npc(pp, 60.0)
		_outside_bark_cd = 25.0
		if n:
			Talk.bark(n, "the emission is about to hit and Newbie is still outside in the open", "Are you deaf? Get inside!", pp.distance_to(n.global_position) > 20.0)

# ------------------------------------------------------------------ dialogue
# The stalker's opening remark is improvised (it reacts to what you've been up
# to); your options and their answers are scripted and pre-recorded
# (data/dialogue.json, recorded with VoxCPM2).
var _dialogue: Dictionary = {}
var _greet_token := 0

func _load_dialogue() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue.json"))
	_dialogue = d if d is Dictionary else {}

func _topics(npc) -> Array:
	var out: Array = _dialogue.get("npcs", {}).get(npc.voice_id, []).duplicate()
	var bye = out.pop_back() if not out.is_empty() and out[-1].get("action", "") == "bye" else null
	for f in features.values():
		if f.has_method("topics"):
			out.append_array(f.topics(npc))
	if bye != null:
		out.append(bye)
	return out

func open_dialogue(npc) -> void:
	if _dialog_npc or not npc.alive:
		return
	_dialog_npc = npc
	_trade_log.clear()
	npc.talking = true
	player.frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.open_dialog(npc.npc_name)
	_show_options()
	_greet_token += 1
	var msgs: Array = [{"role": "user", "content": "(Newbie walks up to talk to you. Greet them with one short line that reacts to what they've done recently.)"}]
	var fb: String = _dialogue.get("greet", {}).get(npc.voice_id, "What?")
	Brain.ask(Talk.system_for(npc), msgs, _npc_greet.bind(npc, _greet_token), fb, true)

func _show_options() -> void:
	var items: Array = []
	for t in _topics(_dialog_npc):
		items.append({"text": tr(str(t["ask"])), "dim": _dialog_npc.asked.has(t["id"]) and t.get("action", "") == ""})
	hud.set_options(items)

func _npc_greet(t: String, npc, token: int) -> void:
	if token == _greet_token:     # not if the player already picked an option
		_npc_reply(t, npc)

## Voice an (improvised) line in the dialogue panel.
func _npc_reply(t: String, npc) -> void:
	if _dialog_npc != npc:
		return
	var reveal := func() -> void:
		if _dialog_npc == npc:
			hud.add_line(npc.npc_name, tr(Voice.strip_tags(t)))
	Voice.say(npc, npc.voice_id, t, false, reveal, true)

func _on_option(i: int) -> void:
	var npc = _dialog_npc
	var topics := _topics(npc) if npc else []
	if npc == null or i < 0 or i >= topics.size():
		return
	var t: Dictionary = topics[i]
	_greet_token += 1
	Voice.stop(npc)
	Voice.stop(player)
	var action: String = t.get("action", "")
	var reply = t.get("say", "")
	if action.begins_with("f:"):      # one of the campaign's systems answers
		var f = features.get(action.get_slice(":", 1))
		reply = f.on_option(npc, t) if f else "..."
		action = ""
	elif reply is Array:
		reply = reply[randi() % reply.size()]
	elif reply is Dictionary:      # Vera's heal
		var hurt: bool = player.health < 99.0 or Game.rad > 5.0
		reply = reply["hurt"] if hurt else reply["fine"]
		if hurt and action == "heal":
			player.health = 100.0
			Game.rad = 0.0
			Game.notify.emit("Vera patched you up")
			Game.log_event("Vera patched Newbie up.")
	if not npc.asked.has(t["id"]) and action == "" and not str(t.get("action", "")).begins_with("f:"):
		Game.log_event("Newbie asked %s: \"%s\"" % [npc.npc_name, t["ask"]])
	npc.asked[t["id"]] = true
	var ask: String = t["ask"]
	if action == "bye":
		hud.close_dialog()
		Voice.say(player, "newbie", ask, false, func() -> void: Game.say.emit("You", ask, false), true,
			func() -> void: npc.speak(str(reply), false, true))
		return
	hud.add_line(tr("You"), tr(ask), true)
	_show_options()
	Voice.say(player, "newbie", ask, false, func() -> void: pass, true, _answer.bind(npc, str(reply), action))

func _answer(npc, reply: String, action: String) -> void:
	if _dialog_npc != npc:
		return
	var reveal := func() -> void:
		if _dialog_npc == npc:
			hud.add_line(npc.npc_name, tr(reply))
			if action == "trade":
				hud.show_trade(true)
	Voice.say(npc, npc.voice_id, reply, false, reveal, true)

func _close_dialogue() -> void:
	var npc = _dialog_npc
	if npc:
		npc.talking = false
		npc.talking_cd = 8.0
	_greet_token += 1
	_dialog_npc = null
	player.frozen = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ------------------------------------------------------------------ trading
func _on_trade_toggled(open: bool) -> void:
	if open:
		return
	if _dialog_npc:
		_show_options()
	if not _trade_log.is_empty() and _dialog_npc:
		var npc = _dialog_npc
		var deal := ", ".join(_trade_log)
		_trade_log.clear()
		Game.log_event("Newbie traded with Kuzmich: %s." % deal)
		var msgs: Array = []
		msgs.append({"role": "user", "content": "(Newbie just finished trading with you: %s. Comment on the deal in one line.)" % deal})
		Brain.ask(Talk.system_for(npc), msgs, _npc_reply.bind(npc), "Pleasure doing business, my friend.", true)

func _on_dealt(what: String) -> void:
	_trade_log.append(what)

func _open_bag() -> void:
	player.frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.bag.open(false)

func _on_bag_closed() -> void:
	if _dialog_npc == null:
		player.frozen = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ------------------------------------------------------------------ death
func _on_player_died() -> void:
	hud.bag.close()
	hud.big("You blacked out…")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await get_tree().create_timer(4.0, false).timeout
	if expedition:
		player.respawn(world.checkpoint(player.global_position) + Vector3(0, 0.3, 0))
		hud.big("")
		Game.notify.emit("You came to, further back along the way.")
		return
	var lost := Game.money / 10
	Game.money -= lost
	player.respawn(WorldScript.BUNKER + Vector3(0, 0.3, 0))
	player.rotation.y = PI * 0.5      # facing the shop
	hud.big("")
	Game.notify.emit(tr("The others dragged you to the bunker. Kuzmich took %s for the bandages.") % Credit.text(lost))
	var v = _npc("Vera")
	if v and v.alive:
		Talk.bark(v, "Newbie just woke up in the bunker after being knocked out; you patched them up", "Welcome back. Try not to do that again.")

# ------------------------------------------------------------------ the edge of the world
## Walk too far into the forest and a shot rings out: deserters are not welcome.
const EDGE_WARN := 146.0
const EDGE := 159.0

func _tick_edge(_delta: float, info: Dictionary) -> void:
	if not started or player.dead or expedition or _testing() and _shots_dir != "edgetest":
		return
	var p := player.global_position
	var out := maxf(absf(p.x), absf(p.z))
	if _deserting == 2:
		return
	if out < EDGE_WARN:
		_deserting = 0
		return
	if not info.has("pda"):
		info["warn"] = tr("TURN BACK")
	if _deserting == 0:
		_deserting = 1
		Game.notify.emit("This is as far as the outpost's people go. Deserters get shot.")
	if out >= EDGE:
		_deserter()

func _deserter() -> void:
	_deserting = 2
	player.dead = true                 # no more walking, shooting or saving
	player.velocity = Vector3.ZERO
	player.health = 6.0
	var back := (Game.camp - player.global_position)
	back.y = 0.0
	back = back.normalized()
	# the crack from somewhere behind, between you and the outpost
	Sfx.at("npc_shot", player.global_position + back * 20.0 + Vector3(0, 3, 0), 3.0, 60.0, 0.0, 0.8)
	Sfx.ui("shot_far", -6.0)
	await get_tree().create_timer(0.14, false).timeout
	await player.fall(back)
	# then the voice
	var s := Voice.recorded("belov", "Traitor!")
	if s != "":
		var v3 := AudioStreamPlayer3D.new()
		v3.stream = Game.ogg(s)
		v3.unit_size = 12.0
		v3.volume_db = 5.0
		v3.bus = "World"
		v3.finished.connect(v3.queue_free)
		add_child(v3)
		v3.global_position = player.global_position + back * 16.0 + Vector3(0, 1.6, 0)
		v3.play()
	Game.say.emit("Someone behind you", "Traitor!", false)
	await get_tree().create_timer(2.6, false).timeout
	await menu.fade(func() -> void: await get_tree().create_timer(1.4).timeout, 1.6, 0.0)
	Game.log_event("Newbie tried to desert through the forest and was shot by their own people, who carried them back.")
	await menu.fade(func() -> void: player.respawn(WorldScript.BUNKER + Vector3(0, 0.3, 0)), 0.0, 2.5)
	player.health = 35.0
	_deserting = 0
	Game.notify.emit("You wake up in the bunker. Nobody will say who pulled the trigger.")

## Walk off the map and watch what happens (testing).
func _run_edgetest() -> void:
	Game.test_mode = true
	started = true
	while not nav_ready:
		await get_tree().process_frame
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(dir)
	Game.emission_at = -1.0
	Game.minutes = 16.0 * 60
	var g: Ground = world.ground
	player.global_position = g.on(Vector3(-143, 0, 40), 0.3)
	player.rotation.y = PI / 2
	for i in 20:
		await get_tree().physics_frame
	player.global_position = g.on(Vector3(-150, 0, 40), 0.3)
	await _snap(dir, "edge_0", 30)
	print("[edge] warned: ", _deserting == 1)
	player.global_position = g.on(Vector3(-160, 0, 40), 0.3)
	for i in 14:
		await get_tree().create_timer(0.45).timeout
		await _snap(dir, "edge_%d" % (i + 1), 1)
	await get_tree().create_timer(5.0).timeout
	print("[edge] back in the bunker alive: ", not player.dead and player.global_position.distance_to(WorldScript.BUNKER) < 4.0 and _deserting == 0)
	get_tree().quit()

# ------------------------------------------------------------------ map + scene screenshots (testing)
func _label3d(text: String, at: Vector3, size: int, col := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.05
	l.outline_size = size / 5
	l.modulate = col
	l.no_depth_test = true
	l.rotation_degrees.x = -90
	l.position = at
	add_child(l)
	return l

func _snap(dir: String, name: String, frames := 60) -> void:
	for f in frames:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(dir.path_join(name + ".jpg"), 0.9)
	print("[map] saved ", name)

func _place_player(at: Vector3, look: Vector3) -> void:
	player.global_position = at - Vector3(0, 1.65, 0)
	player.velocity = Vector3.ZERO
	var d := (look - at).normalized()
	player.rotation.y = atan2(-d.x, -d.z)
	player.cam.rotation.x = asin(clampf(d.y, -1, 1))

func _run_mapshots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Game.test_mode = true
	started = true
	while not nav_ready:
		await get_tree().process_frame
	Game.emission_at = -1.0
	Game.minutes = 12.0 * 60
	_was_night = false

	# --- top view: orthographic camera straight down, fog off, labels on
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 370.0
	cam.far = 4000.0
	add_child(cam)
	cam.global_position = Vector3(0, 400, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.current = true
	hud.visible = false
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	var labels: Array = []
	for sh in Game.shelters:
		var n: Node3D = sh["node"]
		labels.append(_label3d(str(sh["label"]), n.global_position + Vector3(0, 80, 0), 90, Color(1, 0.92, 0.6)))
	labels.append(_label3d("OUTPOST", WorldScript.CAMP + Vector3(0, 80, 0), 150, Color(0.6, 1, 0.6)))
	labels.append(_label3d("power line", Vector3(-120, 80, 160), 80, Color(0.7, 0.85, 1)))
	labels.append(_label3d("heating main", Vector3(150, 80, 22), 70, Color(0.7, 0.85, 1)))
	labels.append(_label3d("HIGHWAY", Vector3(WorldScript.ROAD_X + 14, 80, -150), 110, Color(0.7, 0.85, 1)))
	labels.append(_label3d("track west", Vector3(-160, 80, -60), 90, Color(0.7, 0.85, 1)))
	labels.append(_label3d("N", Vector3(0, 80, -178), 180, Color(0.7, 0.85, 1)))
	labels.append(_label3d("world edge (inside the forest)", Vector3(0, 80, 166), 90, Color(1, 0.5, 0.45)))
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1, 0.2, 0.15, 0.25)
	var marks: Array = []
	var hw: float = WorldScript.HALF
	for sgn in [-1, 1]:
		for horiz in [true, false]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(hw * 2, 0.1, 3) if horiz else Vector3(3, 0.1, hw * 2)
			mi.mesh = bm
			mi.material_override = rm
			mi.position = Vector3(0, 30, sgn * hw) if horiz else Vector3(sgn * hw, 30, 0)
			add_child(mi)
			marks.append(mi)
	await _snap(dir, "map_top_labelled", 90)
	for l in labels:
		l.visible = false
	for mk in marks:
		mk.visible = false
	await _snap(dir, "map_top_clean", 20)

	# --- aerial perspective views
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 60.0
	env.fog_enabled = true
	env.volumetric_fog_enabled = true
	cam.global_position = Vector3(190, 110, 190)
	cam.look_at(Vector3(0, 0, 0))
	await _snap(dir, "aerial_southeast", 60)
	cam.global_position = Vector3(-30, 80, 150)
	cam.look_at(Vector3(0, 0, -10))
	await _snap(dir, "aerial_south", 60)
	cam.global_position = Vector3(20, 72, 75)
	cam.look_at(WorldScript.CAMP)
	await _snap(dir, "aerial_camp_southeast", 60)
	cam.global_position = Vector3(-10, 45, -45)
	cam.look_at(WorldScript.CAMP + Vector3(0, 0, 4))
	await _snap(dir, "aerial_low_over_outpost", 60)
	Game.minutes = 19.6 * 60
	cam.global_position = Vector3(-230, 150, -250)
	cam.look_at(Vector3(200, 0, 200))
	await _snap(dir, "aerial_toward_npp", 90)
	cam.global_position = Vector3(60, 140, 330)
	cam.look_at(Vector3(-40, 0, -300))
	await _snap(dir, "aerial_toward_pripyat", 90)
	cam.global_position = Vector3(-190, 90, -170)
	cam.look_at(Vector3(10, 0, 10))
	await _snap(dir, "aerial_evening_northwest", 90)
	cam.current = false
	player.cam.current = true
	hud.visible = true

	# --- on the ground
	var rx: float = WorldScript.ROAD_X
	var views := [
		["camp_from_playground", 10.0, Vector3(-16, 1.65, 30), WorldScript.CAMP + Vector3(0, 1, 0)],
		["camp_fire_and_tents", 16.5, Vector3(21, 1.65, 22), WorldScript.CAMP + Vector3(-2, 0.5, -4)],
		["camp_kiosk_trader", 11.0, Vector3(9, 1.65, -3), Vector3(10, 1.4, -11)],
		["camp_north_gate_outside", 12.0, Vector3(2, 1.65, -34), Vector3(0, 2, -10)],
		["camp_east_gate_outside", 13.0, Vector3(62, 1.65, 4), Vector3(38, 2, 0)],
		["camp_barricade_inside", 14.0, Vector3(-20, 1.65, 34), Vector3(-31, 1.5, 44)],
		["camp_heating_substation", 15.0, Vector3(2, 1.65, -2), WorldScript.BUNKER + Vector3(0, 2, 0)],
		["main_street", 11.0, Vector3(70, 1.65, -40), Vector3(-60, 10, -40)],
		["between_blocks", 12.0, Vector3(-30, 1.65, -56), Vector3(40, 20, -82)],
		["tower_from_yard", 13.0, Vector3(30, 1.65, -50), Vector3(62, 36, -78)],
		["highway_trucks", 14.0, Vector3(rx - 3, 1.65, -95), Vector3(rx, 3, -170)],
		["highway_south", 15.0, Vector3(rx + 2, 1.65, 20), Vector3(rx - 2, 3, 150)],
		["boiler_chimney", 16.0, Vector3(66, 1.65, 12), Vector3(102, 34, 44)],
		["school", 9.5, Vector3(-62, 1.65, 52), Vector3(-88, 5, 42)],
		["south_yard", 15.5, Vector3(0, 1.65, 74), Vector3(52, 25, 90)],
		["ferris_clearing", 17.0, Vector3(-108, 1.65, -78), Vector3(-128, 12, -98)],
		["track_west_forest", 12.5, Vector3(-110, 1.65, -41), Vector3(-170, 3, -50)],
		["from_the_forest", 11.5, Vector3(-135, 1.65, 12), Vector3(0, 14, 0)],
		["npp_from_clearing", 11.0, Vector3(150, 1.65, 160), Vector3(560, 55, 450)],
		["npp_evening", 19.7, Vector3(118, 1.65, 128), Vector3(560, 55, 450)],
		["pripyat_from_garages", 10.5, Vector3(-25, 1.65, -118), Vector3(-25, 22, -480)],
		["power_line_corridor", 13.5, Vector3(-30, 1.65, 146), Vector3(-320, 24, 150)],
		["pipes_over_lane", 14.5, Vector3(76, 1.65, 18), Vector3(75, 4, 37)],
		["pipes_over_highway", 15.0, Vector3(122, 1.65, 8), Vector3(124, 4, 30)],
		["yard_evening", 19.8, Vector3(30, 1.65, -6), Vector3(-40, 10, 40)],
		["yard_dawn", 5.9, Vector3(-30, 1.65, -42), Vector3(80, 15, -60)],
	]
	for v in views:
		Game.minutes = float(v[1]) * 60.0
		_was_night = Game.is_night()
		_place_player(v[2], v[3])
		await _snap(dir, str(v[0]), 90)

	var kg: Node3D = null
	for sh in Game.shelters:
		if sh["label"] == "Kindergarten":
			kg = sh["node"]
	var crate = null
	for c in world.crates:
		if c.get_parent() == kg:
			crate = c
	if crate:
		var cb: Basis = kg.global_transform.basis
		_place_player(crate.global_position + cb.z * 2.2 + Vector3(0, 1.25, 0), crate.global_position)
		player.flashlight.visible = true
		Game.minutes = 14.0 * 60
		await _snap(dir, "inside_kindergarten", 60)
		player.flashlight.visible = false

	Game.minutes = 13.6 * 60
	Game.emission = 2
	var inward: Vector3 = WorldScript.BUNKER_INWARD
	_place_player(WorldScript.BUNKER + inward * 1.8 + Vector3(0, 1.65, 0), WorldScript.CAMP + Vector3(0, 4, 0))
	await _snap(dir, "emission_from_bunker", 60)
	Game.emission = 0
	_place_player(Vector3(-20, 1.65, 20), Vector3(20, 25, -40))
	Game.emission = 2
	await _snap(dir, "emission_in_yard", 60)
	Game.emission = 0

	# night attack coming through the south arch
	Game.minutes = 22.5 * 60
	_was_night = true
	for n in Game.npcs:
		if not n.is_trader:
			n.global_position = n.post
	for i in 5:
		_spawn_monster(["husk", "dog", "husk", "dog", "brute"][i], Vector3(-6 + (i % 3) * 5, 0.2, -26 - i * 3))
	_place_player(Vector3(1.5, 1.65, -11), Vector3(0, 2, -40))
	player.flashlight.visible = true
	await _snap(dir, "night_attack_north_gate", 150)
	for m in Game.monsters:
		if is_instance_valid(m):
			m.queue_free()
	Game.monsters.clear()
	player.flashlight.visible = false
	_place_player(WorldScript.CAMP + Vector3(7, 1.65, 6), WorldScript.CAMP + Vector3(0, 1, 0))
	await _snap(dir, "night_campfire", 90)
	print("[map] done")
	get_tree().quit()

# ------------------------------------------------------------------ dialogue test (testing)
func _run_dialogtest() -> void:
	Game.test_mode = true
	started = true
	var t0 := Time.get_ticks_msec()
	var stamp := func() -> float: return (Time.get_ticks_msec() - t0) / 1000.0
	Game.say.connect(func(who, text, radio): print("[dtest] %.2fs subtitle %s: %s" % [stamp.call(), who, text]))
	var missing := 0
	for v in _dialogue["npcs"]:
		for t in _dialogue["npcs"][v]:
			if Voice.recorded("newbie", t["ask"]) == "":
				missing += 1
			var says = t["say"]
			for x in (says if says is Array else (says.values() if says is Dictionary else [says])):
				if Voice.recorded(v, x) == "":
					missing += 1
	print("[dtest] scripted lines without a recording: %d" % missing)
	await get_tree().create_timer(2.0).timeout
	var vera = _npc("Vera")
	player.global_position = vera.global_position + Vector3(0, 0.2, 2)
	player.health = 40.0
	open_dialogue(vera)
	await get_tree().create_timer(1.0).timeout
	print("[dtest] %.2fs choosing 1 (heal), hp before %d" % [stamp.call(), player.health])
	_on_option(0)
	await get_tree().create_timer(9.0).timeout
	print("[dtest] hp after %d, asked=%s" % [player.health, vera.asked])
	_on_option(2)   # advice
	await get_tree().create_timer(1.5).timeout
	_on_option(1)   # interrupt with another option
	await get_tree().create_timer(8.0).timeout
	get_viewport().get_texture().get_image().save_jpg("F:/VibecodeGames/ZoneOutpost/shots/10_dialogue_options.jpg", 0.9)
	_on_option(_topics(_dialog_npc).map(func(x): return x.get("action", "")).find("bye"))   # bye
	await get_tree().create_timer(8.0).timeout
	print("[dtest] dialog open after bye: %s, pending voice: %d" % [hud.dialog_open(), Voice._utts.size()])
	print("[dtest] events:
" + Game.recent_events(5))
	get_tree().quit()

# ------------------------------------------------------------------ voice test (testing)
func _run_voicetest() -> void:
	Game.test_mode = true
	started = true
	var t0 := Time.get_ticks_msec()
	while not Voice.online and Time.get_ticks_msec() - t0 < 90000:
		await get_tree().process_frame
	print("[vtest] voice online=%s after %.1fs" % [Voice.online, (Time.get_ticks_msec() - t0) / 1000.0])
	Game.say.connect(func(who, text, radio): print("[vtest] %.2fs  subtitle %s%s: %s" % [(Time.get_ticks_msec() - t0) / 1000.0, who, " (radio)" if radio else "", text]))
	await get_tree().create_timer(3.0).timeout   # let the prewarm finish
	t0 = Time.get_ticks_msec()
	_npc("Major Belov").speak(EMISSION_ALARM, true, true)
	await get_tree().create_timer(9.0).timeout
	t0 = Time.get_ticks_msec()
	_npc("Vera").speak("You again? [sigh] Sit down, I'll look at that arm. Try not to bleed on my bandages this time.")
	_npc("Grisha 'Lantern'").speak("Did you see it? It came right through the north gate!")
	_npc("Tolik 'Mute'").speak("Good shot.")
	await get_tree().create_timer(16.0).timeout
	print("[vtest] done, pending utterances: %d" % Voice._utts.size())
	get_tree().quit()

# ------------------------------------------------------------------ self-test (testing)
func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## Frame times in a night attack, with one suspect after another switched off
## (python dev/hidden.py --perftest; results in dev/hidden.log).
func _run_perftest() -> void:
	Game.test_mode = true
	started = true
	while not nav_ready:
		await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var measure := func(name: String) -> void:
		for i in 40:
			player.health = 100.0
			Game.base_hp = 1000.0
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		var f0 := Engine.get_physics_frames()
		var g := 0.0
		var c := 0.0
		var pr := 0.0
		var ph := 0.0
		for i in 90:
			player.health = 100.0
			await get_tree().process_frame
			g += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 90.0
			c += RenderingServer.viewport_get_measured_render_time_cpu(vp) / 90.0
			pr += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 / 90.0
			ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0 / 90.0
		print("[perf] %-26s frame %.1f ms  gpu %.1f  render-cpu %.1f  process %.1f  physics %.1f (x%.1f)  draws %d  mutants %d  nodes %d" % [name, (Time.get_ticks_usec() - t0) / 90000.0, g, c, pr, ph,
			(Engine.get_physics_frames() - f0) / 90.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Game.monsters.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	player.global_position = world.ground.on(Vector3(2, 0.2, 20))
	Game.minutes = 11 * 60.0
	_was_night = false
	await measure.call("day")
	# the levers, one at a time, by day
	var sd := sun.directional_shadow_max_distance
	sun.directional_shadow_max_distance = 90.0
	await measure.call("  sun shadows to 90 m")
	sun.directional_shadow_max_distance = sd
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	await measure.call("  sun 2 splits")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	var det := Kit.detail
	Kit.detail = det * 0.75
	for n in get_tree().get_nodes_in_group("kit"):
		Kit.fit_range(n)
	await measure.call("  draw ranges x0.75")
	Kit.detail = det
	for n in get_tree().get_nodes_in_group("kit"):
		Kit.fit_range(n)
	env.sdfgi_enabled = false
	await measure.call("  no SDFGI")
	env.sdfgi_enabled = true
	await measure.call("day again")
	Game.minutes = 23 * 60.0
	_spawn_cd = 9999.0
	await measure.call("night, quiet")
	for i in 22:
		_spawn_monster(["husk", "dog", "snork", "tushkano", "brute", "snork"][i % 6], NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, world.street_point()))
	await measure.call("22 mutants far off")
	for i in Game.monsters.size():
		Game.monsters[i].global_position = world.ground.on(Vector3(-14 + i * 2.2, 0.3, -24))
		Game.monsters[i].hp = 1e6
	await measure.call("22 mutants at the gate")
	for m in Game.monsters:
		m.set_physics_process(false)
	await measure.call("- mutant thinking")
	for m in Game.monsters:
		if m.rig:
			m.rig.set_process(false)
	await measure.call("- mutant posing")
	for n in Game.npcs:
		n.set_physics_process(false)
	await measure.call("- stalker thinking")
	for n in Game.npcs:
		n.model.set_process(false)
	await measure.call("- stalker posing")
	Sfx.set_process(false)
	await measure.call("- ambience")
	for f in world.floodlights:
		f.shadow_enabled = false
	await measure.call("- floodlight shadows")
	for f in world.floodlights:
		f.light_energy = 0.0
		f.visible = false
	_moon_shadows = false
	await measure.call("- moon shadows")
	env.volumetric_fog_enabled = false
	await measure.call("- volumetric fog")
	get_tree().paused = true
	await measure.call("- everything's scripts")
	get_viewport().disable_3d = true
	await measure.call("- the 3D picture")
	print("[perf] done")
	get_tree().quit()

## Records what each situation sounds like to WAV files, silently (run headless;
## then: python dev/audio/levels.py <folder>).
## Every line of the campaign that somebody speaks, as JSON [[voice, text], ...] (voice/bake_vo.py).
func _list_lines(file: String) -> void:
	var out: Array = [["vera", load("res://scripts/npc.gd").UP], ["belov", Waves.BOSS]]
	for k in Waves.ANNOUNCE:
		out.append(["belov", Waves.ANNOUNCE[k]])
	for s in Waves.SIDES:
		for t in CONTACT + [BIG]:
			out.append(["belov", t % s[0]])
	for f in features.values():
		if f.has_method("spoken"):
			out.append_array(f.spoken())
	out.append_array(load("res://scripts/intro.gd").spoken())      # the opening film
	var fa := FileAccess.open(file, FileAccess.WRITE)
	fa.store_string(JSON.stringify(out, " "))
	fa.close()
	print("[lines] %d" % out.size())
	get_tree().quit()

func _run_soundtest(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Game.test_mode = true
	started = true
	while not nav_ready:
		await get_tree().process_frame
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	var out := world.ground.on(Vector3(-8, 0, 26)) as Vector3
	var room := Vector3(14, 0.1, -64.5)
	for c in [["day", 11, "clear", out, ""], ["walk", 11, "clear", out, "fwd"], ["sprint_road", 11, "clear", Vector3(4, 0.3, -40), "fwd sprint"], ["shoot", 11, "clear", out, "fire"],
			["indoors", 14, "clear", room, ""], ["storm", 15, "storm", out, ""], ["storm_indoors", 15, "storm", room, ""],
			["night", 23, "clear", out, ""], ["night_fight", 23, "clear", out, "fight"], ["warning", 13, "cloudy", out, "e1"], ["emission", 13, "cloudy", out, "e2"], ["emission_indoors", 13, "cloudy", room, "e2"], ["campfire", 22, "clear", WorldScript.CAMP + Vector3(1.6, 0.2, 1.6), ""]]:
		Game.minutes = c[1] * 60.0
		_was_night = Game.is_night()
		Game.emission = 1 if c[4] == "e1" else (2 if c[4] == "e2" else 0)
		Game.emission_t = 20.0 if c[4] == "e1" else 0.0
		weather.change(c[2], true)
		player.global_position = c[3]
		player.rotation.y = 0.0
		player.health = 100.0
		player.dead = false
		if c[4] == "e1":
			siren.play()
		await get_tree().create_timer(5.0).timeout
		for k in c[4].split(" "):
			if k in ["fwd", "sprint"]:
				Input.action_press(k)
		var fell := []
		if c[4] == "fight":
			for i in 5:
				fell.append(_spawn_monster(["husk", "dog", "snork", "tushkano", "brute"][i], out + Vector3(i * 2.0 - 4.0, 0.3, -9.0)))
		Sfx.heard.clear()
		rec.set_recording_active(true)
		for i in 50:
			await get_tree().create_timer(0.2).timeout
			if c[4] == "fire" or c[4] == "fight" and i > 20:
				if i % 15 < 6:
					player._fire()
			player.health = 100.0
		rec.set_recording_active(false)
		rec.get_recording().save_to_wav(dir.path_join(c[0] + ".wav"))
		for k in ["fwd", "sprint"]:
			Input.action_release(k)
		for m in fell:
			if is_instance_valid(m):
				Game.monsters.erase(m)
				m.queue_free()
		print("[sound] ", c[0], " in ", snappedf(Game.indoors, 0.01), " rain ", snappedf(Game.rain, 0.01), " heard ", Sfx.heard, " mutants ", Game.monsters.size(), " layers ", Sfx._layers.keys(), " song ", Sfx._song, "/", Sfx._track_state)
	get_tree().quit()

## Pictures of weapons, effects and the bunker
## (python dev/hidden.py --battle=<absolute folder>).
func _run_battle(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Game.test_mode = true
	started = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	while not nav_ready:
		await get_tree().process_frame
	Game.emission_at = -1.0
	var g: Ground = world.ground
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var go := func(hour: float, at: Vector3, look: Vector3) -> void:
		Game.minutes = hour * 60.0
		_was_night = Game.is_night()
		player.health = 100.0
		_place_player(at, look)
	var shoot := func(n: int) -> void:
		for i in n:
			player.fire_cd = 0.0
			Game.guns["ak"] = 30
			Game.guns["pm"] = 8
			player._fire()
			await _frames_drawn(5)
	var clear := func() -> void:
		for m in Game.monsters:
			if is_instance_valid(m):
				m.queue_free()
		Game.monsters.clear()
	if only in ["", "gun"]:
		go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-2, 0, 10), 1.6))
		await _snap(dir, "ak_idle", 90)
		await shoot.call(12)
		player.fire_cd = 0.0
		player._fire()
		await _snap(dir, "ak_fire", 2)
		await _snap(dir, "ak_smoke", 25)
		Game.guns["ak"] = 0
		player._reload()
		await _snap(dir, "ak_reload", 60)
		await get_tree().create_timer(2.5).timeout
		player.take("pm")
		await _snap(dir, "pm_idle", 90)
		player.fire_cd = 0.0
		player._fire()
		await _snap(dir, "pm_fire", 2)
		await _frames_drawn(20)
		Game.guns["pm"] = 0
		player._reload()
		await _snap(dir, "pm_reload", 60)
		await get_tree().create_timer(2.0).timeout
		player.take("ak")
		go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-2.2, 0, 29.1), 0.0))
		await _snap(dir, "legs", 60)
	if only == "bunker":                # the stairs down, and back up
		for v in [["stairs_down", Vector3(-10.4, 1.65, 2.0), Vector3(-16, -3.0, 1.6)], ["stairs_up", Vector3(-17.5, -2.4, 2.0), Vector3(-11, 0.5, 2.0)], ["stairs_ceiling", Vector3(-15.5, -1.2, 2.0), Vector3(-17.5, -1.0, 2.0)]]:
			go.call(14.0, v[1], v[2])
			await _snap(dir, v[0], 60)
	if only == "lab":                   # the lab under the school
		for v in [["lab_w", Vector3(-80.0, -0.9, 37.6), Vector3(-85.5, -1.6, 37.6)], ["lab_s", Vector3(-82.0, -0.9, 35.0), Vector3(-82.0, -1.6, 40.4)], ["lab_n", Vector3(-82.0, -0.9, 39.8), Vector3(-82.0, -1.4, 34.0)], ["lab_stairs_down", Vector3(-81.3, 1.65, 42.3), Vector3(-85.5, -1.8, 41.6)], ["lab_stairs_up", Vector3(-87.5, -0.85, 42.0), Vector3(-82.0, 0.6, 42.0)]]:
			go.call(14.0, v[1], v[2])
			await _snap(dir, v[0], 60)
	if only == "electro":               # an electric anomaly waiting, then going off
		var an := Anomaly.make("electro", g.on(Vector3(-2, 0, 25)), "test")
		add_child(an)
		an.set_near(true)
		go.call(18.5, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-2, 0, 25), 0.6))
		await _frames_drawn(30)
		for i in 8:
			await _snap(dir, "electro_idle%d" % i, 7)
		an._fire = 0.3
		an._on()
		for i in 3:
			await _snap(dir, "electro_fire%d" % i, 3)
	if only == "sun":                   # the sun low in the west, in rain and in clear weather
		for w in ["rain", "cloudy", "clear"]:
			weather.fixed = true
			weather.change(w, true)
			go.call(19.9, g.on(Vector3(-59.5, 0, 69.4), 1.65), g.on(Vector3(-59.5, 0, 69.4), 1.65) + Vector3(0.96, 0.12, 0.12) * 50.0)
			await _snap(dir, "sun_" + w, 90)
	if only == "kinder":                # the kindergarten from the 5-floor block's door, and from the street
		for v in [["kinder_door", Vector3(-85.1, 1.65, -15.6), Vector3(-70.0, 1.8, -15.0)], ["kinder_street", Vector3(-60.0, 1.65, -36.0), Vector3(-75.0, 2.0, -15.0)]]:
			go.call(14.0, g.on(Vector3(v[1].x, 0, v[1].z), 1.65), v[2])
			await _snap(dir, v[0], 60)
	if only == "legs":                  # your own body, looking down
		player.take("ak")
		for v in [["legs_a", Vector3(-2.2, 0, 29.1)], ["legs_b", Vector3(-2.0, 0, 29.85)], ["legs_c", Vector3(-1.85, 0, 30.0)]]:
			go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(v[1], 0.0))
			await _snap(dir, v[0], 60)
	var _pick := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pick="):
			_pick = a.substr(7)
	if only in ["", "guns"]:
		for k in [["husk", Vector3(-8, 0, 18)], ["snork", Vector3(-5, 0, 26)]]:
			var m := _spawn_monster(k[0], g.on(k[1]))
			m.set_physics_process(false)
		for w in Guns.ALL:
			if w in ["ak", "pm"] or _pick != "" and not w in _pick.split(","):
				continue
			Items.give("gun:" + w)
			Items.give("ammo:" + str(Guns.of(w)["cal"]), 50)
			Game.slots[0] = w
			player.take(w)
			go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-8, 0, 18), 1.2))
			await _snap(dir, w + "_1", 90)
			player.fire_cd = 0.0
			player._fire()
			await _snap(dir, w + "_2", 2)
			await get_tree().create_timer(0.7).timeout
			player._reload()
			await _snap(dir, w + "_3", 45)
			await get_tree().create_timer(3.2).timeout
			Input.action_press("aim")
			await _snap(dir, w + "_4", 70)
			Input.action_release("aim")
		clear.call()
	if only in ["hud"]:            # what is drawn over the picture
		for k in [["full", 100.0, "ak"], ["pm", 100.0, "pm"], ["knife", 100.0, "knife"], ["hp70", 70.0, "ak"], ["hp45", 45.0, "ak"], ["hp15", 15.0, "ak"], ["night", 100.0, "ak"], ["emission", 100.0, "ak"]]:
			go.call(22.5 if k[0] == "night" else 11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-2, 0, 10), 1.6))
			player.take(k[2])
			player.health = k[1]
			if k[0] == "emission":
				Game.emission = 1
			await _snap(dir, k[0], 90)
		Game.emission = 0
		Game.medkits = 3
		player.take("ak")
		player.health = 20.0
		await _frames_drawn(60)
		player.use_medkit()
		if "--film" in OS.get_cmdline_user_args():
			print("[film] the medkit from frame %d" % Engine.get_frames_drawn())
			await get_tree().create_timer(4.2).timeout
			get_tree().quit()
			return
		var t0 := Time.get_ticks_msec()
		for i in 18:
			while Time.get_ticks_msec() - t0 < 100 + i * 180:
				await get_tree().process_frame
			await _snap(dir, "use_%02d" % i, 0)
		print("[battle] after the medkit: hp %d, medkits %d, holding %s, gun shown %s" % [player.health, Game.medkits, player.weapon, player.gun.visible])
	if only in ["cut"]:
		var film := 0               # with --film: one after another, for --write-movie
		var rolling := "--film" in OS.get_cmdline_user_args()
		for kind in (_pick.split(",") if _pick != "" else PackedStringArray(["husk", "snork", "dog", "brute", "tushkano"])):
			var m := _spawn_monster(kind, g.on(Vector3(3 - film * 5, 0, -4)))
			await _frames_drawn(5)
			m.hit(9999.0, player, m.global_position + Vector3(0, 0.5, 0), Vector3(0, 0, -1))
			await get_tree().create_timer(6.0).timeout
			go.call(16.5, g.on(Vector3(3.6 - film * 5, 0, -2.4), 1.65), m.middle())
			await _frames_drawn(20)
			player.skin(m)
			if rolling:
				print("[film] %s from frame %d" % [kind, Engine.get_frames_drawn()])
				await get_tree().create_timer(3.0).timeout
				film += 1
				continue
			var t0 := Time.get_ticks_msec()
			for i in 12:
				while Time.get_ticks_msec() - t0 < 100 + i * 180:
					await get_tree().process_frame
				await _snap(dir, "%s_%02d" % [kind, i], 0)
			await get_tree().create_timer(1.5).timeout
			go.call(16.5, player.global_position + Vector3(0, 1.65, 0), m.middle() if is_instance_valid(m) else player.global_position - player.global_basis.z)
			await _snap(dir, "%s_99" % kind, 5)
			print("[battle] cut ", kind, ": ", Game.loot, " holding ", player.weapon)
	if only in ["", "guns", "knife"]:
		player.take("knife")
		go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-8, 0, 18), 1.2))
		await _snap(dir, "knife_1", 90)
		for deep in [false, true]:          # the whole swing, frame by frame
			player._stab(deep)
			for i in 6:
				await _snap(dir, "knife_%s%d" % ["stab" if deep else "slash", i], 4)
			await get_tree().create_timer(0.8).timeout
		# a dead one, and what you cut off
		var m := _spawn_monster("snork", g.on(Vector3(-2.6, 0, 28.3)))
		await _frames_drawn(5)
		m.hit(999.0, player, m.global_position + Vector3(0, 0.5, 0), Vector3(0, 0, -1))
		await get_tree().create_timer(6.0).timeout
		go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), m.middle())
		await _snap(dir, "body_1", 30)
		player.skin(m)
		for i in 5:
			await get_tree().create_timer(0.5).timeout
			await _snap(dir, "body_%d" % (i + 2), 1)
		await get_tree().create_timer(1.0).timeout
		print("[battle] cut up: ", Game.loot, " left ", Game.bodies.size(), " holding ", player.weapon)
		clear.call()
	if only in ["", "aim"]:
		go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-2, 0, 10), 1.6))

		for k in [["husk", Vector3(-8, 0, 18)], ["dog", Vector3(0, 0, 26)], ["tushkano", Vector3(-1, 0, 34)], ["snork", Vector3(-5, 0, 26)], ["brute", Vector3(-7, 0, 23)]]:
			var m := _spawn_monster(k[0], g.on(k[1]))
			m.set_physics_process(false)

		await _frames_drawn(30)
		await _snap(dir, "aim_off", 2)
		Input.action_press("aim")
		for w in ["ak", "pm"]:
			player.take(w)
			go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-8, 0, 18), 1.2))
			await _snap(dir, "sights_" + w, 100)
			await shoot.call(1)
			await _snap(dir, "sights_shot_" + w, 1)
			Input.action_press("fwd")
			await _snap(dir, "sights_walk_" + w, 25)
			Input.action_release("fwd")
		player.take("ak")
		# where the bullets go: a burst down the sights, and one from the hip
		for on in [true, false]:
			if on:
				Input.action_press("aim")
			else:
				Input.action_release("aim")
			go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-8, 0, 18), 1.2))
			await _frames_drawn(100)
			player._bloom = 0.0
			var log_ := []
			for i in 20:
				player.fire_cd = 0.0
				Game.guns["ak"] = 30
				var limit: float = player.error()
				var want: Vector3 = player.gun.sight_dir() if on else -player.cam.global_transform.basis.z
				player._fire()
				log_.append("%.4f/%.4f p%.3f y%.3f" % [player.last_dir.angle_to(want), limit, player.cam.rotation.x, player.rotation.y])
				if i in [0, 10]:
					await _snap(dir, "burst_%s_%d" % ["aim" if on else "hip", i], 1)
				await get_tree().create_timer(0.1).timeout
			print("[battle] error/limit, aiming %s: " % on, log_)
			await _snap(dir, "burst_%s_end" % ["aim" if on else "hip"], 1)
		Input.action_press("aim")
		for on in [true, false]:
			if not on:
				Input.action_release("aim")
			var word := "aim" if on else "hip"
			await _frames_drawn(100)
			for s in ["fwd", "sprint"]:
				Input.action_press(s)
			var top := 0.0
			for i in 60:
				await get_tree().physics_frame
				top = maxf(top, Vector2(player.velocity.x, player.velocity.z).length())
			for s in ["fwd", "sprint"]:
				Input.action_release(s)
			await get_tree().create_timer(1.0).timeout
			var most := 0.0
			var back := 0.0
			for i in 200:
				var t0 := Time.get_ticks_usec()
				await get_tree().process_frame
				if i < 25:
					player.rotate_y(-4.0 * (Time.get_ticks_usec() - t0) / 1e6)
				if i == 20:
					await _snap(dir, "turn_" + word, 0)
				most = maxf(most, player.gun.lag.x)
				back = minf(back, player.gun.lag.x)
			print("[battle] %s: top speed with sprint %.1f, lag %.3f, swings past %.3f, rests at %.4f" % [word, top, most, back, player.gun.lag.x])
		go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-2, 0, 10), 1.6))
		await _frames_drawn(60)
		clear.call()
	if only in ["", "fx"]:
		go.call(11.0, Vector3(12.0, 1.65, 62), Vector3(12, 1.6, 57))      # the back of block 12
		await _frames_drawn(60)
		await shoot.call(8)
		await _snap(dir, "wall_hit", 4)
		await _snap(dir, "wall_marks", 60)
		go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-3, 0, 25), 0.0))
		await _frames_drawn(40)
		await shoot.call(5)
		await _snap(dir, "ground_hit", 4)
		for hour in [11.0, 22.5]:
			var m := _spawn_monster("husk", g.on(Vector3(-2, 0, 25)))
			var t2 := _spawn_monster("tushkano", g.on(Vector3(-0.4, 0, 26.5)))
			m.set_physics_process(false)
			t2.set_physics_process(false)
			m.rotation.y = PI
			t2.rotation.y = PI
			m.hp = 9999.0
			go.call(hour, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(-2, 0, 25), 1.2))
			await _frames_drawn(60)
			await shoot.call(3)
			await _snap(dir, "blood_%d" % int(hour), 3)
			m.hp = 1.0
			await shoot.call(1)
			await _snap(dir, "dead_%d" % int(hour), 70)
			clear.call()
	if only in ["", "blood"]:
		var blood := [["wall", Vector3(12, 0, 58.6), Vector3(12.0, 1.65, 62.5), "husk"], ["grass", g.on(Vector3(-2, 0, 25)), g.on(Vector3(-2, 0, 30), 1.65), "husk"], ["yard", g.on(Vector3(2, 0, -6)), g.on(Vector3(2, 0, -1), 1.65), "brute"]]
		# and the best lit wall that can be found
		go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), Vector3.ZERO)
		await _frames_drawn(30)
		var lights := get_tree().root.find_children("*", "DirectionalLight3D", true, false)
		var to_sun: Vector3 = lights[0].global_basis.z
		var sp := player.get_world_3d().direct_space_state
		var score := 0.0
		for x in range(-90, 91, 6):
			for z in range(-90, 91, 6):
				var from := g.on(Vector3(x, 0, z), 1.3)
				for dr in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
					var ray := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dr * 4.5, Game.LAYER_WORLD))
					if ray.is_empty() or from.distance_to(ray.position) < 3.5 or ray.normal.dot(to_sun) < score:
						continue
					var lit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(ray.position + ray.normal * 0.1, ray.position + to_sun * 60.0, Game.LAYER_WORLD)).is_empty()
					var flat := true
					for off in [Vector3(0, 1.4, 0), dr.cross(Vector3.UP) * 1.3, dr.cross(Vector3.UP) * -1.3]:
						var r2 := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from + off, from + off + dr * 5.0, Game.LAYER_WORLD))
						if r2.is_empty() or absf(from.distance_to(ray.position) - (from + off).distance_to(r2.position)) > 0.15:
							flat = false
					if lit and flat:
						score = ray.normal.dot(to_sun)
						var foot: Vector3 = ray.position + ray.normal * 0.9
						blood[0] = ["sun", g.on(Vector3(foot.x, 0, foot.z)), g.on(Vector3(from.x, 0, from.z), 1.65), "husk"]
		print("[battle] wall ", blood[0], " ", score)
		for b in blood:
			go.call(11.0, b[2], b[1] + Vector3(0, 1.1, 0))
			await _frames_drawn(60)
			seed(5)
			var m := _spawn_monster(b[3], b[1])
			m.set_physics_process(false)
			m.look_at(Vector3(b[2].x, m.global_position.y, b[2].z))
			m.hp = 9999.0
			for i in 7:
				player.fire_cd = 0.0
				Game.guns["ak"] = 30
				player._kick = Vector2.ZERO; player._jolt_v = Vector2.ZERO
				_place_player(b[2], b[1] + Vector3(0, 1.1, 0))
				player._fire()
				await get_tree().create_timer(0.12).timeout
			await _snap(dir, "bl_%s_hit" % b[0], 40)
			m.hp = 1.0
			_place_player(b[2], b[1] + Vector3(0, 1.1, 0))
			player.fire_cd = 0.0
			player._fire()
			await get_tree().create_timer(6.0).timeout
			_place_player(b[2], b[1] + Vector3(0, 0.3, 0))
			await _snap(dir, "bl_%s_dead" % b[0], 30)
			clear.call()
		var h := _spawn_monster("husk", g.on(Vector3(-2, 0, 25)))
		h.set_physics_process(false)
		h.hit(34.0, player, h.global_position + Vector3(0, 1.6, 0), Vector3.FORWARD)
		Input.action_press("aim")
		await get_tree().create_timer(0.6).timeout
		Input.action_release("aim")
		await get_tree().create_timer(0.6).timeout
		for k in ["hit_head", "head_gore", "gun_up", "gun_down"]:
			print("[battle] heard ", k, " ", Sfx.heard.get(k, 0))
		clear.call()
		# one that walks off bleeding
		var w := _spawn_monster("husk", g.on(Vector3(-6, 0, 25)))
		w.hp *= 0.4
		go.call(11.0, g.on(Vector3(-2, 0, 31), 1.65), g.on(Vector3(-4, 0, 26), 0.3))
		await get_tree().create_timer(3.0).timeout
		await _snap(dir, "bl_trail", 2)
		clear.call()
	if only in ["", "wave"]:
		go.call(22.0, g.on(Vector3(2, 0, -6), 1.65), g.on(Vector3(2, 0, -30), 2.0))
		for i in 5:
			_spawn_monster(["dog", "husk", "snork", "tushkano", "dog"][i], g.on(Vector3(-8 + i * 5, 0, -32 - i * 4)))
		_spawn_monster("dog", g.on(Vector3(12, 0, 4)))
		_on_mutants(["dog", "husk"], "north")
		player.hurt(4.0, "a test", g.on(Vector3(14, 0, 2)))
		await _snap(dir, "wave", 50)
		await get_tree().create_timer(3.0).timeout
		await _snap(dir, "wave2", 1)
		clear.call()
	if only in ["", "bunker"]:
		for e in [["bunker_out", 11.0, Vector3(-3, 1.65, 6), Vector3(-10, 1.3, 2)], ["bunker_side", 11.0, Vector3(-10, 1.65, 9), Vector3(-14, 0.8, 2)], ["bunker_door", 11.0, Vector3(-7.2, 1.65, 2), Vector3(-12, 0.8, 2)], ["bunker_stairs", 11.0, Vector3(-11.6, 1.3, 2), Vector3(-18, -3.0, 2)],
				["bunker_room", 11.0, Vector3(-17.6, -2.35, 2.6), Vector3(-25.5, -2.8, 2)], ["bunker_shop", 11.0, Vector3(-22.6, -2.35, 2.2), Vector3(-25.6, -2.6, 2)], ["bunker_back", 11.0, Vector3(-25, -2.35, -1), Vector3(-18, -3, 4)], ["bunker_night", 22.0, Vector3(-2, 1.65, 6), Vector3(-10, 1.3, 2)]]:
			go.call(e[1], e[2], e[3])
			await _snap(dir, e[0], 110)
	if only in ["", "report"]:
		go.call(11.0, g.on(Vector3(-2, 0, 30), 1.65), g.on(Vector3(8, 0, 44), 1.6))
		await _frames_drawn(30)
		var ev := InputEventKey.new()
		ev.keycode = KEY_F8
		ev.pressed = true
		Input.parse_input_event(ev)
		await _frames_drawn(10)
		print("[battle] form open: ", Blackbox.open)
		if Blackbox._text:
			Blackbox._text.text = "The tree floats"
		await _snap(dir, "report", 10)
		ev = InputEventKey.new()
		ev.keycode = KEY_ENTER
		ev.pressed = true
		Input.parse_input_event(ev)
		await _frames_drawn(10)
		print("[battle] report saved: ", not Blackbox.open and not get_tree().paused, " in ", Blackbox.dir)
	print("[battle] done")
	get_tree().quit()

## A whole night, twice as fast, with you standing at the fire and shooting
## whatever you can see (run headless with --nightsim; add --logs=<folder> for the log).
## Pictures of sneaking: your legs standing, crouched and creeping, and a guard that grows suspicious.
func _run_sneakshots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	started = true
	while not nav_ready:
		await get_tree().process_frame
	Game.emission_at = -1.0
	Game.minutes = 17.0 * 60.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.cam.current = true
	hud.visible = true
	player.global_position = world.ground.on(Vector3(-24, 0, -40), 0.1)
	player.rotation.y = PI / 2.0
	await _snap(dir, "stand", 90)
	player.cam.rotation.x = -1.15
	await _snap(dir, "stand_down", 40)
	Input.action_press("crouch")
	await _snap(dir, "crouch_down", 60)
	Input.action_press("fwd")
	for i in 3:
		await _snap(dir, "creep_down_%d" % i, 11)
	Input.action_release("fwd")
	player.cam.rotation.x = -0.02
	var at := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, player.global_position + Vector3(-9, 0, 0))
	var g := _spawn_monster("husk", at)
	g.guard(at, 0.5)
	g._guard_t = 999.0
	g.rotation.y = PI / 2.0
	await _snap(dir, "guard_calm", 50)
	g.rotation.y = -PI / 2.0
	while g.alert < 0.5 and g.guarding():
		await get_tree().physics_frame
	await _snap(dir, "guard_suspicious", 0)
	while g.guarding():
		await get_tree().physics_frame
	await _snap(dir, "guard_awake", 6)
	Input.action_release("crouch")
	get_tree().quit()

func _run_nightsim() -> void:
	started = true
	Sfx.mode = "game"
	while not nav_ready:
		await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--day="):
			Game.day = int(a.substr(6))
	var aim := "--noaim" in OS.get_cmdline_user_args()
	Game.emission_at = -1.0
	Game.minutes = 20.9 * 60.0
	_was_night = false
	player.global_position = world.ground.on(Vector3(4, 0.2, 8))
	Engine.time_scale = 2.0
	Engine.max_physics_steps_per_frame = 16
	waves.came.connect(func(kinds, w): print("[night] %s from the %s: %s; about %d; spent %d of %d; me %d hp, %d rounds; base %d" % [Game.clock_text(), w, kinds, waves.alive().size(), waves.spent, waves.budget(), player.health, player.rounds() + player.spare(), Game.base_hp]))
	player.died.connect(func(): print("[night] %s I died" % Game.clock_text()))
	var cd := 0.0
	var was := {}                 # mutant -> where it was 5 s ago: those that haven't moved are stuck
	var tick := 0
	while not (Game.minutes > 5.6 * 60.0 and Game.minutes < 20.0 * 60.0):
		await get_tree().physics_frame
		waves.tick(1.0 / 60.0)
		cd -= 1.0 / 60.0
		tick += 1
		if tick % 300 == 0:
			for x in Game.monsters:
				if not is_instance_valid(x) or x.dead:
					continue
				var p: Vector3 = x.global_position
				if was.has(x) and p.distance_to(was[x]) < 0.6 and x.get("_goal") is Vector3 and p.distance_to(x._goal) > 3.0:
					var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, p, x._goal, true)
					print("[stuck] %s %s at %s, going to %s; next %s; path %s" % [Game.clock_text(), x.kind, p.snapped(Vector3.ONE * 0.1), (x._goal as Vector3).snapped(Vector3.ONE * 0.1),
						x.agent.get_next_path_position().snapped(Vector3.ONE * 0.1), Array(path.slice(0, 5)).map(func(q): return q.snapped(Vector3.ONE * 0.1))])
				was[x] = p
		var m = null
		var bd := 45.0
		for x in Game.monsters:
			if is_instance_valid(x) and not x.dead and x.global_position.distance_to(player.global_position) < bd:
				bd = x.global_position.distance_to(player.global_position)
				m = x
		if m and not aim and not player.dead:
			var to: Vector3 = m.global_position + Vector3(0, 0.6, 0) - player.cam.global_position
			player.rotation.y = lerp_angle(player.rotation.y, atan2(-to.x, -to.z), 0.06)
			player.cam.rotation.x = asin(clampf(to.normalized().y, -1.0, 1.0))
			if cd <= 0.0 and absf(angle_difference(player.rotation.y, atan2(-to.x, -to.z))) < 0.12:
				cd = 0.3
				player._fire()
	print("[night] over: kills %d + %d, deaths see above, stalkers %s" % [Game.kills_tonight, Game.npc_kills_tonight, Game.npcs.map(func(x): return int(x.hp) if x.alive else 0)])
	get_tree().quit()

## The head as you move (player.gd _head), in numbers: centimetres and degrees per gait,
## where in the bob each footstep lands, the landing dip, breathing, and the boot prints left.
func _head_test() -> void:
	var p = player
	Settings.head_bob = true
	var wet0: float = Game.wet
	var start: Vector3 = world.ground.on(Vector3(2, 0, 34), 0.1)
	var gaits := [["walk", [], 0.0], ["sprint", ["sprint"], 0.0], ["aim walk", ["aim"], 0.0], ["walk wet", [], 1.0]]
	for gait in gaits:
		p.global_position = start
		p.rotation.y = PI
		p.velocity = Vector3.ZERO
		Game.wet = gait[2]
		for i in 20:
			await get_tree().physics_frame
		var prints0: int = Fx.now.prints_shown()
		Input.action_press("fwd")
		for a in gait[1]:
			Input.action_press(a)
		var ys := []
		var xs := []
		var rolls := []
		var at_step := []
		var trace := []
		var kinds := {}
		var foot: bool = p._foot
		for i in 150:
			await get_tree().physics_frame
			if i < 40:
				continue                  # up to speed first
			var h: Vector3 = p.head
			ys.append(h.y); xs.append(h.x); rolls.append(h.z)
			if p._foot != foot:
				foot = p._foot
				at_step.append(h.y)
				kinds[world.ground.kind(p.global_position.x, p.global_position.z)] = true
			if i >= 60 and i < 108 and i % 3 == 0:
				trace.append("%+.1f" % (h.y * 100.0))
		Input.action_release("fwd")
		for a in gait[1]:
			Input.action_release(a)
		var lo: float = ys.min()
		var hi: float = ys.max()
		var step_y: float = at_step.reduce(func(s_, v): return s_ + v, 0.0) / maxf(1.0, at_step.size())
		print("[test] head %s at %.1f m/s, ads %.2f: up-down %.1f cm, side %.1f cm, roll %.2f deg; %d steps, each at %.0f%% of the way down (100 = lowest); prints left %d on %s" % [
			gait[0], Vector2(p.velocity.x, p.velocity.z).length(), p.gun.ads, (hi - lo) * 100.0, (xs.max() - xs.min()) * 100.0,
			rad_to_deg(maxf(rolls.max(), -rolls.min())), at_step.size(), 100.0 * (hi - step_y) / maxf(hi - lo, 1e-5),
			Fx.now.prints_shown() - prints0, kinds.keys()])
		print("[test]   cm every 3rd frame: ", " ".join(trace))
	Game.wet = wet0
	# landing: a jump, then a 3 m drop
	for drop in [0.0, 3.0]:
		p.global_position = start + Vector3(0, drop, 0)
		p.velocity = Vector3.ZERO
		for i in 3:
			await get_tree().physics_frame
		if drop == 0.0:
			for i in 20:
				await get_tree().physics_frame
			Input.action_press("jump")
		var low := 0.0
		var t_low := 0
		var fall := 0.0
		var landed := -1
		for i in 140:
			await get_tree().physics_frame
			if i == 2:
				Input.action_release("jump")
			fall = minf(fall, p.velocity.y)
			if landed < 0 and p.is_on_floor() and i > 4:
				landed = i
			if landed >= 0 and p.head.y < low:
				low = p.head.y
				t_low = i - landed
		print("[test] head landing from %s: came down at %.1f m/s, dips %.1f cm, lowest %d ms after, back at %+.2f cm" % [
			"a jump" if drop == 0.0 else "3 m", -fall, -low * 100.0, t_low * 1000 / Engine.physics_ticks_per_second, p.head.y * 100.0])
	# breathing, standing
	var ys2 := []
	for i in 300:
		await get_tree().physics_frame
		ys2.append(p.head.y)
	Settings.head_bob = false
	for i in 30:
		await get_tree().physics_frame
	var off: float = p.head.length()
	Settings.head_bob = true
	print("[test] head standing: breathing %.2f cm over 5 s; with head bob off the offset is %.4f" % [(ys2.max() - ys2.min()) * 100.0, off])

## Names on the screen that have no Russian, sneaking, the belt, the keys, a damaged save.
func _new_systems_test() -> void:
	# every script must load: one that doesn't parse breaks only the part that uses it, and quietly (the trip did)
	var bad: Array = []
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			var sc: Script = load("res://scripts/" + f)
			if sc == null or not sc.can_instantiate():
				bad.append(f)
	print("[selftest] scripts that don't load (should be none): ", bad)
	var ru := TranslationServer.get_translation_object("ru")
	var bare := {}
	var names: Array = Items.THINGS.keys() + Items.PARTS.keys() + ["Anti-rad", "Medkit", "PDA"]
	for t in [Items.ARTS, Items.SUITS, Items.UPS, Items.DEFS, Items.QUEST]:
		for k in t:
			names.append(t[k][0])
	for r in Rank.ALL:
		names.append(r[0])
	for c in world.crates:
		names.append(c.what)
	for g in features:
		if g == "Sites":
			for c in features[g].get_children():
				if "what" in c:
					names.append(c.what)
	for n in names:
		if ru and String(ru.get_message(n)) == "":
			bare[n] = true
	print("[test] names without a Russian translation: %s" % [bare.keys()])
	var lang: String = Loc.lang
	Loc.lang = "ru"
	print("[test] the log in Russian: %s | %s" % [Loc.event("Day 2 08:15"), Loc.event("Newbie searched a crate in the School No. 2 and found 2 x vodka, a medkit.")])
	Loc.lang = lang
	# a guard: creep up behind it, then walk up in front, then a shot
	var at := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, Vector3(-50, 0, -40))      # (out of the stalkers' sight: they wake it too)
	var home: Vector3 = player.global_position
	for how in ["behind, crouched", "behind, walking", "in front, crouched", "in front, walking"]:
		var g := _spawn_monster("husk", at)
		g.guard(at, 1.0)
		g._guard_t = 99.0
		var ahead: bool = how.begins_with("in front")
		g.rotation.y = -PI / 2.0 if ahead else PI / 2.0            # towards you, or away
		player.global_position = world.ground.on(Vector3(at.x + 24.0, 0, at.z), 0.1)
		player.rotation.y = PI / 2.0
		player.velocity = Vector3.ZERO
		Input.action_press("fwd")
		if how.ends_with("crouched"):
			Input.action_press("crouch")
		var seen := -1.0
		for i in 900:
			await get_tree().physics_frame
			var d: float = player.global_position.distance_to(g.global_position)
			if not g.guarding():
				seen = d
				break
			if d < 1.9:
				break
		Input.action_release("fwd")
		Input.action_release("crouch")
		print("[test] sneaking up %s: %s (eye at %.2f m)" % [how, "noticed at %.1f m" % seen if seen >= 0.0 else "never noticed", player.cam.position.y])
		if how == "behind, crouched" and seen < 0.0:
			var was: float = g.hp
			player.take("knife")
			player.gun.swap("knife")
			await get_tree().create_timer(1.0).timeout
			player.look_at(Vector3(g.global_position.x, player.global_position.y, g.global_position.z))
			player.fire_cd = 0.0
			player._stab(true)
			await get_tree().create_timer(0.7).timeout
			print("[test] the knife from behind: %d of %d, dead %s" % [was - g.hp, was, g.dead])
			player.take("ak")
		Game.monsters.erase(g)
		g.queue_free()
		await _frames(40)
	var g1 := _spawn_monster("husk", at)
	g1.guard(at, 1.0)
	g1.hear_shot(at + Vector3(0, 0, 40), Guns.loud("val"))
	var silent: bool = g1.guarding()
	g1.hear_shot(at + Vector3(0, 0, 40), Guns.loud("ak"))
	print("[test] a shot 40 m off: the Val leaves it asleep %s, the AK wakes it %s" % [silent, not g1.guarding()])
	Game.monsters.erase(g1)
	g1.queue_free()
	player.global_position = home
	# the belt
	Items.give("art:crystal", 2)
	var one: bool = Items.wear_art("crystal")
	var two: bool = Items.wear_art("crystal")
	Game.upg["belt"] = 1
	var three: bool = Items.wear_art("crystal")
	var kg := Items.belt_kg()
	Items.give("art:crystal", -2)
	print("[test] the belt: first %s, no place for a second %s, with a container %s, +%d kg; sold: %s left" % [one, not two, three, kg, Game.belt.size()])
	Game.upg["belt"] = 0
	# a key on another key's place: they change over
	var kept: Dictionary = Settings.keys.duplicate()
	Settings.keys = {}
	Settings.keys["medkit"] = KEY_X
	Settings.keys["antirad"] = KEY_H
	Settings.apply_keys()
	print("[test] keys: H and X changed over: %s" % (Game.key_name("medkit") == "X" and Game.key_name("antirad") == "H"))
	Settings.keys = kept
	Settings.apply_keys()
	# a broken save falls back on the one before
	var real: String = menu.SAVE
	menu.SAVE = "user://save_selftest.json"
	menu.forget_save()
	_write_save(JSON.stringify({"money": 1}))
	_write_save(JSON.stringify({"money": 2}))
	var whole = _read_save()
	var f := FileAccess.open(menu.SAVE, FileAccess.WRITE)
	f.store_string("{\"money\": 3, ")
	f.close()
	var spare = _read_save()
	print("[test] saves: whole %s, broken falls back %s" % [whole is Dictionary and int(whole["money"]) == 2, spare is Dictionary and int(spare["money"]) == 1])
	menu.forget_save()
	menu.SAVE = real

func _run_selftest() -> void:
	Game.test_mode = true
	started = true
	var t0 := Time.get_ticks_msec()
	while not nav_ready:
		await get_tree().process_frame
	print("[test] navmesh baked in %d ms, polygons: %d" % [Time.get_ticks_msec() - t0, world.nav_polygons()])
	print("[test] crates: %d, shelters: %d, npcs: %d" % [world.crates.size(), Game.shelters.size(), Game.npcs.size()])
	for i in 300:
		await get_tree().physics_frame
		if not NavigationServer3D.map_get_path(get_world_3d().navigation_map, Game.camp, Vector3(0, 0, -30), true).is_empty():
			break
	if world.has_method("check_places"):
		for l in world.check_places():
			print("[test] place ", l)
	# can everyone walk from the camp to every shelter?
	var map := get_world_3d().navigation_map
	var cut: Array[String] = []
	for sh in Game.shelters:
		var path: PackedVector3Array = world.far_path(Game.camp, sh["door"])
		if path.is_empty() or Vector2(path[-1].x - sh["door"].x, path[-1].z - sh["door"].z).length() > 1.5:
			cut.append(sh["label"])
	print("[test] shelters that can't be reached: ", cut)
	# and into every open room?
	var shut: Array[String] = []
	for sp in (world.interiors.spots if world.interiors else []):
		var at: Vector3 = sp[0]
		var path: PackedVector3Array = world.far_path(Game.camp, at)
		if path.is_empty() or Vector2(path[-1].x - at.x, path[-1].z - at.z).length() > 0.9:
			shut.append("%s (the path ends at %s)" % [sp[1], (path[-1] as Vector3).snapped(Vector3.ONE * 0.1) if not path.is_empty() else "nowhere"])
	print("[test] open flats: %d, rooms: %d, rooms that can't be reached: %s" % [world.interiors.flats, world.interiors.spots.size(), shut])
	# on your own feet: up the bunker's stairs and out, at several speeds; then over a container
	for run in [false, true]:
		for z in [1.6, 2.0, 2.4]:
			player.global_position = Vector3(-18.5, -3.9, z)
			player.rotation.y = -PI / 2.0
			Input.action_press("fwd")
			if run:
				Input.action_press("sprint")
			for i in 420:
				await get_tree().physics_frame
				if player.global_position.x > -7.0:
					break
			Input.action_release("fwd")
			Input.action_release("sprint")
			print("[test] out of the bunker (z %.1f%s): %s" % [z, ", running" if run else "", "ok" if player.global_position.x > -7.0 else "STUCK at %s" % player.global_position])
	for high in [0.8, 1.2, 1.5, 2.2]:
		var block := StaticBody3D.new()
		block.collision_layer = Game.LAYER_WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(2, high, 1.2)
		block.add_child(shape)
		add_child(block)
		block.global_position = world.ground.on(Vector3(2, 0, 30), high / 2.0)
		player.global_position = world.ground.on(Vector3(2, 0, 31.2), 0.1)
		player.rotation.y = 0.0
		for i in 20:
			await get_tree().physics_frame
		Input.action_press("jump")
		Input.action_press("fwd")
		var top := 0.0
		for i in 120:
			await get_tree().physics_frame
			top = maxf(top, player.global_position.y)
			if i == 2:
				Input.action_release("jump")
		Input.action_release("fwd")
		print("[test] climbing %.1f m: up to %.2f, then at z %.1f (%s)" % [high, top, player.global_position.z, "over" if player.global_position.z < 29.2 else "not over"])
		block.free()
	await _head_test()
	await _new_systems_test()
	# looting
	for c in world.crates.slice(0, 4):
		c.interact(player)
	print("[test] after looting: loot=%s money=%d ammo=%s medkits=%d" % [Game.loot_text(), Game.money, Game.rounds, Game.medkits])
	# trading
	Game.money += 1000
	Items.restock()
	hud.bag.open(true)
	for id in Items.mine():
		if Items.kind(id) in ["thing", "part"]:
			hud.bag.move(id, "mine", 99)
	hud.bag.move("gun:toz", "his", 1)
	hud.bag.move("ammo:12 gauge", "his", 10)
	hud.bag.move("up:fence", "his", 1)
	var due := Items.worth(hud.bag.take, false) - Items.worth(hud.bag.give, true)
	var purse := Game.money
	hud.bag.deal()
	print("[test] a trade: paid %d (should be %d); guns %s, slots %s, shells %d, fence %d, loot %s; stock left: %s" % [purse - Game.money, due, Game.guns, Game.slots, Items.count("ammo:12 gauge"), Game.upg["fence"], Game.loot, Game.stock.keys()])
	hud.bag.move("gun:ak", "mine", 1)
	hud.bag.deal()
	print("[test] sold the rifle: guns %s, slots %s, holding %s" % [Game.guns, Game.slots, player.weapon])
	Items.give("gun:ak")
	hud.bag.equip("ak", 0)
	print("[test] got it back: slots %s, holding %s; said: %s" % [Game.slots, player.weapon, _trade_log])
	hud.bag.close()
	_trade_log.clear()
	# frame rate at the outpost in daylight and from the town
	player.global_position = Vector3(2, 0.2, 8)
	await get_tree().create_timer(4.0).timeout
	print("[test] fps at outpost (day): %d" % Engine.get_frames_per_second())
	player.global_position = Vector3(4, 0.2, -40)
	await get_tree().create_timer(4.0).timeout
	print("[test] fps on the avenue (day): %d" % Engine.get_frames_per_second())
	# night attack
	Engine.time_scale = 3.0
	Game.minutes = 20.9 * 60
	await _frames(30)
	print("[test] night=%s, npc goals: %s" % [Game.is_night(), Game.npcs.map(func(n): return n._goal)])
	var spawned: Array = []
	for i in 8:
		var a := i * TAU / 8.0
		var p := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, world.street_point())
		spawned.append(_spawn_monster(["dog", "husk"][i % 2], p))
	player.global_position = Vector3(0, 0.2, 40)  # out of the way
	var d0: Array = spawned.map(func(m): return m.global_position.length())
	for k in 6:
		await _frames(60 * 2)
		var m0 = spawned[1]
		if is_instance_valid(m0) and not m0.dead:
			print("[test]   probe %s pos=%s vel=%.1f next=%s finished=%s path_pts=%d" % [m0.kind, m0.global_position.snapped(Vector3.ONE * 0.1),
				Vector2(m0.velocity.x, m0.velocity.z).length(), m0.agent.get_next_path_position().snapped(Vector3.ONE * 0.1),
				m0.agent.is_navigation_finished(), m0.agent.get_current_navigation_path().size()])
	var alive := spawned.filter(func(m): return is_instance_valid(m) and not m.dead)
	var d1: Array = alive.map(func(m): return int(m.global_position.length()))
	for mm in alive:
		print("[test]   mutant %s at %s target=%s" % [mm.kind, mm.global_position.snapped(Vector3.ONE * 0.1), mm.target.name if mm.target else "camp"])
	print("[test] monsters start dist %s -> alive %d, dist now %s, base_hp=%d" % [d0.map(func(x): return int(x)), alive.size(), d1, Game.base_hp])
	print("[test] recent events:
" + Game.recent_events(8))
	# player shooting at a monster in front of them
	var m := _spawn_monster("husk", Vector3(0, 0.2, 30))
	m.set_physics_process(false)
	player.global_position = Vector3(0, 0.2, 40)
	player.rotation.y = 0.0
	player.cam.rotation.x = -0.03
	await _frames(5)
	var money_before := Game.money
	for i in 40:
		player._fire()
		player.fire_cd = 0.0
		await _frames(1)
		if m.dead:
			break
	print("[test] player shot husk: dead=%s money +%d (should be 0) kills=%d, bodies %d" % [m.dead, Game.money - money_before, Game.total_kills, Game.bodies.size()])
	player.global_position = m.global_position + Vector3(0, 0.2, 1.2)
	player.rotation.y = 0.0
	var parts := str(Game.loot)
	m.interact(player)
	await get_tree().create_timer(6.0).timeout
	print("[test] cut it up: loot %s -> %s, bodies %d, holding %s, free again %s" % [parts, Game.loot, Game.bodies.size(), player.weapon, player.skinning == null])
	var near := _spawn_monster("dog", player.global_position - player.global_transform.basis.z * 1.4)
	near.set_physics_process(false)
	await _frames(5)
	player.take("knife")
	player.gun.swap("knife")
	await get_tree().create_timer(1.0).timeout
	var before_: float = near.hp
	player._stab(true)
	await get_tree().create_timer(0.6).timeout
	print("[test] a stab takes %d of %d" % [before_ - near.hp, before_])
	for w in Guns.ALL:                # every gun: shoot it empty and load it again
		Items.give("gun:" + w)
		Items.give("ammo:" + str(Guns.of(w)["cal"]), 90)
		Game.slots[0] = w
		player.weapon = w
		player.gun.weapon = w
		player.gun._want = w
		player.gun._lower = 0.0
		player.reloading = 0.0
		Game.guns[w] = Guns.mag(w)
		for k in 100:
			if player.rounds() <= 0:
				break
			player.fire_cd = 0.0
			player._fire()
		var shot_: int = Guns.mag(w) - player.rounds()
		player._reload()
		var waited := 0.0
		while player.reloading > 0.0 and waited < 8.0:
			await get_tree().physics_frame
			waited += 1.0 / 60.0
		if shot_ != Guns.mag(w) or player.rounds() != Guns.mag(w):
			print("[test] BROKEN GUN %s: fired %d, loaded %d of %d" % [w, shot_, player.rounds(), Guns.mag(w)])
	print("[test] all %d guns fired and loaded; slots %s" % [Guns.ALL.size(), Game.slots])
	player.take("ak")
	# emission
	for x in Game.monsters:
		if is_instance_valid(x):
			x.queue_free()
	Game.monsters.clear()
	Engine.time_scale = 6.0
	Game.minutes = 12.9 * 60
	Game.emission_at = 13.0 * 60
	player.global_position = WorldScript.BUNKER + Vector3(0, 0.2, 0)  # inside the bunker
	_was_night = false
	while Game.emission != 2:
		await get_tree().process_frame
	await _frames(30)
	for n in Game.npcs:
		print("[test]   %s at %s goal %s nav_finished=%s" % [n.npc_name, n.global_position.snapped(Vector3.ONE * 0.1), n._goal, n.agent.is_navigation_finished()])
	print("[test] emission hit: player shelter=%d hp=%d; npc shelter: %s" % [player.shelter, player.health, Game.npcs.map(func(n): return "%s=%d" % [n.npc_name, n.shelter])])
	while Game.emission != 0:
		await get_tree().process_frame
	print("[test] emission over at %s, player hp=%d" % [Game.clock_text(), player.health])
	print("[test] in the bunker: safe=%d, gun lowered=%s" % [player.safe, player.lowered()])
	# the day's work: everyone takes jobs about the camp and gets to them
	var map2 := get_world_3d().navigation_map
	var far: Array = []
	for j in NpcScript.JOBS:
		if j[1] is Vector3:
			var path := NavigationServer3D.map_get_path(map2, Game.camp, j[1], true)
			if path.is_empty() or Vector2(path[-1].x - j[1].x, path[-1].z - j[1].z).length() > 2.5:      # (npc.gd stands at the nearest place it can)
				far.append("%s %s (nearest you can stand: %s)" % [j[0], j[1], NavigationServer3D.map_get_closest_point(map2, j[1]).snapped(Vector3.ONE * 0.1)])
	print("[test] camp jobs that can't be reached: ", far)
	var seen := {}
	for round_ in 6:
		await _frames(500)
		var l: Array = []
		for n in Game.npcs:
			if n._job >= 0:
				var what: String = NpcScript.JOBS[n._job][0] if NpcScript.JOBS[n._job][0] != "" else "fire"
				l.append("%s: %s%s" % [n.npc_name.get_slice(" ", 0), what, " (at it)" if n._at_job else " (on the way)"])
				if n._at_job:
					seen[what] = true
		print("[test] camp at %s: %s" % [Game.clock_text(), ", ".join(l)])
	print("[test] camp jobs done today: ", seen.keys())
	print("[test] done")
	Engine.time_scale = 1.0
	get_tree().quit()

# ------------------------------------------------------------------ screenshots (testing)
## Fixed cameras listed in a JSON file (see dev/views), so that shots taken
## before and after a change line up.
func _census(name: String) -> void:
	var by := {}
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	for gi in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var box := g.global_transform * g.get_aabb()
		var dist := maxf(0.0, box.get_center().distance_to(eye) - box.size.length() * 0.5)
		if g.visibility_range_end > 0.0 and dist > g.visibility_range_end + g.visibility_range_end_margin:
			continue
		var mesh: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else (g.mesh if g is MeshInstance3D else null)
		var n := mesh.get_surface_count() if mesh else 1
		var key := ""
		var p: Node = g
		while p and key == "":
			if p.has_meta("label"):
				key = str(p.get_meta("label"))
			elif p.get_parent() == world or p.get_parent() == self:
				key = p.name + (" (%s)" % p.get_script().resource_path.get_file() if p.get_script() else "")
			p = p.get_parent()
		by[key] = int(by.get(key, 0)) + n
	var keys := by.keys()
	keys.sort_custom(func(a, b): return by[a] > by[b])
	print("[census] %s: draws %d, surfaces in range %d" % [name, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), by.values().reduce(func(a, b): return a + b, 0)])
	for k in keys.slice(0, 14):
		print("[census]   %5d  %s" % [by[k], k])

func _run_views() -> void:
	DirAccess.make_dir_recursive_absolute(_shots_dir)
	Game.test_mode = true
	started = true
	hud.visible = false
	hands.visible = false
	Game.emission_at = -1.0
	while not nav_ready:
		await get_tree().process_frame
	var st: Node = load("res://dev/views.gd").new()
	st.main = self
	add_child(st)
	for sp in (world.interiors.spots if world.interiors else []):
		print("[spot] %s %s" % [sp[1], (sp[0] as Vector3).snapped(Vector3.ONE * 0.1)])
	var cam := Camera3D.new()
	cam.far = 4000.0
	add_child(cam)
	cam.current = true
	for v in JSON.parse_string(FileAccess.get_file_as_string(_views_file)):
		Game.minutes = float(v["hour"]) * 60.0
		_was_night = Game.is_night()
		for m in Game.monsters:
			m.queue_free()
		Game.monsters.clear()
		cam.current = true
		await st.stage(v)
		var top: bool = v.has("ortho")
		if v["name"] == "mutants":
			for i in 5:
				var mm := _spawn_monster(["husk", "dog", "brute", "snork", "tushkano"][i], world.ground.on(Vector3(6.2 + i * 1.6, 0, 17.4)))
				mm.set_physics_process(false)
				mm.rotation.y = PI + 0.2 + i * 0.12
		Game.emission = int(v.get("emission", 0))
		weather.change(v.get("weather", "clear"), true)
		Game.emission_t = float(v.get("emission_t", 5.0))
		if v.has("detail"):                # draw distances, to compare near and far trees
			Kit.detail = v["detail"]
			RenderingServer.global_shader_parameter_set("zone_detail", Kit.detail)
			for n in get_tree().get_nodes_in_group("kit"):
				Kit.fit_range(n)
		var at: Array = v["from"]
		player.health = 100.0
		player.gun.visible = false
		player.frozen = v.has("at") or v.has("torch")
		player.global_position = Vector3(at[0], float(at[1]) - 1.6, at[2])     # so that the place is felt as if you stood there
		hud.visible = v.has("hud")
		if v.has("hud"):
			player.rotation.y = atan2(float(at[0]) - float(v["look"][0]), float(at[2]) - float(v["look"][2]))
			radar.visible = true
		if v.has("torch"):
			player.flashlight.visible = true
			player.cam.look_at(Vector3(v["look"][0], v["look"][1], v["look"][2]))
		else:
			player.flashlight.visible = false
		if v.has("people"):                # everyone in a row, facing the camera
			for k in Game.npcs.size():
				var q = Game.npcs[k]
				q.set_physics_process(false)
				q.global_position = world.ground.on(Vector3(v["people"][0] + k * 1.15, 0, v["people"][1]))
				q.rotation.y = PI
				q.model.pose = "stand"
				q.model.walk = 0.0
		if v.has("jobs"):                  # [[who, job, spot]]: that stalker at that job of the camp's (npc.gd JOBS), the spot of the ring or 0
			for e in v["jobs"]:
				var q = Game.npcs[int(e[0])]
				var j := int(e[1])
				q._end_job()
				q._job = j
				q._taken[j] = q
				q._job_at = q.JOBS[j][1] if not q.JOBS[j][1] is String else (q.C + q.RING[int(e[2]) if e.size() > 2 else 0] if q.JOBS[j][1] == "fire" else q.home)
				q._job_face = q.JOBS[j][2] if not q.JOBS[j][1] is String else q.C
				if q._where(j) == "mate":          # the spot is then the index of the one to chat with
					q._mate = Game.npcs[int(e[2]) if e.size() > 2 else 1]
					q._job_at = q._mate.global_position + Vector3(1.3, 0, 0)
					q._job_face = q._mate.global_position
				q._job_at = world.ground.on(q._job_at)
				q._job_t = 9999.0
				q._at_job = true
				q.global_position = q._job_at
		env.fog_enabled = not top
		env.volumetric_fog_enabled = not top
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL if top else Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 70.0
		var from: Array = v["from"]
		cam.global_position = Vector3(from[0], from[1], from[2])
		if top:
			cam.size = v["ortho"]
			cam.rotation_degrees = Vector3(-90, 0, 0)
		else:
			if v.has("sun"):           # straight at the sun, wherever it is at that hour
				await get_tree().process_frame
				cam.look_at(cam.global_position + sun.global_basis.z)
			else:
				var look: Array = v["look"]
				cam.look_at(Vector3(look[0], look[1], look[2]))
		await st.settle(v, _shots_dir)
		if v.has("art"):                # the first artifact, as if just picked up: held up close in the hand
			var am = features.get("Anomalies")
			print("[views] art: anomalies %s, %d artifacts" % [am != null, am.arts.size() if am else 0])
			if v.has("pda"):
				hands.raise("pda")
			elif am and not am.arts.is_empty():
				hands.show_art(am.arts[0].pivot.get_child(0), am.GLOW[am.arts[0].id])
			await get_tree().create_timer(float(v["art"]), false).timeout
			hands._vp.get_texture().get_image().save_png(_shots_dir.path_join(str(v["name"]) + "_hands.png"))
		if not v.has("titles"):
			await _snap(_shots_dir, str(v["name"]), 0)
		if v.has("census"):             # what is drawn from here: surfaces in range, by building (or by what made them)
			_census(str(v["name"]))
		for e in v.get("jobs", []):
			var q = Game.npcs[int(e[0])]
			print("[jobs] %s %s job %d at %s wants %s pose %s walk %.2f yaw %.0f" % [v["name"], q.npc_name, q._job, q.global_position.snapped(Vector3.ONE * 0.01), q._job_at.snapped(Vector3.ONE * 0.01), q.model.pose, q.model.walk, rad_to_deg(q.rotation.y)])
		st.done(v)
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		var gpu := 0.0
		var cpu := 0.0
		for f in 20:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 20.0
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) / 20.0
		print("[perf] %-12s gpu %.1f ms  cpu %.1f ms  draws %d  tris %.2f M  vram %d MB" % [v["name"], gpu, cpu,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	print("[views] done")
	get_tree().quit()

func _run_shots() -> void:
	DirAccess.make_dir_recursive_absolute(_shots_dir)
	Game.test_mode = true
	started = true
	while not nav_ready:
		await get_tree().process_frame
	var plan := [
		["01_base_morning", 9.5 * 60, Vector3(7, 1.7, 11), Vector3(-1, 1.2, -2)],
		["02_town_noon", 11.0 * 60, Vector3(4, 1.7, -40), Vector3(-55, 6, -105)],
		["03_tower", 15.0 * 60, Vector3(30, 1.7, -60), Vector3(72, 12, -112)],
		["04_sunset", 20.3 * 60, Vector3(-30, 1.7, 10), Vector3(-135, 12, -20)],
		["05_night_gate", 23.0 * 60, Vector3(0, 1.7, -18), Vector3(0, 1.0, -40)],
		["06_emission", 13.5 * 60, Vector3(-10, 1.7, 30), Vector3(-30, 8, 100)],
		["07_interior", 14.0 * 60, Vector3(-62, 1.7, -103.5), Vector3(-70, 1.2, -112)],
		["09_npc_close", 10.0 * 60, Vector3(3.3, 1.7, 7.0), Vector3(3.3, 1.0, 2.9)],
	]
	for s in plan:
		Game.minutes = s[1]
		Game.emission = 2 if s[0] == "06_emission" else 0
		player.global_position = s[2] - Vector3(0, 1.65, 0)
		player.velocity = Vector3.ZERO
		var dir: Vector3 = (s[3] - s[2]).normalized()
		player.rotation.y = atan2(-dir.x, -dir.z)
		player.cam.rotation.x = asin(clampf(dir.y, -1, 1))
		player.flashlight.visible = s[0] == "07_interior" or s[0] == "05_night_gate"
		if s[0] == "05_night_gate":
			for i in 3:
				var m := _spawn_monster(["husk", "dog", "brute"][i], Vector3(-4 + i * 4, 0.2, -36 - i * 3))
				m.set_physics_process(false)
		if s[0] == "09_npc_close":
			var v = _npc("Vera")
			v.global_position = v.home
		_was_night = Game.is_night()
		for f in 90:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_jpg(_shots_dir.path_join(s[0] + ".jpg"), 0.88)
		print("[shots] saved ", s[0])
	# dialogue panel
	Game.minutes = 10 * 60.0
	Game.emission = 0
	player.global_position = Vector3(1.5, 0.1, 0.5)
	var bel = _npc("Major Belov")
	var d: Vector3 = bel.global_position - player.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.cam.rotation.x = -0.05
	open_dialogue(bel)
	for f in 240:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(_shots_dir.path_join("08_dialogue.jpg"), 0.88)
	print("[shots] done")
	get_tree().quit()
