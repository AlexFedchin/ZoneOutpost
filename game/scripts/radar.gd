class_name Radar
extends Control
## What you need to know in a fight: a compass with every mutant on it, arcs
## for the ones behind you and for where you were hit from, and a mark when
## your own shots land.

const SPAN := 1.45               # radians shown on each side of straight ahead
const WIDE := 330.0              # half the strip, pixels
const RED := Color(1.0, 0.26, 0.18)
var _hits := []                  # [where from, seconds left]
var _mark := 0.0
var _mark_c := Color.WHITE
var _a := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	Game.hurt_from.connect(func(at: Vector3) -> void: _hits.append([at, 1.4]))
	Game.hit_marked.connect(func(kill: bool, hd: bool) -> void:
		_mark = 0.34 if kill else 0.16
		_mark_c = RED if kill else (Color(1, 0.85, 0.35) if hd else Color.WHITE))

func _process(delta: float) -> void:
	_mark = maxf(0.0, _mark - delta)
	for h in _hits:
		h[1] -= delta
	_hits = _hits.filter(func(h): return h[1] > 0.0)
	var on := not Game.monsters.is_empty() or Game.is_night()
	_a = move_toward(_a, 1.0 if on else 0.55, delta)
	queue_redraw()

## Angle from where you look to a place: 0 ahead, positive to the right.
func _turn(p: Vector3) -> float:
	var pl = Game.player
	var d: Vector3 = p - pl.global_position
	return wrapf(atan2(d.x, -d.z) + pl.rotation.y, -PI, PI)

func _x(a: float) -> float:
	return size.x * 0.5 + clampf(a / SPAN, -1.0, 1.0) * WIDE

func _text(t: String, at: Vector2, px: int, c: Color) -> void:
	var f := PropUi.font("mono")
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(f, at - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, c.a * 0.8))
	draw_string(f, at - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

func _draw() -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or pl.frozen or pl.dead:
		return
	var y := 34.0
	var mid := size * 0.5
	# the strip
	for i in 24:
		var a := wrapf(i * TAU / 24.0 + pl.rotation.y, -PI, PI)
		if absf(a) > SPAN:
			continue
		var k := _a * (1.0 - pow(absf(a) / SPAN, 3.0))
		var big := i % 3 == 0
		var x := _x(a)
		draw_line(Vector2(x, y), Vector2(x, y + (9.0 if big else 5.0)), Color(0, 0, 0, k * 0.6), 4.0)
		draw_line(Vector2(x, y), Vector2(x, y + (9.0 if big else 5.0)), Color(0.92, 0.9, 0.82, k * 0.85), 1.6)
		if big:
			_text([tr("N"), tr("NE"), tr("E"), tr("SE"), tr("S"), tr("SW"), tr("W"), tr("NW")][i / 3], Vector2(x, y - 6), 21 if i % 6 == 0 else 15, Color(0.92, 0.9, 0.82, k))
	draw_line(Vector2(mid.x, y + 12), Vector2(mid.x, y + 18), Color(1, 1, 1, _a), 2.0)
	# the camp
	var cx := INF
	if pl.global_position.distance_to(Game.camp) > 14.0:
		cx = _x(_turn(Game.camp))
		Minimap.home(self, Vector2(cx, y + 20), 7.0, Color(PropUi.AMBER, _a))
		_text(tr("%d m") % int(pl.global_position.distance_to(Game.camp)), Vector2(cx, y + 40), 13, Color(PropUi.AMBER, _a * 0.9))
	# the missions (filled) and the tracked job (hollow), as on the map
	if pl.global_position.y > -2.0:
		var feats = get_tree().current_scene.get("features")
		var jobs = feats.get("Jobs") if feats is Dictionary else null
		var pts: Array = []
		if jobs:
			for mk in jobs.markers():
				pts.append([mk["pos"], false])
		for m in Minimap.missions_of(get_tree()):
			if m["pos"] != Vector3.INF:
				pts.append([m["pos"], true])
		for e in pts:
			var p: Vector3 = e[0]
			var d := Vector2(p.x - pl.global_position.x, p.z - pl.global_position.z).length()
			if d < 4.0:
				continue
			var mx := _x(_turn(p))
			var by_camp := absf(mx - cx) < 16.0                 # at the camp: beside the house, which already says how far
			if by_camp:
				mx = cx + 17.0
			Minimap.rhomb(self, Vector2(mx, y + 20), 6.5, Color(Minimap.TONE, _a), e[1])
			if not by_camp:
				_text(tr("%d m") % int(d), Vector2(mx, y + 40), 13, Color(Minimap.TONE, _a * 0.9))
	# the mutants
	var near := 999.0
	var near_a := 0.0
	for m in Game.monsters:
		if not is_instance_valid(m) or m.dead or m.fleeing:
			continue
		var d: float = pl.global_position.distance_to(m.global_position)
		var a := _turn(m.global_position)
		if d < near:
			near = d
			near_a = a
		var s := lerpf(8.0, 3.5, clampf(d / 80.0, 0.0, 1.0)) * (1.5 if m.kind == "brute" else 1.0)
		var c := Color(RED, lerpf(1.0, 0.65, clampf(d / 100.0, 0.0, 1.0)))
		var calm: bool = m.guarding()              # it doesn't know of you yet: hollow, and it fills as it grows suspicious
		if calm:
			c = Color(PropUi.AMBER.lerp(RED, m.alert), c.a)
		var x := _x(a)
		var o := Vector2(x, y + 22.0)
		if absf(a) > SPAN:            # off the strip: an arrow at its end
			var g := signf(a)
			draw_colored_polygon(PackedVector2Array([o + Vector2(g * 14, 0), o + Vector2(0, -7), o + Vector2(0, 7)]), c)
		else:
			var dia := PackedVector2Array([o + Vector2(0, -s * 1.3), o + Vector2(s, 0), o + Vector2(0, s * 1.3), o + Vector2(-s, 0)])
			if calm:
				dia.append(dia[0])
				draw_polyline(dia, c, 1.6, true)
				if m.alert > 0.05:
					draw_circle(o, s * 0.75 * m.alert, c)
			else:
				draw_colored_polygon(dia, c)
		# close, and out of sight
		if d < 16.0 and absf(a) > 0.75:
			var w := lerpf(0.34, 0.12, d / 16.0)
			draw_arc(mid, 205.0, a - PI * 0.5 - w, a - PI * 0.5 + w, 12, Color(RED, lerpf(0.75, 0.15, d / 16.0)), 5.0, true)
	if near < 900.0:
		_text(tr("%d m") % int(near), Vector2(_x(near_a), y + 52), 16, RED)
	# where it hurt
	for h in _hits:
		var a := _turn(h[0]) - PI * 0.5
		var k := clampf(h[1] / 0.8, 0.0, 1.0)
		draw_arc(mid, 160.0, a - 0.42, a + 0.42, 20, Color(0.85, 0.05, 0.02, k * 0.85), 16.0, true)
	if pl.g().get("zoom", false) and pl.gun.ads > 0.85:
		_scope(mid)
	# bullets land inside this
	var seen: float = 1.0 - pl.gun.ads
	if seen > 0.02:
		var far: float = tan(pl.error()) / tan(deg_to_rad(pl.cam.fov * 0.5)) * size.y * 0.5
		# four thin, clean lines with a gap round the dot
		var gap := roundf(far + 4.0)
		var c := mid.round()
		for shade in [true, false]:
			var ink := Color(0, 0, 0, 0.35 * seen) if shade else Color(0.96, 0.96, 0.92, 0.95 * seen)
			var o := Vector2.ONE if shade else Vector2.ZERO
			for r in [Rect2(-gap - 14, -1, 14, 2), Rect2(gap, -1, 14, 2), Rect2(-1, -gap - 14, 2, 14), Rect2(-1, gap, 2, 14), Rect2(-1.5, -1.5, 3, 3)]:
				draw_rect(Rect2(c + r.position + o, r.size), ink)
	# your shots
	if _mark > 0.0:
		for i in 4:
			var v := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
			draw_line(mid + v * 8.0, mid + v * 18.0, Color(0, 0, 0, 0.5), 5.0, true)
			draw_line(mid + v * 8.0, mid + v * 18.0, _mark_c, 2.5, true)

## Through the PSO-1: the marks of a real one, and nothing but black round them.
func _scope(mid: Vector2) -> void:
	var r := size.y * 0.43
	var w := size.x
	draw_arc(mid, r + w * 0.5, 0, TAU, 128, Color(0.01, 0.01, 0.01), w, true)
	for i in 10:
		draw_arc(mid, r - i * 3.0, 0, TAU, 96, Color(0, 0, 0, 0.5 * (1.0 - i / 10.0)), 4.0, true)
	var ink := Color(0.02, 0.02, 0.02, 0.92)
	var u := r / 20.0
	for k in 4:                  # the chevron you aim with, and three more for further off
		var y := k * u * (1.6 + k * 0.5)
		var s := u * (0.5 if k == 0 else 0.34)
		draw_polyline(PackedVector2Array([mid + Vector2(-s, y + s * 1.4), mid + Vector2(0, y), mid + Vector2(s, y + s * 1.4)]), Color(0.75, 0.05, 0.03) if k == 0 else ink, 2.0, true)
	for g in [-1.0, 1.0]:
		draw_line(mid + Vector2(g * u * 1.6, 0), mid + Vector2(g * u * 11.0, 0), ink, 1.5, true)
		for i in range(2, 12):
			draw_line(mid + Vector2(g * u * i, 0), mid + Vector2(g * u * i, u * (0.75 if i % 5 == 0 else 0.4)), ink, 1.5, true)
	# the range finder
	var c := PackedVector2Array()
	for i in 24:
		var t := i / 23.0
		c.append(mid + Vector2(-u * (10.0 - 6.5 * t), u * (9.0 - 5.6 / (1.0 + t * 4.0) )))
	draw_polyline(c, ink, 1.5, true)
	draw_line(mid + Vector2(-u * 10.0, u * 9.6), mid + Vector2(-u * 3.5, u * 9.6), ink, 1.5, true)
