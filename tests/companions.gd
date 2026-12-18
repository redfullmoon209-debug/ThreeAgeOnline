extends SceneTree
var game=preload("res://scripts/core/game.gd").new()
var fail=0
var cases=0
func check(ok,name):
	cases+=1
	if not ok: fail+=1;printerr("FAILED ",name)
func _init():
	game.populate()
	var members=[]
	for i in 9:
		var p=game.chars[game.create("account"+str(i),"นักเดินทาง"+str(i),[0,0,0,0,0])]
		game.active[p.id]=true
		members.append(p)
	var hero=members[0]
	for i in range(1,9):
		var member=members[i]
		game.command(hero,"invite",member.id,0,"party")
		check(game.command(member,"accept","party")==(game.OK if i<8 else game.BAD),"party member limit")
	check(game.groups[hero.party].members.size()==8,"party size")
	hero.level=60
	hero.gold=80000
	var s=game.d.spawn_points.n0_12
	hero.pos=Vector2(s.x,s.z)
	for key in ["pet0","mount2"]:
		check(game.command(hero,"buy",key,1)==game.OK,"buy")
		var it=game.find_item(hero.bag,key)
		check(game.command(hero,"use",it.uid)==game.OK,"activate")
		check(game.command(hero,"sell",it.uid,1)==game.BAD,"bound")
	var mount=game.find_item(hero.bag,"mount2")
	var start=hero.pos
	hero.move=Vector2.RIGHT
	for i in 10:game.tick(.05)
	check(abs(hero.pos.distance_to(start)-6.5)<.01,"mount speed")
	hero.move=Vector2.ZERO
	hero.pos=game.mobs.m00_0_1.pos+Vector2.DOWN
	hero.target="m00_0_1"
	check(game.cast(hero,"")!=game.OK,"no mounted attack")
	game.command(hero,"use",mount.uid)
	check(game.cast(hero,"")==game.OK,"dismounted attack")
	check(game.command(hero,"use",mount.uid)!=game.OK and not hero.mount,"cannot remount during combat")
	# Keep random drops from the previous combat assertion out of this ownership fixture.
	hero.pending.clear()
	var before=game.available(hero,"seed")
	for owner in [members[1].id,hero.id]:
		game.loot[owner]={"id":owner,"item":"seed","n":1,"owners":[owner],"map":0,"pos":hero.pos+Vector2.RIGHT*8,"end":game.now+30}
	for i in 25:game.tick(.05)
	check(game.available(hero,"seed")==before+1 and game.loot.has(members[1].id),"pet ownership")
	var victim=game.mobs.m00_1_0
	members[1].pos=victim.pos+Vector2.RIGHT*game.d.balance.party_radius
	members[2].pos=victim.pos+Vector2.RIGHT*(game.d.balance.party_radius+1)
	check(members[1] in game.party_near(hero,victim) and not members[2] in game.party_near(hero,victim),"party distance")
	check(game.command(hero,"leader",members[1].id,0,"party")==game.OK,"transfer")
	check(game.command(hero,"kick",members[2].id,0,"party")==game.BAD,"old leader")
	check(game.command(members[1],"kick",members[2].id,0,"party")==game.OK,"new leader")
	print("Companion checks ",cases," failures ",fail)
	quit(1 if fail else 0)
