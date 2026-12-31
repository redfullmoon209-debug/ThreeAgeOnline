extends Node3D
const Sparks=preload("res://scripts/character/sparks.gd")
const Actor=preload("res://scripts/character/actor.gd")
var g=preload("res://scripts/core/game.gd").new()
var d=g.d
var p={}
var cam=Camera3D.new()
var graphics=preload("res://scripts/ui/graphics.gd").new()
var fps_label
var terrain=preload("res://scripts/streaming/terrain.gd").new(g.land)
const LootPNG=preload("res://loot/drop.gd")
var loot_icons={}
var actors={}
var pool=[]
var focus=Vector2.ZERO
var yaw=0.0
var pitch=.245
var zoom=7.7
var preview_angle=0.0
var preview_zoom=4.2
var look=[0,0,1,0,0,0]
var preview_user={}
var preview_age=0
var preview_base=false
var preview
var font
var effects=[]
var fx_pool=[]
var sunlight
var frame_keys={}
var tick_fraction=-1.
var render_delta=0.
var active_map=-1
var mounted=false
var warp_label=Label3D.new()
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
	sky.sky_horizon_color=Color("ffdfaf")
	sky.ground_horizon_color=sky.sky_horizon_color
	sky.sun_angle_max=14
	e.sky.sky_material=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("c4deff")
	e.ambient_light_energy=.37
	e.fog_enabled=true
	e.fog_light_color=Color("badad6")
	e.fog_density=.0045
	add_child(env)
	var sun=DirectionalLight3D.new()
	sunlight=sun
	sun.rotation_degrees=Vector3(-48,-38,0)
	sun.light_energy=.68
	sun.light_color=Color("ffe5bf")
	sun.shadow_enabled=not OS.has_feature("web")
	sun.directional_shadow_max_distance=28
	add_child(sun)
	add_child(cam)
	add_child(terrain)
	warp_label.font=font
	warp_label.font_size=35
	warp_label.outline_size=8
	warp_label.pixel_size=.006
	warp_label.modulate=Color("a9f2ff")
	warp_label.text="วาร์ปในเมือง"
	warp_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	add_child(warp_label)
	graphics.load_choices()
	graphics.apply(get_viewport(),terrain)
	cam.fov=52
	cam.far=390
	preview=Actor.new()
	add_child(preview)
	preview.position=Vector3(1.52,0,0)
	for name in ["Roads","Gameplay","Buildings","Decorations"]:
		var layer=Node3D.new()
		layer.name=name
		add_child(layer)

func equipment(u):
	# Only visible slots contribute to the skin. Fashion takes priority.
	var parts=[]
	for i in 4:
		var item=u.gear.get(str(i+2),{})
		# The starter set is the fabric on the imported mesh, even on existing saves.
		var starter=item.get("id","")=="a0_1_n"+str(i) and not item.get("trial",false)
		parts.append(2 if u.gear.has(str(i+10)) else Actor.Hero.STARTER if starter else int(not item.is_empty()))
	return parts

func dress_hero(a,u,h,distant):
	var it=u.gear.get("0",{})
	var left=u.gear.get("1",{})
	var style_job=u.job
	var coat=u.gear.get("3",{})
	if coat.get("trial",false) and d.items[coat.id].job>=0:style_job=d.items[coat.id].job
	var outfit=[]
	for slot in [3,4,5]:
		outfit.append(u.gear.get(str(slot+8),u.gear.get(str(slot),{})).get("id",""))
	a.dress(u.id,"hero",u.look,palettes[style_job] if not u.gear.has("11") else "b44972",d.items[it.id].weapon if it else "",h,font,g.age(u),style_job,equipment(u),d.items[left.id].weapon if left else "",it.get("plus",0),-1,distant,outfit)

func avatar(id,kind,pos,style,color,scale_value,caption,animation={},role=-1):
	frame_keys[id]=true
	if not id in actors:
		var actor=pool.pop_back() if pool else Actor.new()
		if not actor.get_parent(): add_child(actor)
		actor.show()
		actors[id]=actor
		actor.position=terrain.point(pos)
		actor.rotation.y=atan2(-pos.x,-pos.y) if kind=="npc" else float(abs(hash(id))%628)*.01 if kind=="beast" else 0.0
	var a=actors[id]
	var dist=pos.distance_to(p.pos)
	var near_cut=[8.,14.,19.][graphics.tier]
	var distant=dist>(near_cut-3. if a.lod else near_cut) and id!=p.target
	if kind=="hero" and animation.get("bot",false) and id!=p.target and dist>[5.,8.,12.][graphics.tier]:distant=true
	if kind=="hero": dress_hero(a,animation,1.0,distant)
	elif id!=a.owner_id or a.lod!=distant or a.size_factor!=scale_value or a.style_tag!=style:
		a.style_tag=style.duplicate()
		a.dress(id,kind,style,color,"",scale_value,font,2,0,[0,0,0,0],"",0,role,distant)
	if kind=="hero" and animation.get("title_week",-1)==g.season_week() and animation.get("place",999)<=3:
		a.set_aura(animation.place-1,["ffcf52","c9e6ff","dc8e5a"])
	else:a.set_aura(animation.get("grade",-1),d.services.hunt.colors)
	a.title.visible=dist<(12 if kind=="npc" else 17) and caption!=""
	if a.title.visible and a.title.text!=caption:a.title.text=caption
	if kind!="npc":a.title.modulate=Color("fffbed")
	a.marker.visible=p.target==id or id==p.get("guide","")
	var old=Vector2(a.position.x,a.position.z)
	var moving=pos.distance_to(old)>.018
	var dt=render_delta
	var before=a.rotation.y
	var casting=animation.get("anim_end",0)>g.now
	var target=animation.get("anim_target","") if casting else animation.get("target","")
	var aim=g.entity(target)
	if aim and target!=id and (casting or not moving):
		var delta=aim.pos-pos
		if delta.length_squared()>.001: a.rotation.y=lerp_angle(before,atan2(delta.x,delta.y),1.-exp(-dt*(22. if casting else 12.)))
	elif moving: a.rotation.y=lerp_angle(a.rotation.y,atan2(pos.x-old.x,pos.y-old.y),1.-exp(-dt*14.))
	var turn=clampf(angle_difference(before,a.rotation.y)/maxf(.001,dt*15.),-1,1)
	var point=terrain.point(pos)
	var ride=kind=="hero" and animation.get("mount","")!=""
	if ride: point.y+=maxf(.045,1.06-a.rig.get_bone_rest(0).origin.y)
	a.place(point,g.now,tick_fraction if kind=="hero" and not distant else -1.,dt)
	if kind=="beast" and str(style[0]).begins_with("mount"):
		var rider=actors[animation.id]
		a.rotation.y=rider.rotation.y
		a.position.x=rider.position.x
		a.position.z=rider.position.z
	var fx={}
	if casting:
		var start=animation.get("anim_start",g.now-.09)
		fx={"stamp":start,"name":animation.get("anim","bite"),"time":g.now-start,"impact":animation.get("anim_hit",start+.12)-start,"hits":animation.get("anim_hits",1)}
		# The local battle resolves a pending attack at the first 50 ms
		# tick on or after anim_hit. Anticipate that tick before the swing
		# instead of rewinding the sword when resolve() updates anim_hit.
		if tick_fraction>=0. and a.wear:
			fx.cut_at=fx.time+.05*ceilf((fx.impact-fx.time-.00001)/.05)
	elif animation.get("warn",0)>g.now:
		fx={"name":"warn","time":0,"impact":1.65,"hits":1}
	a.idle_interval=.15 if distant and dist>27 and not moving else .08 if distant else 0.
	fx=a.animate(dt,moving,fx,animation.get("hit_at",0)+.15>g.now,animation.get("hp",1)<=0,animation.get("buff",{}).get("stun",0)>g.now,animation.get("walk",false),turn,ride)
	if kind=="hero" and fx and aim and target!=id and not animation.get("buff",{}).get("stun",0)>g.now:
		launch(a,aim,fx,animation.get("anim_start",0))
	elif is_instance_valid(a.projectile): a.projectile.queue_free()

func update_loot_icons():
	var visible_loot={}
	var stacks={}
	for k in g.loot:
		var x=g.loot[k]
		if x.map==p.map and p.id in x.owners and x.pos.distance_to(p.pos)<18:
			visible_loot[k]=true
			if not loot_icons.has(k):
				var item=d.items[x.item]
				var sprite=LootPNG.new()
				add_child(sprite)
				sprite.setup(item,x.n,font)
				loot_icons[k]=sprite
			var n=int(stacks.get(x.pos,0))
			stacks[x.pos]=n+1
			loot_icons[k].position=terrain.point(x.pos)+Vector3.UP*0.33
			loot_icons[k].set_stack(n)
	for k in loot_icons.keys():
		if not visible_loot.has(k):
			loot_icons[k].queue_free()
			loot_icons.erase(k)

func render_field(dt,fraction=-1.):
	tick_fraction=fraction
	render_delta=minf(dt,.1)
	if not p:
		for icon in loot_icons.values(): icon.queue_free()
		loot_icons.clear()
		terrain.update(Vector2.ZERO,0,d.maps[0].ground)
		terrain.plaza.hide()
		terrain.district.hide()
		warp_label.hide()
		preview.show()
		if preview_user:
			dress_hero(preview,preview_user,1.36,false)
		else:
			preview.dress("preview","sculpt" if preview_base else "hero",look,palettes[0],"",1.36,font,preview_age,0,Actor.Hero.STARTER_LOOK)
		preview.rotation.y=preview_angle-.18
		preview.animate(dt,false,{},false)
		cam.position=Vector3(0,1.49,preview_zoom)
		cam.look_at(Vector3(0,1.38,0))
		# Keep the model centred in the available area, including square browser windows.
		var viewport_size=get_viewport().get_visible_rect().size
		preview.position.x=cam.project_position(Vector2((524+viewport_size.x)*.5,viewport_size.y*.5),preview_zoom).x
		return
	preview.hide()
	if active_map!=p.map:
		graphics.reset()
		if p.map==4:yaw=-1.36
		elif p.map==5:yaw=-.46
		elif active_map in [4,5]:yaw=0.0
	if active_map!=p.map or focus.distance_to(p.pos)>13:
		active_map=p.map
		focus=p.pos
	frame_keys.clear()
	terrain.update(p.pos,p.map,d.maps[p.map].ground)
	terrain.district.show()
	terrain.plaza.visible=p.map<6
	warp_label.hide()
	if p.map<6:
		var pad=d.spawn_points[g.npc_key(p.map,14)]
		var ground=Vector2(pad.x,pad.z)
		warp_label.position=terrain.point(ground)+Vector3.UP*(7.95 if p.map in [1,2,3] else 3.11)
		warp_label.visible=ground.distance_to(p.pos)<18
	# Retain the closest AI, the selected target and every human. Keep all
	# units in the simulation and radar even on low graphics.
	var visible_ids=[]
	var nearby_bots=[]
	for id in g.active:
		var unit=g.chars[id]
		if unit.map!=p.map:continue
		if not unit.get("bot",false) or id==p.target:visible_ids.append(id)
		elif unit.pos.distance_squared_to(p.pos)<1296:nearby_bots.append(id)
	var cap=[6,16,48][graphics.tier]
	if nearby_bots.size()>cap:
		nearby_bots.sort_custom(func(a,b):return g.chars[a].pos.distance_squared_to(p.pos)<g.chars[b].pos.distance_squared_to(p.pos))
	visible_ids.append_array(nearby_bots.slice(0,cap))
	for uid in visible_ids:
		var u=g.chars[uid]
		if u.map!=p.map or u.pos.distance_to(p.pos)>36: continue
		var title=u.name
		if u.get("title_week",-1)==g.season_week() and u.get("place",999)<=3:title="★ %d "%u.place+title
		if p.map==8:title=g.team_of(u)+" • "+title
		avatar(uid,"hero",u.pos,u.look,"",1,"" if uid==p.id else title,u)
		if p.map==8:actors[uid].title.modulate=Color("91e7ff" if g.allies(p,u) else "ff7070")
		if p.map<4 and u.get("practice","") and u.pos.distance_to(p.pos)<16 and u.pos.distance_to(u.practice_at)<4:
			var enemy=d.monsters[u.practice]
			avatar("spar_"+uid,"beast",u.practice_at,[enemy.id,enemy.rank],"b79072",.78,"",{"id":"spar_"+uid,"target":uid})
		if u.pet: avatar(uid+"pet","beast",u.pos+Vector2(1,1),[u.pet,0],"",.51,"")
		if u.mount: avatar(uid+"mount","beast",u.pos,[u.mount,0],"",1.05,"",{"id":uid})
	if p.map<6:
		for i in g.npc_roles(p.map):
			var k=g.npc_key(p.map,i)
			var loc=d.spawn_points[k]
			var point=Vector2(loc.x,loc.z)
			if point.distance_to(p.pos)<24:
				avatar(k,"npc",point,[i%2,i%4,i%5,i%3,1],palettes[(i+1)%13],.94,d.shops[k].zone+" • "+d.shops[k].service+"\n"+d.shops[k].name,{},i)
				actors[k].title.modulate=Color(loc.color).lightened(.24)
	elif p.pos.distance_to(g.land.exit_at(p.map))<30: avatar("exit","npc",g.land.exit_at(p.map),[0,1,2,0,1],"785cd1",1.1,"ทางออก",{},14)
	var near_mobs=g.mobs.values() if get("online") else g.around(p.map,p.pos,44 if p.map==0 else 26)
	for t in near_mobs:
		if t.map!=p.map or t.pos.distance_to(p.pos)>(44 if p.map==0 else 26) or (t.hp<=0 and t.get("hit_at",0)+.65<g.now): continue
		# Reduce distant ambient detail on phones. Keep hostile, rare and
		# selected creatures visible, including attack telegraphs and hunts.
		if t.rank in [0,1] and t.id!=p.target and not t.has("grade") and not t.warn and not t.threat and t.hp==t.maxhp:
			var radius=[21.,32.,44.][graphics.tier]+(2. if t.id in actors else 0.)
			if t.pos.distance_squared_to(p.pos)>radius*radius:continue
		var scale_value=.65 if t.rank<0 else [.64,.87,1.15,2.76,3.4,2.96][t.rank]
		if p.map==0 and t.rank in [0,1]:scale_value*=1.48 if t.rank==0 else 1.3
		var color=["b79072","f29859","eddfc3","9777b8","686db3","d26153"][t.element]
		var title=t.name if t.rank<0 else "%d  %s"%[t.level,t.name]
		if "grade" in t:scale_value*=d.services.hunt.size[t.grade]
		if t.hp<t.maxhp:title+="\n%d / %d"%[t.hp,t.maxhp]
		avatar(t.id,"beast",t.pos,[t.get("base","dummy"),t.rank],color,scale_value,title,t)
		if "grade" in t:actors[t.id].title.modulate=Color(d.services.hunt.colors[t.grade])
		if t.warn>g.now:
			var a=actors[t.id]
			if not is_instance_valid(a.ring):
				a.ring=Actor.part(self,"drum","ea4938",terrain.point(t.aim)+Vector3.UP*.12,Vector3(11,.08,11))
				a.ring.transparency=.45
				get_tree().create_timer(t.warn-g.now).timeout.connect(a.ring.queue_free)
	update_loot_icons()
	for key in actors.keys():
		if key not in frame_keys:
			var a=actors[key]
			a.hide()
			if is_instance_valid(a.projectile): a.projectile.queue_free()
			pool.append(a)
			actors.erase(key)
	# Match the interpolated pose instead of independently chasing 20 Hz updates.
	var visual=actors[p.id].position if actors.has(p.id) else terrain.point(p.pos)
	focus=Vector2(visual.x,visual.z)
	var center=terrain.point(focus)+Vector3.UP*1.04
	var back=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var camera_distance=zoom
	for step in range(3,ceili(zoom*2)+1):
		if not g.land.open(p.map,focus+Vector2(back.x,back.z)*step*.5,.2):
			camera_distance=maxf(1.4,step*.5-.65)
			break
	cam.position=center+back*camera_distance
	cam.look_at(center)
	for ev in g.events:
		if ev[1] in actors and effects.size()<[6,10,14][graphics.tier]: show_fx(ev)
	g.events.clear()
	for fx in effects.duplicate():
		fx.life-=dt
		if fx.life<=0:
			fx.node.hide()
			fx_pool.append(fx.node)
			effects.erase(fx)
			continue
		fx.node.position.y+=dt*1.45
		fx.wave.scale+=Vector3.ONE*dt*1.9

func show_fx(ev):
	var reused=not fx_pool.is_empty()
	var node=fx_pool.pop_back() if reused else Node3D.new()
	if not reused:add_child(node)
	node.show()
	node.position=actors[ev[1]].position+Vector3.UP*.72
	var color=Sparks.tint(ev[3])
	var wave=node.get_child(0) if reused else MeshInstance3D.new()
	wave.scale=Vector3.ONE
	wave.rotation=Vector3.ZERO
	wave.mesh=Sparks.shape(ev[3])
	wave.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not reused:node.add_child(wave)
	if ev[0] in actors: wave.rotation.y=actors[ev[0]].rotation.y
	var msg=node.get_child(1) if reused else Label3D.new()
	msg.font=font
	msg.text=("✦ " if ev[4] else "")+str(ev[2]) if ev[2] else "◇"
	msg.modulate=Color(color)
	msg.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	msg.font_size=56
	msg.pixel_size=.008
	msg.position.y=1.08
	if not reused:node.add_child(msg)
	effects.append({"node":node,"wave":wave,"life":.46})

func launch(a,aim,fx,stamp):
	if Actor.Motion.family(fx.name,a.weapon) not in ["cast","shot","heal"] and fx.name!="throw": return
	if fx.impact<=0: return
	if a.last_cast!=stamp:
		a.last_cast=stamp
		if is_instance_valid(a.projectile): a.projectile.queue_free()
		a.projectile=MeshInstance3D.new()
		a.projectile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.projectile.mesh=Sparks.shape(fx.name,true)
		add_child(a.projectile)
	if not is_instance_valid(a.projectile): return
	var t=fx.time/fx.impact
	if t>=1:
		a.projectile.queue_free()
		return
	var origin=a.projectile_origin()
	var end=terrain.point(aim.pos)+Vector3.UP*.84
	a.projectile.position=origin.lerp(end,t)
	if fx.name=="rain": a.projectile.position.y+=sin(PI*t)*2.6
	if Vector2(a.projectile.position.x-end.x,a.projectile.position.z-end.z).length()>.01: a.projectile.look_at(end,Vector3.UP,true)
