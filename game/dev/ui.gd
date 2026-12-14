extends Node2D
## The backpack, the trade and the HUD's corner, with a stand-in player (no world):
##   xvfb-run engine/Godot_*linux* --path game res://dev/ui.tscn -- --out=<folder> [--hover=gun:svd]
## Shots: inventory.jpg (a gun hovered), trade.jpg (one of Kuzmich's hovered), hud.jpg.

class Stub extends Node3D:
	var weapon := "ak"
	var frozen := false
	var dead := false
	var reloading := 0.0
	var health := 42.0
	var healing := false
	var eating := 0.0
	var safe := 0
	func rounds() -> int: return 24
	func rounds_max() -> int: return 30
	func spare() -> int: return 90
	func take(w: String) -> void: weapon = w
	func recheck() -> void: pass
	func use_medkit() -> bool: return false
	func use_antirad() -> bool: return false
	func lowered() -> bool: return false

var out := ""

func _ready() -> void:
	var hover := "gun:svd"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--hover="): hover = a.substr(8)
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1920, 1080)
	var bg := TextureRect.new()
	bg.texture = Game.tex("res://assets/tex/Rust009_Color.jpg")
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.size = Vector2(1920, 1080)
	bg.modulate = Color(0.45, 0.45, 0.42)
	var under := CanvasLayer.new()
	under.layer = -1
	under.add_child(bg)
	add_child(under)
	var pl := Stub.new()
	add_child(pl)
	Game.player = pl
	Game.guns = {"ak": 24, "pm": 8, "toz": 2, "svd": 10}
	Game.slots = ["ak", "toz", "pm"] if Game.slots.size() == 3 else ["ak", "pm"]
	Game.rounds = {"5.45x39": 90, "9x18": 32, "12 gauge": 14, "7.62x54R": 20}
	Game.medkits = 3
	Game.loot = {"canned food": 4, "vodka": 2, "anti-rad": 1, "dog claw": 3, "snork foot": 1}
	Game.stock = {"gun:akm": 1, "gun:lr": 1, "gun:mosin": 1, "gun:nagant": 1, "ammo:7.62x39": 60, "medkit": 4, "canned food": 6, "anti-rad": 3}
	Game.money = 1840
	var bag := Bag.new()
	add_child(bag)
	await _frames(5)
	bag.open(false)
	await _frames(10)
	bag.point(hover)
	await _snap("inventory")
	var original := (bag._lists["mine"] as Control).get_child_count()
	var total := 0
	for title in ["Gear", "Supplies", "Finds"]:
		var button := bag.find_children("*", "Button", true, false).filter(func(b): return b.text == title.to_upper())[0] as Button
		button.set_pressed(true)
		button.pressed.emit()
		await _frames(3)
		var cells := (bag._lists["mine"] as Control).get_children()
		assert(cells.size() > 0)
		total += cells.size()
		for cell in cells:
			assert(Items.kind(cell.id) in Bag.FILTERS[title])
	assert(total == original)
	print("[ui] filters cover all %d stacks" % total)
	bag.close()
	await _frames(3)
	bag.open(true)
	await _frames(10)
	bag.point("gun:akm")
	await _snap("trade")
	Game.trader_money = 4500
	bag.move("dog claw", "mine", 2)
	bag.move("medkit", "his", 1)
	await _frames(5)
	bag.point("medkit")
	await _snap("deal")
	assert(bag._labels["Remaining"].text == "%d RUB" % (Game.money + Items.worth(bag.give, true) - Items.worth(bag.take, false)))
	print("[ui] projected trade balance OK")
	bag.close()
	await _frames(3)
	var hud := CanvasLayer.new()
	add_child(hud)
	var gm := GunMark.new()
	hud.add_child(gm)
	await _frames(60)
	await _snap("hud")
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), 0.92)
