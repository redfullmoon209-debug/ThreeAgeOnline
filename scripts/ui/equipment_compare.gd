extends ColorRect

const VerticalScroll=preload("res://scripts/ui/vertical_scroll.gd")
const UP="60eb93"
const DOWN="ff626d"
const MUTED="bdc3cd"
const GRADES=["","ธรรมดา","ดี","หายาก","มหากาพย์","ตำนาน"]
const CORE=[["lo","โจมตีต่ำสุด"],["hi","โจมตีสูงสุด"],["dlo","ป้องกันต่ำสุด"],["dhi","ป้องกันสูงสุด"],["hp","HP สูงสุด"]]
const OTHER=[["mp","MP สูงสุด"],["fp","FP สูงสุด"],["crit","คริติคอล"],["hit","แม่นยำ"],["evade","หลบหลีก"],["speed","ความเร็วโจมตี"],["cast","ความเร็วร่าย"],["reach","ระยะโจมตี"]]
const ITEM_KEYS=["attack_min","attack_max","defense_min","defense_max","hp"]
var book
var game
var data
var user
var candidate
var current
var slot
var item_view=false
var panel
var width
var height
var tall
var rows=[]
var problem=""

func setup(owner_ui,it,requested):
	book=owner_ui
	game=book.g
	data=book.d
	candidate=it
	name="EquipmentCompare"
	color=Color("050609ed")
	mouse_filter=Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tall=book.size.y>book.size.x
	width=656 if tall else 996
	height=968 if tall else 588
	draw_sheet(requested)

func fitted(l,minimum=13):
	var font=l.get_theme_font("font")
	var sz=l.get_theme_font_size("font_size")
	while sz>minimum and font.get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>l.size.x-3:
		sz-=1
	l.add_theme_font_size_override("font_size",sz)
	return l

func item_card(it,x,w,right):
	var y=62
	var h=154 if tall else 122
	var band="ad243b" if right else "626878"
	book.block(x,y,w,h,"22181d" if right else "20232b",band,10)
	book.block(x+12,y+11,5,21,band,"",2)
	book.caption("ในกระเป๋า" if right else "สวมอยู่",x+26,y+6,w-38,31,20,book.TEXT)
	if not it:
		book.centre("ช่องว่าง",x,y+44,w,h-65,23,MUTED)
		return
	var a=data.items[it.id]
	var rank=int(a.get("rarity",0))
	var grade=book.RARITY[rank] if rank else MUTED
	var tile=book.block(x+12,y+43,57,57,"0e0e11",grade,7)
	book.artwork(tile,"item",grade,book.BagPNG.texture_for(it.id,a.icon_path))
	var title=book.caption(game.label(it),x+80,y+35,w-91,38,21,grade)
	fitted(title)
	title.tooltip_text=game.label(it)
	var quality=GRADES[rank] if rank else a.kind
	var job=data.classes[a.job].name if a.job>=0 else "ทุกอาชีพ"
	var info="เวล %d   ·   %s"%[a.level,quality]
	if not tall:info+="   ·   "+job
	fitted(book.caption(info,x+80,y+76,w-91,30,17,MUTED))
	if tall:book.caption(job,x+14,y+111,w-28,32,18,MUTED)

func add_value(title,old,new_value,unit=""):
	var places=2 if unit=="%" else 1 if unit==" ม." else 0
	var factor=pow(10,places)
	var left=roundi(old*factor)
	var right=roundi(new_value*factor)
	rows.append([title,left,right,unit,places])

func build_rows(preview):
	rows.clear()
	if item_view:
		var left=game.scaled(current) if current else {}
		var right=game.scaled(candidate)
		for i in CORE.size():
			var key=ITEM_KEYS[i]
			if left.get(key,0) or right[key]:
				add_value(CORE[i][1],left.get(key,0),right[key])
		return
	var before=game.stats(user)
	var after=game.stats(preview)
	for stat in CORE:add_value(stat[1],before[stat[0]],after[stat[0]])
	for stat in OTHER:
		var k=stat[0]
		if is_equal_approx(float(before[k]),float(after[k])):continue
		if k in ["mp","fp"]:add_value(stat[1],before[k],after[k])
		elif k=="reach":add_value(stat[1],before[k],after[k]," ม.")
		else:add_value(stat[1],before[k]*100,after[k]*100,"%")
	for pvp in [false,true]:
		if pvp:
			before=game.stats(user,true)
			after=game.stats(preview,true)
		var mode="PvP" if pvp else "PvE"
		if not is_equal_approx(before.mod,after.mod):
			add_value("โจมตี "+mode,(before.mod-1)*100,(after.mod-1)*100,"%")
		if not is_equal_approx(before.reduce,after.reduce):
			add_value("ลดดาเมจ "+mode,(1-before.reduce)*100,(1-after.reduce)*100,"%")

func number(n,row):
	var digits=row[4]
	var fmt=["%.0f","%.1f","%.2f"][digits]
	var parts=(fmt%(absf(n)/pow(10,digits))).split(".")
	var whole=parts[0]
	var i=whole.length()-3
	while i>0:
		whole=whole.insert(i,",")
		i-=3
	return ("-" if n<0 else "")+whole+("."+parts[1] if digits else "")+row[3]

func stat_row(row,y,h,i,w):
	var delta=row[2]-row[1]
	var accent=UP if delta>0 else DOWN if delta<0 else MUTED
	var mid=176 if tall else 202
	var side=(w-mid)/2.0
	book.block(0,y,w,h-2,"1e1f24" if i%2==0 else "18191d","",5)
	book.block(side,y,mid,h-2,"272830","",4)
	fitted(book.centre(row[0],side+2,y,mid-4,h-2,18,MUTED))
	fitted(book.centre(number(row[1],row),0,y,side,h-2,21,book.TEXT))
	var x=side+mid
	if delta==0:
		fitted(book.centre(number(row[2],row),x,y,side,h-2,21,MUTED))
		return
	var start=x+side*.5
	fitted(book.centre(number(row[2],row),x+2,y,side*.5-4,h-2,21,accent),12)
	var mark=Polygon2D.new()
	mark.name="Increase" if delta>0 else "Decrease"
	mark.polygon=PackedVector2Array([Vector2(-7,0),Vector2(0,-8),Vector2(7,0),Vector2(3,0),Vector2(3,7),Vector2(-3,7),Vector2(-3,0)])
	mark.position=Vector2(start+8,y+h*.5-1)
	mark.color=Color(accent)
	if delta<0:mark.rotation=PI
	book.body.add_child(mark)
	var suffix=("+" if delta>0 else "")+number(delta,row)
	fitted(book.centre(suffix,start+17,y,side*.5-20,h-2,20,accent),12)

func details(it,x,y,w):
	if not it:return 0
	var lines=game.tooltip(it).split("\n")
	lines.remove_at(0)
	var pos=y
	for line in lines:
		fitted(book.centre(line,x,pos,w,32,17,MUTED),12)
		pos+=32
	return pos-y

func draw_sheet(requested):
	if is_instance_valid(panel):
		remove_child(panel)
		panel.queue_free()
	user=book.host.p
	candidate=game.by_uid(user.bag,candidate.uid)
	if not candidate:
		book.rebuild()
		return
	var a=data.items[candidate.id]
	slot=game.target_slot(user,a,requested)
	current=user.gear.get(str(slot),{})
	problem=game.equip_problem(user,a,slot)
	if game.needs_free_hand(user,slot):problem="ต้องถอดอาวุธสองมือก่อน"
	if user.map==8:problem="ออกจากลานวอก่อน"
	var preview=game.preview_gear(user,candidate,slot)
	build_rows(preview)
	var original=book.body
	panel=book.at(self,Control.new(),(original.size.x-width)/2,(original.size.y-height)/2,width,height)
	book.body=panel
	book.block(0,0,width,height,"111216","55555b",14)
	book.caption("เปรียบเทียบอุปกรณ์",20,9,width-315,44,25,book.TEXT)
	if a.slot in game.OTHER_SLOT:
		var second=game.OTHER_SLOT[a.slot]
		for index in [a.slot,second]:
			var title="ต่างหูซ้าย" if index==9 else game.SLOTS[index]
			book.control(title,width-(282 if index==a.slot else 148),10,130,43,draw_sheet.bind(index),1 if index==slot else 0,18)
	else:
		book.caption(game.SLOTS[slot],width-260,9,240,44,20,book.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var card_w=(width-48)*.5
	item_card(current,16,card_w,false)
	item_card(candidate,width/2.0+8,card_w,true)
	var y=228 if tall else 194
	book.control("พลังตัวละคร",16,y,card_w,44,set_view.bind(false),0 if item_view else 2,19)
	book.control("พลังไอเทมและรายละเอียด",width/2.0+8,y,card_w,44,set_view.bind(true),2 if item_view else 0,19)
	var up=0
	var down=0
	for row in rows:
		if row[2]>row[1]:up+=1
		if row[2]<row[1]:down+=1
	var changed=up+down
	var note="ค่าพลังเท่าเดิม" if not changed else "เพิ่ม %d ค่า    ลด %d ค่า"%[up,down]
	var old_element=current.get("element",0)
	if old_element!=candidate.element:
		var elements=data.elements.names
		note+="    ·    %s → %s"%[elements[old_element],elements[candidate.element]]
	if a.slot>=10:note="แฟชั่นเปลี่ยนรูปลักษณ์ พลังเท่าเดิม"
	var row_h=53 if tall else 43
	var top=y+84
	var footer=height-79
	var view_h=footer-top-6
	if rows.size()*row_h>view_h or item_view:note+="    ·    เลื่อนดูเพิ่มเติม"
	fitted(book.centre(note,16,y+45,width-32,38,17,MUTED))
	var scroll=ScrollContainer.new()
	VerticalScroll.new().watch(scroll)
	book.at(panel,scroll,16,top,width-32,view_h)
	var w=width-50
	var content=Control.new()
	scroll.add_child(content)
	book.body=content
	var pos=0
	for i in rows.size():
		stat_row(rows[i],pos,row_h,i,w)
		pos+=row_h
	if item_view:
		pos+=8
		var first=details(current,0,pos,w*.5-5)
		var second=details(candidate,w*.5+5,pos,w*.5-5)
		pos+=maxi(first,second)
	content.custom_minimum_size=Vector2(w,pos)
	book.body=panel
	book.block(16,footer,width-32,1,"393a41","",0)
	book.control("กลับกระเป๋า",16,footer+13,161,52,book.rebuild,0,18)
	var reason=problem
	if not reason and a.two and user.gear.has("1"):reason="จะถอดอุปกรณ์มือรอง"
	if not reason:reason="รวมค่าตีบวก" if item_view else "รวมเซ็ต บัฟ การ์ด และออฟ"
	fitted(book.centre(reason,182,footer+8,width-378,62,17,DOWN if problem else book.GOLD))
	var wear=book.control("สวมใส่",width-190,footer+13,174,52,confirm,1,21)
	wear.set_meta("qa_key","compare_equip")
	book.disable(wear,not problem.is_empty())
	book.body=original

func set_view(value):
	item_view=value
	draw_sheet(slot)

func confirm():
	if not problem and is_inside_tree():
		book.host.action("use",candidate.uid,slot)
