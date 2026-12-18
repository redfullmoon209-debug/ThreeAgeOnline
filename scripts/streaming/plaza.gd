extends MeshInstance3D
# One vertex-coloured surface for the two borders, waystones and service pads.
var surface=SurfaceTool.new()
var palette=StandardMaterial3D.new()

func _init():
	palette.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	palette.vertex_color_use_as_albedo=true
	palette.vertex_color_is_srgb=true
	palette.cull_mode=BaseMaterial3D.CULL_DISABLED
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func band(o,axes,width,ink,vertical=false,segments=80,steps=1):
	var prev=[]
	for i in segments+1:
		var a=TAU*i/segments
		var unit=Vector2(cos(a),sin(a))
		var offset=unit*axes
		var normal=(unit/axes).normalized()*width
		var row=[]
		for v in [offset-normal,offset+normal]:
			row.append(o+(Vector3(v.x,v.y,0) if vertical else Vector3(v.x,0,v.y)))
		if i and i%steps==0:
			for vertex in [prev[0],row[0],row[1],prev[0],row[1],prev[1]]:
				surface.set_color(ink)
				surface.add_vertex(vertex)
		prev=row

func rebuild(city,pads):
	visible=city.id<6
	if not visible:return
	surface.clear()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if city.id<4:
		for entry in pads:
			var o=Vector3(entry.at.x,.105,entry.at.y)
			band(o,Vector2.ONE*2,.14,entry.tint,false,40)
			band(o,Vector2.ONE*2.36,.065,Color("fff4cb"),false,48,2)
			if entry.role in [10,14] and (entry.role==10 or city.id==0):
				band(o+Vector3(0,2,-.8),Vector2.ONE*1.9,.16,entry.tint,true,48)
		mesh=surface.commit()
		material_override=palette
		return
	var red=Vector2(city.safe,city.safe_z)
	var edge=Vector2(city.town_x,city.town_z)
	band(Vector3.UP*.039,edge,.235,Color("393848"),false,192)
	band(Vector3.UP*.04,edge-Vector2.ONE*.42,.057,Color("f6d899"),false,192)
	band(Vector3.UP*.044,red,.177,Color("ed3245"),false,136)
	band(Vector3.UP*.043,red-Vector2.ONE*.35,.047,Color("ffac7c"),false,136)
	var centre=Vector3.UP*.027
	band(centre,Vector2.ONE*2.83,.037,Color("ecdbaf"))
	band(centre,Vector2.ONE*2.66,.052,Color("e4d9b2"),false,96,2)
	for i in 8:
		var dir=Vector3.RIGHT.rotated(Vector3.UP,i*PI/4)
		band(centre+dir*2.83,Vector2.ONE*.19,.043,Color("fff1c0"),false,4)
	for entry in pads:
		var o=Vector3(entry.at.x,.052,entry.at.y)
		var c=entry.tint
		var size=1.98 if entry.role in [10,14] else 1.43
		band(o,Vector2.ONE*size,.128,c,false,40)
		band(o,Vector2.ONE*(size-.26),.04,Color("fff4cb"),false,40)
		band(o,Vector2.ONE*(size+.21),.077,c,false,48,2)
		if entry.role in [10,14]:
			var radius=1.86 if entry.role==10 else 1.16
			var center=o+Vector3(0,radius+.12,-.85)
			band(center,Vector2.ONE*radius,.117,c,true,64)
			band(center,Vector2.ONE*(radius+.19),.043,Color("ffe9b2"),true,64)
			band(center,Vector2.ONE*(radius-.22),.047,c,true,48,2)
			for i in 7:
				var dir=Vector3.RIGHT.rotated(Vector3.BACK,i*PI/6)
				band(center+dir*(radius+.395),Vector2.ONE*.118,.044,c,true,4)
	mesh=surface.commit()
	material_override=palette
