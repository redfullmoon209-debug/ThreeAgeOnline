extends "res://scripts/combat/hunts.gd"

func entity(id):
	return chars.get(id,mobs.get(id,{}))

func allies(p,t):
	if p.map==8 and t.map==8:return p.id==t.id or team_of(p)==team_of(t)
	return p.id==t.id or (p.party!="" and p.party==t.party) or (p.guild!="" and p.guild==t.guild)

func legal(p,t):
	if not t or not owner_can_hit(p,t) or t.map!=p.map or t.hp<=0 or t.id==p.id: return false
	if p.map==8:
		return war_phase()!=0 and "rank" not in t and t.id in active and eligible(p) and eligible(t) and not safe(p) and not safe(t) and team_of(p)!=team_of(t) and t.get("shield_until",0)<=now and p.get("shield_until",0)<=now
	if p.get("bot",false)!=t.get("bot",false) and "rank" not in t:return false
	if p.map==7 and not land.clear(p.map,p.pos,t.pos):return false
	if "rank" in t: return t.rank<0 or (not safe(p) and not safe(t))
	if safe(t) or safe(p) or not t.id in active or not p.side or t.side==p.side or not t.side: return false
	return p.map==7 or (p.pos.x<-28 and t.pos.x<-28) or (p.get("duel","")==t.id and t.get("duel","")==p.id)

func factor(a,b):
	if not a or not b: return 1.0
	if d.elements.beats[a]==b: return 1+d.balance.element
	if d.elements.beats[b]==a: return 1-d.balance.element
	return 1.0

func calculate(p,t,s,roll=true):
	var player=not "rank" in t
	var pvp=player or t.get("rank",0)==-3
	var v=stats(p,pvp)
	var defense=t.get("defense",0)
	var el=t.get("element",0)
	var mult=v.mod
	var hit=v.hit
	if player:
		var u=stats(t,true)
		defense=randi_range(u.dlo,u.dhi) if roll else (u.dlo+u.dhi)*.5
		el=u.resist
		mult*=u.reduce
		hit-=u.evade
	if pvp: mult*=d.balance.pvp
	if buff(t,"mark"): mult*=1.22
	if buff(t,"guard"): mult*=.65
	if s.effect=="pierce": defense*=.4
	var raw=randi_range(v.lo,v.hi) if roll else (v.lo+v.hi)*.5
	var elemental=factor(s.element if s.element else v.element,el)
	var skill=s.mult*(1+.032*max(0,p.learn.get(s.id,1)-1))/s.hits
	var penetration=180.0*p.level*p.level
	var mitigation=penetration/(penetration+defense)
	var crit=roll and randf()<v.crit
	var amount=roundi(raw*elemental*skill*mult*mitigation*(d.stat_scaling.crit_damage if crit else 1))
	if roll and (buff(t,"evade") or randf()>clampf(hit,.35,1.0)):
		amount=0
		t.buff.erase("evade")
	return {"amount":amount,"crit":crit,"raw":raw,"element":elemental,"skill":skill,"mod":mult,"def":defense,"guard":mitigation}

func normal(p):
	return {"id":"","effect":"basic","mult":1.0,"hits":1,"element":0,"reach":stats(p).reach,"radius":0,"targets":1,"impact":.21,"utility":false,"mp":0,"fp":0,"cooldown":0,"duration":0}

func cast(p,key):
	if p.hp<=0 or p.mount or buff(p,"stun") or p.cd.get("action",0)>now or p.cd.get(key,0)>now: return "ยังไม่พร้อม"
	if key and (not key in d.skills or not p.learn.get(key,0)): return BAD
	var s=d.skills[key] if key else normal(p)
	var v=stats(p)
	if key:
		if not learnable(p,s): return BAD
		if not v.types.any(func(t):return t in s.weapons): return "เปลี่ยนอาวุธเป็น "+"/".join(s.weapons)
	if p.mp<s.mp or p.fp<s.fp: return "พลังไม่พอ"
	var t=entity(p.target)
	if s.utility and s.effect!="taunt":
		if not t or not "account" in t or not allies(p,t) or not t.id in active: t=p
		if (s.effect=="revive")!=(t.hp<=0): return "เลือกเพื่อนที่ล้ม"
	elif s.effect=="taunt": t=p
	elif not legal(p,t): return "เลือกเป้าหมายก่อน"
	if t.map!=p.map or p.pos.distance_to(t.pos)>s.reach: return "ไกลเกินไป"
	if s.effect in ["thrust","ambush","blink","stun"] and buff(p,"root"): return "ถูกตรึง"
	if s.effect=="blink": p.pos=land.move(p.map,p.pos,p.pos+(p.move if p.move.length()>0 else Vector2.UP)*10)
	elif s.effect in ["thrust","stun","ambush"]: p.pos=land.move(p.map,p.pos,t.pos+(p.pos-t.pos).normalized()*(1.6 if s.effect!="ambush" else -1.6))
	p.mp-=s.mp
	p.fp-=s.fp
	if key: p.master[key]=p.master.get(key,0)+1
	var speed=v.cast if s.mp else v.speed
	p.cd[key]=now+s.cooldown
	p.cd.action=now+max((.66 if key else 1.0)/speed,s.impact/speed+.11*s.hits)
	p.pending.append({"at":now+s.impact/speed,"key":key,"target":t.id,"hits":s.hits})
	p.anim=s.effect
	p.anim_start=now
	p.anim_target=t.id
	p.anim_hit=p.pending.back().at
	p.anim_hits=s.hits
	p.anim_end=p.anim_hit+.1*(s.hits-1)+.22
	if not s.utility: p.battle=now+5
	return OK

func danger(t,amount,player=false):
	if t.god or t.hp<=0: return
	if buff(t,"absorb"):
		var use_mp=mini(t.mp,ceili(amount/float(100+t.level*t.level)))
		t.mp-=use_mp
		amount-=mini(roundi(amount*.65),use_mp*(100+t.level*t.level))
	t.hp=max(0,t.hp-amount)
	t.mount=""
	t.battle=now+5
	t.hit_at=now
	if t.hp==0:
		t.loss=0 if player else mini(t.xp,roundi(d.exp_curve[t.level]*d.balance.death))
		t.xp-=t.loss
		t.attack=false
		t.move=Vector2.ZERO
		t.queue.clear()
		t.pending.clear()
		t.buff.clear()
		t.note="ล้มลง • เสียประสบการณ์ %d"%t.loss

func control(t,effect,duration):
	if effect=="stun":
		if buff(t,"immunity"): return
		t.buff.immunity=now+6
		duration=1.25
	t.buff[effect]=now+duration

func support(p,t,s):
	var fx=s.effect
	var boost=1+.03*p.learn[s.id]
	if buff(p,"spirit"): boost*=1.35
	match fx:
		"heal","groupheal":
			var amount=roundi((145*p.level*p.level+stats(p)["int"]*p.level)*boost)
			t.hp=min(stats(t).hp,t.hp+amount)
		"revive":
			if t.hp==0:
				t.hp=roundi(stats(t).hp*.45)
				earn(t,int(t.loss*.5))
				t.loss=0
		"cleanse":
			for k in ["poison","stun","weaken","mark","root","ice","frost"]: t.buff.erase(k)
		"focus":
			t.mp=stats(t).mp
			t.buff.focus=now+s.duration*boost
		_: t.buff[fx]=now+s.duration*boost

func strike(p,t,s):
	if not owner_can_hit(p,t) or t.hp<=0:return
	var info=calculate(p,t,s)
	var amount=info.amount
	if not p.log or now-p.log.last>10 or p.log.target!=t.id:
		p.log={"target":t.id,"start":now,"peak":0,"hits":0,"total":0,"crits":0,"by":{}}
	p.log.last=now
	p.log.info=info
	p.log.hits+=1
	p.log.total+=amount
	p.log.peak=max(p.log.peak,amount)
	p.log.crits+=int(info.crit)
	p.log.by[s.effect]=p.log.by.get(s.effect,0)+amount
	p.log.dps=roundi(p.log.total/max(1.0,now-p.log.start))
	events.append([p.id,t.id,amount,s.effect,info.crit])
	if amount<=0: return
	t.hit_at=now
	if s.effect in ["poison","ice","frost","stun","weaken","root","mark"]:
		control(t,s.effect,s.duration)
		if s.effect=="poison": t.venom=p.id;t.tick=now+.95
	if "rank" in t:
		t.hp=max(0,t.hp-amount)
		t.threat[p.id]=t.threat.get(p.id,0)+amount
		if t.hp<=0:
			p.log.ttk=now-p.log.start
			if t.rank<0: t.hp=t.maxhp;t.threat.clear()
			else: defeated(p,t)
	else:
		danger(t,amount,true)
		if t.hp<=0 and p.map==8:call("war_kill",p,t)
		if buff(t,"reflect"):
			danger(p,roundi(amount*.14),true)
			if p.hp<=0 and p.map==8:call("war_kill",t,p)

func resolve(p,job):
	var s=d.skills[job.key] if job.key else normal(p)
	var t=entity(job.target)
	if not t or p.hp<=0 or buff(p,"stun") or t.map!=p.map or t.pos.distance_to(p.pos)>s.reach+1: return
	# The authoritative tick may land after the scheduled sub-frame instant.
	if p.get("anim","")==s.effect:
		p.anim_hit=now-.1*(s.hits-job.hits)
		p.anim_end=now+.1*(job.hits-1)+.22
	if s.utility and s.effect!="taunt":
		if not allies(p,t) or not t.id in active: return
		if t.hp>0 or s.effect=="revive": support(p,t,s)
		if s.radius:
			for id in active:
				var ally=chars[id]
				if ally!=t and ally.hp>0 and ally.map==p.map and allies(p,ally) and t.pos.distance_to(ally.pos)<=s.radius: support(p,ally,s)
		events.append([p.id,t.id,0,s.effect,false])
		return
	if t!=p and not legal(p,t): return
	if s.effect=="taunt": events.append([p.id,p.id,0,s.effect,false])
	var targets=[] if t==p else [t]
	if s.radius:
		for u in (chars.values() if p.map==8 else mobs.values()):
			if p.map==8 and s.effect=="taunt":continue
			if u.map!=p.map or u==t or u.hp<=0 or u.pos.distance_to(t.pos)>s.radius: continue
			if legal(p,u) and targets.size()<s.targets:
				if s.effect=="fan" and (u.pos-p.pos).normalized().dot((t.pos-p.pos).normalized())<.45: continue
				targets.append(u)
	for u in targets:
		if s.effect=="taunt": u.threat[p.id]=u.threat.get(p.id,0)+stats(p).hi*5
		else: strike(p,u,s)

func roll_drop(key,m):
	var awards=[]
	for row in d.drop_tables[key]:
		if row.condition=="boss" and not key in d.bosses: continue
		if randf()*100<row.chance*row.factor*d.maps[m].drop:
			awards.append([row.items.pick_random(),randi_range(row.low,row.high)])
	return awards

func party_near(p,t):
	var arr=[p]
	if p.party in groups:
		for id in groups[p.party].members:
			if id!=p.id and id in active and chars[id].map==t.map and chars[id].hp>0 and chars[id].pos.distance_to(t.pos)<=d.balance.party_radius: arr.append(chars[id])
	return arr

# Only realm-awarded timed effects can activate these. Never multiply a
# quest reward, restored death loss, or one timed multiplier by another.
const EXP_BOOSTS={"exp2":2,"exp3":3,"event_exp2":2}
func training_boost(p):
	var scale=1
	for k in EXP_BOOSTS:
		if buff(p,k):scale=maxi(scale,EXP_BOOSTS[k])
	return scale

func defeated(p,t):
	if t.has("owner"):
		finish_giant(p,t)
		return
	var a=d.monsters.get(t.base,d.bosses.get(t.base))
	t.ready=now+a.respawn
	t.warn=0
	if t.rank==4: t.ready=(floor((now+25200)/86400)+1)*86400+46800
	var members=party_near(p,t)
	if t.rank==4:
		members=[]
		for id in t.threat:
			if id in active and chars[id].map==6 and chars[id].pos.distance_to(t.pos)<45: members.append(chars[id])
	var party=groups.get(p.party,{})
	if party: party.xp+=1;party.level=1+int(party.xp/25.0)
	for u in members:
		var share=(1+.2*(members.size()-1)+.01*min(10,party.get("level",0)))/members.size()
		if t.rank==4: share=float(t.threat[u.id])/max(1,t.threat.values().reduce(func(x,y):return x+y,0))
		# Do not let a carried kill cross the old reward jumps at 15 and 60.
		var base=a.exp
		if t.level>u.level:
			var reference=roundi(100*pow(u.level,1.35) if u.level<15 else 250*pow(u.level,1.65) if u.level<60 else 800*pow(u.level,1.95))
			base=mini(base,roundi(reference*[.65,1,2,10,15,12][t.rank]*1.2/(4+.32*u.level)))
		# Equalise early solo training across the four starting kits (see tests/journey.gd).
		var training=d.balance.training_xp[u.job] if members.size()==1 and 15<=u.level and u.level<30 and u.job<=4 else 1.0
		var xp=roundi(base*d.maps[t.map].exp*training*training_boost(u)*share*clampf(1-(u.level-t.level-4)*.13,.05,1))
		var before=u.level
		if u.level>=d.balance.ActivePatchCap:xp=0
		elif required_trial(u):xp=0
		if before>=100 and t.base in d.bosses and not required_trial(u):
			if not "conquests" in u:u.conquests={}
			u.conquests[t.base]=true
		var gold=roundi(randi_range(a.gold[0],a.gold[1])*share)
		earn(u,xp)
		u.gold+=gold
		u.kills+=1
		activity(u,t.base in d.bosses)
		if u.level==before:
			u.note="ได้รับประสบการณ์ %d • %d เหรียญ"%[xp,gold] if xp or not required_trial(u) else "กด Q ทำเควสต์หลักเพื่อเลื่อนระดับ"
		for k in u.quests:
			var q=d.quests[k]
			if q.target==t.base or q.kind=="daily": u.quests[k]=mini(q.count,u.quests[k]+1)
	hunt_progress(p,t)
	for drop in roll_drop(t.base,t.map):
		if p.get("bot",false):
			if "slot" not in d.items[drop[0]]:give(p,drop[0],drop[1])
			continue
		var owners=[p.id]
		if t.rank==4:
			var ticket=randf()*t.threat.values().reduce(func(x,y):return x+y,0)
			for u in members:
				ticket-=t.threat[u.id]
				if ticket<=0: owners=[u.id];break
		elif party:
			match party.mode:
				0: owners=members.map(func(x):return x.id)
				1: owners=[members[party.turn%members.size()].id];party.turn+=1
				2: owners=[members.pick_random().id]
		var uid="l"+new_id()
		loot[uid]={"id":uid,"item":drop[0],"n":drop[1],"owners":owners,"map":t.map,"pos":t.pos,"end":now+120}
	t.threat.clear()

func pickup(p):
	var radius=d.pets[p.pet].reach if p.pet else 5
	var msg="ไม่มีของในระยะ"
	for k in loot.keys():
		var x=loot[k]
		if p.id in x.owners and x.map==p.map and x.end>now and x.pos.distance_to(p.pos)<=radius:
			if not give(p,x.item,x.n): return "กระเป๋าเต็ม"
			loot.erase(k)
			msg="เก็บ "+d.items[x.item].name+" ×%d"%x.n
	return msg
