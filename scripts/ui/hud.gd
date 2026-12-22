extends "res://scripts/ui/shell.gd"
var quest_tab=0
var war_button
var arena_stamp=""
var setting_tab=0
var target_bar
var target_mp
var player_btn
var tracker_buttons=[]
var tracker_closed=false
var track_index=0
var buff_icons=[]
var buff_time=-1
var quest_stamp=""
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
	if h<44:
		b.custom_minimum_size.y=0
		b.add_theme_font_size_override("font_size",14)
		for state in ["normal","hover","pressed"]:
			b.get_theme_stylebox(state).set_content_margin_all(1)
	place(b,x,y,w,h)
	return b

func build_hud():
	var width=get_viewport().get_visible_rect().size.x
	tracker_closed=graphics.compact_tracker
	if graphics.bindings:controls=graphics.bindings.duplicate()
	elif p.keys: controls=p.keys.duplicate()
	if controls.get("ค่าพลัง")==KEY_H and controls.get("คอมโบ")==KEY_C:
		controls["ค่าพลัง"]=KEY_C
		controls["คอมโบ"]=KEY_H
	started=g.now
	start_xp=p.xp
	start_gold=p.gold
	var col=column(panel(14,12,316,150,"1c1c1ce5"),2)
	profile=label_ui(col,"",18,GOLD)
	meter.clear()
	for i in 4:
		var bar=ProgressBar.new()
		bar.show_percentage=false
		bar.custom_minimum_size=Vector2(148,13)
		bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background",skin("1c1c1c","",6,0))
		bar.add_theme_stylebox_override("fill",skin(["c92d38","609cd9","56c09f","e4b75f"][i],"",6,0))
		var lane=row(col)
		label_ui(lane,["ชีวิต","เวท","แรง","ค่าฝึก"][i],14,"c2ddea").custom_minimum_size.x=37
		lane.add_child(bar)
		var cap=label_ui(lane,"",13)
		cap.custom_minimum_size.x=78
		cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		meter.append([bar,cap])
	hud_map=label_ui(null,"",17,WHITE)
	hud_map.add_theme_stylebox_override("normal",skin("1c1c1cdd"))
	place(hud_map,-360,16,190,44)
	radar=place(preload("res://scripts/ui/radar.gd").new(),-148,12,132,132)
	radar.game=self
	radar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud_button("ล็อกเป้า",-139,149,115,45,toggle_lock,2)
	hunt_button=hud_button("AUTO: OFF",-139,200,115,45,toggle_hunt,2)
	target=label_ui(null,"",18,GOLD)
	target.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	target.add_theme_stylebox_override("normal",skin("1c1c1cdc","484848"))
	place(target,(width-380)/2,12,380,40)
	target.mouse_filter=Control.MOUSE_FILTER_STOP
	target.gui_input.connect(target_input)
	target_bar=health_bar(width,52,RED)
	target_mp=health_bar(width,75,"285ea8")
	player_btn=hud_button("คำสั่งผู้เล่น  ›",(width-180)/2,99,180,36,open_user,2)
	player_btn.hide()
	track=hud_button("ภารกิจ  −",14,165,190,30,fold_tracker,2)
	hud_button("›",208,165,54,30,cycle_tracker)
	tracker_buttons=[]
	for j in 2:
		var button=hud_button("",14,197+30*j,248,29,follow.bind(j))
		button.clip_text=true
		button.add_theme_font_size_override("font_size",14)
		tracker_buttons.append(button)
	buff_icons=[]
	buff_time=-1
	for i in 18:
		var b=hud_button("",-200-floori(i/5.)*52,72+(i%5)*50,48,47,show_buff.bind(i))
		b.add_theme_font_size_override("font_size",12)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",21)
		for state in ["normal","hover","pressed"]:
			b.get_theme_stylebox(state).set_content_margin_all(1)
		b.hide()
		buff_icons.append(b)
	var h=row(ui)
	ui.remove_child(h)
	place(h,14,260,258,44)
	for key in ["กระเป๋า","ค่าพลัง","สกิล"]: button(h,key,open_panel.bind(key),78)
	war_button=hud_button("ลานกิลวอ",270,208,116,44,open_panel.bind("ลานกิลวอ"),2)
	hud_button("จัดอันดับ",270,260,116,44,open_panel.bind("จัดอันดับและวอ"),1)
	hud_button("แผนที่",14,312,78,44,open_panel.bind("แผนที่"),2)
	hud_button("ภารกิจ",99,312,78,44,open_panel.bind("เควสต์"))
	hud_button("เมนู",184,312,78,44,open_panel.bind("เมนู"))
	if g.gm.get(p.id,false):
		hud_button("GM",270,312,74,44,open_panel.bind("GM"),1)
	elif not online:
		hud_button("GM ทดลอง",270,312,116,44,test_gm,1)
	joy=place(Panel.new(),40,-196,160,160)
	joy.mouse_filter=Control.MOUSE_FILTER_IGNORE
	joy.add_theme_stylebox_override("panel",skin("1c1c1c76","dcf6dca3",80))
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
	var potion=hud_button("ยาแดง",-246,-226,88,48,quick_potion)
	potion.icon=LootPNG.texture_for("hp")
	potion.add_theme_constant_override("icon_max_width",24)
	potion.add_theme_font_size_override("font_size",16)
	hotkeys.clear()
	for i in 5:
		var b=hud_button("",-633+i*75,-104,70,73,quick.bind(i))
		b.set_meta("qa_key","quick_"+str(i+1))
		b.add_theme_stylebox_override("normal",skin("1c1c1cf5","484848",9,0))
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
	aim_label.add_theme_stylebox_override("normal",skin("1c1c1cdc"))
	place(aim_label,-627,-161,358,44)
	notify_area()
	if not online: persist()
	if p.level==1 and p.hp>0 and not p.kills: toast("แตะแผนที่แล้วเลือกเขตล่า หรือกดโจมตีเพื่อออกล่า")

func toggle_hunt():
	if hunt_enabled:
		stop_hunt()
		return
	if p.ticket.get("auto_atk",0)<=g.now:
		toast("ใช้ใบโจมตีออโต้จากร้านยา • ของใช้อื่นๆ")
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
	if p.id!=hunt_player or p.hp<=0 or p.map!=hunt_map or g.safe(p) or p.mount or p.ticket.get("auto_atk",0)<=g.now or p.pos.distance_to(hunt_origin)>40 or axis or (not panel_kind and (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D))):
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
		else: pursue(t.id)
		return
	var v=g.stats(p)
	if p.pos.distance_to(t.pos)>maxf(1.0,v.reach-.2):
		if goal!=t.id: pursue(t.id)
		return
	goal=""
	route.clear()
	if p.cd.get("action",0)>g.now: return
	for key in p.hot:
		if not key or not p.learn.get(key,0) or not key in d.skills: continue
		var skill=d.skills[key]
		if skill.utility or skill.effect in ["blink","thrust","ambush","stun"] or p.cd.get(key,0)>g.now or p.mp<skill.mp or p.fp<skill.fp or p.pos.distance_to(t.pos)>skill.reach: continue
		if not g.learnable(p,skill) or not v.types.any(func(kind):return kind in skill.weapons): continue
		action("auto_hit",key)
		return
	if not p.attack: action("auto_hit")

func pursue(id):
	goal=id
	auto_fight=true
	route.clear()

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
	if p.map==8:
		for id in g.active:
			var u=g.chars[id]
			if u.map!=8 or not g.legal(p,u):continue
			var gap=p.pos.distance_to(u.pos)
			if gap<=40 and gap<best:
				best_id=id
				best=gap
		if best_id:action("target",best_id)
		return best_id
	for t in g.mobs.values():
		if t.map!=p.map or t.hp<=0 or t.rank<0 or not g.owner_can_hit(p,t): continue
		var dist=p.pos.distance_to(t.pos)+max(0,t.level-p.level)*5
		if dist<best: best=dist;best_id=t.id
	if best_id and g.mobs[best_id].pos.distance_to(p.pos)<=40: action("target",best_id)
	return best_id

func fight():
	if hunt_enabled:
		stop_hunt()
		return
	var t=g.entity(p.target)
	if not t or t.hp<=0 or t.map!=p.map or (p.map==8 and not g.legal(p,t)):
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
	if p.map==8:open_panel("จัดอันดับและวอ");return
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
	if key=="จัดอันดับและวอ":action("league","board",0,"")

func refresh_panel():
	if not p or not panel_kind: return
	if panel_kind=="คืนชีพ" and p.hp>0: close_panel();return
	if is_instance_valid(current_scroll): page_scroll=current_scroll.scroll_vertical
	draw_panel(panel_kind)

func draw_panel(key):
	var number_pad=key in ["ปรับเวลตัวละคร","กรอกจำนวน GM"]
	if (number_pad or key in ["GM","ผู้ดูแล"]) and not g.gm.get(p.id,false):return
	if is_instance_valid(holder) and holder.has_method("rebuild") and key==panel_kind:
		holder.rebuild()
		return
	if is_instance_valid(holder):
		ui.remove_child(holder)
		holder.queue_free()
	hide_tip()
	axis=Vector2.ZERO
	panel_kind=key
	if key in ["ร้านค้า","ตีบวก","แลกเปลี่ยน","ค่าพลัง","เปลี่ยนวัย"]:
		current_scroll=null
		holder=preload("res://scripts/ui/services.gd").new()
		ui.add_child(holder)
		holder.setup(self,key)
		if is_instance_valid(notice):ui.move_child(notice,-1)
		return
	if key in ["กระเป๋า","คลัง","สกิล","คอมโบ","GM"]:
		current_scroll=null
		holder=preload("res://scripts/ui/gm_catalog.gd").new() if key=="GM" else preload("res://scripts/ui/loadout.gd").new()
		ui.add_child(holder)
		holder.setup(self,key)
		if is_instance_valid(notice):ui.move_child(notice,-1)
		return
	var size_view=get_viewport().get_visible_rect().size
	var width=548 if number_pad else 814
	var scale_factor=minf(1.55,(size_view.x-32)/814.0) if size_view.y>size_view.x else 1.0
	var max_height=680 if key in ["เควสต์","ตั้งค่า","คำสั่งผู้เล่น","เมนู"] else 1024
	if number_pad:
		max_height=576
		scale_factor=minf(1.95,minf((size_view.x-48)/width,(size_view.y-56)/max_height))
	var height=minf(max_height,(size_view.y-56)/scale_factor)
	holder=panel((size_view.x-width*scale_factor)/2,(size_view.y-height*scale_factor)/2,width,height,"101010fc")
	holder.scale=Vector2.ONE*scale_factor
	var v=column(holder)
	var h=row(v)
	var title=label_ui(h,key,26,GOLD)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if number_pad:
		button(h,"ยกเลิก",open_panel.bind("ผู้ดูแล"),98,3)
	else:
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
	b.icon=LootPNG.texture_for(a.id,a.icon_path)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width",34)
	b.mouse_entered.connect(show_tip.bind(it))
	b.mouse_exited.connect(hide_tip)
	b.button_down.connect(func():next_tip=it;press_time=Time.get_ticks_msec())
	b.button_up.connect(hide_tip)
	return b

func arena_state():
	return str([g.war_phase(),p.map==8,g.war_entry_problem(p),p.side,p.guild])

func hud_refresh():
	hunt_tick()
	if is_instance_valid(war_button):
		var label="ลานกิลวอ • เปิด" if g.war_phase() else "ลานกิลวอ"
		if war_button.text!=label:
			war_button.text=label
			war_button.add_theme_font_size_override("font_size",16 if g.war_phase() else 18)
	if panel_kind in ["ลานกิลวอ","จัดอันดับและวอ"] and arena_stamp!=arena_state():
		refresh_panel()
	if is_instance_valid(hunt_button): hunt_button.text="AUTO: ON" if hunt_enabled else "AUTO: OFF"
	if p.map!=8 and p.hp<=0 and panel_kind!="คืนชีพ": open_panel("คืนชีพ")
	if (p.hp>0 or p.map==8) and panel_kind=="คืนชีพ": close_panel()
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
	hud_map.text=d.maps[p.map].name+"\n"+("เขตปลอดภัย" if g.safe(p) else "เขตปะทะ" if p.pos.x<-28 or p.map>=7 else "เขตเมือง" if g.in_town(p) else "เขตล่าอสูร")
	var t=g.entity(p.target)
	target.visible=t and t.map==p.map
	update_target(t)
	update_tracker()
	if int(g.now)!=buff_time:
		buff_time=int(g.now)
		update_buffs()
	if panel_kind=="เควสต์":
		var mark=str([p.quests,p.get("hunt",{}),p.get("conquests",{}),p.done,p.level])
		if mark!=quest_stamp:
			quest_stamp=mark
			refresh_panel()
	aim_label.text="กำลังเดินทาง…" if goal else "ค่าฝึก %d   •   %d เหรียญ   •   สกิล %d"%[p.xp,p.gold,p.sp]
	if p.map==8:
		var score=g.league.get("results",{}).get(g.war_phase(),{}).get(g.team_of(p),0)
		aim_label.text="%s • %d แต้ม • ธง %s"%[g.team_of(p),score,g.league.get("holder","") if g.league.get("holder","") else "ว่าง"]
		if p.hp<=0:aim_label.text="เกิดใหม่ใน %d วิ"%maxi(0,ceili(p.get("respawn_at",0)-g.now))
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
	if goal.begins_with("!") and p.get("hunt",{}).get("giant","")!=goal.substr(1):goal="";return Vector2.ZERO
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
	elif goal.begins_with("!"):
		var giant=g.mobs.get(goal.substr(1),{})
		dest=giant.pos if giant else p.hunt.home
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
			else: action("auto_hit" if hunt_enabled else "attack")
		return Vector2.ZERO
	if not route or route.back().distance_to(dest)>2.5:
		route=Array(terrain.route(p.pos,dest))
	# Several 50 ms ticks can share one steering input on a slow client.
	# Brake on the last step so we cannot oscillate across a turn or cut a wall.
	while route and route[0].distance_to(p.pos)<.12:route.pop_front()
	var offset=(route[0] if route else dest)-p.pos
	return (offset/(maxf(.05,interval)*g.movement_speed(p))).limit_length()

func health_bar(width,y,col):
	var bar=ProgressBar.new()
	bar.show_percentage=false
	bar.add_theme_stylebox_override("background",skin(SLOT,"",3,0))
	bar.add_theme_stylebox_override("fill",skin(col,"",3,0))
	place(bar,(width-380)/2,y,380,21)
	var count=label_ui(bar,"",14)
	count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	bar.gui_input.connect(target_input)
	bar.hide()
	return bar

func update_target(t):
	target_bar.visible=target.visible
	var user=target.visible and t.id in g.chars and t.id!=p.id
	player_btn.visible=user
	target_mp.visible=user
	if not target.visible:return
	var nameplate="Lv.%d  %s"%[t.level,t.name]
	if user:
		nameplate+="  •  "+d.classes[t.job].name+"  "+["อิสระ","เทพ","มาร"][t.side]+"  "+t.guild
		target.tooltip_text=nameplate
	target.clip_text=true
	target.text=nameplate
	var caps=g.stats(t) if user and "stats" in t else {}
	for bar in [target_bar,target_mp]:
		if not bar.visible:continue
		var k="hp" if bar==target_bar else "mp"
		bar.max_value=t.get("max"+k,caps.get(k,1))
		bar.value=t[k]
		bar.get_child(0).text="%s  %d / %d"%[k.to_upper(),t[k],bar.max_value]

func target_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:open_user()

func open_user():
	if p.target in g.chars and p.target!=p.id:
		selected_user=p.target
		open_panel("คำสั่งผู้เล่น")

func fold_tracker():
	tracker_closed=not tracker_closed
	graphics.compact_tracker=tracker_closed
	graphics.save_choices()
	update_tracker()

func cycle_tracker():
	track_index+=1
	tracker_closed=false
	update_tracker()

func tracked():
	var keys=[]
	var trial=g.required_trial(p)
	if p.invites:keys.append("invite")
	if trial:keys.append(trial)
	elif p.level>=100 and not g.can_change(p):keys.append("age")
	if p.get("hunt",{}):keys.append("hunt")
	for k in p.quests:
		if k not in keys:keys.append(k)
	return keys

func quest_count(k):
	var q=d.quests[k]
	if q.kind=="collect":return mini(q.count,g.available(p,q.target))
	if q.kind=="visit":return int(q.target in p.visited)
	if q.kind=="talk":return q.count
	return p.quests.get(k,0)

func quest_name(k):
	if k=="invite":return "คำเชิญใหม่ • ดูคำเชิญ"
	if k=="age":return "พิชิตบอส  %d/%d"%[d.bosses.size()-g.bosses_left(p).size(),d.bosses.size()]
	if k=="hunt":
		var h=p.hunt
		if h.phase=="offer":return "ล่าพิเศษ • รอรับภารกิจ"
		if h.phase=="giant":return "ราชัน • "+d.services.hunt.labels[h.grade]+"  0/1"
		return "%s %d/%d"%[d.monsters[h.base].name,h.kills,h.need]
	var q=d.quests[k]
	var status="รับเควสต์" if not k in p.quests else "ส่งเควสต์" if quest_count(k)>=q.count else "%d/%d"%[quest_count(k),q.count]
	return status+"  "+q.name

func update_tracker():
	var keys=tracked()
	track_index=track_index%maxi(1,keys.size())
	track.text="ภารกิจ  %d  %s"%[keys.size(),"+" if tracker_closed else "−"]
	for i in tracker_buttons.size():
		var b=tracker_buttons[i]
		b.visible=not tracker_closed and i<keys.size()
		if b.visible:
			var k=keys[(track_index+i)%keys.size()]
			b.text=quest_name(k)
			b.tooltip_text=b.text
			b.add_theme_color_override("font_color",Color("71ce91" if b.text.begins_with("ส่ง") else GOLD if k in g.TRIALS else WHITE))

func follow(i):
	var keys=tracked()
	if i>=keys.size():return
	var k=keys[(track_index+i)%keys.size()]
	if k=="invite":open_panel("สังคม");return
	if k=="age":quest_tab=0;open_panel("เควสต์");return
	if k=="hunt":
		var h=p.hunt
		if h.phase=="offer":quest_tab=2;open_panel("เควสต์")
		elif d.monsters[h.base].map!=p.map:visit(10)
		else:guide("!"+h.giant if h.phase=="giant" else "@"+h.base)
		return
	var q=d.quests[k]
	if k not in p.quests:visit(11)
	elif quest_count(k)>=q.count:visit(0 if k in ["class","advance"] else 1 if k=="side" else 11)
	elif q.target in d.spawn_points and d.spawn_points[q.target].map==p.map:guide("@"+q.target)
	elif q.kind in ["boss","visit","kill","advance","class","side"]:visit(10)
	else:seek_spawn()

func show_buff(i):
	toast(buff_icons[i].tooltip_text)

func update_buffs():
	var effects=[]
	for k in p.buff:
		if not g.buff(p,k):continue
		var title=str(k)
		var note=""
		var icon="orb"
		for skill in d.skills.values():
			if skill.effect==k:
				title=skill.name
				note=skill.description
				icon=skill.get("icon_path","orb").get_file().get_basename()
				break
		if k in ["poison","stun","root","weaken","mark","ice","frost"]:icon="axe"
		if k=="immunity":title="ภูมิคุ้มกัน";note="ป้องกันการควบคุมซ้ำ";icon="shield"
		if k in ["str","sta","dex","int"]:title="ยา "+k.to_upper();note="เพิ่ม %d แต้ม"%ceili(p.level*.2);icon="potion"
		if k in g.EXP_BOOSTS:
			title="กิจกรรม" if k.begins_with("event") else "ค่าฝึก"
			note="EXP ×%s • ใช้เฉพาะตัวคูณสูงสุด"%g.EXP_BOOSTS[k]
			icon="star"
		effects.append([title,p.buff[k],note,icon])
	for k in ["auto_atk","auto_loot"]:
		if p.ticket.get(k,0)>g.now:effects.append([d.items[k].name,p.ticket[k],"อนุญาตให้เปิดใช้งาน",k])
	if p.party in g.groups:
		effects.append(["ปาร์ตี้",0,"โบนัสกลุ่ม EXP +%d%% ก่อนแบ่ง"%mini(10,g.groups[p.party].level),"shield"])
	var bonus=d.growth.bonus[g.natural_age(p)]
	if bonus:effects.append(["อาหารเติบโต",0,"พลังโจมตีอสูร +%.1f%%"%(bonus*100),"food"])
	for i in buff_icons.size():
		var b=buff_icons[i]
		b.visible=i<effects.size()
		if not b.visible:continue
		var data=effects[i]
		var sec=ceili(data[1]-g.now)
		var remaining="%d:%02d"%[floori(sec/60.),sec%60] if data[1] else "คงที่"
		if data[3] in ["auto_atk","auto_loot"]:
			b.icon=LootPNG.texture_for(data[3])
		else:
			var path="res://assets/icons/"+data[3]+".svg"
			if not path in icon_cache:icon_cache[path]=load(path) if ResourceLoader.exists(path) else preload("res://assets/icons/star.svg")
			b.icon=icon_cache[path]
		b.text=remaining
		b.tooltip_text=data[0]+" • "+data[2]+" • "+remaining
