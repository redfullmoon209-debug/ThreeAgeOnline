extends Control
const EquipmentCompare=preload("res://scripts/ui/equipment_compare.gd")
const BagPNG=preload("res://loot/drop.gd")
# The project stretches a minimum 1152 x 648 canvas in landscape.
const VerticalScroll=preload("res://scripts/ui/vertical_scroll.gd")
const Art=preload("res://scripts/ui/slot_art.gd")
const Portrait=preload("res://scripts/ui/portrait.gd")
const Sparks=preload("res://scripts/character/sparks.gd")
const SIZE=Vector2(1104,612)
const GOLD="f3d599"
const TEXT="ffffff"
const MINT="82e8cb"
const SUB="a6bfc6"
const RARITY=["484848","dbe4e6","55d98d","c78aff","ff9942","ff5356"]
const SLOT_ICONS=["sword","shield","helm","shirt","glove","boot","neck","ring","ring","ear","helm","shirt","glove","boot","ear"]
const TINT={"hp":"f44262","mp":"4396ff","fp":"60df86","sun":"f6a43b","moon":"99cdff","safe":"ffe59b"}
const PAGE_SIZE=40
var host
var g
var d
var p
var kind
var surface
var body
var stage
var skills=false
var fashion=false
var bank=false
var bag_scroll
var page=0
var selected=""
var selected_slot=""
var quantity=1
var swapping=false
var category=0
var skill_id=""
var clearing=false

func setup(owner_ui,key):
	host=owner_ui
	g=host.g
	d=g.d
	kind=key
	skills=key in ["สกิล","คอมโบ"]
	bank=key=="คลัง"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade=ColorRect.new()
	shade.color=Color("1c1c1c9e")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface=Control.new()
	at(self,surface,(size.x-SIZE.x)/2,(size.y-SIZE.y)/2,SIZE.x,SIZE.y)
	body=surface
	var outer=block(0,0,SIZE.x,SIZE.y,"101010","484848",18)
	var box=outer.get_theme_stylebox("panel")
	box.shadow_size=15
	box.shadow_color=Color("020d19a8")
	block(5,5,SIZE.x-10,SIZE.y-10,"1c1c1c","484848",14)
	block(16,65,403,530,"1c1c1c","484848",12)
	block(429,65,659,530,"1c1c1c","484848",12)
	stage=Portrait.new()
	if skills:at(surface,stage,28,77,379,204)
	else:at(surface,stage,105,160,226,260)
	stage.setup(host,skills)
	rebuild()

func at(parent,node,x,y,w,h):
	parent.add_child(node)
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)
	return node

func block(x,y,w,h,bg,edge="",r=8):
	var node=Panel.new()
	node.mouse_filter=MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel",host.skin(bg,edge,r,0))
	return at(body,node,x,y,w,h)

func caption(value,x,y,w,h,sz=17,col=TEXT,align=HORIZONTAL_ALIGNMENT_LEFT,wrap=false):
	var l=host.label_ui(null,value,sz,col,wrap)
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return at(body,l,x,y,w,h)

func centre(value,x,y,w,h,sz=17,col=TEXT):
	return caption(value,x,y,w,h,sz,col,HORIZONTAL_ALIGNMENT_CENTER)

func control(text,x,y,w,h,fn,mode=0,sz=17):
	var b=host.button(null,text,fn)
	b.custom_minimum_size=Vector2.ZERO
	b.clip_text=true
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",sz)
	var bg=[host.SLOT,host.RED,"962632","57212a",host.SURFACE][mode]
	var border=[host.LINE,host.RED,"ed3949","a15d60",host.LINE][mode]
	var fg=SUB if mode==4 else TEXT
	for state in ["normal","hover","pressed","disabled","focus"]:
		var active=state in ["hover","pressed","focus"]
		var fill=Color(bg).lightened(.12) if active else Color(bg)
		b.add_theme_stylebox_override(state,host.skin(fill,GOLD if active else border,7,0))
		if state!="normal":b.add_theme_color_override("font_"+state+"_color",Color(fg))
	b.add_theme_color_override("font_color",Color(fg))
	return at(body,b,x,y,w,h)

func disable(b,disabled):
	b.disabled=disabled
	if disabled:
		b.modulate.a=.38
		b.mouse_default_cursor_shape=CURSOR_ARROW

func tile(x,y,w,edge,chosen,fn,qa=""):
	var b=control("",x,y,w,w,fn,4)
	if qa:b.set_meta("qa_key",qa)
	for state in ["normal","hover","pressed","focus"]:
		var lit=chosen or state!="normal"
		var box=host.skin("65242a" if lit else host.SLOT,GOLD if lit else edge,8,0)
		box.set_border_width_all(2 if lit else 1)
		if lit or edge in RARITY.slice(2):
			box.shadow_color=Color(GOLD if lit else edge,.33)
			box.shadow_size=4
		b.add_theme_stylebox_override(state,box)
	return b

func artwork(b,key,col,texture=null):
	var art=Art.new()
	at(b,art,0,0,b.size.x,b.size.y)
	art.configure(key,col,texture)
	return art

func badge(b,value,x,y,w,col=TEXT):
	var l=host.label_ui(null,value,14,col)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal",host.skin("1c1c1ce6","",4,0))
	return at(b,l,x,y,w,20)

func rebuild():
	if body!=surface:
		surface.remove_child(body)
		body.queue_free()
	body=at(surface,Control.new(),0,0,SIZE.x,SIZE.y)
	body.mouse_filter=MOUSE_FILTER_IGNORE
	host.hide_tip()
	p=host.p
	stage.refresh()
	var title="สกิลและคอมโบ" if skills else "คลังส่วนตัว" if kind=="คลัง" else "กระเป๋า"
	caption(title,28,10,240,46,26,GOLD)
	caption("Lv. %d   %s    ·    %s"%[p.level,p.name,d.classes[p.job].name],264,14,408,38,18,TEXT)
	caption("%d เหรียญ"%p.gold,668,14,180,38,18,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	control("กระเป๋า" if skills else "สกิล",866,13,94,40,host.open_panel.bind("กระเป๋า" if skills else "สกิล"))
	control("ปิด",971,13,106,40,host.close_panel,3)
	if skills:draw_skills()
	else:draw_inventory()
	if size.y>size.x and not skills:portrait_inventory()

func portrait_inventory():
	# Re-flow the two panes without changing their independent hit targets.
	var span=684.0
	var ratio=minf(size.x/span,size.y/1150.0)*.97
	surface.size=Vector2(span,1150)
	surface.scale=Vector2.ONE*ratio
	surface.position=(size-surface.size*ratio)*.5
	for frame in surface.get_children():
		if frame is Panel:
			surface.remove_child(frame)
			frame.queue_free()
	stage.position=Vector2(230,160)
	body.size=surface.size
	for node in body.get_children():
		if node.position.y<65:
			if node.position.x>=970:node.position.x=564
			elif node.position.x>=865:node.position.x=460
			elif node.position.x>=668:node.position.x=275
			elif node.position.x>=264:node.hide()
		elif node.position.x>427:node.position+=Vector2(-419,538)
		else:node.position.x+=125
	for rect in [Rect2(0,0,684,1150),Rect2(10,65,664,530),Rect2(10,603,664,530)]:
		var frame=block(rect.position.x,rect.position.y,rect.size.x,rect.size.y,host.SURFACE,host.LINE)
		frame.reparent(surface,false)
		surface.move_child(frame,0)

func icon_texture(path):
	if not path in host.icon_cache:host.icon_cache[path]=load(path)
	return host.icon_cache[path]

func item_tile(it,x,y,w,slot=""):
	var a=d.items[it.id]
	var rank=int(a.get("rarity",0))
	var mark=selected==it.uid
	var b=tile(x,y,w,RARITY[rank],mark,choose_item.bind(it.uid,slot),"gear_"+slot if slot else "")
	var key="potion" if "restore" in a else "crystal" if it.id in ["sun","moon"] else "item"
	var art=artwork(b,key,TINT.get(it.id,RARITY[rank]),BagPNG.texture_for(it.id,a.icon_path))
	art.locked=it.lock
	if rank==5:art.glint()
	if it.n>1 or it.plus:
		var value="×%d"%it.n if it.n>1 else "+%d"%it.plus
		var width=maxi(value.length()*9+6,23)
		badge(b,value,w-width-2,w-21,width,GOLD if it.plus else TEXT)
		if not slot and it.plus:b.set_meta("qa_key",value)
	if not slot and not b.has_meta("qa_key"):b.set_meta("qa_key","item_"+it.id+"_"+it.uid)
	b.tooltip_text=g.tooltip(it)
	if not slot and not bank:
		b.set_drag_forwarding(start_drag.bind(it),can_drop,drop_item.bind(it.uid))
	b.button_down.connect(func():host.next_tip=it;host.press_time=Time.get_ticks_msec())
	b.button_up.connect(host.hide_tip)
	return b

func start_drag(_pos,it):
	if it.lock:return null
	var ghost=TextureRect.new()
	ghost.texture=BagPNG.texture_for(it.id,d.items[it.id].icon_path)
	ghost.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	ghost.custom_minimum_size=Vector2(46,46)
	set_drag_preview(ghost)
	return it.uid

func can_drop(_pos,uid):
	return uid is String and not g.by_uid(host.p.bag,uid).is_empty()

func drop_item(_pos,uid,dest):
	var target=g.by_uid(host.p.bag,dest)
	if target and uid!=dest:host.action("bag_move",uid,host.p.bag.find(target))

func choose_item(uid,slot):
	if swapping and not slot and uid!=selected:
		var dest=g.by_uid(p.bag,uid)
		if dest:
			swapping=false
			host.action("bag_move",selected,p.bag.find(dest))
			return
	var previous_slot=int(selected_slot) if selected_slot else -1
	swapping=false
	selected=uid
	selected_slot=slot
	quantity=1
	rebuild()
	if not bank and not slot:
		var it=g.by_uid(p.bag,uid)
		if it and "slot" in d.items[it.id]:compare_item(it,previous_slot)

func compare_item(it,requested=-1):
	if is_instance_valid(bag_scroll):bag_scroll.set_process_input(false)
	host.hide_tip()
	var overlay=EquipmentCompare.new()
	body.add_child(overlay)
	overlay.setup(self,it,requested)

func reset_item():
	selected=""
	selected_slot=""
	quantity=1
	swapping=false

func equipment_tab(value):
	fashion=value
	reset_item()
	rebuild()

func gear_slot(index,x,y):
	var key=str(index)
	var title=g.SLOTS[index].trim_prefix("แฟชั่น")
	centre(title,x-12,y,84,23,15,GOLD if p.gear.has(key) else SUB)
	if key in p.gear:item_tile(p.gear[key],x,y+24,59,key)
	else:
		var holder=block(x,y+24,59,59,"1c1c1c","484848")
		var art=artwork(holder,"empty",SUB,icon_texture("res://assets/icons/"+SLOT_ICONS[index]+".svg"))
		art.modulate=Color("aec4c9",.33)

func draw_gear():
	control("อุปกรณ์",30,78,183,39,equipment_tab.bind(false),2 if not fashion else 4)
	control("แฟชั่น",221,78,184,39,equipment_tab.bind(true),2 if fashion else 4)
	var slots=[10,11,12,13] if fashion else [0,1,4,2,3,5]
	var rows=slots.size()/2
	for i in slots.size():
		gear_slot(slots[i],41 if i<rows else 335,124+(i%rows)*84)
	control(d.growth.names[g.age(p)]+"  ›",116,124,202,35,host.open_panel.bind("เปลี่ยนวัย"),2)
	centre("ลากเพื่อหมุน",116,416,202,26,15,SUB)
	if not fashion:
		var extras=[7,9,6,14,8]
		for j in 5:
			var key=str(extras[j])
			var x=48+73*j
			centre(["แหวน","ต่างหู","สร้อย","ต่างหู","แหวน"][j],x-6,444,62,27,14,SUB)
			if key in p.gear:item_tile(p.gear[key],x,473,49,key)
			else:
				var holder=block(x,473,49,49,host.SLOT,host.LINE)
				artwork(holder,"empty",SUB,icon_texture("res://assets/icons/"+SLOT_ICONS[extras[j]]+".svg")).modulate.a=.35
	var stats=g.stats(p)
	block(29,550,377,34,"1c1c1c")
	centre("โจมตี %d    ·    ป้องกัน %d    ·    HP %d"%[stats.hi,stats.dhi,stats.hp],30,551,375,32,15,TEXT)

func page_to(index):
	page=index
	if not swapping:reset_item()
	rebuild()

func switch_bank():
	bank=not bank
	page=0
	reset_item()
	rebuild()

func page_area(rect,index,total,change,drag_items=false):
	if total<=1:return
	var area=at(body,Control.new(),rect.position.x,rect.position.y,rect.size.x,rect.size.y)
	var input=VerticalScroll.new()
	input.pages(area,index,total,change,drag_items)
	input.swipe_started.connect(host.hide_tip)
	return input

func draw_inventory():
	draw_gear()
	var arr=p.bank if bank else p.bag
	var cap=d.balance.bank if bank else g.capacity(p)
	var pages=ceili(float(cap)/PAGE_SIZE)
	page=clampi(page,0,pages-1)
	caption(("คลัง" if bank else "สัมภาระ")+"   %d / %d"%[arr.size(),cap],447,77,206,40,19,MINT)
	if kind=="คลัง":control("ดูกระเป๋า" if bank else "ดูคลัง",654,78,116,38,switch_bank,2)
	else:control("จัดเรียง",654,78,116,38,sort_bag)
	disable(control("‹",801,78,53,38,page_to.bind(page-1),0,24),page==0)
	centre("หน้า %d / %d"%[page+1,pages],859,78,149,38,17,TEXT)
	disable(control("›",1014,78,57,38,page_to.bind(page+1),0,24),page+1>=pages)
	bag_scroll=page_area(Rect2(444,125,630,258),page,pages,page_to,not bank)
	for i in PAGE_SIZE:
		var index=page*PAGE_SIZE+i
		var x=446+i%10*63
		var y=129+floori(i/10.0)*63
		if index>=cap:continue
		if index<arr.size():item_tile(arr[index],x,y,57)
		else:
			var empty=block(x,y,57,57,host.SLOT,host.LINE,7)
			if not bank:
				empty.mouse_filter=MOUSE_FILTER_STOP
				empty.set_drag_forwarding(Callable(),can_drop,func(_pos,uid):host.action("bag_move",uid,p.bag.size()-1))
	block(444,388,629,193,"1c1c1c","484848",10)
	var it=g.by_uid(arr,selected) if not selected_slot else p.gear.get(selected_slot,{})
	if not it or it.uid!=selected:
		reset_item()
		centre("เลือกไอเทมเพื่อดูรายละเอียด",453,407,609,58,19,SUB)
		if kind=="คลัง" and p.map==0 and g.nearby(p,9):control("ตลาดผู้เล่น",526,485,221,52,host.open_panel.bind("ร้านส่วนตัว"),1)
		else:control("ร้านค้า",526,485,221,52,host.visit.bind(7),1)
		if kind=="คลัง":
			control("ดูกระเป๋า" if bank else "ดูคลัง",762,485,221,52,switch_bank,2)
		else:control("คลังส่วนตัว",762,485,221,52,host.visit.bind(9),2)
		return
	var a=d.items[it.id]
	caption(g.label(it),459,394,448,34,20,GOLD)
	if "slot" in a and not bank and not selected_slot:
		control("เปรียบเทียบ",915,396,143,34,compare_item.bind(it))
	else:
		control("รายละเอียด",915,396,143,34,show_details.bind(it))
	var detail=g.tooltip(it).split("\n")
	detail.remove_at(0)
	var summary="   ·   ".join(detail)
	var l=caption(summary,459,432,599,45,15,SUB,HORIZONTAL_ALIGNMENT_LEFT,true)
	l.max_lines_visible=2
	if selected_slot:
		control("ถอดอุปกรณ์",459,504,225,50,host.action.bind("off",selected_slot),1)
		return
	if bank:
		control("ถอนเข้ากระเป๋า",459,504,225,50,host.action.bind("withdraw",it.uid),1)
		return
	if swapping:
		caption("เลือกช่องที่มีของเพื่อสลับหรือรวมกอง",459,491,446,47,18,MINT)
		control("ยกเลิก",917,491,141,47,toggle_move)
		return
	quantity=clampi(quantity,1,it.n)
	var blocked=it.lock or it.id in [p.mount,p.pet]
	var verb="สวมใส่" if "slot" in a else "ใช้ไอเทม"
	disable(control(verb,459,482,138,42,use_selected.bind(it),1),it.lock and not "slot" in a)
	control("ปลดล็อก" if it.lock else "ล็อก",605,482,107,42,host.action.bind("lock",it.uid))
	disable(control("ย้าย / รวม",720,482,117,42,toggle_move),blocked)
	disable(control("ขาย %d"%quantity,845,482,109,42,host.action.bind("sell",it.uid,quantity)),blocked)
	disable(control("ทิ้ง",962,482,96,42,discard.bind(it),3),blocked)
	caption("จำนวน",459,532,65,38,16,SUB)
	for i in 4:
		var n=[1,5,10,50][i]
		disable(control(str(n),524+53*i,531,47,39,set_quantity.bind(n),2 if n==quantity else 4),n>it.n)
	disable(control("แบ่งกอง",744,531,108,39,host.action.bind("split",it.uid,quantity)),blocked or quantity>=it.n)
	if kind=="คลัง":disable(control("ฝากเข้าคลัง",861,531,197,39,host.action.bind("deposit",it.uid),2),blocked)
	else:control("ร้านค้า",861,531,197,39,host.visit.bind(7),2)

func use_selected(it):
	host.action("use",it.uid)
	if it.id=="hunt":
		host.quest_tab=2
		host.open_panel("เควสต์")

func set_quantity(n):
	quantity=n
	rebuild()

func toggle_move():
	swapping=not swapping
	rebuild()

func sort_bag():
	reset_item()
	page=0
	host.action("sort_bag")

func discard(it):
	host.open_discard(it,quantity)

func show_details(it):
	# A detail sheet covers the bag until rebuild() closes it.
	if is_instance_valid(bag_scroll):bag_scroll.set_process_input(false)
	var overlay=ColorRect.new()
	overlay.color=Color("1c1c1cde")
	at(body,overlay,0,0,body.size.x,body.size.y)
	var original=body
	body=at(overlay,Control.new(),(body.size.x-SIZE.x)/2,(body.size.y-SIZE.y)/2,SIZE.x,SIZE.y)
	block(265,26,574,560,"1c1c1c","b39a6b",14)
	var scroll=ScrollContainer.new()
	VerticalScroll.new().watch(scroll)
	at(body,scroll,285,46,534,458)
	var detail=host.label_ui(scroll,g.tooltip(it),19,TEXT,true)
	detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	control("กลับ",362,519,380,48,rebuild,2)
	body=original

func skill_group(s):
	return 3 if s.utility else 2 if s.targets>1 else 1

func filter_skills(index):
	category=index
	clearing=false
	rebuild()

func select_skill(id):
	skill_id=id
	clearing=false
	rebuild()
	stage.play(d.skills[id])

func skill_picture(b,s):
	var tone=Sparks.tint(s.effect)
	var art=artwork(b,s.effect,tone)
	if not g.learnable(p,s):
		art.modulate.a=.48
		art.locked=true
	b.tooltip_text="%s  •  Lv. %d\n%s"%[s.name,s.level,s.description]

func draw_skills():
	var available=[]
	var counts=[0,0,0,0]
	for s in d.skills.values():
		if not g.has_job(p,s.job):continue
		var group=skill_group(s)
		counts[0]+=1
		counts[group]+=1
		if category==0 or group==category:available.append(s.id)
	if available.is_empty():
		if category==0:return
		category=0
		draw_skills()
		return
	if skill_id not in available:skill_id=available[0]
	var current=d.skills[skill_id]
	var learned=p.learn.get(skill_id,0)
	caption("วิชา"+d.classes[p.job].name,447,74,418,40,21,GOLD)
	caption("แต้มสกิล   %d"%p.sp,873,74,195,40,19,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 4:
		var title=["ทั้งหมด","เป้าเดี่ยว","โจมตีหมู่","เสริมพลัง"][i]
		disable(control(title+"  "+str(counts[i]),447+i*158,118,151,38,filter_skills.bind(i),2 if category==i else 4),not counts[i])
	for i in available.size():
		var s=d.skills[available[i]]
		var rank=p.learn.get(s.id,0)
		var x=447+105*(i%6)
		var y=166+floori(i/6.0)*91
		var b=tile(x+21,y,60,MINT if rank else "405563",skill_id==s.id,select_skill.bind(s.id),"skill_"+s.id)
		skill_picture(b,s)
		badge(b,str(rank) if rank else "Lv.%d"%s.level,30 if rank else 12,40,28 if rank else 46,MINT if rank else GOLD)
		centre(s.name,x,y+60,102,26,14,GOLD if skill_id==s.id else TEXT)
	block(446,350,624,1,"355767","",0)
	caption("ช่องลัด",447,356,160,37,18,GOLD)
	caption("แตะช่องเพื่อล้าง" if clearing else "แตะช่องเพื่อติดตั้งท่าที่เลือก" if learned else "เรียนสกิลก่อนติดตั้ง",601,356,470,37,16,SUB,HORIZONTAL_ALIGNMENT_RIGHT)
	bindings("hot",398,69)
	caption("คอมโบ",447,462,170,35,18,GOLD)
	bindings("combo",502,69)
	control("เสร็จแล้ว" if clearing else "ล้างทีละช่อง",804,503,128,55,toggle_clear,2 if clearing else 0)
	disable(control("ใช้คอมโบ",940,503,128,55,cast_combo,1),not p.combo.any(func(id):return id!=""))
	centre(current.name,28,284,379,37,22,GOLD)
	centre("ระดับ %d / %d   ·   ต้องการ Lv. %d"%[learned,current.max_level,current.level],29,321,377,28,17,MINT if g.learnable(p,current) else "ffaf87")
	var desc=caption(current.description,33,353,370,54,17,TEXT,HORIZONTAL_ALIGNMENT_CENTER,true)
	desc.max_lines_visible=2
	centre("ระยะ %.1f ม.   ·   คูลดาวน์ %.1f วิ   ·   %d เป้า"%[current.reach,current.cooldown,current.targets],28,409,379,28,16,SUB)
	centre("MP %d   ·   FP %d   ·   ใช้แล้ว %d ครั้ง"%[current.mp,current.fp,p.master.get(skill_id,0)],28,436,379,27,16,SUB)
	centre("อาวุธ  "+ " / ".join(current.weapons),28,463,379,27,16,GOLD)
	var can_learn=g.learnable(p,current)
	for i in 2:
		var n=[1,5][i]
		var b=control("เรียน +%d"%n,32+i*191,498,179,39,host.action.bind("learn",skill_id,n),2)
		disable(b,not can_learn or p.sp<n or learned+n>current.max_level)
	control("เล่นตัวอย่าง",32,544,179,40,stage.play.bind(current))
	disable(control("ใช้สกิลนี้",223,544,179,40,host.action.bind("skill",skill_id),1),not learned or not can_learn)

func bindings(which,y,step):
	for i in p[which].size():
		var id=p[which][i]
		var b=tile(447+i*step,y,58,"4a7c84" if id else "345364",id==skill_id and not clearing,bind_to.bind(which,i),which+"_"+str(i))
		if id in d.skills:
			skill_picture(b,d.skills[id])
			badge(b,"×" if clearing else str(i+1),1,1,19,"ff937e" if clearing else TEXT)
		else:
			var l=host.label_ui(null,str(i+1),19,"7496a6")
			l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			at(b,l,0,0,58,58)
		disable(b,(clearing and not id) or (not clearing and not p.learn.get(skill_id,0)))

func bind_to(which,index):
	host.action("bind","" if clearing else skill_id,index,which)

func toggle_clear():
	clearing=not clearing
	rebuild()

func cast_combo():
	host.close_panel()
	host.action("combo")
