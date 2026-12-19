extends SceneTree
var g=preload("res://scripts/core/game.gd").new()
var p
var bad=0
var total=0
func verify(ok,what):
	total+=1
	if not ok:printerr(what);bad+=1
func cmd(k,n=0,c=""):
	var result=g.command(p,"gm",k,n,c)
	verify(result!=g.BAD,k)
	return result
func _init():
	g.populate()
	p=g.chars[g.create("qa","ผู้ตรวจ",[0,1,0,1,0])]
	g.active[p.id]=true
	verify(g.command(p,"gm","god")==g.BAD and not p.god,"unauthorized")
	var unauthorized=p.duplicate(true)
	verify(g.command(p,"gm","try",1,"a12_100_n1_q5")==g.BAD and p==unauthorized,"GM only")
	g.gm[p.id]=true
	verify(g.command(p,"gm","try",1,"bad_id")==g.BAD,"invalid item")
	verify(g.command(p,"gm","item",0,"hp")==g.BAD,"invalid count")
	verify(g.command(p,"gm","try_set",1,"hp")==g.BAD,"invalid set")
	var clone=p.duplicate(true)
	for a in g.d.items.values():
		if "slot" in a:
			var before=p.bag.size()
			verify(g.command(p,"gm","try",1,a.id)==g.OK and p.gear.values().any(func(it):return it.id==a.id),"wear "+a.id)
			verify(p.bag.size()<=before+2 and p.level==1 and p.job==0,"unchanged level and job")
		else:
			verify(g.command(p,"gm","item",1,a.id)==g.OK,"grant "+a.id)
	verify(g.command(p,"gm","try_set",1,"a12_100_n1_q5")==g.OK,"try matching gear")
	for i in range(2,6):verify(p.gear[str(i)].id=="a12_100_n%d_q5"%(i-2),"matched suit")
	p.assign(clone.duplicate(true))
	var initial=p.gear["3"].uid
	g.give(p,"w0_0_1_n",g.capacity(p)-p.bag.size())
	verify(g.command(p,"gm","try_set",1,"a12_100_n1_q5")==g.OK and g.by_uid(p.bank,initial).uid==initial,"protect originals")
	p.assign(clone.duplicate(true))
	cmd("god")
	cmd("level",100)
	cmd("skip_trial")
	verify(g.trial_ready(p,"class") and g.nearby(p,0) and p.job==0,"explicit skip leaves choice open")
	cmd("side",1)
	cmd("sex",1)
	cmd("age",2)
	verify(p.god and p.level==100 and p.look[0]==1 and p.side==1 and g.age(p)==2,"hero")
	for job in range(5,13):
		cmd("job",job)
		cmd("gear",10,"pve")
		cmd("element",3)
		cmd("holes",4)
		cmd("card",2)
		cmd("skills",20)
		verify(p.gear["0"].plus==10 and p.gear["3"].cards.size()==1 and g.stats(p).mod>1.7 and g.stats(p,true).mod==1,"gear")
	cmd("gear",10,"pvp")
	verify(g.stats(p).mod==1.15 and g.stats(p,true).mod>1.4,"pvp")
	cmd("materials",10)
	cmd("item",2,"e1")
	verify(g.available(p,"e1")==12,"inventory")
	for i in 8:
		cmd("map",i)
		verify(p.map==i,"warp")
	cmd("map",0)
	p.target="d0_0"
	cmd("dummyhp",10000000)
	cmd("dummydef",999)
	cmd("dummyelement",1)
	var t=g.mobs[p.target]
	verify(t.hp==10000000 and t.defense==999 and t.element==1,"dummy")
	var before=[p.xp,p.gold,g.loot.size()]
	for i in 15:g.strike(p,t,g.normal(p))
	verify([p.xp,p.gold,g.loot.size()]==before,"no dummy rewards")
	cmd("spawn",0,"world")
	cmd("spawn",0,"x00")
	cmd("sim",10000,"x00")
	cmd("rate",9)
	cmd("clear")
	cmd("reset")
	verify(g.chars[p.id].level==1 and not g.chars[p.id].god,"reset")
	print("GM ",total," checks, failures ",bad)
	quit(1 if bad else 0)
