extends Node3D
# Standalone developer fitting room. No player save or session is required.
const Actor=preload("res://scripts/character/actor.gd")
const FONT=preload("res://assets/thai.ttf")
const TOOLS=["ดาบใหญ่","ดาบคู่","ธนู","คทา","ดาบ",""]
const HIT=["smash","twin","arrow","fire","slash","punch"]
var actor=Actor.new()
var camera=Camera3D.new()
var ui=CanvasLayer.new()
var title=Label.new()
var info=Label.new()
var grid=GridContainer.new()
var buttons=[]
var sex=0
var age=2
var cut=0
var item=0
var step=0
var queued=false
var repeat_cut=false
var wait_for_cut=.55
var outfit=true
var boots=true
var attack=-1.0
const REPEAT=.775
var auto_rotate=false
var close_up=false
var yaw=-.42
var drag=false

func _ready():
	var demo_args=OS.get_cmdline_user_args()
	if "--cut-loop" in demo_args and not get_tree().has_meta("kit_state"):
		repeat_cut=true
		item=1 if "--twin" in demo_args else 0
		yaw=-.65
	add_child(actor)
	add_child(camera)
	add_child(ui)
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("101722")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("c9d9f2")
	env.environment.ambient_light_energy=.6
	add_child(env)
	for values in [[-36.,-34.,1.1,"fff1dd"],[-21.,138.,1.45,"98caff"],[-14.,43.,.52,"ffe4d9"]]:
		var lamp=DirectionalLight3D.new()
		lamp.light_color=Color(values[3])
		lamp.light_energy=values[2]
		lamp.rotation_degrees=Vector3(values[0],values[1],0)
		add_child(lamp)
	for values in [[1.53,-.10,"182233"],[1.48,-.075,"a77945"],[1.46,-.056,"253044"]]:
		Actor.part(self,"drum",values[2],Vector3(0,values[1],0),Vector3(values[0],.11,values[0]))
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	for label in [title,info]:
		ui.add_child(label)
		label.add_theme_font_override("font",FONT)
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title.text="CROSS STUDIO    /    THREEAGE"
	title.add_theme_font_size_override("font_size",20)
	title.modulate=Color("f0bc75")
	info.add_theme_font_size_override("font_size",16)
	info.modulate=Color("c9d8ef")
	ui.add_child(grid)
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	for i in 12:
		var btn=Button.new()
		btn.add_theme_font_override("font",FONT)
		btn.add_theme_font_size_override("font_size",18)
		btn.custom_minimum_size=Vector2(0,47)
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.focus_mode=Control.FOCUS_NONE
		btn.clip_text=true
		for state in ["normal","hover","pressed"]:
			var box=StyleBoxFlat.new()
			box.bg_color=Color("a82841" if i==5 else "273649")
			if state!="normal":box.bg_color=box.bg_color.lightened(.15)
			box.set_corner_radius_all(6)
			btn.add_theme_stylebox_override(state,box)
		btn.pressed.connect(select.bind(i))
		grid.add_child(btn)
		buttons.append(btn)
	get_viewport().size_changed.connect(layout)
	refresh()

func layout():
	var sz=get_viewport().get_visible_rect().size
	var wide=sz.x>sz.y*1.18
	var w=minf(380,sz.x*.4) if wide else sz.x-32
	grid.columns=2 if wide else 3
	var h=(12/grid.columns)*55-8
	grid.size=Vector2(w,h)
	grid.position=Vector2(sz.x-w-28,(sz.y-h)*.5+24) if wide else Vector2(16,sz.y-h-18)
	title.position=Vector2(grid.position.x,grid.position.y-70 if wide else 12)
	info.position=title.position+Vector2(0,30)
	var area=Vector2(grid.position.x,sz.y) if wide else Vector2(sz.x,grid.position.y-65)
	var center=area*.5+Vector2(0,0 if wide else 65)
	var height=actor.model.mesh.get_aabb().end.y
	# Fit the full diagonal, including the blade at its widest point.
	var sword=actor.wear and item in [0,1,4]
	var span=3.55 if sword and item==0 else 3.05 if sword else 2.2
	var view=maxf((height+(.88 if sword else .67) if not close_up else .92)/maxf(1,area.y),(.99 if close_up else span)/maxf(1,area.x))
	camera.size=view*sz.y
	camera.position=Vector3((sz.x*.5-center.x)*view,height*(.82 if close_up else .632 if sword else .54)+(center.y-sz.y*.5)*view,5)

func select(i):
	if repeat_cut:
		repeat_cut=false
		buttons[5].text="โจมตี"
		if i==5:
			refresh()
			return
	match i:
		0:sex=1-sex
		1:age=(age+1)%3
		2:cut=(cut+1)%3
		3:item=(item+1)%TOOLS.size()
		4:step=(step+1)%3
		5:
			if attack<0. or attack>=REPEAT:attack=0.
			else:queued=true
			return
		6:outfit=not outfit
		7:boots=not boots
		8:auto_rotate=not auto_rotate
		9:close_up=not close_up
		10:
			yaw=-.42
			auto_rotate=false
			close_up=false
			step=0
			attack=-1.
			if actor.motion.stroke:actor.motion.stroke.active=false
		11:
			get_tree().change_scene_to_file("res://scenes/main.tscn")
			return
	if i<4 or i==10:
		queued=false
		attack=-1.
	refresh()

func refresh():
	var look=[sex,[0,1,3][cut],0,0,0,0]
	var level=3 if outfit else 0
	actor.dress("demo","hero",look,"645976",TOOLS[item],1.,FONT,age,0,[level,level,level,3 if boots else 0],"โล่" if item==4 else "")
	var name_hair=["แบบแรก","แบบสอง","ปิด"][cut]
	if actor.wear and actor.wear.hair:name_hair="มัดสูง" if actor.wear.hair.name=="ponytail" else "ปัดข้าง"
	if not actor.wear:name_hair=str(look[1]+1)
	var labels=[["ชาย","หญิง"][sex],["เด็ก","เด็กโต","ผู้ใหญ่"][age],"ผม · "+name_hair,["ดาบใหญ่","ดาบคู่","ธนู","คทา","ดาบกับโล่","มือเปล่า"][item],["ยืน","เดิน","วิ่ง"][step],"โจมตี","ถอดชุด" if outfit else "ใส่ชุด","ถอดรองเท้า" if boots else "ใส่รองเท้า","หยุดหมุน" if auto_rotate else "หมุนรอบตัว","เต็มตัว" if close_up else "ดูใกล้","คืนมุมกล้อง","หน้าเกม"]
	if repeat_cut:
		labels[5]="หยุดเล่นวน"
		info.text="เล่นท่าฟันวน  ·  ลากเพื่อหมุนมุมกล้อง"
	for i in buttons.size():buttons[i].text=labels[i]
	info.text=("Cross Form 2" if actor.wear else "ร่างเดิม")+"   ·   แตะเพื่อเปลี่ยน   ·   ลากเพื่อหมุน"
	layout()

func _unhandled_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:drag=event.pressed
	if event is InputEventMouseMotion and drag and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		yaw+=event.relative.x*.011

func _process(delta):
	delta=minf(delta,.1)
	if auto_rotate:yaw+=delta*.62
	actor.rotation.y=yaw
	var fx={}
	if repeat_cut:
		wait_for_cut-=delta
		if wait_for_cut<=0.:
			attack=0.
			wait_for_cut=1.37
	if attack>=0.:
		attack+=delta
		if queued and attack>=REPEAT:
			attack-=REPEAT
			queued=false
		fx={"time":attack,"impact":.37,"name":HIT[item],"hits":2 if item==1 else 1}
		if attack>.8:attack=-1.
	actor.animate(delta,step!=0,fx,false,false,false,step==1)
