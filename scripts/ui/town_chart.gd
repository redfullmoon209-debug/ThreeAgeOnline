extends Control
# A north-up inset, drawn from the same coordinates as terrain and the server.
var game
var records=[]
var city
var origin=Vector2(414,199)
var units=4.8
var font
const OFFSETS={10:Vector2(81,8),5:Vector2(14,-47),14:Vector2(14,47),7:Vector2(-41,-43),8:Vector2(-91,-22),9:Vector2(-84,21),1:Vector2(48,-46),0:Vector2(90,-16),11:Vector2(90,19),12:Vector2(-68,25),13:Vector2(68,25)}

func setup(scene,jump):
	game=scene
	city=scene.d.maps[scene.p.map]
	font=scene.font
	if city.id<4:
		origin=Vector2(376,168)
		units=134.0/city.safe
	custom_minimum_size=Vector2(752,336)
	for role in city.services:
		var loc=scene.d.spawn_points[scene.g.npc_key(city.id,role)]
		var tint=Color(loc.color)
		var dot=origin+Vector2(loc.x,loc.z)*units
		var anchor=dot+OFFSETS[role]
		if city.id<4:
			var rows=[[8,1,10,12,14,7],[0,9,13,11,5]] if city.id==0 else [[5,7,9,10],[8,14,11]]
			var bank=int(role in rows[1])
			var order=rows[bank]
			anchor=Vector2(93 if bank==0 else 659,168+(order.find(role)-(order.size()-1)*.5)*51)
		var label=scene.npc_names[role]
		if city.id==0 and role==8:label="ตีบวก / คราฟต์"
		var fn=scene.travel.bind(role) if jump else scene.visit.bind(role)
		var b=scene.button(self,label,fn,0)
		b.custom_minimum_size=Vector2(113 if role in [7,10,14] else 99,37)
		b.add_theme_font_size_override("font_size",16)
		b.add_theme_color_override("font_color",tint.lightened(.27))
		b.add_theme_stylebox_override("normal",scene.skin("143448",loc.color,12,4))
		b.size=b.get_combined_minimum_size()
		b.position=anchor-b.size*.5
		if jump and role==14: b.disabled=true
		records.append([dot,anchor,tint])

func ellipse(axes,fill,outline,width):
	var points=PackedVector2Array()
	for i in 96: points.append(origin+Vector2.from_angle(TAU*i/96)*axes*units)
	draw_colored_polygon(points,fill)
	points.append(points[0])
	draw_polyline(points,outline,width,true)

func _draw():
	if not game:return
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b202d"))
	for i in range(0,int(size.x),32): draw_line(Vector2(i,0),Vector2(i,size.y),Color("aecbdf0c"))
	for i in range(0,int(size.y),32): draw_line(Vector2(0,i),Vector2(size.x,i),Color("aecbdf0c"))
	if city.id<4:
		if city.id==0:
			ellipse(Vector2.ONE*city.safe,Color("214c4e"),Color("ff6466"),2)
			for radius in [20,44,85,120]:
				draw_arc(origin,radius*units,0,TAU,96,Color("55857c"),4,true)
			for axis in [Vector2.UP,Vector2.RIGHT]:
				draw_line(origin-axis*134,origin+axis*134,Color("bfac7b"),5,true)
			for angle in 4:
				draw_circle(origin+Vector2.from_angle(angle*PI*.5)*134,5,Color("ffcf82"))
			draw_string(font,Vector2(250,24),"เหนือ • ช่างและคราฟต์",HORIZONTAL_ALIGNMENT_CENTER,250,16,Color("ffdb97"))
			draw_string(font,Vector2(250,323),"ใต้ • ยาและของเริ่มต้น",HORIZONTAL_ALIGNMENT_CENTER,250,16,Color("ffdb97"))
		else:draw_outpost()
	else:draw_ticket()
	for rec in records:
		draw_line(rec[0],rec[1],rec[2],1.5,true)
		draw_circle(rec[0],8,Color("09212e"))
		draw_circle(rec[0],5,rec[2],true,-1,true)
	var you=origin+game.p.pos*units
	if (game.g.in_town(game.p) if city.id<4 else Rect2(Vector2.ZERO,size).has_point(you)):
		draw_arc(you,11,0,TAU,32,Color.WHITE,2,true)
		draw_circle(you,5,Color.WHITE)
	else:
		draw_string(font,Vector2(238,302),"คุณอยู่นอกผังเมือง",HORIZONTAL_ALIGNMENT_CENTER,276,16,Color("e8dcb8"))

func draw_outpost():
	var rect=Rect2(origin-Vector2.ONE*134,Vector2.ONE*268)
	draw_rect(rect,Color("214c4e"))
	for road in game.g.land.areas[city.id].roads:
		var pts=PackedVector2Array()
		for v in road:pts.append(origin+Vector2(v[0],v[1]).clamp(Vector2.ONE*(-city.safe),Vector2.ONE*city.safe)*units)
		draw_polyline(pts,Color("49817e"),city.road*units*.62)
	draw_rect(rect,Color("ff6466"),false,2)
	draw_string(font,Vector2(250,25),"เขตปลอดภัย  %d × %d ม."%[city.safe*2,city.safe*2],HORIZONTAL_ALIGNMENT_CENTER,250,16,Color("ffdb97"))

func draw_ticket():
	ellipse(Vector2(city.town_x,city.town_z),Color("284e52"),Color("080f19"),6)
	ellipse(Vector2(city.town_x,city.town_z),Color("294950"),Color("b5ac81"),1.1)
	for rec in records: draw_line(origin,rec[0],Color("b9d5bd39"),3,true)
	ellipse(Vector2(city.safe,city.safe_z),Color("1a434b"),Color("ff4657"),3)
	draw_string(font,Vector2(236,40),"เมือง",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("efd89e"))
	draw_circle(Vector2(224,34),5,Color("b5ac81"))
	draw_string(font,Vector2(330,40),"เขตปลอดภัย",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("ff96a0"))
	draw_arc(Vector2(317,34),5,0,TAU,24,Color("ff4657"),2)
	draw_string(font,Vector2(481,40),"ตำแหน่งของคุณ",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("def6ff"))
	draw_circle(Vector2(469,34),5,Color.WHITE)
