extends "res://scripts/character/rules.gd"

func find_item(arr,id):
	for it in arr:
		if it.id==id and not it.lock: return it
	return {}

func give(p,id,n=1):
	if not d.items.has(id) or n<1 or n>999: return false
	var equip="slot" in d.items[id] or id=="hunt"
	var current=find_item(p.bag,id)
	if not equip and current:
		current.n+=n
		return true
	if p.bag.size()+(n if equip else 1)>capacity(p): return false
	if equip:
		for i in n: p.bag.append(stack(id))
	else: p.bag.append(stack(id,n))
	return true

func take(p,it,n=1):
	if not it or it.lock or it.n<n or n<1: return false
	it.n-=n
	if it.n==0: p.bag.erase(it)
	return true

func available(p,k):
	return find_item(p.bag,k).get("n",0)

const OTHER_SLOT={7:8,9:14}

func target_slot(p,a,requested=-1):
	var second=OTHER_SLOT.get(a.slot,-1)
	if second>=0:
		if requested in [a.slot,second]:return requested
		if str(a.slot) in p.gear and str(second) not in p.gear:return second
	return a.slot

func needs_free_hand(p,slot):
	return slot==1 and "0" in p.gear and d.items[p.gear["0"].id].two

func equip_problem(p,a,slot):
	if p.level<a.level:return "ต้องการเวล %d"%a.level
	if not has_job(p,a.job):return "ต้องใช้อาชีพ "+d.classes[a.job].name
	if needs_free_hand(p,slot):return "ต้องถอดอาวุธสองมือก่อน"
	if a.two and "1" in p.gear and "0" in p.gear and p.bag.size()>=capacity(p):return "กระเป๋าเต็ม"
	return ""

func swap_gear(p,it,slot):
	p.bag.erase(it)
	if d.items[it.id].two and "1" in p.gear:
		p.bag.append(p.gear["1"])
		p.gear.erase("1")
	if str(slot) in p.gear:p.bag.append(p.gear[str(slot)])
	p.gear[str(slot)]=it

func equip(p,it,slot=-1):
	var a=d.items[it.id]
	slot=target_slot(p,a,slot)
	var problem=equip_problem(p,a,slot)
	if problem:return problem
	swap_gear(p,it,slot)
	return OK

# Share the real swap and stat calculations without changing gear, bag or saves.
func preview_gear(p,it,slot):
	var copy=p.duplicate()
	copy.gear=p.gear.duplicate()
	copy.bag=p.bag.duplicate()
	if needs_free_hand(p,slot):copy.gear.erase("0")
	swap_gear(copy,it,slot)
	return copy

func reset_skills(p):
	var old=p.sp
	for value in p.learn.values(): old+=value
	p.learn={}
	p.hot=["","","","","","","","",""]
	p.combo=["","","","",""]
	skill_award(p,old-p.sp)

func promote(p,j):
	if not nearby(p,0) or j<1 or j>=d.classes.size(): return BAD
	var c=d.classes[j]
	if p.job!=c.parent or p.level<c.level or (j>4 and not p.side): return BAD
	var trial="class" if j<5 else "advance"
	if not trial_ready(p,trial):return "กด Q เพื่อทำเควสต์อาชีพก่อน"
	if p.bag.size()+p.gear.size()+1>capacity(p): return "เว้นช่องว่างในกระเป๋า"
	p.job=j
	for k in p.gear.keys():
		if not has_job(p,d.items[p.gear[k].id].job):
			p.bag.append(p.gear[k])
			p.gear.erase(k)
	for key in p.learn.keys():
		if not has_job(p,d.skills[key].job): p.sp+=p.learn[key];p.learn.erase(key)
	skill_award(p,d.balance.skill_bonus[int(j>4)])
	give(p,"w%d_0_%d_n"%[j,c.level])
	equip(p,p.bag.back())
	p.hot.fill("")
	p.combo.fill("")
	for s in d.skills.values():
		if s.job==j and s.level==c.level and p.sp>0:
			p.sp-=1
			p.learn[s.id]=1
			p.hot[p.hot.find("")]=s.id
			p.combo[p.combo.find("")]=s.id
	finish_trial(p,trial)
	refill(p)
	return "เปลี่ยนเป็น"+c.name+"แล้ว"

func use(p,it,slot):
	var a=d.items[it.id]
	if a.level>p.level: return "เวลยังไม่ถึง"
	if "slot" in a: return equip(p,it,slot)
	if it.lock: return BAD
	if it.id=="hunt":return call("roll_hunt",p,it)
	if it.id in ["auto_atk","auto_loot"]:
		p.ticket[it.id]=max(now,p.ticket.get(it.id,0))+d.services.pass_seconds
		take(p,it)
		return OK
	if it.id=="bag_plus":
		if capacity(p)>=d.services.bag_limit:return "กระเป๋าขยายเต็มแล้ว"
		p.extra_slots=mini(d.services.bag_limit-capacity(p),d.services.bag_step)+p.get("extra_slots",0)
		take(p,it)
		return OK
	if it.id in d.pets:
		p.pet="" if p.pet==it.id else it.id
		return OK
	if it.id in d.mounts:
		if p.battle>now or p.pending: return "กำลังต่อสู้"
		p.mount="" if p.mount==it.id else it.id
		return OK
	if "restore" in a:
		if p.cd.get("potion",0)>now: return "กำลังรอยา"
		p.cd.potion=now+2
		var cap=stats(p)[a.restore]
		p[a.restore]=mini(cap,p[a.restore]+roundi(cap*a.amount))
	elif "growth" in a: p.growth+=d.growth.points[a.growth]
	elif it.id in d.tickets:
		var t=d.tickets[it.id]
		p.ticket[str(t.map)]=max(now,p.ticket.get(str(t.map),0))+t.days*86400
	elif it.id=="return" and p.battle<=now: warp(p,min(p.map,3))
	elif it.id=="reset": p.stats=[0,0,0,0,0]
	elif it.id=="reskill": reset_skills(p)
	else: return "ใช้ที่ผู้ให้บริการ"
	take(p,it)
	return OK

func stone_id(level,step=0):
	return "stone%d_%d"%[clampi(ceili(level/20.0),1,5),step]

func material_for(p,a):
	var current=stone_id(a.level)
	if a.level<=20 and not available(p,current):
		var legacy="moon" if a.slot>=6 else "sun"
		if available(p,legacy):return legacy
	return current

func combine(p,it,count):
	var a=d.items[it.id]
	if not nearby(p,8) or not a.get("step",0) or count<1 or count>999 or it.n<count*5:return BAD
	var result=stone_id(a.tier*20,a.step-1)
	if it.n>count*5 and p.bag.size()>=capacity(p) and not available(p,result):return "กระเป๋าเต็ม"
	take(p,it,count*5)
	give(p,result,count)
	return OK

func enhance_rate(it,flags):
	return mini(100,d.enhancement.chance[it.plus]+(d.services.luck_points if flags&2 else 0))

func smith(p,it,action,arg):
	if not nearby(p,8) or it.lock: return BAD
	var a=d.items[it.id]
	if not "slot" in a or a.slot>=10: return BAD
	var fee=d.balance.fee*a.level*(1+it.plus)
	var material=""
	if action=="craft":
		var next=d.items.get(d.recipes.get(it.id,""),{})
		if not next: return "ไม่มีสูตรขั้นถัดไป"
		var prev_id=next.get("craft_prev","")
		var prev=find_item(p.bag,prev_id) if prev_id else {}
		if prev_id and not prev: return "ต้องมีตำนานเวลขั้นก่อนหน้า"
		var cost=maxi(1,a.price*next.rarity)
		if p.gold<cost: return "เงินไม่พอ"
		p.gold-=cost
		take(p,it)
		if prev: take(p,prev)
		give(p,next.id)
		return OK
	match action:
		"enhance":
			if it.plus>=10 or arg<0 or arg>3:return BAD
			if (arg&1 and not available(p,"safe")) or (arg&2 and not available(p,"luck")):return BAD
			material=material_for(p,a)
		"element":
			if arg<0 or arg>5 or not a.slot in [0,1,3]: return BAD
			if arg: material="e"+str(arg)
		"mode":
			if not arg in [1,2]: return BAD
			material=material_for(p,a)
		"hole":
			if a.slot!=3 or it.holes>=4: return BAD
			material="hole"
		"card":
			if it.cards.size()>=it.holes or arg<0 or arg>3: return BAD
			material="card"+str(arg)
		"extract":
			if not it.cards or not give(p,it.cards.back()): return BAD
			it.cards.pop_back()
			return OK
		_: return BAD
	if p.gold<fee or (material and not available(p,material)): return "เงินหรือวัตถุดิบไม่พอ "+(d.items[material].name if material else "")
	p.gold-=fee
	if material: take(p,find_item(p.bag,material))
	match action:
		"enhance":
			if arg&1: take(p,find_item(p.bag,"safe"))
			if arg&2: take(p,find_item(p.bag,"luck"))
			if randf()*100<enhance_rate(it,arg): it.plus+=1
			elif it.plus>=3 and not (arg&1):
				p.bag.erase(it)
				return "ตีบวกพลาด อุปกรณ์แตก"
			else: return "ตีบวกพลาด ระดับคงเดิม"
		"mode": it.mode=arg;it.roll=d.services.option_roll.pick_random()
		"element": it.element=arg
		"hole": it.holes+=1
		"card": it.cards.append(material)
	return OK

func bag_before(first,second):
	var a=d.items[first.id]
	var b=d.items[second.id]
	var categories=["ยา","อาหาร","อาวุธ","เกราะ","ประดับ","แฟชั่น","สัตว์เลี้ยง","สัตว์ขี่","ตั๋ว","ธาตุ","การ์ด","ของทั่วไป"]
	if a.kind!=b.kind:return categories.find(a.kind)<categories.find(b.kind)
	if a.get("rarity",1)!=b.get("rarity",1):return a.get("rarity",1)>b.get("rarity",1)
	if a.level!=b.level:return a.level>b.level
	if first.id!=second.id:return first.id<second.id
	return first.uid<second.uid

func inventory(p,op,a,b,c):
	if op=="sort_bag":
		var free=p.bag.filter(func(item):return not item.lock)
		free.sort_custom(bag_before)
		var index=0
		for i in p.bag.size():
			if not p.bag[i].lock:
				p.bag[i]=free[index]
				index+=1
		return OK
	if op=="buy":
		if not a in d.items or b<1 or b>999 or a in ["sun","moon"] or "tier" in d.items[a]: return BAD
		var t=d.items[a]
		var fee=t.price*b
		if t.shop<0 or not nearby(p,t.shop) or not a in d.shops[npc_key(p.map,t.shop)].stock: return BAD
		if p.gold<fee or not give(p,a,b): return "เงินหรือช่องไม่พอ"
		p.gold-=fee
		return OK
	if op=="off":
		if not a in p.gear or p.bag.size()>=capacity(p): return BAD
		p.bag.append(p.gear[a])
		p.gear.erase(a)
		return OK
	var src=p.bank if op=="withdraw" else p.bag
	var it={}
	for x in src:
		if x.uid==a: it=x;break
	if not it: return BAD
	if op=="lock": it.lock=not it.lock;return OK
	if op=="use": return use(p,it,b)
	if it.lock or it.id in [p.mount,p.pet]: return BAD
	match op:
		"combine":return combine(p,it,b)
		"sell","discard":
			if op=="sell" and not in_town(p) and not nearby(p,10): return "ขายในเมือง"
			if not take(p,it,b): return BAD
			if op=="sell": p.gold+=d.items[it.id].sell*b
		"deposit","withdraw":
			var dest=p.bank if op=="deposit" else p.bag
			if not nearby(p,9) or dest.size()>=(d.balance.bank if op=="deposit" else capacity(p)): return BAD
			src.erase(it)
			dest.append(it)
		"split":
			if b>=it.n or b<1 or src.size()>=capacity(p): return BAD
			it.n-=b
			src.append(stack(it.id,b))
		"move","bag_move":
			if b<0 or b>=src.size() or src[b]==it or src[b].lock: return BAD
			if src[b].id==it.id and it.id!="hunt" and not "slot" in d.items[it.id]:
				src[b].n+=it.n
				src.erase(it)
			else:
				src[src.find(it)]=src[b]
				src[b]=it
		_: return smith(p,it,op,b)
	return OK
