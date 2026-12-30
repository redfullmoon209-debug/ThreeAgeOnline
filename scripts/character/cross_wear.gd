extends RefCounted

const People=preload("res://scripts/character/people.gd")
const TYPES={"ดาบใหญ่":"greatsword","ดาบคู่":"twin","คทา":"staff","ไม้เท้า":"staff","ธนู":"bow"}
const SLOTS={"Boots":3,"Knee_L":3,"Knee_R":3,"Arm_R":2,"Arm_L":2,"Glove_R":2,"Glove_L":2}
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
		if key in ["Body","swept","ponytail","greatsword","twin","staff","bow"]:continue
		# Current game item 3 is a suit. Its chest and lower meshes stay separate.
		var state=gear[SLOTS.get(key,1)]
		if state==0:continue
		var mesh=piece(rig,key,kit.shapes[key])
		if state in [1,2]:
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
func follow(motion,fx,dead,stun):
	var rig=motion.rig
	var ids=motion.index
	var active=fx and not dead and not stun
	var weight=motion.beat(fx)[0] if active else 0.
	var draw=weight if bow and active and motion.family(fx.name,"ธนู")=="shot" else 0.
	if draw>0:
		motion.blend_pose("armL",draw,-1.5,-.23,.015)
		motion.blend_pose("elbowL",draw,-.06)
		motion.blend_pose("armR",draw,-.94,.47,-.16)
		motion.blend_pose("elbowR",draw,-1.32)
	for side in ["R","L"]:
		var k=-1 if side=="R" else 1
		var corr=Quaternion(Vector3.BACK,-k*PI/2)
		var arm=ids["arm"+side]
		rig.set_bone_pose_rotation(arm,rig.get_bone_pose_rotation(arm)*corr)
		for key in ["elbow","hand"]:
			var i=ids[key+side]
			rig.set_bone_pose_rotation(i,corr.inverse()*rig.get_bone_pose_rotation(i)*corr)
		if not grips.has(side):continue
		var item=grips[side]
		var grip=rig.get_bone_pose_rotation(ids.gripR)
		if side=="L":
			grip=Quaternion(Vector3.RIGHT,-.60) if item.name=="twin" else Quaternion.IDENTITY
		var palm=ids["hand"+side]
		var wrist=rig.get_bone_pose_rotation(palm)
		var desired=wrist*corr.inverse()*grip*corr
		if item.name=="OriginalTool":
			item.quaternion=corr.inverse()*grip
			continue
		item.basis=Basis(Vector3.RIGHT,PI/2)*Basis(Vector3.UP,PI/2)
		if item.name=="bow":
			# The bow string faces the archer. Keep its axis upright with wrist roll.
			item.basis=Basis(Vector3.RIGHT,PI/2)*Basis(Vector3.UP,PI)
			var bow_basis=Basis(Vector3.UP,PI/2)*Basis(Vector3.BACK,.14*(1-draw))
			var forearm=rig.get_bone_global_pose(ids.elbowL).basis
			desired=(forearm.inverse()*bow_basis*item.basis.inverse()).get_rotation_quaternion()
		elif item.name=="staff":
			var forearm=rig.get_bone_global_pose(ids.elbowR).basis
			var staff_basis=Basis(Vector3.BACK,.30)*Basis(Vector3.RIGHT,.26)
			var idle=(forearm.inverse()*staff_basis*item.basis.inverse()).get_rotation_quaternion()
			desired=idle.slerp(desired,minf(.82,weight))
		rig.set_bone_pose_rotation(palm,desired)
	if draw>.01:
		var bow_pose=rig.get_bone_global_pose(ids.handL)*grips.L.transform
		var nock=bow_pose*Vector3(.124*height,0.,0.)
		var fingertips=rig.get_bone_global_pose(ids.handR).basis*Vector3(-reach*1.78,0.,0.)
		motion.support_hand(nock-fingertips,draw,"R")
	if heavy and weight>.01:
		# Reach a shared handle with both hands. Targets are the hand joints,
		# offset from the centre of the two fists and scaled to the model.
		var strike=motion.beat(fx)[1]
		var slash=clampf(fx.time/maxf(.05,fx.impact),0,1.18)
		var pitch=lerpf(-1.22,.03,smoothstep(.46,1.06,slash))
		var line=Basis(Vector3.UP,lerpf(-.35,.24,slash))*Basis(Vector3.RIGHT,pitch)
		var centre=Vector3(-.03,.832-.105*strike,.132+.053*strike)*height
		for side in ["R","L"]:
			var k=-1 if side=="R" else 1
			var target_basis=line*Basis(Vector3.BACK,-k*PI/2)
			var target=centre-line.z*(.055*height if k>0 else 0.)
			var where=target-target_basis*Vector3(k*.99*reach,-.435*reach,0)
			motion.support_hand(where,weight,side)
			var parent=rig.get_bone_global_pose(ids["elbow"+side]).basis
			var palm=ids["hand"+side]
			var desired=(parent.inverse()*target_basis).get_rotation_quaternion()
			rig.set_bone_pose_rotation(palm,rig.get_bone_pose_rotation(palm).slerp(desired,weight))
	if hair:
		var swing=sin(motion.clock*1.35)*(.08+.32*motion.stride)+motion.recoil*.22
		motion.pose("hairTip",swing*.25,.04*sin(motion.clock),swing*.17)
		if hair.get_blend_shape_count():hair.set_blend_shape_value(0,clampf(.12+swing,-.4,.75))
	for key in ["Arm_L","Arm_R"]:
		if key in parts and parts[key].get_blend_shape_count():
			parts[key].set_blend_shape_value(0,clampf(.15+.33*motion.stride+.14*sin(motion.clock*1.15)+.3*weight,0.,1.))
