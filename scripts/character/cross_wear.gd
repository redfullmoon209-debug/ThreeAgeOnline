extends RefCounted

const Kit=preload("res://scripts/character/cross_kit.gd")
const People=preload("res://scripts/character/people.gd")
const TYPES={"ดาบใหญ่":"greatsword","ดาบคู่":"twin","คทา":"staff","ไม้เท้า":"staff","ธนู":"bow"}
const SLOTS={"Boots":3,"Knee_L":3,"Knee_R":3,"Arm_R":2,"Arm_L":2,"Glove_R":2,"Glove_L":2}
var driver=preload("res://scripts/character/cross_grip.gd").new()
var trail=0.
var deflection=Vector2.ZERO
var speed=Vector2.ZERO
var last_turn=0.
var last_stride=0.

# Two damped oscillators in morph space. Drive each by a change in motion
# so a sudden stop or turn still has follow-through when the gait freezes.
func secondary(dt,stride,turn,impact):
	if dt<=0.:return
	var delta=clampf(dt,0.,.125)
	var change=clampf(stride-last_stride,-1.,1.)
	var yaw=clampf(turn-last_turn,-1.,1.)
	last_turn=turn
	last_stride=stride
	speed+=Vector2(2.8*change-1.3*yaw,1.75*change+.42*yaw)
	var steps=maxi(1,ceili(delta*120.))
	var h=delta/steps
	var force=Vector2(26.,14.)*clampf(impact,0.,1.)
	for i in steps:
		speed+=(force-Vector2(115.,72.)*deflection-Vector2(11.,9.)*speed)*h
		deflection+=speed*h
		deflection=deflection.clamp(Vector2(-.35,-.25),Vector2(.35,.25))

var ribbons={}
var parts={}
var grips={}
var nodes=[]
var hair
var bow=false
var heavy=false
var reach=0.0
var height=1.75

func clear():
	for n in nodes:
		n.free()
	nodes.clear()
	ribbons.clear()
	parts.clear()
	grips.clear()
	hair=null
	bow=false
	heavy=false

func piece(rig,key,src):
	var m=MeshInstance3D.new()
	m.name=key
	m.mesh=src.mesh
	m.skin=src.skin
	m.skeleton=NodePath("..")
	m.custom_aabb=AABB(Vector3(-2,-1,-2),Vector3(4,5,4))
	m.visibility_range_end=57
	rig.add_child(m)
	parts[key]=m
	nodes.append(m)
	return m

func tint(m,color):
	var mat=m.mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		var copy=mat.duplicate()
		copy.albedo_color=color
		m.material_override=copy

func equip(rig,kit,look,gear,wp,off,plus,job,dye):
	height=kit.mesh.get_aabb().end.y
	reach=absf(kit.rest[kit.names.find("handR")].x)*.127
	for key in kit.shapes:
		if key in ["Body","greatsword","twin","staff","bow"] or Kit.is_hair(key):continue
		# Current game item 3 is a suit. Its chest and lower meshes stay separate.
		var state=gear[SLOTS.get(key,1)]
		if state==0 and not kit.get("fitted",false):continue
		var mesh=piece(rig,key,kit.shapes[key])
		if state in [1,2] and not kit.get("fitted",false):
			tint(mesh,Color.WHITE.lerp(Color(dye),.25 if state==1 else .49))
	var cut=int(look[1])
	if cut!=3:
		var style=kit.first if cut==0 else "ponytail" if cut==2 or kit.first=="swept" else "swept"
		hair=piece(rig,style,kit.shapes[style])
		if look[2]!=0:tint(hair,Color.WHITE.lerp(Color(People.HAIR[look[2]]),.72))
	bow=wp=="ธนู"
	heavy=wp=="ดาบใหญ่" and not off
	for side in ["R","L"]:
		var weapon=wp if side=="R" or wp in ["ดาบคู่","กรงเล็บ","สนับมือ"] else off
		if bow:weapon=wp if side=="L" else off
		if not weapon:continue
		var sign_x=-1 if side=="R" else 1
		var style=TYPES.get(weapon,"")
		var joint=BoneAttachment3D.new()
		joint.name="Socket"+side
		rig.add_child(joint)
		joint.bone_name="hand"+side
		nodes.append(joint)
		var item=MeshInstance3D.new()
		item.name=style if style else "OriginalTool"
		item.mesh=kit.shapes[style].mesh if style else original_tool(look,gear,weapon,sign_x,plus,job,dye)
		item.position=Vector3(sign_x*reach*.99,-.435*reach,0)
		if style:
			item.basis=Basis(Vector3.RIGHT,PI/2)*Basis(Vector3.UP,PI if style=="bow" else PI/2)
		elif wp=="ดาบ" and weapon in ["ดาบ","โล่"]:
			item.name="sword" if side=="R" else "shield"
			if side=="L":item.basis=Basis(Vector3.BACK,PI/2)
		item.visibility_range_end=57
		joint.add_child(item)
		grips[side]=item

# Preserve shields, claws, starter sticks etc. without duplicating the old body.
func original_tool(look,gear,weapon,side,plus,job,dye):
	var source=People.new()
	source.palette(look,job,dye,gear,-1,false)
	source.scale_body=height/1.75
	source.tool(Vector3.ZERO,weapon,side,plus)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=source.verts
	arrays[Mesh.ARRAY_NORMAL]=source.norms
	arrays[Mesh.ARRAY_COLOR]=source.colors
	arrays[Mesh.ARRAY_INDEX]=source.indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mesh.surface_set_material(0,mat)
	return mesh

# Motion writes angles in the old arms-down axes. Convert the entire arm
# chain into T-pose space exactly once, after gait and combat have blended.
func follow(motion,fx,dead,stun,dt=0.):
	var rig=motion.rig
	var ids=motion.index
	var action=fx if not dead and not stun else {}
	var weight=motion.beat(action)[0] if action else 0.
	for side in ["R","L"]:
		var k=-1 if side=="R" else 1
		var corr=Quaternion(Vector3.BACK,-k*PI/2)
		var arm=ids["arm"+side]
		rig.set_bone_pose_rotation(arm,rig.get_bone_pose_rotation(arm)*corr)
		for key in ["elbow","hand"]:
			var i=ids[key+side]
			rig.set_bone_pose_rotation(i,corr.inverse()*rig.get_bone_pose_rotation(i)*corr)
		if grips.has(side) and grips[side].name=="OriginalTool":
			var grip=rig.get_bone_pose_rotation(ids.gripR) if side=="R" else Quaternion.IDENTITY
			grips[side].quaternion=corr.inverse()*grip
	if grips:driver.update(motion,self,action,dt)
	if motion.stroke and motion.stroke.active:
		for side in grips:
			if side in ribbons or grips[side].name not in ["greatsword","twin","sword"]:continue
			var ribbon=preload("res://scripts/character/blade_trail.gd").new()
			ribbon.setup(grips[side],side)
			rig.add_child(ribbon)
			nodes.append(ribbon)
			ribbons[side]=ribbon
	for side in ribbons:
		if not motion.stroke or not motion.stroke.active:
			ribbons[side].reset()
			continue
		var held=rig.get_bone_global_pose(ids["hand"+side])*grips[side].transform
		ribbons[side].follow(motion.stroke,held,dt)
	trail=lerpf(trail,weight,1.-exp(-dt*12.))
	secondary(dt,motion.stride,motion.heading,motion.recoil)
	if hair:
		var swing=sin(motion.clock*1.35-.45)*(.08+.29*motion.stride)+motion.recoil*.19+.15*trail+deflection.x
		motion.pose("hairTip",swing*.25,.04*sin(motion.clock),swing*.17-.11*motion.heading)
		if hair.get_blend_shape_count():hair.set_blend_shape_value(0,clampf(.12+swing,-.4,.75))
	for key in ["Arm_L","Arm_R"]:
		if key in parts and parts[key].get_blend_shape_count():
			parts[key].set_blend_shape_value(0,clampf(.15+.33*motion.stride+.14*sin(motion.clock*1.15)+.3*trail+deflection.y,0.,1.))
