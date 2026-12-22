extends Control
# The slot artwork is independent of the input hitbox. Coordinates use a 64 unit tile.
var glyph=""
var tint=Color.WHITE
var icon
var locked=false
var legendary=false
var sparkle=0.0

func configure(key,col,texture=null):
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	glyph=key
	tint=Color(col)
	icon=texture
	set_process(false)
	queue_redraw()

func glint():
	legendary=true
	set_process(true)

func _process(dt):
	sparkle=fmod(sparkle+dt*.41,1.0)
	queue_redraw()

func line(points,color,width=2.6):
	draw_polyline(PackedVector2Array(points),color,width,true)

func poly(points,color):
	draw_colored_polygon(PackedVector2Array(points),color)

func star(c,r,col):
	var points=[]
	for i in 8:points.append(c+Vector2.from_angle(i*PI/4)*r*(1 if i%2==0 else .27))
	poly(points,col)

func _draw():
	draw_set_transform(Vector2.ZERO,0,size/64.0)
	var c=Vector2(32,32)
	var ivory=Color("fff1c7")
	var hi=tint.lightened(.55)
	var deep=tint.darkened(.53)
	if glyph!="empty":
		for i in range(8,0,-1):draw_circle(c,3.6*i,Color(tint,.044))
	if icon:
		draw_texture_rect(icon,Rect2(0,0,64,64) if icon is AtlasTexture else Rect2(9,9,46,46),false)
	elif glyph=="potion":
		draw_circle(Vector2(32,37),17,Color("092636"))
		draw_circle(Vector2(32,37),15,hi)
		draw_circle(Vector2(32,37),13,deep)
		draw_circle(Vector2(31,36),11,tint)
		draw_circle(Vector2(27,31),4,Color("fffdf4",.82))
		draw_rect(Rect2(26,14,12,10),hi)
		draw_rect(Rect2(25,10,14,6),Color("ba6738"))
		draw_rect(Rect2(23,15,18,4),ivory)
		line([Vector2(18,41),Vector2(31,47),Vector2(46,41)],ivory,1.8)
		star(Vector2(36,40),6,ivory)
	elif glyph=="crystal":
		poly([Vector2(12,24),Vector2(25,12),Vector2(44,13),Vector2(53,28),Vector2(33,52)],deep)
		poly([Vector2(12,24),Vector2(25,12),Vector2(44,13),Vector2(38,25)],hi)
		poly([Vector2(12,24),Vector2(38,25),Vector2(33,52)],tint)
		poly([Vector2(25,24),Vector2(38,25),Vector2(33,52)],hi)
		star(Vector2(42,19),8,ivory)
	elif glyph!="empty":
		draw_arc(c,23,.3,4.5,38,Color(tint,.6),1.4,true)
		draw_arc(c,20,3.6,7.0,32,Color(hi,.55),1.5,true)
		match glyph:
			"taunt","aura":
				for i in range(3):
					draw_arc(c,9.0+6*i,-.86,.86,18,tint,3.3,true)
					draw_arc(c,9.0+6*i,PI-.86,PI+.86,18,tint,3.3,true)
				star(c,12,ivory)
			"finish","smash","quake","weaken":
				line([Vector2(12,44),Vector2(21,40),Vector2(28,46),Vector2(35,40),Vector2(45,46),Vector2(52,42)],hi,2.7)
				line([Vector2(14,31),Vector2(32,37),Vector2(50,31)],tint,3.1)
				poly([Vector2(26,11),Vector2(38,11),Vector2(37,22),Vector2(45,20),Vector2(32,34),Vector2(19,20),Vector2(27,22)],tint)
				line([Vector2(32,13),Vector2(32,28)],ivory,2.3)
			"reflect","guard":
				for side in [-1,1]:
					var v=Vector2(side,0)
					line([c-v*17+Vector2.UP*16,c+v*15+Vector2.DOWN*16],hi,4.0)
					line([c+v*4+Vector2.DOWN*16,c+v*16+Vector2.DOWN*4],tint,4.3)
				star(c,9,ivory)
			"stun","punch","flurry":
				for i in 3:
					var a=Vector2.from_angle(TAU*i/3-.76)
					star(c+a*15,9,tint)
				star(c,10,hi)
				draw_arc(c,20,2.68,4.45,14,tint,2.7,true)
			"heal","groupheal","revive","cleanse":
				for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
					var side=dir.orthogonal()
					poly([c+side*5,c+dir*14+side*5,c+dir*20,c+dir*14-side*5,c-side*5],tint)
				star(c,12,ivory)
			"bolt","storm","chaos","mind","burst":
				poly([Vector2(37,9),Vector2(15,36),Vector2(29,34),Vector2(23,54),Vector2(49,24),Vector2(35,27)],tint)
				line([Vector2(37,11),Vector2(20,32),Vector2(33,30),Vector2(25,49)],ivory,2.2)
			"fire","inferno","frenzy","tiger","power","str":
				poly([Vector2(16,36),Vector2(17,23),Vector2(24,31),Vector2(33,9),Vector2(47,29),Vector2(49,40),Vector2(38,51),Vector2(25,49)],tint)
				poly([Vector2(24,42),Vector2(34,24),Vector2(40,43),Vector2(32,50)],ivory)
			"ice","frost","earth","root","poison":
				for i in 3:
					var v=Vector2.from_angle(i*PI/3+.52)
					line([c-v*19,c+v*19],tint,3.0)
					for j in [-1,1]:
						var end=c+v*j*15
						line([end-v*j*6+v.orthogonal()*6,end,end-v*j*6-v.orthogonal()*6],hi,2.2)
				star(c,11,ivory)
			"armor","barrier","absorb","sta":
				var shield=[Vector2(32,12),Vector2(48,19),Vector2(44,39),Vector2(32,51),Vector2(20,39),Vector2(16,19)]
				poly(shield,tint)
				poly([shield[0],shield[1],shield[2],shield[3]],deep)
				shield.append(shield[0])
				line(shield,hi)
				star(c,12,ivory)
			"spin","cross","wind","blink","agility","haste","evade","dex","spirit":
				for i in 3:
					var ang=i*TAU/3
					draw_arc(c+Vector2.from_angle(ang)*5,14,ang-1.3,ang+1.2,24,tint,4.5,true)
					draw_arc(c,22,ang-.6,ang+.9,14,hi,1.5,true)
				star(c,10,ivory)
			"arrow","rain","pierce","fan","hawk","throw","thrust","ambush":
				line([Vector2(15,49),Vector2(42,22)],ivory,3.5)
				poly([Vector2(22,20),Vector2(51,13),Vector2(43,42),Vector2(38,26)],tint)
				line([Vector2(23,20),Vector2(50,14),Vector2(43,40)],ivory,2)
				line([Vector2(16,33),Vector2(31,48)],tint,3.8)
			"sight","focus","mark","int":
				line([Vector2(11,32),Vector2(32,20),Vector2(53,32),Vector2(32,44),Vector2(11,32)],tint,3)
				draw_circle(c,10,hi)
				draw_circle(c,6,deep)
				star(c,4,ivory)
			_:
				for i in (2 if glyph in ["twin","double"] else 1):
					var dx=i*10-4
					var a=Vector2(19+dx,45)
					poly([a,Vector2(39+dx,16),Vector2(53+dx,11),Vector2(48+dx,25),a+Vector2(5,3)],tint)
					line([a,Vector2(51+dx,13)],ivory,2)
					line([a+Vector2(-5,-10),a+Vector2(10,5)],hi,3.2)
					line([a-Vector2(4,-4),a],ivory,4.5)
		star(Vector2(49,12),4,ivory)
	if locked:
		draw_rect(Rect2(5,11,13,10),Color("ffd384"))
		draw_arc(Vector2(11.5,11),4,PI,TAU,10,Color("ffd384"),2,true)
		draw_circle(Vector2(11.5,16),1.7,Color("193343"))
	if legendary:
		var path=[Vector2(5,2),Vector2(62,5),Vector2(59,62),Vector2(2,59),Vector2(5,2)]
		var i=floori(sparkle*4)
		var at=path[i].lerp(path[i+1],sparkle*4-i)
		draw_circle(at,5,Color("ff96605c"))
		star(at,5,ivory)
