extends Node3D
# Prop format in landscape.json: role, mesh, material, X, Z, width, depth, height,
# base elevation, clockwise yaw in degrees, blocks movement.
const COLORS={"tower":"617888","dark":"38485f","stone":"8a9caa","wood":"ad754e","plaster":"f3ddaf","violet":"986df0","water":"38cbc8","pine":"226c54","roof":"37746e","copper":"ba6039","gold":"ffcc58","rock":"889492"}
const Architecture=preload("res://scripts/streaming/architecture.gd")
const WOOD=preload("res://assets/groves/CommonTree_5.glb")
const PINE=preload("res://assets/groves/Pine_5.glb")

var batches={}
var roads={}
var foliage=[]
var details=[]
var last_view=Vector2.INF
var last_radius=0.0

# Each entry can be culled independently by the camera. Dense trees use a small
# canopy and trunk in the distance, sharing the same world-space positions.
func update_view(point,radius):
	if radius==last_radius and point.distance_squared_to(last_view)<16.0:return
	last_view=point
	last_radius=radius
	for row in foliage:
		var dist=point.distance_squared_to(row[0])
		var near_range=radius+(5. if row[1].visible else .0)
		row[1].visible=dist<near_range*near_range
		row[2].visible=not row[1].visible and dist<210.*210.
	for row in details:
		var end=radius+row[2]
		row[1].visible=point.distance_squared_to(row[0])<end*end

func canopy(rows,pine):
	var proxy=Node3D.new()
	add_child(proxy)
	for trunk in [false,true]:
		var model
		if trunk:model=BoxMesh.new()
		elif pine:
			model=CylinderMesh.new()
			model.radial_segments=7
			model.rings=0
			model.top_radius=.05
			model.height=1
		else:
			model=SphereMesh.new()
			model.height=1
			model.rings=2
			model.radial_segments=7
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=model
		var crowns=1 if trunk else 3
		mm.instance_count=rows.size()*crowns
		for i in rows.size():
			var t=rows[i][0]
			for j in crowns:
				var size=Vector3(.43,3.,.43) if trunk else Vector3(4.3-j,3.9-j*.37,4.3-j) if pine else Vector3(4.1-j*.33,4.-j*.35,4.-j*.25)
				var mid=Vector3(0,1.5,0) if trunk else Vector3(0,3.2+1.73*j,0) if pine else [Vector3(-.95,4.1,0),Vector3(1.12,4.,.39),Vector3(0,5.05,-.61)][j]
				mm.set_instance_transform(i*crowns+j,t*Transform3D(Basis.from_scale(size),mid))
				var ink=Color("764833" if trunk else "9abfd4" if region==5 else "277250" if pine else "42803e")
				mm.set_instance_color(i*crowns+j,ink.lightened(j*.059))
		var item=MultiMeshInstance3D.new()
		item.multimesh=mm
		item.material_override=material
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		proxy.add_child(item)
	return proxy


func tree_mesh(pine):
	var scene=(PINE if pine else WOOD).instantiate()
	var node=scene as MeshInstance3D
	if not node:node=scene.find_children("*","MeshInstance3D",true,false)[0]
	var model=node.mesh.duplicate()
	scene.free()
	if region==5:
		var foliage=model.surface_get_material(1).duplicate()
		foliage.emission_enabled=true
		foliage.emission=Color("95b5cb")
		foliage.emission_energy_multiplier=.73
		model.surface_set_material(1,foliage)
	return model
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
			"Eave":model=Architecture.eaves()
			"Sail":
				model=PrismMesh.new()
				model.size=Vector3.ONE
				model.left_to_right=.06
			"Tree","Fir":model=tree_mesh(kind=="Fir")
			"Shadow":
				model=PlaneMesh.new()
				model.size=Vector2.ONE
			"Cloud","Gem":
				model=SphereMesh.new()
				model.height=1
				model.rings=2
				model.radial_segments=7
			"Roof":
				model=PrismMesh.new()
				model.size=Vector3.ONE
			_:
				model=CylinderMesh.new()
				model.radial_segments=128 if kind=="Floor" else 8 if kind in ["Rock","Cone","Spire"] else 14 if region in [0,4,5] or not field else 24
				model.rings=0
				model.top_radius=.5
				model.bottom_radius=.5
				model.height=1
				if kind=="Rock":model.top_radius=.28
				if kind=="Spire":model.bottom_radius=.02
				if kind=="Cone":model.top_radius=0
		var size=32. if kind in ["Tree","Fir"] else 64. if field else 158.
		var groups={}
		for row in batches[kind]:
			var pos=row[0].origin
			var grid=Vector2i(floori(pos.x/size+.5),floori(pos.z/size+.5))
			if not groups.has(grid):groups[grid]=[]
			groups[grid].append(row)
		for grid in groups:
			spawn_group(kind,model,groups[grid],Vector2(grid)*size)
	batches.clear()

func spawn_group(kind,model,rows,center):
	var instance=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=model
	mm.instance_count=rows.size()
	for j in mm.instance_count:
		var row=rows[j]
		mm.set_instance_transform(j,row[0])
		mm.set_instance_color(j,row[1])
	instance.multimesh=mm
	if kind=="Shadow":
		var shade=ShaderMaterial.new()
		shade.shader=preload("res://scripts/streaming/contact.gdshader")
		instance.material_override=shade
	elif kind not in ["Tree","Fir"]:instance.material_override=material
	if OS.has_feature("web") or not field or kind in ["Shadow","Gem","Cylinder"]:
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	if kind in ["Tree","Fir"]:
		foliage.append([center,instance,canopy(rows,kind=="Fir")])
	elif field and region<6:
		var extra=32. if kind in ["Gem","Rock","Shadow"] else 112.
		details.append([center,instance,extra])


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

# Only store segment endpoints on map entry. Bake the road surface with its
# terrain tile, including intersections and the existing lift at crossings.
func index_path(path,width):
	var prev=null
	for pair in path:
		var v=Vector2(pair[0],pair[1])
		var grid=Vector2i((v/32.).floor())
		if not roads.has(grid):roads[grid]=[]
		roads[grid].append([v,null,width,road_lift+.006,0])
		if prev!=null:
			var count=maxi(1,ceili(prev.distance_to(v)/4))
			var a=prev
			for j in count:
				var b=prev.lerp(v,float(j+1)/count)
				grid=Vector2i(((a+b)/64.).floor())
				if not roads.has(grid):roads[grid]=[]
				roads[grid].append([a,b,width,road_lift,j])
				a=b
		prev=v

func tile_roads(tile,key):
	if not roads.has(key):return
	track.clear()
	track.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ink=Color("b79165" if region==0 else "cedbe2" if region==2 else "dac5a0")
	for part in roads[key]:
		var a=part[0]
		var b=part[1]
		var radius=part[2]*.5
		road_lift=part[3]
		if b==null:
			for k in 16:
				vertex(a,ink)
				vertex(a+Vector2.from_angle(TAU*k/16)*radius,ink)
				vertex(a+Vector2.from_angle(TAU*(k+1)/16)*radius,ink)
		else:
			var offset=[-radius,-radius+.46,0,radius-.46,radius]
			var side=a.direction_to(b).orthogonal()
			for k in 4:
				var tint=ink.lightened(.028*sin(part[4]*3.7)) if k in [1,2] else ink.darkened(.29)
				var l=side*offset[k]
				var r=side*offset[k+1]
				for pos in [a+l,b+l,b+r,a+l,b+r,a+r]:vertex(pos,tint)
	var lanes=MeshInstance3D.new()
	lanes.mesh=track.commit()
	lanes.material_override=road_material
	lanes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.add_child(lanes)

func fields(plan):
	for road in plan.roads:
		if region==0 and Vector2(road[0][0],road[0][1]).length()<149:continue
		road_lift=.0 if road.size()>2 else .018 if road[0][0]==road[1][0] or road[0][1]==road[1][1] else .036
		index_path(road,plan.width)
	var h=plan.safe
	var names=[["ใต้ • ทุ่งเริ่มต้น 1–15","ตะวันออก 16–25","ตะวันตก 26–35","เหนือ 36–44"],["ใต้ 45–52","ตะวันออก","ตะวันตก","เหนือ 53–59"],["ใต้ 60–66","ตะวันออก 73–79","ตะวันตก 67–72","เหนือ • ทางแยก"],["ใต้ • ทางแยก","ตะวันออก 90–100","ตะวันตก 80–89","เหนือ • ทางแยก"]]
	for k in 4:
		var v=[Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP][k]*h
		sign_at(v,names[region][k],Color("ffebad"),3.25)
		if region==0:
			var point=v*.97333
			var turn=0 if v.y else PI*.5
			add_shape("Box",point.x,point.y,23,6,1,Color("8b3623"),10,turn)
			add_shape("Box",point.x,point.y,22,6.5,.35,Color("ffcc6c"),11,turn)
			add_shape("Eave",point.x,point.y,22,10,5,Color("355c65"),11.3,turn)
			for side in [-1,1]:
				var post=point+v.orthogonal().normalized()*side*5.5
				add_shape("Cylinder",post.x,post.y,1.2,1.2,2,Color("fdba48"),8)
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
	if region==8:
		for j in 48:
			var angle=TAU*j/48.0
			var v=Vector2.from_angle(angle)
			add_shape("Box",v.x*12,v.y*12,.36,1.61,.06,Color("f6c562"),.01,angle)
			if j%4==0 and j!=12:
				var ink=Color(["bb2e46","3488ba","e8ad49"][int(j/4)%3])
				add_shape("Cylinder",v.x*101,v.y*101,.45,.45,10,Color("e7c389"))
				add_shape("Box",v.x*101,v.y*101,.23,3.5,5,ink,4,angle)
				add_shape("Cone",v.x*101,v.y*101,1,1,2,Color("f6c562"),10)
		sign_at(Vector2.ZERO,"ยึดธง • รัศมี 12 ม.",Color("ffe199"),5)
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
	foliage.clear()
	details.clear()
	roads.clear()
	last_view=Vector2.INF
	field=terrain
	region=m
	if not plan:return
	half=plan.size*.5
	if m<4:fields(plan)
	elif m>=6:arena(plan)
	elif m==4:preload("res://scripts/streaming/harbor.gd").build(self)
	else:sign_at(Vector2(0,-20),"ฐานร้าง • "+field.d.maps[5].name,Color("ceeeff"))
	if m==0:capital()
	var kit=Architecture.new(self)
	for ob in plan.objects:
		var base=field.height(ob[3],ob[4])+ob[8]
		if m==0 and ob[0]=="GatePost" and ob[4]==-146:continue # CrownGate piers
		if m==0 and (ob[0].begins_with("Shop") or ob[0]=="Station"):
			add_shape("Shadow",ob[3]+1,ob[4]-.75,ob[5]*1.84,ob[6]*2.2,.01,Color.WHITE,.019,deg_to_rad(ob[9]))
		if m in [0,4,5]:
			if ob[0]=="Grove":
				tree(Vector2(ob[3],ob[4]),ob[7],m==5,base)
				continue
			if kit.build(ob,base):continue
		var ink=Color(COLORS[ob[2]])
		if ob[0]=="Station" and m>0:ink=Color("b28159")
		if ob[0]=="Canopy" and m==2:ink=Color("5480af")
		if ob[0]=="Canopy" and m==3:ink=Color("b04637")
		if ob[0]=="SpawnPlinth":base=.018
		add_shape(ob[1],ob[3],ob[4],ob[5],ob[6],ob[7],ink,base,deg_to_rad(ob[9]))
		if ob[0]=="Station" and m in [1,2,3]:
			add_shape("Box",ob[3],ob[4],ob[5]+.1,ob[6]+.1,.65,Color("835d44"),base+.1)
			add_shape("Box",ob[3],ob[4]+ob[6]*.5,2.2,.15,3.2,Color("624737"),base)
		if ob[0]=="CityWall":
			add_shape("Box",ob[3],ob[4],ob[5],ob[6],.6,Color("debe82"),base+ob[7],deg_to_rad(ob[9]))
	flush()

func tree(at,h,pine,y):
	var s=h/(8.49 if pine else 6.76)
	add_shape("Fir" if pine else "Tree",at.x,at.y,s,s,s,Color.WHITE,y-s*.5,at.x+at.y)
	if y==0.0:
		add_shape("Shadow",at.x+1.22*s,at.y-.92*s,7.5*s,5.4*s,.01,Color.WHITE,.025,-.7)
	if region==0 and at.length()>1:
		for j in 7:
			var pos=at+Vector2.from_angle(j*2.4)*(1+.27*(j%3))
			add_shape("Rock",pos.x,pos.y,1.2,1.2,.49+j%3*.17,Color("2b653c" if j%2 else "528331"),-.07,j)
			add_shape("Gem",pos.x,pos.y,.29,.29,.29,Color("ffd481" if j%2 else "f899b1"),.4+j%3*.17)
	if region==5:
		for j in 3:
			var size=(5.2-j*1.18)*s
			add_shape("Cone",at.x,at.y,size,size,2.52*s,Color("e0f3ff"),y+(2.65+1.55*j)*s,j)

func capital():
	add_child(preload("res://scripts/streaming/crown_gate.gd").new())
	# Sacred tree and turquoise tiered fountain at the hub.
	tree(Vector2.ZERO,17,false,4.1)
	for r in [8.57,7.33,4.12]:
		add_shape("Cylinder",0,0,r*2,r*2,.19,Color("164947"),.85 if r>5 else 3.91)
		add_shape("Cylinder",0,0,r*2+.02,r*2+.02,.085,Color("d6a342"),1.04 if r>5 else 4.10)
	for i in 16:
		var v=Vector2.from_angle(TAU*i/16)
		var pt=v*6.45
		add_shape("Gem",pt.x,pt.y,1.4,.32,.37,Color("88f4db"),1.24,TAU*i/16)
		if i%2==0:
			var jet=v*3.91
			add_shape("Cylinder",jet.x,jet.y,1.1,1.1,2.78,Color("4cc7c7"),1.3)
			add_shape("Cylinder",jet.x,jet.y,1.7,1.7,.21,Color("f2cc7b"),1.32)
			add_shape("Gem",jet.x,jet.y,1.85,1.85,.63,Color("b8f9ec"),1.52)
		for radius in [8.42,4.0]:
			var pole=v*radius
			add_shape("Cylinder",pole.x,pole.y,.39,.39,.47,Color("ffce62"),1.05 if radius>5 else 4)
	for i in 4:
		var axis=Vector2.from_angle(PI*.5*i)
		var side=axis.orthogonal()
		var title=["คลัง • ตลาดผู้เล่น","ยา • ของเริ่มต้น","สัตว์ • ประตูวาร์ป","ตีบวก • คราฟต์"][i]
		sign_at(axis*29,title,Color("fff2ae"),4.9)
		for j in [-1,1]:
			for radius in [26,37,57,75,96,112,131]:
				var post=axis*radius+side*j*6.4
				add_shape("Box",post.x,post.y,.7,.7,.43,Color("574b48"))
				add_shape("Cylinder",post.x,post.y,.27,.27,2.7,Color("932e23"),.4)
				add_shape("Gem",post.x,post.y,.92,.92,1.06,Color("ffc258"),2.86)
				add_shape("Eave",post.x,post.y,1.43,1.43,.58,Color("23484f"),3.85)
			for radius in [35,61,79,99,114,127,139]:
				var v=axis*radius+side*j*11.2
				if field.land.open(0,v,2.4):tree(v,9+sin(radius)*2,false,0)
	for i in 60:
		var dir=Vector2.from_angle(i*2.4)
		var v=dir*(55+fmod(i*37.77,80))
		if minf(absf(v.x),absf(v.y))<8 or not field.land.open(0,v,2):continue
		if minf(absf(v.length()-85),absf(v.length()-120))<7:continue
		tree(v,8+i%6,i%4==0,0)
	for pad in field.pads:
		if pad.role!=14:
			var shop=field.d.shops["n0_"+str(pad.role)]
			sign_at(pad.at.normalized()*49.4,shop.zone,Color(pad.tint).lightened(.35),4.38)
