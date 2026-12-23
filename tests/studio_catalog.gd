extends SceneTree

func _initialize():
	var db=preload("res://scripts/core/catalog.gd").load_all()
	if db.items.hp.price != int(OS.get_environment("EXPECTED_PRICE")):
		quit(1)
		return
	print("PASS signed revision loaded by Godot")
	quit()
