extends Control
var game
func _draw():
	if not game or not game.p:return
	var r=size.x/2
	var c=size*.5
	draw_circle(c,r,Color("0e2539df"))
	draw_arc(c,r-2,0,TAU,64,Color("dabd81"),2)
	var p=game.p
	draw_circle(c,24,Color("328c8133"))
	var north=Vector2.UP.rotated(game.yaw)
	draw_line(c+north*(r-10),c+north*(r-3),Color.WHITE,3)
	for id in game.actors:
		var a=game.actors[id]
		var delta=(Vector2(a.position.x,a.position.z)-p.pos).rotated(game.yaw)*1.96
		if delta.length()<r-3: draw_circle(c+delta,3 if id!=p.id else 5,Color("ffcc65") if id.begins_with("n") else Color("93f3dc") if id.begins_with("p") else Color("fa8482"))
