extends RefCounted
# Curl only points beyond the wrist in bind space. Three shared mesh variants
# per body, with the original skin, UVs and weights. No per-frame mesh writes.
static func posed_mesh(kit,right,left):
	var mask=int(right)+2*int(left)
	if not mask:return kit.mesh
	if not kit.has("fists"):kit.fists={}
	if mask in kit.fists:return kit.fists[mask]
	var arrays=kit.mesh.surface_get_arrays(0)
	var vertices=arrays[Mesh.ARRAY_VERTEX]
	var normals=arrays[Mesh.ARRAY_NORMAL]
	var tangents=arrays[Mesh.ARRAY_TANGENT]
	for slot in ["R","L"]:
		if not (right if slot=="R" else left):continue
		var wrist=kit.rest[kit.names.find("hand"+slot)]
		var k=-1 if slot=="R" else 1
		var reach=absf(wrist.x)*.127
		for i in vertices.size():
			var p=vertices[i]-wrist
			var d=k*p.x/reach
			if d<.99 or absf(p.y)>reach*.74:continue
			# A circular finger arc with a short return towards the palm.
			var angle=minf((d-.99)/.435,4.12)
			var radius=.435+p.y/reach
			var tip=maxf(0,d-.99-.435*4.12)
			var local=Vector3(k*(.99+sin(angle)*radius+cos(angle)*tip),-.435+cos(angle)*radius-sin(angle)*tip,p.z/reach)
			vertices[i]=wrist+local*reach
			var bend=Basis(Vector3.BACK,-k*angle)
			normals[i]=bend*normals[i]
			if tangents:
				var v=bend*Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])
				for j in 3:tangents[4*i+j]=v[j]
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TANGENT]=tangents
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,kit.mesh.surface_get_material(0))
	kit.fists[mask]=result
	return result
