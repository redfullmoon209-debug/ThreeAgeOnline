extends Node3D
const SIDE=32
var chunks={}
var roads={}
var region=-1
var ground=Color.WHITE
var surface=StandardMaterial3D.new()
var grid=AStarGrid2D.new()
var pending=[]
var center=Vector2i(999,999)

func _init():
	surface.vertex_color_use_as_albedo=true
	surface.vertex_color_is_srgb=true
	surface.roughness=1
	surface.cull_mode=BaseMaterial3D.CULL_DISABLED

func height(x,z):
	var radius=sqrt(x*x+z*z)
	var fade=smoothstep(12,35,radius)
	var path=smoothstep(3,18,abs(x))
	var hill=2.4*sin(z*.085)+1.2*sin(z*.164+x*.07)+path*(2.3*sin(x*.16-z*.09)+1.4*cos(z*.21+x*.06))
	var rim=smoothstep(60,97,abs(x))+smoothstep(38,78,z)+smoothstep(218,262,-z)
	return fade*hill+rim*(13+6*sin(x*.13+z*.1)+3*cos(z*.29))

func point(v):
	return Vector3(v.x,height(v.x,v.y),v.y)

func color_at(x,z):
	var v=Vector2(x,z)
	var c=ground
	if abs(x)>66 or z>42 or z<-222: c=c.lerp(Color("39495b"),.65)
	var r=v.length()
	var branch=abs(fposmod(z+24+9.5,19)-9.5)
	var road=min(abs(x),branch if x>-12 and x<31 and z<-14 else 10)
	if region==7: road=min(abs(fposmod(x+14,28)-14),abs(fposmod(z+42,36)-18))
	var sand=Color("d0b58a") if region not in [2,5] else Color("7395ae")
	if region==3 and x>38 and x<51: sand=Color("ea692d");road=0
	c=c.lerp(sand,(1-smoothstep(1.8,3.6,road))*.86)
	if region<6:
		c=c.lerp(ground.lerp(Color("aea98a"),.45),1-smoothstep(7,10,r))
		# Service pads within the existing safe perimeter; no buildings.
		var pads=[[-6,-8,"c2b0d9"],[0,-10,"c2b0d9"],[6,-8,"c2b0d9"],[10,0,"dec18b"],[7,7,"d3a09a"],[2,10,"9fb7d6"],[-10,0,"97ced0"],[-8,5,"a8ce9e"],[-3,10,"a8ce9e"]] if region==0 else [[8,-5,"dec18b"],[8,5,"d3a09a"],[-8,5,"9fb7d6"],[-8,-5,"97ced0"]]
		for pad in pads:
			var dist=v.distance_to(Vector2(pad[0],pad[1]))
			if r<11.6: c=c.lerp(Color(pad[2]),(1-smoothstep(1.8,3.4,dist))*.76)
		if abs(r-12)<1: c=Color("8fe2be")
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
			st.set_color(color_at(x,z))
			st.set_normal(Vector3(height(x-1,z)-height(x+1,z),2,height(x,z-1)-height(x,z+1)).normalized())
			st.add_vertex(Vector3(x,height(x,z),z))
			if i and j:
				var k=i*width+j
				for a in [k-width-1,k-1,k,k-width-1,k,k-width]: st.add_index(a)
	var tile=MeshInstance3D.new()
	tile.mesh=st.commit()
	tile.material_override=surface
	tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)
	if step==1: tile.create_trimesh_collision()
	if cell in chunks: chunks[cell].queue_free()
	chunks[cell]=tile
	tile.set_meta("step",step)

func update(v,m,color):
	var cell=Vector2i(floor(v.x/SIDE),floor(v.y/SIDE))
	if region!=m:
		for old in chunks.values(): old.queue_free()
		chunks.clear()
		center=Vector2i(999,999)
		region=m
		ground=Color(color)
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
				var step=1 if max(abs(i),abs(j))<=1 else 2
				if key not in chunks or chunks[key].get_meta("step")!=step: pending.append([key,step])
		pending.sort_custom(func(a,b):return a[0].distance_squared_to(cell)<b[0].distance_squared_to(cell))
		grid.region=Rect2i(cell*SIDE-Vector2i(32,32),Vector2i(96,96))
		grid.update()
		for x in range(grid.region.position.x,grid.region.end.x):
			for z in range(grid.region.position.y,grid.region.end.y):
				if abs(x)>90 or z<-246 or z>65: grid.set_point_solid(Vector2i(x,z))
				elif abs(x)<3: grid.set_point_weight_scale(Vector2i(x,z),.85)
	for n in (9 if chunks.is_empty() else 1):
		if pending:
			var entry=pending.pop_front()
			make_chunk(entry[0],entry[1])

func route(v,dest):
	var diff=(dest-v).limit_length(25)
	return grid.get_point_path(Vector2i(v.round()),Vector2i((v+diff).round()))
