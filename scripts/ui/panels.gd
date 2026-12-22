extends "res://scripts/ui/hud.gd"

func info(text,col=WHITE):return label_ui(list,text,18,col,true)
func cmd(h,title,op,a="",b=0,c="",style=0):return button(h,title,action.bind(op,a,b,c),0,style)
func links(names):
	var grid=GridContainer.new()
	grid.columns=4
	list.add_child(grid)
	for n in names: button(grid,n,open_panel.bind(n),179,2)

func choose(uid):
	selected=uid
	page_scroll=0
	draw_panel(panel_kind)

func open_discard(it,amount):
	open_panel("ยืนยันทิ้ง")
	info("ทิ้ง "+g.label(it)+" จำนวน "+str(amount)+" ชิ้นหรือไม่")
	button(list,"ยืนยัน",func():action("discard",it.uid,amount);open_panel("กระเป๋า"),0,3)

func trial_panel():
	var key=g.required_trial(p)
	if not key:return
	var q=d.quests[key]
	var role=1 if key=="side" else 0
	var destination=d.spawn_points[q.target].map
	info("เควสต์หลัก Lv.%d • %s   %d/%d"%[q.level,q.name,p.quests.get(key,0),q.count],GOLD)
	info(q.story+" • "+d.maps[destination].name,TEAL)
	if not key in p.quests:
		if p.map!=0:button(list,"กลับเมืองหลักเพื่อรับเควสต์",visit.bind(10))
		elif not g.nearby(p,11):button(list,"ไปหาผู้เฒ่าเพื่อรับเควสต์",visit.bind(11))
		else:cmd(list,"รับเควสต์หลัก","quest",key,0,"",1)
	elif not g.trial_ready(p,key):
		if p.map!=destination:button(list,"ไปประตูวาร์ป • "+d.maps[destination].name,visit.bind(10))
		else:button(list,"นำทางไปล่า • "+d.monsters[q.target].name,guide.bind("@"+q.target),0,1)
	elif p.map!=0:button(list,"กลับเมืองหลักเพื่อส่งเควสต์",visit.bind(10))
	elif not g.nearby(p,role) or panel_kind=="เควสต์":
		button(list,"ส่งเควสต์กับผู้พิทักษ์" if role else "ส่งเควสต์กับอาจารย์",visit.bind(role),0,1)
	info("รางวัล %d เหรียญ • ค่าฝึก %d   |   ผ่านเควสต์หลักก่อนเลื่อนระดับ"%[q.gold,q.exp])

func draw_page(key):
	match key:
		"จัดอันดับและวอ":league_panel()
		"ลานกิลวอ":arena_panel()
		"เมนู":
			button(list,"จัดอันดับและวอ  •  ทุกวัน 20.00 น.",open_panel.bind("จัดอันดับและวอ"),0,1)
			links(commands+["บริการ","คอมโบ","สังคม","ร้านส่วนตัว","ประวัติเทรด","บันทึก"])
			if g.gm.get(p.id,false):
				button(list,"GM • ตารางไอเทม",open_panel.bind("GM"),0,1)
				button(list,"GM • คำสั่งผู้ดูแล",open_panel.bind("ผู้ดูแล"))
				if local_source:button(list,"กลับตัวละครเดิม",exit_test)
			elif not online:button(list,"GM ทดลอง • ใช้สำเนาชั่วคราว แยกเซฟหลัก",test_gm,0,1)
			button(list,"ออกจากเกม",logout,0,3)
		"บันทึก":
			persist()
			info("ข้อมูลออนไลน์จะถูกบันทึกที่เซิร์ฟเวอร์" if online else "บันทึกโปรไฟล์ในเครื่องแล้ว")
		"เควสต์":draw_quests()
		"แผนที่","บริการ","วาร์ปในเมือง":
			info("%s   •   พิกัด %.0f, %.0f"%[d.maps[p.map].name,p.pos.x,p.pos.y],GOLD)
			if p.map<6:
				var jump=key=="วาร์ปในเมือง"
				info("เลือกปลายทางเพื่อวาร์ปได้ทันที" if jump else "แตะชื่อเพื่อเดินไปหา • เส้นแดงคือเขตปลอดภัย",TEAL)
				var chart=preload("res://scripts/ui/town_chart.gd").new()
				list.add_child(chart)
				chart.setup(self,jump)
				if p.map==0 and not jump:
					info("เหนือ • ตีบวกและคราฟต์   ใต้ • ยาและของเริ่มต้น   ออก • คลังและตลาด   ตก • สัตว์และวาร์ป",GOLD)
					if g.nearby(p,9):button(list,"เปิดตลาดผู้เล่น",open_panel.bind("ร้านส่วนตัว"))
					else:button(list,"ไปตลาดผู้เล่นข้างคลัง",visit.bind(9))
				if jump and p.map<4:
					var gates=row(list)
					for index in 4:button(gates,["ประตูใต้","ประตูตะวันออก","ประตูตะวันตก","ประตูเหนือ"][index],use_gate.bind(index),175,1)
				if p.map!=0 and not jump:button(list,"กลับเมืองหลัก • เควสต์ / อาชีพ / ฝ่าย",visit.bind(10),0,1)
			else:button(list,"ทางออก",guide.bind("exit"))
			if key=="แผนที่":
				if p.map not in [4,5]:
					var plan=preload("res://scripts/ui/zone_plan.gd").new()
					list.add_child(plan)
					plan.setup(self)
				if p.map==0:
					var paths=g.land.areas[0].portals
					for i in paths.size():
						var title=d.maps[paths[i][2]].name
						button(list,("ไปประตูเหนือ • " if paths[i][1]<-150 else "ไปแท่นวาร์ป • ")+title,guide.bind("portal"+str(i)))
				info("จุดล่า • เลือกเพื่อเดินไปยังพื้นที่เกิด",TEAL)
				for k in d.spawn_points:
					var loc=d.spawn_points[k]
					if loc.map!=p.map: continue
					var base=loc.get("base",k)
					var t=d.monsters.get(base,d.bosses.get(base))
					if t and (t.rank==0 or t.rank>=3):
						button(list,"%d    %s   •   %.0f ม."%[t.level,t.name,p.pos.distance_to(Vector2(loc.x,loc.z))],guide.bind("@"+k))
		"ประตูปลายทาง":
			var destination=g.land.portal(p.map,p.pos)
			if destination>=0:
				var entry=d.maps[destination]
				info("ปลายทาง • "+entry.name+"   Lv."+str(entry.low),GOLD)
				button(list,"ยืนยันวาร์ป",transfer.bind(destination),0,1)
		"วาร์ป":
			for m in d.maps:
				if m.id==8:
					button(list,"ลานกิลวอ • ศึกสามธง 20:00 น.",open_panel.bind("ลานกิลวอ"),0,1)
					continue
				if m.id==p.map: continue
				button(list,"%s  •  เวล %d–%d"%[m.name,m.low,m.high],transfer.bind(m.id))
			if p.map<6:
				button(list,"ซื้อตั๋ว",open_panel.bind("ร้านค้า"),0,1)
				button(list,"กลับลานวาร์ปในเมือง",travel.bind(14),0,2)
		"เปลี่ยนอาชีพ":
			info("เวล 15 เลือกสายหลัก • เวล 60 เลือกขั้นสูง")
			trial_panel()
			if not (g.trial_ready(p,"class") or g.trial_ready(p,"advance")):return
			for j in d.classes:
				if j.id and j.parent==p.job:cmd(list,j.name+"  •  "+"/".join(j.weapons),"job","",j.id,"",2)
		"เลือกฝ่าย":
			if p.side:
				info("ฝ่าย%s  •  สร้างกิลได้เมื่อถึงเวล %d"%[["","เทพ","มาร"][p.side],g.guild_level_required()],GOLD)
				button(list,"เปิดหน้ากิล",open_panel.bind("กิล"),0,1)
				return
			info("เวล %d เลือกเทพหรือมารได้ครั้งเดียวหลังเปลี่ยนอาชีพ   •   เวล %d สร้างกิลได้"%[d.quests.side.level,g.guild_level_required()])
			trial_panel()
			if not g.trial_ready(p,"side"):return
			cmd(list,"ฝ่ายเทพ","side","",1,"",2)
			cmd(list,"ฝ่ายมาร","side","",2,"",3)
		"คืนชีพ":
			info("เสียค่าฝึก %d • รอเพื่อนชุบชีวิตหรือกลับเมือง"%p.loss)
			cmd(list,"กลับเมือง","revive","","0","",1)
		"ตั้งค่า":draw_settings()
		"คำสั่งผู้เล่น":player_commands()
		"ประวัติเทรด":
			for e in p.get("history",[]):
				info("%s   •   ส่ง %d G   รับ %d G   •   #%s"%[e.partner,e.sent,e.received,e.ref],GOLD)
				for it in e.out:info("− "+g.label(it)+" ×"+str(it.n))
				for it in e["in"]:info("+ "+g.label(it)+" ×"+str(it.n))
			if not p.get("history",[]):info("ยังไม่มีประวัติเทรด")
		"ผู้ดูแล":draw_gm()
		"ปรับเวลตัวละคร","กรอกจำนวน GM":draw_gm_pad(key=="ปรับเวลตัวละคร")
		"ยืนยันทิ้ง":pass
		_:draw_social(key)

func draw_social(key):
	if not online:info("โหมดในเครื่อง • ต้องเชื่อมต่อเซิร์ฟเวอร์เพื่อเล่นกับผู้อื่น",GOLD)
	var group=g.groups.get(p.party,{})
	var guild=g.guilds.get(p.guild,{})
	var u=g.chars.get(selected_user,{})
	for kind in p.invites:
		var h=row(list)
		label_ui(h,"คำเชิญ "+{"friend":"เพิ่มเพื่อน","party":"ปาร์ตี้","guild":"กิล","trade":"การค้า","duel":"ประลอง"}[kind])
		cmd(h,"รับ","accept",kind)
		cmd(h,"ปฏิเสธ","decline",kind)
	if key=="แชท":
		var r=row(list)
		for i in 5:button(r,["ทั่วไป","กระซิบ","กลุ่ม","กิล","ฝ่าย"][i],func():msg_channel=i;refresh_panel(),86,2 if msg_channel==i else 0)
		var h=row(list)
		var msg=entry(h,"ข้อความ")
		button(h,"ส่ง",func():action("chat",msg.text,msg_channel,selected_user),90,2)
		button(h,"อ่านล่าสุด",refresh_panel)
		var messages=g.chat.duplicate()
		messages.reverse()
		for note in messages:
			if note[0]=="system" or p.id in note[3]:info(note[1]+"  "+note[2])
	elif key=="ร้านส่วนตัว":
		if p.id in g.stalls:cmd(list,"ปิดร้าน","close")
		else:
			var e=entry(list,"ราคาต่อกอง")
			for it in p.bag:button(list,g.label(it)+" ×%d"%it.n,func():action("stall",it.uid,e.text.to_int()))
		for id in g.stalls:
			if id!=p.id and id in g.chars:
				var sale=g.stalls[id]
				var it=g.by_uid(g.chars[id].bag,sale.uid)
				if it:
					info(g.tooltip(it))
					cmd(list,"ซื้อยกกอง %d เหรียญ"%sale.price,"purchase",id,sale.price,sale.uid)
	else:
		if key=="กิล":
			button(list,"ลานกิลวอ  •  ศึกสามธง 20:00–20:30 น.",open_panel.bind("ลานกิลวอ"),0,1)
			if guild:
				info(p.guild+" • ขั้น %d • เก็บป้อมฝั่งตะวันตกเมืองอัคคี (-110,0) • ผู้ครอง %s"%[guild.level,g.fort.owner],GOLD)
				var h=row(list)
				cmd(h,"บริจาค","donate","",1)
				cmd(h,"ออกจากกิล","leave","guild")
				for it in guild.bank:cmd(list,"ถอน "+g.label(it),"store",it.uid,1)
				if g.nearby(p,13):
					for it in p.bag:cmd(list,"ฝาก "+g.label(it),"store",it.uid)
			else:
				info("เวล %d  เลือกเทพหรือมารหลังเปลี่ยนอาชีพ     •     เวล %d  สร้างกิล"%[d.quests.side.level,g.guild_level_required()],GOLD)
				info("เวล %d   •   %s   •   นายทะเบียนกิลอยู่ที่เมืองหลัก (42, 14)"%[p.level,["ยังไม่เลือกฝ่าย","ฝ่ายเทพ","ฝ่ายมาร"][p.side]])
				var issue=g.guild_creation_problem(p)
				if issue:info(issue,TEAL)
				var h=row(list)
				if not p.side and p.level>=d.quests.side.level:
					button(h,"ทำเควสต์หลักเพื่อเลือกฝ่าย",open_main_quest,0,1)
				elif p.side and p.level>=g.guild_level_required():
					if not issue:
						var e=entry(h,"ชื่อกิล")
						e.max_length=18
						button(h,"สร้างกิล",func():action("guild",e.text),128,1)
					else:button(h,"ไปหานายทะเบียน",visit.bind(13),0,1)
		if group:
			info("ปาร์ตี้ขั้น %d"%group.level,TEAL)
			var h=row(list)
			cmd(h,"ออกกลุ่ม","leave","party")
			for i in 3:cmd(h,["อิสระ","วนรอบ","สุ่ม"][i],"share","",i,"",2 if i==group.mode else 0)
			for id in group.members:
				if id in g.chars:info(g.chars[id].name+"  เวล %d  ชีวิต %d"%[g.chars[id].level,g.chars[id].hp])
		if u:
			info(u.name,GOLD)
			var h=row(list)
			for k in ["party","guild","trade","duel"]:cmd(h,{"party":"ชวนกลุ่ม","guild":"ชวนกิล","trade":"แลกเปลี่ยน","duel":"ประลอง"}[k],"invite",u.id,0,k)
			cmd(h,"เพื่อน","friend",u.id)
			cmd(h,"เลือกเป้า","target",u.id)
			for k in ["party","guild"]:
				var team=group if k=="party" else guild
				if team and team.leader==p.id and u.id in team.members:
					h=row(list)
					cmd(h,"เตะ","kick",u.id,0,k)
					cmd(h,"มอบหัวหน้า","leader",u.id,0,k)
					if k=="guild":
						for i in 3:cmd(h,"ยศ %d"%(i+1),"rank",u.id,i+1,k)
		for id in g.active:
			if id!=p.id and not g.chars[id].get("bot",false):button(list,g.chars[id].name+(" • เพื่อน" if id in p.friends else ""),func():selected_user=id;refresh_panel())

# Keep the draft separate from the last accepted value across viewport rebuilds.
var gm_draft=""
var gm_replace=false

func open_gm_pad(level:bool):
	gm_draft=str(gm_n) if not level or (gm_n>=1 and gm_n<=100) else ""
	gm_replace=true
	open_panel("ปรับเวลตัวละคร" if level else "กรอกจำนวน GM")

func draw_gm_pad(level:bool):
	var hint="เวลปัจจุบัน %d   •   เลือกได้ 1–100"%p.level if level else "กรอกตัวเลขแล้วเลือกคำสั่งในหน้า GM"
	var status=info(hint,GOLD)
	var line=row(list)
	var field=entry(line,"1–100" if level else "จำนวน",gm_draft)
	field.virtual_keyboard_enabled=false
	field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	field.add_theme_font_size_override("font_size",31)
	field.custom_minimum_size.y=62
	field.text_changed.connect(func(value):
		gm_draft=value
		gm_replace=false
		status.text=hint)
	field.grab_focus()
	if gm_replace:field.select_all()
	else:field.caret_column=field.text.length()
	var press=func(key):
		if not field.is_inside_tree():return
		match key:
			"ล้าง":gm_draft=""
			"ลบ":gm_draft=gm_draft.left(-1)
			"±":gm_draft=gm_draft.trim_prefix("-") if gm_draft.begins_with("-") else "-"+gm_draft
			_:
				if gm_replace:gm_draft=""
				gm_draft+=key
		gm_replace=false
		field.text=gm_draft
		field.caret_column=gm_draft.length()
		status.text=hint
	if not level:button(line,"±",press.bind("±"),80)
	for keys in [["1","2","3"],["4","5","6"],["7","8","9"],["ล้าง","0","ลบ"]]:
		var r=row(list)
		for key in keys:
			var b=button(r,key,press.bind(key),0,0 if key.is_valid_int() else 2)
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y=63
			b.add_theme_font_size_override("font_size",25)
	if level:info("การปรับเวลจะรีเซ็ตค่าฝึกและแต้มที่ลงไว้",TEAL)
	var accept=func():
		if not field.is_inside_tree() or not g.gm.get(p.id,false):return
		var value=gm_draft.to_int()
		if not gm_draft.is_valid_int() or (level and (value<1 or value>100)):
			status.text="กรอกเวล 1–100" if level else "กรอกจำนวนเต็ม"
			gm_replace=true
			field.select_all()
			return
		gm_n=value
		open_panel("ผู้ดูแล")
		if level:action("gm","level",value)
	field.text_submitted.connect(func(_value):accept.call(),CONNECT_DEFERRED)
	var ok=button(list,"ยืนยัน" if level else "ใช้จำนวนนี้",accept,0,1)
	ok.custom_minimum_size.y=61
	ok.add_theme_font_size_override("font_size",22)

func draw_gm():
	if not g.gm.get(p.id,false):return
	button(list,"GM • เปิดตารางไอเทม",open_panel.bind("GM"),0,1)
	var trial=g.required_trial(p)
	if trial:
		cmd(list,"ข้ามเควสต์หลัก • "+d.quests[trial].name,"gm","skip_trial",0,"",1)
		if g.trial_ready(p,trial):button(list,"เลือกฝ่าย" if trial=="side" else "เลือกอาชีพ",visit.bind(1 if trial=="side" else 0))
	var touch=DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	info("เวลปัจจุบัน %d   •   แตะ «เวล» เพื่อกรอก 1–100"%p.level if touch else "กำหนดจำนวนหรือเวล แล้วเลือกคำสั่งด้านล่าง",GOLD)
	var h=row(list)
	var n
	if touch:
		n=button(h,"จำนวน   "+str(gm_n),open_gm_pad.bind(false))
		n.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	else:
		n=entry(h,"จำนวน",str(gm_n))
	var arg=entry(h,"รหัส หรือพิกัดแกนที่สอง",gm_arg)
	arg.text_changed.connect(func(value):gm_arg=value)
	var grid=GridContainer.new()
	grid.columns=4
	list.add_child(grid)
	var ops="level gold xp stats clearstats sp skills reskill job side sex age food heal god reset item materials clear gear element plus holes card map pos spawn respawn dummyhp dummydef dummyelement sim rate".split(" ")
	var labels="เวล เงิน ประสบการณ์ แต้ม คืนแต้ม แต้มสกิล ปรับสกิล คืนสกิล อาชีพ ฝ่าย เพศ วัย เติบโต ฟื้นฟู อมตะ เริ่มใหม่ เรียกของ วัตถุดิบ ล้างกระเป๋า ชุด ธาตุ ระดับบวก รู การ์ด แผนที่ พิกัด เรียกอสูร รอบเกิด เลือดหุ่น ป้องกันหุ่น ธาตุหุ่น จำลองดรอป จำลองตีบวก".split(" ")
	for i in ops.size():
		if touch and ops[i]=="level":
			button(grid,labels[i],open_gm_pad.bind(true),176,1)
			continue
		button(grid,labels[i],func():
			if not touch:gm_n=n.text.to_int()
			gm_arg=arg.text
			action("gm",ops[i],gm_n,gm_arg),176)
	if p.log:info(str(p.log))
	info("รายรับสุทธิต่อชั่วโมง %d • ค่าฝึกต่อชั่วโมง %d"%[(p.gold-start_gold)*3600/max(1,g.now-started),(p.xp-start_xp)*3600/max(1,g.now-started)])

func player_commands():
	var u=g.chars.get(selected_user,{})
	if not u:return
	info(u.name+"  •  Lv."+str(u.level)+"  "+d.classes[u.job].name,GOLD)
	var r=row(list)
	cmd(r,"ลบเพื่อน" if u.id in p.friends else "เพิ่มเพื่อน","friend",u.id)
	for k in ["party","guild","trade","duel"]:cmd(r,{"party":"ชวนปาร์ตี้","guild":"ชวนกิลด์","trade":"ขอเทรด","duel":"ท้าประลอง"}[k],"invite",u.id,0,k)
	r=row(list)
	button(r,"กระซิบ",func():msg_channel=1;open_panel("แชท"))
	cmd(r,"เลิกบล็อก" if u.id in p.get("blocked",[]) else "บล็อก","block",u.id)
	cmd(r,"รายงานผู้เล่น","report",u.id)
	button(r,"เลิกล็อกเป้า",func():lock_target=false;action("clear_target");close_panel())
	info("ข้อมูลอุปกรณ์ • "+u.guild,TEAL)
	for key in u.gear:info(g.SLOTS[int(key)]+"    "+g.label(u.gear[key]))

func tab_bar(names,quest):
	var h=row(list,4)
	for i in names.size():
		var tab=button(h,names[i],change_section.bind(quest,i),0,1 if i==(quest_tab if quest else setting_tab) else 0)
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func change_section(quest,i):
	if quest:quest_tab=i
	else:setting_tab=i
	selected=""
	page_scroll=0
	draw_panel(panel_kind)

func draw_quests():
	tab_bar(["หลัก","รายวัน / เสริม","ล่าพิเศษ","สำเร็จ"],true)
	match quest_tab:
		0:
			if g.required_trial(p):
				info("ล็อก EXP • ยังฟาร์มของและซื้อขายได้",GOLD)
				trial_panel()
			elif p.level>=100:
				var left=g.bosses_left(p)
				info(quest_name("age")+"  •  สะสมตั้งแต่ Lv.100",GOLD)
				if not left:button(list,"เปลี่ยนช่วงวัย",open_panel.bind("เปลี่ยนวัย"),0,1)
				for id in left:
					var unit=d.bosses[id]
					button(list,unit.name+"   •   "+d.maps[unit.map].name,guide.bind("@"+id) if unit.map==p.map else visit.bind(10))
			else:info("ขณะนี้ไม่มีภารกิจหลักที่ต้องทำ")
		1:
			for k in d.quests:
				var q=d.quests[k]
				if k in g.TRIALS or k in p.done or p.level<q.level:continue
				if q.kind=="daily" and p.daily==int((g.now+25200)/86400):continue
				if not k in p.quests and q.kind!="daily" and (p.level-q.level>8 or (p.map!=0 and not g.local_quest(q,p.map))):continue
				var h=row(list)
				button(h,quest_name(k),choose.bind(k),333)
				if not g.nearby(p,11):button(h,"พบผู้เฒ่า",visit.bind(11))
				else:cmd(h,"ส่งภารกิจ" if k in p.quests else "รับภารกิจ","quest",k)
				if q.kind in ["kill","boss"] and d.spawn_points[q.target].map==p.map:button(h,"ไปล่า",guide.bind("@"+q.target))
				if selected==k:info(q.story+" • %d G  /  %d EXP"%[q.gold,0 if g.required_trial(p) else q.exp],TEAL)
		2:
			var hunt=p.get("hunt",{})
			var ticket=g.find_item(p.bag,"hunt")
			if not hunt:
				info("สุ่มชนิดเป้าหมายตามพลังและระดับ • ใช้ 1 สิทธิ์ต่อครั้ง ยกเลิกไม่คืนสิทธิ์")
				if ticket:cmd(list,"ใช้ใบล่า • เหลือ %d / 30"%ticket.get("uses",30),"use",ticket.uid,0,"",1)
				else:button(list,"ไปที่ร้านยา • ของใช้อื่นๆ",visit.bind(5))
			else:
				var unit=d.monsters[hunt.base]
				info("%s • Lv.%d   %d/%d"%[unit.name,unit.level,hunt.kills,hunt.need],GOLD)
				info(d.maps[unit.map].name+" • "+quest_name("hunt"))
				if hunt.phase=="offer":cmd(list,"รับภารกิจ","hunt_accept",hunt.instance,0,"",1)
				else:button(list,"นำทางไปล่า",follow_hunt,0,1)
				cmd(list,"ยกเลิก • ไม่คืนสิทธิ์","hunt_cancel",hunt.instance,0,"",3)
		3:
			info("ภารกิจล่าพิเศษสำเร็จ %d ครั้ง"%p.get("hunts_won",0),GOLD)
			if p.daily>=0:info(d.quests.daily.name+" • สำเร็จแล้ว")
			for k in p.done:
				if k in d.quests:info("✓  "+d.quests[k].name,TEAL)

func follow_hunt():
	var h=p.get("hunt",{})
	if not h:return
	if d.monsters[h.base].map!=p.map:visit(10)
	else:guide("!"+h.giant if h.phase=="giant" else "@"+h.base)

func draw_settings():
	tab_bar(["กราฟิก","เสียง","ควบคุม","ออโต้","ทั่วไป"],false)
	match setting_tab:
		0:display_options(list)
		1:
			for i in 3:
				var r=row(list)
				label_ui(r,["เสียงหลัก","เพลง","เอฟเฟกต์"][i],17).custom_minimum_size.x=130
				var slider=HSlider.new()
				slider.custom_minimum_size=Vector2(440,40)
				slider.value=sound.levels[i]
				r.add_child(slider)
				var l=label_ui(r,"%d%%"%slider.value,17)
				slider.value_changed.connect(func(v):sound.change(i,v);l.text="%d%%"%v)
		2:
			info("เลือกคำสั่งแล้วกดปุ่มใหม่ • เดิน WASD / วิ่ง R",GOLD)
			for name in controls:button(list,name+"   "+OS.get_keycode_string(controls[name]),func():rebind=name;toast("กดปุ่มใหม่"))
		3:
			info("ใช้ยาจากกระเป๋าเมื่อพลังเหลือตามเกณฑ์ • คูลดาวน์ยาร่วม 2 วินาที")
			var cfg=p.get("auto",{})
			for k in ["hp","mp"]:
				var r=row(list)
				label_ui(r,k.to_upper(),18).custom_minimum_size.x=66
				for n in [0,20,30,40,50,60,70,80,90]:
					cmd(r,"ปิด" if not n else "%d%%"%n,"auto",k,n,"",1 if cfg.get(k,0)==n else 0)
			cmd(list,"เก็บของด้วยใบ • "+("เปิด" if cfg.get("loot",1) else "ปิด"),"auto","loot",1-int(bool(cfg.get("loot",1))))
			info("ใบโจมตีและใบเก็บของแยกกัน • สัตว์เก็บของทำงานได้โดยไม่ต้องใช้ใบ")
			for id in ["auto_atk","auto_loot"]:
				info(d.items[id].name+" • เหลือ %d นาที"%ceili(maxf(0,p.ticket.get(id,0)-g.now)/60.))
		4:
			button(list,"ติดตามภารกิจ • "+("ซ่อน" if tracker_closed else "แสดง"),func():fold_tracker();refresh_panel())
			button(list,"บันทึกข้อมูล",open_panel.bind("บันทึก"))
			button(list,"ประวัติเทรด",open_panel.bind("ประวัติเทรด"))

func load_board(mode,human):
	page_scroll=0
	action("league","board",mode,"human" if human else "")

func open_main_quest():
	quest_tab=0
	open_panel("เควสต์")

func travel_arena():
	var leaving=p.map==8
	if not leaving:
		var issue=g.war_entry_problem(p)
		if issue:
			toast(issue)
			return
	goal=""
	route.clear()
	auto_fight=false
	planned_skill=""
	action("league","leave" if leaving else "join")
	if online or (p.map==8)!=leaving:close_panel()

func arena_panel():
	arena_stamp=arena_state()
	var phase=g.war_phase()
	info("ลานศึกสามธง   •   200 ม.   •   ทุกวันตามเวลาไทย",GOLD)
	info("20:00–20:10     เทพ–มาร     •     เลือกฝ่ายแล้ว",TEAL if phase==1 else WHITE)
	info("20:10–20:30     กิลวอชิงธง     •     ต้องมีกิล",TEAL if phase==2 else WHITE)
	info("ฝ่าย  %s     •     กิล  %s"%[["ยังไม่เลือก","เทพ","มาร"][p.side],p.guild if p.guild else "ยังไม่มี"])
	if p.map==8:
		button(list,"ออกจากลาน",travel_arena,0,3)
	else:
		var issue=g.war_entry_problem(p)
		if issue:info(issue,GOLD)
		var enter=button(list,["ลานปิด","เข้าศึกเทพ–มาร","เข้ากิลวอชิงธง"][phase],travel_arena,0,1 if not issue else 0)
		enter.disabled=not issue.is_empty()
		if not p.side and p.level>=d.quests.side.level:
			button(list,"ทำเควสต์หลักเพื่อเลือกฝ่าย",open_main_quest)
	info("เข้าจากเขตปลอดภัยด้วยตัวละครปกติ   •   ยึดวงทองกลางลานเพื่อทำคะแนน")
	var links_row=row(list)
	button(links_row,"เปิดหน้ากิล",open_panel.bind("กิล"),210,2)
	button(links_row,"ดูอันดับและคะแนนวอ",open_panel.bind("จัดอันดับและวอ"),265)

func league_panel():
	arena_stamp=arena_state()
	var phase=g.war_phase()
	var board=g.standings
	var mode=board.get("mode",0)
	var human=board.get("human",false)
	info(("เซิร์ฟเวอร์ออนไลน์" if online else "เซฟในเครื่อง • จำลองเมื่อเปิดเล่น")+"   /   ลานศึกสามธง 200 ม.   /   บอท 99 ตัว • 3 กิลด์",GOLD)
	info("เวลาไทยทุกวัน   20.00–20.10 เทพ–มาร   •   20.10–20.30 กิลด์ชิงธง")
	info("โค่นคู่ต่อสู้ +5 แต้มต่อคนต่อนาที • ครองวงทองฝ่ายเดียว +1 ทุก 5 วิ • เกิดใหม่ 6 วิ",TEAL)
	var top=row(list)
	if p.map==8:button(top,"ออกจากลาน",travel_arena,0,3)
	elif phase:button(top,"เข้าลานจากเขตปลอดภัย",travel_arena,0,1)
	else:button(top,"ลานกิลวอ • ดูเงื่อนไข",open_panel.bind("ลานกิลวอ"),0,2)
	button(top,"อัปเดตผล",load_board.bind(mode,human),138)
	cmd(top,"รับรางวัล","league","claim",0,"",2)
	var results=g.league.get("results",{})
	for k in [1,2]:
		var points=results.get(k,{})
		if points:
			var names=points.keys()
			names.sort_custom(func(a,b):return points[a]>points[b])
			var line=[]
			for team in names.slice(0,5):line.append("%s %d"%[team,points[team]])
			info(("กำลังแข่ง" if phase==k else "ผลล่าสุด")+" • "+("ฝ่าย  " if k==1 else "กิลด์  ")+"   /   ".join(line),GOLD)
	var daily=p.get("day_count",0) if p.get("hunt_day",-1)==g.thai_day() else 0
	var week=p.get("week_count",0) if p.get("hunt_week",-1)==g.season_week() else 0
	info("ล่าวันนี้ %d/30 • 500 เหรียญ %s    สัปดาห์นี้ %d/300 • 3,000 เหรียญ %s"%[daily,"✓" if p.get("paid_day",-1)==g.thai_day() else "",week,"✓" if p.get("paid_week",-1)==g.season_week() else ""])
	info("ซีซันจบวันจันทร์ 00.00 น. • แต้มวอ 100 อันดับแรก 1,000–10,000 เหรียญ • รอรับ %d"%p.get("purse",0),GOLD)
	var tabs=GridContainer.new()
	tabs.columns=6
	list.add_child(tabs)
	for i in g.TITLES.size():button(tabs,g.TITLES[i],load_board.bind(i,human),115,1 if i==mode and board else 0)
	button(tabs,"รวม AI" if human else "เฉพาะคน",load_board.bind(mode,not human),115,2)
	if not board:
		info("เลือกหมวดด้านบนเพื่อดู 100 อันดับแรก รวมผู้เล่นและ AI",TEAL)
		return
	info("%s   /   %s   /   อันดับฉัน %s   /   ทั้งหมด %d"%[g.TITLES[mode],"เฉพาะผู้เล่น" if human else "รวม AI",str(board.place) if board.place else "–",board.total],GOLD)
	if mode==10:info("รวมค่าตีบวกของอุปกรณ์ที่สวมใส่ • ขั้นแสดงความหายากของอาวุธ")
	if mode in [6,7]:info("รวมคะแนนซีซันตามสังกัดปัจจุบัน • ผลศึกแต่ละรอบอยู่ด้านบน")
	if not board.rows:info("ยังไม่มีผู้เข้าเกณฑ์")
	for i in board.rows.size():
		var entry=board.rows[i]
		var line=row(list)
		var ink=TEAL if i+1==board.place else GOLD if i<3 else WHITE
		var values=[str(i+1),entry[2],entry[3],entry[4],entry[5]]
		for j in 5:
			var cell=label_ui(line,values[j],16,ink)
			cell.custom_minimum_size.x=[42,164,140,144,198][j]
			cell.clip_text=true
			cell.tooltip_text=values[j]
