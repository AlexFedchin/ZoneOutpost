class_name Minimap
extends Control
## The round map in the top left corner: what is around you, the way you face
## up. It zooms in indoors, where it shows the rooms, and in the bunker.

const R := 104.0                 # pixels
const FAR := 52.0                # metres from the middle to the rim, outdoors
const NEAR := 17.0               # and indoors
const TONE := GunMark.TONE
var map: Texture2D               # of the whole place (hands.gd)
var _span := FAR
var _rim := PackedVector2Array()
var _c := Vector2(R + 6, R + 6)
var list_end := 0.0              # how far down the mission list reaches, from the top of this (hud.gd puts the notices under it)

## The story feature (story.gd), or null (the trip to the plant has none).
static func story_of(tree: SceneTree) -> Node:
	var sc := tree.current_scene if tree else null
	var feats = sc.get("features") if sc else null
	return feats.get("Story") if feats is Dictionary else null

## The missions there are now (story.gd missions(); on the trip, the expedition's own).
## [{"id", "title", "steps": [[text, done]], "step", "pos": Vector3, "who": String}]
static func missions_of(tree: SceneTree) -> Array:
	var st := story_of(tree)
	if st:
		return st.missions()
	var sc := tree.current_scene if tree else null
	var w = sc.get("world") if sc else null
	if w and w.has_method("missions"):
		return w.missions()
	return []

## A rhombus, the missions' mark: filled for a mission, hollow for an ordinary job.
static func rhomb(ci: CanvasItem, at: Vector2, r: float, c: Color, filled := true) -> void:
	var d := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.8, 0), at + Vector2(0, r), at + Vector2(-r * 0.8, 0)])
	var ring := d.duplicate()
	ring.append(d[0])
	ci.draw_polyline(ring, Color(0, 0, 0, 0.6 * c.a), 4.0, true)
	if filled:
		ci.draw_colored_polygon(d, c)
	else:
		ci.draw_polyline(ring, c, 2.0, true)

## A little house, the camp's mark.
static func home(ci: CanvasItem, at: Vector2, r: float, c: Color) -> void:
	var d := PackedVector2Array()
	for v in [Vector2(0, -1.05), Vector2(1, -0.05), Vector2(0.68, -0.05), Vector2(0.68, 0.85), Vector2(-0.68, 0.85), Vector2(-0.68, -0.05), Vector2(-1, -0.05)]:
		d.append(at + v * r)
	var ring := d.duplicate()
	ring.append(d[0])
	ci.draw_polyline(ring, Color(0, 0, 0, 0.7 * c.a), 3.5, true)
	ci.draw_colored_polygon(d, c)
	ci.draw_rect(Rect2(at + Vector2(-0.2, 0.3) * r, Vector2(0.4, 0.55) * r), Color(0, 0, 0, 0.6 * c.a))     # the door

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * (R + 6) * 2.0
	size = custom_minimum_size
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	for i in 56:
		_rim.append(Vector2.from_angle(TAU * i / 56.0) * R)

func _process(delta: float) -> void:
	_span = lerpf(_span, NEAR if Game.player and Game.player.shelter > 0 else FAR, clampf(delta * 4.0, 0.0, 1.0))
	queue_redraw()

func _draw() -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or pl.frozen or pl.dead:
		return
	var me := Vector2(pl.global_position.x, pl.global_position.z)
	var turn: float = pl.rotation.y
	var k := R / _span
	var to := func(x: float, z: float) -> Vector2:      # world to the disc
		return (Vector2(x, z) - me).rotated(turn) * k
	var under: bool = pl.global_position.y < -2.0
	draw_set_transform(_c)
	draw_circle(Vector2.ZERO, R + 5.0, Color(0, 0, 0, 0.55), true, -1.0, true)
	draw_colored_polygon(_rim, Color(0.055, 0.032, 0.012, 0.92))
	if not under and map:
		var uv := PackedVector2Array()
		for p in _rim:
			uv.append((me + p.rotated(-turn) / k + Vector2.ONE * Ground.HALF) / (Ground.HALF * 2.0))
		draw_colored_polygon(_rim, Color(1, 1, 1, 0.85), uv, map)
	var world = get_tree().current_scene.get("world")
	if world and not under:
		for f in world.footprints:
			var c: Vector3 = f[0]
			var h: Vector2 = f[1]
			if Vector2(c.x, c.z).distance_to(me) > _span + h.length():
				continue
			var bs := Basis(Vector3.UP, f[2])
			var poly := PackedVector2Array()
			for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var q: Vector3 = c + bs * Vector3(h.x * e.x, 0, h.y * e.y)
				poly.append(to.call(q.x, q.z))
			for part in Geometry2D.intersect_polygons(poly, _rim):
				if Geometry2D.triangulate_polygon(part).is_empty():      # a sliver at the rim: drawing it logs an error every frame
					continue
				draw_colored_polygon(part, Color(0.30, 0.19, 0.07) if _span < 30.0 else Color(0.52, 0.33, 0.11))
				part.append(part[0])
				draw_polyline(part, Color(TONE, 0.55), 1.5, true)
	if _span < 34.0:                                     # the rooms
		var a := clampf((34.0 - _span) / 10.0, 0.0, 1.0)
		if under:
			for q in Interiors.under:
				var poly := PackedVector2Array([to.call(q.position.x, q.position.y), to.call(q.end.x, q.position.y), to.call(q.end.x, q.end.y), to.call(q.position.x, q.end.y)])
				for part in Geometry2D.intersect_polygons(poly, _rim):
					if Geometry2D.triangulate_polygon(part).is_empty():
						continue
					draw_colored_polygon(part, Color(0.30, 0.19, 0.07))
					part.append(part[0])
					draw_polyline(part, Color(TONE, 0.7), 1.5, true)
		else:
			for w in Interiors.walls:
				if (w[0] as Vector2).distance_squared_to(me) > 1600.0:
					continue
				for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([to.call(w[0].x, w[0].y), to.call(w[1].x, w[1].y)]), _rim):
					draw_polyline(part, Color(TONE, 0.8 * a), 2.0, true)
	# where you look
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(-PI / 2 - 0.55) * R * 0.62, Vector2.from_angle(-PI / 2 + 0.55) * R * 0.62]), Color(TONE, 0.07))
	# people, mutants, the camp
	var camp: Vector2 = to.call(Game.camp.x, Game.camp.z)
	var away := camp.length() > R - 8.0
	camp = camp.limit_length(R - 8.0)
	home(self, camp, 8.0, Color(PropUi.AMBER, 0.7 if away else 1.0))
	var feats = get_tree().current_scene.get("features")
	var jobs = feats.get("Jobs") if feats is Dictionary else null
	var ms := missions_of(get_tree())
	if not under:                           # where they lead: the tracked task hollow, the missions filled
		var pts: Array = []
		if jobs:
			for mk in jobs.markers():
				pts.append([mk["pos"], false])
		for m in ms:
			if m["pos"] != Vector3.INF:
				pts.append([m["pos"], true])
		for e in pts:
			var p: Vector3 = e[0]
			var q: Vector2 = to.call(p.x, p.z)
			var far := q.length() > R - 9.0
			q = q.limit_length(R - 9.0)
			rhomb(self, q, 7.5, Color(TONE, 0.6 if far else 1.0), e[1])
	for n in Game.npcs:
		if n.alive and (n.global_position.y < -2.0) == under:
			var q: Vector2 = to.call(n.global_position.x, n.global_position.z)
			if q.length() < R - 5.0:
				draw_circle(q, 4.5, Color(0, 0, 0, 0.6), true, -1.0, true)
				draw_circle(q, 3.2, Color(1.0, 0.93, 0.70), true, -1.0, true)
	for b in Game.bodies:                # the dead, still to be cut up
		if is_instance_valid(b):
			var q: Vector2 = to.call(b.global_position.x, b.global_position.z)
			if q.length() < R - 5.0:
				for d in [Vector2(3, 3), Vector2(3, -3)]:
					draw_line(q - d, q + d, Color(0.85, 0.5, 0.4, 0.8), 1.6, true)
	for m in Game.monsters:
		if is_instance_valid(m) and not m.dead and not m.fleeing:
			var q: Vector2 = to.call(m.global_position.x, m.global_position.z)
			if q.length() < R * 1.6:
				var big := 1.4 if m.kind == "brute" else 1.0
				q = q.limit_length(R - 4.0)
				draw_circle(q, 5.0 * big, Color(0, 0, 0, 0.6), true, -1.0, true)
				draw_circle(q, 3.6 * big, PropUi.AMBER.lerp(Radar.RED, m.alert) if m.guarding() else Radar.RED, true, -1.0, true)
	# you
	draw_colored_polygon(PackedVector2Array([Vector2(0, -10.5), Vector2(8, 8.5), Vector2(0, 4.5), Vector2(-8, 8.5)]), Color(0, 0, 0, 0.7))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(5.5, 6), Vector2(0, 3), Vector2(-5.5, 6)]), Color(0.96, 0.95, 0.88))
	# the rim
	draw_arc(Vector2.ZERO, R + 1.0, 0, TAU, 72, Color(0.06, 0.045, 0.03), 6.0, true)
	draw_arc(Vector2.ZERO, R + 1.0, 0, TAU, 72, Color(TONE, 0.45), 1.5, true)
	var f := PropUi.font("mono")
	for i in 4:
		var p := Vector2(0, -1).rotated(turn + i * PI / 2.0)
		if i == 0:
			var at := p * (R - 13.0)
			draw_string_outline(f, at + Vector2(-5, 6), tr("N"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.8))
			draw_string(f, at + Vector2(-5, 6), tr("N"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.95, 0.92, 0.82))
		else:
			draw_line(p * (R - 7.0), p * R, Color(TONE, 0.7), 2.0, true)
	# the time
	var t := Game.clock_text()
	var at := Vector2(-f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x * 0.5, R + 38.0)
	draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 9, Color(0, 0, 0, 0.85))
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, TONE)
	# the missions, then the tracked task: a rhombus, the title, the step under it. Small, orange,
	# no backing, so that several fit without getting in the way.
	var rows: Array = []
	for m in ms:
		rows.append([tr(str(m["title"])), tr(str(m["step"])), true])
	var tj: Dictionary = jobs.tracked_job() if jobs else {}
	if not tj.is_empty():
		rows.append([jobs.title_of(tj), tr(jobs.current_step(tj)), false])
	var tf := PropUi.font("type")
	var x0 := 8.0 - global_position.x - _c.x                # 8 px inside the screen
	var y := R + 62.0
	const W := 340.0
	for r in rows.slice(0, 6):
		y += 15.0
		rhomb(self, Vector2(x0 + 6.0, y - 5.0), 5.5, Color(TONE, 0.95 if r[2] else 0.8), r[2])
		var head := _fit(tf, str(r[0]), 16, W)
		draw_string_outline(tf, Vector2(x0 + 18.0, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.8))
		draw_string(tf, Vector2(x0 + 18.0, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(TONE, 0.95))
		if r[1] != "":
			y += 16.0
			var st := _fit(tf, str(r[1]), 14, W)
			draw_string_outline(tf, Vector2(x0 + 18.0, y), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.75))
			draw_string(tf, Vector2(x0 + 18.0, y), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(TONE, 0.72))
		y += 6.0
	list_end = _c.y + y

## Cut a line to fit the width, with "...".
func _fit(f: Font, t: String, fs: int, w: float) -> String:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 3 and f.get_string_size(t + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges() + "..."
