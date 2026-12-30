extends "res://scripts/core/game.gd"
# Loaded only by the isolated Studio adapter and its regression tests.
func command(p,op,a="",b=0,c=""):
	if op!="gm":return super.command(p,op,a,b,c)
	if not p.id in active or p.id in trades or p.id in stalls or not gm.get(p.id,false):return BAD
	var result=admin(p,a,b,c)
	chars[p.id].staff=true
	return result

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
	if not gm.get(p.id,false): return BAD
	match op:
		"skip_trial":
			var key=required_trial(p)
			if not key:return "ยังไม่มีเควสต์หลักที่ต้องข้าม"
			# Skip only the objective. Leave the actual class/faction choice to the GM.
			p.quests[key]=d.quests[key].count
			warp(p,0)
			var dest=d.spawn_points[npc_key(0,1 if key=="side" else 0)]
			p.pos=Vector2(dest.x,dest.z).move_toward(Vector2.ZERO,1.8)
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
		"age": p.erase("form");p.growth=d.growth.threshold[clampi(n,0,2)]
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
		"try","try_set":return test_use(p,arg,op=="try_set")
		"item":
			if not d.items.has(arg) or n<1 or n>999:return BAD
			return OK if give(p,arg,n) else "ช่องกระเป๋าไม่พอ"
		"materials":
			for key in "sun moon safe luck stone1_0 stone2_0 stone3_0 stone4_0 stone5_0 hole e1 e2 e3 e4 e5 card0 card1 card2 card3".split(" "): give(p,key,clampi(n,1,999))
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

func test_equipment(p,record,whole):
	# Displaced normal gear must be retained. Only disposable GM previews can be replaced.
	var pieces={}
	if whole:
		if record.kind not in ["เกราะ","แฟชั่น"]:return BAD
		for candidate in d.items.values():
			if candidate.kind==record.kind and candidate.job==record.job and candidate.level==record.level and candidate.set_id==record.set_id and candidate.get("rarity",1)==record.get("rarity",1):
				pieces[str(candidate.slot)]=candidate
		if pieces.size()!=4:return BAD
	else:
		var slot=str(record.slot)
		if record.slot==7 and p.gear.has("7") and not p.gear.has("8"):slot="8"
		pieces[slot]=record
	var remove=pieces.keys()
	if record.two:remove.append("1")
	if record.slot==1 and p.gear.has("0") and d.items[p.gear["0"].id].two:remove.append("0")
	var keep=[]
	for slot in remove:
		if slot in p.gear and not p.gear[slot].get("trial",false):keep.append(p.gear[slot])
	if keep.size()>capacity(p)-p.bag.size()+d.balance.bank-p.bank.size():return "กระเป๋าและคลังเต็ม กรุณาเว้นช่องเก็บของเดิม"
	for it in keep:
		if p.bag.size()<capacity(p):p.bag.append(it)
		else:p.bank.append(it)
	for slot in remove:p.gear.erase(slot)
	for slot in pieces:
		var equipped=stack(pieces[slot].id)
		equipped.trial=true
		p.gear[slot]=equipped
	refill(p)
	return OK

func test_use(p,key,whole):
	if not gm.get(p.id,false) or not d.items.has(key):return BAD
	var a=d.items[key]
	if "slot" in a:return test_equipment(p,a,whole)
	if whole:return BAD
	if key in d.pets or key in d.mounts:
		var field="pet" if key in d.pets else "mount"
		p[field]="" if p[field]==key else key
		return OK
	if "restore" in a:
		var cap=stats(p)[a.restore]
		p[a.restore]=mini(cap,p[a.restore]+roundi(cap*a.amount))
	elif "growth" in a:p.growth+=d.growth.points[a.growth]
	elif key in d.tickets:
		var t=d.tickets[key]
		p.ticket[str(t.map)]=max(now,p.ticket.get(str(t.map),0))+t.days*86400
	elif key=="return":warp(p,min(p.map,3))
	elif key=="reset":p.stats=[0,0,0,0,0]
	elif key=="reskill":reset_skills(p)
	else:return BAD
	return OK
