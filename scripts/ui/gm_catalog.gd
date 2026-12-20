extends "res://scripts/ui/loadout.gd"
const ROWS=8
const GRADES=["ทุกระดับสี","ธรรมดา","ดี","หายาก","มหากาพย์","ตำนาน"]
const NAMES={"เกราะ":"ชุดเกราะ","ประดับ":"เครื่องประดับ"}
var filters
var entries=[]
var matches=[]
var categories=["ทุกหมวด","เกราะ","อาวุธ","ประดับ","แฟชั่น"]
var professions=["ทุกอาชีพ","ใช้ได้ทุกสาย"]
var levels=["ทุกเลเวล","Lv. 1–14","Lv. 15–44","Lv. 45–59","Lv. 60–79","Lv. 80–100"]
var ranges=[[0,1000],[1,14],[15,44],[45,59],[60,79],[80,100]]
var parts=["ทุกชิ้นส่วน"]
var input
var amount
var counts={}

func setup(owner_ui,key):
	host=owner_ui
	g=host.g
	d=g.d
	p=host.p
	if not g.gm.get(p.id,false):return
	kind=key
	filters=host.gm_book
	filters.merge({"kind":0,"job":0,"lv":0,"rank":0,"part":0,"search":"","page":0,"key":"","qty":1})
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade=ColorRect.new()
	shade.color=Color("1c1c1cbf")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface=at(self,Control.new(),(size.x-SIZE.x)/2,(size.y-SIZE.y)/2,SIZE.x,SIZE.y)
	body=surface
	var distinct=[]
	for job in d.classes:professions.append(job.name)
	for a in d.items.values():
		if a.kind not in categories:categories.append(a.kind)
		counts[a.kind]=counts.get(a.kind,0)+1
		if a.level not in distinct:distinct.append(a.level)
		if part(a) not in parts:parts.append(part(a))
		entries.append(a)
	distinct.sort()
	for lv in distinct:
		levels.append("Lv. "+str(lv))
		ranges.append([lv,lv])
	entries.sort_custom(func(a,b):
		if a.kind!=b.kind:return categories.find(a.kind)<categories.find(b.kind)
		if a.level!=b.level:return a.level<b.level
		if a.get("job",-1)!=b.get("job",-1):return a.get("job",-1)<b.get("job",-1)
		if a.get("rarity",1)!=b.get("rarity",1):return a.get("rarity",1)>b.get("rarity",1)
		return a.id<b.id)
	filter_results()

func part(a):
	if a.get("weapon",""):return a.weapon
	if "slot" in a:return "แหวน" if a.slot==7 else g.SLOTS[a.slot]
	return a.kind

func job_name(a):
	return d.classes[a.job].name if a.get("job",-1)>=0 else "ทุกอาชีพ"

func filter_results():
	matches.clear()
	var span=ranges[filters.lv]
	var term=filters.search.to_lower().strip_edges()
	for a in entries:
		if filters.kind and categories[filters.kind]!=a.kind:continue
		if filters.job and a.get("job",-1)!=filters.job-2:continue
		if a.level<span[0] or a.level>span[1]:continue
		if filters.rank and a.get("rarity",1)!=filters.rank:continue
		if filters.part and part(a)!=parts[filters.part]:continue
		if term and not term in (a.name+" "+a.id+" "+part(a)+" "+job_name(a)).to_lower():continue
		matches.append(a)
	rebuild()

func set_filter(key,value):
	filters[key]=value
	if key=="kind":filters.part=0
	filters.page=0
	filters.key=""
	filter_results()

func reset_all():
	for k in ["kind","job","lv","rank","part","page"]:filters[k]=0
	set_filter("search","")

func select_row(key):
	filters.key=key
	rebuild()

func jump(index):
	filters.page=index
	filters.key=""
	rebuild()

func option(key,labels,x,y,w):
	var b=OptionButton.new()
	b.fit_to_longest_item=false
	b.clip_text=true
	b.add_theme_font_size_override("font_size",16)
	for state in ["normal","hover","pressed","focus"]:
		b.add_theme_stylebox_override(state,host.skin("165449" if filters[key] else "18384a","4d8b83" if filters[key] else "385968",7,6))
	var menu=b.get_popup()
	menu.max_size=Vector2i(460,420)
	menu.add_theme_font_size_override("font_size",18)
	menu.add_theme_constant_override("v_separation",12)
	for label in labels:b.add_item(label)
	b.select(filters[key])
	b.item_selected.connect(func(idx):set_filter(key,idx),CONNECT_DEFERRED)
	at(body,b,x,y,w,39)

func edit_text(x,y,w,placeholder,initial):
	var e=host.entry(body,placeholder,initial)
	e.custom_minimum_size=Vector2.ZERO
	e.add_theme_font_size_override("font_size",17)
	e.position=Vector2(x,y)
	e.size=Vector2(w,41)
	e.clear_button_enabled=w>100
	return e

func rebuild():
	if not host.g.gm.get(host.p.id,false):
		host.close_panel()
		return
	p=host.p
	if body!=surface:
		surface.remove_child(body)
		body.queue_free()
	body=at(surface,Control.new(),0,0,SIZE.x,SIZE.y)
	block(0,0,1104,612,"0b1d2b","bd9a61",16)
	block(756,66,332,530,"112b39","436271",12)
	caption("GM   ตารางไอเทม",23,9,238,46,25,GOLD)
	caption("สำเนาชั่วคราว • แยกจากเซฟหลัก" if host.local_source else "เซิร์ฟเวอร์ทดสอบ",254,12,276,40,16,MINT)
	if host.local_source:control("กลับตัวละครเดิม",534,12,161,41,host.exit_test,2)
	control("คำสั่ง GM",705,12,124,41,host.open_panel.bind("ผู้ดูแล"))
	control("กระเป๋า",839,12,124,41,host.open_panel.bind("กระเป๋า"))
	control("ปิด",973,12,114,41,host.close_panel,3)
	for j in 3:
		var title=["ทั้งหมด","ชุดเกราะ","อาวุธ"][j]
		var number=entries.size() if j==0 else counts[categories[j]]
		control(title+"  "+str(number),17+137*j,67,131,41,set_filter.bind("kind",j),2 if filters.kind==j else 0,16)
	input=edit_text(432,67,224,"ชื่อ หรือรหัสไอเทม",filters.search)
	input.max_length=64
	input.text_submitted.connect(func(value):set_filter("search",value),CONNECT_DEFERRED)
	control("ค้นหา",663,67,79,41,func():set_filter("search",input.text),2)
	var kinds=[]
	for name in categories:kinds.append(NAMES.get(name,name))
	option("kind",kinds,17,116,145)
	option("job",professions,168,116,161)
	option("lv",levels,335,116,134)
	option("rank",GRADES,475,116,122)
	option("part",parts,603,116,139)
	var pages=maxi(1,ceili(matches.size()/float(ROWS)))
	filters.page=clampi(filters.page,0,pages-1)
	var from_index=filters.page*ROWS
	page_area(Rect2(17,192,725,44*ROWS),filters.page,pages,jump)
	caption("ไอเทม  ·  "+str(matches.size())+" รายการ",28,158,286,33,16,MINT)
	caption("ชิ้นส่วน",336,158,98,33,15,SUB)
	caption("อาชีพ",451,158,140,33,15,SUB)
	centre("เลเวล",587,158,60,33,15,SUB)
	centre("ระดับ",650,158,86,33,15,SUB)
	if not matches:
		centre("ไม่พบไอเทมที่ตรงกับตัวกรอง",18,300,720,45,21,SUB)
		control("ล้างตัวกรอง",290,351,176,45,reset_all,2)
	else:
		var rows=matches.slice(from_index,from_index+ROWS)
		if not rows.any(func(a):return a.id==filters.key):filters.key=rows[0].id
		for j in rows.size():draw_row(rows[j],192+44*j)
		draw_record(d.items[filters.key])
	control("ล้างตัวกรอง",17,551,128,43,reset_all)
	disable(control("«",154,551,54,43,jump.bind(0)),filters.page==0)
	disable(control("‹",215,551,61,43,jump.bind(filters.page-1)),filters.page==0)
	centre("หน้า %d / %d"%[filters.page+1,pages],282,551,175,43,17,TEXT)
	disable(control("›",463,551,61,43,jump.bind(filters.page+1)),filters.page>=pages-1)
	disable(control("»",531,551,54,43,jump.bind(pages-1)),filters.page>=pages-1)
	caption("กระเป๋า  %d / %d"%[p.bag.size(),d.balance.bag],591,551,149,43,16,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)

func icon_at(a,x,y,w):
	var frame=block(x,y,w,w,"0a1d2a",RARITY[a.get("rarity",0)],6)
	var shape="potion" if "restore" in a else "crystal" if a.id in ["sun","moon"] else "item"
	artwork(frame,shape,TINT.get(a.id,RARITY[a.get("rarity",0)]),icon_texture(a.icon_path) if shape=="item" else null)

func draw_row(a,y):
	var rank=a.get("rarity",1)
	var b=control("",17,y,725,41,select_row.bind(a.id),2 if a.id==filters.key else 4)
	b.set_meta("qa_key","gm_row_"+a.id)
	b.tooltip_text=a.name+"  ·  "+a.id
	icon_at(a,23,y+3,35)
	caption(a.name,66,y,264,41,16,RARITY[rank])
	caption(part(a),336,y,109,41,15,SUB)
	caption(job_name(a),451,y,136,41,15)
	centre(str(a.level),587,y,60,41,17,GOLD)
	centre(GRADES[rank] if "slot" in a else "—",650,y,86,41,15,RARITY[rank])

func grant(op):
	if not host.g.gm.get(host.p.id,false):return
	if op=="item":
		if not amount.text.is_valid_int() or int(amount.text)<1 or int(amount.text)>999:
			host.toast("กรอกจำนวน 1–999")
			return
		filters.qty=int(amount.text)
	host.action("gm",op,filters.qty if op=="item" else 1,filters.key)

func draw_record(a):
	var rank=a.get("rarity",1)
	icon_at(a,773,84,65)
	caption(a.name,848,78,223,56,18,RARITY[rank],HORIZONTAL_ALIGNMENT_LEFT,true)
	caption(a.id,848,133,220,24,14,SUB)
	caption(NAMES.get(a.kind,a.kind)+"  ·  "+part(a),774,166,298,31,18,GOLD)
	caption(job_name(a)+"  ·  Lv. "+str(a.level),774,198,298,29,17,MINT)
	block(774,234,293,1,"395261")
	var details=[]
	if "slot" in a:
		if a.attack_max:details.append("โจมตี  %d–%d"%[a.attack_min,a.attack_max])
		if a.defense_max:details.append("ป้องกัน  %d–%d"%[a.defense_min,a.defense_max])
		if a.hp:details.append("พลังชีวิต  +"+str(a.hp))
		details.append(GRADES[rank]+"  ·  "+a.source)
		if a.two:details.append("ใช้อาวุธสองมือ")
	elif "restore" in a:details.append("ฟื้นฟู "+a.restore.to_upper()+" %d%%"%roundi(a.amount*100))
	elif "growth" in a:details.append("เติบโต +"+str(d.growth.points[a.growth]))
	elif a.id in d.tickets:details.append("สิทธิ์เข้าแผนที่ %d วัน"%d.tickets[a.id].days)
	else:details.append(a.source)
	caption("\n".join(details),774,239,295,112,17,TEXT)
	caption("จำนวน",774,361,68,43,17,SUB)
	amount=edit_text(844,362,88,"1–999",str(filters.qty))
	amount.max_length=3
	for i in [1,10]:
		control("×"+str(i),938+(61 if i==10 else 0),362,57,41,func():amount.text=str(i);filters.qty=i,0,16)
	control("รับเข้ากระเป๋า",773,415,297,47,grant.bind("item"),1,19)
	if "slot" in a:
		var pair=a.kind in ["เกราะ","แฟชั่น"]
		control("สวมทันที",773,471,140 if pair else 297,47,grant.bind("try"),2)
		if pair:control("สวมทั้งชุด",921,471,149,47,grant.bind("try_set"),2)
		caption("ลองได้ทุกอาชีพและเลเวล\nของเดิมจะเก็บในกระเป๋าหรือคลัง",774,527,298,57,15,SUB)
	elif a.id in d.pets or a.id in d.mounts or a.id in d.tickets or a.kind in ["ยา","อาหาร"] or a.id in ["return","reset","reskill"]:
		control("ใช้ทันที",773,471,297,47,grant.bind("try"),2)
		caption("ทดลองใช้ได้ซ้ำโดยไม่หักของในกระเป๋า",774,525,295,56,15,SUB,HORIZONTAL_ALIGNMENT_LEFT,true)
	else:
		caption("วัตถุดิบสำหรับคราฟต์หรือบริการ\nรับเข้ากระเป๋าเพื่อนำไปใช้",774,472,295,85,16,SUB)
