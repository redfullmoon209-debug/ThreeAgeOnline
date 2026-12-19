extends Node3D
const SIDE=32
const Coast=preload("res://scripts/streaming/frontiers.gd")
var skylands=preload("res://scripts/streaming/district.gd").new()
var courtyard=ShaderMaterial.new()
var snow=CPUParticles3D.new()
var chunks={}
var plaza=preload("res://scripts/streaming/plaza.gd").new()
var district=preload("res://scripts/streaming/district.gd").new()
var land
var detail_radius=47.
var maps={}
var work={}
var waiting=[]
var shapes={}
var loaded=0
var reused=0
var budget_usec=1600
var pads=[]
var paving=ShaderMaterial.new()
var d=preload("res://scripts/core/catalog.gd").load_all()
var town_axes=Vector2.ONE
var safe_axes=Vector2.ONE
var gate=Vector2.ZERO
var gate_dir=Vector2.ZERO
var region=-1
var ground=Color.WHITE
var surface=StandardMaterial3D.new()
var pending=[]
var center=Vector2i(999,999)

func _init(layout=null):
	land=layout if layout else preload("res://scripts/streaming/layout.gd").new()
	add_child(skylands)
	preload("res://scripts/streaming/horizon.gd").build(skylands)
	courtyard.shader=preload("res://scripts/streaming/courtyard.gdshader")
	snow.emitting=false
	snow.amount=280
	snow.lifetime=5
	snow.preprocess=3.0
	snow.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents=Vector3(14,2,14)
	snow.direction=Vector3(.22,-1,.08)
	snow.spread=13
	snow.gravity=Vector3(.11,-.26,0)
	snow.initial_velocity_min=1.8
	snow.initial_velocity_max=2.8
	var flake=QuadMesh.new()
	flake.size=Vector2(.044,.044)
	var ice=StandardMaterial3D.new()
	ice.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ice.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	flake.material=ice
	snow.mesh=flake
	add_child(snow)
	add_child(plaza)
	add_child(district)
	paving.shader=preload("res://scripts/streaming/paving.gdshader")
	surface.vertex_color_use_as_albedo=true
	surface.vertex_color_is_srgb=true
	surface.roughness=1
	surface.cull_mode=BaseMaterial3D.CULL_DISABLED

func prepare_city(m):
	var city=d.maps[m]
	pads.clear()
	if m<6:
		town_axes=Vector2(city.town_x,city.town_z)
		safe_axes=Vector2(city.safe,city.safe_z)
		for role in city.services:
			var loc=d.spawn_points["n%d_%d"%[m,role]]
			var pos=Vector2(loc.x,loc.z)
			pads.append({"role":role,"at":pos,"tint":Color(loc.color)})
			if role==10:
				gate=pos
				gate_dir=pos.normalized()
		paving.set_shader_parameter("city_axes",town_axes)
		paving.set_shader_parameter("gate",gate)
	plaza.rebuild(city,pads)
	# Keep only the current and two most recently visited sets of static landmarks.
	district.hide()
	if maps.has(m):
		district=maps[m]
		maps.erase(m)
	else:
		if not maps.is_empty():
			district=preload("res://scripts/streaming/district.gd").new()
			add_child(district)
		district.build(self,m,land.areas.get(m,{}))
	maps[m]=district
	if maps.size()>3:
		var old=maps.keys()[0]
		maps[old].queue_free()
		maps.erase(old)
	district.show()

func gate_distance(v):
	return v.distance_to(gate_dir*clampf(v.dot(gate_dir),0,gate.length()))

func height(x,z):
	if region>=6:return 0.0
	if region==4 and x>13:
		# Deck height is also the playable plane. Terrain below it is sunk at mesh generation.
		if Coast.pier_distance(z)<=Coast.HALF_WIDTH:return 0.0
		return -2.6*smoothstep(-1.2,2.6,x-Coast.shoreline(z))
	if region>=0 and region<4:
		var edge=maxf(absf(x),absf(z))
		if edge<town_axes.x+5 or region==3:return 0.0
		var strength=[1.3,2.5,4.1,0.0][region]
		if region==0 and z>=absf(x):strength=.32
		var wave=sin(x*.019)*cos(z*.021)+.45*sin(z*.033+x*.014)
		return strength*wave*smoothstep(town_axes.x+5,town_axes.x+70,edge)
	var radius=sqrt(x*x+z*z)
	var fade=smoothstep(12,35,radius)
	if region>=0 and region<6:
		var v=Vector2(x,z)
		fade=smoothstep(1.11,1.54,(v/town_axes).length())*smoothstep(4,12,gate_distance(v))
		if fade==0:return 0.0
	var path=smoothstep(3,18,abs(x))
	var hill=2.4*sin(z*.085)+1.2*sin(z*.164+x*.07)+path*(2.3*sin(x*.16-z*.09)+1.4*cos(z*.21+x*.06))
	var rim=smoothstep(60,97,abs(x))+smoothstep(38,78,z)+smoothstep(218,262,-z)
	return fade*(hill+rim*(13+6*sin(x*.13+z*.1)+3*cos(z*.29)))

func point(v):
	return Vector3(v.x,height(v.x,v.y),v.y)

func color_at(x,z):
	var v=Vector2(x,z)
	var c=ground
	if region==0 and v.length_squared()<142.*142.:return ground
	if region<4:
		var edge=maxf(absf(x),absf(z))
		var wash=.039*sin(x*.39+z*.24)+.04*cos(x*.115-z*.093)
		if edge<=town_axes.x:
			c=Color("7fb3a1") if region!=2 else Color("9eb7cd")
			if region==0 and v.length()>145:c=Color("3f7846")
			for pad in pads:
				if v.distance_to(pad.at)<3.3:c=c.lerp(pad.tint,.72)
		elif region==0:
			if z>=absf(x):c=Color("598441")
			elif -z>=absf(x):c=Color("285c4e")
			elif x<0:c=Color("8b783d")
		return c.lightened(wash)
	if region==5:c=Color("c1d8eb").lightened(.04*sin(x*.5+z*.11))
	if region==4:
		c=Color("438358").lerp(Color("efd294"),smoothstep(-21,15,x+3*sin(z*.13)))
	if abs(x)>66 or z>42 or z<-222: c=c.lerp(Color("39495b"),.65)
	var branch=abs(fposmod(z+36+9.5,19)-9.5)
	var road=min(abs(x),branch if x>-12 and x<31 and z<-28 else 10)
	if region==7: road=min(abs(fposmod(x+14,28)-14),abs(fposmod(z+42,36)-18))
	var sand=Color("d0b58a") if region not in [2,5] else Color("7395ae")
	if region==3 and x>38 and x<51: sand=Color("ea692d");road=0
	c=c.lerp(sand,(1-smoothstep(1.8,3.6,road))*.86)
	if region<6:
		var dist=(v/town_axes).length()
		var lane=gate_distance(v)
		if (dist<1.1 or lane<4) and (region!=4 or x<17):
			var stone=Color("ab9979") if region not in [2,5] else Color("869caf")
			var center=(v/safe_axes).length()
			var paving=stone.lerp(ground,.28).lightened(.025*sin(x*.5)*sin(z*.5))
			c=c.lerp(paving,1-smoothstep(.96,1.065,dist))
			var street=minf(absf(x),lane)
			for pad in pads:
				var at=pad.at
				if pad.role!=10:
					street=minf(street,v.distance_to(Geometry2D.get_closest_point_to_segment(v,Vector2.ZERO,at)))
			c=c.lerp(stone.lightened(.18),1-smoothstep(1.15,2.35,street))
			c=c.lerp(Color("84b3ac"),1-smoothstep(.93,1.045,center))
			for pad in pads:
				var distance=v.distance_to(pad.at)
				if distance<3.4:c=c.lerp(pad.tint.darkened(.18),.91*(1-smoothstep(1.4,3.4,distance)))
	var tint=.055*sin(x*4.2+z*.36)+.032*cos(x*.88-z*.32)
	return c.lightened(tint)

# A very small base grid covers the landing area synchronously. Refine a
# few rows per frame, with one cache entry per tile and no physics meshes.
# Movement and collision use layout.gd on both the client and server.
func template(width):
	if shapes.has(width):return shapes[width]
	var indices=PackedInt32Array()
	for i in range(1,width):
		for j in range(1,width):
			var k=i*width+j
			indices.append_array(PackedInt32Array([k-width-1,k-1,k,k-width-1,k,k-width]))
	var edge=[]
	for j in width-1:
		edge.append(j)
	for j in width-1:
		edge.append(j*width+width-1)
	for j in width-1:
		edge.append(width*width-1-j)
	for j in width-1:
		edge.append((width-1-j)*width)
	for i in edge.size():
		var k=width*width+i
		var n=(i+1)%edge.size()
		indices.append_array(PackedInt32Array([edge[i],edge[n],k,k,edge[n],width*width+n]))
	shapes[width]=[indices,edge]
	return shapes[width]

func begin_grid(cell,step):
	var w=SIDE/step+1
	var edge=template(w)
	var n=w*w+edge[1].size()
	var task={"key":cell,"step":step,"w":w,"row":0,"points":PackedVector3Array(),"normals":PackedVector3Array(),"uv":PackedVector2Array(),"colors":PackedColorArray()}
	task.points.resize(n)
	task.normals.resize(n)
	task.uv.resize(n)
	task.colors.resize(n)
	return task

func rows(task,count):
	var w=task.w
	var limit=int(d.maps[region].size/2) if region<4 else 10000
	var step=task.step
	var origin=task.key*SIDE
	var last=mini(w,task.row+count)
	for i in range(task.row,last):
		var x=clampi(origin.x+i*step,-limit,limit)
		for j in w:
			var z=clampi(origin.y+j*step,-limit,limit)
			var k=i*w+j
			var y=height(x,z)
			if region==4 and x>13:y=-2.6*smoothstep(-1.2,2.6,x-Coast.shoreline(z))
			task.points[k]=Vector3(x,y,z)
			task.colors[k]=color_at(x,z)
			task.uv[k]=Vector2(x,z)
			task.normals[k]=Vector3.UP if step>=8 or (region<4 and maxf(absf(x),absf(z))<=town_axes.x) else Vector3(height(x-1,z)-height(x+1,z),2,height(x,z-1)-height(x,z+1)).normalized()
	task.row=last
	return last==w

func commit_grid(task):
	var w=task.w
	var edge=template(w)
	# Narrow vertical skirts seal boundaries between fine and coarse grids.
	for i in edge[1].size():
		var k=i+w*w
		var j=edge[1][i]
		task.points[k]=task.points[j]-Vector3.UP*1.8
		task.colors[k]=task.colors[j]
		task.uv[k]=task.uv[j]
		task.normals[k]=task.normals[j]
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=task.points
	data[Mesh.ARRAY_INDEX]=edge[0]
	data[Mesh.ARRAY_NORMAL]=task.normals
	data[Mesh.ARRAY_TEX_UV]=task.uv
	data[Mesh.ARRAY_COLOR]=task.colors
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var tile=chunks.get(task.key)
	if not tile:
		tile=MeshInstance3D.new()
		tile.material_override=paving if region in [4,5] else courtyard if region==0 else surface
		tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tile)
		chunks[task.key]=tile
		loaded+=1
	tile.mesh=mesh
	tile.set_meta("step",task.step)

func detail_step(key):
	var edge=maxi(abs(key.x*SIDE+16),abs(key.y*SIDE+16))+16
	if region==0 and edge<98:return 8
	if region==3 or (region<4 and edge<town_axes.x-2):return 4
	if region in [4,5]:return 1
	return 2

func queue_tiles(cell,v):
	center=cell
	pending.clear()
	waiting.clear()
	work.clear()
	for key in chunks.keys():
		var delta=(cell-key).abs()
		var span=maxi(delta.x,delta.y)
		if span>3:
			chunks[key].hide()
			chunks[key].queue_free()
			chunks.erase(key)
		else:
			if span<=2 and not chunks[key].visible:reused+=1
			chunks[key].visible=span<=2
	var needed=[]
	for i in range(-2,3):
		for j in range(-2,3):
			var key=cell+Vector2i(i,j)
			var mid=Vector2(key*SIDE)+Vector2.ONE*16
			if region<4 and maxf(absf(mid.x),absf(mid.y))>=d.maps[region].size*.5+16:continue
			var immediate=absi(i)<=1 and absi(j)<=1
			var step=detail_step(key) if immediate else maxi(2,detail_step(key))
			if immediate and key not in chunks:
				var base=begin_grid(key,8)
				rows(base,base.w)
				commit_grid(base)
			var have=chunks.get(key)
			if not have or have.get_meta("step")>step or not have.has_meta("decorated"):
				needed.append([key,step,mid.distance_squared_to(v),immediate])
	needed.sort_custom(func(a,b):return a[2]<b[2])
	# Cover the visible footprint before expensive coast and snow detail.
	var near_jobs=[]
	var far_jobs=[]
	for item in needed:
		var key=item[0]
		var near=item[3]
		var step=item[1]
		var have=chunks.get(key)
		if not have:
			pending.append([key,8])
		var jobs=near_jobs if near else far_jobs
		if not have or not have.has_meta("decorated"):jobs.append([key,0])
		if (not have and step<8) or (have and have.get_meta("step")>step):
			jobs.append([key,step])
	# Resolve the ground under the player first, even while travelling rapidly.
	if near_jobs:pending.push_front(near_jobs.pop_front())
	pending.append_array(near_jobs)
	waiting=far_jobs

func stream():
	var deadline=Time.get_ticks_usec()+budget_usec
	while true:
		if work.is_empty():
			if pending.is_empty():
				if waiting.is_empty():return
				pending=waiting
				waiting=[]
			var item=pending.pop_front()
			var key=item[0]
			var tile=chunks.get(key)
			if not item[1]:
				district.tile_roads(tile,key)
				if region==0:preload("res://scripts/streaming/woodland.gd").new().build(tile,self,key)
				tile.set_meta("decorated",true)
				if Time.get_ticks_usec()>=deadline:return
				continue
			if tile and tile.get_meta("step")<=item[1]:continue
			work=begin_grid(key,item[1])
		if rows(work,3):
			commit_grid(work)
			work={}
		if Time.get_ticks_usec()>=deadline:return

func update(v,m,color):
	var cell=Vector2i(floor(v.x/SIDE),floor(v.y/SIDE))
	if region!=m:
		for old in chunks.values():
			old.hide()
			old.queue_free()
		chunks.clear()
		pending.clear()
		waiting.clear()
		work.clear()
		center=Vector2i(999,999)
		region=m
		snow.visible=m==5
		snow.emitting=m==5
		ground=Color(color)
		prepare_city(m)
	if m==5:snow.position=point(v)+Vector3.UP*8
	skylands.visible=m in [0,4,5]
	if m>=6:return
	skylands.position=Vector3(v.x*.983,0,v.y*.983)
	district.update_view(v,detail_radius)
	if center!=cell:queue_tiles(cell,v)
	if pending or work or waiting:stream()

func route(v,dest):
	return land.route(region,v,dest)
