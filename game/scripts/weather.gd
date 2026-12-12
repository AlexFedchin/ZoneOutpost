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
	# roofs keep the rain off
	_roof = GPUParticlesCollisionHeightField3D.new()
	_roof.size = Vector3(34, 40, 34)
	_roof.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024
	_roof.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	add_child(_roof)

func change(k: String, now := false) -> void:
	kind = k
	_left = randf_range(70.0, 200.0)
	if now:
		_blend(1.0)
		Game.wet = Game.rain

func _blend(k: float) -> void:
	var t: Array = KINDS[kind]
	var em := 1.0 if Game.emission == 2 else (clampf(Game.emission_t / 75.0, 0.0, 1.0) * 0.7 if Game.emission == 1 else 0.0)
	Game.rain = lerpf(Game.rain, float(t[0]) * (1.0 - em), k)
	Game.wind = lerpf(Game.wind, lerpf(t[1], 1.0, em), k)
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
		var em := 1.0 if Game.emission == 2 else (clampf(Game.emission_t / 75.0, 0.0, 1.0) * 0.7 if Game.emission == 1 else 0.0)
		Game.mist = move_toward(Game.mist, float(KINDS[kind][3]) * (1.0 - em), delta / 20.0)
	_blend(clampf(dm * 0.03, 0.0, 1.0))
	Game.wet = move_toward(Game.wet, 1.0 if Game.rain > 0.25 else 0.0, dm * (0.04 if Game.rain > 0.25 else 0.008))
	RenderingServer.global_shader_parameter_set("zone_wet", Game.wet)
	# where you are
	var p := player.global_position
	Game.indoors = lerpf(Game.indoors, 1.0 if player.shelter > 0 else 0.0, clampf(delta * 2.5, 0.0, 1.0))
	Game.forest = lerpf(Game.forest, smoothstep(-6.0, 12.0, maxf(maxf(-104.0 - p.x, p.x - 96.0), maxf(-97.0 - p.z, p.z - 122.0))), clampf(delta, 0.0, 1.0))
	Game.edge = smoothstep(150.0, 170.0, maxf(absf(p.x), absf(p.z)))
	# the rain falls round the camera
	var cam := get_viewport().get_camera_3d()
	if cam:
		_rain.global_position = cam.global_position + Vector3(0, 9.0, 0)
		var c := cam.global_position.snapped(Vector3(3, 100, 3))
		if Game.rain > 0.02 and _roof.global_position.distance_to(Vector3(c.x, 14, c.z)) > 4.5:
			_roof.global_position = Vector3(c.x, 14, c.z)
	_rain.emitting = Game.rain > 0.03
	_rain.amount_ratio = clampf(Game.rain, 0.05, 1.0)
	_mesh_mat.albedo_color = Color(0.62, 0.66, 0.7, 0.3) * Color(lerpf(0.16, 0.85, dayness), lerpf(0.18, 0.85, dayness), lerpf(0.24, 0.85, dayness), 1.0)
	if kind == "storm" and Game.rain > 0.6 and not get_tree().paused:
		_bolt -= delta
		if _bolt <= 0.0:
			_bolt = randf_range(6.0, 22.0)
			lightning.emit(randf_range(80.0, 1400.0))
