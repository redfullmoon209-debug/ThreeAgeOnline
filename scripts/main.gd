extends "res://scripts/ui/panels.gd"
var last_axis=Vector2.ZERO
var refresh_time=0.0
var screenshot_timer=0.0

func _ready():
	setup_scene()
	init_shell()
	get_viewport().size_changed.connect(resize)
	if OS.has_feature("web"):
		qa=JavaScriptBridge.eval("location.search.includes(\"qa=1\")")
		JavaScriptBridge.eval("document.title='สามวัยพิชิตอสูร • Cross Studio'")

func resize():
	if page=="play":
		var was=panel_kind
		clear_ui()
		build_hud()
		if was and was!="ยืนยันทิ้ง":open_panel(was)

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_CLOSE_REQUEST]:
		if p:
			p.move=Vector2.ZERO
			axis=Vector2.ZERO
			persist()

func _process(dt):
	if online: net_poll()
	if not page:return
	if (p or page=="graphics") and graphics.sample(dt):graphics.apply(get_viewport(),terrain)
	if sunlight:sunlight.shadow_enabled=graphics.tier>0 and not OS.has_feature("web")
	if (page=="graphics" or panel_kind=="ตั้งค่า") and is_instance_valid(fps_label):
		display_refresh-=dt
		if display_refresh<=0.:
			fps_label.text=graphics_status()
			display_refresh=.33
	if is_instance_valid(notice) and toast_until<Time.get_ticks_msec(): notice.hide()
	if next_tip and Time.get_ticks_msec()-press_time>420: show_tip(next_tip)
	if p:
		var move=Vector2.ZERO
		if p.hp>0 and not p.id in g.trades:
			move=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
			if panel_kind:move=Vector2.ZERO
			elif axis:move=axis
			if move:
				goal=""
				route.clear()
				move=move.limit_length().rotated(-yaw)
			elif goal: move=navigate(maxf(.2,dt+.1) if online else minf(dt,.25)+step_timer)
			if lock_target and p.target in actors and drag==-2:
				var dir=actors[p.target].position-actors[p.id].position
				yaw=lerp_angle(yaw,atan2(-dir.x,-dir.z),minf(dt*7,1))
		if online:
			last_send+=dt
			if last_send>.09 or (move==Vector2.ZERO and last_axis!=move):
				send({"op":"move","x":move.x,"z":move.y})
				last_send=0
				last_axis=move
		else:
			p.move=move
			if g.league and absf(Time.get_unix_time_from_system()-g.now)>2:g.now=Time.get_unix_time_from_system()-minf(dt,.25)
			step_timer+=minf(dt,.25)
			while step_timer>=.05:
				g.tick(.05)
				step_timer-=.05
			save_timer+=dt
			if p.kills!=last_kills or save_timer>=5:
				last_kills=p.kills
				persist()
				save_timer=0
		refresh_time-=dt
		if refresh_time<=0:
			hud_refresh()
			refresh_time=.13
		knob.position=Vector2.ONE*49+axis*48
	render_field(dt,-1. if online else clampf(step_timer/.05,0.,1.))
	if qa: observe(dt)

func pick(at):
	var best=62.0
	var id=""
	if p.map<6:
		var pad=terrain.point(npc_pos(14))+Vector3.UP
		if not cam.is_position_behind(pad):
			var distance=cam.unproject_position(pad).distance_to(at)
			if distance<best:
				best=distance
				id=g.npc_key(p.map,14)
	for k in actors:
		if k==p.id or k.begins_with("spar_"):continue
		var a=actors[k]
		var pos=a.position+Vector3.UP*a.size_factor*.89
		if cam.is_position_behind(pos):continue
		var dist=cam.unproject_position(pos).distance_to(at)
		if dist<best: best=dist;id=k
	if not id:return
	if id.begins_with("n"): visit(int(id.get_slice("_",1)))
	elif id=="exit":guide("exit")
	elif id.begins_with("l"):action("pickup")
	elif g.entity(id):
		goal=""
		selected_user=id if id in g.chars else ""
		action("target",id)

func adjust_zoom(diff):
	if p: zoom=clampf(zoom+diff,3.8,16)
	else:preview_zoom=clampf(preview_zoom+diff,3.5,6.2)

func pointer(id,at,down):
	if down:
		touch_start[id]=at
		touch_pos[id]=at
		if p and at.distance_to(joy.global_position+Vector2.ONE*80)<104 and joy_id==-2:
			joy_id=id
			axis=((at-joy.global_position-Vector2.ONE*80)/58).limit_length()
		elif drag==-2:drag=id
	else:
		if id==joy_id:joy_id=-2;axis=Vector2.ZERO
		elif id==drag:
			if p and touch_start.get(id,at).distance_to(at)<9:pick(at)
			drag=-2
		touch_start.erase(id)
		touch_pos.erase(id)

func motion(id,at):
	if not touch_pos.has(id): return
	var diff=at-touch_pos[id]
	if id==joy_id: axis=((at-joy.global_position-Vector2.ONE*80)/58).limit_length()
	else:
		var other_id=-2
		for k in touch_pos:
			if k!=id and k!=joy_id: other_id=k
		if other_id!=-2:
			adjust_zoom((touch_pos[id].distance_to(touch_pos[other_id])-at.distance_to(touch_pos[other_id]))*.018)
		elif id==drag:
			if p:
				yaw-=diff.x*.006
				pitch=clampf(pitch+diff.y*.004,.14,1.19)
			else:preview_angle+=diff.x*.012
	touch_pos[id]=at

func _input(event):
	if not page:return
	if page=="graphics" and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		leave_settings()
		return
	if event is InputEventScreenTouch and not event.pressed and event.index in touch_pos: pointer(event.index,event.position,false)
	if event is InputEventScreenDrag:motion(event.index,event.position)
	if event is InputEventMouseMotion and -1 in touch_pos: motion(-1,event.position)
	if event is InputEventMouseButton and not event.pressed and -1 in touch_pos: pointer(-1,event.position,false)
	if event is InputEventKey and event.pressed and not event.echo and p:
		if get_viewport().gui_get_focus_owner() is LineEdit:return
		var code=event.keycode
		if rebind:
			controls[rebind]=code
			p.keys=controls.duplicate()
			graphics.bindings=p.keys.duplicate()
			graphics.save_choices()
			rebind=""
			refresh_panel()
			return
		if code==KEY_ESCAPE:
			if p.id in g.trades:action("cancel")
			close_panel()
			return
		for k in controls:
			if code==controls[k]:
				if k=="คอมโบ":action("combo")
				elif k==panel_kind:close_panel()
				else:open_panel(k)
				return
		if panel_kind: return
		if code>=KEY_1 and code<=KEY_9:quick(code-KEY_1)
		if code==KEY_SPACE:fight()
		if code==KEY_R:action("walk")
		if code==KEY_E:talk()
		if code==KEY_F:action("pickup")
		if code==KEY_SHIFT:action("dash")

func _unhandled_input(event):
	if panel_kind or not page: return
	if event is InputEventScreenTouch and event.pressed: pointer(event.index,event.position,true)
	elif event is InputEventMouseButton and event.pressed and event.device!=-1:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: adjust_zoom(-.65)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN: adjust_zoom(.65)
		else: pointer(-1,event.position,true)

# Opt-in, read-only browser acceptance probe. No commands or credentials.
var qa=false
var qa_timer=0.0
func buttons(n,results):
	if not n is CanvasItem or not n.visible:return
	if n is Button or n is LineEdit:
		var at=n.get_global_rect().get_center()
		var size=get_viewport().get_visible_rect().size
		results[n.get_meta("qa_key",n.text) if n is Button else "input"]=[at.x/size.x,at.y/size.y]
	for child in n.get_children(): buttons(child,results)

func observe(dt):
	qa_timer-=dt
	if qa_timer>0 or online:return
	qa_timer=.2
	var buttons_at={}
	buttons(ui,buttons_at)
	var v={"page":page,"buttons":buttons_at,"fps":Engine.get_frames_per_second(),"memory":OS.get_static_memory_usage(),"yaw":yaw,"zoom":zoom,"panel":panel_kind}
	if p:
		v.level=p.level
		v.merge({"gm_copy":local_source!=null,"trial_coat":p.gear.get("3",{}).get("trial",false),"trial_weapon":p.gear.get("0",{}).get("trial",false)})
	if p and panel_kind=="สกิล":v.merge({"ninth":p.hot[8],"fifth":p.combo[4]})
	if page in ["create","graphics","login"]:
		v.merge({"look":look,"bones":preview.rig.get_bone_count(),"model":preview.source_model,"vertices":preview.model.mesh.surface_get_array_len(0),"sculpt":preview_base})
	if p:v.model=actors[p.id].source_model
	if p or page=="graphics":
		v.quality=graphics.tier
		v.adaptive=graphics.mode==0
		v.cap=Engine.max_fps
		v.scale_3d=graphics.scale_3d
		v.chunks=terrain.chunks.size()
	if p: v.merge({"look":p.look,"bones":actors[p.id].rig.get_bone_count(),"x":p.pos.x,"z":p.pos.y,"xp":p.xp,"gold":p.gold,"hp":p.hp,"kills":p.kills,"skill":p.master.size(),"bag":p.bag.size(),"attack":p.attack,"target":p.target,"has_drop":not g.loot.is_empty(),"save_error":save_error})
	JavaScriptBridge.eval("window.threeAgeQA="+JSON.stringify(v),true)
