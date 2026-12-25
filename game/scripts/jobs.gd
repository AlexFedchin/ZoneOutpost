extends Node
## The stalkers' work. Each morning every stalker has up to one ordinary job, made from templates
## (data/story.json) and the places and things that exist; the story's jobs (story.gd) come on top.
## "Got any work?" takes a job, "About the job..." hands it in. docs/campaign.md, "B".

signal job_done(job: Dictionary)           # handed in and paid

const GIVERS := ["belov", "vera", "kuzmich", "grisha", "tolik"]
const NAMES := {"belov": "Belov", "vera": "Vera", "kuzmich": "Kuzmich", "grisha": "Grisha", "tolik": "Tolik"}
const PLURAL := {"dog": "dogs", "husk": "husks", "tushkano": "tushkanos", "snork": "snorks"}
const HUNT_PAY := {"dog": 60, "husk": 90, "tushkano": 40, "snork": 140}
const NEAR_LAIR := 60.0                    # the mutants of a hunt appear when you come this close
const MEASURE_SEC := 5.0
# what each of them may ask for: thing, from how many, to how many
const FETCH := {
	"vera": [["dog claw", 3, 3], ["husk hand", 2, 2], ["mutant gland", 1, 1], ["mutant eye", 2, 2], ["vodka", 2, 3], ["tushkano carcass", 3, 3]],    # parts are scarcer now
	"kuzmich": [["scrap copper", 3, 5], ["old radio", 1, 1], ["gas mask filter", 2, 3], ["Soviet medals", 1, 2], ["canned food", 3, 5]],
	"grisha": [["gas mask filter", 2, 3], ["old radio", 1, 1], ["scrap copper", 3, 4]],
}
const PARCELS := ["depot", "garages", "roof", "deadwood"]          # (and the anomaly fields)
const LAIRS := {"garages": ["dog"], "deadwood": ["dog", "husk"], "lab_lair": ["husk"]}
const FIELD_MOBS := ["dog", "tushkano"]
# how it is said aloud: every line is recorded (voice/bake_vo.py)
const NUMBERS := ["no", "one", "two", "three", "four", "five", "six"]
const SAID := {"dog claw": ["one dog claw", "dog claws"], "husk hand": ["one husk hand", "husk hands"], "mutant gland": ["one mutant gland", "mutant glands"],
	"mutant eye": ["one mutant eye", "mutant eyes"], "vodka": ["one bottle of vodka", "bottles of vodka"], "tushkano carcass": ["one tushkano carcass", "tushkano carcasses"],
	"scrap copper": ["one piece of scrap copper", "pieces of scrap copper"], "old radio": ["an old radio", "old radios"], "gas mask filter": ["one gas mask filter", "gas mask filters"],
	"Soviet medals": ["one set of Soviet medals", "sets of Soviet medals"], "canned food": ["one can of food", "cans of food"]}
const SAID_CAL := {"5.45x39": "five forty five", "7.62x39": "seven sixty two short", "5.56x45": "five fifty six", "9x39": "nine by thirty nine", "12 gauge": "twelve gauge shells",
	"7.62x54R": "seven sixty two long", "9x18": "Makarov rounds", "7.62x25": "Tokarev rounds", "7.62x38": "Nagant rounds"}

var main: Node
var offers: Array = []                     # jobs waiting for "Got any work?"
var active: Array = []                     # taken, not handed in
var _n := 0
var _d: Dictionary = {}
var _pickups := {}                         # job id -> Pickup
var _mobs := {}                            # job id -> the mutants of that hunt
var _marks := {}                           # job id -> the sensor left in a field
var _inside := 0.0                         # seconds in the field (measure)
var tracked := ""                          # the ordinary job whose way the minimap shows (chosen on the PDA); story jobs are missions (story.gd), always shown
var _t := 0.0

## Something lying at a job's place that the player takes with E (see crate.gd).
class Pickup extends StaticBody3D:
	var item := ""
	var job := ""
	var taken: Callable

	func _ready() -> void:
		collision_layer = Game.LAYER_BODY
		collision_mask = 0
		var big := item == "q:package"
		var size := Vector3(0.42, 0.26, 0.3) if big else Vector3(0.22, 0.05, 0.16)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size + Vector3(0.1, 0.2, 0.1)
		cs.shape = box
		cs.position.y = size.y * 0.5
		add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.position.y = size.y * 0.5
		mi.material_override = Game.flat(Color(0.30, 0.27, 0.16) if big else Color(0.16, 0.12, 0.08), 0.8, 0.0)
		add_child(mi)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.3)
		l.light_energy = 0.7
		l.omni_range = 2.6
		l.position.y = 0.5
		add_child(l)

	func prompt() -> String:
		return TranslationServer.translate("Take the %s") % TranslationServer.translate(Items.title(item)).to_lower()

	func interact(_player) -> void:
		Items.give(item, 1)
		Sfx.at("get_item", global_position, -3.0, 3.0)
		Sfx.quiet_notify(TranslationServer.translate("Found: %s") % TranslationServer.translate(Items.title(item)))
		taken.call(job)
		queue_free()

func _ready() -> void:
	_d = _load("res://data/story.json")
	Game.killed.connect(func(m, _by: bool) -> void: _count_kill(m))

static func _load(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

func ready_world() -> void:
	_new_day()
	Game.dawn.connect(_new_day)
	_sync()

# ------------------------------------------------------------------ making jobs
## Each stalker who is up and has no ordinary job gets a fresh one on offer.
func _new_day() -> void:
	offers = offers.filter(func(j): return j.get("story", false))
	for vid in GIVERS:
		var n = _npc(vid)
		if n == null or not _up(n) or _busy(vid):
			continue
		var j := _pick(vid)
		if not j.is_empty():
			add_offer(j, false)

func _busy(vid: String) -> bool:
	for j in active:
		if j["giver"] == vid and not j.get("story", false):
			return true
	return false

func _pick(vid: String) -> Dictionary:
	var makers: Array = {
		"belov": [_b_hunt],
		"vera": [_b_fetch, _b_fetch],
		"kuzmich": [_b_fetch, _b_art, _b_goto],
		"grisha": [_b_measure, _b_fetch],
		"tolik": [_b_ammo, _b_bolts],
	}[vid]
	makers.shuffle()
	for f in makers:
		var j: Dictionary = f.call(vid)
		if not j.is_empty():
			return j
	return {}

## Fill in the common fields and put the job on offer. Story jobs come on top of the ordinary one.
func add_offer(j: Dictionary, story := true) -> Dictionary:
	_n += 1
	j["id"] = str(j.get("id", "j%d" % _n))
	j["story"] = story
	if story:
		_hand_over(j)
	j["state"] = "offered"
	j["to"] = str(j.get("to", j["giver"]))
	if not j.has("reward"):
		j["reward"] = {"money": 0, "items": {}}
	offers.append(j)
	if story:
		var n = _npc(str(j["giver"]))
		if n:
			Game.notify.emit(tr("%s wants a word with you") % tr(NAMES[j["giver"]]))
	return j

func _tpl(key: String, rep: Dictionary) -> Dictionary:
	var list: Array = _d.get("ordinary", {}).get(key, [])
	if list.is_empty():
		return {"title": "Job", "text": "Work.", "pat": "Job", "rep": {}}
	var t: Dictionary = list.pick_random()
	var aloud := rep.duplicate()
	if aloud.has("say"):
		aloud["what"] = aloud["say"]
	return {"title": _fill(t["title"], rep), "text": _fill(t["text"], aloud), "pat": t["title"], "rep": rep}

## The title of a job as shown: the pattern translated, then filled with the translated names.
func title_of(j: Dictionary) -> String:
	if not j.has("pat"):
		return tr(str(j["title"]))
	var rep := {}
	var r: Dictionary = j["rep"]
	for k in r:
		rep[k] = tr(str(r[k])) if r[k] is String else r[k]
	if r.has("what") and not j.get("need", {}).is_empty():
		rep["what"] = _need_text(j["need"])
	if r.has("place"):
		rep["place"] = tr(_label(str(j.get("place", r["place"]))))
	return _fill(tr(str(j["pat"])), rep)

func _cap(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)

func _fill(s: String, rep: Dictionary) -> String:
	for k in rep:
		var v := str(rep[k])
		s = s.replace("{%s}" % k, v)
		s = s.replace("{%s}" % _cap(str(k)), _cap(v))
	return s

func _job(vid: String, kind: String, key: String, rep: Dictionary) -> Dictionary:
	var t := _tpl(key, rep)
	return {"giver": vid, "to": vid, "kind": kind, "title": t["title"], "text": t["text"], "pat": t["pat"], "rep": t["rep"], "need": {}, "place": "",
		"reward": {"money": 0, "items": {}}, "story": false}

func _money(value: float, lo := 150, hi := 900) -> int:
	return clampi(int(roundf((value * 1.4 + 120.0) / 10.0)) * 10, lo, hi)

func _bonus() -> Dictionary:
	if randf() < 0.45:
		return {}
	return [{"anti-rad": 1}, {"medkit": 1}, {"ammo:5.45x39": 30}, {"ammo:9x18": 32}].pick_random()

func _places(prefix: String) -> Array:
	return Game.places.keys().filter(func(k): return str(k).begins_with(prefix))

func _label(p: String) -> String:
	return str(Game.places.get(p, {}).get("label", p))

func _value(need: Dictionary) -> float:
	var v := 0.0
	for k in need:
		v += (900.0 if k == "art:*" else Items.price(k, true)) * int(need[k])
	return v

func _b_fetch(vid: String) -> Dictionary:
	var pool: Array = FETCH.get(vid, [])
	if pool.is_empty():
		return {}
	var p: Array = pool.pick_random()
	var n := randi_range(p[1], p[2])
	var need := {p[0]: n}
	var j := _job(vid, "fetch", vid + ".fetch", {"what": _need_text(need), "say": _aloud(need)})
	j["need"] = need
	j["reward"] = {"money": _money(_value(need)), "items": _bonus() if vid == "vera" else {}}
	return j

func _b_art(vid: String) -> Dictionary:
	if Game.day < 2:
		return {}
	var a: String = Items.ARTS.keys().pick_random()
	var need := {"art:" + a: 1}
	var j := _job(vid, "fetch", vid + ".art", {"what": str(Items.ARTS[a][0]).to_lower()})
	j["need"] = need
	j["reward"] = {"money": int(roundf(Items.price("art:" + a, true) * 1.5 / 10.0)) * 10, "items": {}}
	return j

func _b_ammo(vid: String) -> Dictionary:
	var cals: Array = []
	for g in Game.guns:
		var c: String = Guns.of(g)["cal"]
		if not c in cals:
			cals.append(c)
	if cals.is_empty():
		return {}
	var cal: String = cals.pick_random()
	var need := {"ammo:" + cal: Items.lot("ammo:" + cal) * randi_range(2, 3)}
	var j := _job(vid, "fetch", "tolik.fetch", {"what": _need_text(need), "say": _aloud(need)})
	j["need"] = need
	var back := {"ammo:" + cal: Items.lot("ammo:" + cal)} if randf() < 0.6 else {"medkit": 1}
	j["reward"] = {"money": _money(_value(need) + 100.0), "items": back}
	return j

func _b_goto(vid: String) -> Dictionary:
	var spots: Array = []
	for p in PARCELS + _places("field_"):
		if Game.places.has(p):
			spots.append(p)
	if spots.is_empty():
		return {}
	var p: String = spots.pick_random()
	var pos: Vector3 = Game.places[p]["pos"]
	var j := _job(vid, "goto", "kuzmich.goto", {"place": _label(p)})
	j["place"] = p
	j["need"] = {"q:package": 1}
	j["reward"] = {"money": _money(pos.distance_to(Game.camp) * 2.0 + float(Game.places[p].get("rad", 0.0)) * 120.0, 250, 700), "items": _bonus()}
	return j

func _b_hunt(vid: String) -> Dictionary:
	var spots: Array = []                      # place -> kinds that suit it
	var kinds := LAIRS.duplicate()
	if Game.day < 2:
		kinds.erase("lab_lair")
	for p in kinds:
		if Game.places.has(p):
			spots.append([p, kinds[p]])
	for p in _places("field_"):
		spots.append([p, FIELD_MOBS])
	if spots.is_empty():
		return {}
	var s: Array = spots.pick_random()
	var mob: String = s[1].pick_random()
	var n := randi_range(2, 4)
	var j := _job(vid, "hunt", "belov.hunt", {"place": _label(s[0]), "mob": PLURAL[mob], "n": n})
	j["place"] = s[0]
	j["mob"] = mob
	j["n"] = n
	j["left"] = n
	j["reward"] = {"money": _money(HUNT_PAY[mob] * n * 1.5), "items": _bonus()}
	return j

func _b_measure(vid: String) -> Dictionary:
	var fs := _places("field_")
	if fs.is_empty():
		return {}
	var p: String = fs.pick_random()
	var j := _job(vid, "measure", "grisha.measure", {"place": _label(p)})
	j["place"] = p
	j["measured"] = false
	j["reward"] = {"money": randi_range(26, 42) * 10, "items": _bonus()}
	return j

func _b_bolts(vid: String) -> Dictionary:
	if _places("field_").is_empty():
		return {}
	var n := randi_range(2, 3)
	var j := _job(vid, "bolts", "tolik.bolts", {"n": NUMBERS[n]})
	j["n"] = n
	j["seen"] = []
	j["reward"] = {"money": 150 + 40 * n, "items": _bonus()}
	return j

# ------------------------------------------------------------------ needs
func _need_text(need: Dictionary) -> String:
	var out: PackedStringArray = []
	for k in need:
		var t := tr("artifacts (any kind)") if k == "art:*" else tr(Items.title(k))
		out.append(tr("%d x %s") % [int(need[k]), t])
	return ", ".join(out)

## The same, the way a stalker says it: "three dog claws".
func _aloud(need: Dictionary) -> String:
	var out: PackedStringArray = []
	for k in need:
		var n := int(need[k])
		if Items.kind(k) == "ammo":
			out.append("%s boxes of %s" % [NUMBERS[n / Items.lot(k)], SAID_CAL[Items.rest(k)]])
		elif SAID.has(k):
			out.append(SAID[k][0] if n == 1 else "%s %s" % [NUMBERS[n], SAID[k][1]])
		elif k == "art:*":
			out.append("%s artifacts of any kind" % NUMBERS[n])
		else:
			out.append((str(Items.ARTS[Items.rest(k)][0]) if Items.kind(k) == "art" else k).to_lower())      # in English: the whole line is translated at once
	return ", ".join(out)

func _have(need: Dictionary) -> bool:
	for k in need:
		if _count(k) < int(need[k]):
			return false
	return true

func _count(k: String) -> int:
	if k == "art:*":
		var c := 0
		for a in Items.ARTS:
			c += Items.count("art:" + a)
		return c
	return Items.count(k)

func _take(need: Dictionary) -> void:
	for k in need:
		var left := int(need[k])
		if k == "art:*":
			for a in Items.ARTS:
				var have := mini(left, Items.count("art:" + a))
				if have > 0:
					Items.give("art:" + a, -have)
					left -= have
		else:
			Items.give(k, -left)

# ------------------------------------------------------------------ state of a job
func is_ready(j: Dictionary) -> bool:
	match str(j["kind"]):
		"hunt": return int(j.get("left", 1)) <= 0
		"measure": return bool(j.get("measured", false))
		"bolts": return j.get("seen", []).size() >= int(j.get("n", 3))
	return _have(j.get("need", {}))

## Where the step you are on leads: {"pos": Vector3 (INF if nowhere), "who": the stalker to talk to, or ""}.
## A job that is ready leads back to the one who waits for it.
func target(j: Dictionary) -> Dictionary:
	if is_ready(j):
		return {"pos": _at_npc(str(j["to"])), "who": str(j["to"])}
	match str(j["kind"]):
		"goto":
			var p: Node = _pickups.get(str(j["id"]))
			return {"pos": p.global_position if p and is_instance_valid(p) else _place_pos(str(j.get("place", "")), Vector3.INF), "who": ""}
		"hunt", "measure":
			return {"pos": _place_pos(str(j.get("place", "")), Vector3.INF), "who": ""}
		"bolts":
			return {"pos": _nearest_field(), "who": ""}
	for k in j.get("need", {}):
		if _count(k) < int(j["need"][k]):
			return {"pos": source(k, str(j["giver"]) != "kuzmich"), "who": ""}
	return {"pos": Vector3.INF, "who": ""}

func _at_npc(vid: String) -> Vector3:
	var n = _npc(vid)
	return n.global_position if n and is_instance_valid(n) else Vector3.INF

func _me() -> Vector3:
	return Game.player.global_position if Game.player and is_instance_valid(Game.player) else Game.camp

func _nearest(list: Array) -> Vector3:
	var best := Vector3.INF
	var me := _me()
	for p in list:
		if best == Vector3.INF or me.distance_squared_to(p) < me.distance_squared_to(best):
			best = p
	return best

func _nearest_field() -> Vector3:
	return _nearest(_places("field_").map(func(k): return Game.places[k]["pos"]))

func _crates() -> Array:
	var w = main.get("world") if main else null
	var cs = w.get("crates") if w else null
	return cs if cs is Array else []

func _holds(c, item: String) -> bool:
	if not is_instance_valid(c) or c.searched:
		return false
	for x in c.contents:
		if x.get("kind", "") == "item" and x.get("name", "") == item:
			return true
	return false

## Where to get this thing: an artifact lying in a field, a dead mutant to cut up (else a lair),
## Kuzmich for what he sells, a crate that holds it. Vector3.INF if nowhere is known.
func source(item: String, trader := true) -> Vector3:
	if item.begins_with("art:"):
		var an = main.features.get("Anomalies") if main and main.get("features") is Dictionary else null
		var arts: Array = []
		if an:
			for a in an.arts:
				if is_instance_valid(a) and (item == "art:*" or "art:" + str(a.id) == item):
					arts.append(a.global_position)
		return _nearest(arts) if not arts.is_empty() else _nearest_field()
	if item in Items.DROPS.values() or item in ["mutant gland", "mutant eye"]:
		var bs: Array = []
		for b in Game.bodies:
			if is_instance_valid(b) and b.get("left") != false:
				bs.append(b.global_position)
		var near := _nearest(bs)
		if near != Vector3.INF and near.distance_to(_me()) < 150.0:
			return near
		return _nearest(LAIRS.keys().filter(func(k): return Game.places.has(k)).map(func(k): return Game.places[k]["pos"]))
	if trader and (int(Game.stock.get(item, 0)) > 0 or Items.kind(item) == "ammo"):
		return _at_npc("kuzmich")
	return _nearest(_crates().filter(func(c): return _holds(c, item)).map(func(c): return c.global_position))

## A story job asks for things the flats must give: make sure enough unsearched crates hold them,
## the nearest ones to the camp first (not in the camp itself), so its step always has a place.
func seed_crates(j: Dictionary) -> void:
	var cs := _crates().filter(func(c): return is_instance_valid(c) and not c.searched and c.global_position.distance_to(Game.camp) > 15.0)
	if cs.is_empty():
		return
	cs.sort_custom(func(a, b): return a.global_position.distance_squared_to(Game.camp) < b.global_position.distance_squared_to(Game.camp))
	for k in j.get("need", {}):
		if not Items.THINGS.has(k):
			continue
		var want := int(j["need"][k]) - _count(k) - int(Game.stash.get(k, 0))
		for c in _crates():
			if _holds(c, k):
				for x in c.contents:
					if x.get("kind", "") == "item" and x.get("name", "") == k:
						want -= 1
		var i := 0
		while want > 0:
			cs[mini(i, cs.size() - 1)].contents.append({"kind": "item", "name": k})
			want -= 1
			i += 1

func _progress(j: Dictionary) -> String:
	if is_ready(j):
		return tr("report to %s") % tr(NAMES[j["to"]])
	match str(j["kind"]):
		"hunt": return tr("%d left") % int(j["left"])
		"bolts": return tr("%d of %d") % [j["seen"].size(), int(j["n"])]
		"fetch":
			if not j.get("need", {}).is_empty():
				return _need_text(j["need"])
	return ""

## The ordinary job the minimap follows: the chosen one, else the first one taken.
## (The story's jobs are missions: story.gd shows all of them, always.)
func tracked_job() -> Dictionary:
	var first := {}
	for j in active:
		if j.get("story", false):
			continue
		if str(j["id"]) == tracked:
			return j
		if first.is_empty():
			first = j
	if not first.is_empty():
		tracked = str(first["id"])
	return first

func ordinary() -> Array:
	return active.filter(func(j): return not j.get("story", false))

## Follow this job on the minimap (from the PDA's task page).
func track(id: String) -> void:
	tracked = id
	var j := tracked_job()
	if not j.is_empty():
		Sfx.quiet_notify(tr("Following: %s") % title_of(j))

## The steps of a job for the PDA: [[text, done], ...]. The last one is always going back.
func steps(j: Dictionary) -> Array:
	var out: Array = []
	var place := _label(str(j.get("place", ""))) if str(j.get("place", "")) != "" else ""
	match str(j["kind"]):
		"hunt":
			var n := int(j.get("n", 1))
			out.append([tr("Kill %d %s at %s  (%d of %d)") % [n, tr(PLURAL.get(str(j.get("mob", "")), "mutants")), tr(place), n - maxi(0, int(j.get("left", 0))), n], int(j.get("left", 1)) <= 0])
		"measure":
			out.append([tr("Stand in %s with the sensor until it has read the field") % tr(place), bool(j.get("measured", false))])
		"bolts":
			out.append([tr("Throw bolts into %d different anomalies  (%d of %d)") % [int(j.get("n", 3)), j.get("seen", []).size(), int(j.get("n", 3))], is_ready(j)])
		"goto":
			out.append([tr(str(j["find"])) if j.has("find") else tr("Find the package at %s") % tr(place), is_ready(j)])
		_:
			var need: Dictionary = j.get("need", {})
			for k in need:
				var n := int(need[k])
				var t := tr("artifacts (any kind)") if k == "art:*" else tr(Items.title(k))
				out.append([tr("Get %d x %s  (%d of %d)") % [n, t, mini(_count(k), n), n] + tr(str(j.get("how", {}).get(k, ""))), _count(k) >= n])
			if need.is_empty():
				out.append([tr(str(j.get("text", j["title"]))), is_ready(j)])
	out.append([tr(str(j["back"])) if j.has("back") else tr("Go back to %s") % tr(NAMES.get(str(j["to"]), str(j["to"]))), false])
	return out

## The first step not done yet.
func current_step(j: Dictionary) -> String:
	for st in steps(j):
		if not st[1]:
			return str(st[0])
	return ""

## For the minimap: [{"pos": Vector3, "label": String, "who": String}] of where the tracked ordinary job leads.
func markers() -> Array:
	var j := tracked_job()
	if j.is_empty():
		return []
	var t := target(j)
	if t["pos"] == Vector3.INF:
		return []
	return [{"pos": t["pos"], "label": title_of(j), "who": t["who"]}]

## The tracked ordinary job and the step you are on, for the corner of the screen.
func task_line() -> String:
	var j := tracked_job()
	if j.is_empty():
		return ""
	var step := current_step(j)
	return title_of(j) + ("\n" + step if step != "" else "")

func _sync() -> void:
	var ts: PackedStringArray = []
	for j in active.slice(0, 3):
		ts.append("%s (%s)" % [j["title"], NAMES[j["giver"]]])
	Game.story["tasks"] = "; ".join(ts)

# ------------------------------------------------------------------ dialogue
## Whoever died for good leaves their part in the story to the next one: the work must go on.
func stand_in(vid: String) -> String:
	var n = _npc(vid)
	if n == null or n.alive:
		return vid
	for v in ["belov", "vera", "grisha", "tolik", "kuzmich"]:
		var o = _npc(v)
		if o and o.alive:
			return v
	return vid

func _hand_over(j: Dictionary) -> void:
	for k in ["giver", "to"]:
		if j.has(k) and stand_in(str(j[k])) != str(j[k]):
			j[k] = stand_in(str(j[k]))
			j.erase("offer_step")            # (it names the dead)

## Somebody died: their story jobs and the ones to be reported to them pass on, their offers are gone.
func reassign() -> void:
	offers = offers.filter(func(j): return j.get("story", false) or stand_in(str(j["giver"])) == str(j["giver"]))
	for j in offers + active:
		_hand_over(j)
	_sync()

func _npc(vid: String):
	for n in Game.npcs:
		if is_instance_valid(n) and n.voice_id == vid:
			return n
	return null

func _up(n) -> bool:
	return n.alive and not ("downed" in n and n.downed)

func _offer_for(vid: String) -> Dictionary:
	var best := {}
	for j in offers:
		if j["giver"] == vid and (best.is_empty() or j.get("story", false) and not best.get("story", false)):
			best = j
	return best

## The job to ask about at this stalker: one ready to hand in here, else one they gave or wait for.
func _about_for(vid: String) -> Dictionary:
	var other := {}
	for j in active:
		if j["to"] == vid and is_ready(j):
			return j
		if other.is_empty() and (j["giver"] == vid or j["to"] == vid):
			other = j
	return other

func topics(npc) -> Array:
	var vid: String = npc.voice_id
	var out: Array = []
	if not _up(npc):
		return out
	if not _offer_for(vid).is_empty():
		out.append({"id": "job_ask", "ask": "Got any work?", "action": "f:Jobs:work"})
	if not _about_for(vid).is_empty():
		out.append({"id": "job_about", "ask": "About the job...", "action": "f:Jobs:about"})
	return out

func on_option(npc, t: Dictionary) -> String:
	var vid: String = npc.voice_id
	if str(t.get("action", "")).get_slice(":", 2) == "about":
		return _about(vid)
	var j := _offer_for(vid)
	if j.is_empty():
		var l: Array = _d.get("none", {}).get(vid, ["Nothing."])
		return str(l.pick_random())
	accept(j)
	return str(j["text"])

func accept(j: Dictionary) -> void:
	offers.erase(j)
	j["state"] = "active"
	active.append(j)
	match str(j["kind"]):
		"measure": Items.give("q:sensor", 1)
		"goto": _spawn_pickup(j)
		"fetch":
			if j.get("story", false):
				seed_crates(j)
	Game.notify.emit((tr("New mission: %s") if j.get("story", false) else tr("New side quest: %s")) % title_of(j))
	if not j.get("story", false) and not active.any(func(a: Dictionary) -> bool: return str(a["id"]) == tracked and not a.get("story", false)):
		tracked = str(j["id"])
	Game.log_event("Newbie took a job from %s: %s." % [NAMES[j["giver"]], j["title"]])
	_sync()

func _about(vid: String) -> String:
	var j := _about_for(vid)
	if j.is_empty():
		return "..."
	if j["to"] == vid and is_ready(j):
		return hand_in(j)
	var hint := str(j.get("remind", ""))
	if hint == "" or not j.get("story", false):
		hint = _hint(str(j["kind"]), {"what": _aloud(j.get("need", {})), "place": _label(str(j.get("place", ""))),
			"left": NUMBERS[clampi(int(j.get("n", 0)) - j.get("seen", []).size(), 0, 6)]}) if not is_ready(j) else "Go to %s." % NAMES[j["to"]]
	return str(_d.get("remind", {}).get(vid, "")) + hint

func _hint(kind: String, rep: Dictionary) -> String:
	return _fill(_d.get("hints", {}).get(kind, ""), rep)

## Every line the stalkers can say about jobs, for voice/bake_vo.py: [[voice, text], ...].
func spoken() -> Array:
	var out: Array = [["newbie", "Got any work?"], ["newbie", "About the job..."]]
	var pre: Dictionary = _d["remind"]
	for id in _d["jobs"]:
		var j: Dictionary = _d["jobs"][id]
		var to: String = j.get("to", j["giver"])
		out.append([j["giver"], j["text"]])
		out.append([to, j["done"]])
		for vid in ([to] if to == j["giver"] else [j["giver"], to]):
			out.append([vid, pre[vid] + str(j["remind"])])
	for k in ["none", "done"]:
		for vid in _d[k]:
			for s in _d[k][vid]:
				out.append([vid, s])
	var say := func(vid: String, key: String, kind: String, rep: Dictionary) -> void:
		for t in _d["ordinary"][key]:
			out.append([vid, _fill(t["text"], rep)])
		out.append([vid, pre[vid] + _hint(kind, rep)])
	for vid in FETCH:
		for p in FETCH[vid]:
			for n in range(p[1], p[2] + 1):
				say.call(vid, vid + ".fetch", "fetch", {"what": _aloud({p[0]: n})})
	for a in Items.ARTS:
		say.call("kuzmich", "kuzmich.art", "fetch", {"what": _aloud({"art:" + a: 1})})
	for c in Items.AMMO:
		for n in [2, 3]:
			say.call("tolik", "tolik.fetch", "fetch", {"what": _aloud({"ammo:" + c: Items.lot("ammo:" + c) * n})})
	for p in PARCELS + _places("field_"):
		say.call("kuzmich", "kuzmich.goto", "goto", {"place": _label(p)})
	for p in LAIRS.keys() + _places("field_"):
		for m in LAIRS.get(p, FIELD_MOBS):
			say.call("belov", "belov.hunt", "hunt", {"place": _label(p), "mob": PLURAL[m]})
	for p in _places("field_"):
		say.call("grisha", "grisha.measure", "measure", {"place": _label(p)})
	for n in [2, 3]:
		say.call("tolik", "tolik.bolts", "bolts", {"n": NUMBERS[n], "left": NUMBERS[n]})
	out.append(["tolik", pre["tolik"] + _hint("bolts", {"left": NUMBERS[1]})])
	return out

## Take what the job needs, pay, and say the stalker's line.
func hand_in(j: Dictionary) -> String:
	_take(j.get("need", {}))
	var r: Dictionary = j["reward"]
	if int(r.get("money", 0)) > 0:
		Game.add_money(int(r["money"]), title_of(j))
	for k in r.get("items", {}):
		Items.give(k, int(r["items"][k]))
		Sfx.quiet_notify(tr("Got: %d x %s") % [int(r["items"][k]), tr(Items.title(k))])
	active.erase(j)
	_drop(str(j["id"]))
	Game.jobs_done += 1
	Game.tally("jobs")
	Game.log_event("Newbie finished the job \"%s\" for %s." % [j["title"], NAMES[j["giver"]]])
	_sync()
	var line := str(j.get("done", ""))
	if line == "":
		line = str(_d.get("done", {}).get(str(j["to"]), ["Good."]).pick_random())
	job_done.emit(j)
	return line

# ------------------------------------------------------------------ the world side
func _place_pos(p: String, fallback: Vector3) -> Vector3:
	return Game.places[p]["pos"] if Game.places.has(p) else fallback

func _floor(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 4.0, Game.LAYER_WORLD)
	var h: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
	return h["position"] if not h.is_empty() else p

func _spawn_pickup(j: Dictionary) -> void:
	var id := str(j["id"])
	if _pickups.has(id) and is_instance_valid(_pickups[id]):
		return
	var item: String = j["need"].keys()[0]
	var p := Pickup.new()
	p.item = item
	p.job = id
	p.taken = func(i: String) -> void:
		for a in active:
			if a["id"] == i:
				a["taken"] = true
		_sync()
	main.add_child(p)
	# no such place (yet): near the camp, so the job can still be done
	p.global_position = _floor(_place_pos(str(j.get("place", "")), Game.camp + Vector3(6, 0, 10)))
	_pickups[id] = p

func _drop(id: String) -> void:
	for d in [_pickups, _marks]:
		if d.has(id):
			if is_instance_valid(d[id]):
				d[id].queue_free()
			d.erase(id)
	_mobs.erase(id)

func _spawn_hunt(j: Dictionary) -> void:
	var c: Vector3 = Game.places[j["place"]]["pos"]
	var list: Array = []
	var n := int(j["left"])
	for i in n:
		var a := TAU * i / n + randf()
		var at := _floor(c + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 5.0))
		var m = main._spawn_monster(str(j["mob"]), at)
		if m.has_method("guard"):
			m.guard(c, 30.0)
		list.append(m)
	_mobs[str(j["id"])] = list
	j["spawned"] = true

func _count_kill(m) -> void:
	if m == null or not is_instance_valid(m) or m.has_meta("job_counted"):
		return
	for j in active:
		if str(j["kind"]) == "hunt" and _mobs.get(str(j["id"]), []).has(m):
			m.set_meta("job_counted", true)
			j["left"] = int(j["left"]) - 1
			if int(j["left"]) <= 0:
				Game.notify.emit(tr("Hunt done. Report to %s.") % tr(NAMES[j["to"]]))
			_sync()

## The player threw a bolt into this anomaly (anomaly.gd calls it).
func bolt_in(a: Node3D) -> void:
	var key := "%d,%d" % [roundi(a.global_position.x), roundi(a.global_position.z)]
	for j in active:
		if str(j["kind"]) == "bolts" and not j["seen"].has(key):
			j["seen"].append(key)
			if is_ready(j):
				Game.notify.emit(tr("Bolts done. Report to %s.") % tr(NAMES[j["to"]]))
			else:
				Game.notify.emit(tr("Anomaly %d of %d") % [j["seen"].size(), int(j["n"])])

func _process(delta: float) -> void:
	var pl = Game.player
	if main == null or not main.started or pl == null or not is_instance_valid(pl) or pl.dead:
		return
	_measure(delta)
	_t += delta
	if _t < 0.4:
		return
	_t = 0.0
	_hunts()

func _hunts() -> void:
	var pl: Node3D = Game.player
	for j in active:
		if str(j["kind"]) != "hunt" or int(j["left"]) <= 0 or not Game.places.has(j["place"]):
			continue
		var id := str(j["id"])
		var list: Array = _mobs.get(id, [])
		for m in list:
			if is_instance_valid(m) and m.dead:
				_count_kill(m)
		if j.get("spawned", false) and not list.any(func(m): return is_instance_valid(m) and not m.dead):
			j["spawned"] = false       # they are gone (fled at dawn, or this is a loaded game): bring the rest back
		if not j.get("spawned", false):
			var c: Vector3 = Game.places[j["place"]]["pos"]
			if Vector2(pl.global_position.x, pl.global_position.z).distance_to(Vector2(c.x, c.z)) < NEAR_LAIR and int(j["left"]) > 0:
				_spawn_hunt(j)

func _measure(delta: float) -> void:
	var pl: Node3D = Game.player
	var hit := false
	for j in active:
		if str(j["kind"]) != "measure" or j.get("measured", false) or not Game.places.has(j["place"]):
			continue
		var pc: Dictionary = Game.places[j["place"]]
		var c: Vector3 = pc["pos"]
		if Vector2(pl.global_position.x, pl.global_position.z).distance_to(Vector2(c.x, c.z)) <= maxf(float(pc.get("r", 6.0)), 4.0) and Items.count("q:sensor") > 0:
			hit = true
			_inside += delta
			if _inside >= MEASURE_SEC:
				_finish_measure(j)
	if not hit:
		_inside = 0.0

func _finish_measure(j: Dictionary) -> void:
	_inside = 0.0
	j["measured"] = true
	Items.give("q:sensor", -1)
	_leave_sensor(j)
	Game.notify.emit(tr("The sensor is measuring. Report to %s.") % tr(NAMES[j["to"]]))
	_sync()

func _leave_sensor(j: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.12, 0.16)
	mi.mesh = bm
	mi.material_override = Game.flat(Color(1.0, 0.7, 0.26), 0.5, 1.5)
	main.add_child(mi)
	mi.global_position = _floor(Game.places[j["place"]]["pos"]) + Vector3(0, 0.06, 0)
	_marks[str(j["id"])] = mi

# ------------------------------------------------------------------ saving
func save_state() -> Dictionary:
	return {"offers": offers, "active": active, "n": _n, "tracked": tracked}

func load_state(d: Dictionary) -> void:
	for id in _pickups.keys() + _marks.keys():
		_drop(str(id))
	offers = _clean(d.get("offers", []))
	active = _clean(d.get("active", []))
	_n = int(d.get("n", 0))
	tracked = str(d.get("tracked", ""))
	for j in active:
		if str(j["kind"]) == "goto" and not j.get("taken", false) and not is_ready(j):
			_spawn_pickup(j)
		if str(j["kind"]) == "measure" and j.get("measured", false) and Game.places.has(j["place"]):
			_leave_sensor(j)
		if str(j["kind"]) == "fetch" and j.get("story", false):
			seed_crates.call_deferred(j)
		j["spawned"] = false
	reassign()

## Jobs after a trip through JSON: whole numbers come back as floats.
func _clean(list: Array) -> Array:
	var out: Array = []
	for j in list:
		if not j is Dictionary or not NAMES.has(str(j.get("giver", ""))):
			continue
		for k in ["n", "left"]:
			if j.has(k):
				j[k] = int(j[k])
		for k in ["need"]:
			for i in j.get(k, {}):
				j[k][i] = int(j[k][i])
		var r: Dictionary = j.get("reward", {})
		r["money"] = int(r.get("money", 0))
		for i in r.get("items", {}):
			r["items"][i] = int(r["items"][i])
		out.append(j)
	return out

# ------------------------------------------------------------------ test
func _fake_places() -> void:
	var c := Game.camp
	var spots := {"heli": [60, 40], "heli_note": [62, 42], "lab": [-40, 30], "lab_notes": [-42, 32], "lab_lair": [-45, 28], "depot": [30, -70],
		"garages": [-70, -20], "roof": [20, 20], "deadwood": [-100, 80], "field_1": [50, 60], "field_2": [-60, -60], "radio": [4, 6]}
	for p in spots:
		if not Game.places.has(p):
			Game.places[p] = {"pos": c + Vector3(spots[p][0], 0, spots[p][1]), "label": "the " + p.replace("_", " "), "r": 8.0}
			print("[test] (made up the place %s)" % p)

func _check(what: String, ok: bool) -> void:
	print("[test] %s: %s" % [what, "ok" if ok else "FAILED"])

## Offer, take and hand in every kind of job.
func selftest() -> void:
	_fake_places()
	var pl: Node3D = Game.player
	offers.clear()
	active.clear()
	print("[test] jobs offered at the start: ordinary ones are made each dawn")
	_new_day()
	var got := {}
	for j in offers:
		got[j["giver"]] = j["kind"]
	print("[test] today's offers: ", got)
	_check("somebody has work", not offers.is_empty())
	offers.clear()
	var cases := [["fetch", "vera", _b_fetch], ["goto", "kuzmich", _b_goto], ["hunt", "belov", _b_hunt], ["measure", "grisha", _b_measure], ["bolts", "tolik", _b_bolts], ["art", "kuzmich", _b_art]]
	Game.day = 3
	for c in cases:
		var j: Dictionary = c[2].call(c[1])
		_check("%s job built (%s)" % [c[0], c[1]], not j.is_empty())
		if j.is_empty():
			continue
		add_offer(j, false)
		var npc = _npc(c[1])
		var ask := _find(topics(npc), "Got any work?")
		_check("%s: option \"Got any work?\" shown" % c[0], not ask.is_empty())
		print("[test]   offer: ", on_option(npc, ask))
		_check("%s: active" % c[0], active.has(j))
		var rem := _about(c[1])
		print("[test]   reminder: ", rem)
		var money := Game.money
		match c[0]:
			"fetch", "art":
				for k in j["need"]:
					Items.give(k if k != "art:*" else "art:thorns", int(j["need"][k]))
			"goto":
				var pk: Node = _pickups.get(j["id"])
				_check("goto: pickup spawned", pk != null and is_instance_valid(pk))
				_check("goto: pickup is at the place", pk.global_position.distance_to(Game.places[j["place"]]["pos"]) < 3.0)
				pk.interact(pl)
				await get_tree().process_frame
			"hunt":
				pl.global_position = _floor(Game.places[j["place"]]["pos"]) + Vector3(0, 0.5, 30)
				_hunts()
				var list: Array = _mobs.get(j["id"], [])
				_check("hunt: %d mutants spawned at the lair" % list.size(), list.size() == int(j["n"]))
				for m in list:
					m.dead = true
					Game.killed.emit(m, true)
				_check("hunt: all counted", is_ready(j))
				for m in list:
					m.queue_free()
				pl.global_position = Game.camp + Vector3(0, 0.5, 6)
			"measure":
				_check("measure: sensor given", Items.count("q:sensor") == 1)
				pl.global_position = _floor(Game.places[j["place"]]["pos"]) + Vector3(0, 0.5, 0)
				_measure(MEASURE_SEC + 0.1)
				_check("measure: done after 5 s, sensor left", is_ready(j) and Items.count("q:sensor") == 0 and _marks.has(j["id"]))
				pl.global_position = Game.camp + Vector3(0, 0.5, 6)
			"bolts":
				for i in int(j["n"]):
					var a := Node3D.new()
					main.add_child(a)
					a.global_position = Game.camp + Vector3(10 * i, 0, 40)
					bolt_in(a)
					bolt_in(a)               # the same one twice does not count
					a.queue_free()
		_check("%s: ready" % c[0], is_ready(j))
		var about := _find(topics(npc), "About the job...")
		_check("%s: option \"About the job...\" shown" % c[0], not about.is_empty())
		print("[test]   handed in: ", on_option(npc, about))
		_check("%s: paid %d" % [c[0], int(j["reward"]["money"])], Game.money - money == int(j["reward"]["money"]))
		_check("%s: gone from active" % c[0], not active.has(j))
		Items.give("art:thorns", -Items.count("art:thorns"))
	print("[test] jobs done so far: ", Game.jobs_done)
	# saving
	var j2 := _b_hunt("belov")
	add_offer(j2, false)
	var j3 := _b_goto("kuzmich")
	add_offer(j3, false)
	accept(j3)
	var s := JSON.stringify(save_state())
	var back = JSON.parse_string(s)
	var before := [offers.size(), active.size()]
	load_state(back)
	_check("save and load keep %s offers and active jobs" % str(before), [offers.size(), active.size()] == before)
	_check("the pickup is back after loading", _pickups.has(j3["id"]))
	_check("the minimap has a marker and a line", markers().size() == 1 and task_line() != "")
	# a story job is a mission: never the tracked ordinary job
	var sj := add_offer({"giver": "belov", "to": "grisha", "kind": "fetch", "title": "Story test", "text": "", "need": {"old radio": 1}}, true)
	accept(sj)
	_check("a story job is not the tracked ordinary job", tracked_job() != sj and not ordinary().has(sj))
	var tg := target(sj)
	print("[test]   story fetch leads to ", tg)
	_check("a story fetch has a place to go (a crate)", tg["pos"] != Vector3.INF or _crates().is_empty())
	active.erase(sj)
	print("[test]   line: ", task_line())

func _find(list: Array, ask: String) -> Dictionary:
	for t in list:
		if t["ask"] == ask:
			return t
	return {}
