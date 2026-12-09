extends Node
## Global game state, event log and asset helpers (autoload "Game").

signal event_logged(text: String)
signal notify(text: String)          # small HUD message
signal say(speaker: String, text: String, radio: bool)  # subtitle line

const MIN_PER_SEC := 1.5             # game minutes per real second (24 h = 16 min)
const DAWN := 5.5 * 60.0
const DUSK := 21.0 * 60.0

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_NPC := 4
const LAYER_MONSTER := 8

var minutes := 8.0 * 60.0
var day := 1
var time_scale := 1.0

var money := 200
var ammo := 90                     # reserve rounds
var medkits := 1
var loot := {}                     # item name -> count
var upg := {"damage": 0, "mag": 0, "armor": 0, "fence": 0}

var base_hp := 1000.0
var kills_tonight := 0
var npc_kills_tonight := 0
var total_kills := 0
var events: Array[String] = []

# emission: 0 none, 1 warning, 2 storm
var emission := 0
var emission_at := -1.0
var emission_t := 0.0

var player: Node3D
var npcs: Array = []
var monsters: Array = []
var shelters: Array = []
var tts_on := false
var test_mode := false
var camp := Vector3.ZERO
var launch := ""              # what to do once the scene has loaded: "", "new", "continue"

const LOOT := {
	"scrap copper": 35, "canned food": 25, "vodka": 40, "old radio": 90,
	"gas mask filter": 60, "Soviet medals": 150, "anomalous crystal": 600,
}

func _ready() -> void:
	_setup_input()

## Start over without losing the people already in the scene.
func reset_keep_scene() -> void:
	var keep := [npcs.duplicate(), monsters.duplicate(), shelters.duplicate()]
	reset()
	npcs.assign(keep[0])
	monsters.assign(keep[1])
	shelters.assign(keep[2])
	log_event("Newbie arrived at the outpost this morning, a fresh face in the Zone.")

func reset() -> void:
	minutes = 8.0 * 60.0
	day = 1
	time_scale = 1.0
	money = 200
	ammo = 90
	medkits = 1
	loot = {}
	upg = {"damage": 0, "mag": 0, "armor": 0, "fence": 0}
	base_hp = 1000.0
	kills_tonight = 0
	total_kills = 0
	events.clear()
	emission = 0
	emission_at = -1.0
	emission_t = 0.0
	npcs.clear()
	monsters.clear()
	shelters.clear()

## Everything worth keeping between sessions.
func save_state() -> Dictionary:
	var d := {}
	for k in ["minutes", "day", "money", "ammo", "medkits", "loot", "upg", "base_hp", "kills_tonight", "npc_kills_tonight", "total_kills", "events", "emission_at"]:
		d[k] = get(k)
	return d

func load_state(d: Dictionary) -> void:
	for k in ["minutes", "money", "ammo", "medkits", "base_hp", "emission_at", "day", "kills_tonight", "npc_kills_tonight", "total_kills"]:
		if d.has(k):
			set(k, int(d[k]) if typeof(get(k)) == TYPE_INT else float(d[k]))
	for k in ["loot", "upg"]:
		var out := {}
		for n in d.get(k, {}):
			out[n] = int(d[k][n])
		set(k, out)
	events.clear()
	for e in d.get("events", []):
		events.append(str(e))

func base_hp_max() -> float:
	return 1000.0 * (1.0 + 0.5 * upg["fence"])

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
		v += int(LOOT.get(k, 10)) * int(loot[k])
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

func add_money(v: int, why: String) -> void:
	money += v
	notify.emit("+%d RUB  %s" % [v, why])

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
func mat(name: String, world := 3.0, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [name, world, tint]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	var base := "res://assets/tex/" + name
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

var _snd_cache := {}
func snd(name: String, loop := false) -> AudioStream:
	var key := name + str(loop)
	if _snd_cache.has(key):
		return _snd_cache[key]
	var s := AudioStreamOggVorbis.load_from_file("res://assets/sfx/%s.ogg" % name)
	if s:
		s.loop = loop
	_snd_cache[key] = s
	return s

## One-shot positional sound.
func play3d(parent: Node, at: Vector3, stream: AudioStream, db := 0.0, pitch := 1.0) -> void:
	if stream == null or parent == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.max_distance = 220.0
	p.unit_size = 12.0
	parent.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()

## Procedural gunshot (noise burst with fast decay), cached.
var _shot: AudioStreamWAV
func gunshot() -> AudioStreamWAV:
	if _shot:
		return _shot
	var rate := 22050
	var n := int(rate * 0.35)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 18.0) + 0.25 * exp(-t * 4.0)
		var noise := randf() * 2.0 - 1.0
		lp = lp + (noise - lp) * (0.55 if t < 0.02 else 0.18)
		var thump := sin(t * 2.0 * PI * (90.0 - t * 120.0)) * exp(-t * 25.0)
		var v := clampf((lp * 0.9 + thump * 0.8) * env, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 30000.0))
	_shot = AudioStreamWAV.new()
	_shot.format = AudioStreamWAV.FORMAT_16_BITS
	_shot.mix_rate = rate
	_shot.data = data
	return _shot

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
func _setup_input() -> void:
	var keys := {
		"fwd": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D,
		"jump": KEY_SPACE, "sprint": KEY_SHIFT, "interact": KEY_E,
		"reload": KEY_R, "flashlight": KEY_F, "medkit": KEY_H,
		"fast": KEY_T, "tts": KEY_V, "help": KEY_F1,
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[a]
			InputMap.action_add_event(a, ev)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", mb)
