extends Control
# Draw the playable coordinates, including field roads, actual camps and the external foyer.
var game
var plan
var m
var scale_m
var centre
func setup(scene):
	game=scene
	m=game.p.map
	plan=game.g.land.areas[m]
	custom_minimum_size=Vector2(752,374)
	scale_m=330.0/(plan.size+(plan.safe*2 if m>=6 else 0))
	centre=Vector2(198,187-(plan.safe*scale_m if m>=6 else 0))

func at(v):return centre+Vector2(v[0],v[1])*scale_m
func caption(x,y,text,col="f8de9c"):
	draw_string(game.font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color(col))

func _draw():
	if not game:return
	draw_rect(Rect2(Vector2.ZERO,size),Color("0d2332"))
	var side=Vector2.ONE*plan.size*scale_m
	var h=Vector2.ONE*plan.safe*scale_m
	var safe_at=centre
	if m<4:
		draw_rect(Rect2(centre-side*.5,side),Color("365953"))
		for camp in plan.camps:
			var polygon=PackedVector2Array()
			for pt in camp[1]:polygon.append(at(pt))
			draw_colored_polygon(polygon,Color("996744"))
			polygon.append(polygon[0])
			draw_polyline(polygon,Color("e2a065"),1.2)
		if m==0:draw_circle(centre,h.x,Color("238680"))
		else:draw_rect(Rect2(centre-h,h*2),Color("238680"))
		for path in plan.roads:
			var line=PackedVector2Array()
			for pt in path:line.append(at(pt))
			draw_polyline(line,Color("e6d9b8"),scale_m*plan.width)
		if m==0:
			for pack in game.g.land.capital_packs:
				if pack.slots.size()>1:draw_circle(centre+pack.slots[0]*scale_m,1.12,Color("ffc481bb"))
		for portal in plan.portals:draw_circle(at(portal),4,Color("d5a0ff"))
	else:
		draw_circle(centre,side.x*.5,Color("6b6a79"))
		if m==8:
			draw_arc(centre,12*scale_m,0,TAU,48,Color("ffd361"),2,true)
			caption(398,223,"วงทอง • ชิงธงกลางลาน")
		for ob in plan.objects:
			if ob[0]=="Cover":draw_circle(at([ob[3],ob[4]]),4*scale_m,Color("162735"))
		safe_at+=Vector2.DOWN*(side.y*.5+h.y)
		draw_rect(Rect2(safe_at-h,h*2),Color("238680"))
	if m==0:draw_arc(centre,h.x,0,TAU,96,Color("fa6770"),1.4,true)
	else:draw_rect(Rect2(safe_at-h,h*2),Color("fa6770"),false,1.4)
	draw_circle(centre+game.p.pos*scale_m,5,Color.WHITE)
	caption(398,46,game.d.maps[m].name)
	caption(398,76,("กว้าง %d ม.  •  ถนน %d ม."%[plan.size,plan.width]) if m<4 else "เส้นผ่านศูนย์กลาง %d ม."%plan.size)
	caption(398,106,"เขตปลอดภัยรัศมี %d ม."%plan.safe if m==0 else "เขตปลอดภัย %d × %d ม."%[plan.safe*2,plan.safe*2],"80ded2")
	if m<4:
		var sector=[["ใต้","ตะวันออก","ตะวันตก","เหนือ"],["ใต้","เหนือ"],["ใต้","ตะวันตก","ตะวันออกเฉียงเหนือ"],["ตะวันตก","ตะวันออก"]][m]
		for k in sector.size():
			caption(398,151+32*k,"%s    Lv. %d–%d"%[sector[k],plan.zones[k][0],plan.zones[k][1]],"f6ece0")
		caption(398,290,"พื้นที่สีส้ม • กลุ่มอสูร","efa966")
	else:
		caption(398,151,"พื้นที่ต่อสู้เริ่มเมื่อพ้นประตูใต้")
		caption(398,187,"เสาบังการโจมตี 4 ต้น" if m==7 else "ลานโล่งสำหรับหลบสกิลวงกว้าง")
	caption(398,339,"จุดขาว • คุณ   /   ด้านบน • ทิศเหนือ","c8e0ec")
