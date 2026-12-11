extends Node
## The metal locker in the bunker, next to Kuzmich's counter. E opens the bag in
## stash mode: your things on one side, the locker's on the other. What lies in
## it is Game.stash (saved with the rest). It is not on you, so artifacts in
## there don't irradiate you.

const WorldScript := preload("res://scripts/world.gd")
const SPOT := Vector3(-24.4, -3.95, 5.45)      # against the south wall, past the end of the counter

var main: Node
var locker: Locker

func ready_world() -> void:
	var it := Kit.item("locker", {"size": 1.85, "axis": "y", "dirt": 0.5, "moss": 0.0, "tint": Color(0.72, 0.84, 0.74)})
	var size := Vector3(0.7, 1.85, 0.8)
	locker = Locker.new()
	locker.stash = self
	locker.collision_layer = Game.LAYER_WORLD
	locker.collision_mask = 0
	add_child(locker)
	if it["ok"]:
		size = it["size"]
		for p in it["parts"]:
			var mi := MeshInstance3D.new()
			mi.mesh = p[0]
			mi.transform = p[1]
			locker.add_child(mi)
		locker.position = SPOT
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = Game.flat(Color(0.28, 0.33, 0.28), 0.6)
		mi.position.y = size.y * 0.5
		locker.add_child(mi)
		locker.position = SPOT
	locker.rotation_degrees.y = 180.0              # the door faces the room
	locker.position.z = 6.0 - size.z * 0.5 - 0.02   # its back against the wall
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position.y = size.y * 0.5
	locker.add_child(cs)
	var tag := Label3D.new()
	tag.text = "STASH"
	tag.pixel_size = 0.0035
	tag.font_size = 48
	tag.modulate = Color(1.0, 0.76, 0.33)
	tag.outline_size = 0
	tag.position = Vector3(0, 1.55, size.z * 0.5 + 0.02)    # (the locker faces +Z in its own frame)
	locker.add_child(tag)

## Open the locker.
func open() -> void:
	var p = Game.player
	if p == null or p.dead or p.frozen or main.hud.bag.is_open():
		return
	p.frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.hud.bag.open(false, true)

class Locker extends StaticBody3D:
	var stash: Node
	func prompt() -> String:
		return "Open the stash"
	func interact(_player) -> void:
		stash.open()

# ------------------------------------------------------------ test
func selftest() -> void:
	var player = Game.player
	var bag: Bag = main.hud.bag
	var keep := {"guns": Game.guns.duplicate(), "slots": Game.slots.duplicate(), "rounds": Game.rounds.duplicate(), "loot": Game.loot.duplicate(),
		"medkits": Game.medkits, "stash": Game.stash.duplicate(), "found": Game.artifacts_found}
	Game.stash = {}
	Game.loot = {}
	print("[test] stash: locker at %s, prompt '%s', %.1f m from the counter" % [locker.global_position, locker.prompt(), locker.global_position.distance_to(WorldScript.TRADER)])
	locker.interact(player)
	print("[test] E opens the bag in stash mode: open %s, stashing %s, trading %s, you frozen %s" % [bag.is_open(), bag.stashing, bag.trading, player.frozen])
	# a gun both ways
	Items.give("gun:akm")
	var slots_before: Array = Game.slots.duplicate()
	bag.move("gun:akm", "mine", 1)
	print("[test] gun into the stash: carried %s, stash %s, slots %s" % [Game.guns.has("akm"), Game.stash, Game.slots])
	bag.move("gun:akm", "his", 1)
	print("[test] gun back out: carried %s, stash %s (slots were %s)" % [Game.guns.has("akm"), Game.stash, slots_before])
	# rounds: one box, then all
	Items.give("ammo:5.45x39", 90)
	var rounds0 := Items.count("ammo:5.45x39")
	bag.move("ammo:5.45x39", "mine", 30)
	var one: int = Game.stash.get("ammo:5.45x39", 0)
	bag.move("ammo:5.45x39", "mine", 9999)
	print("[test] rounds: a box moved %d, then all: stash %d, left on you %d (had %d)" % [one, Game.stash.get("ammo:5.45x39", 0), Items.count("ammo:5.45x39"), rounds0])
	bag.move("ammo:5.45x39", "his", 9999)
	# a quest item is refused
	Items.give("q:notebook")
	bag.move("q:notebook", "mine", 1)
	print("[test] quest item: in the stash %s, still on you %d" % [Game.stash.has("q:notebook"), Items.count("q:notebook")])
	# artifacts: off you, off your dose
	Items.give("art:cyan")
	var found := Game.artifacts_found
	var dose := Items.art_rad()
	bag.move("art:cyan", "mine", 1)
	var dose_in := Items.art_rad()
	bag.move("art:cyan", "his", 1)
	print("[test] artifact: dose %.3f carrying, %.3f in the stash; found count %d -> %d" % [dose, dose_in, found, Game.artifacts_found])
	bag.move("art:cyan", "mine", 1)
	# weight
	var kg := Items.carried()
	Items.give("brute heart", 12)
	print("[test] weight: %.1f kg before, %.1f with a dozen hearts (limit %d), room for 5 more hearts: %d" % [kg, Items.carried(), int(Items.CARRY_MAX), Bag.room("brute heart", 5)])
	Items.give("brute heart", -3)
	Game.stash["brute heart"] = 5
	bag.move("brute heart", "his", 5)
	print("[test] out of the stash only what fits: stash %d, carried %.1f kg" % [Game.stash.get("brute heart", 0), Items.carried()])
	bag._fill()
	var label: Label = bag._labels["kg"]
	print("[test] the bag says '%s'" % label.text)
	bag.close()
	Game.loot.erase("brute heart")
	Game.stash.erase("brute heart")
	# a crate stops at 60 kg
	Game.loot["scrap copper"] = int((Items.CARRY_MAX - 1.0 - Items.carried()) / 1.5)
	var crate = StaticBody3D.new()
	crate.set_script(load("res://scripts/crate.gd"))
	main.add_child(crate)
	crate.contents = [{"kind": "item", "name": "scrap copper"}, {"kind": "item", "name": "scrap copper"}, {"kind": "money", "n": 50}]
	var money := Game.money
	var before := Items.carried()
	crate.interact(player)
	print("[test] crate at %.1f kg: now %.1f kg, %d left in it, searched %s, money +%d" % [before, Items.carried(), crate.contents.size(), crate.searched, Game.money - money])
	crate.queue_free()
	# trading: story things are not for sale, things for the outpost are buy-only
	Items.give("q:notes")
	Items.restock()
	bag.open(true)
	var mine: Dictionary = bag._piles("mine")
	var his: Dictionary = bag._piles("his")
	var defs := []
	for id in his:
		if id.begins_with("def:") or id.begins_with("up:"):
			defs.append(id)
	print("[test] trade: quest items offered %s; def/up on his side %s; on yours %s" % [mine.has("q:notes"), defs, mine.keys().any(func(id: String) -> bool: return id.begins_with("def:") or id.begins_with("up:"))])
	bag.close()
	# the save
	Game.stash = {"gun:toz": 1, "ammo:9x18": 32, "art:thorns": 2}
	var d: Dictionary = JSON.parse_string(JSON.stringify(Game.save_state()))
	Game.stash = {}
	Game.load_state(d)
	print("[test] stash through a save: %s" % Game.stash)
	# put it all back
	Game.guns = keep["guns"]
	Game.slots = keep["slots"]
	Game.rounds = keep["rounds"]
	Game.loot = keep["loot"]
	Game.medkits = keep["medkits"]
	Game.stash = keep["stash"]
	Game.artifacts_found = keep["found"]
	player.recheck()
