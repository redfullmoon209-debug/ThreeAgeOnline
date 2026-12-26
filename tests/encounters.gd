extends SceneTree
var g=preload("res://scripts/gm/console.gd").new()
var d=g.d
var failures=0
var cases=0
func check(flag,msg):
	cases+=1
	if not flag: printerr("FAILED ",msg);failures+=1
func _init():
	seed(1073)
	var bangkok_day=floor((g.now+25200)/86400)
	g.now=bangkok_day*86400+46800-1
	g.populate()
	var p=g.chars[g.create("A1","มะลิ",[1,0,0,0,0])]
	var u=g.chars[g.create("A2","เมฆา",[0,0,1,1,1])]
	g.active={p.id:true,u.id:true}
	for t in g.mobs.values():
		if t.map==0 and t.rank>=0 and t.rank<3 and t.level<=14:
			p.pos=t.pos
			var hp=p.hp
			for i in 10:g.brain(t,.1,[p])
			check(not t.threat and p.hp==hp,"no first strike "+t.id)
	p.pos=Vector2.ZERO
	u.pos=p.pos
	g.warp(p,6)
	p.level=100
	u.level=100
	p.side=1
	u.side=2
	g.outfit(p,true,10,1)
	g.outfit(u,true,10,2)
	check(g.mobs.world_0.hp==0,"pre 20")
	g.tick(1.02)
	var boss=g.mobs.world_0
	check(boss.hp>0,"20:00")
	p.pos=boss.pos+Vector2.RIGHT
	g.warp(u,6)
	u.pos=p.pos
	g.brain(boss,.1,[p,u])
	check(boss.warn>g.now,"telegraph")
	var hp=p.hp
	var other=u.hp
	u.pos+=Vector2.RIGHT*8
	g.now+=1.8
	g.brain(boss,.1,[p,u])
	check(p.hp<hp and u.hp==other,"dodge warning")
	boss.threat={p.id:500,u.id:250}
	boss.hp=0
	var coins=p.gold
	g.defeated(p,boss)
	check(p.gold>coins and u.gold>coins and p.gold>u.gold,"boss share")
	check(abs(boss.ready-(bangkok_day*86400+46800+86400))<.1,"next day")
	var copy=preload("res://scripts/gm/console.gd").new()
	copy.restore(bytes_to_var(var_to_bytes(g.snapshot())))
	check(copy.mobs.world_0.hp==0 and copy.mobs.world_0.ready==boss.ready,"no replay on save")
	var t=g.mobs.x00_0
	g.warp(p,7)
	p.pos=t.pos
	t.hp=0
	g.defeated(p,t)
	g.now+=21599
	g.brain(t,.1,[p])
	check(g.mobs.x00_0.hp==0,"6h not early")
	g.now+=1
	g.brain(t,.1,[p])
	check(g.mobs.x00_0.hp>0,"6h spawn")
	for key in d.bosses:
		var b=d.bosses[key]
		if b.map==7:
			for roll in d.drop_tables[key]:
				if roll.group=="ตำนาน":check(roll.factor==1 and roll.chance<=0.05,"legendary cap")
				if roll.group=="เซ็ต":check(roll.factor==10,"set 10x")
	g.warp(u,7)
	p.pos=u.pos
	check(g.safe(u) and not g.legal(p,u),"external foyer")
	p.pos=Vector2.ZERO
	u.pos=p.pos
	check(g.legal(p,u),"enemy faction")
	p.target=u.id
	var enemy_hp=u.hp
	for i in 5:g.strike(p,u,g.normal(p))
	check(u.hp>0 and u.hp<enemy_hp,"trade blows")
	g.control(u,"stun",5)
	g.now+=2
	g.control(u,"stun",5)
	check(not g.buff(u,"stun"),"stun immunity")
	u.xp=80
	g.danger(u,u.hp,true)
	check(u.xp==80,"no pvp penalty")
	g.command(u,"revive")
	g.warp(p,3)
	g.warp(u,3)
	check(not g.legal(p,u),"safe zone")
	p.gear.clear()
	u.gear.clear()
	g.refill(p)
	g.refill(u)
	var it=p.bag[0]
	var old=p.gold+u.gold
	check(g.command(p,"stall",it.uid,100)==g.OK,"stall")
	check(g.command(u,"purchase",p.id,100,it.uid)==g.OK,"private sale")
	check(g.command(u,"purchase",p.id,100,it.uid)==g.BAD,"no replay")
	check(p.gold+u.gold==old and g.by_uid(u.bag,it.uid),"conservation")
	g.warp(p,0)
	g.warp(u,0)
	var loc=d.spawn_points.n0_13
	u.pos=Vector2(loc.x,loc.z)
	p.pos=u.pos
	u.side=1
	g.command(p,"guild","สหายป่า")
	g.command(p,"invite",u.id,0,"guild")
	g.command(u,"accept","guild")
	check(p.guild==u.guild and p.guild!="","same side guild")
	g.give(p,"guild",20)
	g.command(p,"donate","",20)
	check(g.guilds[p.guild].level==2,"donation")
	g.command(u,"store",it.uid,0)
	check(g.command(u,"store",it.uid,1)==g.BAD,"bank permission")
	g.command(p,"rank",u.id,2,"guild")
	check(g.command(u,"store",it.uid,1)==g.OK and g.command(u,"store",it.uid,1)==g.BAD,"withdraw once")
	for m in [4,5]:
		var count=0
		for mob in g.mobs.values():
			if mob.map==m and mob.rank>=0:count+=1
		var ref=0
		for key in d.monsters:
			var mob=d.monsters[key]
			if mob.level>=d.maps[m].low and mob.level<=d.maps[m].high:ref+=3 if mob.rank<2 else 1
		check(count==ref*d.maps[m].density,"ticket density")
	print("ENCOUNTERS ",cases," failures ",failures)
	quit(1 if failures else 0)
