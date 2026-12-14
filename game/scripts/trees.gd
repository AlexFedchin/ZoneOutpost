class_name Trees
extends RefCounted
## Every kind of tree, twice: in three dimensions for up close, and as pictures
## of that very tree from eight sides for far away. Each tree dissolves from one
## to the other on its own, FADE metres from you. After changing a tree here,
## run python dev/models/impostors.py to take its pictures again.

const FADE := 85.0
const DIR := "res://assets/impostor/"
const LEAF := {"sway": true, "gi": false, "moss": 0.0, "dirt": 0.25, "sat": 0.75, "shadow": true, "cell": 16.0, "fade": FADE}
const PACK := {"tint": Color(0.95, 1.0, 0.85), "bright": 0.85}
const YARD := {"tint": Color(1.15, 1.0, 0.68)}
# name: [model, what to pick from it, height, looks]
const KINDS := {
	"fir": ["forestpack", "/FirTree_", 17.0, PACK], "pine": ["forestpack", "/PineTree_", 18.0, PACK], "noble": ["forestpack", "/NobleFirTree_", 12.0, PACK],
	"birch1": ["forestpack", "/Birch1_", 16.0, PACK], "birch3": ["forestpack", "/Birch3_", 17.0, PACK], "maple": ["forestpack", "/Maple_", 15.0, PACK], "oak": ["forestpack", "/Oak_", 14.5, PACK],
	"yard1": ["birches", "birch-1", 11.0, YARD], "yard2": ["birches", "birch-2", 15.0, YARD], "yard4": ["birches", "birch-4", 13.0, YARD],
	"yardpine": ["pine", "", 15.0, {}],
}
static var _far := {}
static var _meta := {}

static func near(k: String) -> Dictionary:
	var s: Array = KINDS[k]
	var o: Dictionary = LEAF.merged(s[3]).merged({"size": s[2]})
	if s[1] != "":
		o["pick"] = s[1]
	return Kit.item(s[0], o)

## Width (and height) of the square its pictures show, in metres.
static func frame(it: Dictionary) -> float:
	var z: Vector3 = it["size"]
	return maxf(z.y, Vector2(z.x, z.z).length()) * 1.02

static func far(k: String) -> Dictionary:
	if _far.has(k):
		return _far[k]
	var it := {"key": "impostor " + k, "parts": [], "size": Vector3.ONE * 12.0, "ok": false, "opts": {"from": FADE, "cell": 32.0, "range": 1000.0, "gi": false, "shadow": true}}
	_far[k] = it
	if not ResourceLoader.exists(DIR + k + "_a.png"):
		return it
	var n := near(k)
	var s := frame(n)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(s, s)
	mesh.center_offset = Vector3(0, s * 0.5, 0)
	mesh.custom_aabb = AABB(Vector3(-s * 0.5, 0, -s * 0.5), Vector3(s, s, s))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/impostor.gdshader")
	m.set_shader_parameter("albedo_tex", load(DIR + k + "_a.png"))
	m.set_shader_parameter("normal_tex", load(DIR + k + "_n.png"))
	m.set_shader_parameter("noise_tex", Kit.noise())
	m.set_shader_parameter("size", s)
	m.set_shader_parameter("dirt", LEAF["dirt"])
	m.set_shader_parameter("fade_r", FADE)
	mesh.material = m
	it["parts"].append([mesh, Transform3D()])
	it["ok"] = true
	return it

## Plant one: both versions at the same spot.
const SHEDS := ["birch1", "birch3", "maple", "oak", "yard1", "yard2", "yard4"]

static func plant(k: String, xf: Transform3D, with_near := true) -> void:
	var g := Ground.current
	if g and k in SHEDS and g.district.grow(8.0).has_point(Vector2(xf.origin.x, xf.origin.z)):
		g.paint_litter(xf.origin.x, xf.origin.z, 4.2 * xf.basis.get_scale().x)
	var f := far(k)
	if with_near or not f["ok"]:
		Kit.add(near(k), xf)
	Kit.add(f, xf)
