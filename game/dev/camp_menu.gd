extends Node
## The main menu as the player sees it: the camp with the menu on the PDA (camp.gd takes its pictures).
##   xvfb-run engine/Godot_*linux* --path game --audio-driver Dummy res://dev/camp_menu.tscn -- --campshot=<folder>/camp.jpg

func _ready() -> void:
	var menu: CanvasLayer = (load("res://scripts/menu.gd") as GDScript).new()
	add_child(menu)
	var c: Node3D = load("res://camp.tscn").instantiate()
	add_child(c)
	menu.camp = c
	menu.show_page("main")
