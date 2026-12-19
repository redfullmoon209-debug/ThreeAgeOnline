extends RefCounted
# World coordinates shared by the shore mesh, pier planks and pathfinding.
const PIERS=[0,-58,-116,-174]
const END=51.0
const HALF_WIDTH=3.5

static func shoreline(z):
	return 27+3.0*sin(z*.08)+1.8*sin(z*.19)

static func pier_distance(z):
	var delta=INF
	for at in PIERS:delta=minf(delta,absf(z-at))
	return delta

static func walkable(m,v,pad):
	if absf(v.x)>90-pad or v.y<-246+pad or v.y>65-pad:return false
	if m!=4:return true
	return v.x<=shoreline(v.y)-pad or (v.x<END-pad and pier_distance(v.y)<=HALF_WIDTH-pad)

static func plan(m):
	var objects=[]
	# Keep the original north hunting corridor, west gate approach and training area open.
	for i in 12:
		var z=33-i*23
		for j in 3:
			var x=-52-j*14+sin(i*3+j)*4
			if absf(z-x*37.0/72)<8:continue
			objects.append(["Grove","Cylinder","pine",x,z,1.1,1.1,8,0,0,1])
		if m==5:
			objects.append(["Grove","Cylinder","pine",46+sin(i*1.6)*10,z,1.1,1.1,8,0,0,1])
			objects.append(["Grove","Cylinder","pine",55+cos(i)*6,z+5,1.1,1.1,8,0,0,1])
		elif i%2==0:
			objects.append(["Grove","Cylinder","pine",17,z,1,1,7,0,0,1])
	for row in [[-12,12],[-20,9],[-32,3],[-16,-19],[11,12],[-9,-14]]:
		objects.append(["Grove","Cylinder","pine",row[0],row[1],1.1,1.1,9,0,0,1])
	if m==5:
		for row in [[12,-9],[15,-14],[28,-12],[33,-11],[40,6],[18,16],[-13,-21]]:
			objects.append(["Grove","Cylinder","pine",row[0],row[1],1.24,1.24,10,0,0,1])
	for x in [-23,-32,-41]:
		objects.append(["Shop7","Box","wood",x,12,6.8,4.6,3.7,0,180,1])
	if m==5:
		for z in [-20,-57,-97,-146,-196]:
			for side in [-1,1]:
				var x=side*(22+3*sin(z))
				if z==-20 and side==-1:continue
				objects.append(["Ruin","Box","stone",x,z,6,6,9,0,0,1])
				objects.append(["Rubble","Box","dark",side*32,z+2,12,2,2.5,0,0,1])
		for side in [-1,1]:
			objects.append(["Ruin","Box","stone",side*12,22,6,6,8,0,0,1])
		objects.append(["Rubble","Box","dark",0,24,17,2,2.5,0,0,1])
	else:
		objects.append(["Lighthouse","Cylinder","plaster",19,-12,5,5,13,0,0,1])
		objects.append(["Station","Box","plaster",-16,26,12,9,5,0,180,1])
	return {"objects":objects,"size":500,"safe":15,"portals":[]}
