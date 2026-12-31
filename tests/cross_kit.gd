extends SceneTree
const Actor=preload("res://scripts/character/actor.gd")
const Kit=Actor.CrossKit
var failures=0
var checks=0

func expect(ok,what):
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize():
	run.call_deferred()

func run():
	var field=load("res://scripts/ui/field.gd").new()
	root.add_child(field)
	field.setup_scene()
	var a=field.preview
	var hero={"id":"cross_test","form":2,"growth":0,"job":0,"look":[0,0,0,0,0,0],"gear":{}}
	for i in 4:hero.gear[str(i+2)]={"id":"a0_1_n"+str(i)}
	var packs=0
	for sex in [0,1]:
		hero.look[0]=sex
		var shape=["male","female"][sex]
		var path="res://assets/heroes/cross_"+shape+".bin"
		hero.gear.erase("0")
		for age in 3:
			hero.form=age
			field.dress_hero(a,hero,1.,true)
			expect(a.wear==null and a.source_model.ends_with("_far"),"LOD fallback")
			field.dress_hero(a,hero,1.,false)
			if age<2 or not FileAccess.file_exists(path):
				expect(a.wear==null and not a.source_model.begins_with("cross-form"),"original body")
		if not FileAccess.file_exists(path):continue
		packs+=1
		var raw=FileAccess.get_file_as_bytes(path)
		expect(Kit.decode(raw.slice(0,138),shape).is_empty(),"truncation")
		expect(Kit.decode(raw,["female","male"][sex]).is_empty(),"body mismatch")
		raw[raw.size()-1]^=1
		expect(Kit.decode(raw,shape).is_empty(),"corrupt asset")
		var kit=Kit.for_actor("hero",2,false,sex)
		expect(not kit.is_empty(),"valid kit")
		if kit.is_empty():continue
		expect(kit.id.ends_with(FileAccess.get_sha256(path)),"full kit identity")
		print("Active kit ",shape," ",kit.first," ",kit.id)
		expect(a.model.mesh==kit.mesh and a.rig.get_bone_count()==(39 if kit.fingers else 18),"one body")
		var original=a.rig.get_child_count()
		expect(Kit.for_actor("hero",2,false,sex,"../other").mesh==kit.mesh,"reject path")
		if "--variant" in OS.get_cmdline_user_args():
			hero.gear["11"]={"id":"f_test"}
			field.dress_hero(a,hero,1.,false)
			expect(a.model.mesh!=kit.mesh and a.source_model!=kit.id,"fashion priority")
			hero.gear.erase("11")
			field.dress_hero(a,hero,1.,false)
			expect(a.model.mesh==kit.mesh,"fallback after fashion")
		if kit.fitted and FileAccess.file_exists(path.replace(".bin","_a6_60_n1.bin")):
			var iron=Kit.for_actor("hero",2,false,sex,"a6_60_n1")
			expect(iron.id!=kit.id,"distinct IronMane set")
			hero.gear["3"]={"id":"a6_60_n1"}
			field.dress_hero(a,hero,1.,false)
			expect(a.model.mesh==kit.mesh and a.wear.parts.Chest.mesh==iron.shapes.Chest.mesh and a.wear.parts.has("Shoulder_R"),"IronMane chest")
			expect(a.wear.parts.Glove_R.mesh==kit.shapes.Glove_R.mesh,"independent gloves")
			hero.gear["4"]={"id":"a6_60_n2"}
			hero.gear["5"]={"id":"a6_60_n3"}
			hero.gear["3"]={"id":"a0_1_n1"}
			field.dress_hero(a,hero,1.,false)
			expect(a.wear.parts.Glove_R.mesh==iron.shapes.Glove_R.mesh and a.wear.parts.Boots.mesh==iron.shapes.Boots.mesh and not a.wear.parts.has("Shoulder_R"),"arm and leg swap")
			hero.gear["4"]={"id":"a0_1_n2"}
			hero.gear["5"]={"id":"a0_1_n3"}
			field.dress_hero(a,hero,1.,false)
		var seen={}
		for cut in 4:
			hero.look[1]=cut
			field.dress_hero(a,hero,1.,false)
			if cut==3:expect(not a.wear.hair,"bald option")
			else:
				seen[a.wear.hair.name]=true
				expect(a.wear.hair.get_node(a.wear.hair.skeleton)==a.rig,"hair skin")
		expect(seen.has(kit.first),"selected hair appears in the existing style control")
		expect(seen.size()==(3 if Kit.is_custom_hair(kit.first) else 2),"available styles")
		hero.look[1]=0
		for row in [["ดาบใหญ่","R","smash"],["ดาบคู่","RL","twin"],["ธนู","L","arrow"],["ไม้เท้า","R","heal"],["ดาบ","RL","swing"],["สนับมือ","RL","punch"]]:
			var id=field.d.items.values().filter(func(v):return v.get("weapon","")==row[0])[0].id
			hero.gear["0"]={"id":id}
			if row[0]=="ดาบ":hero.gear["1"]={"id":"w6_1_60_n"}
			else:hero.gear.erase("1")
			var before=hero.duplicate(true)
			field.dress_hero(a,hero,1.,false)
			expect(hero==before,"equipment unchanged")
			expect(a.wear.grips.size()==row[1].length(),"weapon count")
			var start=a.rig.get_bone_global_pose(a.rig.find_bone("handR"))
			for i in 45:
				var fx={"name":row[2],"impact":.2,"time":(i-12)/60.,"hits":1} if i>=12 and i<36 else {}
				a.animate(1./60.,i<16,fx,i==37,i==41,i==39,i<7,.22,i==44)
				expect(a.projectile_origin().is_finite(),"projectile")
				for j in a.rig.get_bone_count():
					expect(a.rig.get_bone_global_pose(j).is_finite(),"pose")
				if i==24:
					await process_frame
					for side in row[1]:
						var item=a.wear.grips[side]
						var hand=a.rig.get_bone_global_pose(a.rig.find_bone("hand"+side))
						expect(item.global_position.distance_to(a.rig.to_global(hand*item.position))<.0005,"socket drift")
					if row[0]=="ธนู":expect(a.projectile_origin().distance_to(a.wear.grips.L.global_position)<.0005,"left bow")
					if row[0]=="ดาบใหญ่":
						var left=a.rig.get_bone_global_pose(a.rig.find_bone("handL"))
						var contact=left*(Vector3(.99,-.435,0)*a.wear.reach)
						var handle=a.rig.get_bone_global_pose(a.rig.find_bone("handR"))*a.wear.grips.R.transform
						expect(contact.distance_to(handle*Vector3(0,-.055*a.wear.height,0))<.025,"second hand")
			expect(not start.is_equal_approx(a.rig.get_bone_global_pose(a.rig.find_bone("handR"))),"animated")
		hero.gear.erase("0")
		field.dress_hero(a,hero,1.,false)
		expect(a.wear.grips.is_empty() and a.model.mesh==kit.mesh and a.rig.get_child_count()==original,"clear and reuse")
		hero.gear.erase("3")
		field.dress_hero(a,hero,1.,false)
		if kit.fitted:expect(a.wear.parts.Chest.mesh==kit.shapes.Chest.mesh and a.wear.parts.has("Bottom"),"no gaps")
		else:expect(not a.wear.parts.has("Chest") and not a.wear.parts.has("Bottom"),"suit hidden")
		hero.gear["3"]={"id":"a0_1_n1"}
		a.dress("beast","beast",["hare",0],"ffffff","",1.,null)
		expect(a.wear==null and a.rig.get_child_count()==1,"pool reset")
	if "--require-kits" in OS.get_cmdline_user_args():expect(packs==2,"install both kits")
	field.free()
	Kit.packs.clear()
	Kit.variants.clear()
	print("CrossKit checks=",checks," packs=",packs," failures=",failures)
	quit(int(failures>0))
