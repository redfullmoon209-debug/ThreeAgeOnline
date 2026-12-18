extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var scene=load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:await process_frame
	scene.form_login.text="ทดสอบ"+str(randi())
	scene.local_login()
	scene.show_page("select")
	scene.show_page("create")
	var txt=scene.current_scroll.get_child(0).get_child(0)
	txt.text="ศิษย์"+str(randi())
	scene.create_hero(txt)
	for i in 3: await process_frame
	print("play ",scene.p.name)
	for key in ["เมนู","กระเป๋า","สกิล","ค่าพลัง","แผนที่","บริการ","เควสต์","กิล","ปาร์ตี้","แชท","ตั้งค่า","ร้านส่วนตัว"]:
		scene.open_panel(key)
		await process_frame
		print("panel ",key,scene.holder.size)
	scene.close_panel()
	if not await check_loadout(scene):
		printerr("FAILED loadout")
		quit(1)
		return
	for i in scene.g.npc_roles(0):
		scene.p.pos=scene.npc_pos(i)
		scene.visit(i)
		await process_frame
		if i==7:
			scene.choose("w0_0_1_n")
			scene.action("buy","w0_0_1_n",1)
		if i==8: scene.choose(scene.p.bag.back().uid)
		scene.close_panel()
	scene.p.pos=scene.g.land.arrival(0)
	scene.fight()
	for i in 1050:
		scene._process(.05)
		if i%12==0: await process_frame
	print("fight ",scene.p.pos," ",scene.p.xp," ",scene.p.hp," ",scene.p.note," ",scene.p.log," ",scene.goal," ",scene.p.target)
	if scene.p.xp<=0 or scene.p.hp<=0: quit(1);return
	var uid=scene.p.id
	scene.persist()
	scene.logout()
	scene.load_local()
	scene.enter(uid)
	print("restored ",scene.p.xp)
	if scene.p.xp<=0:quit(1);return
	# Reproduce the return from a southern hunt on Chrome at 3-4 fps.
	scene.p.pos=Vector2(43.6610565,222.94513)
	scene.visit(14)
	for i in 230:
		scene._process(.32)
		if scene.panel_kind:break
	print("return from hunt ",scene.p.pos," ",scene.panel_kind)
	if scene.panel_kind!="วาร์ปในเมือง" or not scene.g.nearby(scene.p,14):
		quit(1);return
	scene.close_panel()
	if DisplayServer.get_name()!="headless":
		for i in 6:await process_frame
		root.get_texture().get_image().save_png("/tmp/fight.png")
		scene.p.pos=scene.g.land.arrival(0)
		scene.focus=scene.p.pos
		for i in 8:await process_frame
		root.get_texture().get_image().save_png("/tmp/town.png")
	quit()

func check_loadout(scene):
	var p=scene.p
	var g=scene.g
	var original=p.duplicate(true)
	scene.open_panel("กระเป๋า")
	await process_frame
	var book=scene.holder
	if book.stage.model.rig.get_bone_count()<16:return false
	var potion=p.bag[0]
	book.choose_item(potion.uid,"")
	scene.action("lock",potion.uid)
	book.sort_bag()
	if p.bag[0]!=potion or not potion.lock:return false
	scene.action("lock",potion.uid)
	scene.action("split",potion.uid,2)
	if potion.n!=6:return false
	var other=p.bag.back()
	book.choose_item(other.uid,"")
	book.toggle_move()
	book.choose_item(potion.uid,"")
	if potion.n!=8 or p.bag.size()!=4:return false
	var weapon=p.gear["0"]
	book.choose_item(weapon.uid,"0")
	scene.action("off","0")
	if p.gear.has("0"):return false
	scene.action("use",weapon.uid)
	if p.gear["0"].uid!=weapon.uid:return false
	book.equipment_tab(true)
	book.equipment_tab(false)
	g.give(p,weapon.id,45)
	book.page_to(1)
	if book.page!=1:return false
	book.choose_item(p.bag.back().uid,"")
	book.show_details(p.bag.back())
	p.pos=scene.npc_pos(9)
	scene.open_panel("คลัง")
	scene.holder.switch_bank()
	scene.action("deposit",potion.uid)
	if not g.by_uid(p.bank,potion.uid):return false
	scene.holder.switch_bank()
	scene.action("withdraw",potion.uid)
	if not g.by_uid(p.bag,potion.uid):return false
	scene.open_panel("สกิล")
	book=scene.holder
	book.select_skill("s02")
	await process_frame
	if p.master or p.pending or book.stage.model==scene.actors[p.id]:return false
	if g.command(p,"learn","s02",1)!=g.BAD:return false
	book.select_skill("s01")
	scene.action("learn","s01",1)
	book.bind_to("hot",8)
	book.bind_to("combo",4)
	if p.learn.s01!=2 or p.hot[8]!="s01" or p.combo[4]!="s01":return false
	book.toggle_clear()
	book.bind_to("hot",8)
	book.bind_to("combo",4)
	if p.hot[8] or p.combo[4]:return false
	for job in g.d.classes:
		p.job=job.id
		p.level=100
		book.filter_skills(0)
		await process_frame
		for s in g.d.skills.values():
			if s.job==p.job:
				book.select_skill(s.id)
				if book.skill_id!=s.id:return false
	scene.close_panel()
	p.assign(original)
	scene.persist()
	print("PASS gear, bag, merge, lock, pages, bank, skill previews, learning, shortcuts and combo")
	return true
