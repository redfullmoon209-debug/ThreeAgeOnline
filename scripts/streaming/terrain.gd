extends Node3D
const SIDE=32
var chunks={}
var plaza=preload("res://scripts/streaming/plaza.gd").new()
var district=preload("res://scripts/streaming/district.gd").new()
var land=preload("res://scripts/streaming/layout.gd").new()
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

func _init():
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
	district.build(self,m,land.areas.get(m,{}))

func gate_distance(v):
	return v.distance_to(gate_dir*clampf(v.dot(gate_dir),0,gate.length()))

func height(x,z):
	if region>=6:return 0.0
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
	if region<4:
		var edge=maxf(absf(x),absf(z))
		var wash=.039*sin(x*.39+z*.24)+.04*cos(x*.115-z*.093)
		if edge<=town_axes.x:
			c=Color("7fb3a1") if region!=2 else Color("9eb7cd")
			if region==0 and v.length()<27:c=Color("a2c6b2")
			for pad in pads:
				if v.distance_to(pad.at)<3.3:c=c.lerp(pad.tint,.72)
		elif region==0:
			if z>=absf(x):c=Color("598441")
			elif -z>=absf(x):c=Color("285c4e")
			elif x<0:c=Color("8b783d")
		return c.lightened(wash)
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
		if dist<1.1 or lane<4:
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

func make_chunk(cell,step):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width=int(SIDE/step)+1
	for i in width:
		for j in width:
			var x=cell.x*SIDE+i*step
			var z=cell.y*SIDE+j*step
			if region<4:
				var limit=int(d.maps[region].size/2)
				x=clampi(x,-limit,limit)
				z=clampi(z,-limit,limit)
			st.set_uv(Vector2(x,z))
			st.set_color(color_at(x,z))
			st.set_normal(Vector3(height(x-1,z)-height(x+1,z),2,height(x,z-1)-height(x,z+1)).normalized())
			st.add_vertex(Vector3(x,height(x,z),z))
			if i and j:
				var k=i*width+j
				for a in [k-width-1,k-1,k,k-width-1,k,k-width]: st.add_index(a)
	var tile=MeshInstance3D.new()
	tile.mesh=st.commit()
	tile.material_override=paving if region in [4,5] else surface
	tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)
	if step==1 and region in [4,5]: tile.create_trimesh_collision()
	if cell in chunks: chunks[cell].queue_free()
	chunks[cell]=tile
	tile.set_meta("step",step)
	if region==0:preload("res://scripts/streaming/woodland.gd").new().build(tile,self,cell)

func update(v,m,color):
	var cell=Vector2i(floor(v.x/SIDE),floor(v.y/SIDE))
	if region!=m:
		for old in chunks.values(): old.queue_free()
		chunks.clear()
		center=Vector2i(999,999)
		region=m
		prepare_city(m)
		ground=Color(color)
	if m>=6:return
	if center!=cell:
		center=cell
		pending.clear()
		for key in chunks.keys():
			if abs(key.x-cell.x)>2 or abs(key.y-cell.y)>2:
				chunks[key].queue_free()
				chunks.erase(key)
		for i in range(-2,3):
			for j in range(-2,3):
				var key=cell+Vector2i(i,j)
				if m<4 and maxf(absf(key.x*SIDE+16),absf(key.y*SIDE+16))>=d.maps[m].size*.5+16:continue
				var step=1 if max(abs(i),abs(j))<=1 else 2
				if key not in chunks or chunks[key].get_meta("step")!=step: pending.append([key,step])
		pending.sort_custom(func(a,b):return a[0].distance_squared_to(cell)<b[0].distance_squared_to(cell))
	for n in (9 if chunks.is_empty() else 1):
		if pending:
			var entry=pending.pop_front()
			make_chunk(entry[0],entry[1])

func route(v,dest):
	return land.route(region,v,dest)
