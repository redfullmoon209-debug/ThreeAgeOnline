extends SceneTree
func _initialize(): inspect.call_deferred()
func inspect():
	var scene=load("res://scenes/main.tscn").instantiate()
	scene.g=preload("res://scripts/gm/console.gd").new()
	root.add_child(scene)
	for i in 4: await process_frame
	scene.form_login.text="tour"+str(randi())
	scene.local_login()
	scene.show_page("select")
	scene.show_page("create")
	var txt=scene.current_scroll.get_child(0).get_child(0)
	txt.text="จันทร์"+str(randi())
	scene.create_hero(txt)
	await process_frame
	var g=scene.g
	var p=scene.p
	p.level=100
	p.ticket={"4":g.now+600,"5":g.now+600}
	var count=0
	for i in [1,2,3,4,5,6,7,0]:
		if p.map<6: p.pos=scene.npc_pos(10)
		else: p.pos=g.land.exit_at(p.map)
		if g.command(p,"warp","",i)!=g.OK: printerr("FAILED warp",i);quit(1);return
		await process_frame
		if scene.terrain.region!=i or p.map!=i: printerr("FAILED map",i);quit(1);return
		for role in g.npc_roles(i):
			var id=g.npc_key(i,role)
			var v=scene.npc_pos(role)
			p.pos=v+Vector2.DOWN*2
			await process_frame
			var a=scene.actors[id]
			if Vector2(a.position.x,a.position.z).distance_to(v)>.01 or a.rig.find_bone("head")<0: printerr("FAILED ",id);quit(1);return
			count+=1
	# Exercise real routes, including destinations beyond the visible actor radius.
	p.pos=g.land.arrival(0)
	await process_frame
	for role in [7,8,9,0,11,14,10]:
		scene.visit(role)
		for step in 1350:
			if not scene.goal:break
			scene._process(.05)
		if scene.goal or not g.nearby(p,role) or not scene.panel_kind:
			printerr("FAILED nav ",role," ",scene.panel_kind," ",p.pos);quit(1);return
		scene.close_panel()
	scene.travel(14)
	if not g.safe(p) or not g.nearby(p,14):printerr("FAILED gate return");quit(1);return
	scene.visit(14)
	scene.travel(5)
	scene._process(.05)
	if scene.panel_kind!="ร้านค้า" or scene.shop_category!=5:printerr("FAILED pharmacy");quit(1);return
	scene.close_panel()
	for value in [0,499,500,1499,1500]:
		p.growth=value
		await process_frame
		var h=scene.actors[p.id].rig.get_bone_rest(0).origin.y
		if absf(h-[.705,.915,1.065][g.age(p)])>.001: printerr("FAILED growth");quit(1);return
	var actor=scene.actors[p.id]
	for slot in ["0","2","3","4","5"]:
		var equipped=actor.model.mesh
		var item=p.gear[slot]
		if g.command(p,"off",slot)!=g.OK: printerr("FAILED off ",slot);quit(1);return
		await process_frame
		if actor.model.mesh==equipped: printerr("FAILED mesh swap ",slot);quit(1);return
		if g.command(p,"use",item.uid)!=g.OK: printerr("FAILED equip ",slot);quit(1);return
		await process_frame
		if actor.model.mesh!=equipped: printerr("FAILED restore ",slot);quit(1);return
	p.pos=scene.npc_pos(0)
	g.command(p,"job","",1)
	if p.job!=0:printerr("FAILED trial bypass");quit(1);return
	g.gm[p.id]=true
	g.command(p,"gm","skip_trial")
	g.gm.erase(p.id)
	var result=g.command(p,"job","",1)
	if p.job!=1: printerr("FAILED job ",result);quit(1);return
	await process_frame
	if actor.weapon!="ดาบ" or actor.rig.find_bone("gripR")<0: printerr("FAILED rendered sword");quit(1);return
	for key in ["mount0","mount1","mount2"]:
		p.mount=key
		await process_frame
		if not scene.actors.has(p.id+"mount"): printerr("FAILED rider");quit(1);return
	p.mount=""
	p.pet="pet0"
	await process_frame
	print("PASS warps 8 npc positions ",count," age boundaries 5 gear swaps 5 job sword mounts 3")
	quit(0 if count==38 else 1)
