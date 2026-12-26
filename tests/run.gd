extends SceneTree
var g=preload("res://scripts/gm/console.gd").new()
var d=g.d
var count=0
var failures=0
func check(ok,msg):
	count+=1
	if not ok: failures+=1;printerr("FAILED ",msg)

func at(p,n):
	var s=d.spawn_points[g.npc_key(p.map,n)]
	p.pos=Vector2(s.x,s.z)

func player(n):
	var id=g.create(n,n,[0,1,0,0,0])
	g.active[id]=true
	return g.chars[id]

func _initialize(): run.call_deferred()

func run():
	seed(1974)
	g.populate()
	var p=player("อรุณ")
	var u=player("จันทรา")
	check(d.skills.size()==66 and d.monsters.size()==75 and d.bosses.size()==32 and d.maps.size()==9,"content")
	check(g.create("other","อรุณ",[])=="","unique")
	check(g.command(p,"gm","gold",1000)==g.BAD,"no gm")
	check(g.command(p,"stat","0",1)==g.BAD,"no budget")
	for table in d.drop_tables:
		for r in d.drop_tables[table]:
			for key in r.items:
				var a=d.items[key]
				if a.get("rare",false) and a.slot<2 and a.level>=60: check(table in d.bosses,"legend")
	check(d.shops.size()==38 and g.npc_roles(0).size()==10 and g.npc_roles(1).size()==6,"town layout")
	for m in 6:
		var test={"map":m,"pos":Vector2.ZERO}
		check(g.safe(test),"centre "+str(m))
		var h=d.maps[m].safe
		var edges=[Vector2(h,0),Vector2(0,h),Vector2(h,-h)] if m<4 else [Vector2(15,0),Vector2(0,10),Vector2(9,8)]
		if m==0:edges=[Vector2(h,0),Vector2(0,h),Vector2(90,-120)]
		for pos in edges:
			test.pos=pos
			check(g.safe(test),"red edge")
			test.pos*=1.001
			check(not g.safe(test),"outside red")
		for role in g.services(m):
			var loc=d.spawn_points[g.npc_key(m,role)]
			test.pos=Vector2(loc.x,loc.z)
			check(g.nearby(test,role),"service "+str(role))
			check(g.safe(test)==(m<4 or role in [5,14]),"safe area "+str(role))
			check(g.in_town(test)==(m<4 or role!=10),"gate placement")
		g.warp(p,m)
		check(g.command(p,"town_warp","",7)==g.BAD,"no remote pad")
		at(p,14)
		check(g.command(p,"town_warp","",99)==g.BAD,"no forged destination")
		check(g.command(p,"warp","",0)!=g.OK,"pad cannot cross maps")
		check(g.command(p,"town_warp","",10)==g.OK and g.nearby(p,10) and p.map==m,"pad to gate")
		check(g.command(p,"town_warp","",14)==g.OK and g.nearby(p,14) and g.safe(p),"gate return")
		check(g.command(p,"town_warp","",7)==g.OK and g.nearby(p,2) and g.safe(p)==(m<4),"weapon district")
		check(g.command(p,"buy","hp",1)==g.BAD,"pharmacy distance")
		check(not g.nearby(p,8),"separate smith")
	g.warp(p,0)
	check(g.command(p,"buy","hp",1)==g.BAD,"distance")
	at(p,5)
	var gold=p.gold
	check(g.command(p,"buy","hp",2)==g.OK and p.gold==gold-30,"purchase")
	check(g.command(p,"buy","hp",-1)==g.BAD,"no negative buy")
	check(g.command(p,"sell",p.bag[0].uid,2)==g.OK and p.gold<gold,"sell spread")
	var v=g.stats(p,true)
	at(p,6)
	g.command(p,"buy","food2",1)
	g.command(p,"use",g.find_item(p.bag,"food2").uid)
	check(p.growth==35 and g.age(p)==0,"food")
	p.growth=500
	check(g.age(p)==1 and g.stats(p).mod==1.075,"age two")
	p.growth=1500
	check(g.stats(p,true).mod==v.mod and g.stats(p).mod==1.15,"age excluded in pvp")
	at(p,11)
	g.command(p,"quest","hello")
	check(g.command(p,"quest","hello")!=g.BAD and g.command(p,"quest","hello")==g.BAD,"one time reward")
	at(p,9)
	var uid=p.bag[0].uid
	g.command(p,"deposit",uid)
	check(g.command(p,"deposit",uid)==g.BAD and g.command(p,"withdraw",uid)==g.OK and g.command(p,"withdraw",uid)==g.BAD,"atomic bank")
	p.gold=5000000
	at(p,8)
	var raw=g.stack("a0_1_n0")
	p.bag.append(raw)
	check(g.command(p,"craft",raw.uid)==g.OK and g.available(p,"a0_1_n0_q2")==1,"smith craft")
	var resale=g.stack("a0_1_n1")
	resale.plus=1
	p.bag.append(resale)
	var cash=p.gold
	check(g.safe(p) and g.in_town(p) and g.command(p,"sell",resale.uid,1)==g.OK,"sell in walled town")
	check(p.gold==cash+d.items[resale.id].sell and not p.bag.has(resale),"resale value")
	p.pos=Vector2(0,-184)
	check(g.command(p,"sell",uid,1)!=g.OK and g.by_uid(p.bag,uid),"no field sale")
	at(p,8)
	g.command(p,"off","3")
	var shirt=p.bag.back()
	for id in ["hole","safe","sun","card0","e1"]:g.give(p,id,80)
	for i in 4:
		check(g.command(p,"hole",shirt.uid)==g.OK and g.command(p,"card",shirt.uid,0)==g.OK,"pierce")
	check(g.command(p,"hole",shirt.uid)==g.BAD,"hole cap")
	check(g.command(p,"element",shirt.uid,1)==g.OK and shirt.element==1,"element")
	g.command(p,"mode",shirt.uid,1)
	g.command(p,"mode",shirt.uid,2)
	check(shirt.mode==2,"exclusive")
	for i in 2:g.command(p,"enhance",shirt.uid,0)
	check(shirt.plus==2 and g.scaled(shirt).hp>d.items[shirt.id].hp,"enhance")
	shirt.plus=9
	var old=d.enhancement.chance[9]
	d.enhancement.chance[9]=0
	g.command(p,"enhance",shirt.uid,1)
	check(shirt.plus==9 and g.available(p,"safe")==79 and p.bag.has(shirt),"protected")
	g.command(p,"enhance",shirt.uid,0)
	check(not p.bag.has(shirt),"break")
	d.enhancement.chance[9]=old
	at(p,0)
	check(g.command(p,"job","",1)==g.BAD,"early job")
	for key in ["class","side","advance"]:
		var q=d.quests[key]
		g.earn(p,3000000000)
		check(p.level==q.level and g.required_trial(p)==key,"stop at "+key)
		var role=1 if key=="side" else 0
		var op="side" if role else "job"
		var choice=5 if key=="advance" else 1
		at(p,role)
		g.command(p,op,"",choice)
		check(key not in p.done and g.command(p,"gm","skip_trial")==g.BAD,"no shortcut "+key)
		at(p,11)
		g.command(p,"quest",key)
		check(p.quests.get(key,-1)==0 and g.command(p,"quest",key)==g.BAD,"accept exactly once")
		at(p,role)
		g.command(p,op,"",choice)
		check(key not in p.done,"accept alone insufficient")
		var mob=g.mobs[q.target+"_0"]
		p.map=mob.map
		p.pos=mob.pos
		for n in q.count:g.defeated(p,mob)
		check(g.trial_ready(p,key),"kills counted "+key)
		g.warp(p,0)
		at(p,role)
		g.command(p,op,"",choice)
		check(key in p.done and key not in p.quests,"delivered "+key)
		if key=="side":
			at(p,13)
			check(p.level==15 and p.side==1 and g.command(p,"guild","นักรบ")!=g.OK and not p.guild,"Lv15 faction only")
			g.earn(p,d.exp_curve[15]-p.xp)
			p.side=0
			check(p.level==16 and g.command(p,"guild","นักรบ")!=g.OK and not p.guild,"Lv16 requires faction")
			p.side=1
			at(p,1)
			check(g.command(p,"guild","นักรบ")!=g.OK and not p.guild,"registrar required")
			at(p,13)
			check(g.command(p,"guild","นักรบ")==g.OK and p.guild=="นักรบ","Lv16 found guild")
			check(g.command(p,"leave","guild")==g.OK and not p.guild,"leave guild")
	g.earn(p,3000000000)
	check(p.level==100 and g.points(p)==297 and p.xp==0 and p.job==5 and p.side==1,"level cap")
	at(p,10)
	check(g.command(p,"warp","",4)!=g.OK,"ticket required")
	g.command(p,"buy","t4_1",1)
	g.command(p,"use",g.find_item(p.bag,"t4_1").uid)
	check(g.command(p,"warp","",4)==g.OK,"ticket")
	p.ticket["4"]=g.now-1
	g.tick(.05)
	check(p.map==0,"expired")
	u.level=100
	u.pos=p.pos
	g.command(p,"invite",u.id,0,"party")
	check(g.command(u,"accept","party")==g.OK and p.party==u.party,"party")
	g.command(p,"invite",u.id,0,"trade")
	g.command(u,"accept","trade")
	g.command(u,"money","",100,g.trades[p.id].revision)
	g.command(u,"confirm","",1,g.trades[p.id].revision)
	g.command(p,"offer",uid,0,g.trades[p.id].revision)
	check(g.trades[p.id].ready.size()==0,"offer change clears ready")
	var prev=p.gold
	for stage in [1,2]:
		if stage==2:
			for user in [p,u]:check(g.command(user,"review","",0,g.trades[p.id].revision)==g.OK,"review")
		for user in [p,u]:check(g.command(user,"confirm","",stage,g.trades[p.id].revision) in [g.OK,"ตรวจสอบอีกครั้ง","แลกเปลี่ยนแล้ว"],"confirm")
	check(p.gold==prev+100 and g.by_uid(u.bag,uid) and not g.by_uid(p.bag,uid),"exchange")
	at(p,13)
	u.pos=p.pos
	u.side=2
	g.command(p,"guild","ไพรทอง")
	g.command(p,"invite",u.id,0,"guild")
	check(g.command(u,"accept","guild")==g.BAD,"guild faction")
	check(not g.legal(p,u),"safe")
	p.pos=Vector2(-185,-25)
	u.pos=p.pos
	check(g.legal(p,u),"pvp zone")
	g.outfit(p,true,10,1)
	g.outfit(u,true,10,1)
	check(g.calculate(p,u,g.normal(p),false).amount<u.hp/3.0,"pvp not one hit")
	g.leave(p,"party")
	g.leave(u,"party")
	p.map=0
	p.pos=Vector2(-182,-12)
	u.pos=p.pos
	var tested=0
	var models=preload("res://tests/models.gd").new()
	root.add_child(models.actor)
	models.exercise(g,check)
	for s in d.skills.values():
		p.job=s.job
		p.learn={s.id:20}
		p.buff={}
		p.cd={}
		p.gear={}
		for k in d.items:
			var it=d.items[k]
			if it.get("job",-1)==s.job and it.get("weapon","") in s.weapons:
				p.gear[str(it.slot)]=g.stack(k)
				break
		g.refill(p)
		var dummy=g.mobs.d0_0
		dummy.pos=p.pos+Vector2.RIGHT
		dummy.buff={}
		dummy.hp=dummy.maxhp
		p.target=dummy.id
		if s.utility:
			p.target=p.id
			if s.effect=="revive":
				u.hp=0;u.party="test";p.party="test";p.target=u.id
		var ok=g.cast(p,s.id)
		check(ok==g.OK,"cast "+s.id+" "+ok)
		check(g.cast(p,s.id)!=g.OK,"cooldown "+s.id)
		if not p.pending: continue
		var task=p.pending.pop_front()
		models.skill(g,p,s,task)
		for hit in s.hits:g.resolve(p,task)
		if s.effect=="revive":check(u.hp>0,"revive");u.party="";p.party=""
		check(p.master[s.id]==1,"mastery")
		tested+=1
	models.finish()
	check(tested==66,"skill count")
	print("CHECKS ",count," failures ",failures," skill activations ",tested)
	quit(1 if failures else 0)
