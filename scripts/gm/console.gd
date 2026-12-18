extends "res://scripts/social/community.gd"

func outfit(p,rare,plus,mode):
	p.gear.clear()
	for key in d.items:
		var a=d.items[key]
		if not "slot" in a or a.slot>=10 or a.level>p.level or a.job not in [-1,p.job]: continue
		if a.rare and not rare: continue
		var slot=str(a.slot)
		if p.gear.has(slot):
			var old=d.items[p.gear[slot].id]
			if (old.rare and not a.rare) or (old.rare==a.rare and old.level>=a.level): continue
		var it=stack(key)
		it.plus=clampi(plus,0,10)
		it.mode=mode
		p.gear[slot]=it
		if slot=="7": p.gear["8"]=it.duplicate(true);p.gear["8"].uid=new_id()
	refill(p)

func admin(p,op,n,arg):
	if not p.id in gm: return BAD
	match op:
		"level": p.level=clampi(n,1,100);p.xp=0;p.stats.fill(0)
		"job": p.job=clampi(n,0,12);p.level=max(p.level,d.classes[p.job].level);p.learn.clear();p.gear.clear()
		"xp": earn(p,max(n,0))
		"gold": p.gold+=max(n,0)
		"stats": p.extra+=max(n,0)
		"clearstats": p.stats.fill(0);p.extra=0
		"sp": skill_award(p,n)
		"skills":
			for s in d.skills.values():
				if learnable(p,s) and (not arg or s.id==arg): p.learn[s.id]=clampi(n,0,20)
		"reskill": reset_skills(p)
		"side": p.side=clampi(n,0,2)
		"sex": p.look[0]=n%2
		"age": p.growth=d.growth.threshold[clampi(n,0,2)]
		"food": p.growth+=max(n,0)
		"god": p.god=not p.god
		"heal": pass
		"reset":
			var account=p.account
			var nickname=p.name
			var look=p.look
			if p.party or p.guild: return BAD
			chars.erase(p.id)
			var tmp=create(account,nickname,look)
			chars[p.id]=chars[tmp]
			chars.erase(tmp)
			chars[p.id].id=p.id
			return OK
		"item":
			if not give(p,arg,n): return BAD
		"materials":
			for key in "sun moon safe hole e1 e2 e3 e4 e5 card0 card1 card2 card3".split(" "): give(p,key,clampi(n,1,999))
		"clear": p.bag.clear();p.pet="";p.mount=""
		"gear": outfit(p,arg!="shop",n,1 if arg=="pve" else 2 if arg=="pvp" else 0)
		"element","plus","holes","card":
			for it in p.gear.values():
				var slot=d.items[it.id].slot
				if op=="element" and slot in [0,1,3]: it.element=clampi(n,0,5)
				if op=="plus": it.plus=clampi(n,0,10)
				if op=="holes" and slot==3: it.holes=clampi(n,0,4);it.cards.resize(min(it.holes,it.cards.size()))
				if op=="card" and slot==3 and it.cards.size()<it.holes: it.cards.append("card"+str(clampi(n,0,3)))
		"map": warp(p,clampi(n,0,7))
		"pos":
			var spot=Vector2(n,arg.to_int())
			if not land.open(p.map,spot):return BAD
			p.pos=spot
		"spawn":
			var a=d.monsters.get(arg,d.bosses.get(arg,{}))
			if not a: return BAD
			spawn("gm"+new_id(),a,p.map,p.pos+Vector2(0,-4))
			if safe(p):
				p.pos=Vector2.UP*(d.maps[p.map].safe+7) if p.map<6 else Vector2.DOWN*10
				mobs["gm"+str(seq)].pos=p.pos+Vector2.UP*3
				mobs["gm"+str(seq)].home=mobs["gm"+str(seq)].pos
		"respawn":
			for t in mobs.values():
				if t.map==p.map and t.hp<=0: t.ready=now+max(n,0)
		"dummyhp","dummydef","dummyelement":
			var t=mobs.get(p.target,{})
			if not t or t.rank>=0: return BAD
			if op=="dummyhp": t.maxhp=max(n,1);t.hp=t.maxhp
			if op=="dummydef": t.defense=max(0,n)
			if op=="dummyelement": t.element=clampi(n,0,5)
		"sim":
			if not arg in d.drop_tables or n not in [100,1000,10000]: return BAD
			var count=0
			for i in n: count+=roll_drop(arg,p.map).size()
			return "%d ครั้ง • ของ %d กอง"%[n,count]
		"rate":
			var hits=0
			for i in 10000:
				if randf()*100<d.enhancement.chance[clampi(n-1,0,9)]: hits+=1
			return "สำเร็จ %d จาก 10,000"%hits
		_: return BAD
	refill(p)
	return OK
