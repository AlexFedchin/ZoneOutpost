extends Node2D
## The backpack, the trade and the HUD's corner, with a stand-in player (no world):
##   xvfb-run engine/Godot_*linux* --path game res://dev/ui.tscn -- --out=<folder> [--hover=gun:svd]
## Shots: inventory.jpg (a gun hovered), suit.jpg (a spare suit hovered, then worn), trade.jpg (one of Kuzmich's hovered), hud.jpg.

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
	Game.loot = {"canned food": 4, "vodka": 2, "anti-rad": 1, "dog claw": 3, "snork foot": 1, "suit:mercst": 1, "suit:dolg": 1}
	Game.suit = "jacket"
	Game.stock = {"suit:zarya": 1, "suit:ozk": 1, "gun:akm": 1, "gun:lr": 1, "gun:mosin": 1, "gun:nagant": 1, "ammo:7.62x39": 60, "medkit": 4, "canned food": 6, "anti-rad": 3}
	Game.money = 1840
	var bag := Bag.new()
	add_child(bag)
	await _frames(5)
	bag.open(false)
	await _frames(10)
	bag.point(hover)
	await _snap("inventory")
	var stacks := bag._piles("mine")
	var cells := (bag._lists["mine"] as Control).get_children()
	assert(cells.size() == stacks.size())
	for cell in cells:
		assert(stacks[cell.id] == cell.n)
		stacks.erase(cell.id)
	assert(stacks.is_empty())
	print("[ui] all %d stacks in one grid" % cells.size())
	bag.point("suit:mercst")
	await _snap("suit_hover")
	bag.use("suit:mercst", false)                 # put it on: the jacket goes into the backpack
	await _frames(5)
	assert(Game.suit == "mercst" and Game.loot.has("suit:jacket") and not Game.loot.has("suit:mercst"))
	await _snap("suit")
	bag.strip()
	assert(Game.suit == "" and Game.loot.has("suit:mercst"))
	await _frames(5)
	await _snap("suit_off")
	bag.wear("jacket")
	assert(Game.suit == "jacket" and Game.loot.has("suit:mercst") and not Game.loot.has("suit:jacket"))
	print("[ui] suits: on, off and on again OK (protection %d %%)" % roundi(Items.guard() * 100.0))
	bag.close()
	await _frames(3)
	bag.open(true)
	await _frames(10)
	bag.point("suit:zarya")
	await _snap("trade")
	Game.trader_money = 4500
	bag.move("dog claw", "mine", 2)
	bag.move("medkit", "his", 1)
	await _frames(5)
	bag.point("medkit")
	await _snap("deal")
	assert(bag._labels["Remaining"].text == Credit.text(Game.money + Items.worth(bag.give, true) - Items.worth(bag.take, false)))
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
