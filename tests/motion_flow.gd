extends SceneTree
# Reproduce a 20 Hz skill clock, measure the actual animated skeleton and
# socket transforms. Run with -- --require-kits for the private trial assets.
const Actor=preload("res://scripts/character/actor.gd")
const CASES=[["ดาบใหญ่","smash",1],["ดาบคู่","twin",2],["ธนู","arrow",1],["คทา","fire",1],["ดาบ","slash",1]]
var failures=0

func _initialize(): run.call_deferred()

func expect(ok,message):
	if not ok:
		failures+=1
		push_error(message)

func sample(sex,row,fps):
	var a=Actor.new()
	root.add_child(a)
	a.dress(str([sex,row]),"hero",[sex,0,0,0,0,0],"645976",row[0],1.,null,2,0,[3,3,3,3],"โล่" if row[0]=="ดาบ" else "")
	var dt=1./fps
	var last={}
	var peak=0.
	var joint_peak=0.
	var drift=0.
	var track=[]
	for i in range(fps*3):
		var t=i*dt
		var tick=floor((t+.00001)*20.)*.05
		var fx={}
		if tick>=1.6 and tick<2.19+.1*(row[2]-1):
			fx={"name":row[1],"time":tick-1.6,"impact":.37,"hits":row[2],"stamp":1.6}
		a.animate(dt,t>=.4 and t<1.4,fx,false,false,false,t<.8)
		var sk=a.rig
		for side in a.wear.grips:
			var prop=a.wear.grips[side]
			var joint=sk.get_bone_global_pose(sk.find_bone("hand"+side))
			var tool=joint*prop.transform
			var end=prop.mesh.get_aabb().end
			var tip=tool*(Vector3(0,0,end.z) if row[0]=="ดาบ" else Vector3(0,end.y,0))
			if i>0:peak=maxf(peak,tip.distance_to(last[side]))
			if i%(fps/30)==0:track.append(tip)
			last[side]=tip
			if a.wear.heavy:
				var left=sk.get_bone_global_pose(sk.find_bone("handL"))
				var grip=left*(Vector3(.99,-.435,0)*a.wear.reach)
				drift=maxf(drift,grip.distance_to(tool*Vector3(0,-.055*a.wear.height,0)))
		for bone in ["armR","elbowR","handR","armL","elbowL","handL"]:
			var q=sk.get_bone_pose_rotation(sk.find_bone(bone)).normalized()
			if i>0:joint_peak=maxf(joint_peak,q.angle_to(last[bone]))
			last[bone]=q
	var label=str(sex," ",row[0]," ",fps)
	print(label," peak_mm=",roundi(peak*1000)," joint_deg=",roundi(rad_to_deg(joint_peak))," support_mm=",snappedf(drift*1000,.001))
	expect(drift<.001,label+" secondary grip")
	expect(peak*fps>1. and peak*fps<18.,label+" tip speed")
	expect(joint_peak*fps<28.,label+" joint speed")
	a.free()
	return track

func check_interpolation(a):
	for rate in [30,60,120]:
		a.sample_time=-INF
		for i in rate:
			var t=float(i)/rate
			var sample_time=floor(t*20.+.00001)*.05
			a.place(Vector3.RIGHT*sample_time*4.,sample_time,(t-sample_time)*20.,1./rate)
			expect(absf(a.position.x-4.*maxf(0.,t-.05))<.0001,"uneven world motion")
		a.place(Vector3.RIGHT*20.,1.,0.,1./rate)
		expect(a.position.x==20.,"warp interpolation")

func check_chain():
	var room=load("res://tests/cross_room.tscn").instantiate()
	root.add_child(room)
	room.set_process(false)
	for sex in 2:
		room.sex=sex
		for item in range(room.TOOLS.size()):
			room.item=item
			room.select(10)
			room.select(4)
			room.select(4)
			var starts=0
			var previous=-1.
			for i in 130:
				if i in [0,10,11,12]:room.select(5)
				room._process(1./60.)
				if room.attack>=0 and (previous<0 or room.attack<previous):starts+=1
				previous=room.attack
				expect(room.actor.projectile_origin().is_finite(),"chained pose")
			expect(starts==2 and room.attack<0 and not room.queued,"one buffered follow-up")
			room.select(5)
			room.select(5)
			room.select(3)
			expect(not room.queued and room.attack<0,"swap cancels queued strike")
	room.free()

func run():
	var a=Actor.new()
	root.add_child(a)
	check_interpolation(a)
	a.free()
	check_chain()
	var packs=0
	for sex in 2:
		if Actor.CrossKit.for_actor("hero",2,false,sex).is_empty():continue
		packs+=1
		for row in CASES:
			var path=sample(sex,row,60)
			for rate in [30,120]:
				var track=sample(sex,row,rate)
				var worst=0.
				for j in path.size():worst=maxf(worst,path[j].distance_to(track[j]))
				print("  rate delta mm ",roundi(1000*worst))
				expect(worst<.16,"rate dependence")
	if "--require-kits" in OS.get_cmdline_user_args():expect(packs==2,"missing kit")
	Actor.CrossKit.packs.clear()
	print("Motion checks packs=",packs," failures=",failures)
	quit(int(failures>0))
