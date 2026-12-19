extends SceneTree
const Game=preload("res://scripts/core/game.gd")
var g=Game.new()
var bad=0
var checks=0
var p
var u

func check(value,reason):
	checks+=1
	if not value:
		bad+=1
		printerr("FAILED ",reason)

func at(n):
	var loc=g.d.spawn_points[g.npc_key(p.map,n)]
	p.pos=Vector2(loc.x,loc.z)

func user(name):
	var id=g.create(name,name,[0,1,0,0,1,0])
	g.active[id]=true
	return g.chars[id]

func _init():
	seed(48)
	g.populate()
	p=user("เจ้าของ")
	u=user("ผู้ชม")
	p.gold=200000
	shop()
	hunts()
	trades()
	gates()
	print("SERVICES ",checks," checks • ",bad," failures")
	quit(1 if bad else 0)

func shop():
	for s in g.d.shops.values():
		for id in s.stock:check(not id in ["sun","moon"] and not "tier" in g.d.items[id],"no stones "+id)
	for table in g.d.drop_tables.values():
		for row in table:
			for item in row.items:
				check(not item in ["sun","moon"] and g.d.items[item].get("step",3)==3,"fragments only")
	at(7)
	check(g.command(p,"buy","sun",1)==g.BAD,"legacy purchase")
	check(g.command(p,"buy","stone1_0",1)==g.BAD,"stone purchase")
	at(5)
	var gold=p.gold
	check(g.command(p,"buy","bag_plus",1)==g.OK,"expand")
	g.command(p,"use",g.find_item(p.bag,"bag_plus").uid)
	check(g.capacity(p)==88 and p.gold==gold-g.d.services.bag_price,"slot count")
	for id in ["auto_loot","auto_atk"]:
		check(g.command(p,"buy",id,1)==g.OK,"auto shop")
		check(g.command(p,"use",g.find_item(p.bag,id).uid)==g.OK,"auto use")
		check(p.ticket[id]==g.now+3600,"one hour")
		if id=="auto_loot":check(not p.ticket.has("auto_atk"),"separate passes")
	g.command(p,"auto","hp",50)
	var qty=g.available(p,"hp")
	p.hp=2
	g.slow=1
	g.tick(.05)
	check(g.available(p,"hp")==qty-1 and p.hp>2,"potion use")
	p.ticket.clear()
	g.command(p,"auto","mp",0)
	p.mp=0
	g.now+=3
	g.slow=1
	qty=g.available(p,"mp")
	g.tick(.05)
	check(g.available(p,"mp")==qty,"disabled at zero")
	g.command(p,"auto","mp",40)
	g.slow=1
	g.tick(.05)
	check(p.mp>0 and g.available(p,"mp")==qty-1,"MP potion")
	p.buff={"exp2":g.now+10,"event_exp2":g.now+1,"exp3":g.now+1}
	check(g.training_boost(p)==3,"no XP stacking")
	g.now+=2
	check(g.training_boost(p)==2,"XP boost expiry")
	p.buff.clear()
	at(8)
	for tier in range(1,6):
		var key="stone%d_"%tier
		g.give(p,key+"3",125)
		for i in [3,2,1]:
			check(g.command(p,"combine",g.find_item(p.bag,key+str(i)).uid,int(pow(5,i-1)))==g.OK,"combine "+key)
		check(g.available(p,key+"0")==1 and not g.available(p,key+"3"),"125:1")
		for offset in [0,19]:check(g.stone_id(20*tier-offset)==key+"0","range boundary")
	g.command(p,"off","0")
	var it=p.bag.back()
	g.give(p,"luck")
	check(g.command(p,"enhance",it.uid,2)==g.OK and it.plus==1 and g.available(p,"luck")==0 and not g.available(p,"stone1_0"),"enhance + luck")
	check(g.command(p,"enhance",it.uid)!=g.OK and g.available(p,"stone2_0")==1,"wrong tier")
	g.command(p,"use",it.uid)
	for i in 2:
		g.give(p,"j2_1")
		g.command(p,"use",p.bag.back().uid)
	check(p.gear.has("9") and p.gear.has("14"),"ear pair")

func hunts():
	at(5)
	check(g.command(p,"buy","hunt",1)==g.OK,"buy scroll")
	var scroll=g.find_item(p.bag,"hunt")
	for i in 29:
		g.command(p,"use",scroll.uid)
		check(p.has("hunt") and p.hunt.phase=="offer" and not p.hunt.has("grade"),"no grade when rolled")
		check(g.command(p,"hunt_cancel",p.hunt.instance)==g.OK and scroll.uses==29-i,"one charge consumed")
	g.command(p,"use",scroll.uid)
	check(not g.by_uid(p.bag,scroll.uid),"30 charges")
	var h=p.hunt
	check(g.command(p,"hunt_accept",h.instance)==g.OK,"accept")
	var mob=g.mobs[h.base+"_0"]
	p.pos=mob.home
	u.pos=mob.home
	for i in h.need:
		check(not h.has("grade"),"never roll early")
		g.defeated(p,mob)
	check(h.phase=="giant" and h.grade in range(5),"rolled at spawn")
	var t=g.mobs[h.giant]
	check(t.maxhp>mob.maxhp and t.defense>mob.defense and t.base==mob.base,"same species, harder")
	var health=t.hp
	g.strike(u,t,g.normal(u))
	check(not g.legal(u,t) and t.hp==health,"other player cannot hit")
	var save=Game.new()
	save.restore(g.save_state().duplicate(true))
	check(save.mobs[t.id].maxhp==health and save.mobs[t.id].grade==h.grade,"restore giant")
	g.defeated(p,mob)
	check(g.mobs.values().filter(func(x):return x.has("owner")).size()==1,"one giant")
	var other_xp=u.xp
	g.defeated(p,t)
	check(p.hunts_won==1 and not p.has("hunt") and t.id not in g.mobs and u.xp==other_xp,"exclusive reward")
	g.defeated(p,t)
	check(p.hunts_won==1,"no double reward")
	g.warp(p,0)
	g.warp(u,0)

func offer(who,action,uid="",amount=0):
	return g.command(who,action,uid,amount,g.trades[who.id].revision)

func trades():
	g.command(p,"friend",u.id)
	check(not p.id in u.friends and g.command(u,"accept","friend")==g.OK and p.id in u.friends,"consent")
	g.command(p,"invite",u.id,0,"trade")
	g.command(u,"accept","trade")
	g.give(p,"w0_0_1_n",29)
	g.give(u,"w0_0_1_n",29)
	var start=[p.bag.duplicate(true),p.gold,u.bag.duplicate(true),u.gold]
	var old=g.trades[p.id].revision
	for who in [p,u]:
		for i in range(1,29):check(offer(who,"offer",who.bag[-i].uid)==g.OK,"28 slots")
		check(offer(who,"offer",who.bag[-29].uid)==g.BAD,"limit 28")
	check(g.command(p,"sell",p.bag.back().uid,1)!=g.OK,"blocked during trade")
	check(g.command(p,"confirm","",1,old)!=g.OK and not g.trades[p.id].ready,"reject stale")
	offer(p,"money","",100)
	for who in [p,u]:offer(who,"confirm","",1)
	check(offer(p,"confirm","",2)==g.BAD,"review required")
	check(offer(p,"money","",1)==g.BAD,"locked")
	for who in [p,u]:offer(who,"review")
	offer(p,"confirm","",2)
	check(start==[p.bag,p.gold,u.bag,u.gold],"no early settlement")
	g.command(u,"cancel")
	check(start==[p.bag,p.gold,u.bag,u.gold] and not g.trades,"cancel conserves")
	g.command(p,"invite",u.id,0,"trade")
	g.command(u,"accept","trade")
	for who in [p,u]:
		for i in range(1,29):offer(who,"offer",who.bag[-i].uid)
	for who in [p,u]:offer(who,"confirm","",1)
	for who in [p,u]:
		offer(who,"review")
		offer(who,"confirm","",2)
	check(not g.trades and p.history[0].out.size()==28 and u.history[0]["in"].size()==28 and g.by_uid(p.bag,start[2].back().uid),"28 by 28 complete")
	check(p.gold==start[1] and u.gold==start[3],"no fees")

func gates():
	for level in [15,60]:
		p.level=level
		p.job=1 if level==60 else 0
		p.side=1 if p.job else 0
		p.xp=0
		g.earn(p,2000000000)
		check(p.xp==0 and p.level==level,"no XP %d"%level)
	p.job=5
	g.earn(p,20)
	check(p.xp==20,"resumed")
	var mp=g.stats(p).mp
	check(g.command(p,"allocate","1,1,1,1,2")==g.OK and g.stats(p).mp>mp,"stats preview/commit")
	check(g.command(p,"allocate","1,-1,0,0,0")==g.BAD,"no refund")
	p.level=100
	var gold=p.gold
	var keep=[p.stats.duplicate(),p.gear.duplicate(true),p.growth,g.stats(p).mod]
	check(g.command(p,"form","1,2,1,0,0",2)==g.BAD and gold==p.gold,"locked")
	for id in g.d.bosses:
		var t=g.mobs[id+"_0"]
		p.map=t.map
		p.pos=t.home
		t.threat[p.id]=10
		g.defeated(p,t)
	g.warp(p,0)
	gold=p.gold
	check(g.can_change(p) and g.command(p,"form","1,2,1,0,0",2)!=g.BAD,"boss set unlock")
	check(g.age(p)==2 and p.gold==gold-g.d.services.age_price and keep==[p.stats,p.gear,p.growth,g.stats(p).mod],"cosmetic only")
