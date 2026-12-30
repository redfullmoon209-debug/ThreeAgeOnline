extends SceneTree
func _initialize():start.call_deferred()
func check(ok,what):
	if not ok:
		printerr("FAILED ",what)
		quit(1)
	return ok
func start():
	var s=load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	for i in 4:await process_frame
	s.form_login.text="tap"
	s.local_login()
	s.create_hero({"text":"คลื่น"})
	await process_frame
	var p=s.p
	var dest=p.pos+Vector2(3,-1)
	var pixel=s.cam.unproject_position(s.terrain.point(dest))
	if not check(s.ground_at(pixel).distance_to(dest)<.01,"projection"):return
	s.pointer(0,pixel,true)
	s.pointer(1,pixel+Vector2(100,0),true)
	s.pointer(1,pixel,false)
	s.pointer(0,pixel,false)
	if not check(not s.goal,"pinch triggered navigation"):return
	s.pointer(0,pixel,true)
	s.pointer(0,pixel,false)
	if not check(s.goal=="#ground","touch"):return
	s.open_panel("กระเป๋า")
	for i in 26:s._process(.05)
	if not check(p.pos.distance_to(dest)<.24 and not s.goal,"arrival with bag"):return
	s.close_panel()
	s.walk_to(p.pos+Vector2(0,3))
	s.axis=Vector2.RIGHT
	s._process(.05)
	if not check(not s.goal,"joystick cancel"):return
	s.axis=Vector2.ZERO
	var t=s.g.mobs.values().filter(func(u):return u.map==0 and u.rank==0 and u.hp>0 and u.pos.y>160 and absf(u.pos.x)<45)[0]
	p.pos=t.pos+Vector2(0,7)
	for i in 5:s._process(.05)
	var actor=s.actors[t.id]
	var projected=s.cam.unproject_position(actor.position+Vector3.UP*actor.size_factor*.89)
	s.pick(projected)
	if not check(p.target==t.id and s.goal==t.id,"select and approach"):return
	for i in 50:
		s._process(.05)
		if p.attack:break
	if not check(p.attack and p.pos.distance_to(t.pos)<=s.g.stats(p).reach,"attack in reach"):return
	s.walk_to(p.pos)
	if not check(not p.attack and not p.target,"manual cancel"):return
	print("PASS touch ground, pinch suppression, bag, joystick, tap monster, range and cancel")
	quit()
