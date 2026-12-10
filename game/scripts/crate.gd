extends StaticBody3D
## A loot crate inside a building, or a piece of furniture to go through.
## Press E to search it; refills some mornings.

var what := "crate"
var where := ""
var contents: Array = []     # [{"kind": "item"/"money"/"ammo"/"medkit", ...}]
var searched := false

func refill(first := false) -> void:
	if not first and not searched:
		return
	if not first and randf() < 0.4:
		return
	searched = false
	contents.clear()
	var n := randi_range(1, 3) if what == "crate" else randi_range(0, 2)     # people went through the furniture before you
	for i in n:
		var r := randf()
		if r < 0.25:
			contents.append({"kind": "ammo", "n": randi_range(10, 30)} if randf() < 0.65 else {"kind": "pm_ammo", "n": randi_range(8, 16)})
		elif r < 0.37:
			contents.append({"kind": "medkit", "n": 1})
		elif r < 0.55:
			contents.append({"kind": "money", "n": randi_range(3, 12) * 10})
		else:
			var items := Game.LOOT.keys()
			var pick: String = items[randi() % (items.size() - 1)]  # crystal is rare
			if randf() < 0.06:
				pick = "anomalous crystal"
			contents.append({"kind": "item", "name": pick})

func prompt() -> String:
	return "Searched" if searched else "Search the " + what

func interact(_player) -> void:
	if searched:
		Sfx.at("crate_empty", global_position, -2.0, 3.0)
		Game.notify.emit("Empty.")
		return
	searched = true
	Sfx.at("crate_open", global_position, 0.0, 3.0)
	Sfx.later(0.7, "crate_rummage", -5.0)
	var wait := 1.5
	for c in contents:
		Sfx.later(wait, {"ammo": "get_ammo", "pm_ammo": "get_ammo", "medkit": "bag_zip", "money": "get_money"}.get(c["kind"], "get_item"), -5.0)
		wait += 0.55
	if contents.is_empty():
		Game.notify.emit("Nothing left in here.")
		return
	var got: Array[String] = []
	for c in contents:
		match c["kind"]:
			"ammo":
				Game.ammo += int(c["n"])
				got.append("%d rounds" % c["n"])
			"pm_ammo":
				Game.pm_ammo += int(c["n"])
				got.append("%d pistol rounds" % c["n"])
			"medkit":
				Game.medkits += 1
				got.append("a medkit")
			"money":
				Game.money += int(c["n"])
				got.append("%d rubles" % c["n"])
			"item":
				var nm: String = c["name"]
				Game.loot[nm] = int(Game.loot.get(nm, 0)) + 1
				got.append(nm)
	contents.clear()
	var txt := ", ".join(got)
	Blackbox.note("loot", {"where": where, "got": txt})
	Game.notify.emit("Found: " + txt)
	Game.log_event("Newbie searched a %s in the %s and found %s." % [what, where, txt])
