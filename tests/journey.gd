extends SceneTree
# Fast-forward travel, rests and respawn waits. Iterate ordinary hits, rewards and shops.
var g=preload("res://scripts/core/game.gd").new()
var p
var d=g.d
var gold_in=0
var costs=0
var elapsed=0.0
var kills=0
var rare=0
var upgrades=false
var last_level=0
var advanced=5
var primary=1

func stop(reason):
	printerr("FAILED ",reason," level ",p.level," coins ",p.gold)
	quit(1)
	return false

func visit(n):
	var spot=d.spawn_points[g.npc_key(p.map,n)]
	p.pos=Vector2(spot.x,spot.z)

func buy(k,n=1):
	var a=d.items[k]
	visit(a.shop)
	var original=p.gold
	if g.command(p,"buy",k,n)!=g.OK:return false
	costs+=original-p.gold
	return true

func equip_shop():
	for slot in [0,3,2,4,5]:
		var best=""
		var current=p.gear.get(str(slot),{})
		var level=d.items[current.id].level if current else 0
		for k in d.shops[g.npc_key(p.map,7)].stock:
			var a=d.items[k]
			if a.get("job",-1)==p.job and a.get("slot",-1)==slot and a.level>level and a.level<=p.level:
				best=k;level=a.level
		if best and p.gold>d.items[best].price+300 and buy(best):
			var it=g.find_item(p.bag,best)
			g.command(p,"use",it.uid)
			if current:g.command(p,"sell",current.uid,1)

func prep():
	if p.level==last_level:return true
	if p.level in [15,30,60]:print("ARRIVAL ",p.level," ",roundi(elapsed),"s kills ",kills)
	last_level=p.level
	if p.map!=0:
		visit(10)
		if g.command(p,"warp","",0)!=g.OK:return stop("return to capital")
	visit(11)
	if p.level==1:
		g.command(p,"quest","hello")
		g.command(p,"quest","hello")
		g.command(p,"quest","daily")
		g.command(p,"quest","qm00_0")
	for k in p.quests.keys():g.command(p,"quest",k)
	if p.level==15 or p.level==60:
		while g.required_trial(p):
			var trial=g.required_trial(p)
			var q=d.quests[trial]
			visit(11)
			g.command(p,"quest",trial)
			if trial not in p.quests:return stop("accept "+trial)
			var field=d.spawn_points[q.target].map
			if field!=0:
				visit(10)
				if g.command(p,"warp","",field)!=g.OK:return stop("trial field")
			for i in q.count:
				if not hunt(g.mobs[q.target+"_0"]):return false
			if field!=0:
				visit(10)
				if g.command(p,"warp","",0)!=g.OK:return stop("trial return")
			visit(1 if trial=="side" else 0)
			if trial=="side":g.command(p,"side","",1)
			else:g.command(p,"job","",primary if trial=="class" else advanced)
			if trial not in p.done:return stop("complete "+trial)
		if p.job!=(primary if p.level==15 else advanced) or p.side!=1:return stop("job")
	var to=0 if p.level<45 else 1 if p.level<60 else 2 if p.level<80 else 3
	if to!=p.map:
		visit(10)
		if g.command(p,"warp","",to)!=g.OK:return stop("travel")
	if g.points(p):g.command(p,"stat","3" if d.classes[primary].magic else "0",g.points(p))
	for s in d.skills.values():
		if s.job==p.job and not s.utility and g.learnable(p,s) and p.sp:
			g.command(p,"learn",s.id,mini(p.sp,20-p.learn.get(s.id,0)))
			break
	for it in p.bag.duplicate():
		if "slot" in d.items[it.id] or it.id in ["silk","guild"]:g.command(p,"sell",it.uid,it.n)
	equip_shop()
	if p.level>=7 and not upgrades and p.gold>=5000 and "3" in p.gear:
		# Fixture for the rare ingredient only. Conversion and upgrade use real commands.
		visit(8)
		var level=d.items[p.gear["3"].id].level
		g.give(p,g.stone_id(level,3),125)
		for step in [3,2,1]:
			var src=g.find_item(p.bag,g.stone_id(level,step))
			if not src or g.command(p,"combine",src.uid,int(pow(5,step-1)))!=g.OK:return stop("combine")
		for k in ["hole","card0","e1"]:
			if not g.available(p,k) and not buy(k):return stop("materials")
		visit(8)
		var it=p.gear["3"]
		g.command(p,"off","3")
		for op in ["enhance","hole","card","element"]:
			if g.command(p,op,it.uid,int(op=="element"))!=g.OK:return stop(op)
		g.command(p,"use",it.uid)
		upgrades=true
	if p.level>=30 and p.gold>65000 and g.age(p)<2:
		if buy("food4",15):
			for i in 15:g.command(p,"use",g.find_item(p.bag,"food4").uid)
	if p.level==45:
		if not buy("t4_1"):return stop("ticket buy")
		g.command(p,"use",g.find_item(p.bag,"t4_1").uid)
		visit(10)
		if g.command(p,"warp","",4)!=g.OK:return stop("ticket gate")
		visit(10)
		if g.command(p,"warp","",1)!=g.OK:return stop("ticket exit")
	if g.available(p,"hp")<10:buy("hp",20)
	if p.level in [1,5,10,14,15,30,45,60,75,90,100]:print("level ",p.level," coins ",p.gold," kills ",kills," sec ",roundi(elapsed)," age ",g.age(p))
	return true

func hunt(t):
	if t.hp<=0:
		g.now=max(t.ready+.01,g.now)
		g.brain(t,.05,[p])
		t=g.mobs[t.id]
	p.pos=t.home+Vector2.UP*1.4
	t.pos=t.home
	p.target=t.id
	g.now+=5
	var start=g.now
	var v=g.stats(p)
	while t.hp>0:
		if p.hp<=0 or g.now-start>90:return stop("encounter "+t.id)
		if p.hp<.62*v.hp:
			var pot=g.find_item(p.bag,"hp")
			if pot:g.command(p,"use",pot.uid)
		var s=g.normal(p)
		for key in p.learn:
			var candidate=d.skills[key]
			if not candidate.utility and g.cast(p,key)==g.OK:
				p.pending.clear()
				s=candidate
				break
		var interval=1/v.speed if not s.id else p.cd.action-g.now
		g.now+=s.impact
		var before=p.gold
		for i in s.hits:
			if t.hp>0:g.strike(p,t,s)
		gold_in+=p.gold-before
		g.now+=interval-s.impact+.001
		if t.hp>0:g.brain(t,interval,[p])
		p.fp=mini(v.fp,p.fp+roundi(interval*.04*v.fp))
	for drop in g.loot.values():
		if d.items[drop.item].get("rare",false):rare+=1
	g.command(p,"pickup")
	elapsed+=g.now-start
	kills+=1
	if p.hp<v.hp*.55 or kills%7==0:
		g.now+=18
		g.refill(p)
		elapsed+=18
	return true

func _init():
	advanced=clampi(OS.get_environment("TEST_JOB").to_int(),5,12)
	primary=d.classes[advanced].parent
	seed(39811)
	g.populate()
	p=g.chars[g.create("road","ผู้ฝึกหัด",[0,0,0,0,1])]
	g.active[p.id]=true
	while p.level<100 and kills<35000:
		if not prep():return
		var choice={}
		for t in d.monsters.values():
			if t.map!=p.map or t.rank==2 or t.level>p.level: continue
			if not choice or t.level>=choice.level:choice=t
		if not choice or not hunt(g.mobs[choice.id+"_0"]):return
	if not prep():return
	if not p.done.has_all(["class","side","advance"]) or p.level!=100 or p.xp!=0 or g.age(p)!=2 or not upgrades or not rare:stop("progression");return
	var copy=preload("res://scripts/core/game.gd").new()
	copy.restore(bytes_to_var(var_to_bytes(g.snapshot())))
	if copy.chars[p.id].gold!=p.gold or copy.chars[p.id].level!=100:stop("save");return
	print(d.classes[advanced].name," PASS Lv1–100 • kills ",kills," loot rare ",rare," gross coins ",gold_in," purchases ",costs," balance ",p.gold," combat+rest ",roundi(elapsed))
	quit()
