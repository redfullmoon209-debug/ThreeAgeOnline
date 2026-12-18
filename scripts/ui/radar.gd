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
	if p.map<6:
		var city=game.d.maps[p.map]
		ring(Vector2(city.town_x,city.town_z),zoom,Color("998d70"),1.4)
		ring(Vector2(city.safe,city.safe_z),zoom,Color("ff4959"),1.8)
	for id in game.actors:
		if id==p.id or id.begins_with("n"):continue
		var a=game.actors[id]
		var delta=(Vector2(a.position.x,a.position.z)-p.pos).rotated(game.yaw)*zoom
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
