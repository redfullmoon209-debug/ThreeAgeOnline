extends RefCounted
var d = preload("res://scripts/core/catalog.gd").load_all()
var land=preload("res://scripts/streaming/layout.gd").new()
var now = Time.get_unix_time_from_system()
var chars = {}
var active = {}
var mobs = {}
var loot = {}
var groups = {}
var guilds = {}
var trades = {}
var stalls = {}
var chat = []
var events = []
var fort = {"owner":"","points":0,"leader":""}
var league={}
var standings={}
var seq = 0

func thai_day():
	return floori((now+25200)/86400.0)

func war_phase():
	var t=now-thai_day()*86400-46800
	return 0 if t<0 or t>=1800 else 1 if t<600 else 2

func team_of(u):
	if war_phase()==1:return ["","เทพ","มาร"][u.side if u.side else u.get("camp",1)]
	return u.guild if u.guild else "อิสระ "+u.id

func eligible(u):
	return not gm.get(u.id,false) and not u.get("staff",false) and not u.get("god",false)

func season_week():
	return floori((thai_day()+3)/7.0)

func activity(u,boss=false):
	if not eligible(u):return
	if u.get("hunt_day",-1)!=thai_day():
		u.hunt_day=thai_day()
		u.day_count=0
	u.day_count+=1
	if u.get("hunt_week",-1)!=season_week():
		u.hunt_week=season_week()
		u.week_count=0
	u.week_count+=1
	if boss:u.bosses=u.get("bosses",0)+1

var gm = {}
const SLOTS = ["มือหลัก","มือรอง","ศีรษะ","เสื้อ","ถุงมือ","รองเท้า","สร้อย","แหวนซ้าย","แหวนขวา","ต่างหู","แฟชั่นศีรษะ","แฟชั่นเสื้อ","แฟชั่นมือ","แฟชั่นเท้า","ต่างหูขวา"]
const STATS = ["พละกำลัง","ทรหด","ปราดเปรียว","ปัญญา","จิตวิญญาณ"]
const BAD = "ทำรายการไม่ได้"
const OK = "สำเร็จ"

func snapshot():
	return {"league":league,"town_layout":3,"capital_packs":3,"chars":chars,"mobs":mobs,"loot":loot,"groups":groups,"guilds":guilds,"fort":fort,"seq":seq}

# Removed gear tiers map down within the exact same job, weapon/slot and
# color. Change only the catalog key so equipped gear stays usable.
func current_gear_id(id):
	if id in d.items or not (id.begins_with("a") or id.begins_with("w")):return id
	var fields=id.split("_")
	var index=1 if id.begins_with("a") else 2
	if fields.size()<=index or not fields[index].is_valid_int():return id
	for level in range(mini(100,int(fields[index])-1),0,-1):
		fields[index]=str(level)
		var candidate="_".join(fields)
		if candidate in d.items:return candidate
	return id

func restore(data):
	for key in ["league","chars","mobs","loot","groups","guilds","fort","seq"]:
		if data.has(key): set(key,data[key])
	var version=data.get("town_layout",1)
	if version<3:
		# Recreate the new formations once. Retain individual HP, timers and ticket progress.
		var old=mobs
		mobs={}
		call("populate")
		for id in mobs:
			if id not in old:continue
			var t=old[id]
			if t.map not in [4,5] or version<2:
				t.pos=mobs[id].home
				t.home=t.pos
				t.patrol=t.pos
				t.aim=t.pos
				t.warn=0
				t.threat.clear()
			mobs[id]=t
		for hero in chars.values():
			if hero.map not in [4,5]:hero.pos=land.arrival(hero.map)
		for drop in loot.values():
			if drop.map not in [4,5]:drop.pos=land.arrival(drop.map)
	if version>=3 and (data.get("capital_packs",0)<3 or data.get("compact_packs",false)) and mobs:
		call("add_capital_packs")
	for t in mobs.values():
		var base=t.get("base","")
		var record=d.monsters.get(base,d.bosses.get(base))
		if record and not t.has("owner"):
			t.level=record.level
			t.defense=record.defense
			t.element=record.element
			t.hp=ceil(t.hp*float(record.hp)/t.maxhp)
			t.maxhp=record.hp
	call("index_homes")
	for team in guilds.values():
		for it in team.get("bank",[]):it.id=current_gear_id(it.id)
	for drop in loot.values():
		drop.item=current_gear_id(drop.item)
	for p in chars.values():
		for trade in p.get("history",[]):
			for it in trade.out+trade["in"]:it.id=current_gear_id(it.id)
		var changed=false
		for it in p.gear.values()+p.bag+p.bank:
			var key=current_gear_id(it.id)
			if key!=it.id:
				it.id=key
				changed=true
		if changed:p.hp=mini(p.hp,stats(p).hp)
		# A moved building or shoreline must never trap a returning character.
		if p.map in [0,4,5] and not land.open(p.map,p.pos):p.pos=land.arrival(p.map)
		p.move=Vector2.ZERO
		while p.stats.size()<5:p.stats.append(0)
		p.pending=[]
		p.attack=false
		p.queue=[]
		p.target=""

func new_id():
	seq+=1
	return str(seq)

func stack(id,n=1):
	return {"id":id,"uid":new_id(),"n":n,"plus":0,"mode":0,"element":0,"holes":0,"cards":[],"lock":false}

func create(account,n,look):
	n=n.strip_edges()
	if n.length()<2 or n.length()>18 or not n.is_valid_filename() or n.contains("\n"): return ""
	var count=0
	for a in chars.values():
		if a.name.to_lower()==n.to_lower(): return ""
		if a.account==account: count+=1
	if count>=d.balance.slots: return ""
	var id="p"+new_id()
	var p={"id":id,"name":n,"account":account,"look":look,"level":1,"xp":0,"gold":d.balance.initial_gold,"job":0,"side":0,"growth":0,"stats":[0,0,0,0,0],"extra":0,"sp":1,"learn":{"s01":1},"master":{},"bag":[stack("hp",8),stack("mp",3),stack("fp",5),stack("return",2)],"bank":[],"gear":{"0":stack("w0_0_1_n")},"buff":{},"cd":{},"hp":1,"mp":1,"fp":1,"loss":0,"map":0,"pos":land.arrival(0),"move":Vector2.ZERO,"walk":false,"target":"","pending":[],"queue":[],"attack":false,"combo":["s01","","","",""],"hot":["s01","","","","","","","",""],"ticket":{},"mount":"","pet":"","quests":{},"done":{},"daily":-1,"kills":0,"party":"","guild":"","invites":{},"friends":[],"battle":0,"god":false,"log":{},"note":"","visited":[0],"keys":{}}
	for slot in range(2,6): p.gear[str(slot)]=stack("a0_1_n"+str(slot-2))
	chars[id]=p
	refill(p)
	return id

func capacity(p):
	return d.balance.bag+p.get("extra_slots",0)

func natural_age(p):
	return int(p.growth>=d.growth.threshold[1])+int(p.growth>=d.growth.threshold[2])

func age(p):
	return p.get("form",natural_age(p))

func bosses_left(p):
	return d.bosses.keys().filter(func(k):return k not in p.get("conquests",{}))

func can_change(p):
	return p.level>=100 and not required_trial(p) and bosses_left(p).is_empty()

func change_form(p,index,options):
	if not can_change(p) or not safe(p) or p.battle>now or index not in [0,1,2]:return BAD
	var fields=options.split(",")
	if fields.size()!=5:return BAD
	var look=[p.look[0]]
	for i in 5:
		if not fields[i].is_valid_int() or int(fields[i])<0 or int(fields[i])>=[4,5,4,3,5][i]:return BAD
		look.append(int(fields[i]))
	if index==age(p) and look==p.look:return BAD
	if p.gold<d.services.age_price:return "เหรียญไม่พอ"
	p.gold-=d.services.age_price
	p.form=index
	p.look=look
	return "เปลี่ยนรูปลักษณ์แล้ว"

func has_job(p,j):
	return j==-1 or p.job==j or (j>0 and d.classes[p.job].parent==j)

func points(p):
	return (p.level-1)*d.stat_scaling.points[0]+p.extra-p.stats.reduce(func(a,b): return a+b,0)

func buff(p,k):
	return p.buff.get(k,0)>now

func scaled(it):
	var a=d.items[it.id]
	var f=d.enhancement.gain[it.plus]
	var r={}
	for k in ["attack_min","attack_max","defense_min","defense_max","hp"]:
		r[k]=roundi(a[k]*(1+f*d.enhancement[k.get_slice("_",0)]))
	return r

# The optional cumulative source layer is used only by the stat inspector.
# Gameplay uses the same final pass, including rounding and all caps.
func stats(p,pvp=false,layer=7):
	if layer<4:
		p=p.duplicate()
		p.gear={}
		if layer<3:p.buff={}
		if layer<2:p.guild=""
		if layer<1:p.stats=[0,0,0,0,0]
	var l=p.level
	var s=d.stat_scaling
	var v=p.stats.duplicate()
	if v.size()==4:v.append(0)
	var sets={}
	var atk=[0,0]
	var df=[0,0]
	var hp=0
	var spec=0
	var types=[]
	var el=0
	var resist=0
	for it in p.gear.values():
		var a=d.items[it.id]
		if a.slot>=10: continue
		var b=scaled(it) if layer>=5 else a
		if layer>=7 and it.mode==(2 if pvp else 1): spec+=it.get("roll",100)/100.0
		if a.weapon:
			types.append(a.weapon)
			if a.slot==0: el=it.element
		if a.slot==3: resist=it.element
		atk[0]+=b.attack_min
		atk[1]+=b.attack_max
		df[0]+=b.defense_min
		df[1]+=b.defense_max
		hp+=b.hp
		for card in it.cards if layer>=7 else []:
			var c=d.cards[card]
			v[c.stat]+=c.value
		if layer>=6 and a.set_id: sets[a.set_id]=sets.get(a.set_id,0)+1
	var ap=1.0
	var dp=1.0
	var life=1.0
	for k in sets:
		var a=d.equipment_sets[k]
		if sets[k]>=2: dp+=a.two.def
		if sets[k]>=4:
			life+=a.four.hp
			ap+=a.four.attack
			v[a.four.stat]+=a.four.points
	for i in 4:
		if buff(p,["str","sta","dex","int"][i]): v[i]+=ceil(l*.2)
	var magic=d.classes[p.job].magic and not types.has("สนับมือ")
	var primary=v[3 if magic else 0]
	var base=s.base*l*l+s.main*min(primary,3*l)*l/3.0
	var guard=s.armor*l*l+s.sta_def*v[1]*l
	var guild=guilds.get(p.guild,{}).get("level",0)
	ap+=.01*min(guild,5)
	if buff(p,"power") or buff(p,"focus"): ap+=.16
	if buff(p,"aura"): ap+=.1
	if buff(p,"weaken"): ap-=.2
	if buff(p,"armor") or buff(p,"barrier"): dp+=.25
	if buff(p,"reflect"): life+=.25
	var dex=v[2]
	var spec_fraction=min(1.0,spec/9.0)
	var mod=1+spec_fraction*d.balance.options[int(pvp)]
	if not pvp and layer>=3: mod+=d.growth.bonus[natural_age(p)]
	var speed=1+min(.7,dex*.002)+(.3 if buff(p,"haste") or buff(p,"frenzy") else 0)
	var cast=1+min(.4,v[3]*.001+v[4]*d.services.wis_cast)+(.3 if buff(p,"haste") else 0)
	return {"lo":roundi((base+atk[0])*ap),"hi":roundi((base+atk[1])*ap),"dlo":roundi((guard+df[0])*dp),"dhi":roundi((guard+df[1])*dp),"hp":roundi((s.hp*l*l+s.sta_hp*v[1]*l+hp)*life),"mp":80+6*l+v[3]*4+v[4]*d.services.wis_mp,"fp":80+6*l+v[1]*4,"crit":s.crit+min(.4,dex*.001)+(.18 if buff(p,"frenzy") else 0),"speed":speed,"cast":cast,"hit":s.hit+dex*.0005+(.15 if buff(p,"sight") else 0),"evade":min(.35,dex*.001)+(.18 if buff(p,"agility") else 0),"magic":magic,"int":v[3],"types":types,"element":el,"resist":resist,"mod":mod,"reduce":1-d.balance.options[2]*spec_fraction,"reach":(15 if magic or types.has("ธนู") or types.has("หน้าไม้") or types.has("อาวุธขว้าง") else 3.6)+(4 if buff(p,"sight") else 0)}

func refill(p):
	var v=stats(p)
	for k in ["hp","mp","fp"]: p[k]=v[k]

func learnable(p,s):
	return p.level>=s.level and has_job(p,s.job)

func skill_award(p,n):
	var room=0
	for s in d.skills.values():
		if learnable(p,s): room+=s.max_level-p.learn.get(s.id,0)
	p.sp=clampi(p.sp+n,0,room)

# The character's recorded choices also cover saves from before the trials.
# Reaching a milestone never chooses a class or allegiance on the player's behalf.
const TRIALS=["class","side","advance"]

func required_trial(p):
	if p.level>=d.quests["class"].level and not p.job:return "class"
	if p.level>=d.quests.side.level and not p.side:return "side"
	if p.level>=d.quests.advance.level and p.job<=4:return "advance"
	return ""

func trial_ready(p,key):
	return key==required_trial(p) and key in TRIALS and p.quests.get(key,0)>=d.quests[key].count

func finish_trial(p,key):
	p.quests.erase(key)
	p.done[key]=true
	p.gold+=d.quests[key].gold
	earn(p,d.quests[key].exp)

func earn(p,n):
	if n<=0 or p.level>=d.balance.ActivePatchCap or required_trial(p): return
	p.xp+=int(n)
	while p.level<d.balance.ActivePatchCap and p.xp>=d.exp_curve[p.level]:
		p.xp-=d.exp_curve[p.level]
		p.level+=1
		skill_award(p,2+int(p.level/20.0))
		refill(p)
		p.note="เลื่อนระดับเป็น %d"%p.level
		if required_trial(p):
			# Never bank overflow or rewards during a mandatory trial.
			p.xp=0
			p.note="ถึง Lv.%d • กด Q รับเควสต์หลัก"%p.level
			return
	if p.level>=d.balance.ActivePatchCap: p.xp=0

func inside_plaza(m,pos):
	return m>=0 and m<9 and land.protected_at(m,pos)

func safe(p):
	return inside_plaza(p.map,p.pos)

func in_town(p):
	if p.map in [4,5]:return (p.pos/Vector2(44,24)).length_squared()<=1.0
	return p.map<4 and safe(p)

func at_gate(p,destination):
	if p.map>=6:return p.pos.distance_to(land.exit_at(p.map))<=5
	return nearby(p,10) or land.portal(p.map,p.pos)==destination

func npc_role(role):
	if role in [5,6]:return 5
	return 7 if role in [2,3,4,7] else role

func services(m):
	return d.maps[m].get("services",[])

func npc_roles(m):
	return services(m).filter(func(i):return i!=14)

func npc_key(m,role):
	return "n%d_%d"%[m,npc_role(role)]

func nearby(p,role):
	var loc=d.spawn_points.get(npc_key(p.map,role),{})
	return not loc.is_empty() and p.pos.distance_to(Vector2(loc.x,loc.z))<=4

func town_warp(p,role):
	if role not in services(p.map) or buff(p,"stun") or buff(p,"root"):return BAD
	# Only the blue pad dispatches. The orange gate can also return to the pad.
	if not nearby(p,14) and not (role==14 and nearby(p,10)):return BAD
	var loc=d.spawn_points[npc_key(p.map,role)]
	var spot=Vector2(loc.x,loc.z)
	warp(p,p.map)
	p.pos=spot.move_toward(land.arrival(p.map),1.9)
	if not land.open(p.map,p.pos):p.pos=spot if role!=14 else Vector2(0,3)
	return OK

func warp(p,m):
	p.map=m
	p.pos=land.arrival(m)
	p.move=Vector2.ZERO
	p.target=""
	p.attack=false
	p.pending=[]
	p.queue=[]
	p.mount=""
	if not m in p.visited: p.visited.append(m)

func label(it):
	var n=d.items[it.id].name
	return n+(" +%d"%it.plus if it.plus else "")

func tooltip(it):
	var a=d.items[it.id]
	var lines=[label(it),a.kind+" • เวล %d"%a.level]
	if "slot" in a: lines.append(["","ระดับธรรมดา","ระดับดี","ระดับหายาก","ระดับมหากาพย์","ระดับตำนาน"][int(a.get("rarity",1))])
	if "slot" in a:
		var v=scaled(it)
		if a.job>=0: lines.append(d.classes[a.job].name)
		if v.attack_max: lines.append("โจมตี %d–%d"%[v.attack_min,v.attack_max])
		if v.defense_max: lines.append("ป้องกัน %d–%d"%[v.defense_min,v.defense_max])
		if v.hp: lines.append("พลังชีวิต +%d"%v.hp)
		if a.set_id:
			var b=d.equipment_sets[a.set_id].four
			lines.append("2 ชิ้น ป้องกัน +2% • 4 ชิ้น โจมตีและชีวิต +2.5% "+STATS[b.stat]+" +%d"%b.points)
		if it.mode:
			var ratio=it.get("roll",100)/9.0
			lines.append(["","PvE","PvP"][it.mode]+" • โจมตี +%.2f%% ป้องกัน +%.2f%%"%[d.balance.options[it.mode-1]*ratio,d.balance.options[2]*ratio])
		if it.element: lines.append("ธาตุ"+d.elements.names[it.element])
		if it.holes: lines.append("รู %d / %d"%[it.cards.size(),it.holes])
		for c in it.cards: lines.append(d.items[c].name+" +%d"%d.cards[c].value)
	if it.id=="hunt":lines.append("เหลือ %d/%d ครั้ง • ยกเลิกไม่คืนสิทธิ์"%[it.get("uses",d.services.hunt.uses),d.services.hunt.uses])
	if it.id=="luck":lines.append("เพิ่มโอกาสสำเร็จ %d จุดเปอร์เซ็นต์"%d.services.luck_points)
	if it.id=="safe":lines.append("ป้องกันอุปกรณ์แตกเมื่อพลาด • ใช้ 1 ใบต่อครั้ง")
	if "step" in a and a.step:lines.append("รวม 5 ชิ้นที่ช่างตีเหล็ก")
	if "growth" in a: lines.append("เติบโต +%d"%d.growth.points[a.growth])
	if "amount" in a: lines.append("ฟื้นฟู 38%")
	lines.append("ขายคืน %d เหรียญ"%a.sell)
	return "\n".join(lines)
