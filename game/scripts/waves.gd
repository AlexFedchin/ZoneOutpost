class_name Waves
extends Node
## The night's attacks. Mutants keep coming, mostly in ones and twos, all night,
## now thicker, now thinner, mostly from one quarter until it shifts. Nothing is
## announced or counted, and there's no telling when the last of them was.

const WorldScript := preload("res://scripts/world.gd")

signal came(kinds: Array, where: String)
signal coming(dir: Vector3)      # a group is about to appear, that way from the camp (a distant call)

const SIDES := [["north", Vector3(0, 0, -1)], ["north-east", Vector3(0.7, 0, -0.7)], ["east", Vector3(1, 0, 0)], ["south-east", Vector3(0.7, 0, 0.7)],
	["south", Vector3(0, 0, 1)], ["south-west", Vector3(-0.7, 0, 0.7)], ["west", Vector3(-1, 0, 0)], ["north-west", Vector3(-0.7, 0, -0.7)]]
const COST := {"tushkano": 1, "dog": 2, "husk": 2, "snork": 3, "brute": 7, "bloodsucker": 14}
const GROUPS := [["dog"], ["dog"], ["husk"], ["husk"], ["snork"], ["tushkano"], ["tushkano", "tushkano"], ["dog", "dog"], ["husk", "dog"], ["husk", "husk"], ["snork", "tushkano"],
	["dog", "dog", "tushkano"]]
# what special nights send
const PACK := [["dog"], ["dog", "dog"], ["dog", "dog"], ["dog", "dog", "dog"]]
const HORDE := [["husk", "husk"], ["tushkano", "tushkano", "tushkano"], ["husk", "tushkano", "tushkano"], ["husk"], ["tushkano", "tushkano"], ["husk", "husk", "tushkano"]]
const FOG := [["husk"], ["husk", "husk"], ["husk", "dog"], ["husk", "husk", "dog"]]
const MULT := {"": 1.0, "pack": 1.3, "horde": 1.5, "fog": 1.0, "siege": 1.8}
const ANNOUNCE := {
	"pack": "Dogs howling all over the forest. A pack's coming, keep your backs covered.",
	"horde": "Husks and rats on the highway, both ends. A horde. Hold the fence.",
	"fog": "Thick fog's rolling in. You won't see them till they're at the wire. Brutes in there too, I'd bet.",
	"siege": "This is it. Everything they've got, and something worse in the dark. Nobody sleeps tonight.",
}
const BOSS := "Bloodsucker! Watch for a shimmer in the air, don't let it near!"
const FROM := 21.0 * 60.0        # they come from this time...
const TO := 28.3 * 60.0          # ...to this (4:18)
const MOST := 11                 # at once

var main: Node3D
var pack: Array = []             # tonight's
var spent := -1.0                # strength sent so far tonight (-1: not known yet)
var _brutes := 0
var _next: Array = []            # the group that comes next
var _wait := 0.0                 # seconds it waits at least
var _side := 0
var _sway := 0.0                 # tonight's rhythm
var _quiet := 0.0
var _boss := false               # the bloodsucker comes tonight...
var _boss_sent := false          # ...and has come
var _origin := Vector3.INF       # where the group that is announced will appear
var _origin_side := ""
var _hold := 0.0                 # seconds until it does
var _cost := 0.0

func _ready() -> void:
	Game.dawn.connect(_on_dawn)

func _on_dawn() -> void:
	Game.night_kind = ""
	Game.mist_override = -1.0
	_boss = false
	_origin = Vector3.INF

## Which night it is: after midnight the calendar is a day ahead.
func night() -> int:
	return maxi(1, Game.day - (1 if Game.minutes < 720.0 else 0))

## How strong the whole night is: more every night.
func budget() -> float:
	var n := mini(2 + night(), 6)
	return (n * (4 + night() * 2) + n * (n + 1) / 2.0) * MULT.get(Game.night_kind, 1.0) * Settings.many_k()

## How much of the night is over, 0 to 1.
func _gone() -> float:
	var m := Game.minutes + (1440.0 if Game.minutes < 720.0 else 0.0)
	return clampf((m - FROM) / (TO - FROM), 0.0, 1.0)

## How much of it should have come by now: steadily, but with ebbs and surges.
func _due() -> float:
	var p := _gone()
	return budget() * clampf(p + 0.035 * (sin(p * TAU * 3.0 + _sway) - sin(_sway)) * (1.0 - p), 0.0, 1.0)

## `force`: a kind of night, for tests.
func dusk(force := "") -> void:
	pack.clear()
	spent = 0.0
	_brutes = 0
	_next = []
	_origin = Vector3.INF
	_boss_sent = false
	_side = randi() % SIDES.size()
	_sway = randf() * TAU
	var kind := force
	if kind == "":
		if Game.story.get("siege_tonight", false):
			kind = "siege"
		elif night() >= 2 and randf() < 0.35:
			kind = ["pack", "horde", "fog"].pick_random()
	Game.night_kind = kind
	Game.mist_override = 1.0 if kind == "fog" else -1.0
	_boss = kind == "siege" or (night() >= 5 and randf() < 0.1)
	if kind != "":
		var bel = main._npc("Major Belov")
		if bel and bel.alive:
			bel.speak(ANNOUNCE[kind], true, true)

func alive() -> Array:
	return pack.filter(func(m): return is_instance_valid(m) and not m.dead and not m.fleeing)

func tick(delta: float) -> void:
	if not Game.is_night():
		return
	var p := _gone()
	if p <= 0.0 or p >= 1.0:
		return
	if spent < 0.0:              # the game was loaded in the middle of the night
		spent = _due()
		_boss = Game.night_kind == "siege"
		_boss_sent = p > 0.6
		if Game.night_kind == "fog":
			Game.mist_override = 1.0
	_wait -= delta * Game.time_scale
	_quiet -= delta
	if _origin != Vector3.INF:             # announced: it comes when the call has died away
		_hold -= delta
		if _hold <= 0.0:
			_spawn()
		return
	if _wait > 0.0:
		return
	var cost := 0.0
	if _boss and not _boss_sent and p > 0.55 and not "bloodsucker" in _next:
		_next = ["bloodsucker"]
	if _next.is_empty():
		if night() >= 2 and _brutes < _brute_cap() and p > 0.5 + 0.25 * _brutes:
			_next = ["brute"]
		else:
			_next = (_groups().pick_random() as Array).duplicate()
	for k in _next:
		cost += COST[k]
	if "bloodsucker" in _next or (_due() - spent >= cost and alive().size() + _next.size() <= MOST):
		_announce(cost)

## What this night sends.
func _groups() -> Array:
	match Game.night_kind:
		"pack": return PACK
		"horde": return HORDE
		"fog": return FOG
	return GROUPS

func _brute_cap() -> int:
	match Game.night_kind:
		"pack", "horde": return 0
		"fog": return 3
		"siege": return 2
	return 1 if night() < 5 else 2

## Where from: the highway's two ends on a horde night, one side on a pack night.
func _find_origin() -> Vector3:
	var map := main.get_world_3d().navigation_map
	var kind := Game.night_kind
	var pl := Game.player.global_position
	for attempt in 12:
		var side := _side
		var want: Vector3
		if kind == "horde" and attempt < 8:
			var z := 150.0 * (1.0 if randf() < 0.5 else -1.0)
			want = Vector3(WorldScript.ROAD_X + randf_range(-4.0, 4.0), 0, z)
			side = 4 if z > 0.0 else 0
			_origin_side = "south" if z > 0.0 else "north"
		else:
			# mostly from where the last ones came, or next to it; on a pack night only from there
			side = posmod(_side + randi_range(-1, 1), SIDES.size()) if attempt < 6 and randf() < 0.65 and kind != "pack" else (_side if kind == "pack" else randi() % SIDES.size())
			want = Game.camp + (SIDES[side][1] as Vector3).rotated(Vector3.UP, randf_range(-0.25, 0.25)) * randf_range(78.0, 104.0)
			_origin_side = SIDES[side][0]
		var p := NavigationServer3D.map_get_closest_point(map, want)
		var path := NavigationServer3D.map_get_path(map, p, Game.camp, true)
		if path.is_empty() or path[-1].distance_to(Game.camp) > 6.0 or p.distance_to(pl) < 45.0:
			continue
		if kind != "horde":
			_side = side
		return p
	return Vector3.INF

## The next group is ready: let the audio call from its side, and send it in 4 to 6 s.
func _announce(cost: float) -> void:
	_origin = _find_origin()
	if _origin == Vector3.INF:
		_wait = 3.0
		return
	_cost = cost
	_hold = randf_range(4.0, 6.0)
	var dir := _origin - Game.camp
	dir.y = 0.0
	coming.emit(dir.normalized())

func _spawn() -> void:
	var map := main.get_world_3d().navigation_map
	var origin := _origin
	var cost := _cost
	_origin = Vector3.INF
	pack = alive()
	for k in _next:
		var at := NavigationServer3D.map_get_closest_point(map, origin + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7)))
		pack.append(main._spawn_monster(k, at))
	spent += cost
	if "brute" in _next:
		_brutes += 1
	if "bloodsucker" in _next:
		_boss_sent = true
		spent -= cost                      # the boss comes on top of the night's strength
		var bel = main._npc("Major Belov")
		if bel and bel.alive:
			bel.speak(BOSS, true, true)
	if _quiet <= 0.0 and ("brute" in _next or randf() < 0.45):
		_quiet = randf_range(15.0, 40.0)
		_roar(origin, randi_range(1, 2), 4.0)
	Blackbox.note("mutants", {"from": _origin_side, "kinds": _next, "state": Blackbox.state()})
	came.emit(_next, _origin_side)
	_next = []
	_wait = randf_range(1.5, 7.0)

func _roar(at: Vector3, n: int, db: float) -> void:
	for i in n:
		Sfx.at("roar", at + Vector3(randf_range(-6, 6), 2, randf_range(-6, 6)), db, 48.0, 0.14, 0.85)
		if i == 0:
			Sfx.at("horde", at + Vector3(0, 2, 0), db, 40.0)
		await get_tree().create_timer(randf_range(0.5, 1.1), false).timeout

# ------------------------------------------------------------ test
## `--featuretest=Waves`: the special nights, the bloodsucker, a guard, a fallen stalker.
func selftest() -> void:
	Game.test_mode = true
	while "nav_ready" in main and not main.nav_ready:
		await get_tree().process_frame
	var day0 := Game.day
	var minutes0 := Game.minutes
	var story0: Dictionary = Game.story.duplicate()
	var map := main.get_world_3d().navigation_map
	var pl: Vector3 = Game.player.global_position
	# the four kinds of night, each run through at speed
	for kind in ["pack", "horde", "fog", "siege"]:
		Game.day = 6
		Game.story["siege_tonight"] = kind == "siege"
		Game.minutes = 21.0 * 60.0 + 1.0
		var got := {}
		var sides := {}
		var calls := [0, 0.0]
		var on_came := func(kinds: Array, where: String) -> void:
			for k in kinds:
				got[k] = int(got.get(k, 0)) + 1
			sides[where] = true
		var on_coming := func(dir: Vector3) -> void:
			calls[0] += 1
			calls[1] = dir.length()
		came.connect(on_came)
		coming.connect(on_coming)
		dusk() if kind == "siege" else dusk(kind)
		print("[waves] night %d is %s, mist %s, budget %d, bloodsucker %s" % [night(), Game.night_kind, Game.mist_override, budget(), _boss])
		for i in 420:
			Game.minutes = 21.0 * 60.0 + 1.0 + i * 1.0
			tick(0.4)
			await get_tree().physics_frame
			if i % 40 == 39:          # they are only here to be counted
				for m in Game.monsters.duplicate():
					if is_instance_valid(m):
						m.queue_free()
				Game.monsters.clear()
				pack.clear()
		print("[waves] %s: sent %s from %s; %d calls ahead (dir length %.1f)" % [kind, got, sides.keys(), calls[0], calls[1]])
		came.disconnect(on_came)
		coming.disconnect(on_coming)
		for m in Game.monsters.duplicate():
			if is_instance_valid(m):
				m.queue_free()
		Game.monsters.clear()
		_on_dawn()
		print("[waves] after dawn: kind '%s', mist %s" % [Game.night_kind, Game.mist_override])
	Game.story = story0
	Game.day = day0
	# the bloodsucker
	Game.minutes = 23.0 * 60.0
	var b = main._spawn_monster("bloodsucker", NavigationServer3D.map_get_closest_point(map, pl + Vector3(70, 0, 0)))
	var kills := [0]
	var on_kill := func(_m: Node3D, _by: bool) -> void:
		kills[0] += 1
	Game.killed.connect(on_kill)
	var clips: Dictionary = b.rig.motion.kit["clips"]
	print("[waves] bloodsucker: hp %d, speed %.1f, rig %s, %d clips, has scratch %s" % [b.hp, b.speed, b.rig.kind, clips.size(), b.rig.motion.has("zombie-scratch")])
	var hp0: float = Game.player.health
	for i in 100:
		await get_tree().physics_frame
	print("[waves] bloodsucker stalking at %.1f m: cloak %.2f, clip %s" % [b.global_position.distance_to(pl), b.cloak, b.rig.motion.clip])
	b.global_position = pl + Vector3(2.0, 0, 0)
	b._reveal = 0.0
	for i in 90:
		await get_tree().physics_frame
	print("[waves] bloodsucker at %.1f m: cloak %.2f, my health %d -> %d" % [b.global_position.distance_to(pl), b.cloak, hp0, Game.player.health])
	b.hit(5000.0, Game.player, b.global_position + Vector3(0, 1.0, 0), Vector3.FORWARD)
	print("[waves] bloodsucker dead %s, killed signal %d, cut up: %s" % [b.dead, kills[0], b.prompt()])
	b.skinned()
	print("[waves] bloodsucker cut: nothing left %s (drops %s)" % [not b.left, Items.DROPS["bloodsucker"]])
	Game.killed.disconnect(on_kill)
	# a guard in a daytime lair
	Game.minutes = 12.0 * 60.0
	var at := NavigationServer3D.map_get_closest_point(map, Game.camp + Vector3(-70, 0, 10))
	var g = main._spawn_monster("husk", at)
	g.guard(at, 5.0)
	var far := 0.0
	for i in 360:
		await get_tree().physics_frame
		far = maxf(far, g.global_position.distance_to(at))
	print("[waves] guard: strayed at most %.1f m of 5, still guarding %s, target %s" % [far, g.guarding(), g.target])
	g.fleeing = true
	await get_tree().physics_frame
	print("[waves] guard at dawn flees: %s" % g.fleeing)
	g.hit(1.0, Game.player, g.global_position + Vector3(0, 1, 0), Vector3.FORWARD)
	print("[waves] guard shot: guarding %s" % g.guarding())
	g.queue_free()
	Game.monsters.erase(g)
	# nobody outside: they go for the bunker door, and once it is down, for whoever is inside
	Game.minutes = 23.0 * 60.0
	var keep_pos: Vector3 = Game.player.global_position
	Game.player.global_position = WorldScript.BUNKER + Vector3(0, 0.2, 0)
	var out_cold: Array = []
	for n in Game.npcs:
		if not n.is_trader and not n.downed:
			n.downed = true                 # (not a target while down)
			out_cold.append(n)
	var hp_door := Game.base_hp
	var at_door = main._spawn_monster("husk", NavigationServer3D.map_get_closest_point(map, WorldScript.BUNKER_DOOR + Vector3(9, 0, 3)))
	for i in 600:
		await get_tree().physics_frame
	print("[waves] door: husk at %.1f m from it, target %s, door %d -> %d" % [at_door.global_position.distance_to(WorldScript.BUNKER_DOOR), at_door.target, hp_door, Game.base_hp])
	Game.base_hp = 0.0
	at_door._retarget = 0.0
	for i in 5:
		await get_tree().physics_frame
	var who: String = "the player" if at_door.target == Game.player else str(at_door.target.get("npc_name") if at_door.target else "nobody")
	print("[waves] door down: open %s, husk goes for %s" % [at_door.door_down(), who])
	at_door.queue_free()
	Game.monsters.erase(at_door)
	Game.base_hp = hp_door
	for n in out_cold:
		n.downed = false
	# where they got stuck in the night sims: by the west corner past the north gate, and in the Khrushchyovka
	for e in [["husk", Vector3(-44.4, 0, -14.3)], ["dog", Vector3(-85.3, 0, 8.4)], ["dog", Vector3(-85.3, 0, -1.2)]]:
		var sm = main._spawn_monster(e[0], e[1])
		var p0: Vector3 = sm.global_position
		for i in 600:
			await get_tree().physics_frame
		var path := NavigationServer3D.map_get_path(map, p0, sm._goal, true)
		print("[waves] stuck spot %s %s: moved %.1f m in 10 s, now %s; path from there %s" % [e[0], p0.snapped(Vector3.ONE * 0.1), sm.global_position.distance_to(p0),
			sm.global_position.snapped(Vector3.ONE * 0.1), Array(path.slice(0, 4)).map(func(q): return q.snapped(Vector3.ONE * 0.1))])
		sm.queue_free()
		Game.monsters.erase(sm)
	Game.player.global_position = keep_pos
	# a stalker who falls, and Vera who gets them up
	var vera = main._npc("Vera")
	var tolik = null
	for n in Game.npcs:
		if n != vera and not n.is_trader:
			tolik = n
			break
	var downs := [0]
	var on_down := func(_n: Node3D) -> void:
		downs[0] += 1
	Game.stalker_down.connect(on_down)
	Game.test_mode = false                  # stalkers can't be hurt in tests
	vera.hurt(9999.0, "the test")
	Game.test_mode = true
	print("[waves] Vera down %s (alive %s), prompt '%s'" % [vera.downed, vera.alive, vera.prompt()])
	Game.medkits = 1
	vera.interact(Game.player)
	print("[waves] medkit used: Vera up %s, medkits %d, hp %d" % [not vera.downed, Game.medkits, vera.hp])
	await get_tree().create_timer(2.0).timeout
	tolik.global_position = NavigationServer3D.map_get_closest_point(map, vera.global_position + Vector3(7, 0, 0))
	Game.test_mode = false
	tolik.hurt(9999.0, "the test")
	Game.test_mode = true
	print("[waves] %s down %s (alive %s), signals %d" % [tolik.npc_name, tolik.downed, tolik.alive, downs[0]])
	var t := 0
	while tolik.downed and t < 2400:
		Game.minutes = 10.0 * 60.0
		await get_tree().physics_frame
		t += 1
	print("[waves] by day Vera got %s up after %.1f s: up %s, hp %d" % [tolik.npc_name, t / 60.0, not tolik.downed, tolik.hp])
	Game.test_mode = false
	Game.minutes = 22.0 * 60.0
	tolik.hurt(9999.0, "the test")
	Game.minutes = 10.0 * 60.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	Game.minutes = 21.5 * 60.0
	await get_tree().physics_frame
	Game.test_mode = true
	print("[waves] still down at dusk: %s alive %s" % [tolik.npc_name, tolik.alive])
	Game.stalker_down.disconnect(on_down)
	Game.minutes = minutes0
