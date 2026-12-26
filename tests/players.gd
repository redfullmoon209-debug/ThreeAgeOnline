extends SceneTree
# Three actual game scenes. Each has its own socket, account and UI state.
var clients=[]
var deadline=0
func _initialize():
	ProjectSettings.set_setting("cross/player_only",true)
	ProjectSettings.set_setting("cross/realm_url","ws://127.0.0.1:"+OS.get_environment("PORT")+"/realm")
	start.call_deferred()

func until(check,label):
	deadline=Time.get_ticks_msec()+9000
	while not check.call():
		if Time.get_ticks_msec()>deadline:
			printerr("FAILED ",label)
			quit(1)
			return false
		await process_frame
	return true

func start():
	for i in 3:
		var scene=load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		clients.append(scene)
	if not await until(func():return clients.all(func(c):return c.page=="auth"),"online entry"):return
	for i in 3:
		var scene=clients[i]
		if scene.has_method("test_gm") or scene.g.has_method("admin") or scene.has_method("draw_gm"):
			printerr("FAILED privilege isolation")
			quit(1)
			return
		scene.form_login.text="player"+str(i)
		scene.secret.text=OS.get_environment("TEST_PASS")
		scene.connect_online(true)
	if not await until(func():return clients.all(func(c):return c.page=="world"),"register"):return
	for i in 3:
		clients[i].show_page("select")
		clients[i].show_page("create")
		clients[i].create_hero({"text":"นักล่า"+str(i)})
	if not await until(func():return clients.all(func(c):return c.page=="play" and c.g.active.size()==3),"same instance"):return
	var one=clients[0]
	var two=clients[1]
	var third=clients[2]
	var uid=one.p.id
	var gold=one.p.gold
	if two.g.chars[uid].has("account") or two.g.chars[uid].has("bank"):
		printerr("FAILED private data")
		quit(1)
		return
	one.send({"op":"gm","a":"gold","b":99999})
	one.axis=Vector2.RIGHT
	if not await until(func():return third.g.chars[uid].pos.x>0.3,"position"):return
	one.axis=Vector2.ZERO
	one.action("invite",two.p.id,0,"party")
	if not await until(func():return two.p.invites.has("party"),"invitation"):return
	two.action("accept","party")
	if not await until(func():return one.p.party!="" and two.p.party==one.p.party,"party"):return
	one.action("chat","ทดสอบปาร์ตี้",2)
	if not await until(func():return not two.g.chat.is_empty(),"party channel"):return
	if one.p.gold!=gold or not third.g.chat.is_empty() or one.p.get("staff",false):
		printerr("FAILED separation")
		quit(1)
		return
	third.logout()
	if not await until(func():return one.g.active.size()==2,"disconnect"):return
	third.form_login.text="player2"
	third.secret.text=OS.get_environment("TEST_PASS")
	third.connect_online(false)
	if not await until(func():return third.page=="world","login"):return
	third.enter(third.g.chars.keys()[0])
	if not await until(func():return one.g.active.size()==3 and third.page=="play","rejoin"):return
	print("PASS 3 scenes: lobby, movement, GM denial, party privacy, logout, rejoin")
	for scene in clients: scene.logout()
	quit()
