extends "res://scripts/ui/panels.gd"
var tap_destination=Vector2.ZERO
var tap_region=-1
var tap_loot=""
var tap_mark=MeshInstance3D.new()
var tap_allowed=false
var tap_last=Vector2.ZERO
var tap_stuck=0.
var last_axis=Vector2.ZERO
var refresh_time=0.0
var screenshot_timer=0.0

func _ready():
	setup_scene()
	var ring=TorusMesh.new()
	ring.inner_radius=.31
	ring.outer_radius=.39
	ring.rings=24
	ring.ring_segments=6
	var ink=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color("ffda89")
	tap_mark.mesh=ring
	tap_mark.material_override=ink
	tap_mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tap_mark.hide()
	add_child(tap_mark)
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
			tap_allowed=false
			touch_start.clear()
			touch_pos.clear()
			drag=-2
			joy_id=-2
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
			if (move!=Vector2.ZERO and last_send>.09) or (move==Vector2.ZERO)!=(last_axis==Vector2.ZERO) or last_send>1.5:
				send({"op":"move","x":move.x,"z":move.y,"b":Time.get_ticks_msec()%100000000})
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
	if goal=="#ground" and (not p or p.hp<=0 or tap_region!=p.map or p.id in g.trades):
		goal=""
		route.clear()
	tap_mark.visible=goal=="#ground"
	render_field(dt,-1. if online else clampf(step_timer/.05,0.,1.))
	if qa: observe(dt)

# Cast against the procedural walking surface, including the pier and hills.
# Sample only on a deliberate tap, then refine the first crossing.
func ground_at(at):
	var origin=cam.project_ray_origin(at)
	var ray=cam.project_ray_normal(at)
	var low=0.
	for i in range(1,161):
		var high=i*.4
		var hit=origin+ray*high
		if hit.y>terrain.height(hit.x,hit.z):
			low=high
			continue
		for j in 8:
			var mid=(low+high)*.5
			hit=origin+ray*mid
			if hit.y>terrain.height(hit.x,hit.z):low=mid
			else:high=mid
		return Vector2(hit.x,hit.z)
	return null

func walk_to(point,drop=""):
	if point==null or not g.land.open(p.map,point):
		toast("เดินไปจุดนี้ไม่ได้")
		return
	var path=Array(terrain.route(p.pos,point))
	var prev=p.pos
	for waypoint in path:
		if not g.land.clear(p.map,prev,waypoint,.38):
			toast("ไม่พบทางเดิน")
			return
		prev=waypoint
	if hunt_enabled:stop_hunt()
	if p.target or p.attack:action("clear_target")
	goal="#ground"
	auto_fight=false
	planned_skill=""
	route=path
	tap_region=p.map
	tap_destination=point
	tap_last=p.pos
	tap_stuck=0.
	tap_loot=drop
	tap_mark.position=terrain.point(point)+Vector3.UP*.075

func navigate(interval=.25):
	if goal!="#ground":return super.navigate(interval)
	if tap_region!=p.map or (tap_loot and not tap_loot in g.loot):
		goal=""
		route.clear()
		return Vector2.ZERO
	if p.pos.distance_to(tap_destination)<(4.3 if tap_loot else .20):
		goal=""
		route.clear()
		if tap_loot:action("pickup")
		return Vector2.ZERO
	if p.pos.distance_to(tap_last)>.08:
		tap_last=p.pos
		tap_stuck=0.
	else:
		tap_stuck+=minf(.25,get_process_delta_time())
		if tap_stuck>2.5:
			goal=""
			route.clear()
			toast("ทางถูกปิด")
			return Vector2.ZERO
	while route and p.pos.distance_to(route.front())<.18:route.pop_front()
	var delta=(route.front() if route else tap_destination)-p.pos
	return (delta/(maxf(.05,interval)*g.movement_speed(p))).limit_length()

func pick(at):
	if panel_kind or p.hp<=0 or p.id in g.trades or p.id in g.stalls:return
	var best=39.0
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
		if k!="exit" and not k.begins_with("n") and not g.entity(k):continue
		var a=actors[k]
		var pos=a.position+Vector3.UP*a.size_factor*.89
		if cam.is_position_behind(pos):continue
		var dist=cam.unproject_position(pos).distance_to(at)
		if dist<best: best=dist;id=k
	for key in loot_icons:
		if not key in g.loot:continue
		var icon=loot_icons[key]
		var pos=icon.position+cam.global_basis.y*(.93*icon.stack_index+.15)
		if cam.is_position_behind(pos):continue
		var dist=cam.unproject_position(pos).distance_to(at)
		if dist<minf(best,28.):
			best=dist
			id=key
	if not id:
		walk_to(ground_at(at))
		return
	if id in loot_icons:
		if g.loot[id].pos.distance_to(p.pos)<=5:action("pickup")
		else:walk_to(g.loot[id].pos,id)
		return
	if hunt_enabled:stop_hunt()
	if id.begins_with("n"):visit(int(id.get_slice("_",1)))
	elif id=="exit":guide("exit")
	elif g.entity(id):
		var t=g.entity(id)
		if t.map!=p.map or t.pos.distance_to(p.pos)>40:
			toast("เป้าหมายอยู่ไกลเกินไป")
			return
		if id in g.mobs and (t.hp<=0 or not g.owner_can_hit(p,t)):return
		goal=""
		route.clear()
		selected_user=id if id in g.chars else ""
		if id==p.target and p.attack:return
		action("target",id)
		# A manual tap never starts PvP or picks a second monster.
		if id in g.mobs and not p.mount and (t.rank<0 or not g.safe(t)):
			guide(id,true)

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
		elif drag==-2:drag=id;tap_allowed=true
		else:tap_allowed=false
	else:
		if id==joy_id:joy_id=-2;axis=Vector2.ZERO
		elif id==drag:
			if p and tap_allowed and touch_start.get(id,at).distance_to(at)<9:pick(at)
			drag=-2
		touch_start.erase(id)
		touch_pos.erase(id)

func motion(id,at):
	if not touch_pos.has(id): return
	if id==drag and touch_start[id].distance_to(at)>=9:tap_allowed=false
	var diff=at-touch_pos[id]
	if id==joy_id: axis=((at-joy.global_position-Vector2.ONE*80)/58).limit_length()
	else:
		var other_id=-2
		for k in touch_pos:
			if k!=id and k!=joy_id: other_id=k
		if other_id!=-2:
			tap_allowed=false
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
	if event is InputEventScreenTouch and not event.pressed and event.index in touch_pos:
		if event.canceled:tap_allowed=false
		pointer(event.index,event.position,false)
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
			if not panel_kind:
				if hunt_enabled:stop_hunt()
				goal=""
				route.clear()
				action("clear_target")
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
		v.merge({"trial_coat":p.gear.get("3",{}).get("trial",false),"trial_weapon":p.gear.get("0",{}).get("trial",false)})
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
