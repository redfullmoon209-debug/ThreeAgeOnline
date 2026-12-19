extends Control
# One isolated stage. The preview never calls cast() or touches the field actor.
const Actor=preload("res://scripts/character/actor.gd")
const Sparks=preload("res://scripts/character/sparks.gd")
var scene
var model=Actor.new()
var view=SubViewport.new()
var camera=Camera3D.new()
var wave=MeshInstance3D.new()
var demo={}
var elapsed=0.0
var angle=-.24
var height=1.65
var compact=false

func setup(host,small):
	scene=host
	compact=small
	clip_contents=true
	mouse_default_cursor_shape=Control.CURSOR_DRAG
	view.own_world_3d=true
	view.transparent_bg=true
	view.size=Vector2i(size*1.25)
	view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	view.add_child(camera)
	view.add_child(model)
	view.add_child(wave)
	wave.hide()
	model.title.hide()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.current=true
	var output=TextureRect.new()
	output.texture=view.get_texture()
	output.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	output.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(output)
	output.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()

func refresh(override={}):
	var p=scene.p if not override else override
	scene.dress_hero(model,p,1.0,false)
	height=[1.66,2.01,2.28][scene.g.age(p)]
	camera.size=height*(1.29 if compact else 1.23)
	camera.position=Vector3(0,height*.64,5)
	camera.look_at(Vector3.UP*height*.51)
	model.rotation.y=angle

func play(skill):
	demo=skill
	elapsed=0
	wave.mesh=Sparks.shape(skill.effect)
	wave.visible=false

func _gui_input(event):
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		angle+=event.relative.x*.018
		model.rotation.y=angle
		accept_event()

func _process(dt):
	var fx={}
	if demo:
		elapsed+=minf(dt,.066)*.67
		var impact=demo.impact+.15
		fx={"name":demo.effect,"impact":impact,"time":elapsed,"hits":demo.hits}
		var phase=(elapsed-impact)/.52
		wave.visible=phase>=0 and phase<1
		if wave.visible:
			wave.position=Vector3(0,height*(.28+.37*phase),.32)
			wave.scale=Vector3.ONE*height*(.33+.71*phase)
			wave.rotation.y=angle+phase
			wave.transparency=phase*phase
		if phase>=1:demo={}
	model.animate(dt,false,fx,false)

func _draw():
	var c=size*Vector2(.5,.48)
	var radius=minf(size.x*.49,size.y*.44)
	for i in range(24,0,-1):
		draw_circle(c,radius*1.42*i/24.0,Color("c92d38",.037))
	var gold=Color("d8bd7b",.58)
	draw_arc(c,radius*.93,0,TAU,100,Color("c92d38",.27),1.4,true)
	draw_arc(c,radius*.84,0,TAU,100,Color("c92d38",.21),1,true)
	for i in 24:
		var dir=Vector2.from_angle(i*TAU/24)
		draw_line(c+dir*radius*.89,c+dir*radius*(.99 if i%3==0 else .94),gold,1.4,true)
		if i%3==0:draw_circle(c+dir*radius*.84,2,gold)
	for i in 36:
		var at=Vector2(fmod(i*79.1,size.x),fmod(i*i*9.8,size.y))
		draw_circle(at,1.8 if i%3==0 else .85,Color("f4e2a1",.46))
	draw_set_transform(Vector2(size.x*.5,size.y*.91),0,Vector2(1,.18))
	draw_circle(Vector2.ZERO,radius*.78,Color("071921a0"))
	for f in [.52,.72,.78]:
		draw_arc(Vector2.ZERO,radius*f,0,TAU,96,Color("c92d38",.66),2.4,true)
