extends "res://scripts/core/league.gd"

func command(p,op,a="",b=0,c=""):
	if not p.id in active: return BAD
	if p.id in trades: return exchange(p,op,a,b,c)
	if p.id in stalls and op not in ["close","chat"]: return "ปิดร้านก่อน"
	if op=="league":return league_action(p,a,b,c)
	if p.map==8 and op=="revive":return "ลานวอเกิดใหม่อัตโนมัติ"
	if p.map==8 and op in ["guild","leave","accept","invite","kick","leader","side","job","warp","use"]:return "ออกจากลานวอก่อน"
	if op=="gm":
		var result=admin(p,a,b,c)
		if gm.get(p.id,false):chars[p.id].staff=true
		return result
	if p.hp<=0:
		if op!="revive": return BAD
		warp(p,p.map if p.map<6 else 3)
		refill(p)
		return OK
	match op:
		"target":
			var t=entity(a)
			if not t or p.map!=t.map or t.pos.distance_to(p.pos)>40: return BAD
			p.target=a
			p.attack=false
		"auto_hit":
			if p.ticket.get("auto_atk",0)<=now:return "ต้องใช้ใบโจมตีออโต้"
			var mob=mobs.get(p.target,{})
			if not mob or mob.rank<0 or p.map==7 or safe(p):return BAD
			var result=cast(p,a)
			if result==OK and not a:
				p.auto_attacking=true
				p.attack=true
			return result
		"attack":
			p.auto_attacking=false
			if p.attack: p.attack=false;return OK
			var result=cast(p,"")
			p.attack=result==OK
			return result
		"skill":
			if p.cd.get("action",0)>now and a in p.learn and not p.queue and p.cd.get(a,0)<=now:
				p.queue.append(a)
				return OK
			return cast(p,a)
		"combo": p.queue=p.combo.filter(func(k):return k!="")
		"bind":
			var arr=p.combo if c=="combo" else p.hot
			if b<0 or b>=arr.size() or (a and not p.learn.get(a,0)): return BAD
			arr[b]=a
		"learn":
			if not a in d.skills or not learnable(p,d.skills[a]) or p.sp<b or b<1 or p.learn.get(a,0)+b>20: return BAD
			p.learn[a]=p.learn.get(a,0)+b
			p.sp-=b
			if not a in p.hot and "" in p.hot: p.hot[p.hot.find("")]=a
		"form":return change_form(p,b,a)
		"hunt_accept","hunt_cancel":return hunt_choice(p,op,a)
		"clear_target":p.target="";p.attack=false
		"auto":
			if not a in ["hp","mp","loot"] or b<0 or b>100:return BAD
			if not "auto" in p:p.auto={}
			p.auto[a]=b
		"allocate":
			var values=a.split(",")
			if values.size()!=5:return BAD
			var remain=points(p)
			for v in values:
				if not v.is_valid_int() or v.length()>7 or int(v)<0 or int(v)>remain:return BAD
				remain-=int(v)
			for i in 5:p.stats[i]+=int(values[i])
		"stat":
			if not a in ["0","1","2","3","4"] or b<1 or b>points(p): return BAD
			p.stats[int(a)]+=b
		"dash":
			if p.cd.get("dash",0)>now or buff(p,"root") or buff(p,"stun") or p.mount: return BAD
			p.cd.dash=now+7
			p.pos=land.move(p.map,p.pos,p.pos+(p.move.normalized() if p.move else Vector2.UP)*5)
			p.anim="dash"
			p.anim_target=""
			p.anim_start=now
			p.anim_hit=now+.09
			p.anim_hits=1
			p.anim_end=now+.27
		"walk": p.walk=not p.walk
		"job": return promote(p,b)
		"side":
			if p.level<d.quests.side.level or p.side or not p.job or not b in [1,2] or not nearby(p,1): return BAD
			if not trial_ready(p,"side"):return "กด Q เพื่อทำเควสต์เลือกฝ่ายก่อน"
			p.side=b
			finish_trial(p,"side")
		"gate":
			if p.map>=4 or not nearby(p,14) or b<0 or b>=4 or buff(p,"root") or buff(p,"stun"):return BAD
			warp(p,p.map)
			p.pos=[Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP][b]*(d.maps[p.map].safe-3)
		"town_warp": return town_warp(p,b)
		"warp":
			if b<0 or b>=8 or not at_gate(p,b): return "ไปที่เสาวาร์ป"
			if p.level<d.maps[b].low or (b in [4,5] and p.ticket.get(str(b),0)<=now): return "ตรวจระดับและสิทธิ์ตั๋ว"
			warp(p,b)
		"quest": return quest(p,a)
		"pickup": return pickup(p)
		"combine","buy","off","sell","discard","use","lock","split","move","bag_move","sort_bag","deposit","withdraw","craft","enhance","element","mode","hole","card","extract":
			return inventory(p,op,a,b,c)
		_: return social(p,op,a,b,c)
	return OK
