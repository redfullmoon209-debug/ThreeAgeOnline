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
	return packs
