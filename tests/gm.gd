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
	g.gm[p.id]=true
	cmd("god")
	cmd("level",100)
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
