class_name Mood
extends RefCounted
## How the picture is graded, by place, hour and weather. Values drift towards
## the current mix, so your eyes take a moment to get used to a dark stairwell,
## and daylight dazzles when you come out.

#                 exposure sat  contr vign  grain  aberr  shadows tint              lights tint
const LOOKS := {
	"day":      [0.98, 0.95, 1.19, 0.40, 0.0, 0.0, Color(0.96, 1.00, 1.03), Color(1.04, 1.00, 0.94)],
	"dusk":     [0.99, 1.00, 1.17, 0.48, 0.0, 0.2, Color(0.90, 0.95, 1.10), Color(1.12, 1.00, 0.84)],
	"night":    [1.30, 0.55, 1.12, 0.52, 0.0, 0.0, Color(0.93, 0.98, 1.05), Color(1.00, 1.00, 1.01)],
	"forest":   [1.10, 0.82, 1.12, 0.55, 0.0, 0.1, Color(0.96, 1.00, 0.97), Color(1.03, 1.00, 0.90)],
	"rain":     [1.24, 0.60, 1.08, 0.50, 0.0, 0.2, Color(0.93, 1.00, 1.08), Color(0.95, 1.00, 1.05)],
	"mist":     [0.94, 0.66, 1.12, 0.50, 0.0, 0.2, Color(0.95, 1.00, 1.05), Color(1.00, 1.00, 0.98)],
	"indoors":  [0.95, 0.66, 1.10, 0.46, 0.0, 0.0, Color(0.92, 1.04, 0.95), Color(1.06, 1.02, 0.86)],
	"indoors_night": [1.1, 0.56, 1.12, 0.58, 0.0, 0.0, Color(0.86, 1.00, 1.06), Color(1.02, 1.00, 0.94)],
	"fire":     [1.05, 1.06, 1.06, 0.60, 0.0, 0.1, Color(0.98, 0.94, 1.02), Color(1.14, 1.00, 0.80)],
	"warning":  [0.96, 0.72, 1.14, 0.60, 0.0, 0.8, Color(1.04, 0.95, 0.96), Color(1.08, 0.98, 0.84)],
	"emission": [0.98, 0.80, 1.18, 0.75, 0.02, 2.6, Color(1.06, 0.92, 0.94), Color(1.12, 0.96, 0.86)],
	"shelter":  [1.35, 0.50, 1.14, 0.90, 0.02, 1.2, Color(1.08, 0.92, 0.90), Color(1.10, 0.96, 0.86)],
	# the outland places (Weather.air)
	"camp":     [0.92, 0.60, 1.10, 0.52, 0.0, 0.1, Color(0.96, 1.00, 1.04), Color(1.00, 1.00, 0.98)],
	"dust":     [1.00, 0.78, 1.06, 0.50, 0.01, 0.2, Color(1.02, 0.98, 0.92), Color(1.10, 1.00, 0.84)],
	"damp":     [0.94, 0.68, 1.12, 0.54, 0.0, 0.1, Color(0.90, 1.00, 1.08), Color(0.96, 1.00, 1.05)],
	"bog":      [0.96, 0.76, 1.12, 0.52, 0.0, 0.1, Color(0.93, 1.03, 0.98), Color(1.00, 1.02, 0.94)],
}
var v := {}
var pulse := 0.0                  # the storm's slow throb, 0..1
var wave := 0.0                   # the light that sweeps over the ground as the storm hits, 1 -> 0
var _storm_t := 0.0
var _last_em := 0
const PULSE_SECONDS := 4.0
const WAVE_SECONDS := 3.5
var fill: OmniLight3D             # what your eyes make out in a dark room

## Steps the storm's throb and the arrival wave; call once a frame.
func storm_tick(delta: float) -> void:
	if Game.emission == 2:
		_storm_t += delta
		pulse = 0.5 - 0.5 * cos(_storm_t * TAU / PULSE_SECONDS)
		if _last_em != 2:
			wave = 1.0
	else:
		_storm_t = 0.0
		pulse = move_toward(pulse, 0.0, delta)
	wave = move_toward(wave, 0.0, delta / WAVE_SECONDS)
	_last_em = Game.emission

func _mix(a: Array, b: Array, k: float) -> Array:
	var out := []
	for i in a.size():
		out.append(lerp(a[i], b[i], clampf(k, 0.0, 1.0)))
	return out

func _target(dayness: float, golden: float, player: Node3D) -> Array:
	var t: Array = _mix(LOOKS["night"], LOOKS["day"], dayness)
	t = _mix(t, LOOKS["dusk"], golden * 0.9)
	t = _mix(t, LOOKS["forest"], Game.forest * 0.8 * dayness)
	var air := Weather.air
	t = _mix(t, LOOKS["camp"], float(air["camp"]) * 0.85 * dayness)
	t = _mix(t, LOOKS["dust"], float(air["dust"]) * 0.7 * dayness)
	t = _mix(t, LOOKS["damp"], float(air["damp"]) * 0.75 * (0.3 + 0.7 * dayness))
	t = _mix(t, LOOKS["bog"], float(air["bog"]) * 0.6 * dayness)
	t = _mix(t, LOOKS["rain"], Game.rain * (0.4 + 0.6 * dayness))
	t = _mix(t, LOOKS["mist"], Game.mist * (1.0 - Game.rain) * dayness)
	var camp := 1.0 - smoothstep(4.0, 11.0, player.global_position.distance_to(Game.camp))
	t = _mix(t, LOOKS["fire"], camp * (1.0 - dayness) * 0.9)
	t = _mix(t, _mix(LOOKS["indoors_night"], LOOKS["indoors"], dayness), Game.indoors)
	if Game.emission == 1:
		t = _mix(t, LOOKS["warning"], clampf(Game.emission_t / 60.0, 0.0, 1.0))
	elif Game.emission == 2:
		t = _mix(LOOKS["emission"], LOOKS["shelter"], Game.indoors)
	elif Game.em_vis > 0.0:             # after it: back to the day slowly
		t = _mix(t, _mix(LOOKS["emission"], LOOKS["shelter"], Game.indoors), Game.em_vis)
	return t

func apply(delta: float, env: Environment, lens: ShaderMaterial, player: Node3D, dayness: float, golden: float) -> void:
	var t := _target(dayness, golden, player)
	if v.is_empty() or delta <= 0.0:
		v["now"] = t
	# exposure is slower than colour: eyes
	var fast := _mix(v["now"], t, delta * 1.8)
	fast[0] = lerpf(v["now"][0], t[0], clampf(delta * (1.6 if t[0] < v["now"][0] else 0.25), 0.0, 1.0))
	v["now"] = fast
	var n: Array = fast
	var low: float = smoothstep(0.3, 1.0, player.hurting())
	var rush: float = player.rush          # what was in the syringe
	env.tonemap_exposure = 1.12 * n[0] * (1.0 + 0.4 * rush) * (1.0 + 0.7 * wave * wave)
	env.adjustment_saturation = n[1] * (1.0 - low * 0.65) * (1.0 + 0.35 * rush)
	env.adjustment_contrast = n[2] + low * 0.08
	env.glow_bloom = 0.02 + 0.02 * Game.mist + (0.06 * Game.em_vis if Game.emission != 1 else 0.0)
	lens.set_shader_parameter("vignette", minf(n[3] + low * 0.12, 0.82) if Settings.vignette else 0.0)
	lens.set_shader_parameter("grain", n[4])
	lens.set_shader_parameter("hurt", player.hurting() if not player.dead else 0.0)
	lens.set_shader_parameter("shadows", Vector3(n[6].r, n[6].g, n[6].b))
	lens.set_shader_parameter("lights", Vector3(n[7].r, n[7].g, n[7].b))
	var fringe: float = n[5] + minf(1.0, low + player.hurt_flash * 2.0 + rush) + Game.edge + wave * 6.0
	lens.set_shader_parameter("aberration", fringe if Settings.distortion else 0.0)
	lens.set_shader_parameter("distort", Settings.distortion)
	lens.set_shader_parameter("motion", Settings.motion)
	lens.set_shader_parameter("drops", Game.rain * (1.0 - Game.indoors))
	lens.set_shader_parameter("rad", smoothstep(0.05, 1.5, player.rad_rate) if not player.dead else 0.0)
	lens.set_shader_parameter("sick", smoothstep(45.0, 90.0, Game.rad) if not player.dead else 0.0)
	lens.set_shader_parameter("noise_burst", Game.edge * 0.5 + (0.35 * (1.0 - Game.indoors) * Game.em_vis if Game.emission != 1 else 0.0))
	if fill == null:
		fill = OmniLight3D.new()
		fill.omni_range = 17.0
		fill.omni_attenuation = 0.6
		fill.light_specular = 0.0
		fill.light_volumetric_fog_energy = 0.0
		fill.light_color = Color(0.86, 0.95, 1.0)
		fill.position.y = 1.9
		player.add_child(fill)
	fill.visible = Game.indoors > 0.02
	fill.light_energy = Game.indoors * lerpf(0.05, 0.3, dayness) * (1.0 - 0.5 * Game.em_vis if Game.emission != 1 else 1.0)
	fill.light_color = Color(0.86, 0.95, 1.0).lerp(Color(1.0, 0.42, 0.32), Game.em_vis if Game.emission != 1 else 0.0)
