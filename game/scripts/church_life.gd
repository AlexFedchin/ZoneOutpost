extends Node3D
## What lives round the church on the bog (outlands.gd sets it up): crows wheeling round the bell tower by day and
## cawing over the graves, frogs in the pools, a bittern booming from the reeds at dusk and at night, and the birds
## roosting in the nave that burst up out of the broken roof the first time you walk in.

var tower := Vector3.ZERO           # the top of the bell tower
var yard := Vector3.ZERO            # the graveyard's middle
var reeds: Array = []               # where the bittern may call from
var pools: Array = []               # [centre, radius] of the bigger pools: frogs
var nave := Vector3.ZERO            # under the hole in the nave's roof
var nave_box := Vector3(8.0, 3.0, 9.0)

var _crows: Array = []              # [bird, orbit radius, height, speed, phase]
var _frogs: Array[AudioStreamPlayer3D] = []
var _caw := 8.0
var _boom := 20.0
var _tick := 0.0
var _near := false
var _flushed := false
var _r := RandomNumberGenerator.new()

func _ready() -> void:
	_r.seed = 9214
	if Sfx.has("crows_amb"):
		Sfx.source(self, "crows_amb", -15.0, 12.0, to_local(tower))
	var frogs := "frogs_loop" if Sfx.has("frogs_loop") else "lp_frogs"     # (the older frogs' loop until the new one comes)
	if Sfx.has(frogs):
		for p in pools:
			_frogs.append(Sfx.source(self, frogs, -18.0, 7.0, to_local(p[0] + Vector3(0, 0.3, 0))))
	for i in 5:
		var bird := _bird(0.27)
		if bird == null:
			break
		_crows.append([bird, _r.randf_range(8.0, 16.0), _r.randf_range(1.5, 8.0), _r.randf_range(0.28, 0.45) * (1.0 if i % 2 == 0 else -1.0), _r.randf() * TAU])
	# the birds in the nave: one go, the first time someone comes in
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Game.LAYER_PLAYER
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = nave_box
	cs.shape = sh
	area.add_child(cs)
	add_child(area)
	area.global_position = nave + Vector3(0, nave_box.y / 2.0, 0)
	area.body_entered.connect(_entered)

func _bird(s: float) -> Node3D:
	var ps := load("res://assets/m/crow_flight.glb") as PackedScene
	if ps == null:
		return null
	var bird := ps.instantiate() as Node3D
	add_child(bird)
	bird.scale = Vector3.ONE * s
	var players := bird.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var anim: AnimationPlayer = players[0]
		for clip in anim.get_animation_list():
			if clip != "RESET":
				anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				anim.play(clip, -1, _r.randf_range(0.8, 1.05))
				break
	return bird

func _hour() -> float:
	return fmod(Game.minutes / 60.0, 24.0)

func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		var cam := get_viewport().get_camera_3d()
		_near = cam != null and cam.global_position.distance_to(tower) < 150.0
		var h := _hour()
		var day := h > 5.5 and h < 20.0
		for c in _crows:
			(c[0] as Node3D).visible = _near and day
		# frogs: loudest from dusk to after midnight, quiet in the heat of the day
		var loud := -26.0 if h > 9.0 and h < 17.0 else (-16.0 if h > 19.0 or h < 2.0 else -20.0)
		for f in _frogs:
			if is_instance_valid(f):
				f.volume_db = loud
	if not _near:
		return
	var hr := _hour()
	if hr > 5.5 and hr < 20.0:
		for c in _crows:
			var bird: Node3D = c[0]
			c[4] += float(c[3]) * delta
			var a: float = c[4]
			var r: float = float(c[1]) * (1.0 + 0.18 * sin(a * 1.7))
			var p := tower + Vector3(cos(a) * r, float(c[2]) + 1.5 * sin(a * 2.3), sin(a) * r * 0.8)
			var ahead := tower + Vector3(cos(a + 0.05 * signf(c[3])) * r, float(c[2]) + 1.5 * sin((a + 0.05) * 2.3), sin(a + 0.05 * signf(c[3])) * r * 0.8)
			bird.global_position = p
			var fwd := (ahead - p).normalized()
			if fwd.length() > 0.5:
				var upr := Vector3.UP.rotated(fwd, 0.35 * signf(c[3]))         # banked into the turn
				bird.global_basis = Basis(fwd, upr, fwd.cross(upr).normalized()).orthonormalized().scaled(Vector3.ONE * 0.27)
		_caw -= delta
		if _caw <= 0.0:
			_caw = _r.randf_range(5.0, 16.0)
			var at := tower + Vector3(_r.randf_range(-10, 10), _r.randf_range(-2, 6), _r.randf_range(-10, 10)) if _r.randf() < 0.6 else yard + Vector3(_r.randf_range(-8, 8), 2.5, _r.randf_range(-8, 8))
			Sfx.at("crow" if Sfx.has("crow") else "crow1", at, -6.0, 10.0, 0.1)
	if (hr > 19.5 or hr < 5.0) and not reeds.is_empty():
		_boom -= delta
		if _boom <= 0.0:
			_boom = _r.randf_range(35.0, 80.0)
			Sfx.at("bittern", reeds[_r.randi() % reeds.size()] + Vector3(0, 0.6, 0), -4.0, 18.0, 0.03)

func _entered(body: Node) -> void:
	if _flushed or body != Game.player:
		return
	_flushed = true
	Sfx.at("pigeons_flap", nave + Vector3(0, 3.0, 0), -2.0, 8.0)
	for i in 7:
		var bird := _bird(0.17)
		if bird == null:
			return
		var from := nave + Vector3(_r.randf_range(-3.0, 3.0), _r.randf_range(2.2, 3.6), _r.randf_range(-3.0, 3.0))
		var out := nave + Vector3(_r.randf_range(-14, 14), _r.randf_range(14, 20), _r.randf_range(-14, 14))
		var up := Vector3(nave.x + _r.randf_range(-1.5, 1.5), nave.y + 5.0, nave.z + _r.randf_range(-1.0, 1.0))     # out through the hole
		bird.global_position = from
		var fwd := (up - from).normalized()
		bird.global_basis = Basis(fwd, Vector3.UP, fwd.cross(Vector3.UP).normalized()).orthonormalized().scaled(Vector3.ONE * 0.17)
		var tw := create_tween().bind_node(bird)
		tw.tween_interval(i * 0.12)
		tw.tween_property(bird, "global_position", up, 0.9).set_ease(Tween.EASE_OUT)
		tw.tween_property(bird, "global_position", out, 2.6)
		tw.tween_callback(bird.queue_free)
