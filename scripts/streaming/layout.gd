extends RefCounted
# Metres, north = -Z. Client and authoritative simulation share the same footprints.
const Frontiers=preload("res://scripts/streaming/frontiers.gd")
const BIN=16.0
const BODY=.38
var d=preload("res://scripts/core/catalog.gd").load_all()
var areas={}
var buckets={}
var blockers={}
var capital_packs=[]

func _init():
	for m in d.maps.size():
		var area=Frontiers.plan(m) if m in [4,5] else d.landscape[str(m)]
		areas[m]=area
		buckets[m]={}
		blockers[m]=[]
		for ob in area.objects:
			if not ob[10]: continue
			var v=Vector2(ob[3],ob[4])
			var half=Vector2(ob[5],ob[6])*.5
			var rot=deg_to_rad(ob[9])
			var ext=Vector2(absf(cos(rot))*half.x+absf(sin(rot))*half.y,absf(sin(rot))*half.x+absf(cos(rot))*half.y)
			var shape=[v,half,rot,ob[1] in ["Cylinder","Cone"]]
			blockers[m].append(shape)
			var a=cell(v-ext-Vector2.ONE*3)
			var b=cell(v+ext+Vector2.ONE*3)
			for x in range(a.x,b.x+1):
				for z in range(a.y,b.y+1):
					var id=Vector2i(x,z)
					if not buckets[m].has(id): buckets[m][id]=[]
					buckets[m][id].append(shape)
	capital_packs=preload("res://scripts/streaming/hunting.gd").build(self)

func cell(v):
	return Vector2i((v/BIN).floor())

func arrival(m):
	var a=d.maps[m].get("arrival",[0,0])
	return Vector2(a[0],a[1])

func exit_at(m):
	var a=areas[m].exit
	return Vector2(a[0],a[1])

func protected_at(m,v):
	if m in [4,5]:return (v/Vector2(15,10)).length_squared()<=1.0
	var side=areas[m].safe
	if m==0:return v.length_squared()<=side*side
	if m>=6:
		var r=areas[m].size*.5
		return absf(v.x)<=side and v.y>=r and v.y<=r+2*side
	return maxf(absf(v.x),absf(v.y))<=side

func obstructed(shape,v,pad):
	var rel=(v-shape[0]).rotated(-shape[2])
	if shape[3]:return rel.length_squared()<pow(shape[1].x+pad,2)
	var offset=rel.abs()-shape[1]
	return maxf(offset.x,offset.y)<pad

func open(m,v,pad=BODY):
	if m in [4,5] and not Frontiers.walkable(m,v,pad):return false
	var area=areas[m]
	var r=area.size*.5
	if m>=6:
		if v.length_squared()>pow(r-pad,2):
			var landing=v.y>=r and absf(v.x)<=area.safe-pad and v.y<=r+area.safe*2-pad
			var throat=absf(v.x)<=6-pad and v.y>=r-4 and v.y<=r+1
			if not landing and not throat:return false
	elif maxf(absf(v.x),absf(v.y))>r-pad:return false
	for shape in buckets[m].get(cell(v),[]):
		if obstructed(shape,v,pad):return false
	return true

func clear(m,a,b,pad=.04):
	if m>=6 and (a.y>=areas[m].size*.5)!=(b.y>=areas[m].size*.5):
		var x=lerpf(a.x,b.x,(areas[m].size*.5-a.y)/(b.y-a.y))
		if absf(x)>6-pad:return false
	var steps=maxi(1,ceili(a.distance_to(b)/.75))
	for j in range(1,steps+1):
		if not open(m,a.lerp(b,float(j)/steps),pad):return false
	return true

func move(m,at,to):
	var steps=maxi(1,ceili(at.distance_to(to)/.45))
	var delta=(to-at)/steps
	for j in steps:
		var next=at+delta
		if m>=6 and (at.y>=areas[m].size*.5)!=(next.y>=areas[m].size*.5) and maxf(absf(at.x),absf(next.x))>6-BODY:
			break
		if open(m,next):at=next
		elif open(m,Vector2(next.x,at.y)):at.x=next.x
		elif open(m,Vector2(at.x,next.y)):at.y=next.y
	return at

func portal(m,v):
	if not areas.has(m):return -1
	for a in areas[m].portals:
		if v.distance_to(Vector2(a[0],a[1]))<=5:return a[2]
	return -1

# A* is built only for the active route, never on the server. Follow the same
# walkable ground as manual movement; gaps cannot be cut diagonally.
var nav=AStarGrid2D.new()
var active=-1
func build_grid(m):
	active=m
	var step=2 if m<4 else 1
	var r=int(areas[m].size*.5/step)
	nav.region=Rect2i(-r,-r,r*2+1,r*2+1+(areas[m].safe*2 if m>=6 else 0))
	if m in [4,5]:nav.region=Rect2i(-90,-246,181,312)
	nav.cell_size=Vector2.ONE*step
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	if m in [4,5]:
		for z in range(-246,66):
			for x in range(-90,91):
				if not open(m,Vector2(x,z),.74):nav.set_point_solid(Vector2i(x,z))
	elif m>=6:
		for x in range(-r,r+1):
			for z in range(-r,nav.region.end.y):
				if not open(m,Vector2(x,z)) or (z==r and abs(x)>=6): nav.set_point_solid(Vector2i(x,z))
	else:
		for obj in blockers[m]:
			var v=obj[0]/step
			var bound=obj[1] if obj[2]==0 else Vector2.ONE*obj[1].length()
			var ext=(bound+Vector2.ONE*2)/step
			for x in range(floori(v.x-ext.x),ceili(v.x+ext.x)+1):
				for z in range(floori(v.y-ext.y),ceili(v.y+ext.y)+1):
					var id=Vector2i(x,z)
					if nav.is_in_boundsv(id) and obstructed(obj,Vector2(id)*step,.81):nav.set_point_solid(id)
		for x in range(-r,r+1):
			for edge in [Vector2i(x,r),Vector2i(x,-r),Vector2i(r,x),Vector2i(-r,x)]:nav.set_point_solid(edge)

func nearest(m,v):
	var q=Vector2i((v/nav.cell_size).round())
	for span in 5:
		for x in range(-span,span+1):
			for z in range(-span,span+1):
				var id=q+Vector2i(x,z)
				if nav.is_in_boundsv(id) and not nav.is_point_solid(id) and clear(m,v,Vector2(id)*nav.cell_size,BODY):return id
	return q

func route(m,v,dest):
	if clear(m,v,dest,.68):return [dest]
	if active!=m:build_grid(m)
	var path=nav.get_point_path(nearest(m,v),nearest(m,dest))
	var waypoints=[]
	var anchor=v
	for i in range(1,path.size()):
		if i%6==0 or i==path.size()-1:
			if not clear(m,anchor,path[i],.56):
				for j in range(maxi(i-6,0),i):
					if not clear(m,anchor,path[j+1],.56):
						waypoints.append(path[j])
						anchor=path[j]
			waypoints.append(path[i])
			anchor=path[i]
	waypoints.append(dest)
	return waypoints
