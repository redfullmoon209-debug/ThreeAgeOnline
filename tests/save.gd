extends SceneTree
func _init():
	var game=preload("res://scripts/core/game.gd").new()
	var codec=preload("res://scripts/core/browser_save.gd")
	game.populate()
	var id=game.create("นักเดินทาง","ผู้พิทักษ์",[1,2,3,1,0])
	var p=game.chars[id]
	game.active[id]=true
	var t=game.mobs.m00_1_1
	p.pos=t.pos
	p.target=t.id
	game.command(p,"attack")
	for i in 140: game.tick(.05)
	var encoded=codec.encode(game.snapshot())
	var copy=preload("res://scripts/core/game.gd").new()
	copy.restore(codec.decode(encoded))
	if not id in copy.chars or not p.xp or p.gold<=2200 or copy.chars[id].xp!=p.xp or copy.chars[id].gold!=p.gold or copy.chars[id].kills!=1 or copy.mobs[t.id].hp!=0:quit(1);return
	var legacy=game.snapshot().duplicate(true)
	legacy.erase("town_layout")
	var old=legacy.mobs[t.id]
	old.home=Vector2(0,-22)
	old.pos=old.home
	var ready=old.ready
	copy.restore(legacy)
	if copy.mobs[t.id].home!=t.home or copy.mobs[t.id].hp!=0 or copy.mobs[t.id].ready!=ready:quit(1);return
	copy.restore(copy.snapshot())
	if copy.mobs[t.id].home!=t.home:quit(1);return
	var prior=game.snapshot().duplicate(true)
	var hero=prior.chars[id]
	var coat=game.stack("a12_100_n1_q5")
	coat.merge({"plus":8,"mode":2,"lock":true,"cards":["card1"]},true)
	hero.gear["3"]=coat
	hero.history=[{"out":[coat.duplicate(true)],"in":[game.stack("w0_1_9_n")]}]
	hero.bank.append(game.stack("w0_0_6_n"))
	hero.bag.append(game.stack("a1_43_n2_q3"))
	prior.guilds["qa"]={"bank":[game.stack("w6_1_95_n_q4")]}
	prior.loot["qa"]={"item":"w2_1_55_n","map":0}
	copy.restore(codec.decode(codec.encode(prior)))
	hero=copy.chars[id]
	coat.id="a12_90_n1_q5"
	if hero.history[0].out[0]!=coat or hero.history[0]["in"][0].id!="w0_1_5_n":quit(1);return
	if hero.gear["3"]!=coat or hero.bank.back().id!="w0_0_5_n" or hero.bag.back().id!="a1_30_n2_q3":quit(1);return
	if copy.guilds.qa.bank[0].id!="w6_1_90_n_q4" or copy.loot.qa.item!="w2_1_45_n":quit(1);return
	copy.restore(copy.snapshot())
	if copy.chars[id].gear["3"]!=coat:quit(1);return
	print("PASS gear migration, colors, enhance, cards, vaults and drops")
	print("PASS browser codec ",encoded.length()," bytes. XP ",p.xp," gold ",p.gold)
	quit()
