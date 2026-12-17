extends Node3D
static var resources={}
var rig=Node3D.new()
var arms=[]
var legs=[]
var beast=false
var title
var phase=0.0
var size_factor=1.0
var weapon=""
var last_signature=""
var right
var left
var marker
var ring
var model
var aim=Vector3.ZERO

static func part(root,kind,col,at,dimensions):
	var mesh
	var key=kind+str(col)
	if not resources.has(key):
		match kind:
			"ball": mesh=SphereMesh.new();mesh.radial_segments=10;mesh.rings=5;mesh.height=1
			"cone","drum": mesh=CylinderMesh.new();mesh.radial_segments=10;mesh.height=1;mesh.top_radius=0 if kind=="cone" else .5
			_: mesh=BoxMesh.new()
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(col)
		mat.roughness=.88
		mesh.material=mat
		resources[key]=mesh
	var obj=MeshInstance3D.new()
	obj.mesh=resources[key]
	if dimensions.length()<.35: obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.position=at
	obj.scale=dimensions
	root.add_child(obj)
	return obj

func pivot(root,where):
	var node=Node3D.new()
	node.position=where
	root.add_child(node)
	return node

func _init():
	add_child(rig)
	title=Label3D.new()
	title.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	title.font_size=30
	title.outline_size=8
	title.pixel_size=.006
	title.no_depth_test=true
	title.outline_modulate=Color("142933")
	add_child(title)
	marker=part(self,"drum","ffc853",Vector3(0,.025,0),Vector3(1.6,.04,1.6))
	marker.hide()
	part(self,"drum","354944",Vector3(0,.018,0),Vector3(.98,.02,.75))

func configure(sig,kind,look,cloth,wp,scale_value,font,glow=0):
	if sig==last_signature: return
	last_signature=sig
	for child in rig.get_children(): child.queue_free()
	legs.clear()
	arms.clear()
	beast=kind=="beast"
	weapon=wp
	size_factor=scale_value
	rig.scale=Vector3.ONE*size_factor
	title.position.y=(1.48 if beast else 2.22)*size_factor
	title.font=font
	if beast: look=[look[0],0,0,0,0]
	var skin=["ffcea2","edaf81","ab674a","734235"][look[3]%4]
	var hair=["23243b","6d3c37","edd3aa","a3c2cf","633e79"][look[2]%5]
	var trim="efc575"
	var cloth2=Color(cloth).darkened(.37)
	if beast:
		part(rig,"ball",cloth,Vector3(0,.62,0),Vector3(1.05,.9,1.3))
		part(rig,"ball",cloth,Vector3(0,.87,.52),Vector3(.95,.84,.87))
		part(rig,"ball","ffdfb4",Vector3(0,.76,.84),Vector3(.61,.34,.33))
		part(rig,"ball","273040",Vector3(0,.81,1),Vector3(.16,.13,.09))
		for side in [-1,1]:
			part(rig,"cone",cloth2,Vector3(side*.27,1.32,.5),Vector3(.29,.42+.22*(look[0]%3),.25)).rotation.z=-side*.25
			part(rig,"ball","1b1d30",Vector3(side*.22,.98,.89),Vector3(.115,.15,.1))
			for end in [-1,1]:
				var limb=pivot(rig,Vector3(side*.29,.49,end*.36))
				legs.append(limb)
				part(limb,"box",cloth2,Vector3(0,-.22,0),Vector3(.22,.44,.25))
		return
	var girl=look[0]==1
	part(rig,"ball",cloth,Vector3(0,1.02,0),Vector3(.76,.92,.49))
	part(rig,"drum",cloth2,Vector3(0,.84,0),Vector3(.78,.35,.57)).mesh=resources["drum"+str(cloth2)]
	part(rig,"drum",trim,Vector3(0,.94,0),Vector3(.81,.094,.61))
	part(rig,"box",trim,Vector3(0,1.24,.207),Vector3(.085,.57,.056)).rotation.z=-.61
	part(rig,"ball",skin,Vector3(0,1.74,.01),Vector3(.82,.83,.75))
	part(rig,"ball",hair,Vector3(0,1.94,-.05),Vector3(.89,.61,.84))
	part(rig,"ball",hair,Vector3(-.16,1.984,.26),Vector3(.58,.24,.32)).rotation.z=.31
	if girl or look[1]==1: part(rig,"ball",hair,Vector3(0,1.63,-.33),Vector3(.81,.96,.45))
	if look[1]==2: part(rig,"ball",hair,Vector3(0,2.23,-.1),Vector3(.42,.38,.43))
	if look[1]==3:
		for side in [-1,1]: part(rig,"ball",hair,Vector3(side*.39,2,-.12),Vector3(.35,.4,.42))
	for side in [-1,1]:
		part(rig,"ball","292237",Vector3(side*.163,1.753,.354),Vector3(.085,.127-.02*look[4],.05))
		part(rig,"ball","fff6dd",Vector3(side*.163+.012,1.78,.377),Vector3(.025,.034,.012))
		part(rig,"ball","ef9679",Vector3(side*.24,1.655,.303),Vector3(.105,.045,.038))
		var leg=pivot(rig,Vector3(side*.18,.71,0))
		legs.append(leg)
		part(leg,"box",cloth2,Vector3(0,-.28,0),Vector3(.265,.57,.28))
		part(leg,"box","352739",Vector3(0,-.58,.03),Vector3(.292,.24,.39))
		var arm=pivot(rig,Vector3(side*.4,1.34,0))
		arms.append(arm)
		part(arm,"ball",cloth,Vector3(0,-.18,0),Vector3(.33,.58,.37))
		part(arm,"drum",trim,Vector3(0,-.38,0),Vector3(.27,.08,.28))
		part(arm,"ball",skin,Vector3(0,-.5,.018),Vector3(.235,.26,.26))
		if wp and (side==-1 or wp=="ดาบคู่"):
			var hand=pivot(arm,Vector3(0,-.5,.05))
			var metal="affffa" if glow>4 else "d6e4ec" if wp!="ไม้" else "ba783e"
			if wp in ["ธนู","หน้าไม้"]:
				for i in [-1,1]:
					part(hand,"box",trim,Vector3(0,i*.32,.13),Vector3(.065,.72,.07)).rotation.x=-i*.5
				part(hand,"box","eee4ce",Vector3(0,0,-.06),Vector3(.02,1.28,.02))
			elif wp in ["คทา","ไม้เท้า","ลูกแก้ว"]:
				if wp!="ลูกแก้ว": part(hand,"drum",trim,Vector3(0,.18,.21),Vector3(.09,1.8,.09))
				part(hand,"ball","6be5e3",Vector3(0,.98 if wp!="ลูกแก้ว" else .18,.22),Vector3.ONE*.36)
			elif wp in ["สนับมือ","กรงเล็บ"]: part(hand,"box",metal,Vector3(0,-.06,.09),Vector3(.33,.32,.41))
			else:
				var length=.55 if wp in ["มีดพก","มีดสั้น"] else 1.36 if wp=="ดาบใหญ่" else .96
				part(hand,"box",metal,Vector3(0,0,length*.5),Vector3(.11,.16,length))
				part(hand,"box",trim,Vector3(0,0,.12),Vector3(.12,.45,.09))
				if wp=="ขวาน": part(hand,"box",metal,Vector3(0,.14,.8),Vector3(.16,.52,.42))
	part(rig,"box","9b5648",Vector3(0,1.611,.36),Vector3(.088,.018,.018))

func animate(dt,moving,fx,hit,dead=false,stun=false):
	phase+=dt*(10 if moving else 2.6)
	var swing=sin(phase)*(.65 if moving else .055)
	rig.position.y=(abs(swing)*.14 if moving else swing*.28)*size_factor
	rig.rotation.z=lerp_angle(rig.rotation.z,1.45 if dead else .23*sin(phase*3) if stun else 0.,minf(1.,dt*13))
	rig.rotation.x=-.28 if hit else .36 if beast and fx else .12 if moving else 0.
	rig.rotation.y=0.
	for i in legs.size(): legs[i].rotation.x=swing*(1 if i in [0,3] else -1)
	for i in arms.size():
		var arm=arms[i]
		arm.rotation=Vector3(-swing*(1 if i==0 else -1),0,.12 if i else -.12)
		if fx:
			var t=1-clampf(float(fx.time)/.48,0,1)
			if fx.name in ["spin","finish","cross","quake"]: rig.rotation.y=TAU*t
			if weapon in ["ธนู","หน้าไม้"]: arm.rotation.x=-1.45+(.83*t if i else 0)
			elif weapon in ["คทา","ไม้เท้า","ลูกแก้ว"] or fx.name in ["heal","revive","groupheal"]: arm.rotation.x=-2.4+t
			elif weapon in ["สนับมือ","กรงเล็บ","มีดสั้น","มีดพก"]: arm.rotation.x=-1.6*sin(t*PI)
			elif not i or weapon=="ดาบคู่": arm.rotation.x=-1.7+2*t;arm.rotation.y=(t-.5)*3*(1 if i else -1)
