extends SceneTree
# Run at both 1280x720 and 390x844 using -- portrait for tall panels and an isolated XDG_DATA_HOME.
var failures=0
var scene
func check(ok,label):
	if not ok:
		printerr("FAILED ",label)
		failures+=1

func fits():
	var rect=scene.holder.surface.get_global_rect()
	var area=scene.ui.get_global_rect()
	check(area.grow(1).encloses(rect),scene.panel_kind+" "+str(rect))
	for n in scene.holder.surface.find_children("*","Button",true,false):
		if n.is_visible_in_tree() and not n.get_parent() is Container:
			check(area.grow(1).encloses(n.get_global_rect()),scene.panel_kind+" "+n.text+" "+str(n.get_global_rect()))

func _initialize():go.call_deferred()
func go():
	scene=load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:await process_frame
	scene.form_login.text="qa"+str(randi())
	scene.local_login()
	scene.show_page("select")
	scene.show_page("create")
	var txt=scene.current_scroll.get_child(0).get_child(0)
	txt.text="เด็ก"+str(randi())
	scene.create_hero(txt)
	for i in 4:await process_frame
	var p=scene.p
	var g=scene.g
	# The headless display reports a square viewport, so drive the same
	# virtual canvas extents that canvas_items + expand uses on the Web.
	scene.ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	scene.ui.size=Vector2(1152,2493) if "portrait" in OS.get_cmdline_user_args() else Vector2(1152,648)
	print("Viewport ",scene.ui.size)
	p.buff={"haste":g.now+6,"exp2":g.now+10}
	scene.update_buffs()
	check(scene.buff_icons[0].visible and scene.buff_icons[1].icon!=null,"timed icons")
	p.buff.clear()
	scene.update_buffs()
	check(not scene.buff_icons[0].visible,"effect expiry")
	var actor=scene.actors[p.id]
	for grade in 5:
		actor.set_aura(grade,g.d.services.hunt.colors)
		check(actor.aura.visible and actor.aura.material_override.get_shader_parameter("shade")==Color(g.d.services.hunt.colors[grade]),"aura")
	actor.set_aura(-1,g.d.services.hunt.colors)
	check(not actor.aura.visible,"recycle")
	scene.guide(g.npc_key(0,7))
	var start=p.pos
	for panel in ["กระเป๋า","ค่าพลัง","สกิล","เควสต์","ตั้งค่า","สังคม"]:
		scene.open_panel(panel)
		for i in 4:scene._process(.05)
		check(scene.goal!="","lost route in "+panel)
		scene.close_panel()
	check(p.pos.distance_to(start)>1,"walking")
	for i in 250:
		scene._process(.05)
		if not scene.goal:break
	check(scene.panel_kind=="ร้านค้า","merchant arrival")
	if scene.panel_kind!="ร้านค้า":quit(1);return
	var coins=p.gold
	scene.holder.pick_stock("a0_1_n1")
	scene.holder.purchase(scene.holder.display_item("a0_1_n1"))
	var item=g.find_item(p.bag,"a0_1_n1")
	check(item and coins-p.gold==78,"shirt")
	if not item:quit(1);return
	scene.holder.select_bag(item)
	scene.holder.ask(true)
	fits()
	scene.close_panel()
	p.pos=scene.npc_pos(5)
	scene.visit(5)
	for i in 4:
		scene.holder.change_tab(i)
		fits()
	scene.holder.pick_stock("hunt")
	fits()
	scene.close_panel()
	p.pos=scene.npc_pos(8)
	scene.visit(8)
	g.give(p,"stone1_3",125)
	for tab in 3:
		scene.holder.change_tab(tab)
		for i in [1,3,4][tab]:
			scene.holder.change_sub(i)
			scene.holder.select_bag(item if tab else g.find_item(p.bag,"stone1_3"))
			fits()
	scene.close_panel()
	p.level=12
	scene.open_panel("ค่าพลัง")
	for i in 4:
		scene.holder.change_tab(i)
		fits()
	var old=g.stats(p).mp
	scene.holder.add_point(4,1)
	check(g.stats(p).mp==old,"draft")
	scene.holder.apply_stats()
	check(g.stats(p).mp>old,"apply WIS")
	scene.open_panel("เปลี่ยนวัย")
	for i in 3:
		scene.holder.choose_form(i)
		scene.holder.edit_style(1,1)
		fits()
	scene.open_panel("กระเป๋า")
	var cnt=scene.holder.surface.get_child_count()
	for i in 4:scene.holder.rebuild()
	check(cnt==scene.holder.surface.get_child_count(),"reflow")
	fits()
	scene.close_panel()
	var uid=g.create("other","เพื่อน",[1,0,1,0,0,0])
	var u=g.chars[uid]
	g.active[uid]=true
	p.pos=g.land.arrival(0)
	u.pos=p.pos
	p.target=uid
	scene.open_user()
	check(scene.panel_kind=="คำสั่งผู้เล่น","interaction")
	scene.close_panel()
	g.command(p,"invite",uid,0,"trade")
	g.command(u,"accept","trade")
	check(p.id in g.trades,"invite")
	if p.id in g.trades:
		scene.open_panel("แลกเปลี่ยน")
		fits()
		scene.holder.close_service()
		check(not p.id in g.trades,"trade close")
	print("SERVICE UI failures ",failures)
	quit(1 if failures else 0)
