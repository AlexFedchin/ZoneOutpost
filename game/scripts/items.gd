class_name Items
extends RefCounted
## Everything that can be carried, bought and sold. An item is a word:
##   "gun:akm"  "ammo:5.45x39"  "medkit"  "suit:zarya"  "up:mag"  or the name of a thing ("vodka", "snork foot").

#                 a box of   its price
const AMMO := {"5.45x39": [30, 60], "7.62x39": [30, 90], "5.56x45": [30, 110], "9x39": [20, 170], "12 gauge": [10, 60], "7.62x54R": [10, 110],
	"9x18": [16, 25], "7.62x25": [30, 55], "7.62x38": [14, 45]}
const THINGS := {
	"scrap copper": [35, "Stripped from the walls. Always worth something."], "canned food": [25, "The label says beef. The label is thirty years old."],
	"vodka": [40, "Against the radiation, they say."], "old radio": [90, "It might even work."], "gas mask filter": [60, "Unused, still sealed."],
	"Soviet medals": [150, "Somebody's whole war."], "anomalous crystal": [600, "Warm to the touch. Don't keep it in your pocket."],
	"old icon": [2400, "St Nicholas, painted on wood. Father Mikhail asked for it to be carried out of the Zone."],
}
# what a mutant has that somebody will pay for
# (only about a third of the dead have anything worth cutting: see CUT_CHANCE, so each part pays more)
const PARTS := {
	"dog claw": [72, "Scientists pay by the dozen."], "tushkano carcass": [35, "So small that you take the whole of it."], "husk hand": [150, "The fingers close by themselves."],
	"snork foot": [200, "All tendon. That's how they jump."], "brute heart": [510, "The size of a bucket. It takes a while to stop."],
	"mutant eye": [110, "It shrinks from the light."], "mutant gland": [175, "Nobody asks what Kuzmich does with these."],
	"bloodsucker tentacle": [640, "Still twitches when you touch it."],
}
# how likely a dead one is to have a part worth cutting; the rest rot away by themselves
const CUT_CHANCE := {"dog": 0.3, "tushkano": 0.3, "husk": 0.3, "snork": 0.3, "brute": 1.0, "bloodsucker": 1.0}
const DROPS := {"dog": "dog claw", "tushkano": "tushkano carcass", "husk": "husk hand", "snork": "snork foot", "brute": "brute heart", "bloodsucker": "bloodsucker tentacle"}
const UPS := {"mag": ["Long magazine", 250, "Ten more rounds in any Kalashnikov."], "fence": ["Steel for the bunker door", 400, "Kuzmich's men weld plates onto the bunker door: it holds out much longer."],
	"belt": ["Artifact container", 900, "A lead-lined box for your belt: room to wear one more artifact."]}
const UP_MAX := {"mag": 3, "fence": 3, "belt": 2}
# what you wear: title, price, how much less a blow hurts (0…1), how much less radiation, kg, the body (Person.MODELS),
# the day Kuzmich first has it, what it is
const SUITS := {
	"jacket": ["Leather jacket", 500, 0.10, 0.0, 3.0, "shram", 1, "Thick leather over a sweater. It turns a dog's teeth, now and then."],
	"zarya": ["Sunrise suit", 1600, 0.25, 0.15, 6.0, "zarya", 2, "Ballistic cloth with a hood, the first real suit of every stalker who lives long enough to buy one."],
	"csky": ["Clear Sky suit", 2600, 0.30, 0.20, 6.5, "csky", 3, "Light armour with sealed seams, made for the swamps. Plates on the chest and back."],
	"mercst": ["Mercenary suit", 3400, 0.35, 0.20, 7.0, "mercst", 4, "Western cut, blue camouflage, a vest of steel plates. Nobody asks where Kuzmich got it."],
	"freedom": ["Wind of Freedom", 4500, 0.40, 0.30, 8.0, "freedom", 5, "Camouflage armour with a closed gas mask. It breathes, and it stops a pistol round."],
	"dolg": ["PSZ-9d armour", 5800, 0.50, 0.25, 10.0, "dolg", 6, "Military armour with a steel helmet and a closed visor. Heavy, and it holds."],
	"soldier": ["Berill-5M", 7000, 0.55, 0.15, 11.0, "soldier", 7, "The army's body armour: ceramic plates front and back, a gas mask, a webbing vest."],
	"exo": ["Exoskeleton", 12000, 0.70, 0.35, 28.0, "exo", 8, "Servos, steel and a sealed helmet. Almost nothing gets through; you carry it on your own legs."],
	"ozk": ["OZK radiation suit", 1500, 0.05, 0.70, 4.0, "ozk", 0, "Army rubber with a sealed hood: 70 % less radiation, and no protection at all from teeth."],
	"ecolog": ["SSP-99 Ecologist", 4800, 0.20, 0.85, 7.0, "ecolog", 5, "The scientists' sealed suit, with its own air. Radiation hardly gets in."],
	# found, never sold (not in SUIT_LINES): the sealed army wagon and Krot's stash (outlands.gd)
	"seva": ["SEVA suit", 9500, 0.45, 0.75, 9.0, "seva", 99, "A closed suit from the plant's laboratory: its own air, a ceramic vest under the rubber. Radiation barely gets in, and teeth don't either."],
	"merc_hood": ["Smuggler's hooded suit", 5600, 0.42, 0.35, 7.5, "merc_hood", 99, "Krot's suit for the runs: a hood, a filter mask and a plate carrier. Quiet cloth, and it stops more than it looks."],
}
# Kuzmich has them one at a time: the first one of each line that you don't have yet, once its day has come
# (the radiation suits only after the story has sent you to the school's lab)
const SUIT_LINES := [["jacket", "zarya", "csky", "mercst", "freedom", "dolg", "soldier", "exo"], ["ozk", "ecolog"]]
# artifacts: price, what it is, radiation it gives off while you carry it (dose per game minute), kg
const ARTS := {
	"thorns": ["Thorn knot", 900, "A knot of brown thorns that never stops growing. It pricks through gloves.", 0.04, 0.6],
	"cyan": ["Cold moon", 1400, "A stone with veins of cold light. Frost forms on it in summer.", 0.02, 0.9],
	"brain": ["Grey matter", 1100, "Soft, warm, and it pulses when nobody is looking.", 0.06, 0.7],
	"crystal": ["Ember glass", 700, "Glass that glows like a coal. It hums against your ear.", 0.03, 0.4],
}
# what an artifact does while you wear it on your belt
const WORN := {
	"thorns": "Worn: your wounds close by themselves, slowly.",
	"cyan": "Worn: anomalies hurt you 25 % less.",
	"brain": "Worn: mutants notice you from 20 % less far away.",
	"crystal": "Worn: you carry 8 kg more before it slows you down.",
}
# defences Kuzmich's men build: title, price, what it does
const DEFS := {
	"wire": ["Barbed wire", 450, "Wire and hedgehogs across the gates: mutants get caught and cut."],
	"mg": ["DShK at the north gate", 1800, "A heavy machine gun on a tripod. Man it yourself, or Tolik will."],
	"flares": ["Tripwire flares", 300, "Six flares on the approaches. They light up whatever trips them."],
	"lights": ["Generator", 700, "Brighter floodlights all night, and a searchlight on the north road."],
}
# story things: title, what it is (never sold)
const QUEST := {
	"notebook": ["Sasha's notebook", "Water-stained. The last pages are about a lab under the school."],
	"notes": ["Sasha's notes", "Diagrams of a dampener, and of something he calls the Heart."],
	"dampener": ["Dampener", "Grisha's work: three artifacts in a cage of copper and glands."],
	"package": ["Sealed package", "Kuzmich said not to open it. It's heavy for its size."],
	"sensor": ["Anomaly sensor", "Grisha's box of wires. Leave it in a field and it measures."],
	"pda": ["Sasha's PDA", "Cracked screen. The last recording is still on it."],
}

static func kind(id: String) -> String:
	if id.begins_with("gun:"): return "gun"
	if id.begins_with("ammo:"): return "ammo"
	if id.begins_with("up:"): return "up"
	if id.begins_with("suit:"): return "suit"
	if id.begins_with("art:"): return "art"
	if id.begins_with("def:"): return "def"
	if id.begins_with("q:"): return "quest"
	if id == "medkit": return "medkit"
	if id == "anti-rad": return "medkit"
	return "part" if PARTS.has(id) else "thing"

# what H and X can use, best first: the one you pick goes first, then the other
const HEALS := {"medkit": 55, "canned food": 25}            # health it puts back
const RADS := {"anti-rad": 60, "vodka": 15}                 # dose it takes away

## The one of `pair` (HEALS or RADS) to use now: the pick if you have it, else the other one, else "".
static func pick(pair: Dictionary, chosen: String) -> String:
	if count(chosen) > 0:
		return chosen
	for id in pair:
		if count(id) > 0:
			return id
	return ""

static func rest(id: String) -> String:
	return id.get_slice(":", 1)

static func title(id: String) -> String:
	match kind(id):
		"gun": return Guns.title(rest(id))
		"ammo": return TranslationServer.translate("%s shells" if "gauge" in id else "%s rounds") % TranslationServer.translate(rest(id))
		"up":
			if UP_MAX[rest(id)] == 1:
				return TranslationServer.translate(UPS[rest(id)][0])
			return "%s %s" % [TranslationServer.translate(UPS[rest(id)][0]), ["I", "II", "III", ""][mini(3, int(Game.upg[rest(id)]))]]
		"art": return TranslationServer.translate(ARTS[rest(id)][0])
		"suit": return TranslationServer.translate(SUITS[rest(id)][0])
		"def":
			if rest(id) == "flares" and Game.defences.has("flares"):
				return TranslationServer.translate("%s (rearm)") % TranslationServer.translate(DEFS[rest(id)][0])
			return TranslationServer.translate(DEFS[rest(id)][0])
		"quest": return TranslationServer.translate(QUEST[rest(id)][0])
		"medkit": return TranslationServer.translate("Anti-rad" if id == "anti-rad" else "Medkit")
	var tr_id: String = TranslationServer.translate(id)
	if tr_id != id:                          # translated: the table holds the whole name, capital letter included
		return tr_id.substr(0, 1).to_upper() + tr_id.substr(1)
	return id.capitalize() if id[0] != id[0].to_upper() else id

static func about(id: String) -> String:
	match kind(id):
		"gun": return TranslationServer.translate(Guns.of(rest(id))["about"])
		"ammo":
			var l := PackedStringArray()
			for g in Guns.ALL:
				if Guns.ALL[g]["cal"] == rest(id):
					l.append(TranslationServer.translate(Guns.ALL[g]["name"]))
			return TranslationServer.translate("For: %s.") % ", ".join(l)
		"up": return TranslationServer.translate(UPS[rest(id)][2])
		"suit": return TranslationServer.translate(SUITS[rest(id)][7])
		"art": return TranslationServer.translate(ARTS[rest(id)][2]) + " " + TranslationServer.translate(WORN[rest(id)])
		"def": return TranslationServer.translate(DEFS[rest(id)][2])
		"quest": return TranslationServer.translate(QUEST[rest(id)][1])
		"medkit": return TranslationServer.translate("Flushes out the radiation. Press X.") if id == "anti-rad" else TranslationServer.translate("Puts back 55 health. Press H.")
	match id:
		"canned food": return TranslationServer.translate(THINGS[id][1]) + " " + TranslationServer.translate("Puts back 25 health: right click it in the backpack to eat it on H.")
		"vodka": return TranslationServer.translate(THINGS[id][1]) + " " + TranslationServer.translate("Takes a little radiation: right click it in the backpack to drink it on X.")
		"part": return TranslationServer.translate(PARTS[id][1])
	return TranslationServer.translate(THINGS.get(id, [0, ""])[1]) if THINGS.has(id) else TranslationServer.translate(PARTS.get(id, [0, ""])[1])

## How many change hands at a time.
static func lot(id: String) -> int:
	return AMMO[rest(id)][0] if kind(id) == "ammo" else 1

## What one is worth, in credits (K). `mine`: what Kuzmich gives for it.
static func price(id: String, mine: bool) -> float:
	# the better your name, the less he asks (parts he sells on for what he gave: no margin to cut)
	return _price(id, mine) * (1.0 if mine or kind(id) in ["part", "quest"] else 1.0 - Rank.discount())

static func _price(id: String, mine: bool) -> float:
	match kind(id):
		"gun": return float(Guns.of(rest(id))["price"]) * (0.45 if mine else 1.0)
		"ammo": return float(AMMO[rest(id)][1]) / lot(id) * (0.5 if mine else 1.0)
		"up": return float(UPS[rest(id)][1]) * (int(Game.upg[rest(id)]) + 1)
		"suit": return float(SUITS[rest(id)][1]) * (0.5 if mine else 1.0)
		"art": return float(ARTS[rest(id)][1]) * (0.6 if mine else 1.5)
		"def": return float(DEFS[rest(id)][1])
		"quest": return 0.0
		"medkit":
			if id == "anti-rad":
				return 45.0 if mine else 80.0
			return 70.0 if mine else 120.0
		"part": return PARTS[id][0]
	return THINGS.get(id, [10, ""])[0] * (1.0 if mine else 1.6)

static func worth(deal: Dictionary, mine: bool) -> int:
	var v := 0.0
	for id in deal:
		v += price(id, mine) * int(deal[id])
	return int(floorf(v)) if mine else int(ceilf(v))

static func count(id: String) -> int:
	match kind(id):
		"gun": return 1 if Game.guns.has(rest(id)) else 0
		"ammo": return int(Game.rounds.get(rest(id), 0))
		"medkit": return Game.medkits if id == "medkit" else int(Game.loot.get(id, 0))
		"up", "def": return 0
	return int(Game.loot.get(id, 0))

## Give the player some, or take it away (n < 0).
static func give(id: String, n := 1) -> void:
	var k := rest(id)
	match kind(id):
		"gun":
			if n > 0 and not Game.guns.has(k):
				Game.guns[k] = Guns.mag(k)
				for i in (([0, 1, 2] if Guns.of(k).get("long", false) else [2, 0, 1]) as Array):
					if Game.slots[i] == "":
						Game.slots[i] = k
						break
			elif n < 0 and Game.guns.has(k):
				var cal: String = Guns.of(k)["cal"]              # what's in it stays with you
				Game.rounds[cal] = int(Game.rounds.get(cal, 0)) + int(Game.guns[k])
				Game.guns.erase(k)
				for i in 3:
					if Game.slots[i] == k:
						Game.slots[i] = ""
		"ammo":
			Game.rounds[k] = int(Game.rounds.get(k, 0)) + n
			if Game.rounds[k] <= 0:
				Game.rounds.erase(k)
		"medkit":
			if id == "medkit":
				Game.medkits += n
			else:
				Game.loot[id] = int(Game.loot.get(id, 0)) + n
				if Game.loot[id] <= 0:
					Game.loot.erase(id)
		"up":
			Game.upg[k] = int(Game.upg[k]) + 1
			if k == "fence":
				Game.base_hp += 500.0
		"def":
			Game.defences[k] = int(Game.defences.get(k, 0)) + 1
		_:
			Game.loot[id] = int(Game.loot.get(id, 0)) + n
			if Game.loot[id] <= 0:
				Game.loot.erase(id)
	if kind(id) == "art" and n > 0:
		Game.artifacts_found += n
	if kind(id) == "art" and n < 0:
		fit_belt()
	if kind(id) == "suit" and n > 0 and k not in Game.suits_had:
		Game.suits_had.append(k)
	Game.gained.emit(id, n)

## All the player carries, guns first.
static func mine() -> Dictionary:
	var out := {}
	for g in Guns.ALL:
		if Game.guns.has(g):
			out["gun:" + g] = 1
	for c in AMMO:
		if int(Game.rounds.get(c, 0)) > 0:
			out["ammo:" + c] = int(Game.rounds[c])
	if Game.medkits > 0:
		out["medkit"] = Game.medkits
	for l in Game.loot:
		out[l] = int(Game.loot[l])
	return out

## What Kuzmich has today. A few guns, not the same ones every day, the dear ones later on.
static func restock() -> void:
	var s := {}
	var later := []
	for g in Guns.ALL:
		if Game.guns.has(g):
			continue
		var p: int = Guns.ALL[g]["price"]
		if p <= 800 or Game.stock.get("gun:" + g, 0) > 0 and randf() < 0.8:
			s["gun:" + g] = 1
		elif p <= 1800 + Game.day * 900:
			later.append(g)
	later.shuffle()
	for g in later.slice(0, 5):
		s["gun:" + g] = 1
	for c in AMMO:
		s["ammo:" + c] = AMMO[c][0] * randi_range(4, 8)
	s["medkit"] = randi_range(3, 5)
	for k in ["canned food", "vodka"]:
		s[k] = randi_range(1, 4)
	s["anti-rad"] = randi_range(2, 5)
	for u in UPS:
		if int(Game.upg[u]) < UP_MAX[u]:
			s["up:" + u] = 1
	for id in Game.stock:              # what you sold him stays for sale
		if kind(id) == "suit":
			s[id] = int(Game.stock[id])
	for k in next_suits():
		if not s.has("suit:" + k) and not Game.stock.has("suit:" + k) and Game.day > 1:
			Game.notify.emit(TranslationServer.translate("Kuzmich has a new suit: %s") % title("suit:" + k))
		s["suit:" + k] = 1
	for d in DEFS:
		if not Game.defences.has(d) or d == "flares":
			s["def:" + d] = 1
	Game.stock = s
	Game.trader_money = 2500 + 800 * Game.day + randi_range(0, 500)

# ------------------------------------------------------------------ weight
const CARRY_EASY := 30.0          # kg: above this you slow down
const CARRY_SLOW := 45.0          # 60 % speed here
const CARRY_HEAVY := 50.0         # no sprinting or jumping above this
const CARRY_MAX := 60.0           # nothing more goes in

const _KG := {"old icon": 1.2, "scrap copper": 1.5, "canned food": 0.4, "vodka": 0.6, "old radio": 2.5, "gas mask filter": 0.3, "Soviet medals": 0.1,
	"anomalous crystal": 0.5, "dog claw": 0.3, "tushkano carcass": 1.2, "husk hand": 1.5, "snork foot": 2.0, "brute heart": 6.0,
	"mutant eye": 0.2, "mutant gland": 0.6, "bloodsucker tentacle": 1.4, "anti-rad": 0.05, "medkit": 0.3}
const _ROUND_KG := {"12 gauge": 0.045, "7.62x54R": 0.024, "9x39": 0.023, "7.62x39": 0.017, "5.45x39": 0.011, "5.56x45": 0.012,
	"9x18": 0.01, "7.62x25": 0.011, "7.62x38": 0.013}

## Kilograms of one of it.
static func weight(id: String) -> float:
	match kind(id):
		"gun":
			var g: Dictionary = Guns.of(rest(id))
			return float(g.get("kg", 3.6 if g.get("long", false) else 0.9))
		"ammo": return float(_ROUND_KG.get(rest(id), 0.012))
		"art": return float(ARTS[rest(id)][4])
		"suit": return float(SUITS[rest(id)][4])
		"up", "def", "quest": return 0.0
	return float(_KG.get(id, 0.5))

## What the player carries, in kilograms.
static func carried() -> float:
	var kg := 0.0
	var all := mine()
	for id in all:
		kg += weight(id) * int(all[id])
	return kg

# ------------------------------------------------------------------ the belt
## Places for artifacts on your belt: one, and one more for each container bought.
static func belt_size() -> int:
	return 1 + int(Game.upg.get("belt", 0))

## How many of an artifact you wear.
static func worn(k: String) -> int:
	return Game.belt.count(k)

## Kilograms more that you carry with ease.
static func belt_kg() -> float:
	return 8.0 * worn("crystal")

## Put one on, or (when all you have of it are on already) take it off. False: no place left.
static func wear_art(k: String) -> bool:
	if worn(k) > 0 and worn(k) >= int(Game.loot.get("art:" + k, 0)):
		Game.belt.erase(k)
		return true
	if Game.belt.size() >= belt_size() or int(Game.loot.get("art:" + k, 0)) <= worn(k):
		return false
	Game.belt.append(k)
	return true

## Only what you still have can hang on your belt.
static func fit_belt() -> void:
	for k in ARTS:
		while worn(k) > int(Game.loot.get("art:" + k, 0)):
			Game.belt.erase(k)
	while Game.belt.size() > belt_size():
		Game.belt.pop_back()

## Radiation the carried artifacts give off, dose per game minute.
static func art_rad() -> float:
	var r := 0.0
	for id in Game.loot:
		if kind(id) == "art":
			r += float(ARTS[rest(id)][3]) * int(Game.loot[id])
	return r

# ------------------------------------------------------------------ suits
## Whether you have it: on you, in the backpack or in the stash.
static func has_suit(k: String) -> bool:
	return Game.suit == k or Game.loot.has("suit:" + k) or Game.stash.has("suit:" + k)

## The suits Kuzmich has now: the next one of each line whose day has come.
static func next_suits() -> Array:
	var out := []
	for line in SUIT_LINES:
		for k in line:
			if has_suit(k) or k in Game.suits_had:
				continue
			var due: int = SUITS[k][6]
			if line[0] == "ozk" and not bool(Game.story.get("suit_for_sale", false)):
				break
			if Game.day >= due:
				out.append(k)
			break
	return out

## How much less a blow hurts in what you wear, 0…1.
static func guard() -> float:
	return float(SUITS[Game.suit][2]) if SUITS.has(Game.suit) else 0.0

## How much less radiation gets through, 0…1.
static func rad_guard() -> float:
	return float(SUITS[Game.suit][3]) if SUITS.has(Game.suit) else 0.0

## The body you see when you look down.
static func body() -> String:
	return str(SUITS[Game.suit][5]) if SUITS.has(Game.suit) else "lesnik"
