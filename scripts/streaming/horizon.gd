extends RefCounted
# A parallax layer beyond the playable terrain. No map objects, mobs or collisions.
static func build(sky):
	sky.material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.material.disable_fog=true
	sky.material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var rng=RandomNumberGenerator.new()
	rng.seed=68152
	for j in 56:
		var dir=Vector2.from_angle(j*TAU/56)
		var pt=dir*rng.randf_range(242,278)
		var h=10+rng.randf_range(0,31)+19*sin(j*.72)
		sky.add_shape("Cone",pt.x,pt.y,89,62,h+72,Color("a0bdce").lightened(rng.randf_range(0,.27)),-72,j)
		pt=dir*217
		sky.add_shape("Rock",pt.x,pt.y,47,40,52+h*.49,Color("87acbc").lightened(rng.randf_range(0,.19)),-51,j)
	for j in 14:
		var angle=TAU*(j+.31)/14
		var dir=Vector2.from_angle(angle)
		var fulcrum=dir*rng.randf_range(143,180)
		var h=rng.randf_range(10,24) if j%2 else rng.randf_range(16,31)
		var width=rng.randf_range(12,32)
		for i in 7:
			var pt=fulcrum+Vector2.from_angle(TAU*i/7)*width*.28
			var tall=rng.randf_range(8,20)
			sky.add_shape("Spire",pt.x,pt.y,width*.49,width*.45,tall,Color("516d8d").lightened(i*.038),h-tall,i)
		sky.add_shape("Cylinder",fulcrum.x,fulcrum.y,width,width,.88,Color("53887d"),h-.7)
		for k in [-1,0,1]:
			var point=fulcrum+dir.orthogonal()*k*width*.30
			var n=(5 if j%3==0 else 3) if not k else 1+j%2
			for i in n:
				var w=(8 if not k else 4.7)-.55*i
				var y=h+3.1*i
				sky.add_shape("Box",point.x,point.y,w*.64,w*.64,2.34,Color("d09b76"),y,angle)
				sky.add_shape("Box",point.x,point.y,w*.68,w*.68,.48,Color("ffe1a3"),y+1.2,angle)
				sky.add_shape("Eave",point.x,point.y,w*1.35,w*1.35,2.1,Color("354f71"),y+2,angle)
			sky.add_shape("Cone",point.x,point.y,1.8,1.8,3.9,Color("ffd486"),h+3.1*n)
		if j%2:
			var edge=fulcrum-dir*width*.48
			sky.add_shape("Box",edge.x,edge.y,1.5,1.5,28,Color("abe6ed"),h-28)
		for i in 14:
			var pt=fulcrum+Vector2.from_angle(i*2.4)*Vector2(31,26)*rng.randf()
			var size=rng.randf_range(10,26)
			sky.add_shape("Cloud",pt.x,pt.y,size,size*.77,size*.33,Color("d2e2e6").lightened(rng.randf_range(.03,.57)),h-14+rng.randf_range(-6,4),i)
	sky.flush()
