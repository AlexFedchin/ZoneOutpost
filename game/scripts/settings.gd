extends Node
## Player settings (autoload "Settings"), kept in user://settings.cfg.

const FILE := "user://settings.cfg"
const PRESETS := ["Low", "Medium", "High", "Ultra"]

var vignette := true
var distortion := true
var motion := true
var head_bob := true          # the head moves with your stride, lands, breathes (player.gd _head)
var fps := true               # frames per second in the top right corner (hud.gd)
var graphics := 2
var fullscreen := false
var volume := 1.0
var music := 0.8
var mouse := 1.0
var intro := true             # the opening film on a new game (intro.gd)
var lang := "ru"               # the game's language (loc.gd); Russian unless chosen otherwise
var voices := false           # live voices: off, they do not fit next to the game on an 8 GB card

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(FILE) == OK:
		for key in ["vignette", "distortion", "motion", "head_bob", "fps"]:
			set(key, c.get_value("s", key, true))
		graphics = clampi(c.get_value("s", "graphics", graphics), 0, 3)
		fullscreen = c.get_value("s", "fullscreen", fullscreen)
		volume = c.get_value("s", "volume", volume)
		music = c.get_value("s", "music", music)
		mouse = c.get_value("s", "mouse", mouse)
		voices = c.get_value("s", "voices", voices)
		intro = c.get_value("s", "intro", intro)
	lang = Loc.lang
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--graphics="):
			graphics = int(a.substr(11))
	if not OS.get_cmdline_user_args().has("--no-voice"):
		Voice.set_live(voices)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	# start in full screen when that was chosen (tests keep their hidden window)
	if fullscreen and DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--no-autostart"):
		DisplayServer.window_set_mode.call_deferred(DisplayServer.WINDOW_MODE_FULLSCREEN)

func apply_and_save() -> void:
	apply()
	var c := ConfigFile.new()
	for k in ["graphics", "fullscreen", "volume", "music", "mouse", "voices", "intro", "lang", "vignette", "distortion", "motion", "head_bob", "fps"]:
		c.set_value("s", k, get(k))
	c.save(FILE)

func apply() -> void:
	Loc.set_lang(lang)
	Sfx.apply_volumes()
	Voice.set_live(voices)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and (fullscreen or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
		DisplayServer.window_set_mode(want)
	graphics_to(get_viewport(), get_tree().get_first_node_in_group("world_env"))

func graphics_to(vp: Viewport, we: WorldEnvironment) -> void:
	var g := graphics
	# low and medium draw fewer pixels and let FSR 2 rebuild the picture
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if g < 2 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.6, 0.77, 1.0, 1.0][g]
	vp.use_taa = g >= 2
	vp.mesh_lod_threshold = [3.0, 1.5, 1.0, 0.6][g]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][g], true)
	vp.positional_shadow_atlas_size = [1024, 2048, 4096, 4096][g]
	if we:
		var e := we.environment
		e.sdfgi_enabled = g >= 1
		e.volumetric_fog_enabled = g >= 1
		e.ssao_enabled = g >= 1
		e.ssil_enabled = g >= 2
	Kit.detail = [0.55, 0.8, 1.0, 1.5][g]
	Kit.low_shadows = g >= 2 and not "--no-low-shadows" in OS.get_cmdline_user_args()      # (the flag: to measure what they cost)
	RenderingServer.global_shader_parameter_set("zone_detail", Kit.detail)
	for n in get_tree().get_nodes_in_group("kit"):
		Kit.fit_range(n)
		Kit.fit_shadow(n)
