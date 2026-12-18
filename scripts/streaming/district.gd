extends Node3D
# Prop format in landscape.json: role, mesh, material, X, Z, width, depth, height,
# base elevation, clockwise yaw in degrees, blocks movement.
const COLORS={"tower":"617888","dark":"38485f","stone":"8a9caa","wood":"ad754e","plaster":"f3ddaf","violet":"986df0","water":"38cbc8","pine":"226c54","roof":"37746e","copper":"ba6039","gold":"ffcc58","rock":"889492"}
var batches={}
var material=StandardMaterial3D.new()
var road_material=StandardMaterial3D.new()
var labels=[]
var field
var region
var half
var track=SurfaceTool.new()
var road_lift=0.0

func _init():
	material.vertex_color_use_as_albedo=true
	material.roughness=.94
	road_material.vertex_color_use_as_albedo=true
	road_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	road_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED

func add_shape(kind,x,z,w,depth,h,ink,y=0.0,angle=0.0):
	var basis=Basis(Vector3.UP,-angle).scaled_local(Vector3(w,h,depth))
	var tr=Transform3D(basis,Vector3(x,y+h*.5,z))
	if not batches.has(kind):batches[kind]=[]
	batches[kind].append([tr,ink])

func flush():
	for kind in batches:
		var model
		match kind:
			"Box":model=BoxMesh.new()
			"Roof":
				model=PrismMesh.new()
				model.size=Vector3.ONE
			_:
				model=CylinderMesh.new()
				model.radial_segments=128 if kind=="Floor" else 8 if kind in ["Rock","Cone"] else 24
				model.rings=1
				model.top_radius=.5
				model.bottom_radius=.5
				model.height=1
				if kind=="Rock":model.top_radius=.28
				if kind=="Cone":model.top_radius=0
		var instance=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=model
		mm.instance_count=batches[kind].size()
		for j in mm.instance_count:
			var row=batches[kind][j]
			mm.set_instance_transform(j,row[0])
			mm.set_instance_color(j,row[1])
		instance.multimesh=mm
		instance.material_override=material
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
	batches.clear()

func sign_at(v,title,ink,high=3.9):
	var sign=Label3D.new()
	sign.text=title
	sign.font=preload("res://assets/thai.ttf")
	sign.font_size=38
	sign.modulate=ink
	sign.outline_size=9
	sign.pixel_size=.0075
	sign.position=field.point(v)+Vector3.UP*high
	sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sign.visibility_range_end=35
	add_child(sign)
	labels.append(sign)

func vertex(v,ink):
	track.set_color(ink)
	track.add_vertex(field.point(v)+Vector3.UP*(.058+road_lift))

func road_path(path,width):
	var radius=width/2.0
	var ink=Color("b79165") if region==0 else Color("dac5a0") if region!=2 else Color("cedbe2")
	var offset=[-radius,-radius+.46,0,radius-.46,radius]
	var prev
	for pair in path:
		var v=Vector2(pair[0],pair[1])
		if prev!=null:
			var side=prev.direction_to(v).orthogonal()
			var count=maxi(1,ceili(prev.distance_to(v)/4))
			for j in count:
				var a=prev.lerp(v,float(j)/count)
				var b=prev.lerp(v,float(j+1)/count)
				for k in 4:
					var tint=ink.lightened(.028*sin(j*3.7)) if k in [1,2] else ink.darkened(.29)
					var l=side*offset[k]
					var r=side*offset[k+1]
					for pos in [a+l,b+l,b+r,a+l,b+r,a+r]:vertex(pos,tint)
		# Rounded junctions have the same clear width as the straight roads.
		road_lift+=.006
		for k in 16:
			vertex(v,ink)
			vertex(v+Vector2.from_angle(TAU*k/16)*radius,ink)
			vertex(v+Vector2.from_angle(TAU*(k+1)/16)*radius,ink)
		road_lift-=.006
		prev=v

func fields(plan):
	track.clear()
	track.begin(Mesh.PRIMITIVE_TRIANGLES)
	for road in plan.roads:
		# Separate crossing paths so their coloured verges do not share a depth plane.
		road_lift=.0 if road.size()>2 else .018 if road[0][0]==road[1][0] or road[0][1]==road[1][1] else .036
		road_path(road,plan.width)
	var lanes=MeshInstance3D.new()
	lanes.mesh=track.commit()
	lanes.material_override=road_material
	lanes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lanes)
	var h=plan.safe
	var names=[["ใต้ • ทุ่งเริ่มต้น 1–15","ตะวันออก 16–25","ตะวันตก 26–35","เหนือ 36–44"],["ใต้ 45–52","ตะวันออก","ตะวันตก","เหนือ 53–59"],["ใต้ 60–66","ตะวันออก 73–79","ตะวันตก 67–72","เหนือ • ทางแยก"],["ใต้ • ทางแยก","ตะวันออก 90–100","ตะวันตก 80–89","เหนือ • ทางแยก"]]
	for k in 4:
		var v=[Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP][k]*h
		sign_at(v,names[region][k],Color("ffebad"),3.25)
		add_shape("Box",v.x,v.y,12 if v.y else .45,.45 if v.y else 12,.03,Color("ff4e53"),.11)
	for pad in plan.portals:
		var pos=Vector2(pad[0],pad[1])
		var name=field.d.maps[pad[2]].name
		sign_at(pos,"วาร์ป • "+name,Color("f0d5ff"))
		for side in [-1,1]:
			add_shape("Cylinder",pos.x+side*3.65,pos.y,.72,.72,2.8,Color("624a95"),field.height(pos.x,pos.y))
			add_shape("Cone",pos.x+side*3.65,pos.y,1.1,1.1,1.5,Color("e0a5fa"),field.height(pos.x,pos.y)+2.8)
	if region==3:sign_at(Vector2(-110,0),"เขตยึดป้อมกิล",Color("ffce78"))

func arena(plan):
	var shade=Color("828899") if region==6 else Color("947979")
	add_shape("Floor",0,0,half*2,half*2,.9,shade,-.9)
	var h=plan.safe
	add_shape("Box",0,half+h,2*h,2*h,.8,Color("4fa89e"),-.8)
	add_shape("Box",0,half-.5,12,1,.8,shade,-.8)
	add_shape("Box",0,half,12,.5,.05,Color("ff5860"))
	for side in [-1,1]:
		add_shape("Box",side*7,half+1,2,2,5,Color("344965"))
		add_shape("Box",side*7,half+1,1.5,1.5,.65,Color("ffd569"),5)
		add_shape("Box",side*(h+.45),half+h,.9,h*2,1.4,shade)
		add_shape("Box",side*(h+6)*.5,half,h-6,.75,1.4,shade)
	add_shape("Box",0,half+2*h+.45,h*2,.9,1.4,shade)
	var gap=asin(6.0/half)
	var arc=(TAU-gap*2)/96
	for i in 96:
		var angle=PI*.5+gap+arc*(i+.5)
		var a=Vector2.from_angle(angle)*(half+1.2)
		add_shape("Box",a.x,a.y,(half+1.2)*arc+.03,2.2,2.1,shade.darkened(.29 if i%3 else .42),0,angle+PI*.5)
	sign_at(Vector2(0,half),"เข้าเขตต่อสู้",Color("ff997e"))

func build(terrain,m,plan):
	for child in get_children():
		remove_child(child)
		child.queue_free()
	labels.clear()
	field=terrain
	region=m
	if not plan:return
	half=plan.size*.5
	if m<4:fields(plan)
	else:arena(plan)
	for ob in plan.objects:
		var base=field.height(ob[3],ob[4])+ob[8]
		var ink=Color(COLORS[ob[2]])
		if ob[0]=="Station" and m>0:ink=Color("b28159")
		if ob[0]=="Canopy" and m==2:ink=Color("5480af")
		if ob[0]=="Canopy" and m==3:ink=Color("b04637")
		if ob[0]=="SpawnPlinth":base=.018
		add_shape(ob[1],ob[3],ob[4],ob[5],ob[6],ob[7],ink,base,deg_to_rad(ob[9]))
		if ob[0]=="Station":
			add_shape("Box",ob[3],ob[4],ob[5]+.1,ob[6]+.1,.65,Color("835d44"),base+.1)
			add_shape("Box",ob[3],ob[4]+ob[6]*.5,2.2,.15,3.2,Color("624737"),base)
		if ob[0]=="CityWall":
			add_shape("Box",ob[3],ob[4],ob[5],ob[6],.6,Color("debe82"),base+ob[7])
	flush()
