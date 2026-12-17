extends SceneTree
func _init():
	var g=preload("res://scripts/core/game.gd").new()
	g.populate()
	var id=g.create("guest","ผู้กล้า",[0,0,0,0,0])
	var p=g.chars[id]
	g.active[id]=true
	print(g.stats(p))
	p.pos=Vector2(-8,-21)
	print(g.command(p,"target","m00_0_1"),g.command(p,"attack"))
	for i in 125: g.tick(.05)
	print([p.hp,p.xp,p.gold,p.log,g.mobs.size()])
	quit()
