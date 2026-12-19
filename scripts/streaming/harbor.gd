extends RefCounted
const Coast=preload("res://scripts/streaming/frontiers.gd")
static func build(town):
	var sea=MeshInstance3D.new()
	var surface=PlaneMesh.new()
	surface.size=Vector2(300,650)
	surface.subdivide_width=150
	surface.subdivide_depth=85
	sea.mesh=surface
	sea.position=Vector3(165,-.46,-95)
	var water=ShaderMaterial.new()
	water.shader=preload("res://scripts/streaming/tide.gdshader")
	sea.material_override=water
	sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.add_child(sea)
	for z in Coast.PIERS:
		for x in range(18,51):
			town.add_shape("Box",x+.5,z,.975,7,.4,Color("aa6640").lightened(.045*(x%4)),-.35)
			if x%4:continue
			for side in [-1,1]:
				town.add_shape("Cylinder",x,z+side*3.66,.42,.42,3.8,Color("643724"),-2.8)
				town.add_shape("Cylinder",x,z+side*3.66,.49,.49,.22,Color("deb476"),.58)
		for s in [-1,1]:
			var x=42+s*4
			var y=z+s*7.5
			town.add_shape("Box",x,y,3.38,9,1.05,Color("64382b"),-.56)
			town.add_shape("Box",x,y,3.62,9.5,.19,Color("dd9655"),.49)
			town.add_shape("Cylinder",x,y,.18,.18,9,Color("59311f"))
			for side in [-1,1]:
				town.add_shape("Box",x+side*1.71,y,.17,9.5,.59,Color("863726"),.61)
				town.add_shape("Box",x+side*1.71,y,.22,9.5,.1,Color("efb854"),1.2)
				town.add_shape("Sail",x,y+side*1.97,3.56,.12,6.4 if side==s else 4.3,Color("fff0ce" if side==s else "bf422f"),1.84,side*PI*.5)
				town.add_shape("Box",x,y+side*1.97,.14,4,.14,Color("5f361e"),1.73)
			town.add_shape("Box",x,y+1,.15,2,.84,Color("cf4233"),8.36)
		town.sign_at(Vector2(21,z),"ท่าเรือ • "+town.field.d.maps[4].name,Color("ffedbb"),3.6)
