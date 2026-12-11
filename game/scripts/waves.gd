class_name Waves
extends Node
## The night's attacks. Mutants keep coming, mostly in ones and twos, all night,
## now thicker, now thinner, mostly from one quarter until it shifts. Nothing is
## announced or counted, and there's no telling when the last of them was.

signal came(kinds: Array, where: String)

const SIDES := [["north", Vector3(0, 0, -1)], ["north-east", Vector3(0.7, 0, -0.7)], ["east", Vector3(1, 0, 0)], ["south-east", Vector3(0.7, 0, 0.7)],
	["south", Vector3(0, 0, 1)], ["south-west", Vector3(-0.7, 0, 0.7)], ["west", Vector3(-1, 0, 0)], ["north-west", Vector3(-0.7, 0, -0.7)]]
const COST := {"tushkano": 1, "dog": 2, "husk": 2, "snork": 3, "brute": 7}
const GROUPS := [["dog"], ["dog"], ["husk"], ["husk"], ["snork"], ["tushkano"], ["tushkano", "tushkano"], ["dog", "dog"], ["husk", "dog"], ["husk", "husk"], ["snork", "tushkano"],
	["dog", "dog", "tushkano"]]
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

## Which night it is: after midnight the calendar is a day ahead.
func night() -> int:
	return maxi(1, Game.day - (1 if Game.minutes < 720.0 else 0))

## How strong the whole night is: more every night.
func budget() -> float:
	var n := mini(2 + night(), 6)
	return n * (4 + night() * 2) + n * (n + 1) / 2.0

## How much of the night is over, 0 to 1.
func _gone() -> float:
	var m := Game.minutes + (1440.0 if Game.minutes < 720.0 else 0.0)
	return clampf((m - FROM) / (TO - FROM), 0.0, 1.0)

## How much of it should have come by now: steadily, but with ebbs and surges.
func _due() -> float:
	var p := _gone()
	return budget() * clampf(p + 0.035 * (sin(p * TAU * 3.0 + _sway) - sin(_sway)) * (1.0 - p), 0.0, 1.0)

func dusk() -> void:
	pack.clear()
	spent = 0.0
	_brutes = 0
	_next = []
	_side = randi() % SIDES.size()
	_sway = randf() * TAU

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
	_wait -= delta * Game.time_scale
	_quiet -= delta
	if _wait > 0.0:
		return
	if _next.is_empty():
		if night() >= 2 and _brutes < (1 if night() < 5 else 2) and p > 0.5 + 0.25 * _brutes:
			_next = ["brute"]
		else:
			_next = (GROUPS.pick_random() as Array).duplicate()
	var cost := 0.0
	for k in _next:
		cost += COST[k]
	if _due() - spent >= cost and alive().size() + _next.size() <= MOST:
		_spawn(cost)

func _spawn(cost: float) -> void:
	var map := main.get_world_3d().navigation_map
	var origin := Vector3.INF
	var side := _side
	for attempt in 12:
		# mostly from where the last ones came, or next to it
		side = posmod(_side + randi_range(-1, 1), SIDES.size()) if attempt < 6 and randf() < 0.65 else randi() % SIDES.size()
		var p := NavigationServer3D.map_get_closest_point(map, Game.camp + (SIDES[side][1] as Vector3).rotated(Vector3.UP, randf_range(-0.25, 0.25)) * randf_range(78.0, 104.0))
		var path := NavigationServer3D.map_get_path(map, p, Game.camp, true)
		if path.is_empty() or path[-1].distance_to(Game.camp) > 6.0 or p.distance_to(Game.player.global_position) < 45.0:
			continue
		origin = p
		break
	if origin == Vector3.INF:
		_wait = 3.0
		return
	_side = side
	pack = alive()
	for k in _next:
		var at := NavigationServer3D.map_get_closest_point(map, origin + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7)))
		pack.append(main._spawn_monster(k, at))
	spent += cost
	if "brute" in _next:
		_brutes += 1
	if _quiet <= 0.0 and ("brute" in _next or randf() < 0.45):
		_quiet = randf_range(15.0, 40.0)
		_roar(origin, randi_range(1, 2), 4.0)
	Blackbox.note("mutants", {"from": SIDES[side][0], "kinds": _next, "state": Blackbox.state()})
	came.emit(_next, SIDES[side][0])
	_next = []
	_wait = randf_range(1.5, 7.0)

func _roar(at: Vector3, n: int, db: float) -> void:
	for i in n:
		Sfx.at("roar", at + Vector3(randf_range(-6, 6), 2, randf_range(-6, 6)), db, 48.0, 0.14, 0.85)
		if i == 0:
			Sfx.at("horde", at + Vector3(0, 2, 0), db, 40.0)
		await get_tree().create_timer(randf_range(0.5, 1.1), false).timeout
