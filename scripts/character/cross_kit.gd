extends RefCounted
# Local, opt-in Cross Form 2 character packs. These are visual resources only.
# The existing export preset already includes assets/heroes/*.bin.
const DEFAULT_HAIR=["swept","ponytail"]
const SLOTS=["body","swept","ponytail","greatsword","twin","staff","bow"]
const BONES=["hips","spine","head","armR","elbowR","handR","armL","elbowL","handL","legR","kneeR","footR","legL","kneeL","footL","mantle","gripR","hairTip"]
const FINGERS=["gripL","Index1R","Index2R","Middle1R","Middle2R","Ring1R","Ring2R","Little1R","Little2R","Thumb1R","Thumb2R","Index1L","Index2L","Middle1L","Middle2L","Ring1L","Ring2L","Little1L","Little2L","Thumb1L","Thumb2L"]
const GROUPS=[["Chest","Bottom","Collar","Shoulder_R","Shoulder_L"],["Arm_R","Arm_L","Glove_R","Glove_L"],["Boots","Knee_R","Knee_L"]]
const PARTS=["Body","Chest","Bottom","Boots","Shoulder_R","Shoulder_L","Glove_R","Glove_L","Collar","Arm_R","Arm_L","Knee_R","Knee_L"]
const MAX_FILE=48*1024*1024
static var packs={}

static var variants={}
static var absent={}

static func read_kit(key,shape):
	var path="res://assets/heroes/cross_"+key+".bin"
	if not FileAccess.file_exists(path):return {}
	var f=FileAccess.open(path,FileAccess.READ)
	if f and f.get_length()<=MAX_FILE:
		var pack=decode(f.get_buffer(f.get_length()),shape)
		if not pack.is_empty():return pack
	push_warning("Cross Form pack rejected. Reverting to fallback for "+shape)
	return {}

static func for_actor(kind,age,distant,sex,suit=""):
	if kind!="hero" or age!=2 or distant or not sex in [0,1]:return {}
	var shape="female" if sex==1 else "male"
	if suit is Array and suit.size()==3:
		var base=for_actor(kind,age,distant,sex)
		if not base.get("fitted",false) or base.compact:
			return for_actor(kind,age,distant,sex,suit[0])
		return compose(base,sex,suit)
	if suit is String and not suit.is_empty() and suit.length()<=64 and suit.replace("-","_").is_valid_ascii_identifier():
		var key=shape+"_"+suit
		if variants.has(key):
			var hit=variants[key]
			variants.erase(key)
			variants[key]=hit
			return hit
		if not absent.has(key):
			var alt=read_kit(key,shape)
			if not alt.is_empty():
				if variants.size()>=4:variants.erase(variants.keys()[0])
				variants[key]=alt
				return alt
			if absent.size()>=1024:absent.clear()
			absent[key]=true
	if not packs.has(shape):packs[shape]=read_kit(shape,shape)
	return packs[shape]

# Keep the original body, rig, hair and weapons. A fitted set covers
# otherwise open spans, so a removed item restores only its starter group.
static func compose(base,sex,ids):
	var result=base
	for group in GROUPS.size():
		var id=ids[group]
		if not id is String or id.is_empty() or id.begins_with("a0_1_n"):continue
		var pieces=id.split("_")
		if pieces.size()>=3 and pieces[0].begins_with("a") and pieces[2]=="n"+str(group+1):
			id=pieces[0]+"_"+pieces[1]+"_n1"
		var alt=for_actor("hero",2,false,sex,id)
		if not alt.get("fitted",false) or alt.compact or alt.id==base.id or alt.names!=base.names or alt.parents!=base.parents:continue
		var matches=true
		for j in base.rest.size():
			if not base.rest[j].is_equal_approx(alt.rest[j]):matches=false
		if not matches:continue
		if result.id==base.id:
			if not base.has("fists"):base.fists={}
			result=base.duplicate()
			result.shapes=base.shapes.duplicate()
		for part in GROUPS[group]:
			if alt.shapes.has(part):result.shapes[part]=alt.shapes[part]
			else:result.shapes.erase(part)
		result.id+="/"+str(group)+":"+alt.id.right(64)
		result.source_model=result.id
	return result

static func is_custom_hair(slot):
	return slot is String and slot.begins_with("hair-") and slot.length()<=32 and slot.trim_prefix("hair-").replace("-","_").is_valid_ascii_identifier()

static func is_hair(slot):
	return slot in DEFAULT_HAIR or is_custom_hair(slot)

static func decode(buf,shape):
	if buf.size()<16 or buf.size()>MAX_FILE or buf.slice(0,4).get_string_from_ascii()!="CFK1":return {}
	var at=8+buf.decode_u32(4)
	if at<10 or at>8192 or at>=buf.size():return {}
	var info=JSON.parse_string(buf.slice(8,at).get_string_from_utf8())
	if not info is Dictionary or info.get("format")!="CFK1" or info.get("shape")!=shape or info.get("age")!=2:return {}
	if not info.get("entries") is Array or not info.entries.size() in [SLOTS.size(),SLOTS.size()+1] or not is_hair(info.get("firstHair")):return {}
	var pieces={}
	for entry in info.entries:
		if not entry is Dictionary:return {}
		var slot=entry.get("slot")
		if pieces.has(slot) or (not slot in SLOTS and not (is_custom_hair(slot) and slot==info.firstHair)):return {}
		if typeof(entry.get("size")) not in [TYPE_INT,TYPE_FLOAT] or entry.size<48 or entry.size>32*1024*1024 or entry.size!=floor(entry.size):return {}
		var end=at+int(entry.size)
		if end>buf.size():return {}
		var raw=buf.slice(at,end)
		at=end
		var digest=HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(raw)
		if digest.finish().hex_encode()!=entry.get("sha256"):return {}
		pieces[entry.slot]=raw
	if at!=buf.size() or info.entries[0].slot!="body" or not pieces.has(info.firstHair):return {}
	for slot in SLOTS:
		if not pieces.has(slot):return {}
	var master=info.entries[0].sha256
	# Two kits can share a body and still select different hair or weapons.
	var identity=HashingContext.new()
	identity.start(HashingContext.HASH_SHA256)
	identity.update(buf)
	var pack={"id":"cross-form-v2/"+shape+"/"+master.left(12)+"/"+identity.finish().hex_encode(),"first":info.firstHair,"shapes":{}}
	for slot in pieces:
		var raw=pieces[slot]
		if raw.decode_u32(0)!=0x46546c67 or raw.decode_u32(4)!=2 or raw.decode_u32(8)!=raw.size() or raw.decode_u32(16)!=0x4e4f534a:return {}
		var stop=20+raw.decode_u32(12)
		if stop>=raw.size()-8 or stop>2097152:return {}
		var data=JSON.parse_string(raw.slice(20,stop).get_string_from_utf8())
		if not data is Dictionary or not data.get("extras") is Dictionary or not data.extras.get("crossReference") is Dictionary:return {}
		var meta=data.extras.crossReference
		if meta.get("provider")!="cross-form-v2" or meta.get("low")!=info.get("low"):return {}
		if slot=="body":
			if meta.get("role")!="main" or meta.get("shape")!=shape:return {}
			if not data.get("meshes") is Array or not data.get("skins") is Array or data.skins.size()!=1 or not data.skins[0] is Dictionary or not data.skins[0].get("joints") is Array:return {}
			pack.fitted=meta.get("fitVersion",0)==1
			pack.compact=pack.fitted and not data.meshes.any(func(m):return m is Dictionary and m.get("name")=="Collar")
			pack.fingers=pack.fitted and data.skins[0].joints.size()==39
		else:
			var style=slot.trim_prefix("hair-") if is_custom_hair(slot) else slot
			if meta.get("master")!=master or meta.get("style")!=style or meta.get("role")!=("hair" if is_hair(slot) else "weapon"):return {}
		if not data.get("buffers") is Array or data.buffers.size()!=1 or not data.get("images") is Array or not data.images.size() in [2,3,4]:return {}
		for src in data.buffers+data.images:
			if not src is Dictionary or src.has("uri"):return {}
		if data.has("extensionsUsed") or data.has("extensionsRequired"):return {}
		var doc=GLTFDocument.new()
		var state=GLTFState.new()
		if doc.append_from_buffer(raw,"",state)!=OK:return {}
		var scene=doc.generate_scene(state)
		if not scene:return {}
		var valid=extract(scene,slot,pack)
		scene.free()
		if not valid:return {}
	if pack.fitted:
		for part in (["Chest","Bottom","Boots"] if pack.compact else PARTS):
			if not part.begins_with("Shoulder_") and not pack.shapes.has(part):return {}
	return pack

# Godot sorts glTF bones depth-first. Keep its bind indices and verify every
# hair rest transform against the imported body before sharing the skeleton.
static func extract(scene,slot,pack):
	var skins=scene.find_children("*","Skeleton3D",true,false)
	var meshes=scene.find_children("*","MeshInstance3D",true,false)
	var skinned=slot=="body" or is_hair(slot)
	if meshes.is_empty() or (slot!="body" and meshes.size()!=1):return false
	var allowed=BONES+FINGERS if slot=="body" and pack.fingers else BONES
	if skinned:
		if skins.size()!=1 or skins[0].get_bone_count()!=allowed.size():return false
		var sk=skins[0]
		var names=[]
		var parents=[]
		var rest=[]
		for i in sk.get_bone_count():
			var key=String(sk.get_bone_name(i))
			var t=sk.get_bone_global_rest(i)
			if not key in allowed or key in names or not t.basis.is_equal_approx(Basis.IDENTITY) or not t.origin.is_finite():return false
			names.append(key)
			parents.append(sk.get_bone_parent(i))
			rest.append(t.origin)
		if names[0]!="hips" or rest[0].y<.3:return false
		if slot=="body":
			pack.names=names
			pack.parents=parents
			pack.rest=rest
		else:
			# glTF bind order differs when the body also has finger bones.
			for i in names.size():
				var target=pack.names.find(names[i])
				if target<0 or not rest[i].is_equal_approx(pack.rest[target]):return false
				var parent=pack.names.find(names[parents[i]]) if parents[i]>=0 else -1
				if pack.parents[target]!=parent:return false
	elif not skins.is_empty():return false
	for m in meshes:
		if not m.mesh or m.mesh.get_surface_count()!=1 or not m.transform.is_equal_approx(Transform3D.IDENTITY):return false
		if skinned and (not m.skin or m.skin.get_bind_count()!=allowed.size()):return false
		if skinned and slot!="body":
			for i in m.skin.get_bind_count():
				var index=m.skin.get_bind_bone(i)
				var name=String(m.skin.get_bind_name(i))
				if name.is_empty():
					if index<0 or index>=allowed.size():return false
					name=String(skins[0].get_bone_name(index))
				if not name in BONES:return false
				m.skin.set_bind_bone(i,pack.names.find(name))
		var key=String(m.name) if slot=="body" else slot
		if slot=="body" and not key in PARTS:return false
		if slot!="body" and String(m.name)!=("hair" if skinned else "weapon"):return false
		if pack.shapes.has(key):return false
		if key=="Body":
			pack.mesh=m.mesh
			pack.skin=m.skin
			pack.source_model=pack.id
		pack.shapes[key]={"mesh":m.mesh,"skin":m.skin}
	return pack.has("mesh")
