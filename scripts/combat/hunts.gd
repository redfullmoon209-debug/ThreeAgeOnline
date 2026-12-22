extends "res://scripts/equipment/inventory.gd"

# A scroll owns its own counter. The accepted hunt survives the last charge.
func roll_hunt(p,it):
	if p.get("hunt",{}):return "ทำภารกิจล่าหรือยกเลิกก่อน"
	var cfg=d.services.hunt
	var choices=[]
	var v=stats(p)
	for unit in d.monsters.values():
		if unit.rank>1 or unit.level>p.level or p.level-unit.level>cfg.level_gap:continue
		if d.maps[unit.map].low>p.level or unit.map>=4:continue
		var dealt=maxf(1.0,(v.lo+v.hi)*.5*v.mod*v.speed*minf(1,v.hit)/(1+unit.defense/(180.0*p.level*p.level)))
		var taken=unit.atk*v.reduce/(1+v.dlo/(140.0*unit.level*unit.level))
		if unit.hp/dealt>cfg.max_seconds or v.hp<cfg.min_survival*taken:continue
		choices.append(unit.id)
	if not choices:return "ยังไม่มีเป้าหมายที่เหมาะสม • ลองสวมอุปกรณ์ก่อน"
	var uses=it.get("uses",cfg.uses)
	if uses<=0:return BAD
	it.uses=uses-1
	if it.uses==0:take(p,it)
	p.hunt={"instance":new_id(),"owner":p.id,"base":choices.pick_random(),"phase":"offer","kills":0,"need":cfg.base_count+ceili(p.level*cfg.per_level)}
	return "สุ่มเป้าหมายแล้ว • เปิดล่าพิเศษ"

func hunt_choice(p,op,instance):
	var h=p.get("hunt",{})
	if not h or instance!=h.instance or h.owner!=p.id:return BAD
	if op=="hunt_accept":
		if h.phase!="offer":return BAD
		h.phase="active"
	else:
		if h.has("giant"):remove_giant(h.giant)
		p.erase("hunt")
	return OK

func remove_giant(id):
	mobs.erase(id)
	# A removal and spawn in one frame can leave the same entity count.
	set("indexed_count",-1)

func owner_can_hit(p,t):
	if not t.has("owner"):return true
	var h=p.get("hunt",{})
	return t.owner==p.id and h.get("instance","")==t.instance and h.get("giant","")==t.id

func hunt_progress(p,t):
	var h=p.get("hunt",{})
	if not h or h.owner!=p.id or h.phase!="active" or t.base!=h.base:return
	h.kills+=1
	if h.kills<h.need:return
	var cfg=d.services.hunt
	# This is the sole colour draw. Never draw on use, accept, restore or warp.
	var pick=randi_range(1,cfg.weights.reduce(func(x,y):return x+y,0))
	var grade=0
	while pick>cfg.weights[grade]:
		pick-=cfg.weights[grade]
		grade+=1
	var id="giant_"+h.instance
	h.merge({"giant":id,"grade":grade,"phase":"giant","map":t.map,"home":t.pos},true)
	call("spawn",id,d.monsters[t.base],t.map,t.pos)
	var giant=mobs[id]
	giant.merge({"owner":p.id,"instance":h.instance,"grade":grade,"name":"ราชัน"+t.name.split(" ·")[0]+" • "+cfg.labels[grade]},true)
	giant.hp=ceili(giant.hp*cfg.health[grade])
	giant.maxhp=giant.hp
	giant.defense=ceili(giant.defense*cfg.armor[grade])
	giant.threat[p.id]=1
	p.note=giant.name+" ปรากฏแล้ว"
	p.target=id
	p.attack=false

func finish_giant(p,t):
	if not owner_can_hit(p,t) or not mobs.has(t.id):return
	var cfg=d.services.hunt
	var reward=mini(d.monsters[t.base].exp*cfg.xp[t.grade],floori(d.exp_curve[p.level]*cfg.max_reward_fraction))
	if required_trial(p):reward=0
	remove_giant(t.id)
	p.erase("hunt")
	p.target=""
	p.attack=false
	p.kills+=1
	activity(p)
	p.hunts_won=p.get("hunts_won",0)+1
	earn(p,reward)
	p.note="พิชิต %s • EXP +%d"%[t.name,reward]
