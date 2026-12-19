extends RefCounted
# Normalized curved tile roof. A single mesh serves the stalls, watchtowers,
# palace roofs and distant pagodas. Each eave flares upwards at both ends.
static func eaves():
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var frame=Basis(Vector3.UP,i*PI*.5)
		var last=[]
		for k in 9:
			var x=k/4.0-1.0
			var tip=pow(absf(x),4)*.22
			var row=[]
			for p in [Vector3(.49*x,-.5+tip,.49),Vector3(.5*x,-.41+tip,.5),Vector3(.31*x,-.17+tip*.48,.31),Vector3(.17*x,.14+tip*.1,.17),Vector3(.09*x,.5,.09)]:
				row.append(frame*p)
			if k:
				for j in 4:
					for v in [last[j],last[j+1],row[j+1],last[j],row[j+1],row[j]]:
						surface.set_color(Color("ffe0a3") if j==0 else Color.WHITE.darkened(.09 if k%2 else .0))
						surface.add_vertex(v)
			last=row
	surface.generate_normals()
	surface.index()
	return surface.commit()

const OAK="6b3726"
const RED="a8442f"
const INK="243f4c"
const JADE="257168"
const GOLD="eeb65d"
const LAMP="ffdf88"
var batch
var origin
var yaw
var roof

func _init(host):
	batch=host

func part(kind,x,y,z,w,h,d,c,turn=0.0):
	var pt=origin+Vector2(x,z).rotated(yaw)
	batch.add_shape(kind,pt.x,pt.y,w,d,h,Color(c),y,yaw+turn)

func hall(w,d,h):
	part("Box",0,0,0,w,h,d,"ebcb94")
	part("Box",0,0,0,w+.24,1.25,d+.24,"556575")
	part("Box",0,1.18,0,w+.3,.16,d+.3,GOLD)
	for side in [-1,1]:
		for s in [-1,1]:
			part("Box",s*w*.48,1,side*d*.49,.62,h,.62,RED)
			part("Box",s*w*.48,h-.81,side*d*.49,.9,.57,.9,GOLD)
		for j in [-1,0,1]:
			part("Box",w*.26*j,1.3,side*d*.502,w*.19,h*.54,.17,OAK)
			part("Box",w*.26*j,1.57,side*(d*.5+.1),w*.15,h*.43,.1,LAMP if j else INK)
			part("Box",w*.26*j,1.57,side*(d*.5+.18),.16,h*.44,.12,RED)
			part("Box",side*w*.501,h*.35,d*.26*j,.24,h*.36,d*.15,INK)
			part("Box",side*(w*.5+.14),h*.4,d*.26*j,.09,h*.25,d*.12,"eda961")
	part("Box",0,h-.36,0,w+.65,.42,d+.65,OAK)
	part("Box",0,h-.08,0,w+1,.17,d+1,GOLD)
	part("Eave",0,h,0,w+3,h*.54,d+3,roof)
	part("Box",0,h*1.53,0,w*.26,.26,d*.21,GOLD)
	part("Cone",0,h*1.53,0,.69,1.45,.69,GOLD)

# The four uprights, three shelves and open counter adapt the old survivor shop proportions.
func stall(role):
	part("Box",0,.0,0,6.85,.26,4.6,"96694a")
	for x in [-3.25,3.25]:
		for z in [-2.18,2.18]:
			part("Box",x,0,z,.54,.52,.54,INK)
			part("Cylinder",x,.45,z,.28,3.4,.28,RED)
			part("Cylinder",x,3.34,z,.48,.37,.48,GOLD)
		part("Box",x*.86,2.53,2.42,.5,.73,.5,LAMP)
		part("Box",x*.86,2.42,2.42,.56,.12,.56,RED)
		part("Box",x*.86,3.23,2.42,.6,.16,.6,INK)
	part("Box",0,.25,-2.2,6.4,3.15,.18,OAK)
	part("Box",0,.22,1.67,5,1,.78,RED)
	part("Box",0,1.22,1.67,5.4,.14,1,INK)
	for y in [.55,1.43,2.31]:
		part("Box",0,y,-1.69,5.75,.13,.74,"c48b56")
		for j in 7:
			var x=(j-3)*.73
			var ink=[JADE,LAMP,RED,"d3eff0","b386de"][(role+j+int(y))%5]
			part("Cylinder" if role==5 else "Box",x,y+.13,-1.69,.45,.36+(j%3)*.11,.42,ink)
	part("Box",0,3.45,0,7,.24,4.9,GOLD)
	part("Eave",0,3.63,0,8.6,2.35,6.4,roof)
	for i in 9:part("Box",(i-4)*.62,3.04,2.42,.6,.5,.09,roof if i%2 else "ffe3a5")
	if role==8:
		part("Box",0,1.34,1.7,.53,.37,.5,INK)
		part("Box",0,1.71,1.7,1.4,.29,.57,"41515e")
	elif role==9:
		for x in [-1.4,1.3]:
			part("Box",x,1.34,1.7,1.2,.74,.68,OAK)
			part("Box",x,1.34,1.7,.22,.77,.72,GOLD)

func tower(h):
	part("Box",0,0,0,8,h,8,"55677b")
	for i in 3:part("Box",0,1+i*3.75,0,8.3,.34,8.3,"99a696")
	part("Box",0,h-.3,0,9.1,.44,9.1,GOLD)
	part("Eave",0,h,0,12,4.3,12,JADE)
	part("Cone",0,h+4.2,0,1.45,3.4,1.45,GOLD)

func build(ob,base):
	var kind=ob[0]
	origin=Vector2(ob[3],ob[4])
	yaw=deg_to_rad(ob[9])
	roof=([JADE,"305277","b34832","407354"][int(absf(origin.x+origin.y))%4] if batch.region!=5 else "bedde6")
	if kind=="Station":
		hall(ob[5],ob[6],ob[7])
	elif kind.begins_with("Shop"):
		stall(int(kind.trim_prefix("Shop")))
	elif kind=="GatePost":tower(ob[7])
	elif kind=="Ruin":
		part("Box",0,base-3,0,5.96,2.7,5.96,"465366")
		for i in [-1,1]:
			part("Box",i*2.45,base-2,0,.61,7.58,6.3,"314657")
			part("Box",0,base+3.73,i*3,5.1,.43,.29,"243143")
			for j in [-1,1]:
				part("Box",j*1.54,base+2.05,i*3,.64,1.06,.24,"1c3449")
				part("Box",j*1.54,base+1.91,i*3,.8,.16,.48,"d8f5ff")
		for i in 3:
			part("Box",0,base-.4+i*1.85,0,6,1.84,6,"526783" if i%2 else "64778d")
		for x in [-2.28,2.28]:
			var top=9.3 if x<0 else 7.25
			part("Box",x,base+5,0,1.42,top-5,5.85,INK)
			part("Box",x,base+top,0,1.7,.44,6.2,"eafaff")
			for j in 3:part("Cone",x+.29*j,base+top-.1,2.59-j,1,1+j,1,"8cdef5")
		part("Box",0,base+5.05,0,6.42,.52,6.38,"eafaff")
		part("Box",0,base+.33,3,2,3.2,.12,"273547")
		for j in 6:part("Box",(j-2.5)*.32,base+.35,3.1,.12,2.9,.12,"677990")
	elif kind=="Rubble":
		for j in 6:
			var h=1.4+1.5*cos(j*1.4)*cos(j*1.4)
			part("Box",(j-2.5)*2,base-4,0,1.97,h+3.45,2,"56687f")
			part("Box",(j-2.5)*2,base+h-.55,0,2,.32,2.26,"e5f6ff")
	elif kind=="Lighthouse":
		for i in 5:part("Cylinder",0,i*2.2,0,5-i*.4,2.2,5-i*.4,RED if i%2 else "fff2d2")
		part("Cylinder",0,11,0,5,.6,5,INK)
		part("Cylinder",0,11.6,0,2.9,2.7,2.9,LAMP)
		part("Eave",0,14.3,0,5.5,3,5.5,JADE)
	else:return false
	return true
