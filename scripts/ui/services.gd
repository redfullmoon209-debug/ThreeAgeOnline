extends "res://scripts/ui/loadout.gd"
# Common window for NPCs, trade, stat allocation and age changes.
const SHOP="ร้านค้า"
const SMITH="ตีบวก"
const TRADE="แลกเปลี่ยน"
const STATUS="ค่าพลัง"
const FORM="เปลี่ยนวัย"
var tall=false
var main_tab=0
var sub=0
var bag_page=0
var stock_page=0
var choice=""
var seller=false
var confirm=false
var flags=0
var attr=1
var changes=[0,0,0,0,0]
var draft={}
var stat_label
var value_labels=[]
var points_labels=[]
var detail
var stamp=""
var touched=""
var repeat_index=-1
var repeat_direction=1
var repeat_in=0.
var interval=0.
var form_index=0
var cmd_line
var summary

func setup(owner_ui,key):
	host=owner_ui
	g=host.g
	d=g.d
	p=host.p
	kind=key
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade=ColorRect.new()
	shade.color=Color("00000099")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tall=size.y>size.x
	var extent=Vector2(572,1128) if tall else SIZE
	if kind==TRADE and tall:extent=Vector2(678,1140)
	var factor=minf(size.x/extent.x,size.y/extent.y)*.97
	if not tall:factor=minf(factor,1.35)
	surface=at(self,Control.new(),(size.x-extent.x*factor)/2,(size.y-extent.y*factor)/2,extent.x,extent.y)
	surface.scale=Vector2.ONE*factor
	body=surface
	block(0,0,extent.x,extent.y,host.INK,host.LINE,14)
	block(16,53,extent.x-32,2,host.RED)
	if kind==SHOP and host.shop_category==6:main_tab=1
	if kind==SMITH:main_tab=1
	if kind in [FORM,STATUS]:
		draft=p.duplicate()
		draft.look=p.look.duplicate()
		if draft.look.size()==5:draft.look.append(0)
		form_index=g.age(p)
		stage=Portrait.new()
		at(surface,stage,extent.x/2-102 if tall else 125,103,204,223)
		stage.setup(host,false)
	rebuild()

func layout_part(x,y,w,h):
	body=at(cmd_line,Control.new(),x,y,w,h)
	body.mouse_filter=MOUSE_FILTER_IGNORE
	block(0,0,w,h,host.SURFACE,host.LINE)
	return body

func rebuild():
	if not is_inside_tree() or not host.p:return
	if is_instance_valid(cmd_line):
		surface.remove_child(cmd_line)
		cmd_line.queue_free()
	host.hide_tip()
	p=host.p
	cmd_line=at(surface,Control.new(),0,0,surface.size.x,surface.size.y)
	cmd_line.mouse_filter=MOUSE_FILTER_IGNORE
	body=cmd_line
	var width=surface.size.x
	var title=kind
	if kind==SHOP:title=d.shops[g.npc_key(p.map,host.npc)].name
	if kind==SMITH:title="ช่างตีเหล็ก"
	caption(title,20,5,width-310,44,21)
	caption("%d G"%p.gold,width-276,8,172,38,18,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	control("ปิด",width-90,8,74,37,close_service,3)
	match kind:
		TRADE:trade()
		FORM,STATUS:character()
		_:
			bag_grid(16 if not tall else 21,64 if not tall else 592,532,532)
			layout_part(556 if not tall else 21,64,532,532)
			if kind==SHOP:shop()
			else:smith()
	stamp=signature()

func close_service():
	if kind==TRADE:host.action("cancel")
	host.close_panel()

func signature():
	if kind==TRADE:return str(g.trades.get(host.p.id,{}))
	if kind==STATUS:return str([host.p.level,host.p.stats,host.p.buff,host.p.growth,host.p.guild,g.points(host.p)])
	return str([host.p.gold,host.p.bag.size(),host.p.get("hunts_won",0)])

func _process(dt):
	if repeat_index>=0:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):repeat_index=-1
		elif repeat_in<=0:
			add_point(repeat_index,repeat_direction)
			repeat_in=.075
		else:repeat_in-=dt
	interval-=dt
	if interval>0 or not host.p:return
	interval=.25
	p=host.p
	if kind==STATUS and is_instance_valid(stat_label):
		var latest=signature()
		if latest!=stamp or touched!=str(active_buffs()):
			update_stats()
			stamp=latest
			touched=str(active_buffs())
	elif kind==TRADE and signature()!=stamp:rebuild()

func active_buffs():
	return p.buff.keys().filter(func(k):return g.buff(p,k))

func tabs(values,current,y,fn,x=10,w=512):
	var col=w/float(values.size())
	for i in values.size():
		control(values[i],x+i*col,y,col-3,37,fn.bind(i),1 if current==i else 0,16)

func change_tab(i):
	main_tab=i
	sub=0
	reset_select()

func change_sub(i):
	sub=i
	reset_select()

func reset_select():
	bag_page=0
	stock_page=0
	flags=0
	selected=""
	choice=""
	attr=1
	confirm=false
	quantity=1
	rebuild()

func turn(stock,i):
	if stock:stock_page=i
	else:bag_page=i
	rebuild()

func pager(stock,total,current,x,y):
	disable(control("‹",x,y,42,36,turn.bind(stock,current-1),0,23),current==0)
	centre("%d / %d"%[current+1,total],x+44,y,74,36,15)
	disable(control("›",x+120,y,42,36,turn.bind(stock,current+1),0,23),current+1>=total)

func display_item(id):
	return {"id":id,"uid":"","n":1,"lock":false,"plus":0,"mode":0,"element":0,"cards":[],"holes":0}

func slot(it,x,y,w,fn,qa="",active=false):
	if not it:
		block(x,y,w,w,host.SLOT,host.LINE,5)
		return
	var a=d.items[it.id]
	var rarity=a.get("rarity",0)
	var b=tile(x,y,w,RARITY[rarity],active,fn,qa)
	var glyph="potion" if "restore" in a else "crystal" if a.has("tier") else "item"
	var art=artwork(b,glyph,TINT.get(it.id,RARITY[rarity]),icon_texture(a.icon_path) if glyph=="item" else null)
	if rarity==5:art.glint()
	art.locked=it.lock
	if it.n>1 or it.plus or it.id=="hunt":
		var key="×%d"%it.n if it.n>1 else str(it.get("uses",30)) if it.id=="hunt" else "+%d"%it.plus
		badge(b,key,1,w-20,w-2)
	b.tooltip_text=g.tooltip(it)
	b.mouse_entered.connect(hover.bind(it))
	b.mouse_exited.connect(clear_hover)

func hover(it):
	if is_instance_valid(detail):
		detail.text=g.tooltip(it).replace("\n","   ·   ")
		detail.tooltip_text=g.tooltip(it)

func clear_hover():
	if is_instance_valid(detail):detail.text=summary

func smith_filter(it):
	var a=d.items[it.id]
	if main_tab==0:return a.get("step",0)>0
	if a.has("slot"):return a.slot<10
	if main_tab==2:return a.get("step",-1)==0 or it.id in ["sun","moon","hole"] or it.id in d.cards
	if sub==1:return a.kind=="ธาตุ"
	if sub==2:return false
	return a.get("step",-1)==0 or it.id in ["sun","moon","luck","safe"]

func bag_grid(x,y,w,h):
	layout_part(x,y,w,h)
	var trade_mode=kind==TRADE
	var cols=7 if trade_mode and not tall else 9
	var rows=8 if trade_mode and not tall else 7 if trade_mode else 8
	var side=floori(minf((w-20.0)/cols,(h-59.)/rows))
	var arr=p.bag.filter(smith_filter) if kind==SMITH else p.bag
	var cap=g.capacity(p)
	var cells=cols*rows
	var pages=maxi(1,ceili(float(arr.size() if kind==SMITH else cap)/cells))
	bag_page=clampi(bag_page,0,pages-1)
	caption("กระเป๋า   %d / %d"%[p.bag.size(),cap],13,5,w-190,37,18)
	pager(false,pages,bag_page,w-175,6)
	page_area(Rect2(8,46,w-16,h-46),bag_page,pages,func(i):turn(false,i))
	var deal=g.trades.get(p.id,{})
	for i in cells:
		var j=bag_page*cells+i
		var it=arr[j] if j<arr.size() else {}
		var sx=(w-cols*side)/2.0+(i%cols)*side
		var sy=49+floori(float(i)/cols)*side
		var lit=it and (it.uid==selected or (deal and it.uid in deal.offers[p.id].items))
		if it and kind==SMITH:
			lit=lit or (it.id=="safe" and flags&1) or (it.id=="luck" and flags&2)
		slot(it,sx,sy,side-4,select_bag.bind(it),"bag_"+it.id+"_"+it.uid if it else "",lit)

func select_bag(it):
	if kind==TRADE:
		send_trade("offer",it.uid)
		return
	if kind==SMITH:
		if it.id in ["safe","luck"] and main_tab==1 and sub==0:
			flags^=1 if it.id=="safe" else 2
		elif "element" in d.items[it.id]:attr=d.items[it.id].element
		elif it.id in d.cards:sub=3;attr=d.cards[it.id].stat
		elif "slot" in d.items[it.id] or (main_tab==0 and d.items[it.id].get("step",0)>0):selected=it.uid
		else:host.toast(g.label(it)+" • ระบบเลือกวัสดุตรงระดับให้อัตโนมัติ")
	else:
		selected=it.uid
		seller=true
		choice=""
	quantity=1
	confirm=false
	rebuild()

func pick_stock(id):
	choice=id
	seller=false
	selected=""
	confirm=false
	quantity=1
	rebuild()

func shop():
	var role=host.npc
	var stock=d.shops[g.npc_key(p.map,role)].stock
	var labels=["สินค้า NPC"]
	if role==5:labels=["ยา","อาหาร","ใบวาป","ของใช้อื่นๆ"]
	if role==7:labels=["ชุดเกราะ","อาวุธ","เครื่องประดับ","ของทั่วไป"]
	tabs(labels,main_tab,9,change_tab)
	var ids=[]
	for id in stock:
		var a=d.items[id]
		if role==5 and (2 if id=="return" else 0 if a.kind=="ยา" else 1 if a.kind=="อาหาร" else 3)!=main_tab:continue
		if role==7 and a.shop!=[3,2,4,7][main_tab]:continue
		if "job" in a and not g.has_job(p,a.job):continue
		ids.append(id)
	# Fixed-size pages keep the action row in view on short screens.
	var pages=maxi(1,ceili(ids.size()/40.))
	stock_page=clampi(stock_page,0,pages-1)
	page_area(Rect2(10,51,512,290),stock_page,pages,func(i):turn(true,i))
	for i in 40:
		var j=i+stock_page*40
		var id=ids[j] if j<ids.size() else ""
		var it=display_item(id) if id else {}
		slot(it,11+i%8*64,53+floori(i/8.)*58,54,pick_stock.bind(id),d.items[id].name+" • "+id if id else "",id and id==choice)
	var current=g.by_uid(p.bag,selected) if seller else display_item(choice) if choice else {}
	caption("สินค้า NPC   %d รายการ"%ids.size(),14,344,315,36,16,SUB)
	pager(true,pages,stock_page,358,344)
	block(10,385,512,78,"101010")
	summary=g.tooltip(current).replace("\n","   ·   ") if current else "แตะสินค้าเพื่อซื้อ หรือเลือกไอเทมจากกระเป๋าเพื่อขาย"
	detail=caption(summary,20,388,493,70,16,TEXT,HORIZONTAL_ALIGNMENT_LEFT,true)
	detail.tooltip_text=summary
	detail.max_lines_visible=3
	if not current:return
	var a=d.items[current.id]
	var maximum=current.n if seller else 999
	quantity=clampi(quantity,1,maximum)
	var total=quantity*(a.sell if seller else a.price)
	if confirm:
		control("ย้อนกลับ",12,476,146,44,ask.bind(false))
		control("ยืนยันขาย %d ชิ้น • %d G"%[quantity,total],167,476,352,44,purchase.bind(current),1)
		return
	for j in 4:
		var n=[1,5,10,50][j]
		disable(control(str(n),12+j*52,476,48,44,set_quantity.bind(n),2 if n==quantity else 0),n>maximum)
	var title=("ขาย" if seller else "ซื้อ")+" %d ชิ้น • %d G"%[quantity,total]
	var buy=control(title,225,476,295,44,ask.bind(true) if seller else purchase.bind(current),1)
	disable(buy,(seller and (current.lock or current.id in [p.pet,p.mount])) or (not seller and p.gold<total))

func ask(value):
	confirm=value
	rebuild()

func purchase(it):
	confirm=false
	host.action("sell" if seller else "buy",it.uid if seller else it.id,quantity)

func set_attr(i):
	attr=i
	ask(false)

func toggle_flag(mask):
	flags^=mask
	ask(false)

func smith():
	tabs(["คราฟต์","ตีบวก","สุ่มออฟ"],main_tab,9,change_tab)
	var it=g.by_uid(p.bag,selected)
	if main_tab==1:tabs(["ปกติ","ธาตุ","อัปขั้นอุปกรณ์"],sub,53,change_sub)
	elif main_tab==2:tabs(["สุ่มออฟ","เจาะรู","ถอดการ์ด","ใส่การ์ด"],sub,53,change_sub)
	else:centre("รวมเศษหิน • 5 ชิ้นต่อ 1 ขั้น",10,53,512,38,18,GOLD)
	block(10,102,251,357,"101010")
	block(269,102,253,357,"242424")
	centre("รายละเอียด",14,110,243,32,17,SUB)
	centre("พัฒนาไอเทม",275,110,240,32,17,SUB)
	slot(it,355,147,78,reset_select,"primary")
	if not it:
		centre("เลือกเศษหิน" if not main_tab else "เลือกอุปกรณ์",14,184,241,44,18)
		caption("เลือกของจากกระเป๋า\nถอดอุปกรณ์ก่อนนำมาพัฒนา",28,238,216,100,16,SUB,HORIZONTAL_ALIGNMENT_LEFT,true)
		centre("ไอเทมหลัก",277,232,237,36,16)
		return
	var a=d.items[it.id]
	var op=""
	var arg=0
	var price=d.balance.fee*a.level*(it.plus+1)
	var lines=[g.label(it),"Lv.%d  •  %s"%[a.level,a.kind]]
	var needs=[]
	var result="สำเร็จ 100%"
	var ready=not it.lock
	var danger=false
	var act="ยืนยัน"
	if main_tab==0:
		op="combine"
		price=0
		arg=quantity
		var target=display_item(g.stone_id(a.tier*20,a.step-1))
		slot(target,359,291,72,func():pass)
		centre("ได้รับ ×%d"%quantity,283,236,225,40,22,GOLD)
		lines.append_array(["ผลลัพธ์",g.label(target),"มี %d / ใช้ %d"%[it.n,5*quantity]])
		for i in 3:
			var n=[1,5,mini(999,maxi(1,floori(it.n/5.)))][i]
			control(["1","5","สูงสุด"][i],279+i*78,394,74,42,set_quantity.bind(n),2 if n==quantity else 0,15)
		ready=ready and it.n>=quantity*5
		act="รวมเศษหิน ×%d"%quantity
	else:
		var base=g.scaled(it)
		var attr_key="attack_max" if base.attack_max else "defense_max" if base.defense_max else "hp"
		var label={"attack_max":"โจมตี","defense_max":"ป้องกัน","hp":"HP"}[attr_key]
		lines.append("%s  %d"%[label,base[attr_key]])
		if main_tab==1 and sub==0:
			if it.plus>=10:
				result="ถึงระดับสูงสุดแล้ว"
				ready=false
			else:
				op="enhance"
				act="ยืนยันตีบวก"
				arg=flags
				var copy=it.duplicate()
				copy.plus+=1
				lines.append("หลังตีบวก  %d"%g.scaled(copy)[attr_key])
				centre("+%d   ›   +%d"%[it.plus,it.plus+1],281,231,230,45,23,GOLD)
				needs=[[g.material_for(p,a),"หินบวก",0],["safe","กันแตก",1],["luck","เสริมดวง",2]]
				var chance=g.enhance_rate(it,flags)
				result="โอกาสสำเร็จ %d%%"%chance
				danger=it.plus>=3 and not (flags&1) and chance<100
				if danger:lines.append("พลาดแล้วอุปกรณ์แตก\nเสียออฟ ธาตุ และการ์ด")
				elif chance<100:lines.append("พลาดแล้วคงระดับเดิม")
				lines.append("เสียเงิน หิน และใบที่ใส่ทุกครั้ง")
		elif main_tab==1 and sub==1:
			op="element"
			arg=attr
			act="เปลี่ยนธาตุ"
			ready=ready and a.slot in [0,1,3]
			for i in 6:control(d.elements.names[i],278+i%3*79,235+floori(i/3.)*42,75,38,set_attr.bind(i),2 if attr==i else 0,14)
			if arg:needs=[["e"+str(attr),"ธาตุ",0]]
			lines.append(d.elements.names[it.element]+" › "+d.elements.names[attr])
			lines.append("ใช้กับอาวุธ โล่ และเสื้อ")
		elif main_tab==1:
			op="craft"
			act="อัปขั้นอุปกรณ์"
			var next=d.items.get(d.recipes.get(it.id,""),{})
			ready=ready and not next.is_empty()
			if next:
				price=maxi(1,a.price*next.rarity)
				var target=display_item(next.id)
				centre("ระดับ %d › %d"%[a.rarity,next.rarity],281,231,230,46,20,GOLD)
				lines.append_array([next.name,"หลังอัปขั้น  %d"%g.scaled(target)[attr_key],"ใช้ชิ้นหลัก สร้างชิ้นใหม่ +0","ออฟ ธาตุ การ์ดเดิมหาย"])
				if next.get("craft_prev",""):needs=[[next.craft_prev,"ชิ้นขั้นก่อน",0]]
				danger=true
			else:result="ไม่มีสูตรขั้นถัดไป"
		elif sub==0:
			op="mode"
			arg=attr
			act="สุ่มออฟใหม่"
			for i in [1,2]:control(["PvE","PvP"][i-1],282+(i-1)*116,247,110,43,set_attr.bind(i),2 if i==attr else 0)
			needs=[[g.material_for(p,a),"วัสดุสุ่ม",0]]
			lines.append_array(["ออฟเดิม  "+["ไม่มี","PvE","PvP"][it.mode],"เลือกได้เพียงสายเดียว","ผลสุ่มจะแทนออฟเดิม"])
			result="สุ่มกำลังออฟ %d–%d%%"%[d.services.option_roll.min(),d.services.option_roll.max()]
		else:
			op=["","hole","extract","card"][sub]
			ready=ready and a.slot==3
			lines.append("เสื้อ • รู %d/4 • การ์ด %d"%[it.holes,it.cards.size()])
			if sub==1:
				needs=[["hole","เหล็กเจาะ",0]]
				ready=ready and it.holes<4
			if sub==2:
				price=0
				ready=ready and not it.cards.is_empty()
			if sub==3:
				ready=ready and it.holes>it.cards.size()
				for i in 4:control(["STR","STA","DEX","INT"][i],276+i*60,247,57,39,set_attr.bind(i),2 if i==attr else 0,14)
				arg=attr
				needs=[["card"+str(arg),"การ์ด",0]]
	for i in needs.size():
		var pair=needs[i]
		var x=365+(i-(needs.size()-1)*.5)*80
		var count=g.available(p,pair[0])
		var used=not pair[2] or flags&pair[2]
		if used and not count:ready=false
		if used:slot(display_item(pair[0]),x,321,58,toggle_flag.bind(pair[2]) if pair[2] else func():pass,"mat_"+pair[0],true)
		else:control("+",x,321,58,58,toggle_flag.bind(pair[2]),0,22)
		centre(pair[1],x-10,380,78,27,14)
		centre("%d/1"%count,x-10,408,78,29,15,MINT if count else "ff8992")
		if used and not count:lines.append("ขาด "+d.items[pair[0]].name)
	summary="\n".join(lines)
	detail=caption(summary,21,144,231,220,15,"ff9aa3" if danger else TEXT,HORIZONTAL_ALIGNMENT_LEFT,true)
	detail.tooltip_text=summary
	centre(result,13,373,245,40,17,MINT)
	centre("ค่าบริการ %d G"%price,13,412,245,37,17,GOLD)
	if confirm:
		control("ย้อนกลับ",10,471,138,49,ask.bind(false))
		control("ยืนยันใช้วัสดุและรับความเสี่ยง",158,471,364,49,execute.bind(op,it.uid,arg),1)
	else:
		var submit=control(act,10,471,512,49,ask.bind(true) if danger else execute.bind(op,it.uid,arg),1)
		disable(submit,not ready or price>p.gold or not op)

func execute(op,uid,arg):
	confirm=false
	host.action(op,uid,arg)

func send_trade(op,uid="",amount=0):
	var deal=g.trades.get(p.id,{})
	if deal and deal.revision==revision:host.action(op,uid,amount,revision)

var revision=""
func trade():
	var deal=g.trades.get(p.id,{})
	if not deal:return
	revision=deal.revision
	var pair=[p.id,deal.users[1-deal.users.find(p.id)]]
	var reviewing=p.id in deal.review
	if not reviewing:
		if tall:bag_grid(16,624,646,500)
		else:bag_grid(14,64,424,532)
	for j in 2:
		var id=pair[j]
		var user=g.chars.get(id,{})
		if not user:return
		var offer=deal.offers[id]
		var x=(16 if tall else 446)+j*325
		layout_part(x,64,318,475)
		centre((("ส่งให้" if not j else "รับจาก")+" "+g.chars[pair[1]].name) if reviewing else ("ของเรา" if not j else user.name),8,4,302,31,17,GOLD)
		for i in 28:
			var it=g.by_uid(user.bag,offer.items[i]) if i<offer.items.size() else {}
			var fn=send_trade.bind("offer",it.uid) if it and not j and deal.stage==1 else func():pass
			slot(it,23+i%4*70,40+floori(i/4.)*49,46,fn,"offer_%d_%d"%[j,i])
		if not j and deal.stage==1:
			var money=host.entry(body,"จำนวนเงิน",str(offer.gold))
			money.custom_minimum_size=Vector2.ZERO
			money.position=Vector2(12,386)
			money.size=Vector2(181,39)
			control("ใส่เงิน",201,386,104,39,func():send_trade("money","",money.text.to_int()))
		else:centre("%d G"%offer.gold,12,385,294,40,18,GOLD)
		if not j and id not in deal.ready:
			var label="ยืนยัน" if deal.stage==1 else "ยืนยันครั้งสุดท้าย" if reviewing else "ตรวจสอบและตกลง"
			control(label,12,430,294,38,send_trade.bind("review" if deal.stage==2 and not reviewing else "confirm","",deal.stage),1,16)
		else:centre("ยืนยันแล้ว" if id in deal.ready else "รอตรวจสอบ" if deal.stage==2 else "รอยืนยัน",12,430,294,38,17,MINT)
	body=cmd_line
	var left=16 if tall else 446
	control("ยกเลิกการเทรด",left,548,315,46,host.action.bind("cancel"),3)
	control("ปลดล็อกเพื่อแก้ไข",left+325,548,318,46,send_trade.bind("unlock"))
	if reviewing:
		var width=646 if tall else 424
		layout_part(14,624 if tall else 64,width,500 if tall else 532)
		centre("ตรวจสอบรายการสุดท้าย",8,5,width-16,39,20,GOLD)
		var scroll=at(body,ScrollContainer.new(),10,47,width-20,body.size.y-60)
		VerticalScroll.new().watch(scroll)
		var col=host.column(scroll,3)
		col.size_flags_horizontal=SIZE_EXPAND_FILL
		for id in pair:
			var offer=deal.offers[id]
			host.label_ui(col,("เสีย  " if id==p.id else "ได้รับ  ")+"%d G"%offer.gold,18,GOLD)
			for uid in offer.items:
				var it=g.by_uid(g.chars[id].bag,uid)
				if it:host.label_ui(col,g.label(it)+" ×%d"%it.n+" • "+g.tooltip(it).replace("\n","  "),15,TEXT,true)

const STAT_SECTIONS=[
	[["hp","HP สูงสุด"],["mp","MP สูงสุด"],["fp","FP สูงสุด"],["lo","โจมตีต่ำสุด"],["hi","โจมตีสูงสุด"],["dlo","ป้องกันต่ำสุด"],["dhi","ป้องกันสูงสุด"]],
	[["crit","คริติคอล"],["hit","แม่นยำ"],["evade","หลบหลีก"],["speed","ความเร็วโจมตี"],["cast","ความเร็วร่าย"],["reach","ระยะโจมตี"]],
	[["mod","โบนัสโจมตีอสูร"],["reduce","ลดความเสียหาย"],["element","ธาตุอาวุธ"],["resist","ธาตุเกราะ"]],
	[["mod","โบนัสโจมตีผู้เล่น"],["reduce","ลดความเสียหาย"],["element","ธาตุอาวุธ"],["resist","ธาตุเกราะ"]]]
const SOURCES=["เลเวล","แต้มสถานะ","กิลด์ / สกิลติดตัว","บัฟสกิลและยา","อุปกรณ์","ตีบวก","เซต","การ์ด / ออฟ"]
func character():
	var w=surface.size.x
	var left=w-32 if tall else 425
	if tall:stage.position.y=96
	centre("%s   Lv.%d   •   %s   •   %s"%[p.name,p.level,d.classes[p.job].name,["อิสระ","เทพ","มาร"][p.side]],16,60,left,35,17,GOLD)
	centre("ลากเพื่อหมุน",17,315,left,25,14,SUB)
	control(d.growth.names[form_index if kind==FORM else g.age(p)]+"  ›",27,343,left-22,33,host.open_panel.bind(STATUS if kind==FORM else FORM),2)
	if kind==FORM:
		draft.form=form_index
		stage.refresh(draft)
		form_ui(left)
		return
	centre("อัปสเตตัส",28,378,130,32,16)
	stat_label=caption("",167,378,left-152,31,16,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	points_labels=[]
	for i in 5:
		var y=410+i*36
		caption(["STR","STA","DEX","INT","WIS"][i]+"  "+g.STATS[i],27,y,166,33,16)
		points_labels.append(caption("",185,y,left-305,33,16,MINT,HORIZONTAL_ALIGNMENT_RIGHT))
		for j in 2:
			var b=control("−" if not j else "+",left-102+54*j,y,50,33,func():pass,0 if not j else 2,20)
			b.button_down.connect(repeat_point.bind(i,-1 if not j else 1))
			b.button_up.connect(stop_repeat)
	layout_part(16 if tall else 451,600 if tall else 64,w-32 if tall else 637,512 if tall else 532)
	var width=body.size.x
	tabs(["พื้นฐาน","เสริม","PvE","PvP"],main_tab,10,change_tab,10,width-20)
	value_labels=[]
	for i in STAT_SECTIONS[main_tab].size():
		var y=55+i*42
		var stat=STAT_SECTIONS[main_tab][i]
		block(10,y,width-20,39,host.SLOT)
		caption(stat[1],20,y,166,39,16)
		var button=control("",185,y,width-199,39,select_row.bind(i),4,16)
		button.mouse_entered.connect(select_row.bind(i))
		value_labels.append(button)
	detail=caption("",18,353,width-36,body.size.y-420,15,SUB,HORIZONTAL_ALIGNMENT_LEFT,true)
	control("ยกเลิก",10,body.size.y-57,width*.37,45,reset_stats)
	control("ยืนยันอัปแต้ม",width*.37+18,body.size.y-57,width*.63-28,45,apply_stats,1)
	update_stats()

func reset_stats():
	changes.fill(0)
	update_stats()

func apply_stats():
	if changes.max()<=0 or changes.reduce(func(x,y):return x+y,0)>g.points(host.p):return
	var text=",".join(changes)
	changes.fill(0)
	host.action("allocate",text)

func repeat_point(i,direction):
	repeat_index=i
	repeat_direction=direction
	repeat_in=.38
	add_point(i,direction)

func stop_repeat():
	repeat_index=-1

func add_point(i,delta):
	if changes[i]+delta<0 or changes.reduce(func(x,y):return x+y,0)+delta>g.points(p):return
	changes[i]+=delta
	update_stats()

func select_row(i):
	if is_instance_valid(detail) and i<value_labels.size():
		sub=i
		detail.text=value_labels[i].tooltip_text

func number(key,n):
	if key in ["crit","hit","evade","speed","cast","mod","reduce"]:return "%.2f%%"%(100*n)
	if key=="reach":return "%.1f"%n
	return str(roundi(n))

func value_of(stat,key):
	if key=="mod":return stat.mod-1
	if key=="reduce":return 1-stat.reduce
	return stat[key]

func update_stats():
	var preview=p.duplicate()
	preview.stats=p.stats.duplicate()
	for i in 5:
		preview.stats[i]+=changes[i]
		points_labels[i].text=str(p.stats[i])+(" +%d"%changes[i] if changes[i] else "")
	stat_label.text="แต้มเหลือ  %d"%g.points(preview)
	var layers=[]
	for layer in SOURCES.size():layers.append(g.stats(preview,main_tab==3,layer))
	for i in value_labels.size():
		var key=STAT_SECTIONS[main_tab][i][0]
		var b=value_labels[i]
		if key in ["resist","element"]:
			b.text=d.elements.names[layers.back()[key]]
			b.tooltip_text="การ์ดธาตุ • "+b.text
			continue
		var total=value_of(layers.back(),key)
		var base=value_of(layers[3],key)
		var extra=total-base
		b.text=number(key,total)+"   ("+number(key,base)+(" + " if extra>=0 else " − ")+number(key,absf(extra))+")"
		var lines=[]
		var prev=0
		for j in layers.size():
			var n=value_of(layers[j],key)
			if not is_equal_approx(float(n),float(prev)):lines.append(SOURCES[j]+" "+number(key,n-prev))
			prev=n
		b.tooltip_text="   •   ".join(lines) if lines else "ยังไม่มีโบนัสเฉพาะสาย"
	select_row(mini(sub,value_labels.size()-1))

func form_ui(left):
	centre("ค่าบริการ %d G"%d.services.age_price,20,391,left,44,21,GOLD)
	var blocked=not g.can_change(p) or not g.safe(p)
	var explanation="เปลี่ยนรูปลักษณ์โดยคงเลเวล อุปกรณ์ และพลังจากอาหาร"
	if blocked:explanation="ต้อง Lv.100 ผ่านเควสต์หลักและพิชิตบอสครบในเขตปลอดภัย\nพิชิตแล้ว %d / %d ชนิด"%[d.bosses.size()-g.bosses_left(p).size(),d.bosses.size()]
	caption(explanation,32,442,left-30,100,17,SUB,HORIZONTAL_ALIGNMENT_CENTER,true)
	layout_part(16 if tall else 451,600 if tall else 64,surface.size.x-32 if tall else 637,512 if tall else 532)
	var w=body.size.x
	tabs(d.growth.names,form_index,15,choose_form,12,w-24)
	for i in range(1,6):
		var y=68+(i-1)*67
		caption(["","ทรงผม","สีผม","สีผิว","ใบหน้า","สีตา"][i],15,y,108,50,17)
		var swatch={2:host.Actor.People.HAIR,3:host.Actor.People.SKIN,5:host.Actor.People.IRIS}
		for j in [2,4,5,4,3,5][i]:
			var x=129+j*(w-144)/5.
			var b=control("" if i in swatch else str(j+1),x,y,(w-164)/5.,49,edit_style.bind(i,j),1 if draft.look[i]==j else 0)
			if i in swatch:
				var c=ColorRect.new()
				c.mouse_filter=MOUSE_FILTER_IGNORE
				c.color=Color(swatch[i][j])
				at(b,c,8,8,b.size.x-16,33)
	if confirm:
		centre("หัก %d G เพื่อยืนยันการเปลี่ยนวัย?"%d.services.age_price,14,399,w-28,40,18,GOLD)
		control("ย้อนกลับ",12,447,158,50,ask.bind(false))
		control("ตกลงและชำระเงิน",180,447,w-192,50,pay_form,1)
	else:disable(control("ตรวจสอบราคา",12,447,w-24,50,ask.bind(true),1),blocked)

func choose_form(i):
	form_index=i
	ask(false)

func edit_style(i,j):
	draft.look[i]=j
	ask(false)

func pay_form():
	confirm=false
	host.action("form",",".join(draft.look.slice(1)),form_index)
