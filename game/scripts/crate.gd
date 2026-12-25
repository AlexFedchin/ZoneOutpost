extends StaticBody3D
## A loot crate inside a building, or a piece of furniture to go through.
## Press E to search it; refills some mornings.

var what := "crate"
var where := ""
var contents: Array = []     # [{"kind": "item"/"money"/"ammo"/"medkit", ...}]
var searched := false

func refill(first := false) -> void:
	if has_meta("fixed"):
		return              # placed by hand (the rifle on the boiler house roof)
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
			# mostly for a gun you have; else for any
			var cal: String = Guns.of(Game.guns.keys().pick_random())["cal"] if randf() < 0.65 and not Game.guns.is_empty() else Items.AMMO.keys().pick_random()
			contents.append({"kind": "rounds", "cal": cal, "n": ceili(Items.AMMO[cal][0] * randf_range(0.3, 1.0))})
		elif r < 0.37:
			contents.append({"kind": "medkit", "n": 1})
		elif r < 0.55:
			contents.append({"kind": "money", "n": randi_range(3, 12) * 10})
		else:
			var items := Items.THINGS.keys()
			var pick: String = items[randi() % (items.size() - 1)]  # crystal is rare
			if randf() < 0.06:
				pick = "anomalous crystal"
			contents.append({"kind": "item", "name": pick})

func prompt() -> String:
	return "" if searched else tr("Search the %s") % tr(what)          # nothing left: no prompt

func interact(_player) -> void:
	if searched:             # already gone through: no prompt, and E does nothing
		return
	searched = true
	Sfx.at("crate_open", global_position, 0.0, 3.0)
	var wait := 0.75
	Sfx.later_cut(0.35, "crate_rummage", -5.0, maxf(0.5, wait + 0.28 * contents.size() - 0.35))
	for c in contents:
		Sfx.later(wait, {"ammo": "get_ammo", "pm_ammo": "get_ammo", "rounds": "get_ammo", "medkit": "bag_zip", "money": "get_money"}.get(c["kind"], "get_item"), -5.0)
		wait += 0.28
	if contents.is_empty():
		Game.notify.emit("Nothing left in here.")
		return
	var got: Array[String] = []
	var left: Array = []                       # what the pack has no room for stays in the crate
	for c in contents:
		match c["kind"]:
			"rounds", "ammo", "pm_ammo":          # (the last two: from old saves)
				var cal: String = c.get("cal", "9x18" if c["kind"] == "pm_ammo" else "5.45x39")
				var take := Bag.room("ammo:" + cal, int(c["n"]))
				if take < int(c["n"]):
					left.append({"kind": "rounds", "cal": cal, "n": int(c["n"]) - take})
				if take > 0:
					Items.give("ammo:" + cal, take)
					got.append("%d x %s" % [take, Items.title("ammo:" + cal)])
			"gun":
				var gid := "gun:" + str(c["id"])
				if Game.guns.has(str(c["id"])):       # you have one: take the rounds out of it
					var cal2: String = Guns.of(str(c["id"]))["cal"]
					var n2 := Bag.room("ammo:" + cal2, Guns.mag(str(c["id"])))
					if n2 > 0:
						Items.give("ammo:" + cal2, n2)
						got.append("%d x %s" % [n2, Items.title("ammo:" + cal2)])
					continue
				if Bag.room(gid, 1) < 1:
					left.append(c)
					continue
				Items.give(gid, 1)
				got.append(Items.title(gid))
			"give":                              # anything Items knows (a suit, anti-rads), the way the shop hands it over
				var id: String = c["id"]
				var n := int(c.get("n", 1))
				if Bag.room(id, n) < n:
					left.append(c)
					continue
				Items.give(id, n)
				got.append(("%d x " % n if n > 1 else "") + Items.title(id))
			"medkit":
				if Bag.room("medkit", 1) < 1:
					left.append(c)
					continue
				Game.medkits += 1
				got.append(tr("a medkit"))
			"money":
				Game.money += int(c["n"])
				got.append(tr("%d credits") % c["n"])
			"item":
				var nm: String = c["name"]
				if Bag.room(nm, 1) < 1:
					left.append(c)
					continue
				Game.loot[nm] = int(Game.loot.get(nm, 0)) + 1
				got.append(tr(nm))
	contents = left
	if not left.is_empty():
		searched = false
		Game.notify.emit("Too heavy. Leave something.")
	if got.is_empty():
		return
	var txt := ", ".join(got)
	Blackbox.note("loot", {"where": where, "got": txt})
	Sfx.quiet_notify(tr("Found: %s") % txt)
	Game.log_event("Newbie searched a %s in the %s and found %s." % [what, where, txt])
