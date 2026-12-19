extends SceneTree
var g=preload("res://scripts/core/game.gd").new()
var land=g.land
var fails=0
var checks=0
func verify(value,msg):
	checks+=1
	if not value:
		fails+=1
		if fails<14:printerr("FAILED ",msg)

func run():
	var hero=g.chars[g.create("hero","ทดสอบ",[0,0,1,0,0])]
	g.active[hero.id]=true
	g.populate()
	var count=0
	var added=0
	var patrols=0
	var gates=[0,0,0,0]
	var axes=[Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP]
	for t in g.mobs.values():
		if t.map in [4,5] or t.rank<0:continue
		if t.id.begins_with("field_"):
			patrols+=1
			var side=int(t.id.get_slice("_",1))
			var axis=axes[side]
			var zone=land.areas[0].zones[side]
			verify(t.map==0 and t.rank<2 and t.level>=zone[0] and t.level<=zone[1],"patrol tier "+t.id)
			verify(t.pos.dot(axis)>absf(t.pos.dot(axis.orthogonal())),"patrol side "+t.id)
			if t.pos.distance_to(axis*147)<26:gates[side]+=1
		elif t.map<4:
			if "_extra" in t.id:added+=1
			else:count+=1
		verify(land.open(t.map,t.pos) and not g.safe(t),t.id)
	verify(count==712,"anchors")
	verify(added==1352,"original companions")
	verify(patrols>=5300 and gates.min()>=10,"capital gate coverage")
	print("CAPITAL patrols ",patrols," visible per gate ",gates)
	var least=1000
	var samples=0
	for z in range(-485,486,10):
		for x in range(-485,486,10):
			var pt=Vector2(x,z)
			if land.protected_at(0,pt) or not land.open(0,pt):continue
			var nearby=g.around(0,pt,44).filter(func(t):return t.rank>=0 and t.hp>0)
			least=mini(least,nearby.size())
			samples+=1
	verify(least>=7 and samples>=8300,"field coverage")
	print("WALKABLE ",samples," samples • minimum mobs within 44 metres ",least)
	var old=g.snapshot().duplicate(true)
	old.erase("capital_packs")
	var total=g.mobs.size()
	for id in old.mobs.keys():
		if id.begins_with("field_"):old.mobs.erase(id)
	old.mobs.m00_1_1.hp=0
	old.mobs.m00_1_1.ready=g.now+90
	var copy=preload("res://scripts/core/game.gd").new()
	copy.restore(old)
	verify(copy.mobs.size()==total and copy.mobs.m00_1_1.hp==0 and copy.mobs.m00_1_1.ready==old.mobs.m00_1_1.ready,"capital upgrade")
	copy.mobs.field_0_0_0_0.hp=0
	copy.restore(copy.snapshot())
	verify(copy.mobs.size()==total and copy.mobs.field_0_0_0_0.hp==0,"do not duplicate or revive packs")
	var compact=copy.save_state().duplicate(true)
	verify(compact.mobs.size()<total and compact.mobs.has("field_0_0_0_0"),"compact pack saves")
	copy.restore(compact)
	verify(copy.mobs.size()==total and copy.mobs.field_0_0_0_0.hp==0,"restore sparse")
	for m in [0,1,2,3,6,7]:
		g.warp(hero,m)
		var area=land.areas[m]
		var half=area.size*.5
		verify(g.safe(hero) and land.open(m,hero.pos),"arrival "+str(m))
		if m<4:
			for axis in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
				var at=axis*area.safe
				verify(land.clear(m,at-axis*10,at+axis*10),"open gate")
				for side in [-1,1]:
					var centre=at+side*axis.orthogonal()*5.95
					verify(land.clear(m,centre-axis*10,centre+axis*10,.01),"gate width")
				var wall=at+axis.orthogonal()*13
				verify(not land.clear(m,wall-axis*10,wall+axis*10),"blocking wall")
				verify(g.safe({"pos":land.move(m,wall-axis*10,wall+axis*10),"map":m}),"dash")
				verify(not land.open(m,axis*(half+1)),"edge")
			for role in g.services(m):
				var o=g.d.spawn_points[g.npc_key(m,role)]
				var dest=Vector2(o.x,o.z)
				if m>0 and role==14:dest.y=2.6
				verify(land.open(m,dest),str(m)+" NPC "+str(role))
			for z in area.zones:
				var key=area.zones.find(z)
				var camp=area.camps.filter(func(group):return group[0]==key)[0]
				var pt=camp[2][0]
				var at=hero.pos
				for target in land.route(m,at,Vector2(pt[0],pt[1])):
					verify(land.clear(m,at,target,.38),"route "+str(m)+" "+str(at)+" -> "+str(target))
					at=target
			if m>0:
				hero.pos=Vector2(36,24)
				hero.level=g.d.maps[m].low
				var q=["","qm11_0","qm15_0","qm20_0"][m]
				g.command(hero,"quest",q)
				verify(hero.quests.has(q),"local quest "+q)
		else:
			verify(land.clear(m,hero.pos,Vector2.ZERO),"approach")
			verify(not land.protected_at(m,Vector2(0,half-.1)) and land.protected_at(m,Vector2(0,half+.1)),"external safe zone only")
			verify(not land.open(m,Vector2(7,half-.01)),"entrance wall")
			for deg in 360:
				var v=Vector2.from_angle(deg_to_rad(deg))*(half-1)
				var covered=m==7 and abs(deg%90-45)<=5
				verify(land.clear(m,Vector2.ZERO,v)!=covered,"cover "+str(deg))
			var edge=Vector2(8,half+.5)
			verify(land.move(m,edge,edge+Vector2.UP*9).y>=half,"locked outside gate")
			hero.pos=land.exit_at(m)
			verify(g.command(hero,"warp","",0)==g.OK,"return")
	for m in [0,4,5]:
		for role in g.services(m):
			var loc=g.d.spawn_points[g.npc_key(m,role)]
			var at=land.arrival(m)
			for target in land.route(m,at,Vector2(loc.x,loc.z)):
				verify(land.clear(m,at,target,.38),"service route %d/%d "%[m,role]+str(at)+" -> "+str(target))
				at=target
	for t in g.mobs.values():
		if t.map in [4,5]:verify(land.open(t.map,t.home),"ticket spawn "+t.id)
	for z in [0,-58,-116,-174]:
		verify(land.clear(4,Vector2(0,z),Vector2(50,z),.38),"pier "+str(z))
		verify(not land.open(4,Vector2(45,z+6)),"water boundary")
		verify(land.move(4,Vector2(48,z),Vector2(57,z)).x<51,"pier end")
	verify(not land.protected_at(0,Vector2(130,130)),"round corners")
	for gate in land.areas[0].portals:
		g.warp(hero,0)
		hero.pos=Vector2(gate[0],gate[1])
		hero.level=1
		verify(g.command(hero,"warp","",gate[2])!=g.OK,"level lock")
		hero.level=100
		verify(g.command(hero,"warp","",gate[2])==g.OK and hero.map==gate[2] and g.safe(hero),"linked arrival")
	g.warp(hero,7)
	hero.pos=Vector2(28,28)
	var boss=g.mobs.x00_0
	boss.pos=Vector2(34,34)
	verify(not g.legal(hero,boss),"sightline")
	g.warp(hero,0)
	var legacy=g.snapshot().duplicate(true)
	legacy.town_layout=2
	legacy.chars[hero.id].pos=Vector2.ZERO
	legacy.mobs.world_0.ready=987654
	legacy.mobs.world_0.hp=0
	g.restore(legacy)
	verify(g.chars[hero.id].pos==Vector2(0,20) and g.mobs.world_0.ready==987654 and g.mobs.world_0.hp==0,"legacy state")
	print("REGIONS ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
func _initialize():run.call_deferred()
