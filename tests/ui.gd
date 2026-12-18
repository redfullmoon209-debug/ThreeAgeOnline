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
