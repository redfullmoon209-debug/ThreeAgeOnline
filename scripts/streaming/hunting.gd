extends RefCounted
# Satellite packs around the capital. (forward, lateral) in the gate's local frame.
# Stable IDs let existing saves pick up new groups without respawning old kills.
const ROUTES=[
	[165,10],[183,-13],[205,12],[233,-12],[262,13],[291,-14],
	[327,13],[356,-12],[382,13],[414,-13],[444,13],[476,-14]
]
const FORMATION=[Vector2(0,0),Vector2(4,4),Vector2(-3,7),Vector2(6,-4)]
const DIRS=[Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP]

static func build(land):
	var area=land.areas[0]
	var types=[[],[],[],[]]
	for a in land.d.monsters.values():
		if a.map!=0 or a.rank>=2:continue
		for i in 4:
			if a.level>=area.zones[i][0] and a.level<=area.zones[i][1]:types[i].append(a)
	for group in types:
		group.sort_custom(func(a,b):return a.level<b.level or (a.level==b.level and a.id<b.id))
	var occupied=[]
	for loc in land.d.spawn_points.values():
		if loc.map==0:
			for pt in loc.get("slots",[]):occupied.append(Vector2(pt[0],pt[1]))
	var packs=[]
	for side in 4:
		var forward=DIRS[side]
		var lateral=forward.orthogonal()
		for i in ROUTES.size():
			var depth=ROUTES[i][0]
			var offset=ROUTES[i][1]
			var spread=depth*.50+offset
			var offsets=[offset,-spread,spread]
			if i==0:offsets.append(-offset)
			if i%2==1:offsets.append_array([depth*.84,-depth*.84])
			for j in offsets.size():
				var centre=forward*depth+lateral*offsets[j]
				if occupied.any(func(pt):return pt.distance_squared_to(centre)<17*17):continue
				if area.portals.any(func(pt):return Vector2(pt[0],pt[1]).distance_squared_to(centre)<20*20):continue
				if not land.open(0,centre,1.0):continue
				var group=types[side]
				var tier=mini(group.size()-1,floori(float(i)*group.size()/ROUTES.size()))
				var unit=group[tier]
				var slots=[]
				for delta in FORMATION:
					var pos=centre+forward*delta.x+lateral*delta.y*signf(offsets[j])
					if not land.protected_at(0,pos) and land.open(0,pos,1.0) and land.clear(0,centre,pos,.65):
						slots.append(pos)
				if slots.size()<2:continue
				occupied.append(centre)
				packs.append({"id":"field_%d_%d_%d"%[side,i,j],"unit":unit,"slots":slots})
	fill_gaps(land,types,packs)
	return packs

# Loose clusters with repeatable positions keep saved monster IDs and quest types stable.
static func fill_gaps(land,types,packs):
	var bins={}
	for loc in land.d.spawn_points.values():
		if loc.map!=0:continue
		for pt in loc.get("slots",[]):remember(bins,Vector2(pt[0],pt[1]))
	for pack in packs:
		for pos in pack.slots:remember(bins,pos)
	var dirs=DIRS
	for side in 4:
		var f=dirs[side]
		var r=f.orthogonal()
		# Keep the gate approach readable. The nearest creatures flank the exit.
		for j in [-1,1]:
			var edge=[]
			for delta in [Vector2(158,5.4),Vector2(161,2.6),Vector2(164,6),Vector2(172,3.5),Vector2(178,6.2),Vector2(187,3)]:
				var at=f*delta.x+r*delta.y*j
				if land.open(0,at,1.0) and spaced(bins,at,3.2):
					edge.append(at)
					remember(bins,at)
			if edge:packs.append({"id":"field_%d_gate_%d"%[side,j],"unit":types[side][0],"slots":edge})
	for z in range(-19,20):
		for x in range(-17,18):
			var rng=RandomNumberGenerator.new()
			rng.seed=(z+23)*127+(x+31)
			var mid=Vector2(x*29+posmod(z,2)*14.5,z*25.2)+Vector2(rng.randf_range(-5,5),rng.randf_range(-4,4))
			var depth=maxf(absf(mid.x),absf(mid.y))
			if mid.length()<160 or depth>493 or not spaced(bins,mid,12.0) or not land.open(0,mid,1):continue
			var side=(0 if mid.y>0 else 3) if absf(mid.y)>absf(mid.x) else (1 if mid.x>0 else 2)
			var f=dirs[side]
			var group=types[side]
			var idx=clampi(floori((depth-155.0)/340.0*group.size()+rng.randf_range(-.36,.36)),0,group.size()-1)
			var slots=[]
			var total=rng.randi_range(4,6)
			var angle=rng.randf_range(0,TAU)
			for j in total:
				var at=mid if not j else mid+Vector2.from_angle(angle+TAU*j/(total-1.0))*rng.randf_range(4,8)
				if at.length()<155 or at.dot(f)<=absf(at.dot(f.orthogonal())):continue
				if land.areas[0].portals.any(func(pt):return at.distance_squared_to(Vector2(pt[0],pt[1]))<14*14):continue
				if not land.open(0,at,1) or not land.clear(0,mid,at,.6) or not spaced(bins,at,3.3):continue
				slots.append(at)
			if slots.size()<2:continue
			for pos in slots:remember(bins,pos)
			packs.append({"id":"field_%d_grove_%d_%d"%[side,x,z],"unit":group[idx],"slots":slots})

	# Unpaired scouts break up the space between dens without crowding the camps.
	for z in range(-490,491,21):
		for x in range(-490,491,21):
			var pt=Vector2(x+4.0*sin(z*7.1),z+4.0*cos(x*.94))
			var depth=maxf(absf(pt.x),absf(pt.y))
			if pt.length()<156 or not spaced(bins,pt,10.5) or not land.open(0,pt,1.3):continue
			if land.areas[0].portals.any(func(loc):return pt.distance_squared_to(Vector2(loc[0],loc[1]))<196):continue
			var side=(0 if pt.y>0 else 3) if absf(pt.y)>absf(pt.x) else (1 if pt.x>0 else 2)
			var group=types[side]
			var tier=clampi(floori((depth-155.0)*group.size()/340.0),0,group.size()-1)
			remember(bins,pt)
			packs.append({"id":"field_%d_roam_%d_%d"%[side,x,z],"unit":group[tier],"slots":[pt]})

static func remember(bins,pt):
	var k=Vector2i((pt/16.0).floor())
	if not bins.has(k):bins[k]=[]
	bins[k].append(pt)

static func spaced(bins,pt,gap):
	var k=Vector2i((pt/16.0).floor())
	for a in range(k.x-1,k.x+2):
		for b in range(k.y-1,k.y+2):
			for other in bins.get(Vector2i(a,b),[]):
				if pt.distance_squared_to(other)<gap*gap:return false
	return true
