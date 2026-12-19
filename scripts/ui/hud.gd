extends "res://scripts/ui/shell.gd"
var hunt_enabled=false
var hunt_origin=Vector2.ZERO
var hunt_map=-1
var hunt_player=""
var hunt_button
var hunt_target=""
var next_tip=""
var press_time=0
var map_hint
var last_note=""
var planned_skill=""
var started=0
var start_xp=0
var start_gold=0
var pressed_run=false
var shop_category=2
var npc_names=["อาชีพ","ฝ่าย","อาวุธ","ชุดเกราะ","เครื่องประดับ","ร้านยา","อาหาร","พ่อค้าอาวุธ","ตีบวก","คลัง","ประตูวาร์ป","เควสต์","สัตว์","กิล","วาร์ปในเมือง"]
var commands=["กระเป๋า","ค่าพลัง","สกิล","เควสต์","แผนที่","ปาร์ตี้","กิล","แชท","ตั้งค่า"]

func hud_button(text,x,y,w,h,fn,accent=0):
	var b=button(null,text,fn,w,accent)
	place(b,x,y,w,h)
	return b

func build_hud():
	var width=get_viewport().get_visible_rect().size.x
	if p.keys: controls=p.keys.duplicate()
	started=g.now
	start_xp=p.xp
	start_gold=p.gold
	var col=column(panel(14,12,316,150,"0a2339e5"),2)
	profile=label_ui(col,"",18,GOLD)
	meter.clear()
	for i in 4:
		var bar=ProgressBar.new()
		bar.show_percentage=false
		bar.custom_minimum_size=Vector2(148,13)
		bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background",skin("162839","",6,0))
		bar.add_theme_stylebox_override("fill",skin(["d96266","609cd9","56c09f","e4b75f"][i],"",6,0))
		var lane=row(col)
		label_ui(lane,["ชีวิต","เวท","แรง","ค่าฝึก"][i],14,"c2ddea").custom_minimum_size.x=37
		lane.add_child(bar)
		var cap=label_ui(lane,"",13)
		cap.custom_minimum_size.x=78
		cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		meter.append([bar,cap])
	hud_map=label_ui(null,"",17,WHITE)
	hud_map.add_theme_stylebox_override("normal",skin("132838dd"))
	place(hud_map,-360,16,190,44)
	radar=place(preload("res://scripts/ui/radar.gd").new(),-148,12,132,132)
	radar.game=self
	radar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud_button("ล็อกเป้า",-139,149,115,45,toggle_lock,2)
	hunt_button=hud_button("AUTO: OFF",-139,200,115,45,toggle_hunt,2)
	target=label_ui(null,"",18,GOLD)
	target.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	target.add_theme_stylebox_override("normal",skin("102335dc","567d7c"))
	place(target,(width-380)/2,15,380,62)
	track=label_ui(null,"",16,WHITE,true)
	track.add_theme_stylebox_override("normal",skin("0a2339d2"))
	place(track,15,175,254,70)
	var h=row(ui)
	ui.remove_child(h)
	place(h,14,260,258,44)
	for key in ["กระเป๋า","ค่าพลัง","สกิล"]: button(h,key,open_panel.bind(key),78)
	hud_button("แผนที่",14,312,78,44,open_panel.bind("แผนที่"),2)
	hud_button("ภารกิจ",99,312,78,44,open_panel.bind("เควสต์"))
	hud_button("เมนู",184,312,78,44,open_panel.bind("เมนู"))
	if g.gm.get(p.id,false):
		hud_button("GM",270,312,74,44,open_panel.bind("GM"),1)
	elif not online:
		hud_button("GM ทดลอง",270,312,116,44,test_gm,1)
	joy=place(Panel.new(),40,-196,160,160)
	joy.mouse_filter=Control.MOUSE_FILTER_IGNORE
	joy.add_theme_stylebox_override("panel",skin("102b3e76","dcf6dca3",80))
	knob=Panel.new()
	joy.add_child(knob)
	knob.mouse_filter=Control.MOUSE_FILTER_IGNORE
	knob.size=Vector2(62,62)
	knob.position=Vector2(49,49)
	knob.add_theme_stylebox_override("panel",skin("a4e0ccd9","cfffee",31))
	hud_button("เดิน / วิ่ง",222,-75,105,48,action.bind("walk"))
	hud_button("พุ่ง",-246,-98,88,67,action.bind("dash"),2)
	hud_button("โจมตี",-143,-143,119,115,fight,1)
	hud_button("เก็บของ",-137,-206,112,49,action.bind("pickup"))
	hud_button("สนทนา",-137,-266,112,49,talk,2)
	hud_button("คอมโบ",-246,-167,88,58,action.bind("combo"),2)
	hud_button("ยาแดง",-246,-226,88,48,quick_potion)
	hotkeys.clear()
	for i in 5:
		var b=hud_button("",-633+i*75,-104,70,73,quick.bind(i))
		b.set_meta("qa_key","quick_"+str(i+1))
		b.add_theme_stylebox_override("normal",skin("0c2130f5","71928e",9,0))
		var art=preload("res://scripts/ui/slot_art.gd").new()
		b.add_child(art)
		art.position=Vector2(10,1)
		art.size=Vector2(50,50)
		art.configure("empty",WHITE)
		var number=label_ui(b,str(i+1),14,GOLD)
		number.position=Vector2(5,1)
		var nameplate=label_ui(b,"",14,WHITE)
		nameplate.clip_text=true
		nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		nameplate.position=Vector2(1,48)
		nameplate.size=Vector2(68,22)
		hotkeys.append([b,art,nameplate])
	aim_label=label_ui(null,"",17,TEAL)
	aim_label.add_theme_stylebox_override("normal",skin("102335dc"))
	place(aim_label,-627,-161,358,44)
	notify_area()
	if not online: persist()
	if p.level==1 and p.hp>0 and not p.kills: toast("แตะแผนที่แล้วเลือกเขตล่า หรือกดโจมตีเพื่อออกล่า")

func toggle_hunt():
	if hunt_enabled:
		stop_hunt()
		return
	if p.hp<=0 or g.safe(p) or p.map==7 or p.mount:
		toast("ออกไปเขตล่าอสูรก่อน")
		return
	hunt_enabled=true
	hunt_origin=p.pos
	hunt_map=p.map
	hunt_player=p.id
	hunt_target=""
	goal=""
	route.clear()
	planned_skill=""
	if p.attack: action("attack")
	toast("AUTO เปิด • รัศมี 35 ม.")

func stop_hunt():
	hunt_enabled=false
	goal=""
	route.clear()
	planned_skill=""
	auto_fight=false
	if p and p.id==hunt_player and p.hp>0 and p.attack: action("attack")
	hunt_target=""

func hunt_tick():
	if not hunt_enabled: return
	if p.id!=hunt_player or p.hp<=0 or p.map!=hunt_map or g.safe(p) or p.mount or panel_kind or p.pos.distance_to(hunt_origin)>40 or axis or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D):
		stop_hunt()
		return
	var t=g.mobs.get(hunt_target,{})
	if not hunt_valid(t):
		hunt_target=""
		var best=INF
		for mob in (g.mobs.values() if online else g.around(p.map,hunt_origin,35.0)):
			if not hunt_valid(mob): continue
			var dist=p.pos.distance_to(mob.pos)
			if dist<best:
				best=dist
				hunt_target=mob.id
		t=g.mobs.get(hunt_target,{})
	if not t:
		goal=""
		route.clear()
		if p.attack: action("attack")
		return
	if p.target!=t.id:
		if p.pos.distance_to(t.pos)<=40: action("target",t.id)
		else: guide(t.id,true)
		return
	var v=g.stats(p)
	if p.pos.distance_to(t.pos)>maxf(1.0,v.reach-.2):
		if goal!=t.id: guide(t.id,true)
		return
	goal=""
	route.clear()
	if p.cd.get("action",0)>g.now: return
	for key in p.hot:
		if not key or not p.learn.get(key,0) or not key in d.skills: continue
		var skill=d.skills[key]
		if skill.utility or skill.effect in ["blink","thrust","ambush","stun"] or p.cd.get(key,0)>g.now or p.mp<skill.mp or p.fp<skill.fp or p.pos.distance_to(t.pos)>skill.reach: continue
		if not g.learnable(p,skill) or not v.types.any(func(kind):return kind in skill.weapons): continue
		action("skill",key)
		return
	if not p.attack: action("attack")

func hunt_valid(t):
	return not t.is_empty() and t.map==p.map and t.hp>0 and t.rank>=0 and t.pos.distance_to(hunt_origin)<=35 and not g.safe(t) and g.legal(p,t)

func quick_potion():
	var it=g.find_item(p.bag,"hp")
	if it: action("use",it.uid)
	else: toast("ยาหมด")

func quick(i):
	if p.hot[i]:
		var s=d.skills[p.hot[i]]
		if not s.utility:
			var t=g.entity(p.target)
			if not t or t.hp<=0 or t.map!=p.map: t=g.entity(select_near())
			if not t and online:seek_spawn(s.id);return
			if t and (t.pos.distance_to(p.pos)>s.reach or (g.safe(p) and t.get("rank",0)>=0)):
				guide(t.id,true)
				planned_skill=s.id
				return
		action("skill",s.id)
	else: open_panel("สกิล")

func toggle_lock():
	lock_target=not lock_target
	if lock_target: select_near()
	toast("ล็อกเป้าหมาย" if lock_target else "ปลดล็อกแล้ว")

# The server sends only nearby enemies. Outside that radius guide toward a
# spawn group and acquire a live target when it enters interest range.
func seek_spawn(skill=""):
	var key=""
	var score=INF
	for k in d.spawn_points:
		var loc=d.spawn_points[k]
		if loc.map!=p.map:continue
		var base=loc.get("base",k)
		if base not in d.monsters and base not in d.bosses:continue
		var mob=d.monsters.get(base,d.bosses.get(base))
		var cost=p.pos.distance_to(Vector2(loc.x,loc.z))+max(0,mob.level-p.level)*5
		if cost<score:score=cost;key=k
	if key:
		guide("@"+key,true)
		planned_skill=skill

func select_near():
	var best=1000000
	var best_id=""
	for t in g.mobs.values():
		if t.map!=p.map or t.hp<=0 or t.rank<0: continue
		var dist=p.pos.distance_to(t.pos)+max(0,t.level-p.level)*5
		if dist<best: best=dist;best_id=t.id
	if best_id and g.mobs[best_id].pos.distance_to(p.pos)<=40: action("target",best_id)
	return best_id

func fight():
	if hunt_enabled:
		stop_hunt()
		return
	var t=g.entity(p.target)
	if not t or t.hp<=0 or t.map!=p.map:
		var id=select_near()
		if not id: seek_spawn();return
		t=g.entity(id)
	if t.pos.distance_to(p.pos)>g.stats(p).reach or (g.safe(p) and t.get("rank",0)>=0):
		guide(t.id,true)
	else: action("attack")

func npc_pos(i):
	if p.map>=6:return g.land.exit_at(p.map)
	var s=d.spawn_points.get(g.npc_key(p.map,i),{})
	if not s: return Vector2.ZERO
	return Vector2(s.x,s.z)

func guide(id,attack=false):
	close_panel()
	goal=id
	auto_fight=attack
	planned_skill=""
	route.clear()

func talk():
	if p.map>=6:
		if p.pos.distance_to(g.land.exit_at(p.map))<=5: npc=10;open_panel("วาร์ป")
		else:guide("exit")
		return
	var destination=g.land.portal(p.map,p.pos)
	if destination>=0:
		open_panel("ประตูปลายทาง")
		return
	var nearest=-1
	var distance=INF
	for i in g.services(p.map):
		var dist=p.pos.distance_to(npc_pos(i))
		if g.nearby(p,i) and dist<distance: nearest=i;distance=dist
	if nearest>=0: visit(nearest)
	else: open_panel("บริการ")

func visit(i):
	var requested=i
	i=g.npc_role(i)
	if not i in g.services(p.map):
		if i in [0,1,11,12,13]:
			toast("บริการนี้อยู่เมืองหลัก • เดินไปที่ประตูวาร์ป")
			if p.map<6: visit(10)
			else: talk()
		return
	npc=i
	shop_category=(6 if requested==6 else 5) if i==5 else 2
	if not g.nearby(p,i):
		guide(g.npc_key(p.map,i))
		return
	open_panel(["เปลี่ยนอาชีพ","เลือกฝ่าย","ร้านค้า","ร้านค้า","ร้านค้า","ร้านค้า","ร้านค้า","ร้านค้า","ตีบวก","คลัง","วาร์ป","เควสต์","ร้านค้า","กิล","วาร์ปในเมือง"][i])

func travel(role):
	close_panel()
	goal=""
	route.clear()
	action("town_warp","",role)
	if role!=14 and (online or g.nearby(p,role)):guide(g.npc_key(p.map,role))


func use_gate(index):
	close_panel()
	goal=""
	route.clear()
	action("gate","",index)
	if p.map==0: yaw=[PI,-PI/2,PI/2,0.0][index]

func transfer(index):
	close_panel()
	goal=""
	route.clear()
	action("warp","",index)

func close_panel():
	if is_instance_valid(holder):
		ui.remove_child(holder)
		holder.queue_free()
	holder=null
	panel_kind=""
	selected=""
	rebind=""
	hide_tip()
	axis=Vector2.ZERO

func open_panel(key):
	selected=""
	page_scroll=0
	draw_panel(key)

func refresh_panel():
	if not p or not panel_kind: return
	if panel_kind=="คืนชีพ" and p.hp>0: close_panel();return
	if is_instance_valid(current_scroll): page_scroll=current_scroll.scroll_vertical
	draw_panel(panel_kind)

func draw_panel(key):
	if key in ["GM","ผู้ดูแล"] and not g.gm.get(p.id,false):return
	if is_instance_valid(holder) and holder.has_method("rebuild") and key==panel_kind:
		holder.rebuild()
		return
	if is_instance_valid(holder):
		ui.remove_child(holder)
		holder.queue_free()
	hide_tip()
	axis=Vector2.ZERO
	panel_kind=key
	if key in ["กระเป๋า","คลัง","สกิล","คอมโบ","GM"]:
		current_scroll=null
		holder=preload("res://scripts/ui/gm_catalog.gd").new() if key=="GM" else preload("res://scripts/ui/loadout.gd").new()
		ui.add_child(holder)
		holder.setup(self,key)
		if is_instance_valid(notice):ui.move_child(notice,-1)
		return
	var size_view=get_viewport().get_visible_rect().size
	holder=panel((size_view.x-814)/2,28,814,size_view.y-56,"0d2436fc")
	var v=column(holder)
	var h=row(v)
	var title=label_ui(h,key,26,GOLD)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label_ui(h,"%s เหรียญ"%p.gold,19,TEAL)
	button(h,"เมนู",open_panel.bind("เมนู"),68)
	button(h,"ปิด",close_panel,65,3)
	list=scroller(v)
	draw_page(key)
	current_scroll.set_deferred("scroll_vertical",page_scroll)
	if is_instance_valid(notice): ui.move_child(notice,-1)

func draw_page(_key): pass

func hide_tip():
	if is_instance_valid(tip): tip.queue_free()
	tip=null
	next_tip=""

func show_tip(it):
	hide_tip()
	tip=panel(24,184,350,70,"071a2afa")
	tip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label_ui(tip,g.tooltip(it),17,GOLD,true)

func item_button(root,it,fn,show_count=true):
	var a=d.items[it.id]
	var b=button(root,("×%d"%it.n if it.n>1 else "+%d"%it.plus if it.plus else "") if show_count else "",fn,72,1 if it.lock else 2 if a.get("rare") else 0)
	if not a.icon_path in icon_cache: icon_cache[a.icon_path]=load(a.icon_path)
	b.icon=icon_cache[a.icon_path]
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width",34)
	b.mouse_entered.connect(show_tip.bind(it))
	b.mouse_exited.connect(hide_tip)
	b.button_down.connect(func():next_tip=it;press_time=Time.get_ticks_msec())
	b.button_up.connect(hide_tip)
	return b

func hud_refresh():
	hunt_tick()
	if is_instance_valid(hunt_button): hunt_button.text="AUTO: ON" if hunt_enabled else "AUTO: OFF"
	if p.hp<=0 and panel_kind!="คืนชีพ": open_panel("คืนชีพ")
	if p.hp>0 and panel_kind=="คืนชีพ": close_panel()
	if p.id in g.trades and panel_kind!="แลกเปลี่ยน": open_panel("แลกเปลี่ยน")
	if panel_kind=="แลกเปลี่ยน" and not p.id in g.trades: close_panel()
	var v=g.stats(p)
	profile.text="%s  ·  %d  %s"%[p.name.left(12),p.level,d.classes[p.job].name]
	for i in 4:
		var k=["hp","mp","fp","xp"][i]
		var cap=v[k] if i!=3 else d.exp_curve[p.level]
		meter[i][0].max_value=max(1,cap)
		meter[i][0].value=p[k] if cap else 1
		meter[i][1].text=str(p[k]) if i!=3 else ("%d%%"%floor(100*p.xp/float(cap)) if cap else "เต็ม")
		if i==3 and g.required_trial(p):meter[i][1].text="รอเควสต์"
	hud_map.text=d.maps[p.map].name+"\n"+("เขตปลอดภัย" if g.safe(p) else "เขตปะทะ" if p.pos.x<-28 or p.map==7 else "เขตเมือง" if g.in_town(p) else "เขตล่าอสูร")
	var t=g.entity(p.target)
	target.visible=t and t.map==p.map
	if target.visible: target.text="%s   •   %.1f ม.\nเลือด %d"%[t.name,p.pos.distance_to(t.pos),t.hp]
	var text="เปิดแผนที่เพื่อเลือกจุดบริการ" if g.in_town(p) else "แตะเลือกอสูร • กดโจมตี"
	if p.quests:
		var k=p.quests.keys()[0]
		text=d.quests[k].name+"  %d/%d"%[p.quests[k],d.quests[k].count]
	var trial=g.required_trial(p)
	if trial:
		var stage="รับเควสต์" if not trial in p.quests else "ส่งเควสต์" if g.trial_ready(p,trial) else "%d/%d"%[p.quests[trial],d.quests[trial].count]
		text="Q • "+stage+"  "+["อาชีพ","เลือกฝ่าย","อาชีพขั้นสูง"][g.TRIALS.find(trial)]
	elif p.invites: text="คำเชิญใหม่ • ดูที่เมนูสังคม"
	track.text="%s\n%s"%[d.growth.names[g.age(p)],text]
	aim_label.text="กำลังเดินทาง…" if goal else "ค่าฝึก %d   •   %d เหรียญ   •   สกิล %d"%[p.xp,p.gold,p.sp]
	for i in 5:
		var key=p.hot[i]
		var cd=ceili(p.cd.get(key,0)-g.now)
		var slot=hotkeys[i]
		var effect=d.skills[key].effect if key else "empty"
		if slot[1].glyph!=effect:
			slot[1].configure(effect,Sparks.tint(effect))
		slot[1].modulate.a=.4 if key and cd>0 else 1.0
		slot[0].tooltip_text=d.skills[key].name if key else "เลือกสกิล"
		slot[0].text="" if key else "+"
		slot[2].text=(str(cd)+" วิ" if cd>0 else d.skills[key].name.left(7)) if key else ""
	if p.note and p.note!=last_note: toast(p.note);last_note=p.note
	radar.queue_redraw()

func navigate(interval=.25):
	if not goal: return Vector2.ZERO
	if goal.begins_with("@") and auto_fight:
		var found=select_near()
		if found:
			goal=found
			route.clear()
	var t=g.entity(goal)
	var npc_target=goal.begins_with("n") or goal=="exit"
	var dest
	if npc_target:
		dest=npc_pos(int(goal.get_slice("_",1))) if goal!="exit" else g.land.exit_at(p.map)
		if goal==g.npc_key(p.map,14) and p.map in [1,2,3]:dest=Vector2(0,2.6)
	elif goal.begins_with("portal"):
		if p.map!=0:goal="";return Vector2.ZERO
		var portal=g.land.areas[0].portals[int(goal.trim_prefix("portal"))]
		dest=Vector2(portal[0],portal[1])
	elif t and t.hp>0 and p.map==t.map: dest=t.pos
	elif goal.begins_with("@"):
		var loc=d.spawn_points[goal.substr(1)]
		dest=Vector2(loc.x,loc.z)
	else: goal="";return Vector2.ZERO
	var reach=d.skills[planned_skill].reach if planned_skill else g.stats(p).reach
	var mindist=1.2 if goal==g.npc_key(p.map,14) and p.map in [1,2,3] else 2.35 if npc_target else max(1.8,reach-1) if auto_fight else 2.0
	if p.pos.distance_to(dest)<mindist and (not auto_fight or not g.safe(p) or t.get("rank",0)<0):
		var old=goal
		goal=""
		if old=="exit" or old.begins_with("portal"): talk()
		elif npc_target: visit(int(old.get_slice("_",1)))
		elif auto_fight and t:
			if p.target!=old:action("target",old)
			if planned_skill:
				action("skill",planned_skill)
				planned_skill=""
			else: action("attack")
		return Vector2.ZERO
	if not route or route.back().distance_to(dest)>2.5:
		route=Array(terrain.route(p.pos,dest))
	# Several 50 ms ticks can share one steering input on a slow client.
	# Brake on the last step so we cannot oscillate across a turn or cut a wall.
	while route and route[0].distance_to(p.pos)<.12:route.pop_front()
	var offset=(route[0] if route else dest)-p.pos
	return (offset/(maxf(.05,interval)*g.movement_speed(p))).limit_length()
