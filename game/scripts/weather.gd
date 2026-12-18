class_name Weather
extends Node3D
## The weather, and where you are standing: fills in Game.rain, wind, overcast,
## mist, wet, indoors, forest. Also the rain itself and its lightning.

signal lightning(distance: float)

#               rain  wind  cloud mist
const KINDS := {
	"clear":   [0.0, 0.22, 0.15, 0.0],
	"cloudy":  [0.0, 0.45, 0.70, 0.1],
	"mist":    [0.0, 0.10, 0.55, 1.0],
	"drizzle": [0.4, 0.35, 0.85, 0.4],
	"rain":    [0.75, 0.55, 0.95, 0.3],
	"storm":   [1.0, 1.0, 1.0, 0.35],
}
const NEXT := {
	"clear": ["cloudy", "cloudy", "clear", "mist"],
	"cloudy": ["clear", "clear", "drizzle", "rain", "cloudy"],
	"mist": ["clear", "cloudy"],
	"drizzle": ["cloudy", "rain", "clear"],
	"rain": ["drizzle", "storm", "cloudy"],
	"storm": ["rain", "drizzle"],
}

var kind := "clear"
var fixed := false               # tests: stay as it is
var _left := 150.0               # game minutes until it changes
var _bolt := 10.0
var _mist_hold := 0.0            # seconds left of easing the mist back after a fog night
var _rain: GPUParticles3D
var _mesh_mat: StandardMaterial3D
var _roof: GPUParticlesCollisionHeightField3D
var _splash: GPUParticles3D
var _splash_mat: StandardMaterial3D
var _clouds: MeshInstance3D
var _drift := Vector2.ZERO
## How far you are into each outland place (outlands.gd), 0..1, fading in over ~50 m:
## the bog's mist, the dust round the derailed train, the camp's grey, the pump house's damp.
## main._update_sky and Mood lean the sky, the fog and the grading on these.
static var air := {"bog": 0.0, "dust": 0.0, "camp": 0.0, "damp": 0.0}
var _veils := {}                 # FogVolumes low over the places (volumetric fog: High and Ultra only)
const CLOUD_UP := 150.0          # metres above you

func _ready() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 9000
	_rain.lifetime = 0.95
	_rain.local_coords = false
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-16, -14, -16), Vector3(32, 20, 32))
	_rain.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.collision_base_size = 0.02
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(10, 0.5, 10)
	m.direction = Vector3(0.1, -1, 0.04)
	m.spread = 2.0
	m.initial_velocity_min = 13.0
	m.initial_velocity_max = 16.0
	m.gravity = Vector3(0, -4, 0)
	m.scale_min = 0.6
	m.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	m.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION     # a splash where each drop lands
	m.sub_emitter_amount_at_collision = 1
	_rain.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.45)
	_mesh_mat = StandardMaterial3D.new()
	_mesh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var soft := GradientTexture2D.new()           # soft sides and tapered ends, not a hard sliver
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.width = 16
	soft.height = 64
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color(1, 1, 1, 1))
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	_mesh_mat.albedo_texture = soft
	_mesh_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_mat.albedo_color = Color(0.7, 0.75, 0.8, 0.3)
	_mesh_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # none right in your eye
	_mesh_mat.distance_fade_min_distance = 0.5
	_mesh_mat.distance_fade_max_distance = 2.0
	q.material = _mesh_mat
	_rain.draw_pass_1 = q
	add_child(_rain)
	_splash = _splashes()
	add_child(_splash)
	_rain.sub_emitter = _rain.get_path_to(_splash)
	_clouds = make_clouds()
	add_child(_clouds)
	# roofs keep the rain off
	_roof = GPUParticlesCollisionHeightField3D.new()
	_roof.size = Vector3(34, 40, 34)
	_roof.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024
	_roof.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	add_child(_roof)

## Droplets thrown up where the rain lands, on the ground and on roofs (the rain's sub-emitter).
func _splashes() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 2400
	p.lifetime = 0.22
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 30, 40))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 55.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.4
	m.gravity = Vector3(0, -9.8, 0)
	m.scale_min = 0.5
	m.scale_max = 1.2
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.6))
	fade.add_point(Vector2(0.3, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = fade
	m.scale_curve = ct
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.05)
	_splash_mat = StandardMaterial3D.new()
	_splash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_splash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var dot := GradientTexture2D.new()
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.width = 16
	dot.height = 16
	dot.gradient = Gradient.new()
	dot.gradient.set_color(0, Color(1, 1, 1, 1))
	dot.gradient.set_color(1, Color(1, 1, 1, 0))
	_splash_mat.albedo_texture = dot
	_splash_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	_splash_mat.distance_fade_min_distance = 0.3
	_splash_mat.distance_fade_max_distance = 1.0
	q.material = _splash_mat
	p.draw_pass_1 = q
	return p

## A sheet high above that only casts shadows: the clouds' shade drifting over the ground (cloud_shadow.gdshader).
static func make_clouds() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cloud_shadow.gdshader")
	m.set_shader_parameter("noise_tex", Kit.noise())
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.extra_cull_margin = 400.0
	return mi

## Put the sheet between the sun and the ground round you, and let it drift with the wind.
static func place_clouds(mi: MeshInstance3D, sun: DirectionalLight3D, at: Vector3, drift: Vector2, cover: float) -> void:
	var dir := -sun.global_transform.basis.z           # the way the light travels
	mi.visible = sun.visible and dir.y < -0.14 and cover > 0.02
	if not mi.visible:
		return
	var back := Vector2(dir.x, dir.z) / -dir.y * CLOUD_UP
	mi.global_position = Vector3(at.x - back.x, at.y + CLOUD_UP, at.z - back.y).snapped(Vector3(8, 1, 8))
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter("drift", drift)
	m.set_shader_parameter("cover", cover)

func change(k: String, now := false) -> void:
	kind = k
	_left = randf_range(70.0, 200.0)
	if now:
		_blend(1.0)
		Game.wet = Game.rain

func _blend(k: float) -> void:
	var t: Array = KINDS[kind]
	var em := Game.em_vis
	Game.rain = lerpf(Game.rain, float(t[0]) * (1.0 - em), k)
	Game.wind = lerpf(Game.wind, lerpf(t[1], 1.0, em), k)
	RenderingServer.global_shader_parameter_set("zone_wind", Game.wind)
	Game.overcast = lerpf(Game.overcast, t[2], k)
	if Game.mist_override < 0.0 and _mist_hold <= 0.0:
		Game.mist = lerpf(Game.mist, float(t[3]) * (1.0 - em), k)

func tick(delta: float, player: Node3D, dayness: float) -> void:
	var dm := delta * Game.MIN_PER_SEC * Game.time_scale
	if not fixed:
		_left -= dm
		if _left <= 0.0:
			var l: Array = NEXT[kind]
			change(l[randi() % l.size()])
			if kind != "storm" and Game.minutes > 300.0 and Game.minutes < 450.0 and randf() < 0.5:
				change("mist")
	# a fog night forces the mist over ~20 s, and the weather takes it back the same way
	if Game.mist_override >= 0.0:
		_mist_hold = 20.0
		Game.mist = move_toward(Game.mist, Game.mist_override, delta / 20.0)
	elif _mist_hold > 0.0:
		_mist_hold -= delta
		var em := Game.em_vis
		Game.mist = move_toward(Game.mist, float(KINDS[kind][3]) * (1.0 - em), delta / 20.0)
	_blend(clampf(dm * 0.03, 0.0, 1.0))
	Game.wet = move_toward(Game.wet, 1.0 if Game.rain > 0.25 else 0.0, dm * (0.04 if Game.rain > 0.25 else 0.008))
	RenderingServer.global_shader_parameter_set("zone_wet", Game.wet)
	RenderingServer.global_shader_parameter_set("zone_rain", Game.rain)
	# where you are
	var p := player.global_position
	Game.indoors = lerpf(Game.indoors, 1.0 if player.shelter > 0 else 0.0, clampf(delta * 2.5, 0.0, 1.0))
	Game.forest = lerpf(Game.forest, smoothstep(-6.0, 12.0, maxf(maxf(-104.0 - p.x, p.x - 96.0), maxf(-97.0 - p.z, p.z - 122.0))), clampf(delta, 0.0, 1.0))
	Game.edge = smoothstep(150.0, 170.0, maxf(absf(p.x), absf(p.z)))
	_outlands(p, delta)
	# the bog and the pump house's yard stay wet whatever the sky does
	RenderingServer.global_shader_parameter_set("zone_wet", maxf(Game.wet, maxf(air["damp"] * 0.55, air["bog"] * 0.45)))
	# the rain falls round the camera
	var cam := get_viewport().get_camera_3d()
	if cam:
		_rain.global_position = cam.global_position + Vector3(0, 9.0, 0)
		var c := cam.global_position.snapped(Vector3(3, 100, 3))
		if Game.rain > 0.02 and _roof.global_position.distance_to(Vector3(c.x, 14, c.z)) > 4.5:
			_roof.global_position = Vector3(c.x, 14, c.z)
	var sun = get_parent().get("sun")
	if cam and sun is DirectionalLight3D:
		_drift += Vector2(0.89, 0.45) * (3.0 + Game.wind * 12.0) * delta * Game.time_scale
		place_clouds(_clouds, sun, cam.global_position, _drift, clampf(0.12 + Game.overcast * 0.6, 0.0, 0.75) * (1.0 - Game.em_vis))
	_rain.emitting = Game.rain > 0.03
	_rain.amount_ratio = clampf(Game.rain, 0.05, 1.0)
	_mesh_mat.albedo_color = Color(0.62, 0.66, 0.7, 0.3) * Color(lerpf(0.16, 0.85, dayness), lerpf(0.18, 0.85, dayness), lerpf(0.24, 0.85, dayness), 1.0)
	_splash_mat.albedo_color = Color(_mesh_mat.albedo_color, 0.45)
	if kind == "storm" and Game.rain > 0.6 and not get_tree().paused:
		_bolt -= delta
		if _bolt <= 0.0:
			_bolt = randf_range(6.0, 22.0)
			lightning.emit(randf_range(80.0, 1400.0))

# ---- the outland places' own air (their centres as in outlands.gd)
const BOG := Vector2(-150, 214)        # the church on the bog
const WRECK := Vector2(205, -30)       # the derailed train
const CAMP := Vector2(-170, -185)      # the pioneer camp's square
const PUMP := Vector2(62, -121)        # the pump house; the collector runs north under the forest

func _outlands(p: Vector3, delta: float) -> void:
	var trip: bool = get_parent().get("expedition") == true      # (another map)
	var q := Vector2(p.x, p.z)
	var want := {
		"bog": 1.0 - smoothstep(30.0, 80.0, q.distance_to(BOG)),
		"dust": 1.0 - smoothstep(22.0, 70.0, q.distance_to(WRECK)),
		"camp": 1.0 - smoothstep(38.0, 88.0, q.distance_to(CAMP)),
		"damp": 1.0 - smoothstep(16.0, 60.0, Geometry2D.get_closest_point_to_segment(q, PUMP, PUMP + Vector2(1.5, -80.0)).distance_to(q)),
	}
	var k := clampf(delta * 0.8, 0.0, 1.0)
	for s in air:
		air[s] = lerpf(air[s], 0.0 if trip else float(want[s]), k)

## Mist lying low over the bog and the pump house's yard (thickest at night and at dawn and dusk),
## dust hanging round the wreck. Only with volumetric fog on High and Ultra; call once a frame.
func veils(dayness: float, golden: float) -> void:
	var world = get_parent().get("world")
	if _veils.is_empty():
		if world == null or world.get("ground") == null or get_parent().get("expedition") == true:
			return
		var g = world.ground
		_veils["bog"] = _veil(Vector3(BOG.x, g.at(BOG.x, BOG.y) + 0.7, BOG.y), Vector3(86, 3.2, 76), Color(0.82, 0.86, 0.84))
		_veils["dust"] = _veil(Vector3(WRECK.x, g.at(WRECK.x, WRECK.y) + 2.5, WRECK.y), Vector3(36, 7.0, 84), Color(0.9, 0.8, 0.62))
		_veils["damp"] = _veil(Vector3(58.5, g.at(58.5, -119.0) + 0.5, -119.0), Vector3(38, 2.4, 38), Color(0.8, 0.85, 0.9))
	var on := Settings.graphics >= 2
	var night := 1.0 - dayness
	var mist := clampf(0.12 + golden * 1.3 + night * 0.9 + Game.mist * 0.4, 0.0, 1.2)      # cool hours: the wet ground breathes it out
	for k in _veils:
		(_veils[k] as FogVolume).visible = on
	(_veils["bog"].material as FogMaterial).density = 0.055 * mist
	(_veils["bog"].material as FogMaterial).emission = Color(0.5, 0.55, 0.62) * 0.025 * night      # the moon makes it out
	(_veils["dust"].material as FogMaterial).density = 0.013 * (0.35 + 0.65 * dayness) * (1.0 - Game.rain * 0.8)     # rain lays the dust
	(_veils["damp"].material as FogMaterial).density = 0.03 * mist

func _veil(at: Vector3, size: Vector3, col: Color) -> FogVolume:
	var f := FogVolume.new()
	f.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	f.size = size
	var m := FogMaterial.new()
	m.density = 0.0
	m.albedo = col
	m.edge_fade = 0.9
	f.material = m
	add_child(f)
	f.global_position = at
	return f
