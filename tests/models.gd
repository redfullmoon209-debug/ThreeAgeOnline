extends RefCounted
const Actor=preload("res://scripts/character/actor.gd")
const Sparks=preload("res://scripts/character/sparks.gd")
var actor=Actor.new()
var check:Callable
var maximum=0
var far_max=0
var skills=0
var strikes=0

func inspect(label):
	var mesh=actor.model.mesh
	var rig=actor.rig
	var data=mesh.surface_get_arrays(0)
	var tris=data[Mesh.ARRAY_INDEX].size()/3
	if actor.lod: far_max=maxi(far_max,tris)
	else: maximum=maxi(maximum,tris)
	var material=mesh.surface_get_material(0)
	var packed=actor.source_model.begins_with("cross-form-v2/")
	var correct=material==Actor.People.paint
	if packed:
		correct=material is StandardMaterial3D and material.albedo_texture!=null and actor.wear!=null
	elif not actor.source_model.is_empty():
		correct=material is ShaderMaterial and material.shader==Actor.Hero.MATERIAL
	check.call(mesh.get_surface_count()==1 and correct,label+" material")
	check.call(actor.model.skin.get_bind_count()==rig.get_bone_count(),label+" binds")
	var ok=true
	var v=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	for i in range(0,v.size(),4):
		if v[i]>=rig.get_bone_count() or v[i+1]>=rig.get_bone_count() or v[i+2]>=rig.get_bone_count() or v[i+3]>=rig.get_bone_count() or absf(weights[i]+weights[i+1]+weights[i+2]+weights[i+3]-1)>.001:
			ok=false
			break
	check.call(ok and tris>4 and mesh.get_aabb().size.is_finite(),label+" weights")
	if rig.find_bone("mantle")>=0:
		check.call(tris<(6500 if actor.lod else 24500),label+" geometry budget")
	actor.animate(.44,false,{},false)
	return tris

func check_motion(sex,age):
	var rig=actor.rig
	var label="hero %d/%d "%[sex,age]
	var palm=rig.find_bone("handR")
	var knee=rig.find_bone("kneeR")
	var coat=rig.find_bone("mantle")
	var before=rig.get_bone_global_pose(palm)
	if actor.wear:
		var fingers=rig.find_bone("gripL")>=0
		if fingers:
			for name in Actor.CrossKit.FINGERS:check.call(rig.find_bone(name)>=0,label+name)
		var height=actor.model.mesh.get_aabb().end.y
		if actor.wear.parts.has("Boots"):height-=actor.wear.parts.Boots.mesh.get_aabb().position.y
		check.call(coat>=0 and rig.get_bone_count()==(39 if fingers else 18) and rig.find_bone("hairTip")>=0 and height>1.,label+"Cross Form body")
	else:
		check.call(coat>=0 and actor.model.mesh.surface_get_array_len(0)>9000,label+"Blender body")
	for frame in 15:actor.animate(.03,false,{},false)
	check.call(before.origin.distance_to(rig.get_bone_global_pose(palm).origin)>.001,label+"breathing")
	for walk in [true,false]:
		var bend=0.0
		var low=INF
		var high=-INF
		for frame in 74:
			actor.animate(.02,true,{},false,false,false,walk)
			bend=maxf(bend,rig.get_bone_pose_rotation(knee).get_angle())
			var foot=rig.get_bone_global_pose(rig.find_bone("footL")).origin
			low=minf(low,foot.y)
			high=maxf(high,foot.y)
		check.call(high-low>.055 and (bend>.68 and bend<1.1 if walk else bend>1.37),label+("walk" if walk else "run"))
	actor.animate(.17,false,{},false)
	check.call(actor.motion.stride==0,label+"stop")
	actor.animate(.04,false,{},true)
	check.call(actor.motion.recoil>0,label+"impact")
	actor.animate(.44,false,{},false,true)
	check.call(rig.get_bone_pose_position(0).y<.25,label+"down")
	actor.animate(.44,false,{},false)
	check.call(rig.get_bone_pose_position(0).y>.6,label+"recover")

func exercise(g,callback):
	check=callback
	var font=ThemeDB.fallback_font
	for sex in 2:
		var last=0
		for age in 3:
			for j in 5:
				var look=[sex,(age+j)%4,j,age,age,j]
				var wp=g.d.classes[j].weapons[0]
				actor.dress("h","hero",look,"288275",wp,1,font,age,j,[1,1,1,1])
				var n=inspect("player")
				if j==0:
					check_motion(sex,age)
					var h=actor.rig.get_bone_global_pose(2).origin.y
					check.call(h>last,"growth")
					last=h
				var same=actor.model.mesh
				actor.dress("clone","hero",look,"288275",wp,1,font,age,j,[1,1,1,1])
				check.call(actor.model.mesh==same,"mesh cache")
				actor.dress("clone","hero",look,"288275",wp,1,font,age,j,[1,1,1,1],"",0,-1,true)
				check.call(inspect("LOD")<n,"reduced detail")
	var roles=0
	for m in 6:
		for i in g.npc_roles(m):
			var id=g.npc_key(m,i)
			actor.dress(id,"npc",[i%2,i%4,i%5,i%3,1],"bd6742","",1,font,2,0,[0,0,0,0],"",0,i)
			inspect(id)
			check.call(id in g.d.spawn_points and id in g.d.shops and actor.rig.find_bone("gripR")>=0,id)
			roles+=1
	check.call(roles==38,"NPC count")
	var weapons={}
	for it in g.d.items.values():
		var wp=it.get("weapon","")
		if wp and not wp in weapons:
			weapons[wp]=true
			var off=it.slot==1
			actor.dress(wp,"hero",[0,1,2,0,0],"227865","ดาบ" if off else wp,1,font,1,0,[2,2,2,2],wp if off else "",10)
			inspect(wp)
			check.call(actor.rig.find_bone("gripL" if off else "gripR")>=0,wp)
	var species={}
	for id in g.d.monsters.keys()+g.d.bosses.keys()+Actor.Fauna.SMALL.keys()+["dummy","loot"]:
		var rank=g.d.monsters.get(id,g.d.bosses.get(id,{})).get("rank",0)
		var family=Actor.Fauna.species(id)
		check.call(family>=0 or id in ["dummy","loot"],"mapped "+id)
		if family>=0: species[family]=true
		for far in [false,true]:
			actor.dress(id,"beast",[id,rank],"","",1,font,2,0,[0,0,0,0],"",0,-1,far)
			inspect(id)
			if family<0: continue
			var idx=actor.rig.find_bone("chest")
			var before=actor.rig.get_bone_pose_rotation(idx)
			actor.animate(.14,true,{"name":"bite","impact":.12,"time":.12,"hits":1},false)
			check.call(not before.is_equal_approx(actor.rig.get_bone_pose_rotation(idx)),id+" bite")
			actor.animate(.44,false,{},true,true)
			check.call(actor.motion.fall==1.0,"death")
			actor.animate(.44,false,{},false)
	check.call(species.size()==47 and weapons.size()==17,"model registry")
	actor.dress("rider","hero",[1,2,3,1,1,4],"358eb0","ไม้",1,font)
	actor.animate(.44,true,{},false,false,false,false,.5,true)
	check.call(actor.motion.ride==1 and actor.motion.stride==1,"mount")
	actor.animate(.44,false,{},false,true)
	check.call(actor.motion.ride==0 and actor.motion.fall==1,"dismount and fall")
	actor.animate(.44,false,{},false)
	check.call(actor.motion.fall==0,"revive")
	print("ANIME NPC ",roles," species ",species.size()," weapons ",weapons.size()," max triangles ",maximum," far ",far_max)

func skill(g,p,s,task):
	var wp=g.d.items[p.gear["0"].id].weapon if p.gear.has("0") else ""
	var off=g.d.items[p.gear["1"].id].weapon if p.gear.has("1") else ""
	actor.dress(s.id,"hero",[skills%2,skills%4,0,1,0],"258572",wp,1,ThemeDB.fallback_font,skills%3,p.job,[1,1,1,1],off)
	actor.animate(.32,false,{},false)
	var rig=actor.rig
	var side="L" if not wp else "R"
	var hand=rig.find_bone("hand"+side)
	var grip=rig.find_bone("grip"+side)
	var origin=rig.get_bone_global_pose(hand).origin
	check.call(task.at==p.anim_hit and p.anim_target==task.target and p.anim_hits==s.hits,"schedule "+s.id)
	check.call(Sparks.shape(s.effect).surface_get_array_index_len(0)>0,"fx "+s.id)
	for i in s.hits:
		var fx={"name":p.anim,"time":p.anim_hit-p.anim_start+i*.1,"impact":p.anim_hit-p.anim_start,"hits":p.anim_hits}
		actor.animate(.05,false,fx,false)
		var beat=Actor.Motion.beat(fx)
		check.call(beat[1]>.999 and beat[2]==i and p.anim_end>=p.anim_start+fx.time,"contact "+s.id)
		var pos=rig.get_bone_global_pose(hand).origin
		check.call(origin.distance_to(pos)>.038 and pos.is_finite(),"moving hand "+s.id)
		check.call(grip>=0 and pos.is_equal_approx(rig.get_bone_global_pose(grip).origin),"grip "+s.id)
		strikes+=1
	skills+=1

func finish():
	print("ANIME skills ",skills," contacts ",strikes)
	actor.free()
	Actor.cache.clear()
