extends "res://scripts/social/community.gd"
# The realm owns the clock, training encounters, score and payouts. The local
# sandbox uses a separate copy. No score or bot identity is accepted over the wire.
const TITLES=["เวล","พลังรบ","อาชีพฉัน","นักล่า","บอส","PvP","กิลด์","ฝ่าย","ซีซัน","เวล 100","ตีบวก"]
const FLAGS=["สุริยัน","จันทรา","ดารา"]
var wares={}
var next_think=0.0
var last_capture=-1
var cursor=0
var opponents={}
var training_sites={}
var board_reply={}

func start_league():
	if not league:
		league={"bots":[],"phase":0,"day":-1,"results":{},"seasons":{}}
		for i in 99:
			var title="AI %s %02d"%[FLAGS[i%3],i/3+1]
			while chars.values().any(func(u):return u.name.to_lower()==title.to_lower()):title="AI "+str(i)+" "+str(randi()%1000000)
			var uid=create("@bot"+str(i),title,[i%2,randi()%4,randi()%4,randi()%3,1,0])
			var u=chars[uid]
			u.merge({"bot":true,"camp":1+i%2,"career":randi_range(1,4),"train_at":now+randf()*3,"forges":0})
			u.pos=Vector2(0,165+i)
			league.bots.append(uid)
			var tag="AI • "+FLAGS[i%3]
			if i<3:
				while guilds.has(tag):tag+="x"
				guilds[tag]={"leader":uid,"members":[],"level":1,"xp":0,"rank":{},"bank":[],"bot":true}
			else:tag=chars[league.bots[i%3]].guild
			u.guild=tag
			guilds[tag].members.append(uid)
			guilds[tag].rank[uid]=4 if i<3 else 1
	for id in league.bots:active[id]=true
	if not wares:
		for a in d.items.values():
			if a.get("slot",-1) not in [0,2,3,4,5] or a.get("rarity",1)!=1 or a.rare:continue
			if not wares.has(a.job):wares[a.job]=[]
			wares[a.job].append(a)
	league_tick()

func bot_npc(u,role):
	var loc=d.spawn_points[npc_key(0,role)]
	u.map=0
	u.pos=Vector2(loc.x,loc.z)

func forge(u):
	bot_npc(u,8)
	var best={}
	for a in wares.get(u.job,[]):
		if a.level<=u.level and a.level>best.get(str(a.slot),{}).get("level",0):best[str(a.slot)]=a
	for slot in best:
		var a=best[slot]
		var old=u.gear.get(slot,{})
		if old and d.items[old.id].level>=a.level:continue
		if u.gold<a.price or not give(u,a.id):continue
		u.gold-=a.price
		equip(u,u.bag.back())
	# Use the same recipes, gold fees, materials and break rolls as players.
	var slot="0" if randf()<.6 else str(randi_range(2,5))
	if slot in u.gear:
		var it=u.gear[slot]
		var a=d.items[it.id]
		u.gear.erase(slot)
		u.bag.append(it)
		if a.get("rarity",1)<4 and smith(u,it,"craft",0)==OK:
			it=u.bag.back()
			u.forges+=1
		var tier=stone_id(a.level)
		for step in [3,2,1]:
			var part=find_item(u.bag,stone_id(a.level,step))
			if part and part.n>=5:combine(u,part,mini(999,int(part.n/5)))
		if available(u,tier) and it.plus<10:
			if smith(u,it,"enhance",int(available(u,"safe")>0))==OK:u.forges+=1
		if it in u.bag:equip(u,it)
	for it in u.bag.duplicate():
		if "slot" in d.items[it.id] and d.items[it.id].get("rarity",1)<5:
			u.gold+=d.items[it.id].sell
			u.bag.erase(it)
	var n=points(u)
	if n>0:
		u.stats[1]+=int(n/3)
		u.stats[3 if d.classes[u.job].magic else 0]+=n-int(n/3)
	refill(u)

func training(u):
	if u.train_at>now:return
	u.train_at=now+randf_range(1.05,1.45)
	var trial=required_trial(u)
	if trial:
		if trial not in u.quests:
			bot_npc(u,11)
			quest(u,trial)
			opponents.erase(u.id)
		if trial_ready(u,trial):
			bot_npc(u,1 if trial=="side" else 0)
			if trial=="side":
				u.side=u.camp
				finish_trial(u,trial)
			else:promote(u,u.career if trial=="class" else 5+2*(u.career-1)+randi()%2)
			u.last_kit=-1
			return
	if u.get("last_kit",0)!=u.level or u.get("shop_at",0)<=now:
		forge(u)
		u.last_kit=u.level
		u.shop_at=now+randf_range(70,120)
		opponents.erase(u.id)
	# Private encounters avoid consuming public spawns. Stagger their attacks
	# across ticks, sharing combat, loot, XP and trial counters with player PvE.
	if not opponents.has(u.id):
		var key=""
		if trial:key=d.quests[trial].target
		else:
			var level=-1
			for a in d.monsters.values():
				if a.map<4 and a.rank==0 and a.level<=u.level and a.level>level:
					level=a.level
					key=a.id
		var unit=d.monsters[key]
		var loc=d.spawn_points[key]
		var at=loc.get("slots",[[loc.x,loc.z]]).pick_random()
		u.map=unit.map
		var center=Vector2(at[0],at[1])
		if not training_sites.has(u.id) or training_sites[u.id].key!=key:
			training_sites[u.id]={"key":key,"center":center}
		center=training_sites[u.id].center
		var pos=center+Vector2.from_angle(randf()*TAU)*randf_range(1.6,3.1)
		u.pos=pos if land.open(u.map,pos) else center
		u.practice=key
		u.practice_at=center
		opponents[u.id]={"id":"spar_"+u.id,"base":key,"map":u.map,"pos":center,"rank":unit.rank,"level":unit.level,"hp":unit.hp,"maxhp":unit.hp,"defense":unit.defense,"element":unit.element,"buff":{},"threat":{},"next":now+unit.interval}
	var t=opponents[u.id]
	u.anim="basic"
	u.anim_start=now
	u.anim_end=now+.48
	u.anim_hit=now+.21
	u.anim_hits=1
	u.anim_target=t.id
	strike(u,t,normal(u))
	if t.hp<=0:
		opponents.erase(u.id)
		u.train_at+=randf_range(.6,2.1)
	elif t.next<=now:
		hit_player(t,u,1.)
		t.next=now+d.monsters[t.base].interval
		if u.hp<=0:
			opponents.erase(u.id)
			u.train_at+=8
			refill(u)

func deploy(u):
	u.erase("practice")
	warp(u,8)
	u.buff.clear()
	u.erase("respawn_at")
	u.shield_until=now+3
	var direction=team_of(u).hash()%360
	if war_phase()==1:direction=90 if team_of(u)=="เทพ" else 270
	elif u.get("bot",false):direction=(league.bots.find(u.id)%3)*120
	u.pos=Vector2.from_angle(deg_to_rad(direction+randf_range(-16,16)))*randf_range(57,80)
	refill(u)

func award(u,points_scored):
	var team=team_of(u)
	var scores=league.results[war_phase()]
	scores[team]=scores.get(team,0)+points_scored
	if u.get("season",-1)!=season_week():
		u.season=season_week()
		u.score=0
	u.score+=points_scored
	if u.get("war_day",-1)!=thai_day():
		u.war_day=thai_day()
		u.today=0
	u.today+=points_scored

func war_kill(u,v):
	v.respawn_at=now+6
	if not war_phase() or not eligible(u) or not eligible(v):return
	if not u.has("victims"):u.victims={}
	if u.victims.get(v.id,0)>now:return
	u.victims[v.id]=now+60
	u.pvp=u.get("pvp",0)+1
	award(u,5)

func war_ai(u):
	if u.hp<=0:return
	var nearest={}
	var distance=24.0
	for id in active:
		var other=chars[id]
		if other.map!=8 or other.hp<=0:continue
		var gap=other.pos.distance_to(u.pos)
		if gap<distance and legal(u,other):
			nearest=other
			distance=gap
	var dest=Vector2.from_angle(u.id.hash()%360)*float(u.id.hash()%11)
	if nearest:
		u.target=nearest.id
		dest=nearest.pos
		if distance<=stats(u).reach:
			if u.cd.get("action",0)<=now:
				for key in u.hot:
					if key and not d.skills[key].utility and cast(u,key)==OK:break
			u.move=Vector2.ZERO
			u.attack=true
			return
	u.attack=false
	u.move=u.pos.direction_to(dest) if dest.distance_to(u.pos)>1 else Vector2.ZERO

func league_tick():
	if now<next_think and now>next_think-1 and league.phase==war_phase():return
	next_think=now+.19
	season_roll()
	var phase=war_phase()
	if phase!=league.phase or (phase and league.day!=thai_day()):
		league.phase=phase
		league.holder=""
		if phase and league.day!=thai_day():
			league.day=thai_day()
			league.results={1:{},2:{}}
			for id in league.bots:
				var bot=chars[id]
				bot.victims={}
		opponents.clear()
		for u in chars.values():
			if u.map!=8 and not u.get("bot",false):continue
			if phase and eligible(u) and (phase!=2 or u.guild) and (u.get("bot",false) or u.id in active):deploy(u)
			else:
				warp(u,0)
				refill(u)
				u.erase("respawn_at")
		chat.append(["system","",["จบศึกสามธง • เปิดเมนูดูผล","เริ่มศึกเทพ–มาร","เริ่มศึกกิลด์ชิงธง"][phase],[]])
	if not phase:
		for i in 20:
			var u=chars[league.bots[cursor]]
			cursor=(cursor+1)%99
			training(u)
		return
	var circle={}
	for id in active:
		var u=chars[id]
		if u.map!=8:continue
		if u.hp<=0:
			if now>=u.get("respawn_at",0):deploy(u)
			continue
		if u.pos.length()<=12 and eligible(u) and u.get("shield_until",0)<=now:
			var team=team_of(u)
			if not circle.has(team):circle[team]=[]
			circle[team].append(u)
	if int(now/5)!=last_capture:
		last_capture=int(now/5)
		league.holder=""
		if circle.size()==1:
			league.holder=circle.keys()[0]
			award(circle.values()[0].pick_random(),1)
	for i in 33:
		war_ai(chars[league.bots[cursor]])
		cursor=(cursor+1)%99

func season_roll():
	var week=season_week()
	if not league.has("week"):league.week=week
	if week<=league.week:return
	var winners=[]
	for u in chars.values():
		if u.get("season",-1)==league.week and eligible(u) and u.get("score",0)>0:
			winners.append([u.score,u.id])
	winners.sort_custom(order_rows)
	for i in mini(100,winners.size()):
		var u=chars[winners[i][1]]
		u.place=i+1
		u.title_week=league.week+1
		if not u.get("bot",false):
			u.purse=u.get("purse",0)+(10000 if i<3 else 5000 if i<10 else 1000)
	league.week=week

func order_rows(a,b):
	return a[0]>b[0] if a[0]!=b[0] else a[1]<b[1]

func board(viewer,mode,human):
	var rows=[]
	var teams={}
	var mine=viewer.id
	for u in chars.values():
		if not eligible(u) or (human and u.get("bot",false)):continue
		if mode==2 and u.job!=viewer.job:continue
		if mode==9 and u.level<100:continue
		var pts=u.get("score",0) if u.get("season",-1)==season_week() else 0
		var val=0
		var detail=""
		match mode:
			0,2:
				val=u.level*10000000000+u.xp
				detail="เวล %d • EXP %d"%[u.level,u.xp]
			1:
				var v=stats(u,true)
				val=roundi((v.lo+v.hi+v.dlo+v.dhi)*.5+v.hp*.1)
			3:val=u.kills
			4:val=u.get("bosses",0)
			5:val=u.get("pvp",0)
			6,7:
				var tag=u.guild if mode==6 else ["","เทพ","มาร"][u.side if u.side else u.get("camp",0)]
				if tag:teams[tag]=teams.get(tag,0)+pts
				if u==viewer:mine=tag
				continue
			8,9:val=pts
			10:
				for it in u.gear.values():val+=it.plus
				detail="+%d รวม • ขั้น %d"%[val,d.items[u.gear["0"].id].get("rarity",1) if "0" in u.gear else 0]
		rows.append([val,u.id,u.name,d.classes[u.job].name,u.guild,detail if detail else str(val),u.get("bot",false)])
	for tag in teams:rows.append([teams[tag],tag,tag,"","",str(teams[tag]),false])
	rows.sort_custom(order_rows)
	var at=0
	for i in rows.size():
		if rows[i][1]==mine:at=i+1
	return {"mode":mode,"human":human,"place":at,"total":rows.size(),"rows":rows.slice(0,100),"day":league.day,"results":league.results,"holder":league.get("holder",""),"bots":league.bots.size()}

# The UI can explain restrictions before the realm validates the join.
func war_entry_problem(p):
	var phase=war_phase()
	if not phase:return "ลานปิด • เปิดทุกวัน 20:00 น. เวลาไทย"
	if p.map==8:return "อยู่ในลานแล้ว"
	if not eligible(p):return "กลับไปใช้ตัวละครปกติก่อนเข้าลาน"
	if p.hp<=0:return "คืนชีพก่อนเข้าลาน"
	if not safe(p) or p.battle>now:return "เข้าลานจากเขตปลอดภัยเมื่อพ้นการต่อสู้"
	if phase==1 and not p.side:return "เลือกฝ่ายก่อนเข้าศึกเทพ–มาร"
	if phase==2 and not p.guild:return "เข้ากิลก่อนชิงธง"
	return ""

func league_action(p,key,b,c):
	if not league:return BAD
	match key:
		"board":
			if b<0 or b>=TITLES.size():return BAD
			if p.get("board_at",0)>now:return "รอสักครู่แล้วลองใหม่"
			p.board_at=now+.35
			board_reply[p.id]=board(p,b,c=="human")
			return OK
		"join":
			var issue=war_entry_problem(p)
			if issue:return issue
			if league.phase!=war_phase():return "รอสักครู่ กำลังเปลี่ยนรอบ"
			deploy(p)
			return OK
		"leave":
			if p.map!=8 or p.hp<=0 or p.battle>now:return "ออกได้เมื่อพ้นการต่อสู้"
			warp(p,0)
			return OK
		"claim":
			if not eligible(p) or p.get("bot",false):return BAD
			var amount=p.get("purse",0)
			p.purse=0
			if p.get("hunt_day",-1)==thai_day() and p.day_count>=30 and p.get("paid_day",-1)!=thai_day():
				p.paid_day=thai_day()
				amount+=500
			if p.get("hunt_week",-1)==season_week() and p.week_count>=300 and p.get("paid_week",-1)!=season_week():
				p.paid_week=season_week()
				amount+=3000
			if not amount:return "ยังไม่มีรางวัลให้รับ"
			p.gold+=amount
			return "รับรางวัล %d เหรียญ"%amount
	return BAD
