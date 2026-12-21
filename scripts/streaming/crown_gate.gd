extends MeshInstance3D
# Decorative north gate. Local +/-10 m piers sit on the two existing 8 m blockers.
# No floor, stair, navigation surface or additional physics body.
const IVORY = Color("fff2d9")
const SHADE = Color("bfc9db")
const GOLD = Color("efb953")
const LIGHT = Color("ffe69b")
const SLATE = Color("334672")
const BLUE = Color("5274ad")
const INK = Color("122950")
const GLASS = Color("49dcff")
const STAR = Color("e0ffff")
var surface := SurfaceTool.new()

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ink: Color):
	surface.set_color(ink)
	for p in [a,b,c,a,c,d]:
		surface.add_vertex(p)

# Closed rectangular section, also used for the gold ribs of the spires.
func beam(a: Vector3, b: Vector3, width: float, depth: float, ink: Color):
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.BACK).normalized()*width*.5
	var v := u.normalized().cross(axis)*depth*.5
	face(a-u-v,a-u+v,a+u+v,a+u-v,ink)
	face(b-u-v,b+u-v,b+u+v,b-u+v,ink)
	for side in [-1,1]:
		var x: Vector3 = side*u
		var z: Vector3 = side*v
		face(a+x-z,a+x+z,b+x+z,b+x-z,ink)
		face(a+x+z,a-x+z,b-x+z,b+x+z,ink)

func block(x,y,z,w,h,d,ink):
	beam(Vector3(x,y,z),Vector3(x,y+h,z),w,d,ink)

func taper(p: Vector3, r, top, h, ink, ribs=false):
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.UP,(i+.5)*PI/4)
		var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1.5)*PI/4)
		var q: Vector3 = p+Vector3.UP*h
		face(p+a*r,q+a*top,q+b*top,p+b*r,ink.darkened(.095*(i%2)))
		if ribs:
			beam(p+a*r,q+a*top,r*.048,r*.048,GOLD)

func turret(x,z,y,r,h):
	var p := Vector3(x,y,z)
	taper(p,r,r,h,IVORY)
	for level in [.08,.67,.93]:
		taper(p+Vector3.UP*h*level,r*1.04,r*1.07,r*.12,GOLD if level==.93 else SHADE)
	for i in 8:
		var n := Vector3.RIGHT.rotated(Vector3.UP,i*PI/4)
		var t := n.cross(Vector3.UP)
		var at: Vector3 = p+n*r*.927+Vector3.UP*h*.71
		for layer in [0,1]:
			var w: Vector3 = t*r*(.19-.085*layer)
			var high: Vector3 = Vector3.UP*h*.14
			face(at-w,at+w,at+w+high,at-w+high,INK if not layer else GLASS)
			face(at-w+high,at+w+high,at+high*1.34,at+high*1.33,INK if not layer else STAR)
			at+=n*.015
	p.y+=h
	taper(p,r,r*1.24,r*.13,GOLD)
	p.y+=r*.13
	taper(p,r*1.24,r*.81,r*.8,BLUE)
	p.y+=r*.8
	taper(p,r*.81,r*.055,r*3.15,SLATE,true)
	taper(p+Vector3.UP*r*3.12,r*.16,.008,r*.98,LIGHT)

func ring(center: Vector3, radius: float, width: float, ink: Color, count=64):
	for i in count:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/count)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/count)
		face(center+a*radius,center+b*radius,center+b*(radius+width),center+a*(radius+width),ink)

func rose(center: Vector3):
	var offset := Vector3.BACK*signf(center.z)*.035
	ring(center,.001,2.85,INK)
	center+=offset
	ring(center,2.82,.29,GOLD)
	ring(center,2.52,.09,LIGHT)
	for i in 12:
		var n := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/12)
		var t := n.cross(Vector3.BACK)*.42
		face(center+n*.6,center+n*1.67+t,center+n*2.41,center+n*1.67-t,GLASS if i%2 else BLUE)
	center+=offset
	ring(center,.47,.14,LIGHT)
	ring(center,.001,.46,STAR)

func arch():
	# A continuous masonry vault above the clear road.
	for i in 24:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,PI*i/24)*6+Vector3.UP*7
		var b := Vector3.RIGHT.rotated(Vector3.BACK,PI*(i+1)/24)*6+Vector3.UP*7
		var z := Vector3.BACK*3.46
		face(a-z,b-z,b+z,a+z,SHADE)
		for side in [-1,1]:
			var c: Vector3 = a+z*side
			var d: Vector3 = b+z*side
			face(c,d,Vector3(d.x,14,d.z),Vector3(c.x,14,c.z),IVORY if i%2 else SHADE)
			beam(c,d,.29,.28,GOLD)
	block(0,13.94,0,13,.4,7.4,GOLD)
	block(0,14.34,0,13,7.5,6.84,IVORY)
	for side in [-1,1]:
		rose(Vector3(0,18,3.46*side))
		for x in [-5,-4,4,5]:
			block(x,15,3.44*side,.6,5.1,.09,INK)
			block(x,15.25,3.51*side,.19,4.68,.08,GLASS)
	block(0,21.78,0,14,.45,7.5,GOLD)
	turret(0,0,22.2,3.65,6)
	for side in [-1,1]:
		turret(side*5,0,22.2,1.59,4.3)

func wing(side):
	var x: float = side*10
	block(x,0,0,8,15,8,IVORY)
	for y in [0,2,6.8,13.9]:
		block(x,y,0,8.1,1.9 if y==0 else .36,8.1,SHADE if y==0 else GOLD)
	for s in [-1,1]:
		for j in [-1,0,1]:
			var at: float = x+j*1.85
			block(at,3,s*4.04,1.21,3.2,.11,SLATE)
			block(at,3.2,s*4.11,.84,2.8,.08,BLUE)
			block(at,7.8,s*4.04,1.27,5.3,.12,INK)
			block(at,8,s*4.14,.62,4.9,.1,GLASS)
			block(at,8,s*4.21,.1,4.9,.05,GOLD)
		for j in [-1,1]:
			block(x+j*3.46,0,s*3.82,.76,15,.67,SHADE)
			turret(x+j*3.25,s*3.23,14.8,.79,4.1)
	turret(x,0,14.9,4.14,10.8)
	# Flanking galleries follow the curved wall above its existing parapet.
	for j in 2:
		var pos := Vector3(side*(24.284+11.931*j),7,3.015*j+.513)
		turret(pos.x,pos.z,pos.y,3.36-j*.69,11.5-j*3.6)
		var start := Vector3(side*12,10.2,0) if j==0 else Vector3(side*24.284,10.2,.513)
		var end := Vector3(pos.x,10.2,pos.z)
		beam(start,end,4.7,3.7,IVORY)
		beam(start+Vector3.UP*2.4,end+Vector3.UP*2.4,.35,4.3,GOLD)
		for k in range(1,8):
			var v := start.lerp(end,k/8.)
			block(v.x,8.5,v.z,.83,3.15,3.82,SLATE)
			block(v.x,8.7,v.z,.38,2.68,3.88,GLASS)

func _init():
	name="CrownGate"
	position=Vector3(0,0,-146)
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	arch()
	wing(1)
	wing(-1)
	var center := Vector3(0,30,-5.5)
	ring(center,14,.56,GOLD,96)
	ring(center,13.52,.13,LIGHT,96)
	ring(center,15,.16,GOLD,96)
	for i in 32:
		var n := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/32)
		var t := n.cross(Vector3.BACK)*(.85 if i%4==0 else .31)
		var p := center+Vector3.BACK*.045
		face(p+n*12.96,p+n*14.26+t,p+n*(16.5 if i%4==0 else 15.4),p+n*14.26-t,LIGHT)
	surface.generate_normals()
	surface.index()
	mesh=surface.commit()
	surface.clear()
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo=true
	stone.vertex_color_is_srgb=true
	stone.cull_mode=BaseMaterial3D.CULL_DISABLED
	stone.roughness=.82
	material_override=stone
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=330
