extends SceneTree
func _init():
	var game=preload("res://scripts/core/game.gd").new()
	var codec=preload("res://scripts/core/browser_save.gd")
	game.populate()
	var id=game.create("นักเดินทาง","ผู้พิทักษ์",[1,2,3,1,0])
	var p=game.chars[id]
	game.active[id]=true
	p.pos=Vector2(0,-22)
	var t=game.mobs.m00_1_1
	p.target=t.id
	game.command(p,"attack")
	for i in 140: game.tick(.05)
	var encoded=codec.encode(game.snapshot())
	var copy=preload("res://scripts/core/game.gd").new()
	copy.restore(codec.decode(encoded))
	if not id in copy.chars or not p.xp or p.gold<=2200 or copy.chars[id].xp!=p.xp or copy.chars[id].gold!=p.gold or copy.chars[id].kills!=1 or copy.mobs[t.id].hp!=0:quit(1);return
	print("PASS browser codec ",encoded.length()," bytes. XP ",p.xp," gold ",p.gold)
	quit()
