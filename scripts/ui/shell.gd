extends "res://scripts/ui/field.gd"
var sound=preload("res://scripts/ui/sound.gd").new()
# One atomic origin-local write for Web. IndexedDB sync may lag behind a page reload.
const BrowserSave=preload("res://scripts/core/browser_save.gd")
var last_kills=-1
var save_error=false
const SAVE="user://sandbox_v1.dat"
const INK="101010f5"
const RED="c92d38"
const LINE="484848"
const SURFACE="1c1c1c"
const SLOT="292929"
const GOLD="f3d599"
const WHITE="ffffff"
const TEAL="dddddd"
var layer=CanvasLayer.new()
var ui=Control.new()
var account=""
var page=""
var panel_kind=""
var list
var holder
var profile
var notice
var meter=[]
var target
var status_text
var radar
var hotkeys=[]
var track
var skill_key=""
var npc=-1
var selected=""
var tip
var route=[]
var goal=""
var auto_fight=false
var step_timer=0.0
var save_timer=0.0
var socket
var online=false
var remote_active=false
var last_send=0.0
var reply_ms=-1
var pending_ui=false
var toast_until=0.0
var screen_size=Vector2.ZERO
var pending_stat=[0,0]
var bind_slot=0
var rebind=""
var nickname=""
var selected_user=""
var icon_cache={}
var joy
var knob
var lock_target=false
var scale_ui=1.0
var menu_callbacks={}
var drag=-2
var joy_id=-2
var touch_start={}
var touch_pos={}
var axis=Vector2.ZERO
var page_scroll=0
var current_scroll
var hud_map
var aim_label
var stat_step=1
var quantity=1
var protect=false
var msg_channel=0
var form_login
var secret
# The exported player never accepts an endpoint from a text field or a deep link.
func studio_preview():
	return ProjectSettings.get_setting("cross/studio_preview",false) or (OS.has_feature("editor") and DisplayServer.get_name()=="headless" and not ProjectSettings.get_setting("cross/player_only",false))

func realm_url():
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("location.protocol==='https:' ? 'wss://'+location.host+'/realm' : ''")
	var endpoint=str(ProjectSettings.get_setting("cross/realm_url",""))
	if OS.has_feature("editor") and DisplayServer.get_name()=="headless" and endpoint.begins_with("ws://127.0.0.1:"):return endpoint
	return endpoint if endpoint.begins_with("wss://") else ""

var connect_at=0
var login_controls=[]
func busy_login(value):
	for control in login_controls:
		if is_instance_valid(control):control.disabled=value
	if is_instance_valid(form_login):form_login.editable=not value
	if is_instance_valid(secret):secret.editable=not value

var saved_profiles=[]
var muted=false
var controls={"กระเป๋า":KEY_I,"ค่าพลัง":KEY_C,"สกิล":KEY_K,"เควสต์":KEY_Q,"แผนที่":KEY_M,"คอมโบ":KEY_H,"ปาร์ตี้":KEY_P,"กิล":KEY_G}

func skin(bg,edge="",r=12,pad=8):
	var box=StyleBoxFlat.new()
	box.bg_color=Color(bg)
	box.set_corner_radius_all(r)
	box.set_content_margin_all(pad)
	if edge: box.border_color=Color(edge);box.set_border_width_all(1)
	return box

func place(obj,x,y,w,h):
	ui.add_child(obj)
	if x<0: obj.anchor_left=1;obj.anchor_right=1
	if y<0: obj.anchor_top=1;obj.anchor_bottom=1
	obj.offset_left=x
	obj.offset_top=y
	obj.offset_right=x+w
	obj.offset_bottom=y+h
	return obj

func panel(x,y,w,h,bg=INK):
	var a=place(PanelContainer.new(),x,y,w,h)
	a.add_theme_stylebox_override("panel",skin(bg,"484848",16,14))
	return a

func column(root,gap=7):
	var v=VBoxContainer.new()
	root.add_child(v)
	v.add_theme_constant_override("separation",gap)
	return v

func row(root,gap=7):
	var h=HBoxContainer.new()
	root.add_child(h)
	h.add_theme_constant_override("separation",gap)
	return h

func label_ui(root,caption,sz=20,color=WHITE,wrap=false):
	var l=Label.new()
	if root: root.add_child(l)
	l.text=caption
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",Color(color))
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if wrap: l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l

func button(root,caption,fn,w=0,accent=0):
	var b=Button.new()
	if root: root.add_child(b)
	b.text=caption
	b.custom_minimum_size=Vector2(w,44)
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",18)
	var bg=[SLOT,RED,"72232d","56212a"][accent]
	var fg=WHITE
	b.add_theme_color_override("font_color",Color(fg))
	b.add_theme_stylebox_override("normal",skin(bg,RED if accent==1 else LINE,6,5))
	b.add_theme_stylebox_override("hover",skin("70232d","ed3949",6,5))
	b.add_theme_stylebox_override("pressed",skin(RED,"ff8690",6,5))
	b.pressed.connect(sound.cue)
	b.pressed.connect(fn,CONNECT_DEFERRED)
	return b

func entry(root,hint="",init=""):
	var e=LineEdit.new()
	root.add_child(e)
	e.placeholder_text=hint
	e.text=init
	e.custom_minimum_size=Vector2(115,46)
	e.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size",19)
	e.add_theme_stylebox_override("normal",skin(SLOT,LINE))
	return e

const VerticalScroll=preload("res://scripts/ui/vertical_scroll.gd")

func scroller(root):
	var box=ScrollContainer.new()
	root.add_child(box)
	box.size_flags_vertical=Control.SIZE_EXPAND_FILL
	box.follow_focus=true
	var v=column(box)
	VerticalScroll.new().watch(box)
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	current_scroll=box
	return v

func clear_ui():
	for node in ui.get_children():
		ui.remove_child(node)
		node.queue_free()
	holder=null
	notice=null
	tip=null
	panel_kind=""
	touch_start.clear()
	touch_pos.clear()
	axis=Vector2.ZERO
	joy_id=-2
	drag=-2

func toast(s):
	if is_instance_valid(notice):
		notice.text=str(s)
		notice.show()
		toast_until=Time.get_ticks_msec()+3200

func notify_area():
	notice=label_ui(null,"",18,GOLD)
	notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_stylebox_override("normal",skin("1c1c1ce6","484848",10,5))
	place(notice,(get_viewport().get_visible_rect().size.x-540)/2,95,540,38)
	notice.hide()

func init_shell():
	add_child(sound)
	add_child(layer)
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var theme=Theme.new()
	for type in ["LineEdit","TextEdit","OptionButton"]:
		theme.set_stylebox("normal",type,skin(SLOT,LINE,5,5))
		theme.set_stylebox("focus",type,skin(SURFACE,RED,5,5))
	theme.set_stylebox("panel","TooltipPanel",skin(INK,RED,6,8))
	theme.set_font_size("font_size","TooltipLabel",16)
	theme.default_font=font
	theme.default_font_size=18
	ui.theme=theme
	var l=label_ui(null,"กำลังเปิดประตูสู่ผืนไพร…",30,GOLD)
	place(l,55,275,680,68)
	await get_tree().process_frame
	if studio_preview():load_local()
	show_page("login")

func load_local():
	if page or g.chars or g.mobs:g=preload("res://scripts/core/game.gd").new()
	if OS.has_feature("web"):
		var browser_state=BrowserSave.read()
		if browser_state:
			g.restore(browser_state)
			saved_profiles=browser_state.get("profiles",[])
			if saved_profiles:account=saved_profiles.back()
			return
	# Migrate older Web saves once if the browser still has the original user:// file.
	for path in [SAVE,SAVE+".old"]:
		if FileAccess.file_exists(path):
			var f=FileAccess.open(path,FileAccess.READ)
			var state=f.get_var(false) if f else null
			if state is Dictionary and state.has("chars"):
				g.restore(state)
				saved_profiles=state.get("profiles",[])
				break
	if not g.mobs: g.populate()
	if saved_profiles: account=saved_profiles.back()

func persist():
	if online or not studio_preview(): return
	var data=g.save_state()
	data.profiles=saved_profiles
	if OS.has_feature("web"):
		save_error=not BrowserSave.write(data)
		if save_error:toast("บันทึกไม่ได้ โปรดเปิดพื้นที่จัดเก็บเว็บไซต์")
		return
	var f=FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
	if not f: toast("บันทึกไม่สำเร็จ");return
	f.store_var(data,false)
	f.flush()
	f.close()
	var folder=DirAccess.open("user://")
	if folder.file_exists("sandbox_v1.dat"): folder.rename("sandbox_v1.dat","sandbox_v1.dat.old")
	folder.rename("sandbox_v1.dat.tmp","sandbox_v1.dat")

var login_draft=""
var display_refresh=0.

func login_settings():
	login_draft=form_login.text
	show_page("graphics")

func leave_settings():
	show_page("login")
	form_login.text=login_draft
	login_draft=""

func graphics_status():
	var px=Vector2(get_window().size)*graphics.scale_3d
	if online and reply_ms>=0:return "%d FPS  •  %d%%  •  ตอบกลับ %d ms"%[Engine.get_frames_per_second(),roundi(graphics.scale_3d*100),reply_ms]
	return "%d FPS    •    %d × %d    •    %d%%"%[Engine.get_frames_per_second(),roundi(px.x),roundi(px.y),roundi(graphics.scale_3d*100)]

func choose_graphics(mode,cap):
	var saved=graphics.choose(mode,cap)
	graphics.apply(get_viewport(),terrain)
	if page=="graphics":show_page(page)
	else:call("refresh_panel")
	if not saved:toast("ปรับภาพแล้ว แต่บันทึกการตั้งค่าในเครื่องไม่ได้")

func display_options(box):
	fps_label=label_ui(box,graphics_status(),19,TEAL)
	fps_label.add_theme_stylebox_override("normal",skin("1c1c1c","484848",9,9))
	fps_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label_ui(box,"ความละเอียดภาพ 3 มิติ",19,GOLD)
	var quality=row(box,6)
	for i in [3,2,1,0]:
		var option=button(quality,graphics.LABELS[i],choose_graphics.bind(i,graphics.cap),95,1 if graphics.mode==i else 0)
		option.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		option.tooltip_text="ปรับตาม FPS" if not i else str(roundi(graphics.SCALES[i-1]*100))+"%"
	var hint=["ปรับความละเอียดตาม FPS ที่วัดได้","62%  •  ลดภาระการวาดฉาก","80%  •  สมดุลระหว่างภาพและความลื่น","100%  •  ใช้ความละเอียดเต็มหน้าต่าง"][graphics.mode]
	label_ui(box,hint,16,"bdd6db",true)
	label_ui(box,"จำกัด FPS",19,GOLD)
	var rate=row(box,6)
	for cap in graphics.CAPS:
		var option=button(rate,str(cap)+" FPS" if cap else "ตามหน้าจอ",choose_graphics.bind(graphics.mode,cap),95,1 if graphics.cap==cap else 0)
		option.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label_ui(box,"มีผลทันทีและจำค่าในเครื่องนี้  •  ตัวหนังสือคมชัดเท่าเดิม",16,"bdd6db",true)

func show_page(key):
	if key=="login" and not studio_preview():key="auth"
	if key!=page and not (key in ["login","graphics"] and page in ["login","graphics"]):
		preview_age=0
		preview_base=false
	page=key
	preview_user={}
	clear_ui()
	if key=="play": build_hud();return
	for actor in actors.values(): actor.hide()
	pool.append_array(actors.values())
	actors.clear()
	var card=panel(50,40,474,568,"101010f7")
	var v=column(card,10)
	label_ui(v,"C R O S S   S T U D I O    /    01",16,TEAL)
	label_ui(v,"ตั้งค่าการแสดงผล" if key=="graphics" else "สามวัยพิชิตอสูร",38 if key=="graphics" else 42,GOLD)
	var box=scroller(v)
	match key:
		"login":
			label_ui(box,"โปรไฟล์ทดสอบ • บันทึกในเครื่องนี้",20)
			form_login=entry(box,"ชื่อโปรไฟล์",account if account else "นักเดินทาง")
			button(box,"เริ่มผจญภัย",local_login,0,1)
			button(box,"เข้าสู่ระบบออนไลน์",show_page.bind("auth"),0,2)
			button(box,"ตั้งค่า",login_settings)
			label_ui(box,"หมุนหน้าจอได้  •  เดินทางด้วยจอยหรือ WASD\nใช้ชื่อโปรไฟล์เดิมเพื่อกลับมาเล่นต่อ",17,"b5cece",true)
		"graphics":
			display_options(box)
			button(box,"กลับหน้าเข้าเกม",leave_settings,0,2)
		"auth":
			label_ui(box,"ป่าศักดิ์สิทธิ์  •  โลกออนไลน์",22)
			if ProjectSettings.get_setting("cross/disposable",false):
				label_ui(box,"เซิร์ฟเวอร์ทดลอง • บัญชีและเซฟจะหายเมื่อระบบพักหรือรีสตาร์ต ใช้รหัสทดลองเท่านั้น",17,GOLD,true)
			form_login=entry(box,"บัญชีผู้เล่น",account)
			form_login.max_length=28
			secret=entry(box,"รหัสผ่านอย่างน้อย 10 ตัว")
			secret.secret=true
			secret.max_length=128
			secret.text_submitted.connect(func(_text):connect_online(false))
			var h=row(box)
			login_controls=[button(h,"เข้าสู่ระบบ",connect_online.bind(false),160,1),button(h,"สมัครสมาชิก",connect_online.bind(true),155,2)]
			login_controls.append(button(box,"ตั้งค่าภาพ",login_settings))
			if studio_preview():login_controls.append(button(box,"กลับ",show_page.bind("login")))
			label_ui(box,"ชื่อบัญชีใช้ A–Z, a–z, 0–9 หรือ _  จำนวน 3–28 ตัว\nใช้บัญชีเดียวกันบนมือถือและเว็บ",17,"b5cece",true)
		"world":
			label_ui(box,"เลือกเซิร์ฟเวอร์",25)
			button(box,"ป่าศักดิ์สิทธิ์ • ออนไลน์" if online else "ป่าศักดิ์สิทธิ์ • ทดสอบในเครื่อง",show_page.bind("select"),0,1)
			button(box,"ออกจากบัญชี",logout)
		"select":
			label_ui(box,"เลือกตัวละคร",25)
			var n=0
			for id in g.chars:
				var u=g.chars[id]
				if u.get("bot",false) or u.account!=account: continue
				n+=1
				preview_user=u
				look=u.look.duplicate()
				button(box,"%s   ·   เวล %d   %s"%[u.name,u.level,d.classes[u.job].name],enter.bind(id),0,2)
			if n<d.balance.slots: button(box,"+  สร้างตัวละคร",show_page.bind("create"),0,1)
			button(box,"กลับ",show_page.bind("world"))
		"create":
			var txt=entry(box,"ชื่อตัวละคร 2–18 ตัว",nickname)
			txt.max_length=18
			txt.text_changed.connect(func(t): nickname=t)
			if look.size()==5: look.append(0)
			for i in 6:
				var h=row(box)
				label_ui(h,["เพศ","ทรงผม","สีผม","สีผิว","ใบหน้า","สีตา"][i],19).custom_minimum_size.x=95
				for j in [2,4,5,4,3,5][i]:
					var swatches={2:Actor.People.HAIR,3:Actor.People.SKIN,5:Actor.People.IRIS}
					var b=button(h,["ชาย","หญิง"][j] if i==0 else "" if i in swatches else str(j+1),choose_look.bind(i,j),52,2 if look[i]==j else 0)
					if i in swatches:
						b.set_meta("qa_key","look_%d_%d"%[i,j])
						var chip=Panel.new()
						chip.mouse_filter=Control.MOUSE_FILTER_IGNORE
						b.add_child(chip)
						chip.set_anchors_preset(Control.PRESET_CENTER)
						chip.offset_left=-12
						chip.offset_right=12
						chip.offset_top=-12
						chip.offset_bottom=12
						var rim=skin(swatches[i][j],"ffdb86" if look[i]==j else "90a7b9",12,0)
						rim.set_border_width_all(3 if look[i]==j else 1)
						chip.add_theme_stylebox_override("panel",rim)
			var h=row(box)
			button(h,"ยืนยันสร้าง",create_hero.bind(txt),220,1)
			button(h,"ย้อนกลับ",show_page.bind("select"),135)
	if key in ["login","auth","graphics","create"]: model_controls()
	else:
		var hint=label_ui(null,"ลากเพื่อหมุน  •  เลื่อนเพื่อซูม",18)
		hint.add_theme_stylebox_override("normal",skin("1c1c1ccc"))
		place(hint,-349,-68,278,43)
	notify_area()
	notice.position=Vector2(530,32)

# Preview choices are never written to the character or to a save.
var controls_box
func model_controls():
	controls_box=HBoxContainer.new()
	place(controls_box,537,14,0,46)
	controls_box.anchor_right=1
	controls_box.offset_right=-13
	controls_box.alignment=BoxContainer.ALIGNMENT_CENTER
	controls_box.add_theme_constant_override("separation",6)
	preview_buttons()
	var hint=label_ui(null,"ดูตัวอย่างเท่านั้น  •  ตัวละครใหม่เริ่มที่วัยเด็ก",17)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_stylebox_override("normal",skin("1c1c1cda"))
	place(hint,547,-56,0,40)
	hint.anchor_right=1
	hint.offset_right=-23

func preview_buttons():
	for b in controls_box.get_children():
		controls_box.remove_child(b)
		b.queue_free()
	for i in 3:
		var choice=button(controls_box,["เด็ก","เด็กโต","ผู้ใหญ่"][i],show_age.bind(i),83,1 if i==preview_age else 0)
		choice.set_meta("qa_key","age_"+str(i))
	var toggle=button(controls_box,"แต่งตัว" if preview_base else "ดูร่างพื้นฐาน",switch_base,130,2)
	toggle.set_meta("qa_key","base_model")

func show_age(value):
	preview_age=value
	preview_buttons()

func switch_base():
	preview_base=not preview_base
	preview_buttons()

func choose_look(i,j):
	if i in [1,2,4,5]:preview_base=false
	look[i]=j
	show_page("create")

func local_login():
	if not studio_preview():return
	account=form_login.text.strip_edges().left(28)
	if not account: toast("กรอกชื่อโปรไฟล์");return
	if not account in saved_profiles: saved_profiles.append(account)
	persist()
	show_page("world")

func create_hero(txt):
	if online: send({"op":"create","a":txt.text,"look":look});return
	var id=g.create(account,txt.text,look.duplicate())
	if not id: toast("ชื่อนี้ซ้ำหรือไม่ถูกต้อง");return
	persist()
	enter(id)

func enter(id):
	if online: send({"op":"enter","a":id});return
	if g.chars[id].get("bot",false):return
	p=g.chars[id]
	g.active[id]=true
	g.standings.clear()
	g.now=Time.get_unix_time_from_system()
	g.start_league()
	p.move=Vector2.ZERO
	show_page("play")

func logout():
	if online:
		if socket: socket.close()
		socket=null
		online=false
		remote_active=false
		p={}
		command_session=""
		command_sequence=0
		pending_ui=false
		if studio_preview():load_local()
		else:g=preload("res://scripts/core/game.gd").new()
	else:
		if p:
			g.close_trade(p.id)
			g.stalls.erase(p.id)
			p.move=Vector2.ZERO
		g.active.clear()
		persist()
		p={}
	goal=""
	route.clear()
	show_page("login")

func connect_online(register):
	if socket or page!="auth":return
	var url=realm_url()
	if not url:toast("ยังไม่ได้เชื่อมเซิร์ฟเวอร์เกม");return
	var check_name=RegEx.create_from_string("^[A-Za-z0-9_]{3,28}$")
	if not check_name.search(form_login.text.strip_edges()) or secret.text.length()<10:
		toast("ตรวจชื่อบัญชีและรหัสผ่านอีกครั้ง")
		return
	reply_ms=-1
	connect_at=Time.get_ticks_msec()
	socket=WebSocketPeer.new()
	socket.inbound_buffer_size=2097152
	socket.outbound_buffer_size=65536
	if socket.connect_to_url(url)!=OK: socket=null;toast("เชื่อมต่อไม่ได้");return
	account=form_login.text.strip_edges()
	busy_login(true)
	remote_active=false
	online=true
	set_meta("register",register)
	toast("กำลังเชื่อมต่อ…")

var command_session=""
var command_sequence=0
func send(data):
	if not socket or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN:return
	if data.op in ["register","login"]:
		command_session=""
		command_sequence=0
		socket.send_text(JSON.stringify(data))
		return
	if not command_session:return
	var frame=data.duplicate()
	frame.session=command_session
	frame.seq=command_sequence+1
	if socket.send_text(JSON.stringify(frame))==OK:command_sequence+=1

func net_poll():
	if not socket: return
	socket.poll()
	if not command_session and Time.get_ticks_msec()-connect_at>18000:
		logout()
		toast("เชื่อมต่อเกินเวลา ลองอีกครั้ง")
		return
	if socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		var why=socket.get_close_reason()
		logout()
		toast(why if why else "ขาดการเชื่อมต่อ")
		return
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	if not remote_active:
		send({"op":"register" if get_meta("register") else "login","name":account,"password":secret.text})
		secret.clear()
		remote_active=true
	while socket.get_available_packet_count():
		var packet=Marshalls.base64_to_variant(socket.get_packet().get_string_from_utf8(),false)
		if not packet is Dictionary: continue
		if "error" in packet: toast(packet.error);continue
		if "lobby" in packet:
			command_session=packet.get("session","")
			if not command_session:
				logout()
				toast("โปรดอัปเดตเซิร์ฟเวอร์เกม")
				return
			g=preload("res://scripts/core/game.gd").new()
			g.chars=packet.lobby
			show_page("world")
			continue
		if "echo" in packet:reply_ms=(Time.get_ticks_msec()-packet.echo+100000000)%100000000
		if "tuning" in packet:preload("res://scripts/core/catalog.gd").tune(packet.tuning)
		for k in ["chars","active","mobs","loot","events","groups","guilds","trades","stalls","chat","fort","now"]:
			g.set(k,packet[k])
		p=g.chars[packet.id]
		if packet.get("board",{}):g.standings=packet.board
		g.league=packet.get("war",{})
		if page!="play": show_page("play")
		if packet.get("msg",""): toast(packet.msg)
		if pending_ui and packet.get("ack",false):
			pending_ui=false
			refresh_panel()

func action(op,a="",b=0,c=""):
	if online:
		send({"op":op,"a":str(a),"b":int(b),"c":str(c)})
		if panel_kind and op not in ["target","auto_hit","skill","attack"]: pending_ui=true
		return
	var result=g.command(p,op,str(a),int(b),str(c))
	if op=="league" and a=="board" and result==g.OK:g.standings=g.board_reply[p.id]
	if result!=g.OK: toast(result)
	if op not in ["target","attack","skill","combo","walk","dash","auto_hit"]:
		if op!="league" or a!="board":persist()
		refresh_panel()

func build_hud(): pass
func refresh_panel(): pass
