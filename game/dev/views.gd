extends Node
## What a shot in dev/views/*.json may ask for besides a camera (main.gd `_run_views`):
##   "at": "ground" | "place:<id>" | "anomaly:<kind>" | "art" | "gun" | "flare:<n>" | "gen" | "locker" | "heart"
##         "from" and "look" are then offsets from it ("ground": each is above the land)
##   "camp": day      "boards": level      "defs": ["wire", "mg", "flares", "lights"]      "dose": radiation
##   "mist": 0..1     "flare": n (lit)     "man": "player" | "tolik"     "bolts": true (set the anomaly off)
##   "mobs": [["husk", [x, y, z], yaw, cloak]]     "torch": true     "hud": true     "seconds": extra wait
##   "clip": seconds  saves <name>/0001.jpg ... (start Godot with engine:--fixed-fps engine:30)
##   "jobs": [[npc, job, spot]]  puts a stalker at a camp job (JOBS in npc.gd, by index; spot: ring place, or who to chat with)
##   "titles": "quiet" | "greed"     "heart": "greed"
var main: Node
var anchor := Vector3.ZERO
var anomaly: Anomaly
var mobs: Array = []

## Set the stage. Changes "from" and "look" to world positions.
func stage(v: Dictionary) -> void:
	mobs.clear()
	anomaly = null
	Game.mist_override = float(v.get("mist", -1.0))
	Game.rad = float(v.get("dose", 0.0))
	if v.has("camp"):
		Game.day = int(v["camp"])
		main.world.grow_camp(Game.day)
	if v.has("boards"):
		Game.upg["fence"] = int(v["boards"])
		main.world.board_windows(int(v["boards"]))
	for d in v.get("defs", []):
		if not Game.defences.has(d):
			Items.give("def:" + d, 1)
	if main.features.has("Defences"):
		main.features["Defences"]._sync(false)
		main.features["Defences"].rearm()
		var gun = main.features["Defences"].turret
		if gun and gun.mounted:
			gun.dismount()
	main.player.frozen = false
	await get_tree().process_frame
	if v.has("at"):
		anchor = _anchor(str(v["at"]))
		for k in ["from", "look"]:
			if not v.has(k):
				continue
			var o := Vector3(v[k][0], v[k][1], v[k][2])
			var p: Vector3 = main.world.ground.on(Vector3(o.x, 0, o.z)) + Vector3(0, o.y, 0) if v["at"] == "ground" else anchor + o
			v[k] = [p.x, p.y, p.z]

func _anchor(at: String) -> Vector3:
	var a := at.get_slice(":", 0)
	var b := at.get_slice(":", 1)
	match a:
		"place": return Game.places[b]["pos"]
		"anomaly":
			for x in main.features["Anomalies"].anomalies:
				if x.kind == b and x.label != "the lab corridor":
					anomaly = x
					return x.global_position
		"art": return main.features["Anomalies"].arts[0].global_position
		"gun": return main.features["Defences"].turret.global_position
		"flare": return main.features["Defences"].flares[int(b)]["at"]
		"gen": return main.features["Defences"].generator.global_position
		"locker": return main.features["Stash"].locker.global_position
		"heart": return main.world._heart_pos
	return Vector3.ZERO

## Called once the camera stands: the rest of the state, then the wait before the picture.
func settle(v: Dictionary, dir: String) -> void:
	var defs = main.features.get("Defences")
	for e in v.get("mobs", []):
		var from := Vector3(v["from"][0], 0, v["from"][2]) if not v.has("at") or v["at"] == "ground" else anchor
		var p := Vector3(e[1][0], e[1][1], e[1][2])
		p = main.world.ground.on(p) + Vector3(0, 0.02, 0) if v.get("at", "ground") == "ground" else from + p
		var m = main._spawn_monster(e[0], p)
		m.set_physics_process(false)
		m.rotation.y = deg_to_rad(e[2])
		mobs.append([m, float(e[3]) if e.size() > 3 else 0.0])
	if v.has("flare") and defs:
		defs.flares[int(v["flare"])]["t"] = defs.BURN
		defs.flares[int(v["flare"])]["light"].visible = true
	if v.get("man", "") == "player":
		main.player.frozen = false
		defs.turret.mount(main.player)
		main.player.cam.current = true
		main.hud.visible = true
	elif v.get("man", "") == "tolik":
		var t = main._npc("Tolik 'Mute'")
		t.global_position = defs.tolik_post()
	if v.has("titles"):
		await _titles(v, dir)
		return
	await frames(int(float(v.get("seconds", 1.5)) * 60.0))
	for e in mobs:
		if e[1] > 0.0 and e[0].has_method("_show"):
			e[0].cloak = e[1]
			e[0]._show(e[1])
		e[0]._eye_cd = 0.0
		e[0]._eyes_tick(0.1)
	if v.has("heart") and main.expedition:
		main.world._take_heart()
	if v.has("clip"):
		await _clip(v, dir)
	elif v.has("bolts") and anomaly:
		fire()
		await frames(int(v["bolts"]))
	for e in mobs:
		e[0]._eye_cd = 0.0
		e[0]._eyes_tick(0.1)
	await frames(4)                 # (what was just changed has to be drawn first)

## Set the anomaly off, as if a bolt had gone in.
func fire() -> void:
	if anomaly.kind == "vortex":
		anomaly._snap([main.player])
		main.player.health = 100.0
	elif anomaly.kind != "acid":
		anomaly._fire = Anomaly.LASTS[anomaly.kind]
		anomaly._cd = 9.0
		anomaly._on()

func done(v: Dictionary) -> void:
	if v.get("man", "") == "player":
		main.features["Defences"].turret.dismount()
	main.player.frozen = true

func _clip(v: Dictionary, dir: String) -> void:
	var out := dir.path_join(str(v["name"]))
	DirAccess.make_dir_recursive_absolute(out)
	var n := int(float(v["clip"]) * 30.0)
	for f in n:
		if anomaly and v.has("bolts") and f % 75 == 30:
			fire()
		await get_tree().process_frame
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
		img.save_jpg(out.path_join("%04d.jpg" % f), 0.9)

## The end titles, at a few moments.
func _titles(v: Dictionary, dir: String) -> void:
	var t = main.features["Titles"]
	Game.test_mode = false
	t.play(str(v["titles"]))
	for i in int(v.get("stills", 6)):
		await get_tree().create_timer(float(v.get("every", 6.0))).timeout
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("%s_%d.jpg" % [v["name"], i + 1]), 0.9)
	Game.test_mode = true

func frames(n: int) -> void:
	for f in n:
		await get_tree().process_frame
