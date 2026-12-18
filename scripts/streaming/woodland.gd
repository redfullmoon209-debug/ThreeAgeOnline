extends RefCounted
# One batch per shape and streamed ground tile, with stable placement across LOD changes.
static var shapes={}
static var material
var batch={}
var terrain
var rng=RandomNumberGenerator.new()

func put(kind,pt,base,w,h,d,color,angle=0.0):
	if not batch.has(kind):batch[kind]=[]
	var basis=Basis(Vector3.UP,angle).scaled_local(Vector3(w,h,d))
	batch[kind].append([Transform3D(basis,terrain.point(pt)+Vector3.UP*(base+h*.5)),Color(color)])

func flush(parent):
	if not material:
		material=StandardMaterial3D.new()
		material.vertex_color_use_as_albedo=true
		material.roughness=.94
		var cone=CylinderMesh.new()
		cone.radial_segments=7
		cone.rings=1
		cone.height=1
		cone.top_radius=0
		var globe=SphereMesh.new()
		globe.radial_segments=7
		globe.rings=3
		globe.height=1
		shapes={"cone":cone,"round":globe,"box":BoxMesh.new()}
	for k in batch:
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=shapes[k]
		mm.instance_count=batch[k].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,batch[k][i][0])
			mm.set_instance_color(i,batch[k][i][1])
		var node=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.material_override=material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

func road(pt):
	var x=absf(pt.x)
	var z=absf(pt.y)
	var edge=maxf(x,z)
	var lane=minf(minf(x,z),minf(absf(x-z)*.707,absf(maxf(x,z)*.5-minf(x,z))*.894))
	for radius in [172,314,464]:lane=minf(lane,absf(edge-radius))
	return lane

func tree(pt,scale_v,tint,evergreen):
	var s=scale_v
	put("round",pt,-.05,3.4*s,.15,3.1*s,"345037")
	put("box",pt,-.12,.38*s,3.6*s,.36*s,"633f31",.48)
	if evergreen:
		for i in 3:put("cone",pt,(1.2+i*1.22)*s,(4.4-i*.91)*s,(3.5-i*.36)*s,(4.8-i*.92)*s,tint.lightened(.073*i),i)
	else:
		for j in 4:
			var off=Vector2.from_angle(j*2.1)*(.0 if j==3 else 1.07)*s
			put("round",pt+off,(2.2+j*.45)*s,3.5*s,2.7*s,3.1*s,tint.lightened(.068*j),j)
	for i in 3:
		var at=pt+Vector2.from_angle(i*2.09)*.65*s
		put("round",at,-.18,.96*s,.94*s,1.25*s,"456531",i)

func build(tile,field,cell):
	terrain=field
	var origin=Vector2(cell)*32.0
	if maxf(absf(origin.x+16),absf(origin.y+16))<139:return
	rng.seed=87867+cell.x*421+cell.y
	for i in 46:
		var pt=origin+Vector2(rng.randf()*32,rng.randf()*32)
		var edge=maxf(absf(pt.x),absf(pt.y))
		if edge<153 or edge>497 or road(pt)<5.2 or not field.land.open(0,pt,1.1):continue
		var south=pt.y>=absf(pt.x)
		var dark=-pt.y>=absf(pt.x)
		var ink=Color("32724a" if south else "174951" if dark else "ad5125" if pt.x<0 else "217561")
		var s=rng.randf_range(.74,1.35)
		if i<5 and road(pt)>8 and edge>164:
			tree(pt,s,ink,dark or i%2==1)
		elif i<11:
			for j in 3:
				var q=pt+Vector2.from_angle(j*2.1)*.62
				put("round",q,-.37,1.8*s,(1.6-j*.39)*s,1.29*s,"687a74" if j==0 else "506d4c",j)
		else:
			for j in 4:
				var q=pt+Vector2.from_angle(j*2.02)*.33*s
				put("cone",q,-.04,.32*s,(.21+j*.08)*s,.28*s,"59833e" if j%2==0 else "74a447",j)
				if i%3==0 and j%2:put("round",q,(.16+j*.08)*s,.17,.15,.18,"ffe571" if south else "eebbf4")
	# Stone lanterns and paired groves just outside the four gates.
	for forward in [Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP]:
		for side in [-1,1]:
			var right=forward.orthogonal()*side
			for depth in [155,186,228,270,350,398,447]:
				var point=forward*depth+right*6.7
				if Vector2i((point/32).floor())!=cell:continue
				put("box",point,-.08,1.05,.48,1.05,"475c62")
				put("box",point,.4,.44,1.16,.44,"694032")
				put("box",point,1.55,.82,.15,.82,"305056")
				put("box",point,1.7,.54,.76,.54,"ffc363")
				put("cone",point,2.46,1.74,.65,1.74,"264e56",.24)
				put("round",point,3.03,.22,.38,.22,"dca547")
			for depth in [159,184,202]:
				var pt=forward*depth+right*(14 if depth!=184 else 21)
				if Vector2i((pt/32).floor())==cell:tree(pt,1.45,Color("357353" if side<0 else "ca6730"),depth==184)
	flush(tile)
