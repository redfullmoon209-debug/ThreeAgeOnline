extends SceneTree
var g=preload("res://scripts/core/game.gd").new()
var failures=0
func check(ok,label):
	if not ok:
		printerr("FAILED ",label)
		failures+=1

func _initialize():
	seed(492)
	g.populate()
	var hero=g.chars[g.create("league","Tester",[0,0,1,0,0,0])]
	g.active[hero.id]=true
	var start=g.thai_day()*86400+46800
	g.now=start-300
	g.start_league()
	g.start_league()
	check(g.league.bots.size()==99 and g.chars.size()==100,"99 unique entrants")
	check(g.guilds.size()==3,"three guilds")
	for guild in g.guilds.values():
		check(guild.members.size()==33 and guild.leader in guild.members,"balanced")
	check(g.land.areas[8].size==200 and g.land.areas[8].size==g.land.areas[6].size,"arena size")
	check(g.safe({"map":8,"pos":g.land.arrival(8)}) and not g.safe({"map":8,"pos":Vector2.ZERO}),"foyer")
	for i in 220:
		g.now+=1
		for id in g.league.bots:g.training(g.chars[id])
	var bot=g.chars[g.league.bots[0]]
	check(bot.level>1 and bot.kills>0 and bot.forges>0,"training and craft")
	for i in 4:
		var u=g.chars[g.league.bots[i]]
		u.career=1+i
		for level in [15,60]:
			while u.level<level and not g.required_trial(u):g.earn(u,g.d.exp_curve[u.level])
			var clock=g.now
			for j in 300:
				g.now+=4
				g.training(u)
				if not g.required_trial(u):break
			g.now=clock
			check(u.side and u.job>=i+1 and not g.required_trial(u),"trial")
	check(g.board(hero,0,false).rows.size()==100 and g.board(hero,0,true).total==1,"filters")
	g.gm[hero.id]=true
	check(not g.board(hero,0,true).total,"GM exclusion")
	g.gm.clear()
	hero.side=1
	hero.guild="Guild"
	g.guilds.Guild={"level":1,"leader":hero.id,"members":[hero.id],"rank":{hero.id:4},"bank":[],"xp":0}
	g.now=start-1
	check(g.command(hero,"league","join")!=g.OK,"before 20:00")
	g.tick(1)
	check(g.war_phase()==1 and bot.map==8 and g.command(hero,"league","join")==g.OK,"20:00 join")
	check(not g.legal(hero,bot),"protected")
	g.now+=4
	check(not g.legal(hero,bot) and g.legal(hero,g.chars[g.league.bots[1]]),"faction targeting")
	for i in 500:g.tick(.05)
	check(not g.league.results[1].is_empty(),"faction combat")
	g.now=start+600
	g.tick(.05)
	check(g.war_phase()==2 and hero.map==8 and g.league.bots.all(func(id):return g.chars[id].map==8),"guild switch")
	g.now+=4
	check(g.legal(hero,bot) and not g.legal(bot,g.chars[g.league.bots[3]]),"guild targeting")
	hero.pos=Vector2.ZERO
	g.last_capture=-1
	g.next_think=0
	g.league_tick()
	check(g.league.results[2].get("Guild",0)==1,"capture")
	for i in 500:g.tick(.05)
	check(g.league.results[2].size()>=2,"guild combat")
	g.now=start+1800
	g.tick(.05)
	check(hero.map==0 and bot.map!=8 and not g.war_phase(),"20:30 finish")
	for i in 300:g.activity(hero)
	var before=hero.gold
	g.command(hero,"league","claim")
	g.command(hero,"league","claim")
	check(hero.gold==before+3500,"single payout")
	g.now+=7*86400
	g.season_roll()
	check(hero.get("purse",0)>0,"weekly prize")
	var codec=load("res://scripts/core/browser_save.gd")
	var saved=codec.encode(g.save_state())
	var copy=load("res://scripts/core/game.gd").new()
	copy.restore(codec.decode(saved))
	copy.start_league()
	check(copy.chars.size()==100 and copy.league.bots==g.league.bots and copy.chars[bot.id].level==bot.level,"save/load")
	print("LEAGUE failures ",failures," scores ",g.league.results," save bytes ",saved.length())
	quit(int(failures>0))
