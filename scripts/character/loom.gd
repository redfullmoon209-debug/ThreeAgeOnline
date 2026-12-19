extends RefCounted
# Bind-space modelling. All parts share an indexed surface, even the weapons.
static var paint:ShaderMaterial
var names=[]
var parents=[]
var rest=[]
var verts=PackedVector3Array()
var norms=PackedVector3Array()
var colors=PackedColorArray()
var indices=PackedInt32Array()
var bones=PackedInt32Array()
var weights=PackedFloat32Array()
var slot=0
var secondary=0
var mix_weight=0.0
var far=false
var gold=Color("ffce69")
var dark=Color("292039")
var cream=Color("fff2d2")
var gem=Color("58f8d8")

func joint(key,parent,at):
	names.append(key)
	parents.append(names.find(parent))
	rest.append(at)
	use(key)

func use(key,other="",blend=0.0):
	slot=names.find(key)
	secondary=slot if not other else names.find(other)
	mix_weight=blend

func vertex(p,n,c):
	verts.push_back(p)
	norms.push_back(n)
	colors.push_back(c)
	bones.push_back(slot)
	bones.push_back(secondary)
	bones.push_back(0)
	bones.push_back(0)
	weights.push_back(1.0-mix_weight)
	weights.push_back(mix_weight)
	weights.push_back(0.0)
	weights.push_back(0.0)

func bridge(base,num):
	for k in num:
		var a=base+k
		var b=base+(k+1)%num
		indices.append_array(PackedInt32Array([a,b,a+num,b,b+num,a+num]))

# Horizontal rings [height, half-width, half-depth, forward shift, optional colour].
func loft(o,rows,c,count=12):
	var n=maxi(5,count/2) if far else count
	for j in rows.size():
		var r=rows[j]
		var prev=rows[maxi(j-1,0)]
		var next=rows[mini(j+1,rows.size()-1)]
		var slope=(prev[1]-next[1])/maxf(.0001,next[0]-prev[0])
		var z=r[3] if r.size()>3 else 0
		for i in n:
			var t=TAU*i/n
			var normal=Vector3(sin(t),slope,cos(t)*r[1]/maxf(.001,r[2])).normalized()
			vertex(o+Vector3(sin(t)*r[1],r[0],cos(t)*r[2]+z),normal,r[4] if r.size()>4 else c)
		if j: bridge(verts.size()-2*n,n)

func oval(o,s,c,n=10):
	loft(o,[[-s.y,.001,.001],[-s.y*.72,s.x*.7,s.z*.7],[0,s.x,s.z],[s.y*.72,s.x*.7,s.z*.7],[s.y,.001,.001]],c,n)

# Sweep a tapered elliptical section along a 3D centre line.
func curl(path,radii,c,sides=7,flat=1.0,axis=Vector3.RIGHT):
	var n=maxi(3,sides/2) if far else sides
	var u=axis
	for i in path.size():
		var a=path[maxi(0,i-1)]
		var b=path[mini(path.size()-1,i+1)]
		var tangent=(b-a).normalized()
		if absf(u.dot(tangent))>.97: u=Vector3.UP if absf(tangent.y)<.9 else Vector3.BACK
		var v=tangent.cross(u).normalized()
		u=v.cross(tangent).normalized()
		for k in n:
			var ang=k*TAU/n
			var normal=(u*cos(ang)+v*sin(ang)/flat).normalized()
			vertex(path[i]+(u*cos(ang)+v*sin(ang)*flat)*radii[i],normal,c)
		if i: bridge(verts.size()-2*n,n)

func line(a,b,r,c,tip=-1.0,n=6):
	curl([a,b],[r,r if tip<0 else tip],c,n)

func panel(points,c,n=Vector3.BACK):
	var base=verts.size()
	for p in points: vertex(p,n,c)
	for j in range(1,points.size()-1):
		indices.append_array(PackedInt32Array([base,base+j,base+j+1]))

func jewel(o,w,h,c):
	var p=[o+Vector3.UP*h,o+Vector3.RIGHT*w,o-Vector3.UP*h,o-Vector3.RIGHT*w]
	for i in 4:
		panel([p[i],p[(i+1)%4],o+Vector3.BACK*w*.6],c.lightened(.28) if i<2 else c.darkened(.22))

func bake(pattern=null):
	if not paint:
		paint=ShaderMaterial.new()
		paint.shader=preload("res://scripts/character/cel.gdshader")
	var arr=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=verts
	arr[Mesh.ARRAY_NORMAL]=norms
	arr[Mesh.ARRAY_COLOR]=colors
	arr[Mesh.ARRAY_INDEX]=indices
	if pattern:
		# Only the supplied body receives the cut of the clothes. Leave added geometry unmarked.
		for slot in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
			var coords=pattern[0 if slot==Mesh.ARRAY_TEX_UV else 1].duplicate()
			coords.resize(verts.size())
			arr[slot]=coords
	arr[Mesh.ARRAY_BONES]=bones
	arr[Mesh.ARRAY_WEIGHTS]=weights
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	mesh.surface_set_material(0,paint)
	var skin=Skin.new()
	for i in names.size(): skin.add_bind(i,Transform3D(Basis.IDENTITY,-rest[i]))
	return {"mesh":mesh,"skin":skin,"names":names,"parents":parents,"rest":rest,"tris":indices.size()/3}
