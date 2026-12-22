extends "res://scripts/combat/battle.gd"
var slow=0.0
var announcement=-1

# Index fixed home positions. Threat/leash radius is 25 metres, so include a
# margin when a moving pack is on the opposite side of its home cell.
const CELL_SIZE=48.0
var homes={}
var watch={}
var indexed_count=-1

func index_homes():
	homes.clear()
	watch.clear()
	indexed_count=mobs.size()
	for t in mobs.values():
		if not homes.has(t.map):homes[t.map]={}
		var bucket=Vector2i((t.home/CELL_SIZE).floor())
		var grid=homes[t.map]
		if not grid.has(bucket):grid[bucket]=[]
		grid[bucket].append(t.id)
		if t.hp<=0 or t.threat or t.buff:watch[t.id]=true

func around(m,point,radius):
	if indexed_count!=mobs.size():index_homes()
	var grid=homes.get(m,{})
	var span=Vector2.ONE*(radius+28.0)
	var lo=Vector2i(((point-span)/CELL_SIZE).floor())
	var hi=Vector2i(((point+span)/CELL_SIZE).floor())
	var result=[]
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for id in grid.get(Vector2i(x,z),[]):
				var t=mobs[id]
				if point.distance_squared_to(t.pos)<=radius*radius:result.append(t)
	return result

func nearby_tick(per_map):
	if indexed_count!=mobs.size():index_homes()
	var active_mobs={}
	for m in per_map:
		for u in per_map[m]:
			for t in around(m,u.pos,40.0):active_mobs[t.id]=t
	for id in watch:
		var t=mobs[id]
		if per_map.has(t.map) and (t.hp>0 or t.ready<=now):active_mobs[id]=t
	return active_mobs.values()

# Omit unchanged procedural packs only in persistent storage. Recreate them
# deterministically before restoring the index, preserving injured or dead units.
func save_state():
	var state=snapshot()
	var keep={}
	for t in mobs.values():
		if t.id.begins_with("field_") and t.hp==t.maxhp and not t.threat and not t.buff and t.pos==t.home:continue
		keep[t.id]=t
	state.mobs=keep
	state.compact_packs=true
	return state

func populate():
	indexed_count=-1
	for key in d.spawn_points:
		var loc=d.spawn_points[key]
		if key.begins_with("n"): continue
		var point=Vector2(loc.x,loc.z)
		var base=loc.get("base",key)
		if key.begins_with("d"):
			var rank=int(key.right(1))
			mobs[key]={"id":key,"map":loc.map,"rank":-1-rank,"name":["หุ่นอสูร","หุ่นบอส","หุ่นประลอง"][rank],"level":1,"pos":point,"home":point,"hp":50000000,"maxhp":50000000,"defense":[18,60000,960000][rank],"element":0,"buff":{},"threat":{},"warn":0,"ready":0}
			continue
		var a=d.monsters.get(base,d.bosses.get(base))
		if loc.has("slots"):
			for i in loc.slots.size():
				var coords=loc.slots[i]
				var anchor=Vector2(coords[0],coords[1])
				var uid=key+"_"+str(i)
				spawn(uid,a,loc.map,anchor)
				if loc.map<4 and a.rank<2:
					var added=0
					for j in 8:
						var spot=anchor+Vector2.RIGHT.rotated(TAU*j/8.0)*4.5
						if land.protected_at(loc.map,spot) or not land.open(loc.map,spot) or not land.clear(loc.map,anchor,spot): continue
						if loc.map==0 and (absf(anchor.x)>absf(anchor.y))!=(absf(spot.x)>absf(spot.y)): continue
						spawn(uid+"_extra"+str(added),a,loc.map,spot)
						added+=1
						if added>=2: break
			continue
		var copies=3*d.maps[loc.map].density if a.rank<2 else d.maps[loc.map].density
		for i in copies:
			var spot=point+Vector2(3*(i%3-1),4*floor(i/3.0)) if copies>1 else point
			spawn(key+"_"+str(i),a,loc.map,spot)
	add_capital_packs()

func add_capital_packs():
	for pack in land.capital_packs:
		for i in pack.slots.size():
			var uid=pack.id+"_"+str(i)
			if uid not in mobs:spawn(uid,pack.unit,0,pack.slots[i])

func spawn(id,a,m,spot):
	var today=floor((now+25200)/86400)*86400+46800
	var wait=a.rank==4 and now<today
	mobs[id]={"id":id,"base":a.id,"name":a.name,"map":m,"rank":a.rank,"level":a.level,"pos":spot,"home":spot,"hp":0 if wait else a.hp,"maxhp":a.hp,"defense":a.defense,"element":a.element,"buff":{},"threat":{},"warn":0,"ready":today if wait else 0,"next":0,"aim":spot,"patrol":spot}

func brain(t,dt,players):
	if t.has("owner"):
		players=players.filter(func(u):return owner_can_hit(u,t))
		if not players:return
	var a=d.monsters.get(t.base,d.bosses.get(t.base))
	if t.hp<=0:
		if t.ready<=now:
			spawn(t.id,a,t.map,t.home)
			if t.rank==4:
				mobs[t.id].hp=a.hp
				mobs[t.id].ready=0
		return
	var target={}
	var top=-1
	var near=false
	for p in players:
		var dist=t.pos.distance_to(p.pos)
		if dist<38: near=true
		if p.hp<=0 or safe(p) or p.pos.distance_to(t.home)>25 or dist>26:
			t.threat.erase(p.id)
			continue
		if dist<a.aggro and not p.id in t.threat: t.threat[p.id]=0
		if t.threat.get(p.id,-1)>top:
			target=p
			top=t.threat[p.id]
	if not near and not t.threat: return
	if buff(t,"stun"): t.warn=0;return
	if t.warn:
		if now>=t.warn:
			for p in players:
				if p.hp>0 and not safe(p) and p.pos.distance_to(t.aim)<5.5 and land.clear(t.map,t.pos,p.pos): hit_player(t,p,2.4)
			t.warn=0
			t.next=now+1
		return
	var dest=t.home
	var speed=a.speed
	if target:
		dest=target.pos
		if t.pos.distance_to(dest)<=a.reach+.25 and land.clear(t.map,t.pos,dest):
			if t.next<=now:
				if t.rank>=3 and now>=t.get("heavy",0):
					t.warn=now+1.65
					t.aim=dest
					t.heavy=now+8
				else:
					hit_player(t,target,1.45 if t.rank>=2 and randf()<.2 else 1.0)
					t.next=now+a.interval
			return
	else:
		t.threat.clear()
		if t.pos.distance_to(t.home)<4:
			if randf()<dt*.16: t.patrol=t.home+Vector2.RIGHT.rotated(randf()*TAU)*randf_range(.6,3.2)
			dest=t.patrol
			speed*=.35
		else: speed*=1.5
	if buff(t,"root"): return
	if buff(t,"ice") or buff(t,"frost") or buff(t,"weaken"): speed*=.48
	var next=land.move(t.map,t.pos,t.pos.move_toward(dest,speed*dt))
	if not inside_plaza(t.map,next): t.pos=next

func hit_player(t,p,f):
	var v=stats(p)
	var a=d.monsters.get(t.base,d.bosses.get(t.base))
	t.anim_target=p.id
	t.anim_hit=now
	t.anim_start=now-.12
	t.anim_end=now+.28
	if buff(p,"evade") or randf()<v.evade: p.buff.erase("evade");return
	var raw=a.atk*f*(d.services.hunt.damage[t.grade] if "grade" in t else 1.0)*randf_range(.93,1.07)*(.72 if buff(t,"weaken") else 1.0)
	var armor=randi_range(v.dlo,v.dhi)
	var dmg=roundi(raw*v.reduce*factor(t.element,v.resist)/(1+armor/(140.0*t.level*t.level))*(.65 if buff(p,"guard") else 1))
	danger(p,dmg)
	events.append([t.id,p.id,dmg,"hurt",false])
	if buff(p,"reflect") and t.hp>0:
		t.hp=max(0,t.hp-roundi(dmg*.18))
		if t.hp==0: defeated(p,t)

func poison(t):
	if t.hp<=0 or not buff(t,"poison") or t.get("tick",0)>now: return
	t.tick=now+1
	if not t.get("venom","") in active: return
	var p=chars[t.venom]
	if not legal(p,t): return
	var s=normal(p)
	s.effect="tick"
	s.mult=.22
	strike(p,t,s)

func movement_speed(p):
	var speed=d.mounts[p.mount].speed if p.mount else d.balance.walk if p.walk else d.balance.speed
	if buff(p,"agility"): speed*=1.25
	if buff(p,"ice") or buff(p,"frost") or buff(p,"weaken"): speed*=.48
	return speed

func tick(dt):
	now+=dt
	if league:call("league_tick")
	slow+=dt
	var per_map={}
	for id in active:
		var p=chars[id]
		if p.get("bot",false) and p.map!=8:continue
		if p.map in [4,5] and p.ticket.get(str(p.map),0)<=now and not id in gm: warp(p,0)
		if not p.map in per_map: per_map[p.map]=[]
		per_map[p.map].append(p)
		if p.hp<=0: continue
		if p.get("auto_attacking",false) and p.ticket.get("auto_atk",0)<=now:
			p.auto_attacking=false
			p.attack=false
		if p.move and not buff(p,"root") and not buff(p,"stun") and not id in stalls:
			var speed=movement_speed(p)
			p.pos=land.move(p.map,p.pos,p.pos+p.move.limit_length()*speed*dt)
		if p.pending and now>=p.pending[0].at:
			var job=p.pending.pop_front()
			resolve(p,job)
			if job.hits>1:
				job.hits-=1
				job.at=now+.1
				p.pending.push_front(job)
		if p.cd.get("action",0)<=now and p.hp>0:
			if p.queue:
				var result=cast(p,p.queue.pop_front())
				if result!=OK: p.note=result
			elif p.attack and cast(p,"")!=OK: p.attack=false
		if slow>=1:
			poison(p)
			if p.hp>0 and not id in trades and not id in stalls:
				var opts=p.get("auto",{})
				if p.pet or (opts.get("loot",1) and p.ticket.get("auto_loot",0)>now):pickup(p)
				if p.cd.get("potion",0)<=now:
					var caps=stats(p)
					for k in ["hp","mp"]:
						if opts.get(k,0)>0 and p[k]*100<=caps[k]*opts[k]:
							var potion=find_item(p.bag,k)
							if potion:
								use(p,potion,-1)
								break
			var v=stats(p)
			if p.hp>0:
				for k in ["hp","mp","fp"]:
					var regen=.16 if safe(p) else .04 if k!="hp" or p.battle<now else 0
					p[k]=mini(v[k],p[k]+ceili(v[k]*regen))
			if p.map==3 and p.guild and p.pos.distance_to(Vector2(-110,0))<5:
				if fort.leader!=p.guild: fort.leader=p.guild;fort.points=0
				fort.points+=1
				if fort.points>=60: fort.owner=p.guild
	for t in nearby_tick(per_map):
		if t.rank<0:continue
		if slow>=1: poison(t)
		if not mobs.has(t.id):continue
		var users=per_map[t.map]
		brain(t,dt,users)
		if not mobs.has(t.id):continue
		var current=mobs[t.id]
		if current.hp<=0 or current.threat or buff(current,"poison"):watch[t.id]=true
		else:watch.erase(t.id)
	if slow>=1:
		slow=0
		for k in loot.keys():
			if loot[k].end<=now: loot.erase(k)
		var day=int((now+25200)/86400)
		if announcement!=day and now>=day*86400+46800:
			announcement=day
			chat.append(["system","","มหาอสูรวิญญาณบรรพกาลปรากฏแล้ว",[]])
	if events.size()>80: events=events.slice(-60)
	if chat.size()>80: chat=chat.slice(-60)

func quest(p,key):
	if not key in d.quests: return BAD
	var q=d.quests[key]
	if p.map!=0 and not local_quest(q,p.map):return BAD
	if q.level>p.level or key in p.done or not nearby(p,11): return BAD
	var day=int((now+25200)/86400)
	if q.kind=="daily" and day==p.daily: return BAD
	if key in TRIALS and (required_trial(p)!=key or key in p.quests):return BAD
	if not key in p.quests:
		p.quests[key]=0
		return "รับภารกิจแล้ว"
	match q.kind:
		"collect":
			if available(p,q.target)<q.count: return "ของยังไม่ครบ"
			var left=q.count
			for it in p.bag.duplicate():
				if it.id==q.target and not it.lock:
					var n=mini(left,it.n)
					take(p,it,n)
					left-=n
					if not left: break
		"kill","daily","boss":
			if p.quests[key]<q.count: return "ยังทำไม่ครบ"
		"talk": pass
		"visit":
			if not q.target in p.visited: return BAD
		_: return "คุยกับอาจารย์หรือผู้พิทักษ์"
	if q.kind=="daily": p.daily=day
	else: p.done[key]=true
	p.quests.erase(key)
	p.gold+=q.gold
	earn(p,q.exp)
	return "รับรางวัล %d เหรียญ"%q.gold

func local_quest(q,m):
	if m not in [1,2,3]:return false
	if q.kind in ["kill","boss"]:return d.spawn_points[q.target].map==m
	return q.kind=="daily" or (q.kind=="collect" and q.level>=d.maps[m].low and q.level<=d.maps[m].high)
