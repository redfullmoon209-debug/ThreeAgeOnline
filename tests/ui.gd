extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var scene=load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:await process_frame
	scene.form_login.text="ทดสอบ"+str(randi())
	var profile=scene.form_login.text
	scene.show_age(2)
	scene.switch_base()
	scene.render_field(.02)
	if scene.form_login.text!=profile or scene.preview.source_model!="Adult_M":
		printerr("FAILED login preview")
		quit(1);return
	scene.login_settings()
	var default_mode=scene.graphics.mode
	var default_cap=scene.graphics.cap
	for i in [3,2,1]:
		scene.choose_graphics(i,60)
		if scene.graphics.tier!=i-1 or not is_equal_approx(root.scaling_3d_scale,scene.graphics.SCALES[i-1]):
			printerr("FAILED resolution ",i)
			quit(1);return
	scene.choose_graphics(default_mode,default_cap)
	scene.leave_settings()
	if scene.form_login.text!=profile or scene.preview_age!=2 or not scene.preview_base:
		printerr("FAILED restoring login draft")
		quit(1);return
	print("PASS high, medium, low, login profile and age preview")
	scene.local_login()
	scene.show_page("select")
	scene.show_page("create")
	if scene.preview_age!=0 or scene.preview_base:
		printerr("FAILED reset preview")
		quit(1);return
	for sex in [1,0]:
		scene.choose_look(0,sex)
		for age in 3:
			scene.show_age(age)
			scene.render_field(.02)
			var model=["Child","Preteen","Adult"][age]+["_M","_F"][sex]
			var before=scene.preview.model.mesh.surface_get_array_len(0)
			var packed=scene.preview.source_model.begins_with("cross-form-v2/")
			if packed and (age!=2 or scene.preview.wear==null or before<100):
				printerr("FAILED packed preview ",model)
				quit(1);return
			scene.switch_base()
			scene.render_field(.02)
			var count=scene.preview.model.mesh.surface_get_array_len(0)
			if scene.preview.source_model!=model or count<=9000 or (not packed and count>=before):
				printerr("FAILED source preview ",model)
				quit(1);return
			scene.switch_base()
	scene.switch_base()
	var txt=scene.current_scroll.get_child(0).get_child(0)
	txt.text="ศิษย์"+str(randi())
	scene.create_hero(txt)
	for i in 3: await process_frame
	if scene.g.age(scene.p)!=0 or scene.actors[scene.p.id].source_model!="Child_M" or scene.preview_base or scene.p.gear.size()!=5 or scene.equipment(scene.p)!=preload("res://scripts/character/hero.gd").STARTER_LOOK:
		printerr("FAILED preview isolation or starter visuals")
		quit(1);return
	print("PASS six source meshes, login, new character and starter gear")
	if not check_compare(scene):
		printerr("FAILED comparison and equip preview")
		quit(1);return
	if not check_item_icons(scene):
		printerr("FAILED inventory and ground loot icons")
		quit(1);return
	for key in ["เมนู","กระเป๋า","สกิล","ค่าพลัง","แผนที่","บริการ","เควสต์","กิล","ปาร์ตี้","แชท","ตั้งค่า","ร้านส่วนตัว"]:
		scene.open_panel(key)
		await process_frame
		print("panel ",key,scene.holder.size)
	var original_mode=scene.graphics.mode
	var original_cap=scene.graphics.cap
	scene.open_panel("ตั้งค่า")
	scene.choose_graphics(1,30)
	var fresh=preload("res://scripts/ui/graphics.gd").new()
	fresh.load_choices()
	var ok=fresh.mode==1 and fresh.cap==30 and Engine.max_fps==30 and scene.terrain.detail_radius==32.
	scene.choose_graphics(3,0)
	ok=ok and scene.graphics.tier==2 and Engine.max_fps==0
	scene.choose_graphics(original_mode,original_cap)
	if not ok:
		printerr("FAILED graphics choices")
		quit(1);return
	print("PASS FPS controls, persistent quality and restored defaults")
	scene.close_panel()
	if not await check_list_input(scene):
		printerr("FAILED vertical list input")
		quit(1)
		return
	if not await check_loadout(scene):
		printerr("FAILED loadout")
		quit(1)
		return
	if not await check_gm(scene):
		printerr("FAILED GM catalog")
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
	# Fast-forward the walk only. The league synchronizes against wall time,
	# so speeding through cooldowns can move the clock back before the next hit.
	for i in 1050:
		scene._process(.05)
		if scene.p.attack or scene.p.xp>0:break
		if i%12==0: await process_frame
	var deadline=Time.get_ticks_msec()+10000
	while scene.p.xp==0 and scene.p.hp>0 and Time.get_ticks_msec()<deadline:
		await process_frame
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
	var slot=book.bag_scroll.region.get_global_rect().position+Vector2(31,33)
	var before=p.bag.duplicate(true)
	mouse_at(slot,MOUSE_BUTTON_LEFT,true)
	slide_from(slot,-80)
	mouse_at(slot-Vector2(0,80),MOUSE_BUTTON_LEFT,false)
	await process_frame
	if book.page!=1 or book.selected or p.bag!=before:return false
	mouse_at(slot,MOUSE_BUTTON_WHEEL_UP,true)
	mouse_at(slot,MOUSE_BUTTON_WHEEL_UP,false)
	await process_frame
	if book.page!=0 or p.bag!=before:return false
	print("PASS bag swipe and wheel preserve inventory")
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

func check_gm(scene):
	var parent=scene.g
	var id=scene.p.id
	var original=scene.p.duplicate(true)
	scene.open_panel("GM")
	if scene.panel_kind or parent.command(scene.p,"gm","try",1,"a12_90_n1_q5")!=parent.BAD:return false
	if not scene.has_method("test_gm"):
		scene.open_panel("ผู้ดูแล")
		if scene.panel_kind or scene.p!=original or scene.g!=parent:return false
		print("PASS player shell blocks both admin panels and rejects GM state changes")
		return true
	scene.test_gm()
	await process_frame
	if scene.panel_kind!="GM" or scene.local_source!=parent:return false
	var book=scene.holder
	var p=scene.p
	if book.matches.size()!=scene.d.items.size() or book.categories.size()!=14:return false
	var last_page=ceili(book.matches.size()/float(book.ROWS))-1
	book.jump(last_page)
	if book.filters.page!=last_page:return false
	book.set_filter("kind",1)
	if book.matches.size()!=908:return false
	book.set_filter("job",14)
	book.set_filter("lv",book.levels.find("Lv. 90"))
	book.set_filter("rank",5)
	if book.matches.size()!=4:return false
	book.select_row("a12_90_n1_q5")
	book.grant("try_set")
	if p.gear["3"].id!="a12_90_n1_q5" or p.job!=0 or p.level!=1:return false
	var count=p.bag.size()
	book.grant("try_set")
	if p.bag.size()!=count:return false
	book.reset_all()
	book.set_filter("kind",2)
	if book.matches.size()!=380:return false
	book.set_filter("part",book.parts.find("ลูกแก้ว"))
	book.set_filter("search","w12_0_90_n_q5")
	if book.matches.size()!=1:return false
	book.grant("try")
	if p.gear["0"].id!="w12_0_90_n_q5":return false
	book.reset_all()
	book.set_filter("search","ไม่พบแน่นอนxx")
	if book.matches:return false
	book.set_filter("search","น้ำทิพย์โลหิต")
	book.amount.text="10"
	book.grant("item")
	p.hp=1
	book.grant("try")
	if scene.g.available(p,"hp")!=18 or p.hp<=1:return false
	scene.close_panel()
	scene.open_panel("GM")
	if scene.holder.filters.key!="hp":return false
	scene.persist()
	scene.exit_test()
	if scene.g!=parent or scene.p.id!=id or scene.g.gm or scene.p.bag!=original.bag or scene.p.gear!=original.gear or scene.p.god!=original.god:return false
	print("PASS GM catalog filters, equipment, actions and local save isolation")
	return true

# Feed Godot's primary-touch mouse stream to the same viewport as the UI.
func mouse_at(point,button,pressed):
	var click=InputEventMouseButton.new()
	click.position=point
	click.global_position=point
	click.device=InputEvent.DEVICE_ID_EMULATION if button==MOUSE_BUTTON_LEFT else 0
	click.button_index=button
	click.pressed=pressed
	if pressed and button==MOUSE_BUTTON_LEFT:click.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(click,true)

func slide_from(point,amount):
	var event=InputEventMouseMotion.new()
	event.device=InputEvent.DEVICE_ID_EMULATION
	event.relative=Vector2(0,amount)
	event.position=point+event.relative
	event.global_position=event.position
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)

func check_list_input(scene):
	scene.open_panel("แผนที่")
	for frame in 3:await process_frame
	var box=scene.current_scroll
	var camera=scene.zoom
	box.scroll_vertical=100000
	await process_frame
	var first=box.scroll_vertical
	var center=box.get_global_rect().get_center()
	var best=null
	for b in box.find_children("*","Button",true,false):
		var at=b.get_global_rect().get_center()
		if b.text.ends_with("ม.") and absf(at.y-center.y)<70:
			best=b
			break
	if not best or first<100:return false
	var point=best.get_global_rect().get_center()
	mouse_at(point,MOUSE_BUTTON_LEFT,true)
	slide_from(point,90)
	if box.scroll_vertical>=first:return false
	slide_from(point+Vector2(0,90),-90)
	mouse_at(point,MOUSE_BUTTON_LEFT,false)
	await process_frame
	if scene.panel_kind!="แผนที่" or scene.goal:return false
	mouse_at(point,MOUSE_BUTTON_WHEEL_UP,true)
	mouse_at(point,MOUSE_BUTTON_WHEEL_UP,false)
	if box.scroll_vertical>=first or scene.zoom!=camera:return false
	mouse_at(point,MOUSE_BUTTON_WHEEL_DOWN,true)
	mouse_at(point,MOUSE_BUTTON_WHEEL_DOWN,false)
	if box.scroll_vertical!=first:return false
	await process_frame
	mouse_at(point,MOUSE_BUTTON_LEFT,true)
	mouse_at(point,MOUSE_BUTTON_LEFT,false)
	await process_frame
	if scene.panel_kind or not scene.goal:return false
	scene.goal=""
	scene.route.clear()
	print("PASS drag from a hunt button, reverse without choosing, wheel both ways, tap to navigate")
	return true

func check_item_icons(scene):
	var icons=preload("res://loot/drop.gd")
	var cells={}
	var count=0
	for a in scene.d.items.values():
		var tex=icons.texture_for(a.id,a.icon_path)
		if a.kind in ["เกราะ","อาวุธ","แฟชั่น"]:
			if tex!=load(a.icon_path):return false
			continue
		if not tex is AtlasTexture or tex.region.size!=Vector2(57,57):return false
		if not Rect2(Vector2.ZERO,tex.atlas.get_size()).encloses(tex.region):return false
		cells[str(tex.atlas.resource_path)+str(tex.region)]=true
		count+=1
	if count!=228 or cells.size()!=66:return false
	var p=scene.p
	var g=scene.g
	var saved=g.loot
	g.loot={}
	for id in ["hp","t4_7","t5_30","auto_loot","stone1_0"]:
		g.loot[id]={"id":id,"item":id,"n":2,"pos":p.pos,"map":p.map,"owners":[p.id],"end":g.now+30}
	g.loot["t5_30"].map=7
	g.loot["auto_loot"].owners=["other"]
	g.loot["stone1_0"].pos=p.pos+Vector2(18,0)
	scene.update_loot_icons()
	if scene.loot_icons.size()!=2:return false
	var ticket=scene.loot_icons["t4_7"]
	if ticket.icon.texture!=icons.texture_for("t4_7") or ticket.label.text!=scene.d.items["t4_7"].name+" ×2":return false
	if ticket.icon.billboard!=BaseMaterial3D.BILLBOARD_ENABLED or ticket.label.billboard!=ticket.icon.billboard:return false
	if ticket.stack_index==scene.loot_icons["hp"].stack_index:return false
	g.loot.erase("hp")
	scene.update_loot_icons()
	if ticket.stack_index!=0 or scene.loot_icons.size()!=1:return false
	g.loot=saved
	scene.update_loot_icons()
	if scene.loot_icons.has("t4_7"):return false
	print("PASS 228 items, 66 atlas cells, camera-facing loot, stacks, owner, map, range and cleanup")
	return true

func check_compare(scene):
	var g=scene.g
	var p=scene.p
	var original=p.duplicate(true)
	var it=g.stack("a0_1_n1_q5")
	it.plus=5
	it.mode=1
	it.cards=["card1"]
	it.holes=1
	p.bag.append(it)
	var before=p.duplicate(true)
	scene.open_panel("กระเป๋า")
	var book=scene.holder
	book.choose_item(it.uid,"")
	var view=book.body.get_node("EquipmentCompare")
	if p!=before or view.current.uid!=p.gear["3"].uid or view.candidate.uid!=it.uid:return false
	if view.rows[4][2]<=view.rows[4][1] or not view.find_child("Increase",true,false):return false
	var expected=g.stats(g.preview_gear(p,it,3))
	view.set_view(true)
	if view.rows.back()[2]!=g.scaled(it).hp:return false
	view.confirm()
	if g.stats(p)!=expected or p.gear["3"]!=it:return false
	book.choose_item(before.gear["3"].uid,"")
	view=book.body.get_node("EquipmentCompare")
	if not view.find_child("Decrease",true,false):return false
	var ring=g.stack("j1_1")
	p.gear["7"]=g.stack("j1_1")
	p.bag.append(ring)
	book.choose_item(ring.uid,"")
	view=book.body.get_node("EquipmentCompare")
	if view.slot!=8 or view.current:return false
	view.draw_sheet(7)
	if view.current!=p.gear["7"]:return false
	view.confirm()
	if p.gear.has("8") or p.gear["7"].uid!=ring.uid:return false
	var bow=g.stack("w2_0_15_n")
	p.bag.append(bow)
	p.gear["1"]=g.stack("w6_1_60_n")
	book.choose_item(bow.uid,"")
	view=book.body.get_node("EquipmentCompare")
	if not view.problem or g.preview_gear(p,bow,0).gear.has("1"):return false
	if not p.gear.has("1"):return false
	scene.close_panel()
	p.merge(original,true)
	print("PASS comparison, stat deltas, upgrade, downgrade, ring targets, two hands and restrictions")
	return true
