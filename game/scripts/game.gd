extends Node
## Global game state, event log and asset helpers (autoload "Game").

signal event_logged(text: String)
signal notify(text: String)          # small HUD message
signal hurt_from(at: Vector3)        # something hit the player from there
signal hit_marked(kill: bool, head: bool)   # the player hit a mutant
signal say(speaker: String, text: String, radio: bool)  # subtitle line
# the campaign (docs/campaign.md)
signal dusk
signal dawn
signal emission_started
signal emission_ended
signal killed(m: Node3D, by_player: bool)   # a mutant died
signal stalker_down(npc: Node3D)            # a stalker fell (they can be got up again)
signal gained(id: String, n: int)           # the player got (or lost, n < 0) something

const MIN_PER_SEC := 1.5             # game minutes per real second (24 h = 16 min)
const DAWN := 5.5 * 60.0
const DUSK := 21.0 * 60.0

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_NPC := 4
const LAYER_MONSTER := 8
const LAYER_BODY := 16              # dead mutants: only to be pointed at

var minutes := 8.0 * 60.0
var day := 1
var time_scale := 1.0

var money := 200
var guns := {"ak": 30, "pm": 8}    # the ones you own -> rounds in them
var slots: Array = ["ak", "", "pm"]    # 1 the main gun (all others are weighed against it), 2 the second, 3 a pistol
var heal_pick := "medkit"          # what H uses: "medkit" or "canned food"
var rad_pick := "anti-rad"         # what X uses: "anti-rad" or "vodka"
var rounds := {"5.45x39": 90, "9x18": 32}       # spare ones, by calibre
var stock := {}                    # what Kuzmich has
var trader_money := 0
var bodies: Array = []             # dead mutants nobody has cut up yet
var medkits := 1
var loot := {}                     # item name -> count
var upg := {"mag": 0, "fence": 0, "belt": 0}
var suit := "jacket"               # what you wear (Items.SUITS), "" nothing; the others are in the loot as "suit:<id>"
var suits_had: Array = ["jacket"]  # every suit you ever owned: Kuzmich moves on to the next one

var base_hp := 1000.0
var rad := 0.0                     # radiation dose, 0…100
var stash := {}                    # what lies in the locker in the bunker: item -> count
var defences := {}                 # what has been built: "wire", "mg", "flares", "lights" -> level
var night_kind := ""               # tonight: "", "pack", "horde", "fog", "siege"
var mist_override := -1.0          # forces the mist (a fog night), -1: weather decides
var places := {}                   # name -> {"pos": Vector3, "label": String, "r": float, ["rad": per second]}
var story := {"chapter": 0}       # the story's flags (story.gd)
var belt: Array = []                # artifacts you wear (Items.ARTS ids); they lie in the loot as well
var stats := {}                     # your record: what -> how much (see Rank)
var artifacts_found := 0
var jobs_done := 0
var kills_tonight := 0
var npc_kills_tonight := 0
var total_kills := 0
var events: Array[String] = []

# emission: 0 none, 1 warning, 2 storm
var emission := 0
var emission_at := -1.0
var emission_t := 0.0
var em_vis := 0.0                   # how much of the storm is seen and heard: rises with it, fades out after it

# the surroundings, each 0…1 (weather.gd)
var rain := 0.0
var wind := 0.22
var overcast := 0.15
var mist := 0.0
var wet := 0.0               # how soaked the ground is
var indoors := 0.0
var forest := 0.0
var edge := 0.0              # close to the end of the map

var player: Node3D
var npcs: Array = []
var monsters: Array = []
var shelters: Array = []
var tts_on := false
var test_mode := false
var camp := Vector3.ZERO
var launch := ""              # what to do once the scene has loaded: "", "new", "continue"


func _ready() -> void:
	_setup_input()

func reset() -> void:
	minutes = 8.0 * 60.0
	day = 1
	time_scale = 1.0
	money = 200
	guns = {"ak": 30, "pm": 8}
	slots = ["ak", "", "pm"]
	heal_pick = "medkit"
	rad_pick = "anti-rad"
	rounds = {"5.45x39": 90, "9x18": 32}
	stock = {}
	bodies.clear()
	medkits = 1
	loot = {}
	upg = {"mag": 0, "fence": 0, "belt": 0}
	suit = "jacket"
	suits_had = ["jacket"]
	base_hp = 1000.0
	rad = 0.0
	stash = {}
	defences = {}
	night_kind = ""
	mist_override = -1.0
	places = {}
	story = {"chapter": 0}
	belt = []
	stats = {}
	artifacts_found = 0
	jobs_done = 0
	kills_tonight = 0
	total_kills = 0
	events.clear()
	emission = 0
	emission_at = -1.0
	emission_t = 0.0
	em_vis = 0.0
	rain = 0.0
	wind = 0.22
	overcast = 0.15
	mist = 0.0
	wet = 0.0
	indoors = 0.0
	forest = 0.0
	edge = 0.0
	npcs.clear()
	monsters.clear()
	shelters.clear()

## The folder that holds llm/, voice/ and logs/: the repo root while
## developing, the folder of the .exe in a released build.
static func root() -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir()
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()

## Whether a sound is there. A released build has only the imported copy, not the .ogg.
static func has_ogg(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)

## A sound of its own (safe to set .loop on): the imported one, or the raw
## file if it hasn't been imported yet. Null if it's missing.
static func ogg(path: String) -> AudioStreamOggVorbis:
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStreamOggVorbis:
			return s.duplicate()
	if FileAccess.file_exists(path):
		return AudioStreamOggVorbis.load_from_file(path)
	return null

## Three places for guns from what was saved (old saves had two: the second one may be a pistol).
static func fit_slots(a: Array) -> Array:
	var out := ["", "", ""]
	for i in mini(3, a.size()):
		out[i] = str(a[i])
	if a.size() < 3 and out[1] != "" and not Guns.of(out[1]).get("long", false):
		out[2] = out[1]
		out[1] = ""
	return out

## Everything worth keeping between sessions.
func save_state() -> Dictionary:
	var d := {}
	for k in ["minutes", "day", "money", "guns", "slots", "heal_pick", "rad_pick", "rounds", "stock", "trader_money", "medkits", "loot", "upg", "suit", "suits_had", "base_hp", "kills_tonight", "npc_kills_tonight", "total_kills", "events", "emission_at",
			"rad", "stash", "defences", "night_kind", "artifacts_found", "jobs_done", "story", "belt", "stats"]:
		d[k] = get(k)
	return d

func load_state(d: Dictionary) -> void:
	for k in ["minutes", "money", "trader_money", "medkits", "base_hp", "emission_at", "day", "kills_tonight", "npc_kills_tonight", "total_kills",
			"rad", "artifacts_found", "jobs_done"]:
		if d.has(k):
			set(k, int(d[k]) if typeof(get(k)) == TYPE_INT else float(d[k]))
	night_kind = str(d.get("night_kind", ""))
	story = d.get("story", {"chapter": 0}) if d.get("story") is Dictionary else {"chapter": 0}
	for k in ["loot", "upg", "guns", "rounds", "stock", "stash", "defences"]:
		if not d.has(k):
			continue
		var out := {}
		for n in d.get(k, {}):
			out[n] = int(d[k][n])
		set(k, out)
	if d.has("slots"):
		slots = fit_slots(d["slots"])
	heal_pick = str(d.get("heal_pick", "medkit"))
	rad_pick = str(d.get("rad_pick", "anti-rad"))
	if d.has("ammo"):            # saved before there were other guns
		rounds = {"5.45x39": int(d["ammo"]), "9x18": int(d.get("pm_ammo", 24))}
		for i in int(upg.get("damage", 0)):      # nobody sells heavier rounds any more
			money += 300 * (i + 1)
	upg.erase("damage")
	suit = str(d.get("suit", "jacket"))
	if not Items.SUITS.has(suit):
		suit = ""
	suits_had = [suit] if suit != "" else []
	for k in d.get("suits_had", []):
		if not suits_had.has(str(k)):
			suits_had.append(str(k))
	for i in int(upg.get("armor", 0)):     # saved when armour was plates sewn into the jacket: the money back
		money += 350 * (i + 1)
	if int(upg.get("suit", 0)) >= 1 and not Items.has_suit("ozk"):    # the radiation suit was an upgrade then
		loot["suit:ozk"] = 1
		suits_had.append("ozk")
	upg.erase("armor")
	upg.erase("suit")
	for u in ["mag", "fence", "belt"]:
		upg[u] = int(upg.get(u, 0))
	belt = []
	for a in d.get("belt", []):
		if Items.ARTS.has(str(a)):
			belt.append(str(a))
	Items.fit_belt()
	stats = {}
	for k in d.get("stats", {}):
		stats[k] = float(d["stats"][k])
	if d.get("stats", {}).is_empty():       # a save from before there was a record: what is known of it
		stats = {"nights": float(maxi(0, day - 1)), "kills": float(total_kills), "arts": float(artifacts_found), "jobs": float(jobs_done)}
	events.clear()
	for e in d.get("events", []):
		events.append(str(e))

func base_hp_max() -> float:
	return 1000.0 * (1.0 + 0.5 * upg["fence"])

## How fast the clock runs now (times MIN_PER_SEC). The day is a little longer than
## it was and the sun takes its time to rise and set (about three real minutes of
## colour each), while deep night runs a little faster, so the night keeps its length.
func clock_rate(m := -1.0) -> float:
	if m < 0.0:
		m = minutes
	var to_dawn := absf(fposmod(m - DAWN + 720.0, 1440.0) - 720.0)       # minutes from sunrise
	var to_dusk := absf(fposmod(m - DUSK + 720.0, 1440.0) - 720.0)
	var dawn_w := 1.0 - smoothstep(55.0, 115.0, to_dawn if m >= DAWN or m < DAWN - 60.0 else to_dawn * 2.2)
	var dusk_w := 1.0 - smoothstep(55.0, 115.0, to_dusk if m <= DUSK or m > DUSK + 60.0 else to_dusk * 2.2)
	var base := 0.9 if m >= DAWN and m < DUSK else 1.8
	return lerpf(base, 0.3, maxf(dawn_w, dusk_w))

func is_night() -> bool:
	return minutes >= DUSK or minutes < DAWN

func clock_text() -> String:
	return "%02d:%02d" % [int(minutes / 60.0) % 24, int(minutes) % 60]

func part_of_day() -> String:
	var h := minutes / 60.0
	if h < 5.5: return "deep night"
	if h < 8.0: return "early morning"
	if h < 12.0: return "morning"
	if h < 17.0: return "afternoon"
	if h < 21.0: return "evening"
	return "night"

func log_event(t: String) -> void:
	events.append("Day %d %s: %s" % [day, clock_text(), t])
	if events.size() > 40:
		events.remove_at(0)
	event_logged.emit(t)

func recent_events(n := 10) -> String:
	if events.is_empty():
		return "(nothing notable yet; the player arrived this morning)"
	return "\n".join(events.slice(max(0, events.size() - n)))

func loot_value() -> int:
	var v := 0
	for k in loot:
		v += int(Items.price(k, true)) * int(loot[k])
	return v

func loot_text() -> String:
	if loot.is_empty():
		return "nothing"
	var parts: Array[String] = []
	for k in loot:
		parts.append("%d x %s" % [loot[k], k])
	return ", ".join(parts)

func alive_npc_names() -> String:
	var names: Array[String] = []
	for n in npcs:
		if is_instance_valid(n) and n.alive:
			names.append(n.npc_name)
	return ", ".join(names)

## Add to your record.
func tally(what: String, n := 1.0) -> void:
	if player and (player.get("cinema") or test_mode):
		return
	var was := Rank.now()
	stats[what] = float(stats.get(what, 0.0)) + n
	var r := Rank.now()
	if r > was:
		Sfx.ui("sting_night", -14.0)
		notify.emit(tr("New rank: %s. Kuzmich sells to you %d %% cheaper") % [Rank.title(r), roundi(Rank.discount() * 100.0)])

func add_money(v: int, why: String) -> void:
	money += v
	tally("earned", v)
	notify.emit("+%s  %s" % [Credit.text(v), tr(why)])

# ---------------------------------------------------------------- assets
var _tex_cache := {}
var _mat_cache := {}

func tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	# imported: compressed on the graphics card, with mipmaps
	var t := load(path) as Texture2D
	if t == null:
		push_warning("missing texture " + path)
		return null
	_tex_cache[path] = t
	return t

## Triplanar PBR material from assets/tex/<name>_*.jpg; `world` metres per tile.
## Walls, concrete and floors get an anti-tiling ShaderMaterial (shaders/triplanar.gdshader); metal, wood,
## rock and soil, and the few callers that cast the result to StandardMaterial3D, keep the plain one.
const AA_PREFIX := ["Concrete", "Plaster", "PaintedPlaster", "Bricks", "Asphalt", "Terrazzo"]
func mat(name: String, world := 3.0, tint := Color.WHITE) -> Material:
	var key := "%s|%s|%s" % [name, world, tint]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var base := "res://assets/tex/" + name
	var aa := false
	for pf in AA_PREFIX:
		if name.begins_with(pf):
			aa = true
	if name == "Concrete035" and ((world == 6.0 and tint == Color(0.55, 0.12, 0.08)) or (world == 8.0 and tint == Color(0.78, 0.76, 0.72))):
		aa = false      # world.gd duplicates these two as StandardMaterial3D
	if aa:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/triplanar.gdshader")
		sm.set_shader_parameter("albedo_tex", tex(base + "_Color.jpg"))
		sm.set_shader_parameter("normal_tex", tex(base + "_NormalGL.jpg"))
		sm.set_shader_parameter("rough_tex", tex(base + "_Roughness.jpg"))
		sm.set_shader_parameter("tint", tint)
		sm.set_shader_parameter("scale", 1.0 / world)
		sm.set_shader_parameter("turn", not (name.begins_with("Bricks") or name.begins_with("Concrete")))   # bricks and joints have a direction
		_mat_cache[key] = sm
		return sm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(base + "_Color.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = tex(base + "_NormalGL.jpg")
	m.roughness_texture = tex(base + "_Roughness.jpg")
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / world
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = m
	return m

func flat(c: Color, rough := 0.9, emit := 0.0) -> StandardMaterial3D:
	var key := "flat|%s|%s|%s" % [c, rough, emit]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mat_cache[key] = m
	return m

func load_glb(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_warning("could not load " + path)
		return null
	return doc.generate_scene(st) as Node3D

## Bounds of all meshes under n, in n's local space (n must be in the tree).
func local_aabb(n: Node3D) -> AABB:
	var inv := n.global_transform.affine_inverse()
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		# skinned meshes are drawn through their skeleton: use the raw bind-pose bounds
		var b: AABB = m3.get_aabb() if m3.skin != null else (inv * m3.global_transform) * m3.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out

# ---------------------------------------------------------------- input
## The keys you can change (menu.gd, Controls): action -> the key it starts with.
const KEYS := {
	"fwd": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
	"sprint": KEY_SHIFT, "crouch": KEY_CTRL, "jump": KEY_SPACE, "interact": KEY_E,
	"reload": KEY_R, "flashlight": KEY_F, "medkit": KEY_H, "antirad": KEY_X, "bolt": KEY_G, "weapon_other": KEY_Q,
	"bag": KEY_I, "pda": KEY_TAB, "map": KEY_M, "fast": KEY_T, "tts": KEY_V,
}

## The key an action is on now, as it is written on it.
func key_name(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return OS.get_keycode_string(e.physical_keycode)
	return "?"

## A prompt with "[E]" in it, with the key you really press.
func keyed(t: String) -> String:
	return t.replace("[E]", "[%s]" % key_name("interact").to_upper())

## Put an action on another key. The first key event of the action is replaced, a mouse wheel stays.
func bind(action: String, code: int) -> void:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			InputMap.action_erase_event(action, e)
	var ev := InputEventKey.new()
	ev.physical_keycode = code as Key
	InputMap.action_add_event(action, ev)

func _setup_input() -> void:
	var keys := KEYS.merged({"help": KEY_F1, "weapon1": KEY_1, "weapon2": KEY_2, "weapon3": KEY_3, "weapon4": KEY_4})
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[a]
			InputMap.action_add_event(a, ev)
	for b in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var w := InputEventMouseButton.new()
		w.button_index = b
		InputMap.action_add_event("weapon_other", w)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", mb)
	if not InputMap.has_action("aim"):
		InputMap.add_action("aim")
		var rb := InputEventMouseButton.new()
		rb.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event("aim", rb)
