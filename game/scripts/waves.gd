class_name Waves
extends Node
## The night's attacks: a few small packs, each from one side, each announced
## by its own roaring and over the radio, with a breather in between.

signal started(number: int, of: int, where: String)
signal beaten(number: int, of: int)

const SIDES := [["north", Vector3(0, 0, -1)], ["north-east", Vector3(0.7, 0, -0.7)], ["east", Vector3(1, 0, 0)], ["south-east", Vector3(0.7, 0, 0.7)],
	["south", Vector3(0, 0, 1)], ["south-west", Vector3(-0.7, 0, 0.7)], ["west", Vector3(-1, 0, 0)], ["north-west", Vector3(-0.7, 0, -0.7)]]
const COST := {"tushkano": 1, "dog": 2, "husk": 2, "snork": 3, "brute": 7}
const PACKS := [["dog", "dog", "tushkano"], ["husk", "husk", "dog"], ["snork", "tushkano", "dog"], ["tushkano", "tushkano", "tushkano", "dog"], ["husk", "snork"]]
const PATIENCE := 80.0           # or this long after it began, if some of it is still about

var number := 0                  # tonight
var pack: Array = []             # this wave
var _t := 15.0                   # seconds until the next one
var _since := 0.0
var _fighting := false
var _charged := false
var _last_side := -1
var main: Node3D

func total() -> int:
	return mini(2 + night(), 6)

## Which night it is: after midnight the calendar is a day ahead.
func night() -> int:
	return maxi(1, Game.day - (1 if Game.minutes < 720.0 else 0))

## Seconds between one wave's end and the next one's start.
func rest() -> float:
	return clampf(260.0 / total() - 45.0, 10.0, 32.0)

func dusk() -> void:
	number = 0
	pack.clear()
	_fighting = false
	_t = 18.0

func alive() -> Array:
	return pack.filter(func(m): return is_instance_valid(m) and not m.dead and not m.fleeing)

func tick(delta: float) -> void:
	var left := alive()
	if _fighting:
		_since += delta
		if left.is_empty():
			_fighting = false
			_t = rest()
			Blackbox.note("wave_end", {"n": number, "took": snappedf(_since, 0.1), "state": Blackbox.state()})
			beaten.emit(number, total())
		elif not _charged:
			for m in left:
				if m.global_position.distance_to(Game.camp) < 42.0:
					_charged = true
					_roar(m.global_position, 2, 4.0)
					break
	if not Game.is_night():
		return
	var h := Game.minutes / 60.0
	if h > 4.6 and h < 21.0 or number >= total():
		return
	_t -= delta * Game.time_scale
	if _t <= 0.0 and (not _fighting or _since > PATIENCE):
		_spawn()

func _spawn() -> void:
	var map := main.get_world_3d().navigation_map
	var origin := Vector3.INF
	var name_ := ""
	for attempt in 12:
		var i := randi() % SIDES.size()
		if i == _last_side:
			continue
		var p := NavigationServer3D.map_get_closest_point(map, Game.camp + (SIDES[i][1] as Vector3).rotated(Vector3.UP, randf_range(-0.25, 0.25)) * randf_range(82.0, 100.0))
		var path := NavigationServer3D.map_get_path(map, p, Game.camp, true)
		if path.is_empty() or path[-1].distance_to(Game.camp) > 6.0 or p.distance_to(Game.player.global_position) < 45.0:
			continue
		origin = p
		name_ = SIDES[i][0]
		_last_side = i
		break
	if origin == Vector3.INF:
		_t = 3.0
		return
	number += 1
	_fighting = true
	_charged = false
	_since = 0.0
	_t = rest()
	# what comes: stronger every night, and as the night goes on
	var budget := 4 + night() * 2 + number
	var kinds := []
	if night() >= 2 and number == total():
		kinds.append("brute")
		budget -= 5
	var choice: Array = PACKS[randi() % PACKS.size()]
	var i2 := 0
	while budget > 0 and kinds.size() < 10:
		var k: String = choice[i2 % choice.size()]
		kinds.append(k)
		budget -= int(COST[k])
		i2 += 1
	for k in kinds:
		var at := NavigationServer3D.map_get_closest_point(map, origin + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)))
		pack.append(main._spawn_monster(k, at))
	_roar(origin, 4, 8.0)
	Blackbox.note("wave", {"n": number, "of": total(), "from": name_, "kinds": kinds, "state": Blackbox.state()})
	started.emit(number, total(), name_)

func _roar(at: Vector3, n: int, db: float) -> void:
	for i in n:
		Sfx.at("roar", at + Vector3(randf_range(-6, 6), 2, randf_range(-6, 6)), db, 48.0, 0.14, 0.85)
		if i == 0:
			Sfx.at("horde", at + Vector3(0, 2, 0), db, 40.0)
		await get_tree().create_timer(randf_range(0.5, 1.1), false).timeout
