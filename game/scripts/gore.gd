class_name Gore
extends Control
## How hurt you are, as you see it: blood that has run into your eyes. The worse off
## you are the more of it, from the edges in; every wound adds a splash that runs off.

var _spots := []                 # [texture, where (0…1), size, turn, appears at this hurt]
var _fresh := []                 # [texture, where, size, turn, seconds left]
var _tex := []
var _h := 0.0                    # 0…1, follows your health
var _flash := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["splat_1", "splat_2", "splat_3", "splat_4", "spray_1", "spray_2", "spray_3", "drops_1", "drops_2"]:
		_tex.append(load("res://assets/blood/%s.png" % k))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 30:
		var k := i / 30.0
		var a := TAU * fposmod(i * 0.618, 1.0)
		var d := Vector2.from_angle(a)
		d /= maxf(absf(d.x), absf(d.y))                   # on the frame of the picture
		var at := Vector2(0.5, 0.5) + d * rng.randf_range(0.46, 0.54) * lerpf(1.03, 0.84, k)
		_spots.append([_tex[rng.randi() % _tex.size()], at, rng.randf_range(0.28, 0.52), rng.randf() * TAU, lerpf(0.12, 0.9, k)])

func splash() -> void:
	var d := Vector2.from_angle(randf() * TAU)
	d /= maxf(absf(d.x), absf(d.y))
	_fresh.append([_tex.pick_random(), Vector2(0.5, 0.5) + d * randf_range(0.32, 0.46), randf_range(0.2, 0.36), randf() * TAU, 2.2])
	if _fresh.size() > 5:
		_fresh.pop_front()

func follow(p, delta: float) -> void:
	var want: float = p.hurting()
	_h = lerpf(_h, want, clampf(delta * (6.0 if want > _h else 1.6), 0.0, 1.0))
	if p.hurt_flash > _flash + 0.1:
		splash()
	_flash = p.hurt_flash
	for s in _fresh:
		s[4] -= delta
	_fresh = _fresh.filter(func(s): return s[4] > 0.0)
	queue_redraw()

func _blot(s: Array, a: float, slip := 0.0) -> void:
	if a <= 0.0:
		return
	var px: float = s[2] * size.y
	draw_set_transform((s[1] as Vector2) * size + Vector2(0, slip), s[3])
	draw_texture_rect(s[0], Rect2(-px * 0.5, -px * 0.5, px, px), false, Color(0.85, 0.8, 0.8, a))

func _draw() -> void:
	for s in _spots:
		_blot(s, 0.82 * smoothstep(s[4] - 0.10, s[4] + 0.18, _h))
	for s in _fresh:
		_blot(s, 0.8 * clampf(s[4] / 1.4, 0.0, 1.0), (2.2 - float(s[4])) * 14.0)
