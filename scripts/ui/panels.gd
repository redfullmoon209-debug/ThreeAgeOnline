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

func count_input(h):
	label_ui(h,"จำนวน",17)
	for i in [1,5,10,50]:
		button(h,str(i),func():quantity=i;refresh_panel(),45,2 if quantity==i else 0)

func bag_grid(arr,capacity):
	var grid=GridContainer.new()
	grid.columns=8
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	list.add_child(grid)
	for i in range(maxi(arr.size(),int(capacity))):
		if i<arr.size():
			var it=arr[i]
			var b=item_button(grid,it,choose.bind(it.uid))
			b.custom_minimum_size=Vector2(82,82)
			b.expand_icon=true
			b.add_theme_constant_override("icon_max_width",56)
			var edge=["657b88","657b88","22c55e","a855f7","f97316","ef4444"][int(d.items[it.id].get("rarity",1))]
			if it.lock: edge="e9c16e"
			for state in ["normal","hover","pressed"]:
				var frame=skin("253544" if state!="normal" or selected==it.uid else "121c29",edge,7,4)
				frame.set_border_width_all(2 if selected==it.uid else 1)
				b.add_theme_stylebox_override(state,frame)
			b.tooltip_text=g.label(it)
		else:
			var empty=PanelContainer.new()
			empty.custom_minimum_size=Vector2(82,82)
			empty.add_theme_stylebox_override("panel",skin("101a26","344655",7,4))
			empty.mouse_filter=Control.MOUSE_FILTER_IGNORE
			grid.add_child(empty)

func draw_bag(key):
	var obj=g.by_uid(p.bag,selected)
	var stored=g.by_uid(p.bank,selected)
	if obj or stored:
		var it=obj if obj else stored
		info(g.tooltip(it),GOLD)
		var h=row(list)
		if stored: cmd(h,"ถอน","withdraw",it.uid)
		elif key=="ตีบวก":
			var a=d.items[it.id]
			if "slot" in a and a.slot<10:
				if it.plus<10:
					info("โอกาสสำเร็จ %d%%  •  %d เหรียญ  •  %s"%[d.enhancement.chance[it.plus],d.balance.fee*a.level*(it.plus+1),"หินจันทรา" if a.slot>=6 else "หินสุริยัน"],TEAL)
					cmd(h,"ตีบวก","enhance",it.uid,int(protect),"",1)
					cmd(h,"คราฟต์ระดับถัดไป","craft",it.uid,0,"",1)
					button(h,("ใช้" if protect else "ไม่ใช้")+"ใบกันแตก",func():protect=not protect;refresh_panel(),140)
					if it.plus>=3 and not protect: info("ระวัง! พลาดแล้วอุปกรณ์จะแตก","ff967e")
				cmd(h,"ออฟล่าอสูร","mode",it.uid,1)
				cmd(h,"ออฟประลอง","mode",it.uid,2)
				if a.slot in [0,1,3]:
					h=row(list)
					for i in 6: cmd(h,d.elements.names[i],"element",it.uid,i)
				if a.slot==3:
					h=row(list)
					cmd(h,"เจาะรู","hole",it.uid)
					cmd(h,"ถอดการ์ด","extract",it.uid)
					for i in 4:cmd(h,g.STATS[i],"card",it.uid,i)
		else:
			if key=="คลัง": cmd(h,"ฝาก","deposit",it.uid)
			cmd(h,"ใช้ / สวม","use",it.uid,0,"",2)
			cmd(h,"ปลดล็อก" if it.lock else "ล็อก","lock",it.uid)
			cmd(h,"ขาย %d"%quantity,"sell",it.uid,quantity)
			cmd(h,"แบ่ง","split",it.uid,quantity)
			cmd(h,"ไปช่อง %d"%quantity,"move",it.uid,quantity-1)
			button(h,"ทิ้ง",open_discard.bind(it),68,3)
			var r=row(list)
			count_input(r)
			var dest=entry(r,"เลขช่อง")
			button(r,"ย้าย / รวม",func():action("move",it.uid,dest.text.to_int()-1))
	elif key=="ตีบวก":info("เลือกอุปกรณ์ในกระเป๋า • ถอดชิ้นที่สวมก่อนเสริมพลัง",GOLD)
	if key=="คลัง":
		info("คลังส่วนตัว %d / %d"%[p.bank.size(),d.balance.bank],TEAL)
		bag_grid(p.bank,d.balance.bank)
	info("กระเป๋า %d / %d"%[p.bag.size(),d.balance.bag],TEAL)
	bag_grid(p.bag,d.balance.bag)
	if key!="ตีบวก":
		info("แตะชิ้นที่สวมเพื่อถอด",TEAL)
		var gear_grid=GridContainer.new()
		gear_grid.columns=4
		gear_grid.add_theme_constant_override("h_separation",8)
		gear_grid.add_theme_constant_override("v_separation",8)
		list.add_child(gear_grid)
		for i in range(g.SLOTS.size()):
			var k=str(i)
			var tile=column(gear_grid,3)
			var caption=label_ui(tile,g.SLOTS[i],16,GOLD)
			caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			if p.gear.has(k):
				var it=p.gear[k]
				var b=item_button(tile,it,action.bind("off",k))
				b.custom_minimum_size=Vector2(174,76)
				b.expand_icon=true
				b.add_theme_constant_override("icon_max_width",52)
			else:
				var empty=PanelContainer.new()
				empty.custom_minimum_size=Vector2(174,76)
				empty.add_theme_stylebox_override("panel",skin("101a26","344655",7,4))
				tile.add_child(empty)
				var hint=label_ui(empty,"ว่าง",16,"657b88")
				hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func open_discard(it):
	open_panel("ยืนยันทิ้ง")
	info("ทิ้ง "+g.label(it)+" จำนวน "+str(quantity)+" ชิ้นหรือไม่")
	button(list,"ยืนยัน",func():action("discard",it.uid,quantity);open_panel("กระเป๋า"),0,3)

func draw_shop():
	var shop=d.shops.get(g.npc_key(p.map,npc),{})
	if not shop: return
	info(shop.name+" • "+shop.service,GOLD)
	if npc in [5,7]:
		var tabs=GridContainer.new()
		tabs.columns=3
		list.add_child(tabs)
		for i in ([5,6] if npc==5 else [2,3,4,7]):
			var title=["อาวุธ","ชุดเกราะ","เครื่องประดับ","ยา","อาหาร","ของทั่วไป"][i-2]
			button(tabs,title,func():shop_category=i;selected="";page_scroll=0;draw_panel("ร้านค้า"),245,2 if shop_category==i else 0)
	var h=row(list)
	count_input(h)
	button(h,"ขายของ",open_panel.bind("กระเป๋า"))
	if selected in shop.stock:
		var item=g.stack(selected)
		info(g.tooltip(item))
		cmd(list,"ซื้อ %d ชิ้น • %d เหรียญ"%[quantity,d.items[selected].price*quantity],"buy",selected,quantity,"",1)
	for k in shop.stock:
		var a=d.items[k]
		if npc in [5,7] and a.shop!=shop_category:continue
		if "job" in a and not g.has_job(p,a.job):continue
		var r=row(list)
		item_button(r,g.stack(k),choose.bind(k))
		button(r,"%s   ·   เวล %d   ·   %d เหรียญ"%[a.name,a.level,a.price],choose.bind(k),580)

func draw_stats():
	var v=g.stats(p)
	info("เวล %d  •  %s  •  %s  •  %s  •  เติบโต %d"%[p.level,d.classes[p.job].name,["อิสระ","เทพ","มาร"][p.side],d.growth.names[g.age(p)],p.growth],GOLD)
	info("โจมตี %d–%d   ป้องกัน %d–%d   ชีวิต %d\nคริติคอล %.1f%%   ความเร็วโจมตี %.2f   ความเร็วร่าย %.2f"%[v.lo,v.hi,v.dlo,v.dhi,v.hp,v.crit*100,v.speed,v.cast])
	info("แต้มคงเหลือ %d"%g.points(p),TEAL)
	for i in 4:
		var h=row(list)
		label_ui(h,"%s  %d"%[g.STATS[i],p.stats[i]]).custom_minimum_size.x=205
		for n in [1,5,10,g.points(p)]:
			if n>0 and n<=g.points(p): button(h,"+%d"%n,func():pending_stat=[i,n];refresh_panel(),68)
	if pending_stat[1]:
		button(list,"ยืนยันเพิ่ม %s +%d"%[g.STATS[pending_stat[0]],pending_stat[1]],func():
			var pair=pending_stat
			pending_stat=[0,0]
			action("stat",str(pair[0]),pair[1]),0,1)
	if p.log:
		info("เฉลี่ย %d • สูงสุด %d • คริติคอล %d • ต่อวินาที %d • เวลาสังหาร %.2f วิ"%[p.log.total/p.log.hits,p.log.peak,p.log.crits,p.log.dps,p.log.get("ttk",0)],TEAL)
		info("ดาเมจครั้งล่าสุด %d • ธาตุ ×%.2f • ป้องกัน %d"%[p.log.info.amount,p.log.info.element,p.log.info.def])

func draw_skills():
	info("แต้มสกิล %d • เลือกท่าเพื่อกำหนดช่องลัดและคอมโบ"%p.sp,GOLD)
	if skill_key in d.skills and skill_key in p.learn:
		var s=d.skills[skill_key]
		info(s.name+" • "+s.description+" • "+"/".join(s.weapons))
		info("ระยะ %.1f ม.  •  รอ %.1f วิ  •  พลังเวท %d  •  พลังแรง %d  •  ใช้แล้ว %d ครั้ง"%[s.reach,s.cooldown,s.mp,s.fp,p.master.get(s.id,0)])
		for kind in ["hot","combo"]:
			var r=row(list)
			label_ui(r,"ลัด" if kind=="hot" else "คอมโบ",18).custom_minimum_size.x=78
			for i in (9 if kind=="hot" else 5):
				cmd(r,str(i+1),"bind",s.id,i,kind,2 if p[kind][i]==s.id else 0).custom_minimum_size.x=48
		cmd(list,"ใช้สกิลนี้","skill",s.id)
	var h=row(list)
	for i in 5:
		var key=p.combo[i]
		cmd(h,d.skills[key].name.left(8)+" ×" if key else "ว่าง","bind","",i,"combo").custom_minimum_size.x=135
	for s in d.skills.values():
		if not g.has_job(p,s.job): continue
		var r=row(list)
		var lv=p.learn.get(s.id,0)
		button(r,"%d   %s   %d/20"%[s.level,s.name,lv],func():skill_key=s.id;page_scroll=0;draw_panel(panel_kind),385,2 if lv else 0)
		if g.learnable(p,s):
			cmd(r,"เรียน +1","learn",s.id,1)
			if p.sp>=5:cmd(r,"+5","learn",s.id,5)

func draw_quests():
	for k in d.quests:
		var q=d.quests[k]
		if k in p.done or q.level>p.level: continue
		var h=row(list)
		var b=button(h,q.name+" • "+str(q.level),choose.bind(k),334)
		if k in p.quests: b.text+="  %d/%d"%[p.quests[k],q.count]
		if p.map!=0 and not g.local_quest(q,p.map):button(h,"กลับเมืองหลัก",visit.bind(10))
		elif q.kind in ["side","class","advance"]:button(h,"พบอาจารย์" if q.kind!="side" else "พบผู้พิทักษ์",visit.bind(int(q.kind=="side")))
		elif not g.nearby(p,11):button(h,"พบผู้เฒ่า",visit.bind(11))
		else:cmd(h,"ส่งภารกิจ" if k in p.quests else "รับภารกิจ","quest",k)
		if q.kind in ["kill","boss"] and d.spawn_points[q.target].map==p.map:button(h,"ไปล่า",guide.bind("@"+q.target))
		if selected==k: info(q.story+" • รางวัล %d เหรียญ ค่าฝึก %d"%[q.gold,q.exp],TEAL)

func draw_page(key):
	match key:
		"เมนู":
			links(commands+["บริการ","คอมโบ","สังคม","ร้านส่วนตัว","บันทึก"])
			if p.id in g.gm:button(list,"ผู้ดูแลทดสอบ",open_panel.bind("ผู้ดูแล"))
			button(list,"ออกจากเกม",logout,0,3)
		"บันทึก":
			persist()
			info("ข้อมูลออนไลน์จะถูกบันทึกที่เซิร์ฟเวอร์" if online else "บันทึกโปรไฟล์ในเครื่องแล้ว")
		"กระเป๋า","คลัง","ตีบวก": draw_bag(key)
		"ค่าพลัง":draw_stats()
		"ร้านค้า":draw_shop()
		"สกิล","คอมโบ":draw_skills()
		"เควสต์":draw_quests()
		"แผนที่","บริการ","วาร์ปในเมือง":
			info("%s   •   พิกัด %.0f, %.0f"%[d.maps[p.map].name,p.pos.x,p.pos.y],GOLD)
			if p.map<6:
				var jump=key=="วาร์ปในเมือง"
				info("เลือกปลายทางเพื่อวาร์ปได้ทันที" if jump else "แตะชื่อเพื่อเดินไปหา • เส้นแดงคือเขตปลอดภัย",TEAL)
				var chart=preload("res://scripts/ui/town_chart.gd").new()
				list.add_child(chart)
				chart.setup(self,jump)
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
				if m.id==p.map: continue
				button(list,"%s  •  เวล %d–%d"%[m.name,m.low,m.high],transfer.bind(m.id))
			if p.map<6:
				button(list,"ซื้อตั๋ว",open_panel.bind("ร้านค้า"),0,1)
				button(list,"กลับลานวาร์ปในเมือง",travel.bind(14),0,2)
		"เปลี่ยนอาชีพ":
			info("เวล 15 เลือกสายหลัก • เวล 60 เลือกขั้นสูง")
			for j in d.classes:
				if j.id and j.parent==p.job:cmd(list,j.name+"  •  "+"/".join(j.weapons),"job","",j.id,"",2)
		"เลือกฝ่าย":
			info("เลือกได้ครั้งเดียวหลังเปลี่ยนอาชีพ")
			cmd(list,"ฝ่ายเทพ","side","",1,"",2)
			cmd(list,"ฝ่ายมาร","side","",2,"",3)
		"คืนชีพ":
			info("เสียค่าฝึก %d • รอเพื่อนชุบชีวิตหรือกลับเมือง"%p.loss)
			cmd(list,"กลับเมือง","revive","","0","",1)
		"ตั้งค่า":
			info("เลือกปุ่มที่ต้องการเปลี่ยน จากนั้นกดปุ่มใหม่ • %d เฟรม/วินาที"%Engine.get_frames_per_second())
			for name in controls:button(list,name+"   "+OS.get_keycode_string(controls[name]),func():rebind=name;toast("กดปุ่มใหม่"))
		"ผู้ดูแล":draw_gm()
		"ยืนยันทิ้ง":pass
		_:draw_social(key)

func draw_social(key):
	if not online:info("โหมดในเครื่อง • ต้องเชื่อมต่อเซิร์ฟเวอร์เพื่อเล่นกับผู้อื่น",GOLD)
	var group=g.groups.get(p.party,{})
	var guild=g.guilds.get(p.guild,{})
	var u=g.chars.get(selected_user,{})
	for kind in p.invites:
		var h=row(list)
		label_ui(h,"คำเชิญ "+{"party":"ปาร์ตี้","guild":"กิล","trade":"การค้า","duel":"ประลอง"}[kind])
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
	elif key=="แลกเปลี่ยน":
		var deal=g.trades.get(p.id,{})
		if not deal: return
		for id in deal.users:
			info(g.chars[id].name+" • %d เหรียญ"%deal.offers[id].gold,TEAL)
			for uid in deal.offers[id].items:
				var it=g.by_uid(g.chars[id].bag,uid)
				if it:info(g.tooltip(it)+" ×"+str(it.n))
		var r=row(list)
		var e=entry(r,"เหรียญ")
		button(r,"ใส่เงิน",func():action("money","",e.text.to_int()))
		cmd(r,"ยืนยัน %d/2"%deal.stage,"confirm","",deal.stage,"",1)
		cmd(r,"ยกเลิก","cancel")
		for it in p.bag: cmd(list,g.label(it),"offer",it.uid)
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
			if guild:
				info(p.guild+" • ขั้น %d • เก็บป้อมฝั่งตะวันตกเมืองอัคคี (-110,0) • ผู้ครอง %s"%[guild.level,g.fort.owner],GOLD)
				var h=row(list)
				cmd(h,"บริจาค","donate","",1)
				cmd(h,"ออกจากกิล","leave","guild")
				for it in guild.bank:cmd(list,"ถอน "+g.label(it),"store",it.uid,1)
				if g.nearby(p,13):
					for it in p.bag:cmd(list,"ฝาก "+g.label(it),"store",it.uid)
			else:
				var h=row(list)
				var e=entry(h,"ชื่อกิล")
				button(h,"สร้างกิล",func():action("guild",e.text))
				button(h,"ไปหานายทะเบียน",visit.bind(13))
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
			if id!=p.id:button(list,g.chars[id].name+(" • เพื่อน" if id in p.friends else ""),func():selected_user=id;refresh_panel())

func draw_gm():
	if not p.id in g.gm:return
	info("บัญชีทดสอบแยก • กรอกจำนวนและรหัสก่อนใช้คำสั่ง",GOLD)
	var h=row(list)
	var n=entry(h,"จำนวน",str(gm_n))
	var arg=entry(h,"รหัส หรือพิกัดแกนที่สอง",gm_arg)
	var search=entry(h,"ค้นหาไอเทม",gm_filter)
	button(h,"ค้นหา",func():gm_filter=search.text;refresh_panel())
	var catalog=OptionButton.new()
	catalog.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_child(catalog)
	catalog.add_item("เลือกไอเทมทั้งหมด / ผลค้นหา")
	var keys=d.items.keys()
	keys.sort()
	for k in keys:
		var item=d.items[k]
		if gm_filter and not gm_filter in item.name and not gm_filter in k: continue
		catalog.add_item(item.name+" • เวล "+str(item.level)+" • "+k)
		catalog.set_item_metadata(catalog.item_count-1,k)
	catalog.item_selected.connect(func(idx):
		if idx>0: arg.text=str(catalog.get_item_metadata(idx)))
	button(list,"เรียกไอเทมที่เลือก",func():
		gm_n=n.text.to_int()
		gm_arg=arg.text
		action("gm","item",gm_n,gm_arg))
	var grid=GridContainer.new()
	grid.columns=4
	list.add_child(grid)
	var ops="level gold xp stats clearstats sp skills reskill job side sex age food heal god reset item materials clear gear element plus holes card map pos spawn respawn dummyhp dummydef dummyelement sim rate".split(" ")
	var labels="เวล เงิน ประสบการณ์ แต้ม คืนแต้ม แต้มสกิล ปรับสกิล คืนสกิล อาชีพ ฝ่าย เพศ วัย เติบโต ฟื้นฟู อมตะ เริ่มใหม่ เรียกของ วัตถุดิบ ล้างกระเป๋า ชุด ธาตุ ระดับบวก รู การ์ด แผนที่ พิกัด เรียกอสูร รอบเกิด เลือดหุ่น ป้องกันหุ่น ธาตุหุ่น จำลองดรอป จำลองตีบวก".split(" ")
	for i in ops.size():
		button(grid,labels[i],func():
			gm_n=n.text.to_int()
			gm_arg=arg.text
			action("gm",ops[i],gm_n,gm_arg),176)
	if p.log:info(str(p.log))
	info("รายรับสุทธิต่อชั่วโมง %d • ค่าฝึกต่อชั่วโมง %d"%[(p.gold-start_gold)*3600/max(1,g.now-started),(p.xp-start_xp)*3600/max(1,g.now-started)])
