extends Node3D
const Actor=preload("res://scripts/character/actor.gd")
var g=preload("res://scripts/core/game.gd").new()
var d=g.d
var p={}
var cam=Camera3D.new()
var terrain=preload("res://scripts/streaming/terrain.gd").new()
var actors={}
var pool=[]
var focus=Vector2.ZERO
var yaw=0.0
var pitch=.46
var zoom=7.7
var preview_angle=0.0
var preview_zoom=4.2
var look=[0,2,0,0,0]
var preview
var font
var effects=[]
var frame_keys={}
var active_map=-1
var mounted=false
var palettes=["2a8380","b84644","665f9f","d08b36","376da9","ad3a4e","9a5846","42578e","79479c","d19b55","b48430","435eb1","5b40a2"]

func setup_scene():
	font=FontVariation.new()
	font.base_font=preload("res://assets/thai.ttf")
	font.fallbacks=[ThemeDB.fallback_font]
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	var e=env.environment
	e.background_mode=Environment.BG_SKY
	e.sky=Sky.new()
	var sky=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("337eb0")
	sky.sky_horizon_color=Color("d8b693")
	sky.ground_horizon_color=sky.sky_horizon_color
	sky.sun_angle_max=14
	e.sky.sky_material=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("c4deff")
	e.ambient_light_energy=.46
	e.fog_enabled=true
	e.fog_light_color=Color("badad6")
	e.fog_density=.006
	add_child(env)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-48,-38,0)
	sun.light_energy=.79
	sun.light_color=Color("ffe5bf")
	sun.shadow_enabled=not OS.has_feature("web")
	sun.directional_shadow_max_distance=28
	add_child(sun)
	add_child(cam)
	add_child(terrain)
	if OS.has_feature("web"): get_viewport().scaling_3d_scale=.78
	cam.fov=52
	cam.far=120
	preview=Actor.new()
	add_child(preview)
	preview.position=Vector3(1.52,0,0)
	for name in ["Roads","Gameplay","Buildings","Decorations"]:
		var layer=Node3D.new()
		layer.name=name
		add_child(layer)

func avatar(id,kind,pos,style,color,weapon,scale_value,caption,animation={},plus=0):
	frame_keys[id]=true
	if not id in actors:
		var actor=pool.pop_back() if pool else Actor.new()
		if not actor.get_parent(): add_child(actor)
		actor.show()
		actors[id]=actor
		actor.position=terrain.point(pos)
	var a=actors[id]
	a.configure(str([kind,style,color,weapon,scale_value,plus]),kind,style,color,weapon,scale_value,font,plus)
	a.title.text=caption
	a.title.visible=pos.distance_to(p.pos)<(12 if kind=="npc" else 17) and caption!=""
	a.title.modulate=Color("ffdf94") if kind=="npc" else Color("fffbed")
	a.marker.visible=p.target==id or id==p.get("guide","")
	var old=Vector2(a.position.x,a.position.z)
	var moving=pos.distance_to(old)>.018
	var dt=minf(get_process_delta_time(),.1)
	if moving:
		a.rotation.y=lerp_angle(a.rotation.y,atan2(pos.x-old.x,pos.y-old.y),minf(1,dt*14))
	elif animation.get("target","") in actors:
		var delta=actors[animation.target].position-a.position
		a.rotation.y=atan2(delta.x,delta.z)
	a.position=a.position.lerp(terrain.point(pos),1 if old.distance_to(pos)>4 else minf(1,dt*18))
	if kind=="hero" and animation.get("mount",""): a.position.y+=.85
	var fx={}
	if animation.get("anim_end",0)>g.now: fx={"name":animation.get("anim","bite"),"time":animation.anim_end-g.now}
	a.animate(dt,moving,fx,animation.get("hit_at",0)+.15>g.now,animation.get("hp",1)<=0,animation.get("buff",{}).get("stun",0)>g.now)

func render_field(dt):
	if not p:
		terrain.update(Vector2.ZERO,0,d.maps[0].ground)
		preview.show()
		preview.configure(str(look),"hero",look,"207d77","ไม้",1.24,font)
		preview.rotation.y=preview_angle-.36
		preview.animate(dt,false,{},false)
		cam.position=Vector3(0,1.68,preview_zoom)
		cam.look_at(Vector3(0,1.34,0))
		return
	preview.hide()
	if active_map!=p.map:
		active_map=p.map
		focus=p.pos
	frame_keys.clear()
	terrain.update(p.pos,p.map,d.maps[p.map].ground)
	for uid in g.active:
		var u=g.chars[uid]
		if u.map!=p.map or u.pos.distance_to(p.pos)>36: continue
		var it=u.gear.get("0",{})
		var dye=palettes[u.job] if not u.gear.has("11") else "b44972"
		var h=[.78,.92,1.09][g.age(u)]
		avatar(uid,"hero",u.pos,u.look,dye,d.items[it.id].weapon if it else "",h,"" if uid==p.id else u.name,u,it.get("plus",0))
		if u.pet: avatar(uid+"pet","beast",u.pos+Vector2(1,1),[2],"e5b278","",.51,"")
		if u.mount: avatar(uid+"mount","beast",u.pos,[1],"956247","",1.05,"")
	if p.map<6:
		for i in g.npc_roles(p.map):
			var k=g.npc_key(p.map,i)
			var loc=d.spawn_points[k]
			var point=Vector2(loc.x,loc.z)
			if point.distance_to(p.pos)<24:
				avatar(k,"npc",point,[i%2,i%4,i%5,i%3,1],palettes[(i+1)%13],"",.94,d.shops[k].zone+" • "+d.shops[k].service+"\n"+d.shops[k].name)
	else: avatar("exit","npc",Vector2.ZERO,[0,1,2,0,1],"785cd1","",1.1,"ทางออก")
	for t in g.mobs.values():
		if t.map!=p.map or t.pos.distance_to(p.pos)>26 or (t.hp<=0 and t.get("hit_at",0)+.65<g.now): continue
		var scale_value=.65 if t.rank<0 else [.64,.87,1.15,2.76,3.4,2.96][t.rank]
		var color=["b79072","f29859","eddfc3","9777b8","686db3","d26153"][t.element]
		var title=t.name if t.rank<0 else "%d  %s"%[t.level,t.name]
		if t.hp<t.maxhp: title+="\n%d%%"%ceil(100.0*t.hp/t.maxhp)
		avatar(t.id,"beast",t.pos,[t.level],color,"",scale_value,title,t)
		if t.warn>g.now:
			var a=actors[t.id]
			if not is_instance_valid(a.ring):
				a.ring=Actor.part(self,"drum","ea4938",terrain.point(t.aim)+Vector3.UP*.12,Vector3(11,.08,11))
				a.ring.transparency=.45
				get_tree().create_timer(t.warn-g.now).timeout.connect(a.ring.queue_free)
	for k in g.loot:
		var x=g.loot[k]
		if x.map==p.map and p.id in x.owners and x.pos.distance_to(p.pos)<18:
			avatar(k,"beast",x.pos,[1],"ffd152","",.26,d.items[x.item].name)
	for key in actors.keys():
		if key not in frame_keys:
			var a=actors[key]
			a.hide()
			pool.append(a)
			actors.erase(key)
	focus=focus.lerp(p.pos,minf(dt*15,1))
	var center=terrain.point(focus)+Vector3.UP*1.04
	cam.position=center+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*zoom
	cam.look_at(center)
	for ev in g.events:
		if ev[1] in actors and effects.size()<14: show_fx(ev)
	g.events.clear()
	for fx in effects.duplicate():
		fx.life-=dt
		if fx.life<=0:
			fx.node.queue_free()
			effects.erase(fx)
			continue
		fx.node.position.y+=dt*1.45
		fx.wave.scale+=Vector3.ONE*dt*1.9

func show_fx(ev):
	var node=Node3D.new()
	add_child(node)
	node.position=actors[ev[1]].position+Vector3.UP*.72
	var color="ff6347" if ev[3] in ["fire","inferno","hurt"] else "8ce9fb" if ev[3] in ["ice","frost","storm","bolt"] else "5ef9a7" if not ev[2] else "ffce5c"
	var wave=Actor.part(node,"ball",color,Vector3.ZERO,Vector3(.7,.12,.7))
	wave.transparency=.4
	var msg=Label3D.new()
	msg.font=font
	msg.text=("✦ " if ev[4] else "")+str(ev[2]) if ev[2] else "◇"
	msg.modulate=Color(color)
	msg.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	msg.font_size=56
	msg.pixel_size=.008
	msg.position.y=1.08
	node.add_child(msg)
	effects.append({"node":node,"wave":wave,"life":.46})
