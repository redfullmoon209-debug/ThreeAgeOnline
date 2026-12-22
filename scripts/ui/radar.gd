extends Control
var game

func ring(axes,scale_factor,ink,width):
	var c=size*.5
	var last
	for i in 81:
		var point=(Vector2.from_angle(TAU*i/80)*axes-game.p.pos).rotated(game.yaw)*scale_factor
		if last!=null and maxf(point.length(),last.length())<c.x-3:
			draw_line(c+last,c+point,ink,width,true)
		last=point

func segment(a,b,zoom,ink,width):
	var c=size*.5
	var start=(a-game.p.pos).rotated(game.yaw)*zoom
	var end=(b-game.p.pos).rotated(game.yaw)*zoom
	var step=end-start
	var distance=step.length()
	if distance<.01:return
	var dir=step/distance
	var mid=-dir.dot(start)
	var length2=pow(c.x-4,2)-(start+dir*mid).length_squared()
	if length2<=0:return
	var delta=sqrt(length2)
	var lo=maxf(0,mid-delta)
	var hi=minf(distance,mid+delta)
	if hi>lo:draw_line(c+start+dir*lo,c+start+dir*hi,ink,width,true)

func _draw():
	if not game or not game.p:return
	var r=size.x/2
	var c=size*.5
	draw_circle(c,r,Color("0e2539ed"))
	draw_arc(c,r-2,0,TAU,64,Color("dabd81"),2)
	var p=game.p
	var north=Vector2.UP.rotated(game.yaw)
	draw_line(c+north*(r-10),c+north*(r-3),Color.WHITE,3)
	var zoom=1.22 if p.map<6 and p.pos.length()<75 else 1.96
	if p.map not in [4,5]:
		var area=game.g.land.areas[p.map]
		var at=Vector2.ZERO
		if p.map>=6:
			at=game.g.land.arrival(p.map)
			zoom=.82 if p.map==7 else .57
			ring(Vector2.ONE*area.size*.5,zoom,Color("bfab8c"),2)
			for ob in area.objects:
				if ob[0]=="Cover":
					var point=(Vector2(ob[3],ob[4])-p.pos).rotated(game.yaw)*zoom
					if point.length()<r-5:draw_circle(c+point,4,Color("95a0b6"))
		else:
			if game.g.safe(p):zoom=.42 if p.map==0 else 1.1
			for path in area.roads:
				for j in range(1,path.size()):
					var a=path[j-1]
					var b=path[j]
					segment(Vector2(a[0],a[1]),Vector2(b[0],b[1]),zoom,Color("98b7b24f"),3)
			for gate in area.portals:
				var point=(Vector2(gate[0],gate[1])-p.pos).rotated(game.yaw)*zoom
				if point.length()<r-5:draw_circle(c+point,3,Color("ce94ff"))
		if p.map==0:ring(Vector2.ONE*area.safe,zoom,Color("ff6370"),1.7)
		for axis in ([] if p.map==0 else [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]):
			var side=axis.orthogonal()
			segment(at+(axis+side)*area.safe,at+(axis-side)*area.safe,zoom,Color("ff6370"),1.7)
	else:
		var city=game.d.maps[p.map]
		ring(Vector2(city.town_x,city.town_z),zoom,Color("998d70"),1.4)
		ring(Vector2(city.safe,city.safe_z),zoom,Color("ff4959"),1.8)
	if p.map==8:
		for id in game.g.active:
			var unit=game.g.chars[id]
			if unit.map!=8 or id==p.id or unit.hp<=0:continue
			var dot=(unit.pos-p.pos).rotated(game.yaw)*zoom
			if dot.length()<r-4:draw_circle(c+dot,2.6,Color("70dfff" if game.g.allies(p,unit) else "ff4141"))
	for id in game.actors:
		if id==p.id or id.begins_with("n") or id.begins_with("spar_"):continue
		var a=game.actors[id]
		var delta=(Vector2(a.position.x,a.position.z)-p.pos).rotated(game.yaw)*zoom
		if p.map==8 and id in game.g.chars:continue
		if delta.length()<r-4:draw_circle(c+delta,2.1,Color("93f3dc") if id.begins_with("p") else Color("fa8482"))
	for role in game.g.services(p.map):
		var k=game.g.npc_key(p.map,role)
		var delta=(game.npc_pos(role)-p.pos).rotated(game.yaw)*zoom
		if delta.length()>=r-6:
			if role!=10 and k!=game.goal:continue
			delta=delta.limit_length(r-7)
		draw_circle(c+delta,4.3,Color("07131c"))
		draw_circle(c+delta,3.25,Color(game.d.spawn_points[k].color))
		if k==game.goal: draw_arc(c+delta,6,0,TAU,20,Color.WHITE,1.5)
	draw_circle(c,3.6,Color.WHITE)
