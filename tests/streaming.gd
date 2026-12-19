extends SceneTree
const Graphics=preload("res://scripts/ui/graphics.gd")
const Terrain=preload("res://scripts/streaming/terrain.gd")
var failed=0
var checked=0
func verify(test,label):
	checked+=1
	if not test:
		failed+=1
		if failed<6:printerr("FAILED ",label)

func _initialize():run.call_deferred()

func run():
	var gfx=Graphics.new()
	for i in 28:gfx.sample(.05)
	verify(gfx.tier==1,"one slow window")
	for i in 18:gfx.sample(.05)
	verify(gfx.tier==0,"adaptive drop")
	for i in 360:gfx.sample(1./60.)
	verify(gfx.tier==0,"no oscillation")
	for i in 540:gfx.sample(1./60.)
	verify(gfx.tier==1,"adaptive recovery")
	gfx.mode=2
	for i in 180:gfx.sample(.06)
	verify(gfx.tier==1,"manual override")
	var t=Terrain.new()
	root.add_child(t)
	t.budget_usec=900
	for m in [0,4,5,0,6,7,2,3,1,4,5,0]:
		var arrival=t.land.arrival(m)
		for tick in 14:
			var pos=arrival+Vector2(0,[-1.,.0,.5,32.1,31.9,65.,-32.,0.,155.,223.,153.,146.,0.,0.][tick]) if m==0 else arrival
			t.update(pos,m,t.d.maps[m].ground)
			verify(t.maps.size()<=3 and t.district.region==m and t.district.visible,"landmark cache")
			verify(t.chunks.size()<=49,"bounded resident tiles")
			if m>=6:
				verify(not t.chunks and not t.work and not t.pending and not t.waiting,"arena clears all previous work")
				continue
			for x in range(-1,2):
				for z in range(-1,2):
					var tile=t.chunks.get(t.center+Vector2i(x,z))
					verify(tile and tile.visible and tile.mesh,"landing footprint")
			await process_frame
		if m>=6:continue
		for i in 1800:
			if not t.pending and not t.waiting and not t.work:break
			t.update(arrival,m,t.d.maps[m].ground)
		verify(not t.pending and not t.waiting and not t.work,"stream converges")
		verify(t.chunks[t.center].get_meta("step")==t.detail_step(t.center),"near detail")
		for k in t.chunks:
			var tile=t.chunks[k]
			if tile.visible:
				verify(tile.has_meta("decorated"),"props ready")
				if k in t.district.roads:verify(tile.get_child_count()>0,"road stored with tile")
		await process_frame
	verify(t.reused>0,"reuse after backtracking")
	print("STREAM ",checked," checks, failures ",failed," reused ",t.reused)
	quit(1 if failed else 0)
